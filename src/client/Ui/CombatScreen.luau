--!strict
-- Tela de combate 2D: inimigos em cima, grupo no meio, mão embaixo.
-- Cada parte só é redesenhada quando o que ela mostra muda, para não perder toques.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cards = require(ReplicatedStorage:WaitForChild("Shared").Data.Cards)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

local CombatScreen = {}
CombatScreen.__index = CombatScreen

local AIM_SECONDS = 4
local HAND_WIDTH = 1010
local CARD_WIDTH = 150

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
	return setmetatable({
		root = root,
		top = layer(), -- inimigos e grupo
		bottom = layer(), -- mão e botões
		remotes = remotes,
		view = nil :: any,
		selected = nil :: number?,
		lastAim = "none",
		topKey = "",
		bottomKey = "",
		extraLabels = {} :: { [string]: TextLabel },
		aims = {} :: { [string]: { target: number?, at: number } },
		reactions = {} :: { [string]: { emote: number, at: number } },
	}, CombatScreen)
end

function CombatScreen.destroy(self: any)
	self.root:Destroy()
end

function CombatScreen.extraText(self: any, p: any): string
	local now = os.clock()
	local extra = Theme.statusText(p.statuses)
	local aim = self.aims[p.name]
	if aim and now - aim.at < AIM_SECONDS then
		local target = aim.target and self.view.combat.enemies[aim.target]
		extra = if target then "🎯 mirando em " .. target.name else "🎯 escolhendo alvo"
	end
	local reaction = self.reactions[p.name]
	if reaction and now - reaction.at < 3 then
		extra = (Theme.REACTIONS[reaction.emote] or "") .. "  " .. extra
	end
	return extra
end

-- Atualiza só o texto de status do grupo (mira e reações), sem recriar nada.
function CombatScreen.refreshExtras(self: any)
	if not self.view then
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
	self.view = view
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
	local uid = self.selected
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
	local combat = self.view.combat
	local selDef = self:selectedDef()
	local targetKind = if selDef then selDef.target else "None"
	local topKey = keyOf({ combat.enemies, combat.players, combat.turn, targetKind, self.view.row })
	if topKey ~= self.topKey then
		self.topKey = topKey
		self:renderTop(selDef)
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
		combat.pile,
		self.selected,
		me and me.energy,
		me and me.skipped,
		me and me.alive,
	})
	if bottomKey ~= self.bottomKey then
		self.bottomKey = bottomKey
		self:renderBottom(me, selDef)
	end
end

function CombatScreen.renderTop(self: any, selDef: any)
	local root = self.top
	Widgets.clear(root)
	self.extraLabels = {}
	local combat = self.view.combat
	local myId = Players.LocalPlayer.UserId

	Widgets.label(
		root,
		string.format("Andar 1 · Etapa %d/%d · Turno %d", self.view.row, self.view.rowCount, combat.turn),
		{
			Size = UDim2.new(1, 0, 0, 30),
			Position = UDim2.fromOffset(0, 6),
			TextColor3 = Theme.color.muted,
		}
	)

	local enemyRow = Widgets.frame(root, {
		Size = UDim2.new(1, -40, 0, 230),
		Position = UDim2.fromOffset(20, 40),
		BackgroundTransparency = 1,
	})
	Widgets.row(enemyRow, 24)
	for _, e in combat.enemies do
		local targetable = selDef ~= nil and selDef.target == "Enemy" and e.alive
		local panel = Widgets.button(enemyRow, "", function()
			if targetable then
				self:play(e.index)
			end
		end, {
			Size = UDim2.fromOffset(230, 220),
			BackgroundColor3 = if e.alive then Theme.color.enemy else Theme.color.disabled,
			LayoutOrder = e.index,
		})
		if targetable then
			Widgets.stroke(panel, Theme.color.highlight, 5)
			panel.MouseEnter:Connect(function()
				self:sendAim(e.index)
			end)
		end
		Widgets.label(panel, e.name, { Size = UDim2.new(1, 0, 0, 34), Font = Theme.fontBold, TextSize = 22 })
		Widgets.label(panel, if e.alive then Theme.intentText(e.intent) else "Derrotado", {
			Size = UDim2.new(1, 0, 0, 50),
			Position = UDim2.fromOffset(0, 40),
			Font = Theme.fontBold,
			TextSize = 34,
			TextColor3 = Theme.color.highlight,
		})
		Widgets.label(panel, string.format("❤ %d/%d   🛡 %d", e.hp, e.maxHp, e.block), {
			Size = UDim2.new(1, 0, 0, 30),
			Position = UDim2.fromOffset(0, 110),
			TextSize = 22,
		})
		Widgets.label(panel, Theme.statusText(e.statuses), {
			Size = UDim2.new(1, -10, 0, 50),
			Position = UDim2.fromOffset(5, 150),
			TextSize = 17,
			TextColor3 = Theme.color.muted,
		})
	end

	local partyRow = Widgets.frame(root, {
		Size = UDim2.new(1, -40, 0, 140),
		Position = UDim2.fromOffset(20, 280),
		BackgroundTransparency = 1,
	})
	Widgets.row(partyRow, 16)
	for i, p in combat.players do
		local targetable = selDef ~= nil and selDef.target == "Ally" and p.alive
		local panel = Widgets.button(partyRow, "", function()
			if targetable then
				self:play(i)
			end
		end, {
			Size = UDim2.fromOffset(270, 130),
			BackgroundColor3 = if p.alive then Theme.color.ally else Theme.color.disabled,
			LayoutOrder = i,
		})
		if targetable then
			Widgets.stroke(panel, Theme.color.highlight, 5)
		end
		local status = if not p.alive then "💀 Caído" elseif p.skipped then "Pulou ✓" else "Jogando..."
		Widgets.label(panel, (if p.id == myId then "Você" else p.name) .. " · " .. status, {
			Size = UDim2.new(1, 0, 0, 30),
			Font = Theme.fontBold,
		})
		Widgets.label(
			panel,
			string.format("❤ %d/%d   🛡 %d   ⚡ %d", p.hp, p.maxHp, p.block, p.energy),
			{
				Size = UDim2.new(1, 0, 0, 30),
				Position = UDim2.fromOffset(0, 34),
			}
		)
		self.extraLabels[p.name] = Widgets.label(panel, self:extraText(p), {
			Size = UDim2.new(1, -10, 0, 56),
			Position = UDim2.fromOffset(5, 68),
			TextSize = 17,
			TextColor3 = Theme.color.muted,
		})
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
	local n = #combat.hand
	local gap = if n > 1 then math.min(10, (HAND_WIDTH - n * CARD_WIDTH) / (n - 1)) else 10
	Widgets.row(hand, gap)
	for order, c in combat.hand do
		local playable = not me.skipped and c.cost <= me.energy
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
		end, { playable = playable, selected = self.selected == c.uid, order = order })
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

return CombatScreen
