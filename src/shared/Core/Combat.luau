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

-- Registro do que aconteceu, para o cliente animar.
-- side/id: "Player" + UserId, ou "Enemy" + índice do inimigo.
export type FxRef = { side: "Player" | "Enemy", id: number }
export type FxResult = {
	side: "Player" | "Enemy",
	id: number,
	kind: "Damage" | "Block" | "Heal" | "Status" | "Energy" | "Draw",
	amount: number,
	absorbed: number?,
	status: string?,
	hp: number, -- vida depois deste efeito
	block: number, -- escudo depois deste efeito
	died: boolean?,
}
export type FxAction = {
	kind: string, -- "Card" | "Attack" | "Block" | "Debuff" | "Burn" | "EnemyTurn" | "NewTurn"
	actor: FxRef?,
	target: FxRef?,
	card: string?,
	upgraded: boolean?,
	turn: number?,
	results: { FxResult },
}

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
		lastNow: number,
		rng: Rng.Rng,
		log: { FxAction },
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
		lastNow = now,
		rng = rng,
		log = {},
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
-- Retorna (vida perdida, escudo gasto).
-- Dano de um golpe depois dos status (Weak de quem ataca, Vulnerable do alvo).
-- O cliente usa a mesma conta para mostrar o valor real nas cartas e intenções.
function Combat.damageFor(base: number, attacker: Statuses?, target: Statuses?): number
	local amount = base
	if ((attacker or {}).Weak or 0) > 0 then
		amount = math.floor(amount * Config.WEAK_MULT)
	end
	if ((target or {}).Vulnerable or 0) > 0 then
		amount = math.floor(amount * Config.VULNERABLE_MULT)
	end
	return amount
end

local function hit(attacker: Statuses, target: Fighter, base: number): (number, number)
	local amount = Combat.damageFor(base, attacker, target.statuses)
	local absorbed = math.min(target.block, amount)
	target.block -= absorbed
	local before = target.hp
	target.hp -= amount - absorbed
	if target.hp <= 0 then
		target.hp = 0
		target.alive = false
	end
	return before - target.hp, absorbed
end
Combat._hit = hit

local function refOf(t: any): FxRef
	if t.index then
		return { side = "Enemy", id = t.index }
	end
	return { side = "Player", id = t.id }
end

local function result(t: any, kind: any, amount: number): FxResult
	local r = refOf(t)
	return { side = r.side, id = r.id, kind = kind, amount = amount, hp = t.hp, block = t.block }
end

-- Golpe que fica registrado nos resultados da ação.
local function loggedHit(action: FxAction, attacker: Statuses, target: Fighter, base: number)
	local wasAlive = target.alive
	local dealt, absorbed = hit(attacker, target, base)
	local r = result(target, "Damage", dealt)
	r.absorbed = absorbed
	r.died = wasAlive and not target.alive
	table.insert(action.results, r)
end

-- Entrega e esvazia o registro de ações.
function Combat.drainLog(self: Combat): { FxAction }
	local log = self.log
	self.log = {}
	return log
end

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

	self.lastNow = math.max(self.lastNow, now)
	p.deck:takeFromHand(uid)
	p.energy -= def.cost
	p.lastActionAt = now

	local target = enemyTarget or allyTarget
	local action: FxAction = {
		kind = "Card",
		actor = refOf(p),
		target = if target then refOf(target) else nil,
		card = card.id,
		upgraded = card.upgraded,
		results = {},
	}
	for _, e in Cards.effectsFor(def, card.upgraded) do
		self:applyEffect(p, e, enemyTarget, allyTarget, action)
	end
	table.insert(self.log, action)

	p.deck:discard(card)
	self:checkEnd()
	return true, nil
end

function Combat.applyEffect(
	self: Combat,
	p: CombatPlayer,
	e: Effect,
	enemyTarget: CombatEnemy?,
	allyTarget: CombatPlayer?,
	action: FxAction?
): ()
	local fx: FxAction = action or { kind = "Card", results = {} }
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
					loggedHit(fx, p.statuses, t, e.amount)
				end
			end
		elseif e.kind == "Block" then
			t.block += e.amount
			table.insert(fx.results, result(t, "Block", e.amount))
		elseif e.kind == "Heal" then
			local before = t.hp
			t.hp = math.min(t.maxHp, t.hp + e.amount)
			table.insert(fx.results, result(t, "Heal", t.hp - before))
		elseif e.kind == "Energy" then
			t.energy += e.amount
			table.insert(fx.results, result(t, "Energy", e.amount))
		elseif e.kind == "Draw" then
			t.deck:draw(e.amount)
			table.insert(fx.results, result(t, "Draw", e.amount))
		elseif e.kind == "Status" then
			local s = e.status :: string
			t.statuses[s] = (t.statuses[s] or 0) + e.amount
			local r = result(t, "Status", e.amount)
			r.status = s
			table.insert(fx.results, r)
		end
	end
end

local function decay(statuses: Statuses, key: string)
	if (statuses[key] or 0) > 0 then
		statuses[key] -= 1
		if statuses[key] == 0 then
			statuses[key] = nil
		end
	end
end

function Combat.skip(self: Combat, playerId: number, now: number): (boolean, string?)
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
	self.lastNow = math.max(self.lastNow, now)
	p.skipped = true
	p.lastActionAt = now
	self:advanceIfAllSkipped(now)
	return true, nil
