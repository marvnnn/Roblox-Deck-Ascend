--!strict
-- Pedra, papel e tesoura para desempatar portais.

export type Gesture = "Rock" | "Paper" | "Scissors"

local BEATS: { [string]: string } = { Rock = "Scissors", Scissors = "Paper", Paper = "Rock" }

local Rps = {}

Rps.GESTURES = { "Rock", "Paper", "Scissors" } :: { Gesture }

-- Exatamente dois gestos: devolve quem fez o perdedor. Um só ou os três: nil (repetir).
function Rps.resolve(throws: { [number]: Gesture }): { number }?
	local seen: { [string]: boolean } = {}
	local kinds = {}
	for _, g in throws do
		if not seen[g] then
			seen[g] = true
			table.insert(kinds, g)
		end
	end
	if #kinds ~= 2 then
		return nil
	end
	local loser = if BEATS[kinds[1]] == kinds[2] then kinds[2] else kinds[1]
	local out = {}
	for playerId, g in throws do
		if g == loser then
			table.insert(out, playerId)
		end
	end
	table.sort(out)
	return out
end

return Rps
