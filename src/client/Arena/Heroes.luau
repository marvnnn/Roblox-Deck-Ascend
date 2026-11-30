--!strict
-- Heróis na arena: uma cópia local do avatar do jogador (ou um mago de peças, se o
-- avatar não estiver carregado), com um orbe mágico na mão direita.
-- Os gestos apontam o braço para o alvo de verdade, medindo o braço do próprio rig
-- (funciona igual em R6 e R15).

local Players = game:GetService("Players")

local Heroes = {}

local ORB_COLOR = Color3.fromRGB(150, 110, 255)
local IDLE_ANIM = {
	R15 = "rbxassetid://507766666",
	R6 = "rbxassetid://180435571",
}

export type Arm = { motor: Motor6D, rest: Vector3 } -- rest: direção do braço no espaço da peça-mãe

local function strip(model: Model)
	for _, d in model:GetDescendants() do
		local junk = d:IsA("BaseScript") or d:IsA("ModuleScript") or d:IsA("Tool") or d:IsA("ForceField")
		if junk or d:IsA("Sound") or d:IsA("BillboardGui") then
			d:Destroy()
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
end

local function cloneCharacter(userId: number): (Model?, BasePart?)
	local player = Players:GetPlayerByUserId(userId)
	local character = player and player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not hrp or humanoid.Health <= 0 then
		return nil, nil
	end
	local was = character.Archivable
	character.Archivable = true
	local ok, copy = pcall(function()
		return character:Clone()
	end)
	character.Archivable = was
	if not ok or not copy then
		return nil, nil
	end
	local model = copy :: Model
	strip(model)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		model:Destroy()
		return nil, nil
	end
	root.Anchored = true
	root.Transparency = 1
	hum.BreakJointsOnDeath = false
	hum.MaxHealth = 100
	hum.Health = 100
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.EvaluateStateMachine = false
	model.Name = "Hero_" .. userId
	return model, root
end

-- Mago de peças (quando não dá para copiar o avatar).
local function buildFallback(userId: number): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "Hero_" .. userId
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.CFrame = CFrame.new(0, 3, 0)
	root.Anchored = true
	root.CanCollide = false
	root.Transparency = 1
	root.Parent = model
	model.PrimaryPart = root

	local function part(
		name: string,
		size: Vector3,
		color: Color3,
		parent: BasePart,
		pivot: CFrame,
		offset: CFrame?,
		jointName: string?
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.Massless = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		local o = offset or CFrame.identity
		p.CFrame = parent.CFrame * pivot * o
		local m = Instance.new("Motor6D")
		m.Name = jointName or "Weld"
		m.Part0 = parent
		m.Part1 = p
		m.C0 = pivot
		m.C1 = o:Inverse()
		m.Parent = p
		p.Parent = model
		return p
	end
	local robe = Color3.fromRGB(70, 60, 150)
	local skin = Color3.fromRGB(240, 200, 160)
	local torso = part("Torso", Vector3.new(2, 2, 1), robe, root, CFrame.identity)
	part("Robe", Vector3.new(2.2, 2, 1.3), robe, torso, CFrame.new(0, -2, 0))
	local head = part("Head", Vector3.new(1.2, 1.2, 1.2), skin, torso, CFrame.new(0, 1.6, 0))
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = head
	part("HatBrim", Vector3.new(2.2, 0.2, 2.2), robe, head, CFrame.new(0, 0.55, 0))
	part(
		"HatTop",
		Vector3.new(1, 1.6, 1),
		robe,
		head,
		CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, math.rad(-12))
	)
	part(
		"Right Arm",
		Vector3.new(0.7, 2, 0.7),
		robe,
		torso,
		CFrame.new(1.35, 0.7, 0),
		CFrame.new(0, -0.8, 0),
		"Right Shoulder"
	)
	part(
		"Left Arm",
		Vector3.new(0.7, 2, 0.7),
		robe,
		torso,
		CFrame.new(-1.35, 0.7, 0),
		CFrame.new(0, -0.8, 0),
		"Left Shoulder"
	)
	return model, root
end

-- Braço: motor do ombro e ponto da mão, em R15, R6 ou no mago de peças.
local function findArm(model: Model, side: "Right" | "Left"): (Motor6D?, BasePart?, Vector3?)
	local upper = model:FindFirstChild(side .. "UpperArm")
	local hand = model:FindFirstChild(side .. "Hand") :: BasePart?
	if upper and hand then
		local motor = upper:FindFirstChild(side .. "Shoulder") :: Motor6D?
		return motor, hand, hand.Position
	end
	local arm = model:FindFirstChild(side .. " Arm") :: BasePart?
	if arm then
		local motor: Motor6D? = nil
		for _, d in model:GetDescendants() do
			if d:IsA("Motor6D") and d.Name == side .. " Shoulder" then
				motor = d
			end
		end
		return motor, arm, (arm.CFrame * CFrame.new(0, -arm.Size.Y / 2, 0)).Position
	end
	return nil, nil, nil
