--!strict
-- Arena 3D do combate, construída só no cliente (nada disso existe no servidor).
-- Grupo à esquerda, monstros à direita, câmera de lado e fixa. As cartas ficam
-- na interface 2D por cima, na parte de baixo da tela.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Actor = require(script.Parent.Actor)
local Monsters = require(script.Parent.Monsters)
local Heroes = require(script.Parent.Heroes)

local Arena = {}
Arena.__index = Arena

local ORIGIN = Vector3.new(0, 400, 4000) -- longe do mundo do jogo
local FOV = 40
local HAND_FRACTION = 0.4 -- a mão de cartas cobre ~40% de baixo da tela
local GAP = 5 -- espaço entre o grupo e os monstros (de cada lado do centro)

local tween = Actor.tween

local function part(parent: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- Clareira na floresta.
local function buildScenery(folder: Instance)
	local o = ORIGIN
	part(folder, {
		Name = "Ground",
		Size = Vector3.new(200, 2, 120),
		CFrame = CFrame.new(o + Vector3.new(0, -1, -20)),
		Color = Color3.fromRGB(64, 104, 48),
		Material = Enum.Material.Grass,
	})
	local clearing = part(folder, {
		Size = Vector3.new(0.4, 46, 22),
		CFrame = CFrame.new(o + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(110, 90, 60),
		Material = Enum.Material.Ground,
		Shape = Enum.PartType.Cylinder,
	})
	clearing.Name = "Clearing"
	local rng = Random.new(7)
	for i = 1, 26 do
		local x = -60 + (i - 1) * 4.8 + rng:NextNumber(-1.5, 1.5)
		local z = -12 - rng:NextNumber(0, 22)
		local h = rng:NextNumber(12, 20)
		local w = rng:NextNumber(1.4, 2.4)
		part(folder, {
			Size = Vector3.new(w, h, w),
			CFrame = CFrame.new(o + Vector3.new(x, h / 2, z)),
			Color = Color3.fromRGB(80 + rng:NextInteger(-10, 10), 56, 38),
			Material = Enum.Material.Wood,
		})
		local leaf = rng:NextNumber(8, 13)
		part(folder, {
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * leaf,
			CFrame = CFrame.new(o + Vector3.new(x, h + leaf * 0.25, z)),
			Color = Color3.fromRGB(40 + rng:NextInteger(0, 30), 95 + rng:NextInteger(0, 40), 40),
			Material = Enum.Material.Grass,
		})
	end
	for _ = 1, 10 do
		local s = rng:NextNumber(1, 2.5)
		part(folder, {
			Size = Vector3.new(s * 1.4, s, s),
			CFrame = CFrame.new(o + Vector3.new(rng:NextNumber(-30, 30), s * 0.3, rng:NextNumber(-12, -5)))
				* CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 6), rng:NextNumber(0, 1)),
			Color = Color3.fromRGB(110, 110, 115),
			Material = Enum.Material.Slate,
		})
	end
	-- Vagalumes no ar.
	local air = part(folder, {
		Size = Vector3.new(60, 8, 20),
		CFrame = CFrame.new(o + Vector3.new(0, 6, -6)),
		Transparency = 1,
	})
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.fromRGB(255, 240, 150))
	e.LightEmission = 1
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.18),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Lifetime = NumberRange.new(3, 5)
	e.Rate = 6
	e.Speed = NumberRange.new(0.2, 0.6)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = air
end

