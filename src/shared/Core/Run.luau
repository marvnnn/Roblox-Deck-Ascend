--!strict
-- A partida de um grupo em um andar: caminho → nó (luta/loja/fogueira) → recompensa → ... → chefe.

local Types = require("./Types")
local Rng = require("./Rng")
local Combat = require("./Combat")
local MapGen = require("./MapGen")
local Rewards = require("./Rewards")
local Shop = require("./Shop")
local Cards = require("../Data/Cards")
local Enemies = require("../Data/Enemies")
local Config = require("../Data/Config")

type RunPlayer = Types.RunPlayer
type NodeType = MapGen.NodeType

export type Phase =
	"ChoosingPath"
	| "Combat"
	| "Reward"
	| "Shop"
	| "Rest"
	| "Victory"
	| "Defeat"
	| "Abandoned"

-- O que cada jogador ganhou na última luta vencida.
export type Loot = {
	id: number,
	name: string,
	gold: number,
	relic: string?,
	cards: number, -- quantas cartas para escolher
	legendary: boolean,
}

local Run = {}
Run.__index = Run

export type Run = typeof(setmetatable(
	{} :: {
		players: { RunPlayer },
		map: MapGen.FloorMap,
		row: number,
		phase: Phase,
		node: NodeType?,
		combat: Combat.Combat?,
		rng: Rng.Rng,
		uidCounter: number,
		choices: { [number]: { string } },
		done: { [number]: boolean },
		shops: { [number]: Shop.ShopStock },
		loot: { Loot }?,
	},
	Run
))

function Run.new(players: { { id: number, name: string } }, seed: number): Run
	local rng = Rng.new(seed)
	local self = setmetatable({
		players = {},
		map = MapGen.generate(rng),
		row = 0,
		phase = "ChoosingPath" :: Phase,
		node = nil,
		combat = nil,
		rng = rng,
		uidCounter = 0,
		choices = {},
		done = {},
		shops = {},
		loot = nil,
	}, Run)
	for _, info in players do
		local deck = {}
		for _, id in Cards.STARTER_DECK do
			table.insert(deck, { uid = self:nextUid(), id = id, upgraded = false })
		end
		table.insert(self.players, {
			id = info.id,
			name = info.name,
			hp = Config.MAGE_MAX_HP,
			maxHp = Config.MAGE_MAX_HP,
			gold = 0,
			deck = deck,
			relics = {},
			legendaries = {},
		})
	end
	return self
end

function Run.nextUid(self: Run): number
	self.uidCounter += 1
	return self.uidCounter
end

function Run.findPlayer(self: Run, playerId: number): RunPlayer?
	for _, p in self.players do
		if p.id == playerId then
			return p
		end
	end
	return nil
end

function Run.getPathOptions(self: Run): { NodeType }
	return self.map.rows[self.row + 1] or {}
end

function Run.advance(self: Run): ()
	self.combat = nil
	self.node = nil
	self.choices = {}
	self.done = {}
	self.shops = {}
	self.phase = "ChoosingPath"
end

