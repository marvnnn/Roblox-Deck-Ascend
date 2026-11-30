--!strict
-- Tela de combate: a luta acontece numa arena 3D (grupo à esquerda, monstros à direita,
-- câmera de lado) e as cartas ficam na interface 2D, embaixo.
-- O servidor manda as ações do combate (view.combatFx); elas tocam em fila na arena, e a
-- próxima view só é aplicada quando a fila acaba (ver Main.client).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cards = require(ReplicatedStorage:WaitForChild("Shared").Data.Cards)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local Fx = require(script.Parent.CombatFx)
local ArenaFolder = script.Parent.Parent:WaitForChild("Arena")
local Arena = require(ArenaFolder.Arena)
local Heroes = require(ArenaFolder.Heroes)
local Monsters = require(ArenaFolder.Monsters)

local CombatScreen = {}
CombatScreen.__index = CombatScreen

local AIM_SECONDS = 4
local HAND_WIDTH = 1010
local CARD_WIDTH = 150
local MAX_PLAYBACK_SECONDS = 6 -- teto de segurança para uma fila de animações

local function keyOf(t: any): string
	-- Chave textual estável de uma tabela simples (para saber se algo mudou).
	if type(t) ~= "table" then
		return tostring(t)
	end
	local parts = {}
	for k, v in t do
		table.insert(parts, tostring(k) .. "=" .. keyOf(v))
	end
	table.sort(parts)
	return "{" .. table.concat(parts, ",") .. "}"
end

-- Cor da magia de cada carta de ataque.
local function spellColor(cardId: string): Color3
	local icon = Theme.cardProjectile(cardId)
	if icon == "❄" then
		return Color3.fromRGB(140, 220, 255)
	elseif icon == "🔥" or icon == "☄" then
		return Color3.fromRGB(255, 130, 40)
	elseif icon == "✦" then
		return Color3.fromRGB(255, 230, 110)
	end
	return Color3.fromRGB(170, 120, 255)
end