function Arena.new()
	local folder = Instance.new("Folder")
	folder.Name = "CombatArena"
	folder.Parent = Workspace
	buildScenery(folder)

	local self = setmetatable({
		folder = folder,
		actors = {} :: { any },
		enemies = {} :: { [number]: any },
		players = {} :: { [number]: any },
		enemyIds = {} :: { [number]: string },
		structKey = "",
		camCf = CFrame.new(),
		shakeUntil = 0,
		shakePower = 0,
		connections = {} :: { RBXScriptConnection },
		controls = nil :: any,
		onPick = nil :: ((any) -> ())?,
		onHover = nil :: ((any) -> ())?,
	}, Arena)

	-- Câmera fixa e controles do personagem desligados durante a luta.
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FOV
	pcall(function()
		local module = Players.LocalPlayer:FindFirstChild("PlayerScripts")
			and (Players.LocalPlayer :: any).PlayerScripts:FindFirstChild("PlayerModule")
		if module then
			self.controls = (require(module) :: any):GetControls()
			self.controls:Disable()
		end
	end)

	table.insert(
		self.connections,
		RunService.RenderStepped:Connect(function()
			self:step()
		end)
	)
	table.insert(
		self.connections,
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			self:frameCamera()
		end)
	)
	table.insert(
		self.connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed then
				return
			end
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				local a = self:pick(Vector2.new(input.Position.X, input.Position.Y))
				if a and self.onPick then
					self.onPick(a)
				end
			end
		end)
	)
	table.insert(
		self.connections,
		UserInputService.InputChanged:Connect(function(input, processed)
			if processed or input.UserInputType ~= Enum.UserInputType.MouseMovement then
				return
			end
			local a = self:pick(Vector2.new(input.Position.X, input.Position.Y))
			if a and self.onHover then
				self.onHover(a)
			end
		end)
	)
	return self
end

function Arena.destroy(self: any)
	for _, c in self.connections do
		c:Disconnect()
	end
	self.folder:Destroy()
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = 70
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	if self.controls then
		pcall(function()
			self.controls:Enable()
		end)
	end
end

function Arena.step(self: any)
	local t = os.clock()
	for _, a in self.actors do
		a:step(t)
	end
	local cf = self.camCf
	if t < self.shakeUntil then
		local p = self.shakePower * (self.shakeUntil - t) / 0.3
		cf = cf * CFrame.new((math.random() - 0.5) * p, (math.random() - 0.5) * p, 0)
	end
	Workspace.CurrentCamera.CFrame = cf
end

function Arena.shake(self: any, power: number)
	self.shakeUntil = os.clock() + 0.3
	self.shakePower = power
end

-- ───────── Montagem dos lutadores ─────────

-- Recria os lutadores quando o grupo ou os inimigos mudam.
function Arena.sync(self: any, combat: any): boolean
	local parts = {}
	for _, e in combat.enemies do
		table.insert(parts, "e" .. e.index .. e.id)
	end
	for _, p in combat.players do
		table.insert(parts, "p" .. p.id)
	end
	local key = table.concat(parts, ",")
	if key == self.structKey then
		return false
	end
	local first = self.structKey == ""
	self.structKey = key
	for _, a in self.actors do
		a:destroy()
	end
	self.actors, self.enemies, self.players = {}, {}, {}

	-- Monstros: da esquerda para a direita, a partir do centro.
	local x = GAP
	for _, e in combat.enemies do
		local model, root, joints, extra = Monsters.build(e.id)
		local a = Actor.new(model, root, "Enemy", e.index, self.folder)
		for name, motor in joints do
			a:addJoint(name, motor)
		end
		a.idleAmp = extra.idleAmp or a.idleAmp
		a.spore = extra.spore
		a.heavy = extra.heavy
		a.kind = e.id
		local half = a.width / 2
		x += half
		a:place(ORIGIN + Vector3.new(x, 0, (e.index % 2) * -1.5), Vector3.new(-1, 0, 0.55))
		x += half + 1.5
		if e.index % 2 == 0 then
			a.billboard.StudsOffsetWorldSpace += Vector3.new(0, 1.3, 0)
		end
		self.enemies[e.index] = a
		table.insert(self.actors, a)
	end
	-- Grupo: da direita para a esquerda, a partir do centro, em fileira escalonada.
	for i, p in combat.players do
		local model, root, arms, orb = Heroes.build(p.id)
		local a = Actor.new(model, root, "Player", p.id, self.folder)
		a.arms = arms
		a.orb = orb
		for name, arm in arms do
			a:addJoint(name, arm.motor)
		end
		a.index = i
		local px = -GAP - 1.5 - (i - 1) * 5.2
		a:place(ORIGIN + Vector3.new(px, 0, if i % 2 == 0 then -1.8 else 0.4), Vector3.new(1, 0, 0.55))
		Heroes.playIdle(model)
		if i % 2 == 0 then
			a.billboard.StudsOffsetWorldSpace += Vector3.new(0, 1.3, 0) -- placas vizinhas não se cobrem
		end
		self.players[p.id] = a
		table.insert(self.actors, a)
	end
	self:frameCamera()
	if first then
		self:entrance()
	end
	return true