function Run.choosePath(self: Run, optionIndex: number, now: number): (boolean, string?)
	if self.phase ~= "ChoosingPath" then
		return false, "WrongPhase"
	end
	local node = self:getPathOptions()[optionIndex]
	if not node then
		return false, "BadOption"
	end
	self.row += 1
	self.node = node
	self.done = {}
	if node == "Fight" or node == "Elite" or node == "Boss" then
		local encounter = self.rng:pick((Enemies.ENCOUNTERS :: any)[node])
		local setups = {}
		for _, p in self.players do
			table.insert(setups, {
				id = p.id,
				name = p.name,
				hp = p.hp,
				maxHp = p.maxHp,
				deck = p.deck,
				relics = p.relics,
			})
		end
		self.combat = Combat.new(setups, encounter, self.rng, now)
		self.phase = "Combat"
	elseif node == "Shop" then
		for _, p in self.players do
			self.shops[p.id] = Shop.generate(self.rng, p.relics, #self.players == 1)
		end
		self.phase = "Shop"
	else
		self.phase = "Rest"
	end
	return true, nil
end

function Run.onCombatEnded(self: Run): ()
	local combat = self.combat
	if self.phase ~= "Combat" or not combat or combat:getResult() == "Ongoing" then
		return
	end
	if combat:getResult() == "Defeat" then
		self.phase = "Defeat"
		return
	end
	local finalHp = combat:getFinalHp()
	local node = self.node :: NodeType
	local solo = #self.players == 1
	self.loot = {}
	for _, p in self.players do
		p.hp = finalHp[p.id] or p.hp
		if table.find(p.relics, "pedra_da_vigilia") then
			p.hp = math.min(p.maxHp, p.hp + 6)
		end
		local gold = Rewards.gold(self.rng, node)
		p.gold += gold
		local relic: string? = nil
		if node == "Elite" or node == "Boss" then
			relic = Rewards.relic(self.rng, p.relics)
			if relic then
				Rewards.grantRelic(p, relic)
			end
		end
		self.choices[p.id] = if node == "Boss"
			then Rewards.legendaryChoices(self.rng)
			else Rewards.cardChoices(self.rng, solo)
		-- O que cada um ganhou, para a tela de vitória do combate.
		table.insert(self.loot, {
			id = p.id,
			name = p.name,
			gold = gold,
			relic = relic,
			cards = #self.choices[p.id],
			legendary = node == "Boss",
		})
	end
	self.done = {}
	self.phase = "Reward"
end

-- Todos os jogadores presentes terminaram a etapa atual?
function Run.checkAllDone(self: Run): ()
	if #self.players == 0 then
		self.phase = "Abandoned"
		return
	end
	if self.phase ~= "Reward" and self.phase ~= "Shop" and self.phase ~= "Rest" then
		return
	end
	for _, p in self.players do
		if not self.done[p.id] then
			return
		end
	end
	if self.phase == "Reward" and self.node == "Boss" then
		self.phase = "Victory"
	else
		self:advance()
	end
end

function Run.chooseReward(self: Run, playerId: number, cardId: string?): (boolean, string?)
	if self.phase ~= "Reward" then
		return false, "WrongPhase"
	end
	local p = self:findPlayer(playerId)
	if not p then
		return false, "UnknownPlayer"
	end
	if self.done[playerId] then
		return false, "AlreadyChosen"
	end
	if cardId ~= nil then
		if not table.find(self.choices[playerId] or {}, cardId) then
			return false, "BadChoice"
		end
		table.insert(p.deck, { uid = self:nextUid(), id = cardId, upgraded = false })
		if Cards.get(cardId).rarity == "Legendary" then
			table.insert(p.legendaries, cardId)
		end
	end
	self.done[playerId] = true
	self:checkAllDone()
	return true, nil
end

function Run.shopBuy(self: Run, playerId: number, item: Shop.BuyItem): (boolean, string?)
	if self.phase ~= "Shop" then
		return false, "WrongPhase"
	end
	local p = self:findPlayer(playerId)
	local stock = self.shops[playerId]
	if not p or not stock then
		return false, "UnknownPlayer"
	end
	if self.done[playerId] then
		return false, "LeftShop"
	end
	return Shop.buy(stock, p, item, function()
		return self:nextUid()
	end)
end

function Run.leaveShop(self: Run, playerId: number): ()
	if self.phase ~= "Shop" or not self:findPlayer(playerId) then
		return
	end
	self.done[playerId] = true
	self:checkAllDone()
end

function Run.rest(self: Run, playerId: number, choice: "Heal" | "Upgrade", uid: number?): (boolean, string?)
	if self.phase ~= "Rest" then
		return false, "WrongPhase"
	end
	local p = self:findPlayer(playerId)
	if not p then
		return false, "UnknownPlayer"
	end
	if self.done[playerId] then
		return false, "AlreadyChosen"
	end
	if choice == "Heal" then
		p.hp = math.min(p.maxHp, p.hp + math.ceil(p.maxHp * Config.REST_HEAL_PCT))
	elseif choice == "Upgrade" then
		local card = nil
		for _, c in p.deck do
			if c.uid == uid then
				card = c
				break
			end
		end
		if not card then
			return false, "NotInDeck"
		end
		if card.upgraded then
			return false, "AlreadyUpgraded"
		end
		card.upgraded = true
	else
		return false, "BadChoice"
	end
	self.done[playerId] = true
	self:checkAllDone()
	return true, nil
end

function Run.removePlayer(self: Run, playerId: number): ()
	for i, p in self.players do
		if p.id == playerId then
			table.remove(self.players, i)
			break
		end
	end
	self.done[playerId] = nil
	self.choices[playerId] = nil
	self.shops[playerId] = nil
	if #self.players == 0 then
		self.phase = "Abandoned"
		return
	end
	if self.phase == "Combat" and self.combat then
		self.combat:removePlayer(playerId)
		self:onCombatEnded()
		return
	end
	self:checkAllDone()
end

-- Prazo das etapas de escolha: quem não terminou em CHOICE_SECONDS recebe a escolha padrão
-- (pular carta / primeira lendária, sair da loja, descansar), para ninguém travar o grupo.
function Run.tick(self: Run, now: number): ()
	local timed = self.phase == "Reward" or self.phase == "Shop" or self.phase == "Rest"
	local key = if timed then self.phase .. ":" .. self.row else nil
	local s = self :: any
	if s.timedKey ~= key then
		s.timedKey = key
		s.timedSince = now
		return
	end
	if not timed or now - s.timedSince < Config.CHOICE_SECONDS then
		return
	end
	for _, p in table.clone(self.players) do
		if not self.done[p.id] then
			if self.phase == "Reward" then
				local choices = self.choices[p.id] or {}
				self:chooseReward(p.id, if self.node == "Boss" then choices[1] else nil)
			elseif self.phase == "Shop" then
				self:leaveShop(p.id)
			elseif self.phase == "Rest" then
				self:rest(p.id, "Heal", nil)
			end
		end
	end
end

function Run.getView(self: Run, playerId: number)
	local me = self:findPlayer(playerId)
	local party = {}
	local waitingFor = {}
	for _, p in self.players do
		table.insert(party, { id = p.id, name = p.name, hp = p.hp, maxHp = p.maxHp })
		if
			(self.phase == "Reward" or self.phase == "Shop" or self.phase == "Rest") and not self.done[p.id]
		then
			table.insert(waitingFor, p.name)
		end
	end
	return {
		phase = self.phase,
		row = self.row,
		rowCount = #self.map.rows,
		node = self.node,
		options = if self.phase == "ChoosingPath" then self:getPathOptions() else nil,
		me = me,
		party = party,
		combat = if self.phase == "Combat" and self.combat then self.combat:getView(playerId) else nil,
		choices = if self.phase == "Reward" then self.choices[playerId] else nil,
		loot = if self.phase == "Reward" then self.loot else nil,
		chosen = if self.phase == "Reward"
				or self.phase == "Shop"
				or self.phase == "Rest"
			then self.done[playerId] == true
			else nil,
		shop = if self.phase == "Shop" then self.shops[playerId] else nil,
		waitingFor = waitingFor,
	}
end

return Run
