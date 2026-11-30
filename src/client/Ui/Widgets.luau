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
	opts: {
		playable: boolean?,
		selected: boolean?,
		extra: string?,
		order: number?,
		text: string?,
		textColor: Color3?,
	}?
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
	-- Ilustração: fundo em degradê do elemento + ícone (ou imagem, se for rbxassetid).
	local look = Theme.cardArt(cardId)
	local artBox = Widgets.frame(b, {
		Size = UDim2.new(1, -12, 0, 66),
		Position = UDim2.fromOffset(6, 47),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ClipsDescendants = true,
	})
	Widgets.corner(artBox, 8)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(look.from, look.to)
	gradient.Rotation = 90
	gradient.Parent = artBox
	if string.sub(look.icon, 1, 13) == "rbxassetid://" then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.ScaleType = Enum.ScaleType.Crop
		img.Image = look.icon
		img.Parent = artBox
	else
		Widgets.label(artBox, look.icon, {
			Size = UDim2.fromScale(1, 1),
			TextSize = 46,
			TextWrapped = false,
		})
	end
	if def.coop then
		Widgets.label(artBox, "👥 Grupo", {
			Size = UDim2.fromOffset(70, 18),
			Position = UDim2.new(1, -72, 1, -19),
			Font = Theme.fontBold,
			TextSize = 13,
			TextStrokeTransparency = 0.3,
		})
	end
	-- Texto: o combate pode mandar o texto com o dano já recalculado (fraqueza/vulnerável).
	local text = Widgets.label(b, o.text or Cards.textFor(def, upgraded), {
		Size = UDim2.new(1, -12, 0, 62),
		Position = UDim2.fromOffset(6, 115),
		TextColor3 = o.textColor or Theme.color.textDark,
		TextScaled = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 15
	limit.Parent = text
	Widgets.label(b, o.extra or (if def.kind == "Attack" then "Ataque" else "Habilidade"), {
		Size = UDim2.new(1, 0, 0, 26),
		Position = UDim2.new(0, 0, 1, -29),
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