end

function Combat.advanceIfAllSkipped(self: Combat, now: number): ()
	if self.result ~= "Ongoing" then
		return
	end
	for _, p in self.players do
		if p.alive and not p.skipped then
			return
		end
	end
	self:runEnemyPhase(now)
end

function Combat.runEnemyPhase(self: Combat, now: number): ()
	-- Fim do turno dos jogadores: status deles diminuem.
	for _, p in self.players do
		decay(p.statuses, "Weak")
		decay(p.statuses, "Vulnerable")
	end
	table.insert(self.log, { kind = "EnemyTurn", results = {} })
	-- (1) Queimadura nos inimigos, ignorando escudo.
	for _, e in self.enemies do
		local burn = e.statuses.Burn or 0
		if e.alive and burn > 0 then
			local before = e.hp
			e.hp -= burn
			if e.hp <= 0 then
				e.hp = 0
				e.alive = false
			end
			decay(e.statuses, "Burn")
			local r = result(e, "Damage", before - e.hp)
			r.died = not e.alive
			table.insert(self.log, { kind = "Burn", actor = refOf(e), results = { r } })
		end
	end
	self:checkEnd()
	if self.result ~= "Ongoing" then
		return
	end
	-- (2) Escudo dos inimigos zera; (3) cada um executa a intenção; (4) intenção avança.
	for _, e in self.enemies do
		e.block = 0
	end
	for _, e in self.enemies do
		if not e.alive then
			continue
		end
		local intent = e.pattern[e.intentIndex]
		local action: FxAction = { kind = intent.kind, actor = refOf(e), results = {} }
		if intent.kind == "Attack" then
			for _ = 1, intent.hits do
				for _, p in self.players do
					if p.alive then
						loggedHit(action, e.statuses, p, intent.amount)
						if not p.alive then
							p.deck:discardHand()
						end
					end
				end
			end
		elseif intent.kind == "Block" then
			e.block += intent.amount
			table.insert(action.results, result(e, "Block", intent.amount))
		elseif intent.kind == "Debuff" then
			for _, p in self.players do
				if p.alive then
					p.statuses[intent.status] = (p.statuses[intent.status] or 0) + intent.amount
					local r = result(p, "Status", intent.amount)
					r.status = intent.status
					table.insert(action.results, r)
				end
			end
		end
		table.insert(self.log, action)
		e.intentIndex = e.intentIndex % #e.pattern + 1
		self:checkEnd()
		if self.result ~= "Ongoing" then
			return
		end
	end
	-- (5) Status dos inimigos diminuem.
	for _, e in self.enemies do
		decay(e.statuses, "Weak")
		decay(e.statuses, "Vulnerable")
	end
	-- (6) Novo turno.
	self.turn += 1
	self.turnStartedAt = now
	table.insert(self.log, { kind = "NewTurn", turn = self.turn, results = {} })
	for _, p in self.players do
		if p.alive then
			p.block = 0
			p.deck:discardHand()
			p.energy = Config.ENERGY_PER_TURN
			p.deck:draw(Config.DRAW_PER_TURN)
		end
		p.skipped = false
	end
end

-- Pula automaticamente quem ficou AFK_SECONDS sem agir no turno.
function Combat.tick(self: Combat, now: number): ()
	if self.result ~= "Ongoing" then
		return
	end
	self.lastNow = math.max(self.lastNow, now)
	local changed = false
	for _, p in self.players do
		if p.alive and not p.skipped then
			if now - math.max(self.turnStartedAt, p.lastActionAt) >= Config.AFK_SECONDS then
				p.skipped = true
				changed = true
			end
		end
	end
	if changed then
		self:advanceIfAllSkipped(now)
	end
end

function Combat.removePlayer(self: Combat, playerId: number): ()
	for i, p in self.players do
		if p.id == playerId then
			table.remove(self.players, i)
			break
		end
	end
	if #self.players == 0 then
		if self.result == "Ongoing" then
			self.result = "Defeat"
		end
		return
	end
	self:checkEnd()
	self:advanceIfAllSkipped(self.lastNow)
end

-- Só para testes (_G.__TEST): mata todos os inimigos.
function Combat.debugKillAll(self: Combat): ()
	-- selene: allow(global_usage)
	assert((_G :: any).__TEST, "debugKillAll é só para testes")
	for _, e in self.enemies do
		e.hp = 0
		e.alive = false
	end
	self:checkEnd()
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
	-- Dano real da intenção para quem vê: o Vulnerable do jogador perde 1 antes dos
	-- inimigos agirem, e o Weak do inimigo só cai depois.
	local viewer = self:findPlayer(forPlayerId)
	local vulnerableAtHit = if viewer then (viewer.statuses.Vulnerable or 0) - 1 else 0
	local enemies = {}
	for _, e in self.enemies do
		local intent: any = table.clone(e.pattern[e.intentIndex])
		if intent.kind == "Attack" then
			intent.damage = Combat.damageFor(intent.amount, e.statuses, { Vulnerable = vulnerableAtHit })
		end
		table.insert(enemies, {
			index = e.index,
			id = e.id,
			name = e.name,
			hp = e.hp,
			maxHp = e.maxHp,
			block = e.block,
			statuses = table.clone(e.statuses),
			alive = e.alive,
			intent = intent,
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
