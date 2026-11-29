--!strict
local H = require("./helpers")

local LOBO = { "lobo_sombrio" }

local function enemy(c: any, i: number)
	return c:getView(0).enemies[i]
end

local function me(c: any, pid: number)
	for _, p in c:getView(pid).players do
		if p.id == pid then
			return p
		end
	end
	error("sem jogador")
end

return function(T)
	T.test("combate: faísca tira 6 e gasta 1 de energia", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 5)) }, LOBO)
		T.eq(c:playCard(1, H.uidOf(c, 1, "faisca"), 1, 0), true)
		T.eq(enemy(c, 1).hp, 16)
		T.eq(me(c, 1).energy, 2)
	end)
	T.test("combate: vulnerável multiplica por 1,5", function()
		local c = H.combat({ H.player(1, { "marca_arcana", "faisca", "faisca", "faisca", "faisca" }) }, LOBO)
		c:playCard(1, H.uidOf(c, 1, "marca_arcana"), 1, 0)
		c:playCard(1, H.uidOf(c, 1, "faisca"), 1, 0)
		T.eq(enemy(c, 1).hp, 13)
	end)
	T.test("combate: fraqueza no atacante reduz para 75%", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 5)) }, LOBO)
		c.players[1].statuses.Weak = 1
		c:playCard(1, H.uidOf(c, 1, "faisca"), 1, 0)
		T.eq(enemy(c, 1).hp, 18)
	end)
	T.test("combate: escudo do inimigo absorve primeiro", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 5)) }, LOBO)
		c.enemies[1].block = 5
		c:playCard(1, H.uidOf(c, 1, "faisca"), 1, 0)
		T.eq(enemy(c, 1).block, 0)
		T.eq(enemy(c, 1).hp, 21)
	end)
	T.test("combate: fagulha dupla bate 2 vezes", function()
		local c = H.combat({ H.player(1, H.rep("fagulha_dupla", 5)) }, LOBO)
		c:playCard(1, H.uidOf(c, 1, "fagulha_dupla"), 1, 0)
		T.eq(enemy(c, 1).hp, 16)
	end)
	T.test("combate: chuva de brasas atinge todos os inimigos", function()
		local c = H.combat(
			{ H.player(1, H.rep("chuva_de_brasas", 5)) },
			{ "lobo_sombrio", "cogumelo_toxico" }
		)
		c:playCard(1, H.uidOf(c, 1, "chuva_de_brasas"), nil, 0)
		T.eq(enemy(c, 1).hp, 17)
		T.eq(enemy(c, 2).hp, 13)
		T.eq(me(c, 1).energy, 1)
	end)
	T.test("combate: escudo compartilhado em si mesmo dá 8", function()
		local c = H.combat({ H.player(1, H.rep("escudo_compartilhado", 5)) }, LOBO)
		c:playCard(1, H.uidOf(c, 1, "escudo_compartilhado"), 1, 0)
		T.eq(me(c, 1).block, 8)
	end)
	T.test("combate: transferir mana dá 2 de energia ao aliado", function()
		local c =
			H.combat({ H.player(1, H.rep("transferir_mana", 5)), H.player(2, H.rep("faisca", 5)) }, LOBO)
		c:playCard(1, H.uidOf(c, 1, "transferir_mana"), 2, 0)
		T.eq(me(c, 2).energy, 5)
		T.eq(me(c, 1).energy, 2)
	end)
	T.test("combate: cura não passa da vida máxima", function()
		local c = H.combat({ H.player(1, H.rep("toque_curativo", 5), nil, 58) }, LOBO)
		c:playCard(1, H.uidOf(c, 1, "toque_curativo"), 1, 0)
		T.eq(me(c, 1).hp, 60)
	end)
	T.test("combate: vida do inimigo escala com 2 jogadores", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 5)), H.player(2, H.rep("faisca", 5)) }, LOBO)
		T.eq(enemy(c, 1).maxHp, 35)
		T.eq(enemy(c, 1).hp, 35)
	end)
	T.test("combate: grimório antigo compra 7 no início", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 10), { "grimorio_antigo" }) }, LOBO)
		T.eq(#c:getView(1).hand, 7)
	end)
	T.test("combate: brasa eterna dá 4 de energia no início", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 5), { "brasa_eterna" }) }, LOBO)
		T.eq(me(c, 1).energy, 4)
	end)
	T.test("combate: capa de névoa dá 6 de escudo no início", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 5), { "capa_de_nevoa" }) }, LOBO)
		T.eq(me(c, 1).block, 6)
	end)
	T.test("combate: olho arcano deixa inimigos vulneráveis", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 5), { "olho_arcano" }) }, LOBO)
		T.eq(enemy(c, 1).statuses.Vulnerable, 1)
	end)
	T.test("combate: carta jogada vai para o descarte", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 5)) }, LOBO)
		c:playCard(1, H.uidOf(c, 1, "faisca"), 1, 0)
		T.eq(c:getView(1).pile.discard, 1)
		T.eq(#c:getView(1).hand, 4)
	end)
	T.test("combate: matar o último inimigo é vitória na hora", function()
		local c = H.combat({ H.player(1, H.rep("meteoro", 5)) }, LOBO)
		c:playCard(1, H.uidOf(c, 1, "meteoro"), 1, 0)
		T.eq(c:getResult(), "Victory")
		T.eq(enemy(c, 1).alive, false)
	end)

	-- Review Focus 1: recusas sem alterar o estado.
	local function snapshot(c: any)
		return { c:getView(1), c:getView(2) }
	end
	local function refuses(name: string, prep: (any) -> (), call: (any) -> (boolean, string?), code: string)
		T.test("combate: recusa " .. name, function()
			local c = H.combat(
				{
					H.player(1, { "faisca", "meteoro", "transferir_mana", "faisca", "faisca" }),
					H.player(2, H.rep("faisca", 5)),
				},
				{ "lobo_sombrio", "cogumelo_toxico" }
			)
			prep(c)
			local before = snapshot(c)
			local ok, err = call(c)
			T.eq(ok, false)
			T.eq(err, code)
			T.eq(snapshot(c), before, "estado mudou")
		end)
	end
	refuses("combate terminado", function(c)
		c.result = "Victory"
	end, function(c)
		return c:playCard(1, H.uidOf(c, 1, "faisca"), 1, 0)
	end, "Ended")
	refuses("jogador desconhecido", function() end, function(c)
		return c:playCard(9, 101, 1, 0)
	end, "UnknownPlayer")
	refuses("jogador morto", function(c)
		c.players[1].alive = false
	end, function(c)
		return c:playCard(1, H.uidOf(c, 1, "faisca"), 1, 0)
	end, "Dead")
	refuses("depois de pular", function(c)
		c.players[1].skipped = true
	end, function(c)
		return c:playCard(1, H.uidOf(c, 1, "faisca"), 1, 0)
	end, "Skipped")
	refuses("carta fora da mão", function() end, function(c)
		return c:playCard(1, 999, 1, 0)
	end, "NotInHand")
	refuses("carta de outro jogador", function() end, function(c)
		return c:playCard(1, H.uidOf(c, 2, "faisca"), 1, 0)
	end, "NotInHand")
	refuses("sem energia", function(c)
		c.players[1].energy = 2
	end, function(c)
		return c:playCard(1, H.uidOf(c, 1, "meteoro"), 1, 0)
	end, "NoEnergy")
	refuses("alvo inexistente", function() end, function(c)
		return c:playCard(1, H.uidOf(c, 1, "faisca"), 5, 0)
	end, "BadTarget")
	refuses("sem alvo", function() end, function(c)
		return c:playCard(1, H.uidOf(c, 1, "faisca"), nil, 0)
	end, "BadTarget")
	refuses("alvo inimigo morto", function(c)
		c.enemies[2].alive = false
		c.enemies[2].hp = 0
	end, function(c)
		return c:playCard(1, H.uidOf(c, 1, "faisca"), 2, 0)
	end, "BadTarget")
	refuses("aliado morto", function(c)
		c.players[2].alive = false
	end, function(c)
		return c:playCard(1, H.uidOf(c, 1, "transferir_mana"), 2, 0)
	end, "BadTarget")
end