function CombatScreen.mount(parent: Instance, remotes: { [string]: RemoteEvent })
	local root = Widgets.frame(parent, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local function layer(): Frame
		return Widgets.frame(root, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	end
	local self = setmetatable({
		root = root,
		top = layer(), -- título do turno
		bottom = layer(), -- mão e botões
		overlay = layer(), -- faixas de turno
		remotes = remotes,
		arena = Arena.new(),
		view = nil :: any,
		selected = nil :: number?,
		targetKind = "None",
		lastAim = "none",
		bottomKey = "",
		built = false,
		header = nil :: TextLabel?,
		extraLabels = {} :: { [string]: TextLabel },
		aims = {} :: { [string]: { target: number?, at: number } },
		reactions = {} :: { [string]: { emote: number, at: number } },
		queue = {} :: { any },
		playing = false,
		idle = {} :: { () -> () },
		hidden = {} :: { [number]: boolean }, -- cartas já jogadas, esperando a view nova
	}, CombatScreen)
	self.header = Widgets.label(self.top, "", {
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.fromOffset(0, 6),
		TextColor3 = Theme.color.text,
		TextStrokeTransparency = 0.4,
	})
	-- Toque/clique num lutador da arena.
	self.arena.onPick = function(a: any)
		if not a.alive then
			return
		end
		if a.side == "Enemy" and self.targetKind == "Enemy" then
			self:play(a.id)
		elseif a.side == "Player" and self.targetKind == "Ally" then
			self:play(a.index)
		end
	end
	self.arena.onHover = function(a: any)
		if a.side == "Enemy" and self.targetKind == "Enemy" and a.alive then
			self:sendAim(a.id)
		end
	end
	return self
end

function CombatScreen.destroy(self: any)
	self.arena:destroy()
	self.root:Destroy()
end

function CombatScreen.extraText(self: any, p: any): string
	local now = os.clock()
	local extra = Theme.statusText(p.statuses)
	local aim = self.aims[p.name]
	if aim and now - aim.at < AIM_SECONDS then
		local target = aim.target and self.view.combat.enemies[aim.target]
		extra = if target then "🎯 " .. target.name else "🎯 escolhendo alvo"
	end
	local reaction = self.reactions[p.name]
	if reaction and now - reaction.at < 3 then
		extra = (Theme.REACTIONS[reaction.emote] or "") .. "  " .. extra
	end
	return extra
end

-- Atualiza só o texto de status do grupo (mira e reações), sem recriar nada.
function CombatScreen.refreshExtras(self: any)
	if not self.view then
		return
	end
	for _, p in self.view.combat.players do
		local label = self.extraLabels[p.name]
		if label and label.Parent then
			label.Text = self:extraText(p)
		end
	end
end

function CombatScreen.onAim(self: any, name: string, target: number?)
	self.aims[name] = { target = target, at = os.clock() }
	self:refreshExtras()
	task.delay(AIM_SECONDS, function()
		self:refreshExtras()
	end)
end

function CombatScreen.onReact(self: any, name: string, emote: number)
	self.reactions[name] = { emote = emote, at = os.clock() }
	self:refreshExtras()
	task.delay(3, function()
		self:refreshExtras()
	end)
end

function CombatScreen.update(self: any, view: any)
	if not view.combat then
		return
	end
	self.view = view
	self.hidden = {}
	if self.selected then
		local still = false
		for _, c in view.combat.hand do
			still = still or c.uid == self.selected
		end
		if not still then
			self.selected = nil
		end
	end
	self:render()
end

function CombatScreen.selectedDef(self: any)
	if not self.selected then
		return nil
	end
	for _, c in self.view.combat.hand do
		if c.uid == self.selected then
			return Cards.get(c.id)
		end
	end
	return nil
end

function CombatScreen.play(self: any, target: number?)
	local uid = self.selected
	if uid then
		self.hidden[uid] = true -- some da mão já, sem esperar a animação
	end
	self.selected = nil
	if uid then
		self.remotes.PlayCard:FireServer(uid, target)
	end
	self:render()
end

function CombatScreen.sendAim(self: any, target: number?)
	local key = tostring(target)
	if key ~= self.lastAim then
		self.lastAim = key
		self.remotes.Aim:FireServer(target)
	end
end

function CombatScreen.render(self: any)
	local combat = self.view.combat
	local selDef = self:selectedDef()
	self.targetKind = if selDef then selDef.target else "None"
	-- Um erro na cena 3D não pode travar a mão de cartas.
	local ok, err = pcall(self.renderTop, self, selDef)
	if not ok then
		warn("[Arena] " .. tostring(err))
	end
	local myId = Players.LocalPlayer.UserId
	local me = nil
	for _, p in combat.players do
		if p.id == myId then
			me = p
		end
	end
	local bottomKey = keyOf({
		combat.hand,
		self.hidden,
		combat.pile,
		self.selected,
		me and me.energy,
		me and me.skipped,
		me and me.alive,
	})
	if bottomKey ~= self.bottomKey then
		self.bottomKey = bottomKey
		self:renderBottom(me, selDef)
	end
end

-- ───────────── Arena: placas e destaques ─────────────

function CombatScreen.renderTop(self: any, selDef: any)
	local combat = self.view.combat
	local arena = self.arena
	if arena:sync(combat) and not self.built then
		self.built = true
		Fx.banner(self.overlay, "⚔ Luta!", Theme.color.highlight)
	end
	self.targetKind = if selDef then selDef.target else "None"
	self.header.Text =
		string.format("Andar 1 · Etapa %d/%d · Turno %d", self.view.row, self.view.rowCount, combat.turn)

	for _, e in combat.enemies do
		local a = arena:enemy(e.index)
		if a then
			-- Durante a fila de animações self.view é a view antiga (a nova espera no Main):
			-- aí só o destaque de alvo muda, para não desfazer vida e mortes já animadas.
			if not self.playing then
				a.alive = e.alive
				a:setBars(e.hp, e.maxHp, e.block, false)
				a:setTexts(Theme.intentText(e.intent), e.name, Theme.statusText(e.statuses))
				if not e.alive then
					a:setDead(false)
				end
			end
			a:setTargetable(self.targetKind == "Enemy" and a.alive)
		end
	end
	local myId = Players.LocalPlayer.UserId
	self.extraLabels = {}
	for i, p in combat.players do
		local a = arena:player(p.id)
		if a then
			a.index = i
			self.extraLabels[p.name] = a.gui.info
			if not self.playing then
				a.alive = p.alive
				local status = if not p.alive then "💀" elseif p.skipped then "✓" else ""
				a:setBars(p.hp, p.maxHp, p.block, false)
				a:setTexts(
					(if p.id == myId then "Você" else p.name) .. " " .. status,
					"⚡ " .. p.energy,
					self:extraText(p)
				)
				if not p.alive then
					a:setDead(false)
				end
			end
			a:setTargetable(self.targetKind == "Ally" and a.alive)
		end
	end
end

-- ───────────── Fila de animações ─────────────

function CombatScreen.isBusy(self: any): boolean
	return self.playing
end

function CombatScreen.whenIdle(self: any, callback: () -> ())
	if self.playing then
		table.insert(self.idle, callback)
	else
		task.spawn(callback)
	end
end

function CombatScreen.playFx(self: any, events: { any })
	if not self.built then
		return -- arena ainda vazia; a view a seguir já mostra o estado final
	end
	for _, a in events do
		table.insert(self.queue, a)
	end
	if self.playing then
		return
	end
	self.playing = true
	task.spawn(function()
		local started = os.clock()
		while #self.queue > 0 and self.root.Parent do
			local a = table.remove(self.queue, 1)
			-- Fila longa (vários jogadores agindo juntos) toca mais rápido.
			local speed = if #self.queue >= 6 then 2.5 elseif #self.queue >= 3 then 1.6 else 1
			if os.clock() - started > MAX_PLAYBACK_SECONDS then
				speed = 6
			end
			local ok, err = pcall(self.playAction, self, a, speed)
			if not ok then
				warn("[CombatFx] " .. tostring(err))
			end
		end
		-- Deixa a última morte terminar antes de trocar de tela.
		local hold = (self.holdUntil or 0) - os.clock()
		if hold > 0 then
			task.wait(hold)
		end
		self.queue = {}
		self.playing = false
		local callbacks = self.idle
		self.idle = {}
		for _, cb in callbacks do
			task.spawn(cb)
		end
	end)
end

-- Um resultado (dano, escudo, cura...) aparecendo no lutador.
function CombatScreen.applyResult(self: any, r: any)
	local a = self.arena:actorOf(r)
	if not a then
		return
	end
	if r.kind == "Damage" then
		if r.amount > 0 then
			a:knockback(if r.amount >= 10 then 1.6 else 1)
			a:flash(Theme.color.bad)
			a:float("-" .. r.amount, Theme.color.bad, if r.amount >= 10 then 1.4 else 1.1)
			if r.amount >= 10 then
				self.arena:shake(0.5)
			end
		end
		if (r.absorbed or 0) > 0 then
			if r.amount == 0 then
				a:knockback(0.4)
				a:flash(Theme.color.shield)
			end
			a:float(if r.amount == 0 then "Bloqueado" else "🛡-" .. r.absorbed, Theme.color.shield, 0.7)
		end
		a:setBars(r.hp, a.maxHp, r.block, true)
		if r.died then
			self.holdUntil = os.clock() + 0.8
			a:setDead(true)
		end
	elseif r.kind == "Block" then
		self.arena:ring(a, Theme.color.shield)
		a:float("+" .. r.amount .. " 🛡", Theme.color.shield, 0.9)
		a:setBars(r.hp, a.maxHp, r.block, true)
	elseif r.kind == "Heal" then
		self.arena:ring(a, Theme.color.good)
		a:flash(Theme.color.good)
		a:float("+" .. r.amount .. " ❤", Theme.color.good, 0.9)
		a:setBars(r.hp, a.maxHp, r.block, true)
	elseif r.kind == "Status" then
		a:flash(Theme.color.status)
		local name = (Theme.STATUS :: any)[r.status] or r.status
		a:float(name .. " +" .. r.amount, Theme.color.status, 0.8)
	elseif r.kind == "Energy" then
		self.arena:ring(a, Theme.color.gold)
		a:float("+" .. r.amount .. " ⚡", Theme.color.gold, 0.9)
	elseif r.kind == "Draw" then
		a:float("+" .. r.amount .. " 🃏", Theme.color.text, 0.8)
	end
end

-- Aplica os resultados; golpes repetidos no mesmo alvo saem com um pequeno intervalo.
function CombatScreen.applyResults(self: any, results: { any }, speed: number)
	local hitNow: { [string]: boolean } = {}
	for _, r in results do
		local key = r.side .. r.id
		if hitNow[key] then
			task.wait(0.2 / speed)
			hitNow = {}
		end
		hitNow[key] = true
		self:applyResult(r)
	end
end

-- Alvos distintos atingidos por dano nesta ação.
local function damagedTargets(arena: any, results: { any }): { any }
	local seen: { [string]: boolean } = {}
	local out = {}
	for _, r in results do
		local key = r.side .. r.id
		if r.kind == "Damage" and not seen[key] then
			seen[key] = true
			local a = arena:actorOf(r)
			if a then
				table.insert(out, a)
			end
		end
	end
	return out
end

function CombatScreen.playAction(self: any, a: any, speed: number)
	local arena = self.arena
	local function wait(seconds: number)
		task.wait(seconds / speed)
	end
	local actor = arena:actorOf(a.actor)

	if a.kind == "EnemyTurn" then
		Fx.banner(self.overlay, "Turno dos inimigos", Theme.color.bad)
		wait(0.6)
	elseif a.kind == "NewTurn" then
		Fx.banner(self.overlay, "Turno " .. tostring(a.turn), Theme.color.good)
		wait(0.35)
	elseif a.kind == "Card" then
		local def = Cards.get(a.card)
		if actor then
			actor:float(Cards.nameFor(def, a.upgraded), Theme.color.highlight, 0.8)
		end
		local targets = damagedTargets(arena, a.results)
		if def.kind == "Attack" and actor and #targets > 0 then
			-- Aponta o orbe para o (primeiro) alvo e dispara um projétil em cada um.
			local from = Heroes.castAt(actor, targets[1]:center(), speed)
			local color = spellColor(a.card)
			local big = def.cost >= 2
			for i, t in targets do
				if i < #targets then
					task.spawn(
						arena.projectile,
						arena,
						from,
						t:center(),
						color,
						0.3 / speed,
						if big then 1.4 else 1
					)
				else
					arena:projectile(from, t:center(), color, 0.3 / speed, if big then 1.4 else 1)
				end
			end
		elseif actor then
			Heroes.channel(actor, speed)
		end
		self:applyResults(a.results, speed)
		wait(0.35)
	elseif a.kind == "Attack" then
		if actor then
			Monsters.attack(actor.kind, actor, arena:reach(actor), speed)
			if actor.heavy then
				arena:shake(0.8)
			end
		end
		self:applyResults(a.results, speed)
		wait(0.45)
	elseif a.kind == "Block" then
		if actor then
			Monsters.guard(actor, speed)
		end
		self:applyResults(a.results, speed)
		wait(0.35)
	elseif a.kind == "Debuff" then
		if actor then
			Monsters.curse(actor, speed)
			-- Nuvem de esporos/maldição voando até cada jogador.
			local color = actor.spore or Theme.color.status
			local from = actor:center()
			for _, r in a.results do
				local target = arena:actorOf(r)
				if target then
					task.spawn(arena.projectile, arena, from, target:center(), color, 0.35 / speed, 0.6)
				end
			end
			wait(0.35)
		end
		self:applyResults(a.results, speed)
		wait(0.35)
	elseif a.kind == "Burn" then
		if actor then
			arena:burst(actor:center(), Color3.fromRGB(255, 120, 30), 3)
		end
		self:applyResults(a.results, speed)
		wait(0.35)
	end
end

function CombatScreen.renderBottom(self: any, me: any, selDef: any)
	local root = self.bottom
	Widgets.clear(root)
	local combat = self.view.combat
	local bottom = Widgets.frame(root, {
		Size = UDim2.new(1, 0, 0, 290),
		Position = UDim2.new(0, 0, 1, -290),
		BackgroundColor3 = Theme.color.bg,
		BackgroundTransparency = 0.2,
	})
	local side = Widgets.frame(bottom, {
		Size = UDim2.fromOffset(230, 270),
		Position = UDim2.new(1, -240, 0, 10),
		BackgroundTransparency = 1,
	})
	Widgets.column(side, 10)

	if not (me and me.alive) then
		Widgets.label(bottom, "Você caiu. Se o grupo vencer, você volta com 1 de vida.", {
			Size = UDim2.new(1, -260, 0, 60),
			Position = UDim2.fromOffset(10, 20),
			TextSize = 24,
		})
		local reacts = Widgets.frame(bottom, {
			Size = UDim2.new(1, -260, 0, 100),
			Position = UDim2.fromOffset(10, 110),
			BackgroundTransparency = 1,
		})
		Widgets.row(reacts, 16)
		for i, emoji in Theme.REACTIONS do
			Widgets.button(reacts, emoji, function()
				self.remotes.React:FireServer(i)
			end, { Size = UDim2.fromOffset(100, 90), TextSize = 40, LayoutOrder = i })
		end
		return
	end

	Widgets.label(
		side,
		"⚡ " .. me.energy,
		{ Size = UDim2.fromOffset(220, 50), Font = Theme.fontBold, TextSize = 40 }
	)
	Widgets.label(side, string.format("Compra %d · Descarte %d", combat.pile.draw, combat.pile.discard), {
		Size = UDim2.fromOffset(220, 30),
		TextColor3 = Theme.color.muted,
		TextSize = 18,
	})
	Widgets.button(side, if me.skipped then "Esperando o grupo..." else "Pular", function()
		if not me.skipped then
			self.selected = nil
			self.remotes.Skip:FireServer()
		end
	end, {
		Size = UDim2.fromOffset(220, 90),
		BackgroundColor3 = if me.skipped then Theme.color.disabled else Theme.color.good,
		TextSize = 28,
	})

	-- Mão: com 7+ cartas elas se sobrepõem para caber sem invadir a coluna do "Pular".
	local hand = Widgets.frame(bottom, {
		Size = UDim2.new(0, HAND_WIDTH, 1, -20),
		Position = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
	})
	local cards = {}
	for _, c in combat.hand do
		if not self.hidden[c.uid] then
			table.insert(cards, c)
		end
	end
	local n = #cards
	local gap = if n > 1 then math.min(10, (HAND_WIDTH - n * CARD_WIDTH) / (n - 1)) else 10
	Widgets.row(hand, gap)
	for order, c in cards do
		local playable = not me.skipped and c.cost <= me.energy
		local cardButton = Widgets.card(hand, c.id, c.upgraded, function()
			if not playable then
				return
			end
			local def = Cards.get(c.id)
			if self.selected == c.uid then
				self.selected = nil
			elseif def.target == "None" then
				self.selected = c.uid
				self:play(nil)
				return
			else
				self.selected = c.uid
				self:sendAim(nil)
			end
			self:render()
		end, { playable = playable, selected = self.selected == c.uid, order = order })
		cardButton.ZIndex = if self.selected == c.uid then 5 else 1
	end

	local hint = if selDef and selDef.target == "Enemy"
		then "Toque num inimigo"
		elseif selDef and selDef.target == "Ally" then "Toque num aliado"
		else nil
	if hint then
		Widgets.label(root, hint, {
			Size = UDim2.new(1, 0, 0, 30),
			Position = UDim2.new(0, 0, 1, -322),
			TextColor3 = Theme.color.highlight,
			Font = Theme.fontBold,
		})
	end
end

return CombatScreen
