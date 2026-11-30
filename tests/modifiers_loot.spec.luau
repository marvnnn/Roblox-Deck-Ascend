--!strict
-- Dano mostrado (fraqueza/vulnerável), cartas de grupo só no multiplayer e saque da luta.
local Rng = require("../src/shared/Core/Rng")
local Rewards = require("../src/shared/Core/Rewards")
local Shop = require("../src/shared/Core/Shop")
local Combat = require("../src/shared/Core/Combat")
local Run = require("../src/shared/Core/Run")
local Cards = require("../src/shared/Data/Cards")

local function anyCoop(list: { string }): boolean
	for _, id in list do
		if Cards.get(id).coop then
			return true
		end
	end
	return false
end

return function(T)
	T.test("dano: sem status é o valor base", function()
		T.eq(Combat.damageFor(6, {}, {}), 6)
	end)
	T.test("dano: fraqueza do atacante reduz para 75% (arredonda para baixo)", function()
		T.eq(Combat.damageFor(6, { Weak = 1 }, {}), 4)
	end)
	T.test("dano: vulnerável no alvo aumenta 50%", function()
		T.eq(Combat.damageFor(6, {}, { Vulnerable = 2 }), 9)
	end)
	T.test("dano: os dois juntos na mesma ordem do combate", function()
		T.eq(Combat.damageFor(10, { Weak = 1 }, { Vulnerable = 1 }), 10) -- 7 -> 10
	end)
	T.test("dano: o combate usa o mesmo cálculo", function()
		local H = require("./helpers")
		local c = H.combat({ H.player(1, H.rep("faisca", 5)) }, { "lobo_sombrio" })
		c.players[1].statuses.Weak = 1
		c.enemies[1].statuses.Vulnerable = 1
		c:playCard(1, H.uidOf(c, 1, "faisca"), 1, 0)
		T.eq(c:getView(1).enemies[1].hp, 22 - Combat.damageFor(6, { Weak = 1 }, { Vulnerable = 1 }))
	end)

	T.test("intenção: mostra o dano base sem status", function()
		local H = require("./helpers")
		local c = H.combat({ H.player(1, H.rep("faisca", 5)) }, { "lobo_sombrio" })
		T.eq(c:getView(1).enemies[1].intent.damage, 6)
	end)
	T.test("intenção: vulnerável 1 acaba antes do ataque, então mostra o base", function()
		local H = require("./helpers")
		local c = H.combat({ H.player(1, H.rep("faisca", 5)) }, { "lobo_sombrio" })
		c.players[1].statuses.Vulnerable = 1
		T.eq(c:getView(1).enemies[1].intent.damage, 6)
		c:skip(1, 0)
		T.eq(c:getView(1).players[1].hp, 54) -- levou mesmo 6
	end)
	T.test("intenção: vulnerável 2 ainda vale no ataque (×1,5)", function()
		local H = require("./helpers")
		local c = H.combat({ H.player(1, H.rep("faisca", 5)) }, { "lobo_sombrio" })
		c.players[1].statuses.Vulnerable = 2
		T.eq(c:getView(1).enemies[1].intent.damage, 9)
		c:skip(1, 0)
		T.eq(c:getView(1).players[1].hp, 51)
	end)
	T.test("intenção: fraqueza no monstro reduz o dano mostrado e o real", function()
		local H = require("./helpers")
		local c = H.combat({ H.player(1, H.rep("faisca", 5)) }, { "lobo_sombrio" })
		c.enemies[1].statuses.Weak = 1
		T.eq(c:getView(1).enemies[1].intent.damage, 4)
		c:skip(1, 0)
		T.eq(c:getView(1).players[1].hp, 56)
	end)
	T.test("intenção: a definição do inimigo não é alterada", function()
		local H = require("./helpers")
		local Enemies = require("../src/shared/Data/Enemies")
		local c = H.combat({ H.player(1, H.rep("faisca", 5)) }, { "lobo_sombrio" })
		c.enemies[1].statuses.Weak = 1
		c:getView(1)
		T.eq((Enemies.get("lobo_sombrio").pattern[1] :: any).damage, nil)
	end)

	T.test("cartas de grupo: as que ajudam aliados são marcadas", function()
		T.truthy(Cards.get("escudo_compartilhado").coop, "escudo_compartilhado")
		T.truthy(Cards.get("transferir_mana").coop, "transferir_mana")
		T.truthy(Cards.get("toque_curativo").coop, "toque_curativo")
		T.truthy(Cards.get("muralha_de_gelo").coop, "muralha_de_gelo")
		T.eq(Cards.get("faisca").coop, nil)
	end)
	T.test("cartas de grupo: nunca aparecem como recompensa solo", function()
		for seed = 1, 200 do
			T.eq(anyCoop(Rewards.cardChoices(Rng.new(seed), true)), false)
		end
	end)
	T.test("cartas de grupo: aparecem no multiplayer", function()
		local seen = false
		for seed = 1, 200 do
			seen = seen or anyCoop(Rewards.cardChoices(Rng.new(seed), false))
		end
		T.truthy(seen, "nenhuma carta de grupo em 200 sorteios")
	end)
	T.test("cartas de grupo: nunca aparecem na loja solo", function()
		for seed = 1, 200 do
			local ids = {}
			for _, item in Shop.generate(Rng.new(seed), {}, true).cards do
				table.insert(ids, item.id)
			end
			T.eq(anyCoop(ids), false)
		end
	end)

	T.test("saque: depois da vitória a view mostra o que cada um ganhou", function()
		local run = Run.new({ { id = 1, name = "Ana" }, { id = 2, name = "Bia" } }, 5)
		local fight = nil
		for i, node in run:getPathOptions() do
			if node == "Fight" then
				fight = i
			end
		end
		T.truthy(fight, "sem luta na primeira etapa")
		run:choosePath(fight :: number, 0)
		local goldBefore = run:getView(1).me.gold;
		(_G :: any).__TEST = true
		run.combat:debugKillAll()
		run:onCombatEnded()
		local loot = run:getView(1).loot
		T.truthy(loot, "sem loot")
		T.eq(#loot, 2)
		T.eq(loot[1].name, "Ana")
		T.eq(loot[1].gold, run:getView(1).me.gold - goldBefore)
		T.eq(loot[1].cards, 3)
		T.eq(loot[1].relic, nil)
		T.eq(run:getView(1).loot ~= nil and run.phase, "Reward")
	end)
end
