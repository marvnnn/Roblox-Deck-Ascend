--!strict
local Rng = require("../src/shared/Core/Rng")

return function(T)
	T.test("rng: primeiro next com seed 1", function()
		T.eq(Rng.new(1):next(), 1015568748)
	end)
	T.test("rng: mesma seed, mesma sequência", function()
		local a, b = Rng.new(7), Rng.new(7)
		for _ = 1, 5 do
			T.eq(a:int(1, 6), b:int(1, 6))
		end
	end)
	T.test("rng: int(1,2) não alterna de forma previsível", function()
		local r = Rng.new(1)
		local alternations = 0
		local prev = r:int(1, 2)
		for _ = 1, 40 do
			local v = r:int(1, 2)
			if v ~= prev then
				alternations += 1
			end
			prev = v
		end
		T.truthy(alternations < 40, "sempre alterna")
	end)
	T.test("rng: int com min == max", function()
		T.eq(Rng.new(3):int(3, 3), 3)
	end)
	T.test("rng: int dentro do intervalo", function()
		local r = Rng.new(9)
		for _ = 1, 200 do
			local v = r:int(2, 5)
			T.truthy(v >= 2 and v <= 5, "fora do intervalo")
		end
	end)
	T.test("rng: shuffle preserva elementos", function()
		local list = { 1, 2, 3, 4, 5, 6, 7, 8 }
		Rng.new(5):shuffle(list)
		local sorted = table.clone(list)
		table.sort(sorted)
		T.eq(sorted, { 1, 2, 3, 4, 5, 6, 7, 8 })
	end)
	T.test("rng: weighted só devolve chaves com peso", function()
		local r = Rng.new(11)
		for _ = 1, 100 do
			local k = r:weighted({ A = 1, B = 0, C = 3 })
			T.truthy(k == "A" or k == "C", "chave inválida " .. k)
		end
	end)
	T.test("rng: pick devolve elemento da lista", function()
		local v = Rng.new(2):pick({ "x", "y", "z" })
		T.truthy(v == "x" or v == "y" or v == "z")
	end)
end
