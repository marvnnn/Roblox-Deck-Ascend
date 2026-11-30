--!strict
-- Comanda as partidas: um Run + uma sala 3D por grupo, votação por portais,
-- pedra-papel-tesoura, combate e envio de views para cada jogador.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Run = require(Shared.Core.Run)
local Vote = require(Shared.Core.Vote)
local Rps = require(Shared.Core.Rps)
local Config = require(Shared.Data.Config)
local RoomBuilder = require(script.Parent.Parent.World.RoomBuilder)

type RpsState = {
	votes: { [number]: number }, -- só os votantes dos portais empatados
	tied: { number },
	throws: { [number]: Rps.Gesture },
	endsAt: number,
	round: number,
	last: { { name: string, gesture: string } }?,
	winner: number?, -- portal decidido; mostrado até revealUntil
	revealUntil: number?,
}

type Ctx = {
	index: number,
	run: Run.Run,
	room: RoomBuilder.ForkRoom,
	players: { Player },
	votes: { [number]: number },
	voteEndsAt: number?,
	rps: RpsState?,
	endAt: number?,
	dirty: boolean,
	fxSeq: number,
}

local GESTURE_EMOJI = { Rock = "✊", Paper = "✋", Scissors = "✌" }
local WALK_SPEED = 16

local TowerService = {}

local ctxByPlayer: { [Player]: Ctx } = {}
local contexts: { Ctx } = {}
local nextIndex = 0
local remotes: { [string]: RemoteEvent } = {}
local lobbySpawn = CFrame.new(0, 5, -35)

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function teleport(player: Player, cf: CFrame)
	local character = player.Character
	if character then
		character:PivotTo(cf)
	end
end

local function nameOf(ctx: Ctx, userId: number): string
	for _, p in ctx.players do
		if p.UserId == userId then
			return p.DisplayName
		end
	end
	return "?"
end

-- Mostra um balão com o gesto sobre a cabeça do avatar.
local function showGesture(player: Player, gesture: string)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(80, 80)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Text = (GESTURE_EMOJI :: any)[gesture] or "?"
	label.Parent = gui
	gui.Parent = head
	task.delay(3, function()
		gui:Destroy()
	end)
end

local function buildView(ctx: Ctx, player: Player, now: number)
	local view: any = ctx.run:getView(player.UserId)
	if ctx.run.phase == "ChoosingPath" then
		view.voteSecondsLeft = if ctx.voteEndsAt then math.max(0, math.ceil(ctx.voteEndsAt - now)) else nil
		view.votes = {}
		for userId, option in ctx.votes do
			view.votes[nameOf(ctx, userId)] = option
		end
	end
	local rps = ctx.rps
	if rps then
		view.rps = {
			active = true,
			inTie = rps.votes[player.UserId] ~= nil,
			mine = rps.throws[player.UserId],
			secondsLeft = math.max(0, math.ceil(rps.endsAt - now)),
			round = rps.round,
			last = rps.last,
			decided = rps.winner ~= nil,
		}
	end
	return view
end

-- As ações do combate desde a última view vão junto com ela (mesma ordem garantida),
-- inclusive na view que já mostra a recompensa ou a derrota.
local function sendViews(ctx: Ctx, now: number)
	local view = remotes.View
	if not view then
		return
	end
	local fx = nil
	local combat = ctx.run.combat
	if combat then
		local events = combat:drainLog()
		if #events > 0 then
			ctx.fxSeq += 1
			fx = { seq = ctx.fxSeq, events = events }
		end
	end
	for _, player in ctx.players do
		local v = buildView(ctx, player, now)
		v.combatFx = fx
		view:FireClient(player, v)
	end
end

local function finish(ctx: Ctx)
	for _, player in ctx.players do
		ctxByPlayer[player] = nil
		local humanoid = humanoidOf(player)
		if humanoid then
			humanoid.WalkSpeed = WALK_SPEED
		end
		teleport(player, lobbySpawn)
		if remotes.View then
			remotes.View:FireClient(player, { phase = "Lobby" })
		end
	end
	ctx.room:destroy()
	local i = table.find(contexts, ctx)
	if i then
		table.remove(contexts, i)
	end
end

local function choose(ctx: Ctx, optionIndex: number, now: number)
	ctx.rps = nil
	ctx.voteEndsAt = nil
	ctx.votes = {}
	ctx.run:choosePath(optionIndex, now)
	ctx.dirty = true
end

local function startRps(ctx: Ctx, votes: { [number]: number }, tied: { number }, now: number)
	ctx.rps = {
		votes = votes,
		tied = tied,
		throws = {},
		endsAt = now + Config.RPS_SECONDS,
		round = 1,
		last = nil,
	}
	ctx.dirty = true