end

-- Câmera de lado enquadrando todos acima da mão de cartas, em qualquer proporção de tela.
function Arena.frameCamera(self: any)
	local camera = Workspace.CurrentCamera
	local minX, maxX, top = -8, 8, 6
	for _, a in self.actors do
		local p = a.base.Position
		minX = math.min(minX, p.X - ORIGIN.X - a.width / 2)
		maxX = math.max(maxX, p.X - ORIGIN.X + a.width / 2)
		top = math.max(top, a.height + 2.8) -- cabeça + placa
	end
	local size = camera.ViewportSize
	local aspect = if size.Y > 0 then size.X / size.Y else 16 / 9
	local tanV = math.tan(math.rad(FOV / 2))
	local halfW = (maxX - minX) / 2 + 1.5
	-- O chão fica um pouco acima da mão; o topo dos monstros e placas cabe na parte livre.
	local visible = 1 - HAND_FRACTION
	local needV = top / (visible * 2 - 0.08) -- meia altura necessária
	local dist = math.max(halfW / (tanV * aspect), needV / tanV)
	local half = dist * tanV
	-- Centro da tela na altura em que o chão cai logo acima da mão.
	local groundFromTop = visible - 0.04
	local centerY = (groundFromTop - 0.5) * 2 * half
	local focus = ORIGIN + Vector3.new((minX + maxX) / 2, centerY, 0)
	local pitch = math.rad(6)
	local eye = focus + Vector3.new(0, math.sin(pitch) * dist, math.cos(pitch) * dist)
	self.camCf = CFrame.lookAt(eye, focus)
end

-- Monstros brotam do chão, o grupo entra pela esquerda.
function Arena.entrance(self: any)
	local order = 0
	for _, a in self.actors do
		if a.side == "Enemy" then
			order += 1
			a.offset.Value = CFrame.new(0, -a.height - 1, 0)
			task.delay(0.15 + order * 0.25, function()
				self:burst(
					a.base.Position - Vector3.new(0, a.rootAbove - 0.5, 0),
					Color3.fromRGB(120, 95, 60),
					4
				)
				a:tweenOffset(CFrame.identity, 0.55, Enum.EasingStyle.Back)
			end)
		else
			a.offset.Value = CFrame.new(-10, 0, 0)
			a:tweenOffset(CFrame.identity, 0.6 + a.index * 0.1, Enum.EasingStyle.Quad)
		end
	end
end

function Arena.enemy(self: any, index: number): any
	return self.enemies[index]
end

function Arena.player(self: any, id: number): any
	return self.players[id]
end

function Arena.actorOf(self: any, ref: any): any
	if not ref then
		return nil
	end
	return if ref.side == "Enemy" then self.enemies[ref.id] else self.players[ref.id]
end

-- Distância que o monstro anda até ficar na frente do grupo (ou vice-versa).
function Arena.reach(self: any, a: any): number
	local front = if a.side == "Enemy" then -math.huge else math.huge
	for _, o in self.actors do
		if o.side ~= a.side then
			local x = o.base.Position.X
			front = if a.side == "Enemy" then math.max(front, x) else math.min(front, x)
		end
	end
	if front == math.huge or front == -math.huge then
		return 3
	end
	return math.max(0, math.abs(a.base.Position.X - front) - 2.5 - a.width * 0.4)
end

