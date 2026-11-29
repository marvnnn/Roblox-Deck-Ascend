--!strict
-- Gera o mapa de um andar: 7 fileiras; cada nó liga a todos os nós da fileira seguinte.

local Rng = require("./Rng")

export type NodeType = "Fight" | "Elite" | "Shop" | "Rest" | "Boss"
export type FloorMap = { rows: { { NodeType } } }

local WEIGHTS = { Fight = 60, Elite = 15, Rest = 15, Shop = 10 }

local MapGen = {}

local function randomRow(rng: Rng.Rng, forced: NodeType?): { NodeType }
	local row: { NodeType } = {}
	for i = 1, 3 do
		row[i] = rng:weighted(WEIGHTS) :: NodeType
	end
	if forced then
		row[rng:int(1, 3)] = forced
	end
	return row
end

function MapGen.generate(rng: Rng.Rng): FloorMap
	return {
		rows = {
			{ "Fight", "Fight" },
			randomRow(rng, nil),
			randomRow(rng, "Shop"),
			randomRow(rng, "Elite"),
			randomRow(rng, nil),
			{ "Rest", "Fight" },
			{ "Boss" },
		},
	}
end

return MapGen