end

local REVEAL_SECONDS = 3

local function stepRps(ctx: Ctx, rps: RpsState, now: number)
	-- Rodada decidida: mostra o resultado por alguns segundos antes de seguir.
	if rps.revealUntil then
		if now >= rps.revealUntil then
			choose(ctx, rps.winner :: number, now)
		end
		return
	end
	local allThrown = true
	for userId in rps.votes do
		if not rps.throws[userId] then
			allThrown = false
		end
	end
	if not allThrown and now < rps.endsAt then
		return
	end
	-- Quem não escolheu recebe um gesto aleatório.
	for userId in rps.votes do
		if not rps.throws[userId] then
			rps.throws[userId] = ctx.run.rng:pick(Rps.GESTURES)
		end
	end
	local last = {}
	for userId, gesture in rps.throws do
		table.insert(last, { name = nameOf(ctx, userId), gesture = gesture })
		for _, p in ctx.players do
			if p.UserId == userId then
				showGesture(p, gesture)
			end
		end
	end
	rps.last = last
	local eliminated = Rps.resolve(rps.throws) or {}
	local step = Vote.resolveStep(rps.votes, eliminated)
	local decided = step.winner or (if next(step.votes) == nil then ctx.run.rng:pick(rps.tied) else nil)
	if decided then
		rps.winner = decided
		rps.revealUntil = now + REVEAL_SECONDS
		ctx.dirty = true
	else
		rps.votes = step.votes
		rps.throws = {}
		rps.round += 1
		rps.endsAt = now + Config.RPS_SECONDS
		ctx.dirty = true
	end
end

