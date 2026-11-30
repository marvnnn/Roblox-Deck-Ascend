--!strict
-- Animações do combate: golpes, tremidas, números flutuantes, projéteis e faixas de turno.
-- As que recebem `seconds` esperam (yield) até o ponto de impacto.

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local Fx = {}

function Fx.tween(
	inst: Instance,
	seconds: number,
	props: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?,
	repeats: number?,
	reverses: boolean?
): Tween
	local t = TweenService:Create(
		inst,
		TweenInfo.new(
			seconds,
			style or Enum.EasingStyle.Quad,
			direction or Enum.EasingDirection.Out,
			repeats or 0,
			reverses or false
		),
		props
	)
	t:Play()
	return t
end

-- Centro de um elemento nas coordenadas da camada (base 1280×720, antes do UIScale).
function Fx.centerIn(layer: GuiObject, el: GuiObject): Vector2
	local scale = layer.AbsoluteSize.X / Theme.BASE.X
	if scale <= 0 then
		scale = 1
	end
	return (el.AbsolutePosition + el.AbsoluteSize / 2 - layer.AbsolutePosition) / scale
end

local function textLabel(layer: Instance, at: Vector2, text: string, color: Color3, size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Size = UDim2.fromOffset(260, size + 16)
	l.Position = UDim2.fromOffset(at.X, at.Y)
	l.Font = Theme.fontBold
	l.TextSize = size
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.15
	l.Text = text
	l.ZIndex = 50
	l.Parent = layer
	return l
end

-- Número/texto que salta, sobe e some.
function Fx.floatText(layer: Instance, at: Vector2, text: string, color: Color3, size: number?)
	local l = textLabel(layer, at + Vector2.new(math.random(-16, 16), 0), text, color, size or 40)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = l
	Fx.tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	Fx.tween(l, 1, { Position = l.Position - UDim2.fromOffset(0, 70) })
	task.delay(0.6, function()
		if l.Parent then
			Fx.tween(l, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
	end)
	task.delay(1.05, function()
		l:Destroy()
	end)
end

-- Faixa no meio da tela ("Turno dos inimigos").
function Fx.banner(layer: Instance, text: string, color: Color3)
	local band = Instance.new("Frame")
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromOffset(Theme.BASE.X / 2, 250)
	band.Size = UDim2.fromOffset(Theme.BASE.X, 0)
	band.BackgroundColor3 = Theme.color.bg
	band.BackgroundTransparency = 0.15
	band.BorderSizePixel = 0
	band.ZIndex = 40
	band.ClipsDescendants = true
	band.Parent = layer
	local l = textLabel(band, Vector2.new(Theme.BASE.X / 2, 36), text, color, 40)
	l.ZIndex = 41
	Fx.tween(band, 0.18, { Size = UDim2.fromOffset(Theme.BASE.X, 72) }, Enum.EasingStyle.Back)
	task.delay(0.75, function()
		if band.Parent then
			Fx.tween(
				band,
				0.18,
				{ Size = UDim2.fromOffset(Theme.BASE.X, 0) },
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.In
			)
		end
	end)
	task.delay(1, function()
		band:Destroy()
	end)
end

-- Avança na direção (dx, dy) e volta. Espera até o ponto mais longe (o impacto).
function Fx.lunge(body: GuiObject, dx: number, dy: number, seconds: number)
	Fx.tween(
		body,
		seconds * 0.4,
		{ Position = UDim2.fromOffset(dx, dy) },
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.In
	)
	task.wait(seconds * 0.4)
	Fx.tween(body, seconds * 0.6, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Back)
end

-- Tremida de quem levou o golpe. O corpo sempre descansa em (0, 0) dentro do slot.
function Fx.shake(body: GuiObject, strength: number)
	task.spawn(function()
		for _, k in { 1, -1, 0.7, -0.7, 0.35, -0.2, 0 } do
			if not body.Parent then
				return
			end
			body.Position = UDim2.fromOffset(k * strength, 0)
			task.wait(0.03)
		end
	end)
end

-- Clarão colorido por cima do painel.
function Fx.flash(cover: Frame, color: Color3)
	cover.BackgroundColor3 = color
	cover.BackgroundTransparency = 0.3
	Fx.tween(cover, 0.35, { BackgroundTransparency = 1 })
end

-- Projétil voando de `from` até `to`. Espera até chegar.
function Fx.projectile(layer: Instance, from: Vector2, to: Vector2, icon: string, seconds: number)
	local l = textLabel(layer, from, icon, Theme.color.highlight, 48)
	l.Size = UDim2.fromOffset(70, 70)
	l.Rotation = math.deg(math.atan2(to.Y - from.Y, to.X - from.X)) + 90
	Fx.tween(
		l,
		seconds,
		{ Position = UDim2.fromOffset(to.X, to.Y) },
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.In
	)
	task.wait(seconds)
	l:Destroy()
	-- estouro no alvo
	local burst = textLabel(layer, to, "💥", Theme.color.highlight, 56)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = burst
	Fx.tween(scale, 0.25, { Scale = 1.4 })
	Fx.tween(burst, 0.25, { TextTransparency = 1, TextStrokeTransparency = 1 })
	task.delay(0.3, function()
		burst:Destroy()
	end)
end

-- Pulso rápido (escala vai e volta).
function Fx.pulse(scale: UIScale, to: number, seconds: number)
	Fx.tween(scale, seconds / 2, { Scale = to }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true)
end

return Fx
