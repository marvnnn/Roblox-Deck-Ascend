--!strict
-- Pilhas de compra, mão e descarte de um jogador durante uma luta.

local Types = require("./Types")
local Rng = require("./Rng")

type CardInstance = Types.CardInstance

local Config = require("../Data/Config")

local HAND_MAX = Config.HAND_MAX

local Deck = {}
Deck.__index = Deck

export type Deck = typeof(setmetatable(
	{} :: { drawPile: { CardInstance }, hand: { CardInstance }, discardPile: { CardInstance }, rng: Rng.Rng },
	Deck
))

function Deck.new(cards: { CardInstance }, rng: Rng.Rng): Deck
	local drawPile = table.clone(cards)
	rng:shuffle(drawPile)
	return setmetatable({ drawPile = drawPile, hand = {}, discardPile = {}, rng = rng }, Deck)
end

function Deck.draw(self: Deck, n: number): { CardInstance }
	local drawn = {}
	for _ = 1, n do
		if #self.hand >= HAND_MAX then
			break
		end
		if #self.drawPile == 0 then
			if #self.discardPile == 0 then
				break
			end
			self.drawPile = self.discardPile
			self.discardPile = {}
			self.rng:shuffle(self.drawPile)
		end
		local card = table.remove(self.drawPile) :: CardInstance
		table.insert(self.hand, card)
		table.insert(drawn, card)
	end
	return drawn
end

function Deck.getHand(self: Deck): { CardInstance }
	return self.hand
end

function Deck.takeFromHand(self: Deck, uid: number): CardInstance?
	for i, card in self.hand do
		if card.uid == uid then
			return table.remove(self.hand, i)
		end
	end
	return nil
end

function Deck.discard(self: Deck, card: CardInstance): ()
	table.insert(self.discardPile, card)
end

function Deck.discardHand(self: Deck): ()
	for _, card in self.hand do
		table.insert(self.discardPile, card)
	end
	self.hand = {}
end

function Deck.counts(self: Deck): { draw: number, discard: number, hand: number }
	return { draw = #self.drawPile, discard = #self.discardPile, hand = #self.hand }
end

return Deck
