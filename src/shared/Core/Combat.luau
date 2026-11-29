--!strict
-- Uma luta: jogadores (1–4) contra um encontro de inimigos.
-- Tudo aqui roda no servidor; o cliente só recebe getView().

local Types = require("./Types")
local Rng = require("./Rng")
local Deck = require("./Deck")
local Cards = require("../Data/Cards")
local Enemies = require("../Data/Enemies")
local Config = require("../Data/Config")

type CardInstance = Types.CardInstance
type Effect = Types.Effect
type Intent = Types.Intent

export type PlayerSetup = {
	id: number,
	name: string,
	hp: number,
	maxHp: number,
	deck: { CardInstance },
	relics: { string },
}

export type CombatResult = "Ongoing" | "Victory" | "Defeat"

type Statuses = { [string]: number }

type Fighter = {
	hp: number,
	maxHp: number,
	block: number,
	statuses: Statuses,
	alive: boolean,
}

export type CombatPlayer = Fighter & {
	id: number,
	name: string,
	energy: number,
	skipped: boolean,
	deck: Deck.Deck,
	relics: { [string]: boolean },
	lastActionAt: number,
}

export type CombatEnemy = Fighter & {
	index: number,
	id: string,
	name: string,
	intentIndex: number,
	pattern: { Intent },
}

local Combat = {}
Combat.__index = Combat

export type Combat = typeof(setmetatable(
	{} :: {
		players: { CombatPlayer },
		enemies: { CombatEnemy },
		result: CombatResult,
		turn: number,
		turnStartedAt: number,
		rng: Rng.Rng,
	},
	Combat
))

local function relicSet(list: { string }): { [string]: boolean }
	local set = {}
	for _, id in list do
		set[id] = true
	end
	return set
end

