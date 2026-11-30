--!strict
-- Registro de ações do combate (o que o cliente anima).
local H = require("./helpers")

local LOBO = { "lobo_sombrio" }

local function kinds(log: { any }): string
	local out = {}
	for _, a in log do
		table.insert(out, a.kind)
	end
	return table.concat(out, ",")
end

return function(T)
	T.test("fx: carta de ataque registra autor, alvo, dano e vida restante", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 5)) }, LOBO)
		c:playCard(1, H.uidOf(c, 1, "faisca"), 1, 0)
		local log = c:drainLog()
		T.eq(#log, 1)
		local a = log[1]
		T.eq(a.kind, "Card")
		T.eq(a.card, "faisca")
		T.eq(a.actor.side, "Player")
		T.eq(a.actor.id, 1)
		T.eq(a.target.side, "Enemy")
		T.eq(a.target.id, 1)
		local r = a.results[1]
		T.eq(r.kind, "Damage")
		T.eq(r.side, "Enemy")
		T.eq(r.id, 1)
		T.eq(r.amount, 6)
		T.eq(r.hp, 16)
		T.eq(r.died, false)
		T.eq(#c:drainLog(), 0) -- esvaziou
	end)

	T.test("fx: escudo absorvido aparece separado do dano", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 5)) }, LOBO)
		c.enemies[1].block = 4
		c:playCard(1, H.uidOf(c, 1, "faisca"), 1, 0)
		local r = c:drainLog()[1].results[1]
		T.eq(r.amount, 2)
		T.eq(r.absorbed, 4)
		T.eq(r.block, 0)
	end)

	T.test("fx: golpe final marca morte", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 5)) }, LOBO)
		c.enemies[1].hp = 3
		c:playCard(1, H.uidOf(c, 1, "faisca"), 1, 0)
		local r = c:drainLog()[1].results[1]
		T.eq(r.died, true)
		T.eq(r.hp, 0)
	end)

	T.test("fx: escudo próprio registra Block no jogador", function()
		local c = H.combat({ H.player(1, H.rep("barreira_arcana", 5)) }, LOBO)
		c:playCard(1, H.uidOf(c, 1, "barreira_arcana"), nil, 0)
		local a = c:drainLog()[1]
		T.eq(a.target, nil)
		T.eq(a.results[1].kind, "Block")
		T.eq(a.results[1].side, "Player")
		T.eq(a.results[1].amount, 5)
		T.eq(a.results[1].block, 5)
	end)

	T.test("fx: fase dos inimigos registra turno, ataque em cada jogador e novo turno", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 10)), H.player(2, H.rep("faisca", 10)) }, LOBO)
		c:skip(1, 0)
		T.eq(#c:drainLog(), 0) -- ainda falta o jogador 2
		c:skip(2, 0)
		local log = c:drainLog()
		T.eq(kinds(log), "EnemyTurn,Attack,NewTurn")
		local atk = log[2]
		T.eq(atk.actor.side, "Enemy")
		T.eq(atk.actor.id, 1)
		T.eq(#atk.results, 2)
		T.eq(atk.results[1].id, 1)
		T.eq(atk.results[2].id, 2)
		T.eq(atk.results[1].amount, 6)
		T.eq(atk.results[1].hp, 54)
		T.eq(log[3].turn, 2)
	end)

	T.test("fx: queimadura vem antes do ataque", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 10)) }, LOBO)
		c.enemies[1].statuses.Burn = 2
		c:skip(1, 0)
		local log = c:drainLog()
		T.eq(kinds(log), "EnemyTurn,Burn,Attack,NewTurn")
		T.eq(log[2].results[1].amount, 2)
		T.eq(log[2].results[1].hp, 20)
	end)

	T.test("fx: escudo e fraqueza dos inimigos também são registrados", function()
		local c = H.combat({ H.player(1, H.rep("faisca", 10)) }, { "cogumelo_toxico", "espirito_do_musgo" })
		c:skip(1, 0)
		local log = c:drainLog()
		T.eq(kinds(log), "EnemyTurn,Debuff,Block,NewTurn")
		T.eq(log[2].results[1].kind, "Status")
		T.eq(log[2].results[1].status, "Weak")
		T.eq(log[3].results[1].kind, "Block")
		T.eq(log[3].results[1].side, "Enemy")
		T.eq(log[3].results[1].id, 2)
	end)
end