end

-- Monta o herói. Retorna (modelo, raiz, braços, orbe).
function Heroes.build(userId: number): (Model, BasePart, { [string]: Arm }, BasePart?)
	local model, root = cloneCharacter(userId)
	if not model or not root then
		model, root = buildFallback(userId)
	end
	local m = model :: Model
	local arms: { [string]: Arm } = {}
	local orb: BasePart? = nil
	for _, side in { "Right", "Left" } do
		local motor, hand, handPos = findArm(m, side :: any)
		if motor and motor.Part0 and hand and handPos then
			local shoulder = (motor.Part0.CFrame * motor.C0).Position
			local rest = motor.Part0.CFrame:VectorToObjectSpace(handPos - shoulder)
			if rest.Magnitude > 0.01 then
				arms[if side == "Right" then "ArmR" else "ArmL"] = { motor = motor, rest = rest.Unit }
			end
			if side == "Right" then
				-- Orbe flutuando logo depois da mão, no prolongamento do braço.
				local dir = (handPos - shoulder).Unit
				local o = Instance.new("Part")
				o.Name = "Orb"
				o.Shape = Enum.PartType.Ball
				o.Size = Vector3.one * 0.7
				o.Material = Enum.Material.Neon
				o.Color = ORB_COLOR
				o.CanCollide = false
				o.CanQuery = false
				o.Massless = true
				o.CFrame = CFrame.new(handPos + dir * 0.6)
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = hand
				weld.Part1 = o
				weld.Parent = o
				local l = Instance.new("PointLight")
				l.Color = ORB_COLOR
				l.Range = 6
				l.Brightness = 1.5
				l.Parent = o
				o.Parent = m
				orb = o
			end
		end
	end
	return m, root :: BasePart, arms, orb
end

-- Respiração parada do avatar (animação padrão do Roblox), se o rig tiver Humanoid.
function Heroes.playIdle(model: Model)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = hum
	local anim = Instance.new("Animation")
	anim.AnimationId = if hum.RigType == Enum.HumanoidRigType.R15 then IDLE_ANIM.R15 else IDLE_ANIM.R6
	pcall(function()
		local track = (animator :: Animator):LoadAnimation(anim)
		track.Looped = true
		track:Play(0)
	end)
end

-- Aponta o braço na direção `world` (girando o ombro a partir do repouso).
function Heroes.aim(actor: any, armName: string, world: Vector3, seconds: number)
	local arm: Arm? = actor.arms and actor.arms[armName]
	if not arm or not arm.motor.Part0 then
		return
	end
	local want = arm.motor.Part0.CFrame:VectorToObjectSpace(world).Unit
	local axis = arm.rest:Cross(want)
	if axis.Magnitude < 1e-3 then
		return
	end
	local angle = math.acos(math.clamp(arm.rest:Dot(want), -1, 1))
	actor:poseParent(armName, CFrame.fromAxisAngle(axis.Unit, angle), seconds, Enum.EasingStyle.Back)
end

-- Ataque mágico: inclina, aponta o orbe para o alvo. Espera até o disparo e devolve
-- o ponto de saída do projétil.
function Heroes.castAt(actor: any, target: Vector3, speed: number): Vector3
	local from = actor:center()
	local dir = (target - from)
	actor:tweenOffset(
		CFrame.new(actor:forward() * 0.9) * CFrame.Angles(0, 0, math.rad(-8)),
		0.18 / speed,
		Enum.EasingStyle.Quad
	)
	Heroes.aim(actor, "ArmR", dir + Vector3.new(0, 1.5, 0), 0.18 / speed)
	Heroes.aim(actor, "ArmL", -actor:forward() + Vector3.new(0, -1, 0), 0.18 / speed)
	if actor.orb then
		actor.orb.Size = Vector3.one * 1.1
	end
	task.wait(0.2 / speed)
	local out = if actor.orb then actor.orb.Position else from + actor:forward() * 1.5
	task.delay(0.35 / speed, function()
		if actor.orb then
			actor.orb.Size = Vector3.one * 0.7
		end
		if actor.alive then
			actor:tweenOffset(CFrame.identity, 0.35 / speed, Enum.EasingStyle.Back)
		end
		actor:relax(0.35 / speed)
	end)
	return out
end

-- Feitiço de apoio: ergue os dois braços.
function Heroes.channel(actor: any, speed: number)
	local up = Vector3.new(0, 1, 0) + actor:forward() * 0.35
	Heroes.aim(actor, "ArmR", up, 0.2 / speed)
	Heroes.aim(actor, "ArmL", up, 0.2 / speed)
	actor:tweenOffset(CFrame.new(0, 0.4, 0), 0.2 / speed, Enum.EasingStyle.Back)
	task.wait(0.22 / speed)
	task.delay(0.35 / speed, function()
		if actor.alive then
			actor:tweenOffset(CFrame.identity, 0.3 / speed)
		end
		actor:relax(0.3 / speed)
	end)
end

return Heroes
