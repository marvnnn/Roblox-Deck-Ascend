--!strict
-- Inimigos do andar 1 (floresta).

local Types = require("../Core/Types")

type EnemyDef = Types.EnemyDef
type Intent = Types.Intent

local function atk(n: number, hits: number?): Intent
	return { kind = "Attack", amount = n, hits = hits or 1 }
end
local function blk(n: number): Intent
	return { kind = "Block", amount = n }
end
local function debuff(s: "Weak" | "Vulnerable", n: number): Intent
	return { kind = "Debuff", status = s, amount = n }
end

local ALL: { EnemyDef } = {
	{ id = "lobo_sombrio", name = "Lobo Sombrio", hp = 22, pattern = { atk(6), atk(3, 2) } },
	{ id = "cogumelo_toxico", name = "Cogumelo Tóxico", hp = 18, pattern = { debuff("Weak", 1), atk(5) } },
	{ id = "goblin_lanceiro", name = "Goblin Lanceiro", hp = 26, pattern = { atk(8), blk(6), atk(5) } },
	{ id = "espirito_do_musgo", name = "Espírito do Musgo", hp = 20, pattern = { blk(5), atk(4, 2) } },
	{ id = "ent_furioso", name = "Ent Furioso", hp = 60, pattern = { atk(12), blk(10), atk(4, 3) } },
	{
		id = "guardia_corrompida",
		name = "Guardiã Corrompida",
		hp = 120,
		pattern = { atk(10), debuff("Vulnerable", 2), atk(6, 2), blk(15), atk(18) },
	},
}

local byId: { [string]: EnemyDef } = {}
for _, def in ALL do
	byId[def.id] = def
end

local Enemies = {}

Enemies.ALL = ALL

Enemies.ENCOUNTERS = {
	Fight = {
		{ "lobo_sombrio", "cogumelo_toxico" },
		{ "goblin_lanceiro" },
		{ "espirito_do_musgo", "lobo_sombrio" },
		{ "goblin_lanceiro", "cogumelo_toxico" },
	},
	Elite = { { "ent_furioso" } },
	Boss = { { "guardia_corrompida" } },
}

function Enemies.get(id: string): EnemyDef
	local def = byId[id]
	if not def then
		error("inimigo inexistente: " .. tostring(id))
	end
	return def
end

return Enemies
