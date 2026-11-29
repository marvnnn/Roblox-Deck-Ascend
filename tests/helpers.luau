--!strict
-- Utilitários de teste para montar combates com mão conhecida.

local Rng = require("../src/shared/Core/Rng")
local Combat = require("../src/shared/Core/Combat")

local H = {}

-- Jogador com baralho exatamente nas cartas dadas (uids = base + posição).
function H.player(id: number, cardIds: { string }, relics: { string }?, hp: number?)
	local deck = {}
	for i, cid in cardIds do
		table.insert(deck, { uid = id * 100 + i, id = cid, upgraded = false })
	end
	return {
		id = id,
		name = "P" .. id,
		hp = hp or 60,
		maxHp = 60,
		deck = deck,
		relics = relics or {},
	}
end

function H.rep(cardId: string, n: number): { string }
	local list = {}
	for _ = 1, n do
		table.insert(list, cardId)
	end
	return list
end

-- uid da primeira carta com esse id na mão do jogador.
function H.uidOf(combat: any, playerId: number, cardId: string): number
	for _, c in combat:getView(playerId).hand do
		if c.id == cardId then
			return c.uid
		end
	end
	error("carta não está na mão: " .. cardId)
end

function H.combat(setups: { any }, encounter: { string }, now: number?)
	return Combat.new(setups, encounter, Rng.new(1), now or 0)
end

return H