-- Lutador sob o ponto da tela (toque ou mouse), incluindo a placa sobre a cabeça.
function Arena.pick(self: any, point: Vector2): any
	local camera = Workspace.CurrentCamera
	local best, bestDist = nil, math.huge
	for _, a in self.actors do
		if a.alive then
			local feet = a.root.Position - Vector3.new(0, a.rootAbove, 0)
			local head = a:top() + Vector3.new(0, 2.5, 0)
			local s1, on1 = camera:WorldToScreenPoint(feet)
			local s2 = camera:WorldToScreenPoint(head)
			if on1 then
				local h = math.abs(s1.Y - s2.Y)
				local cx = (s1.X + s2.X) / 2
				local halfW = math.max(h * 0.3, 40)
				if math.abs(point.X - cx) <= halfW and point.Y >= s2.Y and point.Y <= s1.Y + 10 then
					local d = math.abs(point.X - cx)
					if d < bestDist then
						best, bestDist = a, d
					end
				end
			end
		end
	end
	return best
end

-- ───────── Efeitos de magia ─────────

local function neon(parent: Instance, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	return part(parent, {
		Size = size,
		Color = color,
		Material = Enum.Material.Neon,
		Shape = shape or Enum.PartType.Ball,
		CastShadow = false,
	})
end

-- Explosão: esfera que cresce e some, com faíscas.
function Arena.burst(self: any, at: Vector3, color: Color3, size: number)
	local ball = neon(self.folder, Vector3.one * 0.5, color)
	ball.Position = at
	ball.Transparency = 0.1
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = size * 3
	l.Brightness = 4
	l.Parent = ball
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.3, 0.6)
	e.Speed = NumberRange.new(8, 16)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = ball
	e:Emit(24)
	tween(ball, 0.35, { Size = Vector3.one * size, Transparency = 1 })
	tween(l, 0.35, { Brightness = 0 })
	task.delay(0.7, function()
		ball:Destroy()
	end)
end

-- Projétil em arco com rastro. Espera até chegar e explode.
function Arena.projectile(
	self: any,
	from: Vector3,
	to: Vector3,
	color: Color3,
	seconds: number,
	size: number?
)
	local s = size or 1
	local ball = neon(self.folder, Vector3.one * s, color)
	ball.Position = from
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, s * 0.35, 0)
	a0.Parent = ball
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -s * 0.35, 0)
	a1.Parent = ball
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(color)
	trail.LightEmission = 1
	trail.Lifetime = 0.25
	trail.Transparency = NumberSequence.new(0, 1)
	trail.Parent = ball
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 8
	light.Brightness = 2
	light.Parent = ball

	local arc = math.min(3, (to - from).Magnitude * 0.15)
	local start = os.clock()
	while ball.Parent do
		local k = math.min(1, (os.clock() - start) / seconds)
		ball.Position = from:Lerp(to, k) + Vector3.new(0, math.sin(k * math.pi) * arc, 0)
		if k >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	ball:Destroy()
	self:burst(to, color, 3.5 * s)
end

-- Anel mágico no chão de um lutador (escudo, cura, energia).
function Arena.ring(self: any, a: any, color: Color3)
	local feet = a.root.Position - Vector3.new(0, a.rootAbove - 0.15, 0)
	local disc = neon(self.folder, Vector3.new(0.2, 1, 1), color, Enum.PartType.Cylinder)
	disc.CFrame = CFrame.new(feet) * CFrame.Angles(0, 0, math.rad(90))
	disc.Transparency = 0.2
	local w = math.max(3, a.width + 1)
	tween(disc, 0.45, { Size = Vector3.new(0.2, w, w), Transparency = 1 })
	local column = neon(self.folder, Vector3.new(w * 0.7, 0.2, w * 0.7), color, Enum.PartType.Block)
	column.Transparency = 0.6
	column.CFrame = CFrame.new(feet)
	tween(column, 0.45, {
		Size = Vector3.new(w * 0.7, a.height, w * 0.7),
		CFrame = CFrame.new(feet + Vector3.new(0, a.height / 2, 0)),
		Transparency = 1,
	})
	task.delay(0.5, function()
		disc:Destroy()
		column:Destroy()
	end)
end

return Arena
