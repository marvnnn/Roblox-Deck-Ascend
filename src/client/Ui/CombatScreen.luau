--!strict
-- Tela de combate: a luta acontece numa arena 3D (grupo à esquerda, monstros à direita,
-- câmera de lado) e as cartas ficam na interface 2D, embaixo.
-- O servidor manda as ações do combate (view.combatFx); elas tocam em fila na arena, e a
-- próxima view só é aplicada quando a fila acaba (ver Main.client).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cards = require(Shared.Data.Cards)
local Relics = require(Shared.Data.Relics)
local Combat = require(Shared.Core.Combat)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local Fx = require(script.Parent.CombatFx)
local ArenaFolder = script.Parent.Parent:WaitForChild("Arena")
local Arena = require(ArenaFolder.Arena)
local Heroes = require(ArenaFolder.Heroes)
local Monsters = require(ArenaFolder.Monsters)
local Sfx = require(ArenaFolder.Sfx)

local CombatScreen = {}
CombatScreen.__index = CombatScreen

local AIM_SECONDS = 4
local HAND_WIDTH = 1010
local CARD_WIDTH = 150
local MAX_PLAYBACK_SECONDS = 6 -- teto de segurança para uma fila de animações

local function keyOf(t: any): string
	-- Chave textual estável de uma tabela simples (para saber se algo mudou).
	if type(t) ~= "table" then
		return tostring(t)
	end
	local parts = {}
	for k, v in t do
		table.insert(parts, tostring(k) .. "=" .. keyOf(v))
	end
	table.sort(parts)
	return "{" .. table.concat(parts, ",") .. "}"
end

