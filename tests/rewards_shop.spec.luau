--!strict
local Rng = require("../src/shared/Core/Rng")
local Rewards = require("../src/shared/Core/Rewards")
local Shop = require("../src/shared/Core/Shop")
local Cards = require("../src/shared/Data/Cards")
local Relics = require("../src/shared/Data/Relics")

local function player(gold: number)
	return {
		id = 1,
		name = "P1",
		hp = 60,
		maxHp = 60,
		gold = gold,
		deck = { { uid = 1, id = "faisca", upgraded = false }, { uid = 2, id = "faisca", upgraded = false } },
		relics = {},
		legendaries = {},
	}
end

local function counter(start: number)
	local n = start
	return function(): number
		n += 1
		return n
	end
end

-- Estoque com uma carta Common de preço conhecido na posição 1.
local function stockWithCommon()
	local stock = Shop.generate(Rng.new(1), {})
	stock.cards[1] = { id = "lanca_de_gelo", price = 50, sold = false }
	return stock
end

return function(T)
	T.test("recompensa: 3 cartas distintas do pool, nunca lendária", function()
		for seed = 1, 100 do
			local choices = Rewards.cardChoices(Rng.new(seed))
			T.eq(#choices, 3)
			T.truthy(
				choices[1] ~= choices[2] and choices[1] ~= choices[3] and choices[2] ~= choices[3],
				"repetida"
			)
			for _, id in choices do
				T.truthy(table.find(Cards.REWARD_POOL, id) ~= nil, id)
			end
		end
	end)
	T.test("recompensa: lendárias são as 3", function()
		local l = Rewards.legendaryChoices(Rng.new(4))
		table.sort(l)
		local all = table.clone(Cards.LEGENDARIES)
		table.sort(all)
		T.eq(l, all)
	end)
	T.test("recompensa: ouro por tipo de nó", function()
		for seed = 1, 50 do
			local g = Rewards.gold(Rng.new(seed), "Fight")
			T.truthy(g >= 15 and g <= 25, "ouro " .. g)
		end
		T.eq(Rewards.gold(Rng.new(1), "Elite"), 35)
		T.eq(Rewards.gold(Rng.new(1), "Boss"), 0)
	end)
	T.test("recompensa: relíquia não possuída ou nil", function()
		local r = Rewards.relic(Rng.new(1), { "brasa_eterna" })
		T.truthy(r ~= nil and r ~= "brasa_eterna")
		T.eq(Rewards.relic(Rng.new(1), Relics.ALL), nil)
	end)
	T.test("loja: estoque com 4 cartas distintas e preços pela raridade", function()
		local stock = Shop.generate(Rng.new(3), {})
		T.eq(#stock.cards, 4)
		local seen = {}
		for _, item in stock.cards do
			T.truthy(not seen[item.id], "repetida")
			seen[item.id] = true
			local rarity = Cards.get(item.id).rarity
			T.eq(item.price, ({ Common = 50, Uncommon = 80, Rare = 140 } :: any)[rarity])
		end
		T.eq((stock.relic :: any).price, 120)
	end)
	T.test("loja: sem relíquia quando o jogador tem todas", function()
		T.eq(Shop.generate(Rng.new(3), Relics.ALL).relic, nil)
	end)
	T.test("loja: comprar carta gasta ouro e entra no baralho", function()
		local stock, p = stockWithCommon(), player(60)
		T.eq(Shop.buy(stock, p, { kind = "Card", index = 1 }, counter(10)), true)
		T.eq(p.gold, 10)
		T.eq(#p.deck, 3)
		T.eq(p.deck[3], { uid = 11, id = "lanca_de_gelo", upgraded = false })
		T.eq(stock.cards[1].sold, true)
	end)
	T.test("loja: item vendido não pode ser comprado de novo", function()
		local stock, p = stockWithCommon(), player(200)
		Shop.buy(stock, p, { kind = "Card", index = 1 }, counter(10))
		T.eq(select(2, Shop.buy(stock, p, { kind = "Card", index = 1 }, counter(20))), "Sold")
	end)
	T.test("loja: sem ouro não muda nada", function()
		local stock, p = stockWithCommon(), player(10)
		local ok, err = Shop.buy(stock, p, { kind = "Card", index = 1 }, counter(10))
		T.eq({ ok, err }, { false, "NoGold" })
		T.eq(p.gold, 10)
		T.eq(#p.deck, 2)
		T.eq(stock.cards[1].sold, false)
	end)
	T.test("loja: comprar relíquia", function()
		local stock, p = Shop.generate(Rng.new(3), {}), player(200)
		local id = (stock.relic :: any).id
		T.eq(Shop.buy(stock, p, { kind = "Relic" }, counter(10)), true)
		T.eq(p.relics, { id })
		T.eq(p.gold, 80)
	end)
	T.test("relíquia: pegar frasco vital dá +8 de vida máxima e cura 8", function()
		local p = player(0)
		p.hp = 50
		Rewards.grantRelic(p, "frasco_vital")
		T.eq(p.maxHp, 68)
		T.eq(p.hp, 58)
		T.eq(p.relics, { "frasco_vital" })
	end)
	T.test("loja: comprar frasco vital aplica o efeito", function()
		local stock, p = stockWithCommon(), player(200)
		stock.relic = { id = "frasco_vital", price = 120, sold = false }
		Shop.buy(stock, p, { kind = "Relic" }, counter(10))
		T.eq(p.maxHp, 68)
	end)
	T.test("loja: remoção só uma vez", function()
		local stock, p = stockWithCommon(), player(200)
		T.eq(Shop.buy(stock, p, { kind = "Remove", uid = 1 }, counter(10)), true)
		T.eq(#p.deck, 1)
		T.eq(p.gold, 125)
		T.eq(select(2, Shop.buy(stock, p, { kind = "Remove", uid = 2 }, counter(10))), "RemovalUsed")
	end)
	T.test("loja: remover carta que não está no baralho", function()
		local stock, p = stockWithCommon(), player(200)
		T.eq(select(2, Shop.buy(stock, p, { kind = "Remove", uid = 99 }, counter(10))), "NotInDeck")
		T.eq(p.gold, 200)
	end)
	T.test("loja: índice de carta inválido", function()
		local stock, p = stockWithCommon(), player(200)
		T.eq(select(2, Shop.buy(stock, p, { kind = "Card", index = 9 }, counter(10))), "BadItem")
	end)
end
