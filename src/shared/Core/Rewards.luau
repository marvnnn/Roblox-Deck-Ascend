--!strict
-- Recompensas de luta: cartas, lendárias, ouro e relíquias.

local Types = require("./Types")
local Rng = require("./Rng")
local Cards = require("../Data/Cards")
local Relics = require("../Data/Relics")
local Config = require("../Data/Config")

type RunPlayer = Types.RunPlayer

local byRarity: { [string]: { string } } = {}
for _, id in Cards.REWARD_POOL do
	local r = Cards.get(id).rarity
	byRarity[r] = byRarity[r] or {}
	table.insert(byRarity[r], id)
end

local Rewards = {}

-- n cartas distintas do pool: raridade por RARITY_WEIGHTS, depois carta dessa raridade.
-- solo: tira as cartas de grupo (as que só ajudam aliados).
function Rewards.distinctCards(rng: Rng.Rng, n: number, solo: boolean?): { string }
	local out: { string } = {}
	while #out < n do
		local rarity = rng:weighted(Config.RARITY_WEIGHTS)
		local candidates = {}
		for _, id in byRarity[rarity] or {} do
			if not table.find(out, id) and not (solo and Cards.get(id).coop) then
				table.insert(candidates, id)
			end
		end
		if #candidates > 0 then
			table.insert(out, rng:pick(candidates))
		end
	end
	return out
end

function Rewards.cardChoices(rng: Rng.Rng, solo: boolean?): { string }
	return Rewards.distinctCards(rng, 3, solo)
end

function Rewards.legendaryChoices(rng: Rng.Rng): { string }
	local list = table.clone(Cards.LEGENDARIES)
	rng:shuffle(list)
	return list
end

function Rewards.gold(rng: Rng.Rng, node: string): number
	if node == "Fight" then
		return rng:int(Config.GOLD_FIGHT[1], Config.GOLD_FIGHT[2])
	elseif node == "Elite" then
		return Config.GOLD_ELITE
	end
	return 0
end

function Rewards.relic(rng: Rng.Rng, owned: { string }): string?
	local candidates = {}
	for _, id in Relics.ALL do
		if not table.find(owned, id) then
			table.insert(candidates, id)
		end
	end
	if #candidates == 0 then
		return nil
	end
	return rng:pick(candidates)
end

-- Entrega a relíquia e aplica efeitos "ao pegar".
function Rewards.grantRelic(player: RunPlayer, id: string): ()
	table.insert(player.relics, id)
	if id == "frasco_vital" then
		player.maxHp += 8
		player.hp = math.min(player.maxHp, player.hp + 8)
	end
end

return Rewards
