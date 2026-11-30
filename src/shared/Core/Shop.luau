--!strict
-- Loja do mapa: cada jogador tem o próprio estoque e paga com o próprio Ouro.

local Types = require("./Types")
local Rng = require("./Rng")
local Rewards = require("./Rewards")
local Cards = require("../Data/Cards")
local Config = require("../Data/Config")

type RunPlayer = Types.RunPlayer

export type ShopItem = { id: string, price: number, sold: boolean }
export type ShopStock = { cards: { ShopItem }, relic: ShopItem?, removalUsed: boolean }
export type BuyItem = { kind: "Card", index: number } | { kind: "Relic" } | { kind: "Remove", uid: number }

local Shop = {}

function Shop.generate(rng: Rng.Rng, owned: { string }, solo: boolean?): ShopStock
	local cards = {}
	for _, id in Rewards.distinctCards(rng, 4, solo) do
		local rarity = Cards.get(id).rarity
		table.insert(cards, { id = id, price = (Config.PRICE :: any)[rarity], sold = false })
	end
	local relicId = Rewards.relic(rng, owned)
	return {
		cards = cards,
		relic = if relicId then { id = relicId, price = Config.PRICE.Relic, sold = false } else nil,
		removalUsed = false,
	}
end

function Shop.buy(
	stock: ShopStock,
	player: RunPlayer,
	item: BuyItem,
	nextUid: () -> number
): (boolean, string?)
	if item.kind == "Card" then
		local entry = stock.cards[item.index]
		if not entry then
			return false, "BadItem"
		end
		if entry.sold then
			return false, "Sold"
		end
		if player.gold < entry.price then
			return false, "NoGold"
		end
		player.gold -= entry.price
		entry.sold = true
		table.insert(player.deck, { uid = nextUid(), id = entry.id, upgraded = false })
		return true, nil
	elseif item.kind == "Relic" then
		local entry = stock.relic
		if not entry then
			return false, "BadItem"
		end
		if entry.sold then
			return false, "Sold"
		end
		if player.gold < entry.price then
			return false, "NoGold"
		end
		player.gold -= entry.price
		entry.sold = true
		Rewards.grantRelic(player, entry.id)
		return true, nil
	elseif item.kind == "Remove" then
		if stock.removalUsed then
			return false, "RemovalUsed"
		end
		local index = nil
		for i, c in player.deck do
			if c.uid == item.uid then
				index = i
				break
			end
		end
		if not index then
			return false, "NotInDeck"
		end
		if player.gold < Config.PRICE.Remove then
			return false, "NoGold"
		end
		player.gold -= Config.PRICE.Remove
		table.remove(player.deck, index)
		stock.removalUsed = true
		return true, nil
	end
	return false, "BadItem"
end

return Shop
