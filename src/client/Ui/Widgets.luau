--!strict
-- Peças básicas de interface criadas por código.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cards = require(ReplicatedStorage:WaitForChild("Shared").Data.Cards)
local Theme = require(script.Parent.Theme)

local Widgets = {}

local function apply(inst: Instance, props: { [string]: any }?)
	for k, v in props or {} do
		(inst :: any)[k] = v
	end
end

function Widgets.corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 10)
	c.Parent = parent
end

function Widgets.frame(parent: Instance, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Theme.color.panel
	f.BorderSizePixel = 0
	apply(f, props)
	f.Parent = parent
	return f
end

function Widgets.label(parent: Instance, text: string, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Theme.font
	l.TextColor3 = Theme.color.text
	l.TextSize = 20
	l.TextWrapped = true
	l.Text = text
	apply(l, props)
	l.Parent = parent
	return l
end

function Widgets.button(
	parent: Instance,
	text: string,
	onClick: () -> (),
	props: { [string]: any }?
): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = Theme.color.panelLight
	b.BorderSizePixel = 0
	b.Font = Theme.fontBold
	b.TextColor3 = Theme.color.text
	b.TextSize = 22
	b.TextWrapped = true
	b.Text = text
	-- Alvo de toque mínimo (44 px já escalados ficam ≥ 84 px na base).
	b.Size = UDim2.fromOffset(200, 84)
	apply(b, props)
	Widgets.corner(b)
	b.Activated:Connect(onClick)
	b.Parent = parent
	return b
end

function Widgets.row(parent: Instance, padding: number, align: Enum.HorizontalAlignment?): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.HorizontalAlignment = align or Enum.HorizontalAlignment.Center
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.Padding = UDim.new(0, padding)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

function Widgets.column(parent: Instance, padding: number): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Vertical
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.Padding = UDim.new(0, padding)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

function Widgets.stroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- Carta clicável. extra: texto extra no rodapé (ex.: preço).
function Widgets.card(
	parent: Instance,
	cardId: string,
	upgraded: boolean,
	onClick: () -> (),
	opts: { playable: boolean?, selected: boolean?, extra: string?, order: number? }?
): TextButton
	local o = opts or {}
	local def = Cards.get(cardId)
	local b = Instance.new("TextButton")
	b.Text = ""
	b.AutoButtonColor = true
	b.Size = UDim2.fromOffset(150, 210)
	b.BackgroundColor3 = if o.playable == false then Theme.color.disabled else Theme.color.card
	b.BorderSizePixel = 0
	b.LayoutOrder = o.order or 0
	Widgets.corner(b, 12)
	local band = if def.rarity == "Legendary"
		then Theme.color.cardLegendary
		elseif def.kind == "Attack" then Theme.color.cardAttack
		else Theme.color.cardSkill
	Widgets.stroke(b, if o.selected then Theme.color.highlight else band, if o.selected then 5 else 3)
	local top = Widgets.frame(b, { Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = band })
	Widgets.corner(top, 12)
	Widgets.label(top, Cards.nameFor(def, upgraded), {
		Size = UDim2.new(1, -44, 1, 0),
		Position = UDim2.fromOffset(40, 0),
		Font = Theme.fontBold,
		TextSize = 17,
	})
	local cost = Widgets.frame(b, {
		Size = UDim2.fromOffset(36, 36),
		Position = UDim2.fromOffset(4, 4),
		BackgroundColor3 = Theme.color.textDark,
	})
	Widgets.corner(cost, 18)
	Widgets.label(
		cost,
		tostring(def.cost),
		{ Size = UDim2.fromScale(1, 1), Font = Theme.fontBold, TextSize = 22 }
	)
	Widgets.label(b, Cards.textFor(def, upgraded), {
		Size = UDim2.new(1, -16, 1, -90),
		Position = UDim2.fromOffset(8, 52),
		TextColor3 = Theme.color.textDark,
		TextSize = 16,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	Widgets.label(b, o.extra or (if def.kind == "Attack" then "Ataque" else "Habilidade"), {
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.new(0, 0, 1, -34),
		TextColor3 = Theme.color.textDark,
		Font = Theme.fontBold,
		TextSize = 16,
	})
	b.Activated:Connect(onClick)
	b.Parent = parent
	return b
end

function Widgets.clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if not child:IsA("UIScale") then
			child:Destroy()
		end
	end
end

return Widgets
