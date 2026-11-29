--!strict
-- Forma grupos na plataforma "Portal da Torre" do lobby.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Data.Config)
local RoomBuilder = require(script.Parent.Parent.World.RoomBuilder)

local PartyService = {}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

function PartyService.start(
	lobby: RoomBuilder.Lobby,
	onPartyFormed: (players: { Player }) -> (),
	isBusy: (Player) -> boolean
): ()
	-- Zona de detecção: a plataforma estendida para cima.
	local zone = Instance.new("Part")
	zone.Name = "ZonaPortal"
	zone.Anchored = true
	zone.CanCollide = false
	zone.CanQuery = false
	zone.Transparency = 1
	zone.Size = lobby.pad.Size + Vector3.new(0, 10, 0)
	zone.CFrame = lobby.pad.CFrame + Vector3.new(0, 5, 0)
	zone.Parent = lobby.folder

	local queue: { Player } = {}
	local countdownEndsAt: number? = nil

	task.spawn(function()
		while true do
			task.wait(0.25)
			-- Atualiza a fila mantendo a ordem de chegada.
			local onPad: { [Player]: boolean } = {}
			for _, player in Players:GetPlayers() do
				local root = rootOf(player)
				if root and not isBusy(player) and RoomBuilder.contains(zone, root.Position) then
					onPad[player] = true
				end
			end
			local kept = {}
			for _, player in queue do
				if onPad[player] then
					table.insert(kept, player)
					onPad[player] = nil
				end
			end
			for player in onPad do
				table.insert(kept, player)
			end
			queue = kept

			if #queue == 0 then
				countdownEndsAt = nil
				lobby.padLabel.Text = "Portal da Torre\nFique aqui para entrar"
				continue
			end
			local now = os.clock()
			countdownEndsAt = countdownEndsAt or (now + Config.LOBBY_COUNTDOWN)
			local left = math.max(0, math.ceil((countdownEndsAt :: number) - now))
			lobby.padLabel.Text = string.format(
				"Entrando na torre em %d s\n%d/%d jogadores",
				left,
				math.min(#queue, Config.MAX_PARTY),
				Config.MAX_PARTY
			)
			if now >= (countdownEndsAt :: number) then
				local party = {}
				for i = 1, math.min(#queue, Config.MAX_PARTY) do
					table.insert(party, queue[i])
				end
				queue = {}
				countdownEndsAt = nil
				local ok, err = pcall(onPartyFormed, party)
				if not ok then
					warn("[PartyService] " .. tostring(err))
				end
			end
		end
	end)
end

return PartyService
