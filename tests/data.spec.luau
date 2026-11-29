--!strict
local Cards = require("../src/shared/Data/Cards")
local Enemies = require("../src/shared/Data/Enemies")
local Relics = require("../src/shared/Data/Relics")
local Config = require("../src/shared/Data/Config")

local function allIdsExist(list: { string }, getter: (string) -> any)
	for _, id in list do
		local ok = pcall(getter, id)
		if not ok then
			error("id inexistente: " .. id)
		end
	end
end

return function(T)
	T.test("data: ids de cartas únicos", function()
		local seen = {}
		for _, def in Cards.ALL do
			T.truthy(not seen[def.id], "duplicado " .. def.id)
			seen[def.id] = true
		end
	end)
	T.test("data: listas de cartas referenciam ids existentes", function()
		allIdsExist(Cards.STARTER_DECK, Cards.get)
		allIdsExist(Cards.REWARD_POOL, Cards.get)
		allIdsExist(Cards.LEGENDARIES, Cards.get)
	end)
	T.test("data: baralho inicial tem 10 cartas", function()
		T.eq(#Cards.STARTER_DECK, 10)
	end)
	T.test("data: 3 lendárias e pool sem lendárias", function()
		T.eq(#Cards.LEGENDARIES, 3)
		for _, id in Cards.REWARD_POOL do
			T.truthy(Cards.get(id).rarity ~= "Legendary" and Cards.get(id).rarity ~= "Starter", id)
		end
	end)
	T.test("data: efeito Target só em carta com alvo", function()
		for _, def in Cards.ALL do
			for _, e in def.effects do
				if e.to == "Target" then
					T.truthy(def.target ~= "None", def.id)
				end
			end
		end
	end)
	T.test("data: texto de toda carta não vazio", function()
		for _, def in Cards.ALL do
			T.truthy(#def.text > 0, def.id)
		end
	end)
	T.test("data: melhoria soma 3 ao dano", function()
		T.eq(Cards.effectsFor(Cards.get("faisca"), true)[1].amount, 9)
		T.eq(Cards.effectsFor(Cards.get("faisca"), false)[1].amount, 6)
	end)
	T.test("data: melhoria soma 1 à compra", function()
		T.eq(Cards.effectsFor(Cards.get("estudo_rapido"), true)[1].amount, 3)
	end)
	T.test("data: melhoria não altera a definição original", function()
		Cards.effectsFor(Cards.get("faisca"), true)
		T.eq(Cards.get("faisca").effects[1].amount, 6)
	end)
	T.test("data: Cards.get de id inexistente dá erro", function()
		T.eq(pcall(Cards.get, "nao_existe"), false)
	end)
	T.test("data: inimigos têm padrão e encontros válidos", function()
		for _, kind in { "Fight", "Elite", "Boss" } do
			for _, group in (Enemies.ENCOUNTERS :: any)[kind] do
				allIdsExist(group, Enemies.get)
			end
		end
		for _, def in Enemies.ALL do
			T.truthy(#def.pattern >= 1, def.id)
		end
		T.eq(Enemies.get("guardia_corrompida").hp, 120)
	end)
	T.test("data: 6 relíquias válidas", function()
		T.eq(#Relics.ALL, 6)
		allIdsExist(Relics.ALL, Relics.get)
	end)
	T.test("data: config com valores do plano", function()
		T.eq(Config.ENERGY_PER_TURN, 3)
		T.eq(Config.DRAW_PER_TURN, 5)
		T.eq(Config.HAND_MAX, 10)
		T.eq(Config.MAGE_MAX_HP, 60)
		T.eq(Config.AFK_SECONDS, 120)
		T.eq(Config.PRICE.Remove, 75)
	end)
end
