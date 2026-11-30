--!strict
-- Monstros 3D do andar 1, montados com peças, e os gestos de cada um.
--
-- Para trocar por um modelo feito no Studio/Blender: coloque um Model em
-- ReplicatedStorage.Assets.Monsters.<id> com PrimaryPart = uma peça "Root" na altura dos pés,
-- e a frente do modelo virada para -Z (LookVector). Ele é usado no lugar do modelo de peças.
-- As peças podem vir ancoradas: o jogo solta todas e prende as soltas na raiz.
-- Para ter gestos, use Motor6D com os nomes usados abaixo (Head, Jaw, ArmR, ArmL, Cap...);
-- sem eles o monstro ainda avança, recua e morre, só não mexe braços/cabeça.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Monsters = {}

type Joints = { [string]: Motor6D }

local function newRig(name: string): (Model, Part)
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.4, 0.2, 0.4)
	root.CFrame = CFrame.new(0, 0.1, 0)
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Transparency = 1
	root.Parent = model
	model.PrimaryPart = root
	return model, root
end

type PieceOpts = {
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	shape: string?, -- "Ball" (elipsoide), "Cylinder" (eixo Y), "Wedge" ou nil (bloco)
	transparency: number?,
	pivot: CFrame, -- articulação, no espaço da peça-mãe
	offset: CFrame?, -- centro da peça a partir da articulação
	joint: string?, -- nome da articulação animável
}

-- Peça presa à mãe por um Motor6D cujo pivô é `pivot`.
local function piece(model: Model, joints: Joints, parent: BasePart, o: PieceOpts): BasePart
	local p: BasePart
	if o.shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		p = Instance.new("Part")
	end
	p.Size = o.size
	p.Color = o.color
	p.Material = o.material or Enum.Material.SmoothPlastic
	p.Transparency = o.transparency or 0
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if o.shape == "Ball" or o.shape == "Cylinder" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = if o.shape == "Ball" then Enum.MeshType.Sphere else Enum.MeshType.Cylinder
		mesh.Parent = p
	end
	local offset = o.offset or CFrame.identity
	p.CFrame = parent.CFrame * o.pivot * offset
	local m = Instance.new("Motor6D")
	m.Name = o.joint or "Weld"
	m.Part0 = parent
	m.Part1 = p
	m.C0 = o.pivot
	m.C1 = offset:Inverse()
	m.Parent = p
	if o.joint then
		joints[o.joint] = m
	end
	p.Parent = model
	return p
end

local function eyes(
	model: Model,
	joints: Joints,
	head: BasePart,
	x: number,
	y: number,
	z: number,
	size: number,
	color: Color3
)
	for _, side in { -1, 1 } do
		piece(model, joints, head, {
			size = Vector3.one * size,
			color = color,
			material = Enum.Material.Neon,
			shape = "Ball",
			pivot = CFrame.new(side * x, y, z),
		})
	end
end

