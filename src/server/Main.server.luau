--!strict
-- Ponto de entrada do servidor.

local Services = script.Parent.Services
local RoomBuilder = require(script.Parent.World.RoomBuilder)
local NetService = require(Services.NetService)
local PartyService = require(Services.PartyService)
local TowerService = require(Services.TowerService)

local lobby = RoomBuilder.buildLobby()
local remotes = NetService.start(TowerService.router :: any)
TowerService.start(remotes, lobby.spawn)
PartyService.start(lobby, TowerService.createRun, TowerService.isBusy)

print("[Roblox Deck Ascend] servidor pronto")