function CombatScreen.mount(parent: Instance, remotes: { [string]: RemoteEvent })
	local root = Widgets.frame(parent, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local function layer(): Frame
		return Widgets.frame(root, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	end
	local self = setmetatable({
		root = root,
		top = layer(), -- título do turno
		bottom = layer(), -- mão e botões
		overlay = layer(), -- faixas de turno
		rewards = layer(), -- painel de recompensas depois da vitória
		remotes = remotes,
		arena = Arena.new(),
		view = nil :: any,
		selected = nil :: number?,
		targetKind = "None",
		lastAim = "none",
		bottomKey = "",
		built = false,
		header = nil :: TextLabel?,
		extraLabels = {} :: { [string]: TextLabel },
		aims = {} :: { [string]: { target: number?, at: number } },
		reactions = {} :: { [string]: { emote: number, at: number } },
		queue = {} :: { any },
		playing = false,
		idle = {} :: { () -> () },
		hidden = {} :: { [number]: boolean }, -- cartas já jogadas, esperando a view nova
		collected = {} :: { [string]: boolean }, -- itens do painel de recompensas já coletados
		pickingCard = false,
		holdUntil = 0,
	}, CombatScreen)
	self.header = Widgets.label(self.top, "", {
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.fromOffset(0, 6),
		TextColor3 = Theme.color.text,
		TextStrokeTransparency = 0.4,
	})
	-- Toque/clique num lutador da arena.
	self.arena.onPick = function(a: any)
		if not (self.view and self.view.combat) then
			return
		end
		if not a.alive then
			return
		end
		if a.side == "Enemy" and self.targetKind == "Enemy" then
			self:play(a.id)
		elseif a.side == "Player" and self.targetKind == "Ally" then
			self:play(a.index)
		end
	end
	self.arena.onHover = function(a: any)
		if not (self.view and self.view.combat) then
			return
		end
		if a.side == "Enemy" and self.targetKind == "Enemy" and a.alive then
			self:sendAim(a.id)
		end
	end
	return self
end

function CombatScreen.destroy(self: any)
	self.arena:destroy()
	self.root:Destroy()
end

function CombatScreen.extraText(self: any, p: any): string
	local now = os.clock()
	local extra = Theme.statusText(p.statuses)
	local aim = self.aims[p.name]
	if aim and now - aim.at < AIM_SECONDS then
		local target = aim.target and self.view.combat.enemies[aim.target]
		extra = if target then "🎯 " .. target.name else "🎯 escolhendo alvo"
	end
	local reaction = self.reactions[p.name]
	if reaction and now - reaction.at < 3 then
		extra = (Theme.REACTIONS[reaction.emote] or "") .. "  " .. extra
	end
	return extra
end

-- Atualiza só o texto de status do grupo (mira e reações), sem recriar nada.
function CombatScreen.refreshExtras(self: any)
	if not self.view or not self.view.combat then
		return
	end
	for _, p in self.view.combat.players do
		local label = self.extraLabels[p.name]
		if label and label.Parent then
			label.Text = self:extraText(p)
		end
	end
end

function CombatScreen.onAim(self: any, name: string, target: number?)
	self.aims[name] = { target = target, at = os.clock() }
	self:refreshExtras()
	task.delay(AIM_SECONDS, function()
		self:refreshExtras()
	end)
end

function CombatScreen.onReact(self: any, name: string, emote: number)
	self.reactions[name] = { emote = emote, at = os.clock() }
	self:refreshExtras()
	task.delay(3, function()
		self:refreshExtras()
	end)
end

function CombatScreen.update(self: any, view: any)
	if view.phase == "Reward" then
		self.view = view
		self:showRewards(view)
		return
	end
	if not view.combat then
		return
	end
	self.view = view
	self.hidden = {}
	if self.selected then
		local still = false
		for _, c in view.combat.hand do
			still = still or c.uid == self.selected
		end
		if not still then
			self.selected = nil
		end
	end
	self:render()
end

function CombatScreen.selectedDef(self: any)
	if not self.selected then
		return nil
	end
	for _, c in self.view.combat.hand do
		if c.uid == self.selected then
			return Cards.get(c.id)
		end
	end
	return nil
end

function CombatScreen.play(self: any, target: number?)
	if not self.view or not self.view.combat then
		self.selected = nil
		return
	end
	local uid = self.selected
	if uid then
		self.hidden[uid] = true -- some da mão já, sem esperar a animação
	end
	self.selected = nil
	if uid then
		self.remotes.PlayCard:FireServer(uid, target)
	end
	self:render()
end

function CombatScreen.sendAim(self: any, target: number?)
	local key = tostring(target)
	if key ~= self.lastAim then
		self.lastAim = key
		self.remotes.Aim:FireServer(target)
	end
end

function CombatScreen.render(self: any)
	if not self.view or not self.view.combat then
		return -- fora do combate (painel de recompensas)
	end
	local combat = self.view.combat
	local selDef = self:selectedDef()
	self.targetKind = if selDef then selDef.target else "None"
	-- Um erro na cena 3D não pode travar a mão de cartas.
	local ok, err = pcall(self.renderTop, self, selDef)
	if not ok then
		warn("[Arena] " .. tostring(err))
	end
	local myId = Players.LocalPlayer.UserId
	local me = nil
	for _, p in combat.players do
		if p.id == myId then
			me = p
		end
	end
	local bottomKey = keyOf({
		combat.hand,
		self.hidden,
		combat.pile,
		self.selected,
		me and me.energy,
		me and me.skipped,
		me and me.alive,
		me and me.statuses,
		self:soleEnemyStatuses(),
	})
	if bottomKey ~= self.bottomKey then
		self.bottomKey = bottomKey
		self:renderBottom(me, selDef)
	end
end

-- ───────────── Arena: placas e destaques ─────────────

function CombatScreen.renderTop(self: any, selDef: any)
	local combat = self.view.combat
	local arena = self.arena
	if arena:sync(combat) and not self.built then
		self.built = true
		Fx.banner(self.overlay, "⚔ Luta!", Theme.color.highlight)
	end
	self.targetKind = if selDef then selDef.target else "None"
	self.header.Text =
		string.format("Andar 1 · Etapa %d/%d · Turno %d", self.view.row, self.view.rowCount, combat.turn)

	for _, e in combat.enemies do
		local a = arena:enemy(e.index)
		if a then
			-- Durante a fila de animações self.view é a view antiga (a nova espera no Main):
			-- aí só o destaque de alvo muda, para não desfazer vida e mortes já animadas.
			if not self.playing then
				a.alive = e.alive
				a:setBars(e.hp, e.maxHp, e.block, false)
				a:setTexts(Theme.intentText(e.intent), e.name, Theme.statusText(e.statuses))
				a:setBurning((e.statuses.Burn or 0) > 0)
				if not e.alive then
					a:setDead(false)
				end
			end
			a:setTargetable(self.targetKind == "Enemy" and a.alive)
		end
	end
	local myId = Players.LocalPlayer.UserId
	self.extraLabels = {}
	for i, p in combat.players do
		local a = arena:player(p.id)
		if a then
			a.index = i
			self.extraLabels[p.name] = a.gui.info
			if not self.playing then
				a.alive = p.alive
				local status = if not p.alive then "💀" elseif p.skipped then "✓" else ""
				a:setBars(p.hp, p.maxHp, p.block, false)
				a:setTexts(
					(if p.id == myId then "Você" else p.name) .. " " .. status,
					"⚡ " .. p.energy,
					self:extraText(p)
				)
				if not p.alive then
					a:setDead(false)
				end
			end
			a:setTargetable(self.targetKind == "Ally" and a.alive)
		end
	end
end

-- ───────────── Fila de animações ─────────────

function CombatScreen.isBusy(self: any): boolean
	return self.playing
end

function CombatScreen.whenIdle(self: any, callback: () -> ())
	if self.playing then
		table.insert(self.idle, callback)
	else
		task.spawn(callback)
	end
end

function CombatScreen.playFx(self: any, events: { any }, nextView: any?)
	if not self.built then
		return -- arena ainda vazia; a view a seguir já mostra o estado final
	end
	for _, a in events do
		table.insert(self.queue, a)
	end
	-- Vitória: depois do golpe final, moedas e o anúncio, antes do painel de recompensas.
	if nextView and nextView.phase == "Reward" and nextView.loot then
		table.insert(self.queue, { kind = "Loot", loot = nextView.loot, results = {} })
	end
	if self.playing then
		return
	end
	self.playing = true
	task.spawn(function()
		local started = os.clock()
		while #self.queue > 0 and self.root.Parent do
			local a = table.remove(self.queue, 1)
			-- Fila longa (vários jogadores agindo juntos) toca mais rápido.
			local speed = if #self.queue >= 6 then 2.5 elseif #self.queue >= 3 then 1.6 else 1
			if os.clock() - started > MAX_PLAYBACK_SECONDS then
				speed = 6
			end
			if a.kind == "Loot" then
				speed = 1 -- a vitória nunca é acelerada
			end
			local ok, err = pcall(self.playAction, self, a, speed)
			if not ok then
				warn("[CombatFx] " .. tostring(err))
			end
		end
		-- Deixa a última morte terminar antes de trocar de tela.
		local hold = (self.holdUntil or 0) - os.clock()
		if hold > 0 then
			task.wait(hold)
		end
		self.queue = {}
		self.playing = false
		local callbacks = self.idle
		self.idle = {}
		for _, cb in callbacks do
			task.spawn(cb)
		end
	end)
end

-- Um resultado (dano, escudo, cura...) aparecendo no lutador.
function CombatScreen.applyResult(self: any, r: any)
	local a = self.arena:actorOf(r)
	if not a then
		return
	end
	if r.kind == "Damage" then
		if r.amount > 0 then
			if a.side == "Player" then
				Sfx.play(if r.amount >= 10 then "heavy_hit" else "hit")
				Sfx.play("hurt")
			end
			a:knockback(if r.amount >= 10 then 1.6 else 1)
			a:flash(Theme.color.bad)
			a:float("-" .. r.amount, Theme.color.bad, if r.amount >= 10 then 1.4 else 1.1)
			if r.amount >= 10 then
				self.arena:shake(0.5)
			end
		end
		if (r.absorbed or 0) > 0 then
			if r.amount == 0 then
				Sfx.play("blocked")
				a:knockback(0.4)
				a:flash(Theme.color.shield)
			end
			a:float(if r.amount == 0 then "Bloqueado" else "🛡-" .. r.absorbed, Theme.color.shield, 0.7)
		end
		a:setBars(r.hp, a.maxHp, r.block, true)
		if r.died then
			self.holdUntil = os.clock() + 1.1
			Sfx.play("death")
			if a.side == "Enemy" then
				task.delay(0.2, Sfx.play, "dissolve")
				self.lastDeath = a:center()
			end
			a:setDead(true)
		end
	elseif r.kind == "Block" then
		Sfx.play("shield")
		self.arena:ring(a, Theme.color.shield)
		a:float("+" .. r.amount .. " 🛡", Theme.color.shield, 0.9)
		a:setBars(r.hp, a.maxHp, r.block, true)
	elseif r.kind == "Heal" then
		Sfx.play("heal")
		self.arena:ring(a, Theme.color.good)
		a:flash(Theme.color.good)
		a:float("+" .. r.amount .. " ❤", Theme.color.good, 0.9)
		a:setBars(r.hp, a.maxHp, r.block, true)
	elseif r.kind == "Status" then
		Sfx.play("debuff")
		if r.status == "Burn" then
			a:setBurning(true)
		end
		a:flash(Theme.color.status)
		local name = (Theme.STATUS :: any)[r.status] or r.status
		a:float(name .. " +" .. r.amount, Theme.color.status, 0.8)
	elseif r.kind == "Energy" then
		Sfx.play("energy")
		self.arena:ring(a, Theme.color.gold)
		a:float("+" .. r.amount .. " ⚡", Theme.color.gold, 0.9)
	elseif r.kind == "Draw" then
		a:float("+" .. r.amount .. " 🃏", Theme.color.text, 0.8)
	end
end

-- Aplica os resultados; golpes repetidos no mesmo alvo saem com um pequeno intervalo.
function CombatScreen.applyResults(self: any, results: { any }, speed: number)
	local hitNow: { [string]: boolean } = {}
	for _, r in results do
		local key = r.side .. r.id
		if hitNow[key] then
			task.wait(0.2 / speed)
			hitNow = {}
		end
		hitNow[key] = true
		self:applyResult(r)
	end
end

-- Alvos distintos atingidos por dano nesta ação.
local function damagedTargets(arena: any, results: { any }): { any }
	local seen: { [string]: boolean } = {}
	local out = {}
	for _, r in results do
		local key = r.side .. r.id
		if r.kind == "Damage" and not seen[key] then
			seen[key] = true
			local a = arena:actorOf(r)
			if a then
				table.insert(out, a)
			end
		end
	end
	return out
end

function CombatScreen.playAction(self: any, a: any, speed: number)
	local arena = self.arena
	local function wait(seconds: number)
		task.wait(seconds / speed)
	end
	local actor = arena:actorOf(a.actor)

	if a.kind == "EnemyTurn" then
		Fx.banner(self.overlay, "Turno dos inimigos", Theme.color.bad)
		wait(0.6)
	elseif a.kind == "NewTurn" then
		Fx.banner(self.overlay, "Turno " .. tostring(a.turn), Theme.color.good)
		wait(0.35)
	elseif a.kind == "Card" then
		local def = Cards.get(a.card)
		Sfx.play("card")
		if actor then
			actor:float(Cards.nameFor(def, a.upgraded), Theme.color.highlight, 0.8)
		end
		local targets = damagedTargets(arena, a.results)
		if def.kind == "Attack" and actor and #targets > 0 then
			-- Aponta o orbe para o (primeiro) alvo e lança a magia do elemento da carta em cada um.
			local from = Heroes.castAt(actor, targets[1]:center(), speed)
			local element = Theme.cardArt(a.card).element
			local power = if def.cost >= 2 then 1.4 else 1
			for i, t in targets do
				if i < #targets then
					task.spawn(arena.spell, arena, element, from, t:center(), 0.32 / speed, power)
				else
					arena:spell(element, from, t:center(), 0.32 / speed, power)
				end
			end
		elseif actor then
			Heroes.channel(actor, speed)
		end
		self:applyResults(a.results, speed)
		wait(0.35)
	elseif a.kind == "Attack" then
		if actor then
			Sfx.play("lunge")
			Monsters.attack(actor.kind, actor, arena:reach(actor), speed)
			if actor.heavy then
				arena:shake(0.8)
			end
		end
		self:applyResults(a.results, speed)
		wait(0.45)
	elseif a.kind == "Block" then
		if actor then
			Monsters.guard(actor, speed)
		end
		self:applyResults(a.results, speed)
		wait(0.35)
	elseif a.kind == "Debuff" then
		if actor then
			Monsters.curse(actor, speed)
			-- Nuvem de esporos/maldição voando até cada jogador.
			local color = actor.spore or Theme.color.status
			local from = actor:center()
			for _, r in a.results do
				local target = arena:actorOf(r)
				if target then
					task.spawn(arena.projectile, arena, from, target:center(), color, 0.35 / speed, 0.6)
				end
			end
			wait(0.35)
		end
		self:applyResults(a.results, speed)
		wait(0.35)
	elseif a.kind == "Burn" then
		if actor then
			Sfx.play("burn")
			arena:burst(actor:center(), Color3.fromRGB(255, 120, 30), 3)
		end
		self:applyResults(a.results, speed)
		wait(0.35)
	elseif a.kind == "Loot" then
		-- Espera o último monstro se desfazer, anuncia a vitória e solta as moedas.
		local hold = self.holdUntil - os.clock()
		if hold > 0 then
			task.wait(hold)
		end
		Sfx.play("victory")
		Fx.banner(self.overlay, "Vitória!", Theme.color.gold)
		local mine = nil
		for _, l in a.loot do
			if l.id == Players.LocalPlayer.UserId then
				mine = l
			end
		end
		local at = self.lastDeath or arena:enemyCenter()
		if mine and mine.gold > 0 then
			arena:coins(at, math.clamp(math.floor(mine.gold / 3), 6, 18))
		end
		if mine and mine.relic then
			arena:relicGlow(at)
		end
		task.wait(1.3)
	end
end

function CombatScreen.renderBottom(self: any, me: any, selDef: any)
	local root = self.bottom
	Widgets.clear(root)
	local combat = self.view.combat
	local bottom = Widgets.frame(root, {
		Size = UDim2.new(1, 0, 0, 290),
		Position = UDim2.new(0, 0, 1, -290),
		BackgroundColor3 = Theme.color.bg,
		BackgroundTransparency = 0.2,
	})
	local side = Widgets.frame(bottom, {
		Size = UDim2.fromOffset(230, 270),
		Position = UDim2.new(1, -240, 0, 10),
		BackgroundTransparency = 1,
	})
	Widgets.column(side, 10)

	if not (me and me.alive) then
		Widgets.label(bottom, "Você caiu. Se o grupo vencer, você volta com 1 de vida.", {
			Size = UDim2.new(1, -260, 0, 60),
			Position = UDim2.fromOffset(10, 20),
			TextSize = 24,
		})
		local reacts = Widgets.frame(bottom, {
			Size = UDim2.new(1, -260, 0, 100),
			Position = UDim2.fromOffset(10, 110),
			BackgroundTransparency = 1,
		})
		Widgets.row(reacts, 16)
		for i, emoji in Theme.REACTIONS do
			Widgets.button(reacts, emoji, function()
				self.remotes.React:FireServer(i)
			end, { Size = UDim2.fromOffset(100, 90), TextSize = 40, LayoutOrder = i })
		end
		return
	end

	Widgets.label(
		side,
		"⚡ " .. me.energy,
		{ Size = UDim2.fromOffset(220, 50), Font = Theme.fontBold, TextSize = 40 }
	)
	Widgets.label(side, string.format("Compra %d · Descarte %d", combat.pile.draw, combat.pile.discard), {
		Size = UDim2.fromOffset(220, 30),
		TextColor3 = Theme.color.muted,
		TextSize = 18,
	})
	Widgets.button(side, if me.skipped then "Esperando o grupo..." else "Pular", function()
		if not me.skipped then
			self.selected = nil
			self.remotes.Skip:FireServer()
		end
	end, {
		Size = UDim2.fromOffset(220, 90),
		BackgroundColor3 = if me.skipped then Theme.color.disabled else Theme.color.good,
		TextSize = 28,
	})

	-- Mão: com 7+ cartas elas se sobrepõem para caber sem invadir a coluna do "Pular".
	local hand = Widgets.frame(bottom, {
		Size = UDim2.new(0, HAND_WIDTH, 1, -20),
		Position = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
	})
	local cards = {}
	for _, c in combat.hand do
		if not self.hidden[c.uid] then
			table.insert(cards, c)
		end
	end
	local n = #cards
	local gap = if n > 1 then math.min(10, (HAND_WIDTH - n * CARD_WIDTH) / (n - 1)) else 10
	Widgets.row(hand, gap)
	for order, c in cards do
		local playable = not me.skipped and c.cost <= me.energy
		local text, textColor = self:cardText(c, me)
		local cardButton = Widgets.card(hand, c.id, c.upgraded, function()
			if not playable then
				return
			end
			local def = Cards.get(c.id)
			if self.selected == c.uid then
				self.selected = nil
			elseif def.target == "None" then
				self.selected = c.uid
				self:play(nil)
				return
			else
				self.selected = c.uid
				self:sendAim(nil)
			end
			self:render()
		end, {
			playable = playable,
			selected = self.selected == c.uid,
			order = order,
			text = text,
			textColor = textColor,
		})
		cardButton.ZIndex = if self.selected == c.uid then 5 else 1
	end

	local hint = if selDef and selDef.target == "Enemy"
		then "Toque num inimigo"
		elseif selDef and selDef.target == "Ally" then "Toque num aliado"
		else nil
	if hint then
		Widgets.label(root, hint, {
			Size = UDim2.new(1, 0, 0, 30),
			Position = UDim2.new(0, 0, 1, -322),
			TextColor3 = Theme.color.highlight,
			Font = Theme.fontBold,
		})
	end
end

-- ───────────── Texto das cartas com status ─────────────

-- Status do único inimigo vivo (para o Vulnerável entrar na conta), ou nil.
function CombatScreen.soleEnemyStatuses(self: any): any
	local alive, count = nil, 0
	for _, e in self.view.combat.enemies do
		if e.alive then
			count += 1
			alive = e
		end
	end
	return if count == 1 and alive then alive.statuses else nil
end

-- Texto da carta com o dano real (fraqueza de quem joga, vulnerável do alvo) e a cor
-- que mostra se ficou menor (vermelho) ou maior (verde). nil quando não muda nada.
function CombatScreen.cardText(self: any, c: any, me: any): (string?, Color3?)
	if not me then
		return nil, nil
	end
	local def = Cards.get(c.id)
	local target = self:soleEnemyStatuses()
	local out = {}
	local diff = 0
	for _, e in Cards.effectsFor(def, c.upgraded) do
		if e.kind == "Damage" then
			local n = Combat.damageFor(e.amount, me.statuses, if e.to == "Self" then nil else target)
			diff += n - e.amount
			local copy = table.clone(e)
			copy.amount = n
			table.insert(out, copy)
		else
			table.insert(out, e)
		end
	end
	if diff == 0 then
		return nil, nil
	end
	return Cards.describe(out), if diff < 0 then Color3.fromRGB(170, 30, 30) else Color3.fromRGB(20, 120, 40)
end

-- ───────────── Painel de recompensas ─────────────

local function rewardRow(
	parent: Instance,
	order: number,
	icon: string,
	title: string,
	sub: string?,
	done: boolean,
	onClick: () -> ()
)
	local row = Widgets.button(parent, "", onClick, {
		Size = UDim2.fromOffset(460, 66),
		BackgroundColor3 = if done then Theme.color.disabled else Theme.color.panelLight,
		AutoButtonColor = not done,
		LayoutOrder = order,
	})
	Widgets.label(row, icon, {
		Size = UDim2.fromOffset(60, 66),
		TextSize = 36,
		TextWrapped = false,
	})
	Widgets.label(row, (if done then "✓ " else "") .. title, {
		Size = UDim2.new(1, -76, 0, if sub then 34 else 66),
		Position = UDim2.fromOffset(66, if sub then 4 else 0),
		Font = Theme.fontBold,
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if done then Theme.color.muted else Theme.color.text,
	})
	if sub then
		Widgets.label(row, sub, {
			Size = UDim2.new(1, -76, 0, 26),
			Position = UDim2.fromOffset(66, 36),
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Theme.color.muted,
		})
	end
	return row
end

function CombatScreen.showRewards(self: any, view: any)
	if not self.rewardsShown then
		self.rewardsShown = true
		self.selected = nil
		self.targetKind = "None"
		Widgets.clear(self.bottom)
		self.bottomKey = ""
		self.header.Text = ""
		for _, a in self.arena.actors do
			a:setTargetable(false)
		end
		Sfx.play("reward")
	end
	local root = self.rewards
	Widgets.clear(root)
	Widgets.frame(root, {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.5,
	})
	local myId = Players.LocalPlayer.UserId
	local mine = nil
	for _, l in view.loot or {} do
		if l.id == myId then
			mine = l
		end
	end
	if self.pickingCard and not view.chosen then
		self:renderCardPick(root, view)
		return
	end

	local panel = Widgets.frame(root, {
		Size = UDim2.fromOffset(520, 450),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
	})
	Widgets.corner(panel, 16)
	Widgets.stroke(panel, Theme.color.gold, 3)
	Widgets.label(panel, "Recompensas", {
		Size = UDim2.new(1, 0, 0, 56),
		Position = UDim2.fromOffset(0, 8),
		Font = Theme.fontBold,
		TextSize = 34,
		TextColor3 = Theme.color.gold,
	})
	local list = Widgets.frame(panel, {
		Size = UDim2.new(1, 0, 0, 230),
		Position = UDim2.fromOffset(0, 70),
		BackgroundTransparency = 1,
	})
	Widgets.column(list, 10)

	local function collect(key: string, sound: string, times: number)
		if self.collected[key] then
			return
		end
		self.collected[key] = true
		for i = 1, times do
			task.delay((i - 1) * 0.08, Sfx.play, sound, 1 + i * 0.05)
		end
		self:showRewards(self.view)
	end

	if mine and mine.gold > 0 then
		rewardRow(list, 1, "🪙", mine.gold .. " de ouro", nil, self.collected.gold == true, function()
			collect("gold", "coin", 4)
		end)
	end
	if mine and mine.relic then
		local relic = Relics.get(mine.relic)
		rewardRow(list, 2, "💎", relic.name, relic.text, self.collected.relic == true, function()
			collect("relic", "reward", 1)
		end)
	end
	local legendary = mine and mine.legendary
	if view.chosen then
		rewardRow(list, 3, "🃏", "Carta resolvida", nil, true, function() end)
	elseif view.choices and #view.choices > 0 then
		rewardRow(
			list,
			3,
			if legendary then "👑" else "🃏",
			if legendary then "Escolher uma carta lendária" else "Adicionar uma carta ao baralho",
			nil,
			false,
			function()
				self.pickingCard = true
				self:showRewards(self.view)
			end
		)
	end

	Widgets.label(panel, "🪙 " .. tostring(view.me and view.me.gold or 0), {
		Size = UDim2.fromOffset(160, 40),
		Position = UDim2.new(0, 20, 1, -64),
		Font = Theme.fontBold,
		TextSize = 24,
		TextColor3 = Theme.color.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local waiting = #(view.waitingFor or {}) > 0
	local proceedText = if not view.chosen
		then "Prosseguir"
		elseif waiting then "Esperando " .. table.concat(view.waitingFor, ", ")
		else "..."
	Widgets.button(panel, proceedText, function()
		if view.chosen then
			return
		end
		-- Prosseguir coleta o que faltou e pula a carta, se ela não foi escolhida.
		self.collected.gold = true
		self.collected.relic = true
		self.remotes.ChooseReward:FireServer(nil)
	end, {
		Size = UDim2.fromOffset(250, 60),
		Position = UDim2.new(1, -270, 1, -76),
		BackgroundColor3 = if view.chosen then Theme.color.disabled else Theme.color.good,
		TextSize = if view.chosen then 16 else 26,
	})

	-- No multiplayer: o que cada um do grupo ganhou.
	if view.loot and #view.loot > 1 then
		local side = Widgets.frame(root, {
			Size = UDim2.fromOffset(250, 60 + #view.loot * 52),
			Position = UDim2.new(0.5, 280, 0.48, -225),
		})
		Widgets.corner(side, 12)
		Widgets.label(side, "Grupo", {
			Size = UDim2.new(1, 0, 0, 40),
			Font = Theme.fontBold,
			TextSize = 22,
		})
		for i, l in view.loot do
			local parts = { "🪙 " .. l.gold }
			if l.relic then
				table.insert(parts, "💎 " .. Relics.get(l.relic).name)
			end
			Widgets.label(
				side,
				(if l.id == myId then "Você" else l.name) .. "\n" .. table.concat(parts, "  "),
				{
					Size = UDim2.new(1, -16, 0, 48),
					Position = UDim2.fromOffset(8, 40 + (i - 1) * 52),
					TextSize = 16,
					TextXAlignment = Enum.TextXAlignment.Left,
				}
			)
		end
	end
end

-- Escolha de 1 entre as cartas oferecidas (ou pular).
function CombatScreen.renderCardPick(self: any, root: Instance, view: any)
	Widgets.label(root, "Escolha uma carta", {
		Size = UDim2.new(1, 0, 0, 60),
		Position = UDim2.fromOffset(0, 120),
		Font = Theme.fontBold,
		TextSize = 38,
	})
	local row = Widgets.frame(root, {
		Size = UDim2.new(1, 0, 0, 260),
		Position = UDim2.fromOffset(0, 200),
		BackgroundTransparency = 1,
	})
	Widgets.row(row, 30)
	for i, id in view.choices or {} do
		local card = Widgets.card(row, id, false, function()
			Sfx.play("reward")
			self.pickingCard = false
			self.remotes.ChooseReward:FireServer(id)
		end, { order = i })
		local scale = Instance.new("UIScale")
		scale.Scale = 0.2
		scale.Parent = card
		Fx.tween(scale, 0.3 + i * 0.08, { Scale = 1.15 }, Enum.EasingStyle.Back)
	end
	local buttons = Widgets.frame(root, {
		Size = UDim2.new(1, 0, 0, 70),
		Position = UDim2.fromOffset(0, 500),
		BackgroundTransparency = 1,
	})
	Widgets.row(buttons, 20)
	Widgets.button(buttons, "Voltar", function()
		self.pickingCard = false
		self:showRewards(self.view)
	end, { Size = UDim2.fromOffset(200, 64), LayoutOrder = 1 })
	Widgets.button(buttons, "Pular carta", function()
		self.pickingCard = false
		self.remotes.ChooseReward:FireServer(nil)
	end, { Size = UDim2.fromOffset(200, 64), LayoutOrder = 2, BackgroundColor3 = Theme.color.disabled })
end

return CombatScreen
