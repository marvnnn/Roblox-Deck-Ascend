--!strict
local Rng = require("../src/shared/Core/Rng")
local MapGen = require("../src/shared/Core/MapGen")
local Vote = require("../src/shared/Core/Vote")
local Rps = require("../src/shared/Core/Rps")

local function has(list: { string }, v: string): boolean
	return table.find(list, v) ~= nil
end

local function sorted(list: { number }): { number }
	local c = table.clone(list)
	table.sort(c)
	return c
end

return function(T)
	T.test("mapa: estrutura fixa em 50 seeds", function()
		for seed = 1, 50 do
			local rows = MapGen.generate(Rng.new(seed)).rows
			T.eq(#rows, 7, "fileiras")
			T.eq(rows[1], { "Fight", "Fight" })
			T.truthy(has(rows[3], "Shop"), "fileira 3 sem loja")
			T.truthy(has(rows[4], "Elite"), "fileira 4 sem elite")
			T.eq(rows[6], { "Rest", "Fight" })
			T.eq(rows[7], { "Boss" })
			for r = 2, 5 do
				T.eq(#rows[r], 3, "fileira " .. r)
				for _, n in rows[r] do
					T.truthy(n ~= "Boss", "chefe fora do fim")
				end
			end
		end
	end)
	T.test("voto: maioria vence", function()
		T.eq(Vote.tally({ [1] = 2, [2] = 2, [3] = 1 }, 3).winner, 2)
	end)
	T.test("voto: empate lista os portais empatados", function()
		local r = Vote.tally({ [1] = 1, [2] = 2 }, 2)
		T.eq(r.winner, nil)
		T.eq(sorted(r.tied), { 1, 2 })
	end)
	T.test("voto: sem votos empata todos", function()
		local r = Vote.tally({}, 3)
		T.eq(r.winner, nil)
		T.eq(sorted(r.tied), { 1, 2, 3 })
	end)
	T.test("voto: voto fora das opções é ignorado", function()
		T.eq(Vote.tally({ [1] = 1, [2] = 7 }, 2).winner, 1)
	end)
	T.test("ppt: pedra vence tesoura", function()
		T.eq(Rps.resolve({ [1] = "Rock", [2] = "Scissors" }), { 2 })
	end)
	T.test("ppt: tesoura vence papel e papel vence pedra", function()
		T.eq(Rps.resolve({ [1] = "Scissors", [2] = "Paper" }), { 2 })
		T.eq(Rps.resolve({ [1] = "Rock", [2] = "Paper" }), { 1 })
	end)
	T.test("ppt: gestos iguais repetem", function()
		T.eq(Rps.resolve({ [1] = "Rock", [2] = "Rock" }), nil)
	end)
	T.test("ppt: três gestos repetem", function()
		T.eq(Rps.resolve({ [1] = "Rock", [2] = "Paper", [3] = "Scissors" }), nil)
	end)
	T.test("ppt: 2x2 elimina os dois perdedores", function()
		local out = Rps.resolve({ [1] = "Rock", [2] = "Rock", [3] = "Paper", [4] = "Paper" })
		T.eq(sorted(out :: { number }), { 1, 2 })
	end)
	T.test("voto: após eliminar um portal inteiro, vence o outro", function()
		local r = Vote.resolveStep({ [1] = 1, [2] = 1, [3] = 2, [4] = 2 }, { 1, 2 })
		T.eq(r.winner, 2)
	end)
	T.test("voto: eliminação parcial continua sem vencedor", function()
		local r = Vote.resolveStep({ [1] = 1, [2] = 2, [3] = 3 }, { 1 })
		T.eq(r.winner, nil)
		T.eq(r.votes, { [2] = 2, [3] = 3 })
	end)
	T.test("voto: votantes que saíram contam como eliminados", function()
		local r = Vote.resolveStep({ [1] = 1, [2] = 2 }, { 2 })
		T.eq(r.winner, 1)
	end)
end