local function stepChoosing(ctx: Ctx, now: number)
	local options = ctx.run:getPathOptions()
	if not ctx.voteEndsAt then
		-- Começo de uma nova bifurcação: todos voltam ao ponto de partida.
		ctx.voteEndsAt = now + Config.VOTE_SECONDS
		ctx.votes = {}
		for _, player in ctx.players do
			teleport(player, ctx.room.start)
		end
		ctx.dirty = true
	end
	if ctx.rps then
		stepRps(ctx, ctx.rps, now)
		return
	end
	local votes = {}
	local everyone = #ctx.players > 0
	for _, player in ctx.players do
		local root = rootOf(player)
		local idx = if root then ctx.room:portalAt(root.Position, #options) else nil
		if idx then
			votes[player.UserId] = idx
		else
			everyone = false
		end
	end
	ctx.votes = votes
	ctx.room:setOptions(options, votes)
	if everyone or now >= (ctx.voteEndsAt :: number) then
		local tally = Vote.tally(votes, #options)
		if tally.winner then
			choose(ctx, tally.winner, now)
			return
		end
		local tiedVotes = {}
		for userId, option in votes do
			if table.find(tally.tied, option) then
				tiedVotes[userId] = option
			end
		end
		if next(tiedVotes) == nil then
			choose(ctx, ctx.run.rng:pick(tally.tied), now)
		else
			startRps(ctx, tiedVotes, tally.tied, now)
		end
	end
end

local function step(ctx: Ctx, now: number)
	local run = ctx.run
	local walking = run.phase == "ChoosingPath" and ctx.rps == nil
	for _, player in ctx.players do
		local humanoid = humanoidOf(player)
		if humanoid then
			humanoid.WalkSpeed = if walking then WALK_SPEED else 0
		end
	end

	if run.phase == "ChoosingPath" then
		stepChoosing(ctx, now)
		sendViews(ctx, now) -- contagem regressiva muda todo segundo
		ctx.dirty = false
		return
	elseif run.phase == "Reward" or run.phase == "Shop" or run.phase == "Rest" then
		local before = run.phase
		run:tick(now)
		if run.phase ~= before then
			ctx.dirty = true
		end
	elseif run.phase == "Combat" and run.combat then
		local before = run.combat.turn
		run.combat:tick(now)
		if run.combat:getResult() ~= "Ongoing" then
			run:onCombatEnded()
			ctx.dirty = true
		elseif run.combat.turn ~= before then
			ctx.dirty = true
		end
	elseif run.phase == "Victory" or run.phase == "Defeat" or run.phase == "Abandoned" then
		if run.phase == "Abandoned" then
			finish(ctx)
			return
		end
		if not ctx.endAt then
			ctx.endAt = now + 8
			ctx.dirty = true
		elseif now >= ctx.endAt then
			finish(ctx)
			return
		end
	end

	if ctx.dirty then
		ctx.dirty = false
		sendViews(ctx, now)
	end
end

function TowerService.isBusy(player: Player): boolean
	return ctxByPlayer[player] ~= nil
end

function TowerService.createRun(players: { Player })
	nextIndex += 1
	local infos = {}
	for _, p in players do
		table.insert(infos, { id = p.UserId, name = p.DisplayName })
	end
	local ctx: Ctx = {
		index = nextIndex,
		run = Run.new(infos, os.time() * 1000 + nextIndex),
		room = RoomBuilder.buildForkRoom(nextIndex),
		players = table.clone(players),
		votes = {},
		voteEndsAt = nil,
		rps = nil,
		endAt = nil,
		dirty = true,
		fxSeq = 0,
	}
	table.insert(contexts, ctx)
	for _, p in players do
		ctxByPlayer[p] = ctx
	end
end

local function removeFromCtx(player: Player)
	local ctx = ctxByPlayer[player]
	if not ctx then
		return
	end
	ctxByPlayer[player] = nil
	local i = table.find(ctx.players, player)
	if i then
		table.remove(ctx.players, i)
	end
	if ctx.rps then
		ctx.rps.votes[player.UserId] = nil
		ctx.rps.throws[player.UserId] = nil
	end
	ctx.run:removePlayer(player.UserId)
	ctx.dirty = true
end

-- Executa uma ação do jogador no run dele e marca para reenviar as views.
local function withCtx(player: Player, fn: (Ctx, number) -> ())
	local ctx = ctxByPlayer[player]
	if ctx then
		fn(ctx, player.UserId)
		ctx.dirty = true
	end
end

local function afterCombatAction(ctx: Ctx)
	local combat = ctx.run.combat
	if combat and combat:getResult() ~= "Ongoing" then
		ctx.run:onCombatEnded()
	end
end

TowerService.router = {
	PlayCard = function(player: Player, uid: number, target: number?)
		withCtx(player, function(ctx, id)
			if ctx.run.phase == "Combat" and ctx.run.combat then
				ctx.run.combat:playCard(id, uid, target, os.clock())
				afterCombatAction(ctx)
			end
		end)
	end,
	Skip = function(player: Player)
		withCtx(player, function(ctx, id)
			if ctx.run.phase == "Combat" and ctx.run.combat then
				ctx.run.combat:skip(id, os.clock())
				afterCombatAction(ctx)
			end
		end)
	end,
	Aim = function(player: Player, target: number?)
		local ctx = ctxByPlayer[player]
		if ctx and remotes.AimUpdate then
			for _, p in ctx.players do
				if p ~= player then
					remotes.AimUpdate:FireClient(p, player.DisplayName, target)
				end
			end
		end
	end,
	React = function(player: Player, emote: number)
		local ctx = ctxByPlayer[player]
		if ctx and remotes.ReactUpdate then
			for _, p in ctx.players do
				remotes.ReactUpdate:FireClient(p, player.DisplayName, emote)
			end
		end
	end,
	RpsThrow = function(player: Player, gesture: string)
		withCtx(player, function(ctx, id)
			local rps = ctx.rps
			if rps and rps.votes[id] and not rps.throws[id] then
				rps.throws[id] = gesture :: Rps.Gesture
			end
		end)
	end,
	ChooseReward = function(player: Player, cardId: string?)
		withCtx(player, function(ctx, id)
			ctx.run:chooseReward(id, cardId)
		end)
	end,
	ShopBuy = function(player: Player, kind: string, arg: number?)
		withCtx(player, function(ctx, id)
			if kind == "Card" and arg then
				ctx.run:shopBuy(id, { kind = "Card", index = arg })
			elseif kind == "Relic" then
				ctx.run:shopBuy(id, { kind = "Relic" })
			elseif kind == "Remove" and arg then
				ctx.run:shopBuy(id, { kind = "Remove", uid = arg })
			end
		end)
	end,
	LeaveShop = function(player: Player)
		withCtx(player, function(ctx, id)
			ctx.run:leaveShop(id)
		end)
	end,
	Rest = function(player: Player, choice: string, uid: number?)
		withCtx(player, function(ctx, id)
			ctx.run:rest(id, choice :: any, uid)
		end)
	end,
}

function TowerService.start(net: { [string]: RemoteEvent }, spawnCFrame: CFrame)
	remotes = net
	lobbySpawn = spawnCFrame
	Players.PlayerRemoving:Connect(removeFromCtx)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local now = os.clock()
			for _, ctx in table.clone(contexts) do
				local ok, err = pcall(step, ctx, now)
				if not ok then
					warn("[TowerService] " .. tostring(err))
				end
			end
		end
	end)
end

return TowerService
