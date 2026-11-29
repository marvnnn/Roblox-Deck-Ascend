--!strict
-- Tela de combate 2D: inimigos em cima, grupo no meio, mão embaixo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cards = require(ReplicatedStorage:WaitForChild("Shared").Data.Cards)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

local CombatScreen = {}
CombatScreen.__index = CombatScreen

local AIM_SECONDS = 4

function CombatScreen.mount(parent: Instance, remotes: { [string]: RemoteEvent })
	local root = Widgets.frame(parent, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local self = setmetatable({
		root = root,
		remotes = remotes,
		view = nil :: any,
		selected = nil :: number?,
		aims = {} :: { [string]: { target: number?, at: number } },
		reactions = {} :: { [string]: { emote: number, at: number } },
	}, CombatScreen)
	return self
end

function CombatScreen.destroy(self: any)
	self.root:Destroy()
end

function CombatScreen.onAim(self: any, name: string, target: number?)
	self.aims[name] = { target = target, at = os.clock() }
	if self.view then
		self:render()
	end
end

function CombatScreen.onReact(self: any, name: string, emote: number)
	self.reactions[name] = { emote = emote, at = os.clock() }
	if self.view then
		self:render()
	end
	task.delay(3, function()
		if self.view and self.root.Parent then
			self:render()
		end
	end)
end

function CombatScreen.update(self: any, view: any)
	self.view = view
	-- Se a carta selecionada saiu da mão, desmarca.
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
end

function CombatScreen.render(self: any)
	local root = self.root
	Widgets.clear(root)
	local combat = self.view.combat
	local myId = Players.LocalPlayer.UserId
	local me = nil
	for _, p in combat.players do
		if p.id == myId then
			me = p
		end
	end
	local selDef = self:selectedDef()
	local now = os.clock()

	-- Topo: andar e turno.
	Widgets.label(
		root,
		string.format("Andar 1 · Etapa %d/%d · Turno %d", self.view.row, self.view.rowCount, combat.turn),
		{
			Size = UDim2.new(1, 0, 0, 30),
			Position = UDim2.fromOffset(0, 6),
			TextColor3 = Theme.color.muted,
		}
	)

	-- Inimigos.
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
				self.remotes.Aim:FireServer(e.index)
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

	-- Grupo.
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
		local extra = Theme.statusText(p.statuses)
		local aim = self.aims[p.name]
		if aim and now - aim.at < AIM_SECONDS then
			local target = aim.target and combat.enemies[aim.target]
			extra = if target then "🎯 mirando em " .. target.name else "🎯 escolhendo alvo"
		end
		local reaction = self.reactions[p.name]
		if reaction and now - reaction.at < 3 then
			extra = (Theme.REACTIONS[reaction.emote] or "") .. "  " .. extra
		end
		Widgets.label(panel, extra, {
			Size = UDim2.new(1, -10, 0, 56),
			Position = UDim2.fromOffset(5, 68),
			TextSize = 17,
			TextColor3 = Theme.color.muted,
		})
	end

	-- Mão e botões.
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

	if me and me.alive then
		Widgets.label(
			side,
			"⚡ " .. me.energy,
			{ Size = UDim2.fromOffset(220, 50), Font = Theme.fontBold, TextSize = 40 }
		)
		Widgets.label(
			side,
			string.format("Compra %d · Descarte %d", combat.pile.draw, combat.pile.discard),
			{
				Size = UDim2.fromOffset(220, 30),
				TextColor3 = Theme.color.muted,
				TextSize = 18,
			}
		)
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
		local hand = Widgets.frame(bottom, {
			Size = UDim2.new(1, -270, 1, -20),
			Position = UDim2.fromOffset(10, 10),
			BackgroundTransparency = 1,
		})
		Widgets.row(hand, 10)
		local hint = if selDef and selDef.target == "Enemy"
			then "Toque num inimigo"
			elseif selDef and selDef.target == "Ally" then "Toque num aliado"
			else nil
		for order, c in combat.hand do
			local playable = not me.skipped and c.cost <= me.energy
			Widgets.card(hand, c.id, c.upgraded, function()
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
					self.remotes.Aim:FireServer(nil)
				end
				self:render()
			end, { playable = playable, selected = self.selected == c.uid, order = order })
		end
		if hint then
			Widgets.label(root, hint, {
				Size = UDim2.new(1, 0, 0, 30),
				Position = UDim2.new(0, 0, 1, -322),
				TextColor3 = Theme.color.highlight,
				Font = Theme.fontBold,
			})
		end
	else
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
	end
end

return CombatScreen