function Combat.new(setups: { PlayerSetup }, encounter: { string }, rng: Rng.Rng, now: number): Combat
	local hpMult = 1 + Config.ENEMY_HP_PER_EXTRA_PLAYER * (#setups - 1)
	local anyEye = false
	local players: { CombatPlayer } = {}
	for _, s in setups do
		local relics = relicSet(s.relics)
		anyEye = anyEye or relics.olho_arcano == true
		local p: CombatPlayer = {
			id = s.id,
			name = s.name,
			hp = s.hp,
			maxHp = s.maxHp,
			block = if relics.capa_de_nevoa then 6 else 0,
			statuses = {},
			alive = s.hp > 0,
			energy = Config.ENERGY_PER_TURN + (if relics.brasa_eterna then 1 else 0),
			skipped = false,
			deck = Deck.new(s.deck, rng),
			relics = relics,
			lastActionAt = now,
		}
		p.deck:draw(Config.DRAW_PER_TURN + (if relics.grimorio_antigo then 2 else 0))
		table.insert(players, p)
	end

	local enemies: { CombatEnemy } = {}
	for i, id in encounter do
		local def = Enemies.get(id)
		local maxHp = math.floor(def.hp * hpMult)
		table.insert(enemies, {
			index = i,
			id = def.id,
			name = def.name,
			hp = maxHp,
			maxHp = maxHp,
			block = 0,
			statuses = if anyEye then { Vulnerable = 1 } else {},
			alive = true,
			intentIndex = 1,
			pattern = def.pattern,
		})
	end

	return setmetatable({
		players = players,
		enemies = enemies,
		result = "Ongoing" :: CombatResult,
		turn = 1,
		turnStartedAt = now,
		rng = rng,
	}, Combat)
end

function Combat.findPlayer(self: Combat, playerId: number): CombatPlayer?
	for _, p in self.players do
		if p.id == playerId then
			return p
		end
	end
	return nil
end

-- Golpe único: Weak do atacante, Vulnerable do alvo, escudo absorve primeiro.
local function hit(attacker: Statuses, target: Fighter, base: number): ()
	local amount = base
	if (attacker.Weak or 0) > 0 then
		amount = math.floor(amount * Config.WEAK_MULT)
	end
	if (target.statuses.Vulnerable or 0) > 0 then
		amount = math.floor(amount * Config.VULNERABLE_MULT)
	end
	local absorbed = math.min(target.block, amount)
	target.block -= absorbed
	target.hp -= amount - absorbed
	if target.hp <= 0 then
		target.hp = 0
		target.alive = false
	end
end
Combat._hit = hit

function Combat.checkEnd(self: Combat): ()
	if self.result ~= "Ongoing" then
		return
	end
	local enemyAlive = false
	for _, e in self.enemies do
		enemyAlive = enemyAlive or e.alive
	end
	if not enemyAlive then
		self.result = "Victory"
		for _, p in self.players do
			if not p.alive then
				p.alive = true
				p.hp = 1
			end
		end
		return
	end
	local playerAlive = false
	for _, p in self.players do
		playerAlive = playerAlive or p.alive
	end
	if not playerAlive then
		self.result = "Defeat"
	end
end

local function findInHand(p: CombatPlayer, uid: number): CardInstance?
	for _, c in p.deck:getHand() do
		if c.uid == uid then
			return c
		end
	end
	return nil
end

function Combat.playCard(
	self: Combat,
	playerId: number,
	uid: number,
	targetIndex: number?,
	now: number
): (boolean, string?)
	if self.result ~= "Ongoing" then
		return false, "Ended"
	end
	local p = self:findPlayer(playerId)
	if not p then
		return false, "UnknownPlayer"
	end
	if not p.alive then
		return false, "Dead"
	end
	if p.skipped then
		return false, "Skipped"
	end
	local card = findInHand(p, uid)
	if not card then
		return false, "NotInHand"
	end
	local def = Cards.get(card.id)
	if def.cost > p.energy then
		return false, "NoEnergy"
	end

	local enemyTarget: CombatEnemy? = nil
	local allyTarget: CombatPlayer? = nil
	if def.target == "Enemy" then
		local e = if targetIndex then self.enemies[targetIndex] else nil
		if not e or not e.alive then
			return false, "BadTarget"
		end
		enemyTarget = e
	elseif def.target == "Ally" then
		local a = if targetIndex then self.players[targetIndex] else nil
		if not a or not a.alive then
			return false, "BadTarget"
		end
		allyTarget = a
	end

	p.deck:takeFromHand(uid)
	p.energy -= def.cost
	p.lastActionAt = now

	for _, e in Cards.effectsFor(def, card.upgraded) do
		self:applyEffect(p, e, enemyTarget, allyTarget)
	end

	p.deck:discard(card)
	self:checkEnd()
	return true, nil
end

function Combat.applyEffect(
	self: Combat,
	p: CombatPlayer,
	e: Effect,
	enemyTarget: CombatEnemy?,
	allyTarget: CombatPlayer?
): ()
	-- Lista de alvos do efeito.
	local targets: { any } = {}
	if e.to == "Self" then
		targets = { p }
	elseif e.to == "Target" then
		targets = { enemyTarget or allyTarget }
	elseif e.to == "AllEnemies" then
		for _, en in self.enemies do
			if en.alive then
				table.insert(targets, en)
			end
		end
	elseif e.to == "AllAllies" then
		for _, ally in self.players do
			if ally.alive then
				table.insert(targets, ally)
			end
		end
	end

	for _, t in targets do
		if e.kind == "Damage" then
			for _ = 1, e.hits or 1 do
				if t.alive then
					hit(p.statuses, t, e.amount)
				end
			end
		elseif e.kind == "Block" then
			t.block += e.amount
		elseif e.kind == "Heal" then
			t.hp = math.min(t.maxHp, t.hp + e.amount)
		elseif e.kind == "Energy" then
			t.energy += e.amount
		elseif e.kind == "Draw" then
			t.deck:draw(e.amount)
		elseif e.kind == "Status" then
			local s = e.status :: string
			t.statuses[s] = (t.statuses[s] or 0) + e.amount
		end
	end
end

function Combat.getResult(self: Combat): CombatResult
	return self.result
end

function Combat.getFinalHp(self: Combat): { [number]: number }
	local out = {}
	for _, p in self.players do
		out[p.id] = p.hp
	end
	return out
end

function Combat.getView(self: Combat, forPlayerId: number)
	local players = {}
	for _, p in self.players do
		table.insert(players, {
			id = p.id,
			name = p.name,
			hp = p.hp,
			maxHp = p.maxHp,
			block = p.block,
			energy = p.energy,
			statuses = table.clone(p.statuses),
			alive = p.alive,
			skipped = p.skipped,
			handCount = #p.deck:getHand(),
		})
	end
	local enemies = {}
	for _, e in self.enemies do
		table.insert(enemies, {
			index = e.index,
			id = e.id,
			name = e.name,
			hp = e.hp,
			maxHp = e.maxHp,
			block = e.block,
			statuses = table.clone(e.statuses),
			alive = e.alive,
			intent = e.pattern[e.intentIndex],
		})
	end
	local hand = {}
	local pile = { draw = 0, discard = 0 }
	local me = self:findPlayer(forPlayerId)
	if me then
		for _, c in me.deck:getHand() do
			table.insert(hand, { uid = c.uid, id = c.id, upgraded = c.upgraded, cost = Cards.get(c.id).cost })
		end
		local counts = me.deck:counts()
		pile = { draw = counts.draw, discard = counts.discard }
	end
	return {
		turn = self.turn,
		result = self.result,
		players = players,
		enemies = enemies,
		hand = hand,
		pile = pile,
	}
end

export type CombatView = typeof(Combat.getView(({} :: any) :: Combat, 0))

return Combat
