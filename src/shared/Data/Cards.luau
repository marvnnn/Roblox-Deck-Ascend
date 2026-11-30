--!strict
-- Cartas do Mago.

local Types = require("../Core/Types")

type CardDef = Types.CardDef
type Effect = Types.Effect

local STATUS_NAME = { Weak = "Fraqueza", Vulnerable = "Vulnerável", Burn = "Queimadura" }

local function effectText(e: Effect): string
	local n = e.amount
	if e.kind == "Damage" then
		local s = "Causa " .. n .. " de dano"
		if e.hits and e.hits > 1 then
			s ..= " " .. e.hits .. " vezes"
		end
		if e.to == "AllEnemies" then
			s ..= " a todos os inimigos"
		end
		return s .. "."
	elseif e.kind == "Block" then
		if e.to == "Target" then
			return "Dá " .. n .. " de escudo a um aliado."
		elseif e.to == "AllAllies" then
			return "Todo o grupo ganha " .. n .. " de escudo."
		end
		return "Ganha " .. n .. " de escudo."
	elseif e.kind == "Heal" then
		if e.to == "AllAllies" then
			return "Cura " .. n .. " de todo o grupo."
		elseif e.to == "Target" then
			return "Cura " .. n .. " de um aliado."
		end
		return "Cura " .. n .. "."
	elseif e.kind == "Draw" then
		return "Compra " .. n .. (if n == 1 then " carta." else " cartas.")
	elseif e.kind == "Energy" then
		if e.to == "Target" then
			return "Um aliado ganha " .. n .. " de energia."
		end
		return "Ganha " .. n .. " de energia."
	else
		local s = "Aplica " .. n .. " de " .. STATUS_NAME[e.status :: string]
		if e.to == "AllEnemies" then
			s ..= " em todos os inimigos"
		end
		return s .. "."
	end
end

local function textOf(effects: { Effect }): string
	local parts = {}
	for _, e in effects do
		table.insert(parts, effectText(e))
	end
	return table.concat(parts, " ")
end

type Rarity = "Starter" | "Common" | "Uncommon" | "Rare" | "Legendary"

local function card(
	id: string,
	name: string,
	cost: number,
	kind: "Attack" | "Skill",
	target: "Enemy" | "Ally" | "None",
	rarity: Rarity,
	effects: { Effect }
): CardDef
	return {
		id = id,
		name = name,
		cost = cost,
		kind = kind,
		target = target,
		rarity = rarity,
		effects = effects,
		text = textOf(effects),
	}
end

-- Carta de grupo: só faz sentido com aliados, então só aparece no multiplayer.
local function coop(def: CardDef): CardDef
	def.coop = true
	return def
end

local function dmg(n: number, to: any, hits: number?): Effect
	return { kind = "Damage", amount = n, to = to, hits = hits }
end
local function blk(n: number, to: any): Effect
	return { kind = "Block", amount = n, to = to }
end
local function heal(n: number, to: any): Effect
	return { kind = "Heal", amount = n, to = to }
end
local function draw(n: number): Effect
	return { kind = "Draw", amount = n, to = "Self" }
end
local function energy(n: number, to: any): Effect
	return { kind = "Energy", amount = n, to = to }
end
local function status(s: Types.StatusId, n: number, to: any): Effect
	return { kind = "Status", status = s, amount = n, to = to }
end

