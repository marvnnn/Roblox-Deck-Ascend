--!strict
-- Telas de recompensa, loja e fogueira.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cards = require(Shared.Data.Cards)
local Relics = require(Shared.Data.Relics)
local Config = require(Shared.Data.Config)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

local ChoiceScreens = {}
ChoiceScreens.__index = ChoiceScreens

function ChoiceScreens.mount(parent: Instance, remotes: { [string]: RemoteEvent })
	local root = Widgets.frame(parent, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	return setmetatable(
		{ root = root, remotes = remotes, view = nil :: any, picking = nil :: string? },
		ChoiceScreens
	)
end

function ChoiceScreens.destroy(self: any)
	self.root:Destroy()
end

function ChoiceScreens.update(self: any, view: any)
	if not self.view or self.view.phase ~= view.phase then
		self.picking = nil
	end
	self.view = view
	self:render()
end

local function title(root: Instance, text: string)
	Widgets.label(root, text, {
		Size = UDim2.new(1, 0, 0, 60),
		Position = UDim2.fromOffset(0, 20),
		Font = Theme.fontBold,
		TextSize = 40,
	})
end

local function footer(root: Instance, view: any)
	local me = view.me
	local relicNames = {}
	for _, id in me.relics do
		table.insert(relicNames, Relics.get(id).name)
	end
	local text = string.format("❤ %d/%d   🪙 %d", me.hp, me.maxHp, me.gold)
	if #relicNames > 0 then
		text ..= "   Relíquias: " .. table.concat(relicNames, ", ")
	end
	if #view.waitingFor > 0 then
		text ..= "\nEsperando: " .. table.concat(view.waitingFor, ", ")
	end
	Widgets.label(root, text, {
		Size = UDim2.new(1, -40, 0, 70),
		Position = UDim2.new(0, 20, 1, -80),
		TextColor3 = Theme.color.muted,
	})
end

-- Grade com as cartas do baralho, para remover ou melhorar.
local function deckPicker(root: Instance, deck: { any }, filter: (any) -> boolean, onPick: (number) -> ())
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -80, 0, 470)
	scroll.Position = UDim2.fromOffset(40, 100)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 10
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(150, 210)
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.Parent = scroll
	for _, c in deck do
		if filter(c) then
			Widgets.card(scroll, c.id, c.upgraded, function()
				onPick(c.uid)
			end)
		end
	end
	scroll.Parent = root
end

function ChoiceScreens.render(self: any)
	local root = self.root
	Widgets.clear(root)
	local view = self.view
	if view.phase == "Reward" then
		self:renderReward(root, view)
	elseif view.phase == "Shop" then
		self:renderShop(root, view)
	elseif view.phase == "Rest" then
		self:renderRest(root, view)
	end
	footer(root, view)
end

function ChoiceScreens.renderReward(self: any, root: Instance, view: any)
	local legendary = view.node == "Boss"
	title(root, if legendary then "👑 Escolha sua lendária" else "Vitória! Escolha uma carta")
	if view.chosen then
		Widgets.label(
			root,
			"Escolha feita.",
			{ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 300) }
		)
		return
	end
	local row = Widgets.frame(root, {
		Size = UDim2.new(1, 0, 0, 230),
		Position = UDim2.fromOffset(0, 150),
		BackgroundTransparency = 1,
	})
	Widgets.row(row, 30)
	for i, id in view.choices or {} do
		Widgets.card(row, id, false, function()
			self.remotes.ChooseReward:FireServer(id)
		end, { order = i, extra = if Cards.get(id).rarity == "Legendary" then "Lendária" else nil })
	end
	if not legendary then
		Widgets.button(root, "Pular", function()
			self.remotes.ChooseReward:FireServer(nil)
		end, { Position = UDim2.new(0.5, -100, 0, 420) })
	end
end

