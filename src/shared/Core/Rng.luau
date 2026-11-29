--!strict
-- Gerador pseudoaleatório determinístico (LCG 32 bits), para testes reproduzíveis.

local MOD = 4294967296

local Rng = {}
Rng.__index = Rng

export type Rng = typeof(setmetatable({} :: { state: number }, Rng))

function Rng.new(seed: number): Rng
	return setmetatable({ state = math.floor(seed) % MOD }, Rng)
end

function Rng.next(self: Rng): number
	self.state = (self.state * 1664525 + 1013904223) % MOD
	return self.state
end

function Rng.int(self: Rng, min: number, max: number): number
	-- Usa os bits altos: os baixos de um LCG módulo 2^32 têm período curtíssimo.
	return min + (self:next() // 65536) % (max - min + 1)
end

function Rng.pick<T>(self: Rng, list: { T }): T
	return list[self:int(1, #list)]
end

function Rng.shuffle<T>(self: Rng, list: { T }): ()
	for i = #list, 2, -1 do
		local j = self:int(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

function Rng.weighted(self: Rng, weights: { [string]: number }): string
	local keys = {}
	local total = 0
	for k, w in weights do
		if w > 0 then
			table.insert(keys, k)
			total += w
		end
	end
	table.sort(keys)
	local roll = self:int(1, total)
	for _, k in keys do
		roll -= weights[k]
		if roll <= 0 then
			return k
		end
	end
	return keys[#keys]
end

return Rng
