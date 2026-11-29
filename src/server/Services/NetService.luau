--!strict
-- Liga os RemoteEvents de entrada a handlers, com limite de frequência e validação.
-- Pacote inválido ou excessivo é ignorado em silêncio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)
local Validate = require(Shared.Net.Validate)
local RateLimiter = require(Shared.Net.RateLimiter)

export type Router = {
	PlayCard: (Player, number, number?) -> (),
	Skip: (Player) -> (),
	Aim: (Player, number?) -> (),
	React: (Player, number) -> (),
	RpsThrow: (Player, string) -> (),
	ChooseReward: (Player, string?) -> (),
	ShopBuy: (Player, string, number?) -> (),
	LeaveShop: (Player) -> (),
	Rest: (Player, string, number?) -> (),
}

local MAX_UID = 1_000_000
local MAX_SLOT = 8

-- Validador por remote: recebe os argumentos crus e diz se são aceitáveis.
local VALIDATORS: { [string]: (...any) -> boolean } = {
	PlayCard = function(uid, target)
		return Validate.int(uid, 1, MAX_UID) and Validate.optionalInt(target, 1, MAX_SLOT)
	end,
	Skip = function()
		return true
	end,
	Aim = function(target)
		return Validate.optionalInt(target, 1, MAX_SLOT)
	end,
	React = function(emote)
		return Validate.int(emote, 1, 4)
	end,
	RpsThrow = function(gesture)
		return Validate.oneOf(gesture, { "Rock", "Paper", "Scissors" })
	end,
	ChooseReward = function(cardId)
		return cardId == nil or Validate.idString(cardId, 64)
	end,
	ShopBuy = function(kind, arg)
		return Validate.oneOf(kind, { "Card", "Relic", "Remove" }) and Validate.optionalInt(arg, 1, MAX_UID)
	end,
	LeaveShop = function()
		return true
	end,
	Rest = function(choice, uid)
		return Validate.oneOf(choice, { "Heal", "Upgrade" }) and Validate.optionalInt(uid, 1, MAX_UID)
	end,
}

local RATES: { [string]: number } = { PlayCard = 8, Aim = 5 }
local DEFAULT_RATE = 3

local NetService = {}

NetService.remotes = nil :: { [string]: RemoteEvent }?

function NetService.start(router: Router): { [string]: RemoteEvent }
	local remotes = Remotes.server()
	NetService.remotes = remotes
	local limiters: { RateLimiter.RateLimiter } = {}
	for _, name in Remotes.INBOUND do
		local rate = RATES[name] or DEFAULT_RATE
		local limiter = RateLimiter.new(rate, rate)
		table.insert(limiters, limiter)
		local validate = VALIDATORS[name]
		local handler = (router :: any)[name]
		remotes[name].OnServerEvent:Connect(function(player: Player, ...)
			if not limiter:allow(player.UserId, os.clock()) then
				return
			end
			local ok, valid = pcall(validate, ...)
			if not ok or not valid then
				return
			end
			local success, err = pcall(handler, player, ...)
			if not success then
				warn("[NetService] " .. name .. ": " .. tostring(err))
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		for _, l in limiters do
			l:forget(player.UserId)
		end
	end)
	return remotes
end

return NetService
