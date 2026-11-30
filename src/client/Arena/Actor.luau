--!strict
-- Um personagem na arena 3D (herói ou monstro): modelo, raiz animável, placa com vida
-- e intenção, destaque de alvo e clarão de golpe.
--
-- A raiz é ancorada e reposicionada todo quadro pela Arena:
--   raiz = CFrame.new(offset.Position) * base * offset.Rotation * respiração
-- Assim os avanços (offset, em coordenadas do mundo) não brigam com a respiração.

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Parent:WaitForChild("Ui").Theme)

local Actor = {}
Actor.__index = Actor

export type Joint = { motor: Motor6D, rest: CFrame }

local function tween(
	inst: Instance,
	seconds: number,
	props: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
): Tween
	local t = TweenService:Create(
		inst,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		props
	)
	t:Play()
	return t
end
Actor.tween = tween

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Theme.fontBold
	l.TextColor3 = Theme.color.text
	l.TextScaled = true
	l.TextStrokeTransparency = 0.3
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function frame(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end

local function corner(parent: Instance, scale: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = parent
end

-- model: já montado, com `root` ancorada. Ele é movido para `base`.
-- side: "Player" | "Enemy"; id: UserId ou índice do inimigo.
function Actor.new(model: Model, root: BasePart, side: string, id: number, folder: Instance)
	-- Altura e distância da raiz até o chão, medidas com o modelo parado.
	local boxCf, boxSize = model:GetBoundingBox()
	local floorY = boxCf.Position.Y - boxSize.Y / 2
	local rootAbove = root.Position.Y - floorY
	local height = boxSize.Y

	local self = setmetatable({
		model = model,
		root = root,
		side = side,
		id = id,
		height = height,
		rootAbove = rootAbove,
		width = math.max(boxSize.X, boxSize.Z),
		base = root.CFrame,
		offset = Instance.new("CFrameValue"),
		idleAmp = if side == "Enemy" then 0.18 else 0.04,
		idleSpeed = 1.6 + math.random() * 0.6,
		idlePhase = math.random() * 6,
		alive = true,
		deadShown = false,
		joints = {} :: { [string]: Joint },
		maxHp = 1,
		index = 0, -- posição no grupo (jogadores), para mirar aliados
		gui = {} :: { [string]: any },
	}, Actor)

	self.offset.Parent = model
	model.Parent = folder

	local hl = Instance.new("Highlight")
	hl.Adornee = model
	hl.FillTransparency = 1
	hl.OutlineTransparency = 1
	hl.OutlineColor = Theme.color.highlight
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = model
	self.highlight = hl

	self:buildBillboard(folder)
	self:buildAuras(folder)
	return self
end

-- Peça invisível presa no meio do corpo (fica fora do modelo para não entrar no destaque).
local function attached(self: any, folder: Instance, name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Shape = Enum.PartType.Ball
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = self.root.CFrame * CFrame.new(0, self.height / 2 - self.rootAbove, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = self.root
	weld.Part1 = p
	weld.Parent = p
	p.Parent = folder
	return p
end

-- Bolha de escudo e fogo da queimadura, ligados conforme o estado.
function Actor.buildAuras(self: any, folder: Instance)
	local s = math.max(self.width, self.height) * 1.08
	local bubble = attached(self, folder, "ShieldBubble", Vector3.one * s)
	bubble.Material = Enum.Material.ForceField
	bubble.Color = Theme.color.shield
	self.bubble = bubble
	self.bubbleOn = false

	local core = attached(self, folder, "BurnCore", Vector3.one * 0.5)
	local fire = Instance.new("Fire")
	fire.Size = math.clamp(self.width * 0.9, 3, 9)
	fire.Heat = 7
	fire.Color = Color3.fromRGB(255, 120, 30)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 80)
	fire.Enabled = false
	fire.Parent = core
	self.fire = fire
	self.auras = { bubble, core }
end

function Actor.setShield(self: any, block: number)
	local on = block > 0 and self.alive
	if on == self.bubbleOn then
		return
	end
	self.bubbleOn = on
	tween(self.bubble, 0.3, { Transparency = if on then 0 else 1 })
end

function Actor.setBurning(self: any, on: boolean)
	self.fire.Enabled = on and self.alive
end

-- Pé do personagem: `ground` é o ponto no chão, `facing` a direção para onde olha.
function Actor.place(self: any, ground: Vector3, facing: Vector3)
	local pos = ground + Vector3.new(0, self.rootAbove, 0)
	self.base = CFrame.lookAt(pos, pos + facing)
	self.root.CFrame = self.base
end

function Actor.step(self: any, t: number)
	local idle = CFrame.identity
	if self.alive then
		idle = CFrame.new(0, math.sin(t * self.idleSpeed + self.idlePhase) * self.idleAmp, 0)
	end
	local o = self.offset.Value
	self.root.CFrame = CFrame.new(o.Position) * self.base * o.Rotation * idle
end

-- Ponto do mundo no meio do corpo (alvo de projéteis).
function Actor.center(self: any): Vector3
	return self.root.Position + Vector3.new(0, self.height / 2 - self.rootAbove, 0)
end

function Actor.top(self: any): Vector3
	return self.root.Position + Vector3.new(0, self.height - self.rootAbove, 0)
end

function Actor.forward(self: any): Vector3
	-- Direção no chão de quem está do outro lado.
	return if self.side == "Player" then Vector3.new(1, 0, 0) else Vector3.new(-1, 0, 0)
end

-- ───────── Placa (vida, escudo, intenção, status) ─────────

function Actor.buildBillboard(self: any, folder: Instance)
	local bb = Instance.new("BillboardGui")
	bb.Adornee = self.root
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Size = UDim2.fromScale(5.2, 2.3) -- em studs: cresce junto com a cena
	bb.StudsOffsetWorldSpace = Vector3.new(0, self.height - self.rootAbove + 1.5, 0)
	bb.Parent = folder
	self.billboard = bb

	local g = self.gui
	-- linha 1: intenção (monstro) ou nome (jogador)
	g.title = label(bb, {
		Size = UDim2.fromScale(1, 0.32),
		TextColor3 = if self.side == "Enemy" then Theme.color.highlight else Theme.color.text,
		Text = "",
	})
	g.name = label(bb, {
		Size = UDim2.fromScale(1, 0.2),
		Position = UDim2.fromScale(0, 0.32),
		Font = Theme.font,
		Text = "",
	})
	local back = frame(bb, {
		Size = UDim2.fromScale(0.78, 0.2),
		Position = UDim2.fromScale(0.02, 0.54),
		BackgroundColor3 = Theme.color.hpBack,
	})
	corner(back, 0.4)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.color.shield
	stroke.Thickness = 2
	stroke.Enabled = false
	stroke.Parent = back
	g.backStroke = stroke
	g.hpFill = frame(back, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.color.hpFill })
	corner(g.hpFill, 0.4)
	g.hpText = label(
		back,
		{ Size = UDim2.fromScale(1, 0.9), Position = UDim2.fromScale(0, 0.05), ZIndex = 2, Text = "" }
	)
	g.shield = label(bb, {
		Size = UDim2.fromScale(0.2, 0.22),
		Position = UDim2.fromScale(0.8, 0.53),
		TextColor3 = Theme.color.shield,
		Text = "",
	})
	g.info = label(bb, {
		Size = UDim2.fromScale(1, 0.22),
		Position = UDim2.fromScale(0, 0.77),
		Font = Theme.font,
		TextColor3 = Theme.color.muted,
		Text = "",
	})
end

function Actor.setBars(self: any, hp: number, maxHp: number, block: number, animate: boolean)
	self.maxHp = maxHp
	local g = self.gui
	local size = UDim2.fromScale(math.clamp(hp / math.max(1, maxHp), 0, 1), 1)
	if animate then
		tween(g.hpFill, 0.3, { Size = size })
	else
		g.hpFill.Size = size
	end
	g.hpText.Text = string.format("%d/%d", hp, maxHp)
	-- Com escudo a barra fica azul e o número do escudo aparece ao lado.
	local shielded = block > 0
	local color = if shielded then Theme.color.shield else Theme.color.hpFill
	if animate then
		tween(g.hpFill, 0.2, { BackgroundColor3 = color })
	else
		g.hpFill.BackgroundColor3 = color
	end
	g.backStroke.Enabled = shielded
	g.shield.Text = if shielded then "🛡" .. block else ""
	self:setShield(block)
end

function Actor.setTexts(self: any, title: string, name: string, info: string)
	self.gui.title.Text = title
	self.gui.name.Text = name
	self.gui.info.Text = info
end

function Actor.setTargetable(self: any, on: boolean)
	self.highlight.OutlineTransparency = if on then 0 else 1
end

-- ───────── Animações básicas ─────────

function Actor.tweenOffset(
	self: any,
	to: CFrame,
	seconds: number,
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
): Tween
	return tween(self.offset, seconds, { Value = to }, style, dir)
end

-- Avança `distance` studs na direção do inimigo e volta. Espera até o ponto mais longe.
function Actor.lunge(self: any, distance: number, seconds: number, lift: number?)
	local f = self:forward() * distance + Vector3.new(0, lift or 0, 0)
	self:tweenOffset(CFrame.new(f), seconds * 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.wait(seconds * 0.4)
	self:tweenOffset(CFrame.identity, seconds * 0.6, Enum.EasingStyle.Back)
end

-- Recuo e tremida de quem levou o golpe.
function Actor.knockback(self: any, strength: number)
	local back = -self:forward() * 0.9 * strength
	local tilt = CFrame.Angles(0, 0, math.rad(8 * strength) * (if self.side == "Player" then 1 else -1))
	self:tweenOffset(CFrame.new(back) * tilt, 0.08)
	task.delay(0.1, function()
		if self.alive then
			self:tweenOffset(CFrame.identity, 0.3, Enum.EasingStyle.Back)
		end
	end)
end

function Actor.flash(self: any, color: Color3)
	local hl = self.highlight
	hl.FillColor = color
	hl.FillTransparency = 0.25
	tween(hl, 0.35, { FillTransparency = 1 })
end

-- Texto que sobe da cabeça e some.
function Actor.float(self: any, text: string, color: Color3, size: number?)
	local s = size or 1
	local bb = Instance.new("BillboardGui")
	bb.Adornee = self.root
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Size = UDim2.fromScale(4 * s, 1.3 * s)
	local start = Vector3.new((math.random() - 0.5) * 1.6, self.height * 0.65 - self.rootAbove, 0)
	bb.StudsOffsetWorldSpace = start
	bb.Parent = self.billboard.Parent
	local l = label(
		bb,
		{ Size = UDim2.fromScale(1, 1), TextColor3 = color, Text = text, TextStrokeTransparency = 0 }
	)
	tween(bb, 1, { StudsOffsetWorldSpace = start + Vector3.new(0, 2.6, 0) })
	task.delay(0.6, function()
		tween(l, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	task.delay(1.05, function()
		bb:Destroy()
	end)
end

-- ───────── Articulações (gestos) ─────────

function Actor.addJoint(self: any, name: string, motor: Motor6D)
	self.joints[name] = { motor = motor, rest = motor.C0 }
end

-- Gira a articulação `rot` (no espaço da peça-mãe, em volta do próprio pivô) a partir do repouso.
function Actor.pose(
	self: any,
	name: string,
	rot: CFrame,
	seconds: number,
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
	local j = self.joints[name]
	if not j then
		return
	end
	tween(j.motor, seconds, { C0 = j.rest * rot }, style, dir)
end

-- Gira a articulação a partir do repouso, com a rotação dada no espaço da peça-mãe.
function Actor.poseParent(self: any, name: string, rot: CFrame, seconds: number, style: Enum.EasingStyle?)
	local j = self.joints[name]
	if not j then
		return
	end
	local goal = CFrame.new(j.rest.Position) * rot * j.rest.Rotation
	tween(j.motor, seconds, { C0 = goal }, style)
end

function Actor.relax(self: any, seconds: number)
	for _, j in self.joints do
		tween(j.motor, seconds, { C0 = j.rest }, Enum.EasingStyle.Quad)
	end
end

-- ───────── Morte ─────────

function Actor.setDead(self: any, animate: boolean)
	self.alive = false
	if self.deadShown then
		return
	end
	self.deadShown = true
	self:setTargetable(false)
	self.fire.Enabled = false
	self:setShield(0)
	if self.side == "Enemy" then
		self:dissolve(animate)
		return
	end
	local seconds = if animate then 0.7 else 0
	local fall = if self.side == "Enemy"
		then CFrame.new(0, -self.height * 0.25, 0) * CFrame.Angles(0, 0, math.rad(-35))
		else CFrame.new(0, -self.rootAbove * 0.5, 0) * CFrame.Angles(0, 0, math.rad(75))
	if animate then
		self:tweenOffset(fall, seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	else
		self.offset.Value = fall
	end
	local fade = if self.side == "Enemy" then 0.75 else 0.45
	for _, d in self.model:GetDescendants() do
		if d:IsA("BasePart") and d ~= self.root then
			local goal = math.max(d.Transparency, fade)
			if animate then
				tween(d, seconds, { Transparency = goal })
			else
				d.Transparency = goal
			end
		elseif d:IsA("Decal") then
			d.Transparency = fade
		elseif d:IsA("ParticleEmitter") or d:IsA("PointLight") or d:IsA("Fire") then
			(d :: any).Enabled = false
		end
	end
	self.gui.title.Text = if self.side == "Enemy" then "Derrotado" else self.gui.title.Text
end

-- Morte do monstro: clarão branco, treme, se desfaz em fumaça e faíscas e some.
function Actor.dissolve(self: any, animate: boolean)
	local parts = {}
	for _, d in self.model:GetDescendants() do
		if d:IsA("BasePart") and d ~= self.root then
			table.insert(parts, d)
		elseif d:IsA("ParticleEmitter") or d:IsA("PointLight") or d:IsA("Fire") then
			(d :: any).Enabled = false
		elseif d:IsA("Decal") then
			d.Transparency = 1
		end
	end
	if not animate then
		for _, p in parts do
			p.Transparency = 1
		end
		self.billboard.Enabled = false
		return
	end
	local hl = self.highlight
	hl.FillColor = Color3.new(1, 1, 1)
	hl.FillTransparency = 0
	-- treme parado por um instante
	task.spawn(function()
		for i = 1, 6 do
			self.offset.Value = CFrame.new((if i % 2 == 0 then 1 else -1) * 0.25, 0, 0)
			task.wait(0.035)
		end
		self.offset.Value = CFrame.identity
		-- fumaça escura + faíscas na cor do monstro
		local core = self.auras[2]
		local smoke = Instance.new("ParticleEmitter")
		smoke.Color = ColorSequence.new(Color3.fromRGB(40, 30, 50))
		smoke.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 3) })
		smoke.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		smoke.Lifetime = NumberRange.new(0.8, 1.4)
		smoke.Speed = NumberRange.new(2, 6)
		smoke.SpreadAngle = Vector2.new(180, 180)
		smoke.Acceleration = Vector3.new(0, 4, 0)
		smoke.Rate = 0
		smoke.Parent = core
		local sparks = Instance.new("ParticleEmitter")
		sparks.Color = ColorSequence.new(if parts[1] then parts[1].Color else Color3.new(1, 1, 1))
		sparks.LightEmission = 1
		sparks.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		sparks.Lifetime = NumberRange.new(0.6, 1.2)
		sparks.Speed = NumberRange.new(4, 10)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Acceleration = Vector3.new(0, 6, 0)
		sparks.Rate = 0
		sparks.Parent = core
		smoke:Emit(math.floor(12 + self.height * 3))
		sparks:Emit(math.floor(20 + self.height * 4))
		tween(hl, 0.6, { FillTransparency = 1 })
		self:tweenOffset(
			CFrame.new(0, -self.height * 0.3, 0),
			0.7,
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.In
		)
		for _, p in parts do
			tween(p, 0.6, { Transparency = 1 })
		end
		tween(self.gui.title, 0.4, { TextTransparency = 1 })
		task.wait(0.5)
		self.billboard.Enabled = false
	end)
end

function Actor.destroy(self: any)
	for _, a in self.auras do
		a:Destroy()
	end
	self.billboard:Destroy()
	self.model:Destroy()
end

return Actor