local ALL: { CardDef } = {
	card("faisca", "Faísca", 1, "Attack", "Enemy", "Starter", { dmg(6, "Target") }),
	card("barreira_arcana", "Barreira Arcana", 1, "Skill", "None", "Starter", { blk(5, "Self") }),
	card("bola_de_fogo", "Bola de Fogo", 2, "Attack", "Enemy", "Starter", {
		dmg(10, "Target"),
		status("Burn", 2, "Target"),
	}),
	card("toque_gelido", "Toque Gélido", 1, "Attack", "Enemy", "Starter", {
		dmg(4, "Target"),
		status("Weak", 1, "Target"),
	}),
	card("chuva_de_brasas", "Chuva de Brasas", 2, "Attack", "None", "Common", { dmg(5, "AllEnemies") }),
	coop(card("escudo_compartilhado", "Escudo Compartilhado", 1, "Skill", "Ally", "Common", {
		blk(4, "Self"),
		blk(4, "Target"),
	})),
	card("estudo_rapido", "Estudo Rápido", 0, "Skill", "None", "Common", { draw(2) }),
	card("lanca_de_gelo", "Lança de Gelo", 2, "Attack", "Enemy", "Common", { dmg(12, "Target") }),
	card("fagulha_dupla", "Fagulha Dupla", 1, "Attack", "Enemy", "Common", { dmg(3, "Target", 2) }),
	coop(card("muralha_de_gelo", "Muralha de Gelo", 2, "Skill", "None", "Uncommon", { blk(8, "AllAllies") })),
	coop(card("transferir_mana", "Transferir Mana", 1, "Skill", "Ally", "Uncommon", { energy(2, "Target") })),
	card("incendiar", "Incendiar", 1, "Skill", "None", "Uncommon", { status("Burn", 3, "AllEnemies") }),
	coop(card("toque_curativo", "Toque Curativo", 1, "Skill", "Ally", "Uncommon", { heal(6, "Target") })),
	card(
		"marca_arcana",
		"Marca Arcana",
		1,
		"Skill",
		"Enemy",
		"Uncommon",
		{ status("Vulnerable", 2, "Target") }
	),
	card("meteoro", "Meteoro", 3, "Attack", "Enemy", "Rare", { dmg(24, "Target") }),
	card("tempestade_arcana", "Tempestade Arcana", 2, "Attack", "None", "Rare", {
		dmg(8, "AllEnemies"),
		draw(1),
	}),
	card("chama_da_fenix", "Chama da Fênix", 2, "Attack", "None", "Legendary", { dmg(20, "AllEnemies") }),
	card("dobra_do_tempo", "Dobra do Tempo", 1, "Skill", "None", "Legendary", { energy(3, "Self"), draw(3) }),
	card("egide_eterna", "Égide Eterna", 2, "Skill", "None", "Legendary", {
		blk(15, "AllAllies"),
		heal(5, "AllAllies"),
	}),
}

local byId: { [string]: CardDef } = {}
for _, def in ALL do
	byId[def.id] = def
end

local rewardPool: { string } = {}
local legendaries: { string } = {}
for _, def in ALL do
	if def.rarity == "Legendary" then
		table.insert(legendaries, def.id)
	elseif def.rarity ~= "Starter" then
		table.insert(rewardPool, def.id)
	end
end

local Cards = {}

Cards.ALL = ALL

-- stylua: ignore
Cards.STARTER_DECK = {
	"faisca", "faisca", "faisca", "faisca",
	"barreira_arcana", "barreira_arcana", "barreira_arcana", "barreira_arcana",
	"bola_de_fogo", "toque_gelido",
}

Cards.REWARD_POOL = rewardPool
Cards.LEGENDARIES = legendaries

function Cards.get(id: string): CardDef
	local def = byId[id]
	if not def then
		error("carta inexistente: " .. tostring(id))
	end
	return def
end

-- Efeitos de uma carta; melhorada: Damage/Block/Heal +3, Draw/Energy/Status +1.
function Cards.effectsFor(def: CardDef, upgraded: boolean): { Effect }
	if not upgraded then
		return def.effects
	end
	local out = {}
	for _, e in def.effects do
		local copy = table.clone(e)
		if e.kind == "Damage" or e.kind == "Block" or e.kind == "Heal" then
			copy.amount += 3
		else
			copy.amount += 1
		end
		table.insert(out, copy)
	end
	return out
end

function Cards.nameFor(def: CardDef, upgraded: boolean): string
	return if upgraded then def.name .. "+" else def.name
end

-- Texto de uma lista de efeitos (o cliente usa com o dano já recalculado pelos status).
Cards.describe = textOf

function Cards.textFor(def: CardDef, upgraded: boolean): string
	return textOf(Cards.effectsFor(def, upgraded))
end

return Cards
