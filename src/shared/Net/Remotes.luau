--!strict
-- RemoteEvents do jogo. O servidor cria; o cliente espera.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

-- Cliente → servidor (intenções).
Remotes.INBOUND = {
	"PlayCard", -- (uid: number, targetIndex: number?)
	"Skip", -- ()
	"Aim", -- (targetIndex: number?)
	"React", -- (emote: 1..4)
	"RpsThrow", -- (gesture: "Rock" | "Paper" | "Scissors")
	"ChooseReward", -- (cardId: string?)
	"ShopBuy", -- (kind: "Card" | "Relic" | "Remove", arg: number?)
	"LeaveShop", -- ()
	"Rest", -- (choice: "Heal" | "Upgrade", uid: number?)
}

-- Servidor → cliente.
Remotes.OUTBOUND = {
	"View", -- (view)
	"AimUpdate", -- (playerName: string, targetIndex: number?)
	"ReactUpdate", -- (playerName: string, emote: number)
}

local FOLDER = "Remotes"

function Remotes.server(): { [string]: RemoteEvent }
	local folder = ReplicatedStorage:FindFirstChild(FOLDER) or Instance.new("Folder")
	folder.Name = FOLDER
	folder.Parent = ReplicatedStorage
	local out = {}
	for _, list in { Remotes.INBOUND, Remotes.OUTBOUND } do
		for _, name in list do
			local ev = folder:FindFirstChild(name) :: RemoteEvent?
			if not ev then
				local created = Instance.new("RemoteEvent")
				created.Name = name
				created.Parent = folder
				ev = created
			end
			out[name] = ev :: RemoteEvent
		end
	end
	return out
end

function Remotes.client(): { [string]: RemoteEvent }
	local folder = ReplicatedStorage:WaitForChild(FOLDER)
	local out = {}
	for _, list in { Remotes.INBOUND, Remotes.OUTBOUND } do
		for _, name in list do
			out[name] = folder:WaitForChild(name) :: RemoteEvent
		end
	end
	return out
end

return Remotes