local function light(part: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Parent = part
end

local function sparkles(part: BasePart, color: Color3, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0.2)
	e.Lifetime = NumberRange.new(1, 2)
	e.Rate = rate
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = part
end

local RAD = math.rad
local A = CFrame.Angles

-- ───────── Modelos ─────────

local BUILD: { [string]: () -> (Model, BasePart, Joints, { [string]: any }) } = {}

BUILD.lobo_sombrio = function()
	local model, root = newRig("LoboSombrio")
	local j: Joints = {}
	local fur = Color3.fromRGB(52, 50, 64)
	local dark = Color3.fromRGB(32, 30, 40)
	local body = piece(model, j, root, {
		size = Vector3.new(2.2, 1.8, 4),
		color = fur,
		material = Enum.Material.Fabric,
		pivot = CFrame.new(0, 2.3, 0),
		joint = "Body",
	})
	for _, x in { -0.7, 0.7 } do
		for _, z in { -1.4, 1.4 } do
			piece(model, j, body, {
				size = Vector3.new(0.55, 1.7, 0.55),
				color = dark,
				material = Enum.Material.Fabric,
				pivot = CFrame.new(x, -0.8, z),
				offset = CFrame.new(0, -0.7, 0),
			})
		end
	end
	local head = piece(model, j, body, {
		size = Vector3.new(1.6, 1.4, 1.7),
		color = fur,
		material = Enum.Material.Fabric,
		pivot = CFrame.new(0, 0.55, -1.9),
		offset = CFrame.new(0, 0.15, -0.8),
		joint = "Head",
	})
	piece(model, j, head, {
		size = Vector3.new(0.9, 0.6, 1.1),
		color = fur,
		material = Enum.Material.Fabric,
		pivot = CFrame.new(0, -0.15, -0.85),
		offset = CFrame.new(0, 0, -0.5),
	})
	piece(model, j, head, {
		size = Vector3.one * 0.35,
		color = Color3.new(0, 0, 0),
		shape = "Ball",
		pivot = CFrame.new(0, 0.05, -1.95),
	})
	piece(model, j, head, {
		size = Vector3.new(0.8, 0.22, 1.1),
		color = Color3.fromRGB(120, 30, 40),
		pivot = CFrame.new(0, -0.5, -0.6),
		offset = CFrame.new(0, -0.05, -0.55),
		joint = "Jaw",
	})
	eyes(model, j, head, 0.42, 0.25, -0.86, 0.28, Color3.fromRGB(255, 50, 40))
	for _, side in { -1, 1 } do
		piece(model, j, head, {
			size = Vector3.new(0.2, 0.7, 0.5),
			color = dark,
			shape = "Wedge",
			pivot = CFrame.new(side * 0.5, 0.95, 0.1),
		})
	end
	piece(model, j, body, {
		size = Vector3.new(0.4, 0.4, 1.8),
		color = dark,
		material = Enum.Material.Fabric,
		pivot = CFrame.new(0, 0.6, 2),
		offset = A(RAD(35), 0, 0) * CFrame.new(0, 0, 0.8),
		joint = "Tail",
	})
	return model, root, j, {}
end

BUILD.cogumelo_toxico = function()
	local model, root = newRig("CogumeloToxico")
	local j: Joints = {}
	local stem = piece(model, j, root, {
		size = Vector3.new(1.6, 2.4, 1.6),
		color = Color3.fromRGB(235, 225, 200),
		shape = "Cylinder",
		pivot = CFrame.new(0, 1.2, 0),
		joint = "Stem",
	})
	local cap = piece(model, j, stem, {
		size = Vector3.new(4, 2, 4),
		color = Color3.fromRGB(140, 60, 180),
		shape = "Ball",
		pivot = CFrame.new(0, 1.1, 0),
		offset = CFrame.new(0, 0.5, 0),
		joint = "Cap",
	})
	for i = 1, 6 do
		local a = i * math.pi / 3
		piece(model, j, cap, {
			size = Vector3.one * 0.6,
			color = Color3.fromRGB(150, 255, 120),
			material = Enum.Material.Neon,
			shape = "Ball",
			pivot = CFrame.new(math.cos(a) * 1.15, 0.55, math.sin(a) * 1.15),
		})
	end
	eyes(model, j, stem, 0.35, 0.3, -0.72, 0.4, Color3.fromRGB(20, 20, 20))
	piece(model, j, stem, {
		size = Vector3.new(0.6, 0.18, 0.1),
		color = Color3.fromRGB(80, 30, 60),
		pivot = CFrame.new(0, -0.25, -0.8),
	})
	sparkles(cap, Color3.fromRGB(150, 255, 120), 4)
	return model, root, j, { spore = Color3.fromRGB(150, 255, 120) }
end

BUILD.goblin_lanceiro = function()
	local model, root = newRig("GoblinLanceiro")
	local j: Joints = {}
	local skin = Color3.fromRGB(110, 165, 70)
	local leather = Color3.fromRGB(110, 75, 45)
	local torso = piece(model, j, root, {
		size = Vector3.new(1.6, 1.6, 1),
		color = leather,
		material = Enum.Material.Fabric,
		pivot = CFrame.new(0, 2.2, 0),
		joint = "Torso",
	})
	for _, x in { -0.45, 0.45 } do
		piece(model, j, torso, {
			size = Vector3.new(0.6, 1.4, 0.6),
			color = Color3.fromRGB(70, 60, 40),
			pivot = CFrame.new(x, -0.8, 0),
			offset = CFrame.new(0, -0.7, 0),
		})
	end
	local head = piece(model, j, torso, {
		size = Vector3.new(1.3, 1.2, 1.2),
		color = skin,
		pivot = CFrame.new(0, 0.8, 0),
		offset = CFrame.new(0, 0.6, 0),
		joint = "Head",
	})
	for _, side in { -1, 1 } do
		piece(model, j, head, {
			size = Vector3.new(1, 0.3, 0.4),
			color = skin,
			pivot = CFrame.new(side * 0.6, 0.2, 0),
			offset = A(0, 0, RAD(side * 20)) * CFrame.new(side * 0.45, 0, 0),
		})
	end
	eyes(model, j, head, 0.3, 0.15, -0.6, 0.25, Color3.fromRGB(255, 220, 40))
	piece(model, j, head, {
		size = Vector3.new(0.25, 0.3, 0.45),
		color = skin,
		pivot = CFrame.new(0, -0.1, -0.75),
	})
	local armR = piece(model, j, torso, {
		size = Vector3.new(0.45, 1.4, 0.45),
		color = skin,
		pivot = CFrame.new(1.05, 0.6, 0),
		offset = CFrame.new(0, -0.65, 0),
		joint = "ArmR",
	})
	piece(model, j, armR, {
		size = Vector3.new(0.18, 0.18, 5),
		color = Color3.fromRGB(120, 85, 50),
		material = Enum.Material.Wood,
		pivot = CFrame.new(0, -0.65, 0),
		offset = CFrame.new(0, 0, -1),
	})
	piece(model, j, armR, {
		size = Vector3.new(0.35, 0.35, 0.9),
		color = Color3.fromRGB(200, 205, 215),
		material = Enum.Material.Metal,
		pivot = CFrame.new(0, -0.65, -3.9),
	})
	piece(model, j, torso, {
		size = Vector3.new(0.45, 1.4, 0.45),
		color = skin,
		pivot = CFrame.new(-1.05, 0.6, 0),
		offset = CFrame.new(0, -0.65, 0),
		joint = "ArmL",
	})
	return model, root, j, {}
end

BUILD.espirito_do_musgo = function()
	local model, root = newRig("EspiritoDoMusgo")
	local j: Joints = {}
	local glow = Color3.fromRGB(130, 230, 140)
	local body = piece(model, j, root, {
		size = Vector3.new(2.6, 3, 2.6),
		color = glow,
		material = Enum.Material.Neon,
		shape = "Ball",
		transparency = 0.35,
		pivot = CFrame.new(0, 2.8, 0),
		joint = "Body",
	})
	for i = 1, 5 do
		local a = i * 1.3
		piece(model, j, body, {
			size = Vector3.one * (0.6 + (i % 2) * 0.3),
			color = Color3.fromRGB(60, 110, 50),
			material = Enum.Material.Grass,
			shape = "Ball",
			pivot = CFrame.new(math.cos(a) * 1, 1 - i * 0.35, math.sin(a) * 1),
		})
	end
	eyes(model, j, body, 0.45, 0.35, -1.15, 0.5, Color3.fromRGB(10, 30, 15))
	for _, side in { -1, 1 } do
		piece(model, j, body, {
			size = Vector3.new(0.6, 1.6, 0.6),
			color = glow,
			material = Enum.Material.Neon,
			shape = "Ball",
			transparency = 0.35,
			pivot = CFrame.new(side * 1.3, 0, 0),
			offset = A(0, 0, RAD(side * 25)) * CFrame.new(0, -0.6, 0),
			joint = if side > 0 then "ArmR" else "ArmL",
		})
	end
	light(body, glow, 12, 1.5)
	sparkles(body, glow, 6)
	return model, root, j, { idleAmp = 0.45, spore = glow }
end

BUILD.ent_furioso = function()
	local model, root = newRig("EntFurioso")
	local j: Joints = {}
	local bark = Color3.fromRGB(95, 65, 42)
	local leaves = Color3.fromRGB(60, 125, 50)
	for _, x in { -1, 1 } do
		piece(model, j, root, {
			size = Vector3.new(1.3, 2.6, 1.3),
			color = bark,
			material = Enum.Material.Wood,
			pivot = CFrame.new(x, 1.3, 0),
		})
	end
	local trunk = piece(model, j, root, {
		size = Vector3.new(3.2, 4.4, 2.6),
		color = bark,
		material = Enum.Material.Wood,
		pivot = CFrame.new(0, 4.6, 0),
		joint = "Trunk",
	})
	local crown = piece(model, j, trunk, {
		size = Vector3.new(6.5, 4.2, 5.5),
		color = leaves,
		material = Enum.Material.Grass,
		shape = "Ball",
		pivot = CFrame.new(0, 2, 0),
		offset = CFrame.new(0, 1.6, 0.3),
		joint = "Head",
	})
	piece(model, j, crown, {
		size = Vector3.new(3, 2.4, 3),
		color = Color3.fromRGB(80, 150, 60),
		material = Enum.Material.Grass,
		shape = "Ball",
		pivot = CFrame.new(1.6, 1.4, -0.4),
	})
	eyes(model, j, trunk, 0.7, 1, -1.32, 0.55, Color3.fromRGB(255, 150, 40))
	piece(model, j, trunk, {
		size = Vector3.new(1.4, 0.4, 0.2),
		color = Color3.fromRGB(30, 20, 10),
		pivot = CFrame.new(0, -0.2, -1.32),
	})
	for _, side in { -1, 1 } do
		local arm = piece(model, j, trunk, {
			size = Vector3.new(0.9, 3.8, 0.9),
			color = bark,
			material = Enum.Material.Wood,
			pivot = CFrame.new(side * 1.9, 1.4, 0),
			offset = A(0, 0, RAD(side * 15)) * CFrame.new(0, -1.7, 0),
			joint = if side > 0 then "ArmR" else "ArmL",
		})
		piece(model, j, arm, {
			size = Vector3.new(1.8, 1.4, 1.8),
			color = leaves,
			material = Enum.Material.Grass,
			shape = "Ball",
			pivot = CFrame.new(0, -1.9, 0),
		})
	end
	return model, root, j, { heavy = true }
end

BUILD.guardia_corrompida = function()
	local model, root = newRig("GuardiaCorrompida")
	local j: Joints = {}
	local armor = Color3.fromRGB(58, 48, 80)
	local trim = Color3.fromRGB(150, 60, 220)
	for _, x in { -0.65, 0.65 } do
		piece(model, j, root, {
			size = Vector3.new(0.95, 3.2, 0.95),
			color = armor,
			material = Enum.Material.DiamondPlate,
			pivot = CFrame.new(x, 1.6, 0),
		})
	end
	local torso = piece(model, j, root, {
		size = Vector3.new(2.8, 3, 1.6),
		color = armor,
		material = Enum.Material.DiamondPlate,
		pivot = CFrame.new(0, 4.7, 0),
		joint = "Torso",
	})
	piece(model, j, torso, {
		size = Vector3.one * 0.8,
		color = trim,
		material = Enum.Material.Neon,
		shape = "Ball",
		pivot = CFrame.new(0, 0.4, -0.75),
	})
	local head = piece(model, j, torso, {
		size = Vector3.new(1.5, 1.6, 1.5),
		color = armor,
		material = Enum.Material.Metal,
		pivot = CFrame.new(0, 1.5, 0),
		offset = CFrame.new(0, 0.8, 0),
		joint = "Head",
	})
	piece(model, j, head, {
		size = Vector3.new(1.1, 0.18, 0.1),
		color = trim,
		material = Enum.Material.Neon,
		pivot = CFrame.new(0, 0.1, -0.76),
	})
	for _, side in { -1, 1 } do
		piece(model, j, head, {
			size = Vector3.new(0.3, 1.2, 0.5),
			color = Color3.fromRGB(30, 25, 40),
			shape = "Wedge",
			pivot = CFrame.new(side * 0.6, 1, 0),
			offset = A(0, 0, RAD(-side * 20)),
		})
		piece(model, j, torso, {
			size = Vector3.one * 1.3,
			color = armor,
			material = Enum.Material.Metal,
			shape = "Ball",
			pivot = CFrame.new(side * 1.55, 1.2, 0),
		})
	end
	local armR = piece(model, j, torso, {
		size = Vector3.new(0.8, 2.6, 0.8),
		color = armor,
		material = Enum.Material.Metal,
		pivot = CFrame.new(1.75, 1.1, 0),
		offset = CFrame.new(0, -1.2, 0),
		joint = "ArmR",
	})
	piece(model, j, armR, {
		size = Vector3.new(0.25, 0.7, 5.5),
		color = trim,
		material = Enum.Material.Neon,
		pivot = CFrame.new(0, -1.25, 0),
		offset = CFrame.new(0, 0, -2.6),
	})
	piece(model, j, armR, {
		size = Vector3.new(1.2, 0.3, 0.3),
		color = Color3.fromRGB(30, 25, 40),
		pivot = CFrame.new(0, -1.25, 0),
	})
	piece(model, j, torso, {
		size = Vector3.new(0.8, 2.6, 0.8),
		color = armor,
		material = Enum.Material.Metal,
		pivot = CFrame.new(-1.75, 1.1, 0),
		offset = CFrame.new(0, -1.2, 0),
		joint = "ArmL",
	})
	light(torso, trim, 14, 2)
	sparkles(torso, trim, 5)
	return model, root, j, { heavy = true, spore = trim }
end

local function fallback(id: string)
	local model, root = newRig(id)
	local j: Joints = {}
	local body = piece(model, j, root, {
		size = Vector3.new(2.4, 2.4, 2.4),
		color = Color3.fromRGB(120, 40, 60),
		shape = "Ball",
		pivot = CFrame.new(0, 1.4, 0),
		joint = "Body",
	})
	eyes(model, j, body, 0.45, 0.3, -1.05, 0.45, Color3.fromRGB(255, 230, 80))
	return model, root, j, {}
end

-- Retorna (modelo, raiz, articulações, extras). extras: idleAmp, spore (cor), heavy.
function Monsters.build(id: string): (Model, BasePart, Joints, { [string]: any })
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Monsters")
	local custom = folder and folder:FindFirstChild(id)
	if custom and custom:IsA("Model") and custom.PrimaryPart then
		local model = custom:Clone()
		local root = model.PrimaryPart :: BasePart
		root.Anchored = true
		local joints: Joints = {}
		for _, d in model:GetDescendants() do
			if d:IsA("Motor6D") then
				joints[d.Name] = d
			elseif d:IsA("BasePart") and d ~= root then
				-- Modelos importados costumam vir todos ancorados e sem juntas:
				-- soltamos as peças e prendemos as soltas na raiz, para o modelo andar junto.
				d.Anchored = false
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
			end
		end
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d ~= root and #d:GetJoints() == 0 then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = root
				weld.Part1 = d
				weld.Parent = d
			end
		end
		return model, root, joints, {}
	end
	local builder = BUILD[id]
	if builder then
		return builder()
	end
	return fallback(id)
end

-- ───────── Gestos ─────────
-- Todos esperam (yield) até o momento do impacto e agendam a volta sozinhos.
-- `reach`: quantos studs andar até ficar na frente do grupo.

local function recover(actor: any, speed: number, delay: number)
	task.delay(delay / speed, function()
		actor:tweenOffset(CFrame.identity, 0.4 / speed, Enum.EasingStyle.Back)
		actor:relax(0.35 / speed)
	end)
end

local function dash(actor: any, reach: number, seconds: number, lift: number?)
	local f = actor:forward() * reach + Vector3.new(0, lift or 0, 0)
	actor:tweenOffset(CFrame.new(f), seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
end

local ATTACK: { [string]: (actor: any, reach: number, speed: number) -> () } = {}

ATTACK.lobo_sombrio = function(actor, reach, speed)
	-- Empina, salta e morde.
	actor:pose("Head", A(RAD(30), 0, 0), 0.15 / speed)
	actor:pose("Tail", A(RAD(25), 0, 0), 0.15 / speed)
	actor:tweenOffset(CFrame.new(-actor:forward() * 0.6) * A(RAD(-10), 0, 0), 0.15 / speed)
	task.wait(0.18 / speed)
	dash(actor, reach, 0.2 / speed, 1)
	actor:pose("Head", A(RAD(-15), 0, 0), 0.2 / speed)
	actor:pose("Jaw", A(RAD(-40), 0, 0), 0.15 / speed)
	task.wait(0.2 / speed)
	actor:pose("Jaw", CFrame.identity, 0.05 / speed)
	recover(actor, speed, 0.15)
end

ATTACK.cogumelo_toxico = function(actor, reach, speed)
	-- Agacha e dá uma cabeçada com o chapéu.
	actor:pose("Cap", A(RAD(-12), 0, 0), 0.15 / speed)
	actor:pose("Stem", CFrame.new(0, -0.3, 0), 0.15 / speed)
	task.wait(0.18 / speed)
	dash(actor, reach, 0.22 / speed, 0.8)
	actor:pose("Stem", A(RAD(-35), 0, 0), 0.2 / speed)
	actor:pose("Cap", A(RAD(-25), 0, 0), 0.2 / speed)
	task.wait(0.22 / speed)
	recover(actor, speed, 0.12)
end

ATTACK.goblin_lanceiro = function(actor, reach, speed)
	-- Recolhe a lança e estoca.
	actor:pose("ArmR", CFrame.new(0, 0, 1) * A(RAD(-20), 0, 0), 0.15 / speed)
	actor:pose("Torso", A(0, RAD(-20), 0), 0.15 / speed)
	task.wait(0.18 / speed)
	dash(actor, math.max(0, reach - 2.5), 0.18 / speed)
	actor:pose("ArmR", CFrame.new(0, 0.2, -1.6), 0.14 / speed)
	actor:pose("Torso", A(0, RAD(15), 0), 0.14 / speed)
	task.wait(0.18 / speed)
	recover(actor, speed, 0.15)
end

ATTACK.espirito_do_musgo = function(actor, reach, speed)
	-- Abre os braços e investe girando.
	actor:pose("ArmR", A(0, 0, RAD(50)), 0.15 / speed)
	actor:pose("ArmL", A(0, 0, RAD(-50)), 0.15 / speed)
	task.wait(0.15 / speed)
	actor:tweenOffset(
		CFrame.new(actor:forward() * reach) * A(0, RAD(170), 0),
		0.25 / speed,
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.In
	)
	actor:pose("ArmR", A(RAD(80), 0, 0), 0.2 / speed)
	actor:pose("ArmL", A(RAD(80), 0, 0), 0.2 / speed)
	task.wait(0.25 / speed)
	recover(actor, speed, 0.12)
end

ATTACK.ent_furioso = function(actor, reach, speed)
	-- Ergue os dois galhos e esmaga.
	actor:pose("ArmR", A(RAD(160), 0, 0), 0.3 / speed)
	actor:pose("ArmL", A(RAD(160), 0, 0), 0.3 / speed)
	actor:pose("Trunk", A(RAD(12), 0, 0), 0.3 / speed)
	task.wait(0.32 / speed)
	dash(actor, math.max(0, reach - 1.5), 0.2 / speed)
	actor:pose("ArmR", A(RAD(40), 0, 0), 0.14 / speed, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	actor:pose("ArmL", A(RAD(40), 0, 0), 0.14 / speed, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	actor:pose("Trunk", A(RAD(-15), 0, 0), 0.14 / speed)
	task.wait(0.2 / speed)
	recover(actor, speed, 0.2)
end

ATTACK.guardia_corrompida = function(actor, reach, speed)
	-- Levanta a espada sobre a cabeça e corta de cima para baixo.
	actor:pose("ArmR", A(RAD(150), 0, 0), 0.3 / speed)
	actor:pose("Torso", A(RAD(8), RAD(-15), 0), 0.3 / speed)
	task.wait(0.32 / speed)
	dash(actor, math.max(0, reach - 3), 0.18 / speed)
	actor:pose("ArmR", A(RAD(20), 0, 0), 0.14 / speed, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	actor:pose("Torso", A(RAD(-12), RAD(15), 0), 0.14 / speed)
	task.wait(0.18 / speed)
	recover(actor, speed, 0.2)
end

-- Ataque de qualquer monstro (com gesto próprio, se houver).
function Monsters.attack(id: string, actor: any, reach: number, speed: number)
	local fn = ATTACK[id]
	if fn then
		fn(actor, reach, speed)
		return
	end
	actor:tweenOffset(CFrame.new(-actor:forward() * 0.6), 0.15 / speed)
	task.wait(0.15 / speed)
	dash(actor, reach, 0.2 / speed, 0.6)
	task.wait(0.2 / speed)
	recover(actor, speed, 0.15)
end

-- Escudo: se encolhe e abre os braços na frente do corpo.
function Monsters.guard(actor: any, speed: number)
	actor:pose("ArmR", A(RAD(70), 0, RAD(-30)), 0.2 / speed)
	actor:pose("ArmL", A(RAD(70), 0, RAD(30)), 0.2 / speed)
	actor:pose("Head", A(RAD(-15), 0, 0), 0.2 / speed)
	actor:tweenOffset(CFrame.new(-actor:forward() * 0.5 + Vector3.new(0, -0.3, 0)), 0.2 / speed)
	task.wait(0.22 / speed)
	recover(actor, speed, 0.35)
end

-- Feitiço/esporos: estica-se para cima e solta a nuvem.
function Monsters.curse(actor: any, speed: number)
	actor:pose("ArmR", A(RAD(140), 0, 0), 0.2 / speed)
	actor:pose("ArmL", A(RAD(140), 0, 0), 0.2 / speed)
	actor:pose("Head", A(RAD(25), 0, 0), 0.2 / speed)
	actor:pose("Cap", A(RAD(20), 0, 0), 0.2 / speed)
	actor:tweenOffset(CFrame.new(0, 0.6, 0), 0.2 / speed, Enum.EasingStyle.Back)
	task.wait(0.22 / speed)
	recover(actor, speed, 0.3)
end

return Monsters
