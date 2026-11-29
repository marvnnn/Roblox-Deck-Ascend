--!strict
-- Relíquias: itens passivos que ajudam o jogador durante a partida.

local Types = require("../Core/Types")

type RelicDef = Types.RelicDef

local DEFS: { RelicDef } = {
	{ id = "brasa_eterna", name = "Brasa Eterna", text = "+1 de energia no 1º turno de cada luta." },
	{
		id = "grimorio_antigo",
		name = "Grimório Antigo",
		text = "Compra +2 cartas no 1º turno de cada luta.",
	},
	{ id = "pedra_da_vigilia", name = "Pedra da Vigília", text = "Cura 6 ao vencer uma luta." },
	{ id = "capa_de_nevoa", name = "Capa de Névoa", text = "Começa cada luta com 6 de escudo." },
	{ id = "olho_arcano", name = "Olho Arcano", text = "Inimigos começam cada luta com 1 de Vulnerável." },
	{ id = "frasco_vital", name = "Frasco Vital", text = "Ao pegar: +8 de vida máxima e cura 8." },
}

local byId: { [string]: RelicDef } = {}
local ids: { string } = {}
for _, def in DEFS do
	byId[def.id] = def
	table.insert(ids, def.id)
end

local Relics = {}

Relics.ALL = ids

function Relics.get(id: string): RelicDef
	local def = byId[id]
	if not def then
		error("relíquia inexistente: " .. tostring(id))
	end
	return def
end

return Relics