function ChoiceScreens.renderShop(self: any, root: Instance, view: any)
	local shop = view.shop
	if self.picking == "Remove" then
		title(root, "Escolha a carta para remover (" .. Config.PRICE.Remove .. " de Ouro)")
		deckPicker(root, view.me.deck, function()
			return true
		end, function(uid)
			self.picking = nil
			self.remotes.ShopBuy:FireServer("Remove", uid)
		end)
		Widgets.button(root, "Voltar", function()
			self.picking = nil
			self:render()
		end, { Position = UDim2.new(0.5, -100, 1, -180) })
		return
	end
	title(root, "🪙 Loja")
	if view.chosen then
		Widgets.label(
			root,
			"Você saiu da loja.",
			{ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 300) }
		)
		return
	end
	local row = Widgets.frame(root, {
		Size = UDim2.new(1, 0, 0, 230),
		Position = UDim2.fromOffset(0, 100),
		BackgroundTransparency = 1,
	})
	Widgets.row(row, 20)
	for i, item in shop.cards do
		local affordable = not item.sold and view.me.gold >= item.price
		Widgets.card(row, item.id, false, function()
			if affordable then
				self.remotes.ShopBuy:FireServer("Card", i)
			end
		end, {
			order = i,
			playable = affordable,
			extra = if item.sold then "Vendido" else "🪙 " .. item.price,
		})
	end
	local actions = Widgets.frame(root, {
		Size = UDim2.new(1, 0, 0, 100),
		Position = UDim2.fromOffset(0, 360),
		BackgroundTransparency = 1,
	})
	Widgets.row(actions, 20)
	if shop.relic then
		local relic = Relics.get(shop.relic.id)
		Widgets.button(
			actions,
			if shop.relic.sold
				then relic.name .. " (vendida)"
				else string.format("%s — 🪙 %d\n%s", relic.name, shop.relic.price, relic.text),
			function()
				if not shop.relic.sold then
					self.remotes.ShopBuy:FireServer("Relic", nil)
				end
			end,
			{ Size = UDim2.fromOffset(380, 90), TextSize = 17, LayoutOrder = 1 }
		)
	end
	Widgets.button(
		actions,
		if shop.removalUsed then "Remoção usada" else "Remover carta — 🪙 " .. Config.PRICE.Remove,
		function()
			if not shop.removalUsed then
				self.picking = "Remove"
				self:render()
			end
		end,
		{ Size = UDim2.fromOffset(280, 90), LayoutOrder = 2 }
	)
	Widgets.button(actions, "Sair da loja", function()
		self.remotes.LeaveShop:FireServer()
	end, { Size = UDim2.fromOffset(220, 90), BackgroundColor3 = Theme.color.good, LayoutOrder = 3 })
end

function ChoiceScreens.renderRest(self: any, root: Instance, view: any)
	if self.picking == "Upgrade" then
		title(root, "Escolha a carta para melhorar")
		deckPicker(root, view.me.deck, function(c)
			return not c.upgraded
		end, function(uid)
			self.picking = nil
			self.remotes.Rest:FireServer("Upgrade", uid)
		end)
		Widgets.button(root, "Voltar", function()
			self.picking = nil
			self:render()
		end, { Position = UDim2.new(0.5, -100, 1, -180) })
		return
	end
	title(root, "🔥 Fogueira")
	if view.chosen then
		Widgets.label(
			root,
			"Você descansou.",
			{ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 300) }
		)
		return
	end
	local heal = math.min(view.me.maxHp - view.me.hp, math.ceil(view.me.maxHp * Config.REST_HEAL_PCT))
	local row = Widgets.frame(root, {
		Size = UDim2.new(1, 0, 0, 120),
		Position = UDim2.fromOffset(0, 250),
		BackgroundTransparency = 1,
	})
	Widgets.row(row, 40)
	Widgets.button(row, string.format("Descansar\n(+%d de vida)", heal), function()
		self.remotes.Rest:FireServer("Heal", nil)
	end, { Size = UDim2.fromOffset(300, 110), BackgroundColor3 = Theme.color.good, LayoutOrder = 1 })
	Widgets.button(row, "Melhorar carta", function()
		self.picking = "Upgrade"
		self:render()
	end, { Size = UDim2.fromOffset(300, 110), LayoutOrder = 2 })
end

return ChoiceScreens
