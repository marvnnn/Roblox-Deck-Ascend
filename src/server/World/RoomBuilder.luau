--!strict
-- Constrói por código o lobby e a sala de bifurcação de cada grupo (cenário simples do MVP).

local RoomBuilder = {}

local ICON = { Fight = "⚔", Elite = "💀", Shop = "🪙", Rest = "🔥", Boss = "👑" }
local LABEL = { Fight = "Luta", Elite = "Elite", Shop = "Loja", Rest = "Fogueira", Boss = "Chefe" }
local COLOR = {
	Fight = Color3.fromRGB(200, 70, 60),
	Elite = Color3.fromRGB(150, 60, 200),
	Shop = Color3.fromRGB(230, 180, 60),
	Rest = Color3.fromRGB(240, 120, 40),
	Boss = Color3.fromRGB(220, 30, 30),
}

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function billboard(parent: BasePart, height: number, text: string): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 90)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 150
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	gui.Parent = parent
	return label
end

-- Ponto dentro da caixa da peça (em coordenadas locais).
function RoomBuilder.contains(box: BasePart, point: Vector3): boolean
	local localPoint = box.CFrame:PointToObjectSpace(point)
	local half = box.Size / 2
	return math.abs(localPoint.X) <= half.X
		and math.abs(localPoint.Y) <= half.Y
		and math.abs(localPoint.Z) <= half.Z
end

export type Lobby = { folder: Folder, pad: Part, padLabel: TextLabel, spawn: CFrame }

function RoomBuilder.buildLobby(): Lobby
	local folder = Instance.new("Folder")
	folder.Name = "Lobby"
	part({
		Name = "Chao",
		Size = Vector3.new(140, 2, 140),
		Position = Vector3.new(0, -1, 0),
		Color = Color3.fromRGB(70, 110, 70),
		Material = Enum.Material.Grass,
		Parent = folder,
	})
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.Position = Vector3.new(0, 0.5, -35)
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = folder
	local pad = part({
		Name = "PortalDaTorre",
		Size = Vector3.new(16, 1, 16),
		Position = Vector3.new(0, 0.5, 25),
		Color = Color3.fromRGB(90, 120, 255),
		Material = Enum.Material.Neon,
		Parent = folder,
	})
	local padLabel = billboard(pad, 6, "Portal da Torre\nFique aqui para entrar")
	-- Torre decorativa ao fundo.
	part({
		Name = "Torre",
		Size = Vector3.new(24, 120, 24),
		Position = Vector3.new(0, 60, 60),
		Color = Color3.fromRGB(90, 80, 110),
		Material = Enum.Material.Slate,
		Parent = folder,
	})
	folder.Parent = workspace
	return { folder = folder, pad = pad, padLabel = padLabel, spawn = spawn.CFrame + Vector3.new(0, 4, 0) }
end

export type ForkRoom = {
	folder: Folder,
	start: CFrame,
	portals: { Part },
	labels: { TextLabel },
	setOptions: (self: ForkRoom, options: { string }, votes: { [number]: number }) -> (),
	portalAt: (self: ForkRoom, position: Vector3, optionCount: number) -> number?,
	destroy: (self: ForkRoom) -> (),
}

function RoomBuilder.buildForkRoom(index: number): ForkRoom
	local origin = Vector3.new(400, 0, 400 * index)
	local folder = Instance.new("Folder")
	folder.Name = "Torre_" .. index
	part({
		Name = "Chao",
		Size = Vector3.new(70, 2, 70),
		Position = origin + Vector3.new(0, -1, 0),
		Color = Color3.fromRGB(80, 75, 90),
		Material = Enum.Material.Cobblestone,
		Parent = folder,
	})
	for _, w in
		{
			{ Vector3.new(0, 10, -35), Vector3.new(70, 22, 2) },
			{ Vector3.new(0, 10, 35), Vector3.new(70, 22, 2) },
			{ Vector3.new(-35, 10, 0), Vector3.new(2, 22, 70) },
			{ Vector3.new(35, 10, 0), Vector3.new(2, 22, 70) },
		}
	do
		part({
			Name = "Parede",
			Size = w[2],
			Position = origin + w[1],
			Color = Color3.fromRGB(60, 55, 70),
			Material = Enum.Material.Slate,
			Parent = folder,
		})
	end

	local portals: { Part } = {}
	local labels: { TextLabel } = {}
	for i, x in { -20, 0, 20 } do
		local p = part({
			Name = "Portal" .. i,
			Size = Vector3.new(10, 12, 8),
			Position = origin + Vector3.new(x, 6, 24),
			CanCollide = false,
			Transparency = 0.45,
			Material = Enum.Material.Neon,
			Parent = folder,
		})
		table.insert(portals, p)
		table.insert(labels, billboard(p, 9, ""))
	end
	folder.Parent = workspace

	local room = {
		folder = folder,
		start = CFrame.new(origin + Vector3.new(0, 4, -20)),
		portals = portals,
		labels = labels,
	}

	function room.setOptions(self: ForkRoom, options: { string }, votes: { [number]: number })
		local counts = {}
		for _, option in votes do
			counts[option] = (counts[option] or 0) + 1
		end
		for i, p in self.portals do
			local kind = options[i]
			if kind then
				p.Transparency = 0.45
				p.Color = (COLOR :: any)[kind]
				self.labels[i].Text = string.format(
					"%s %s\n%d voto%s",
					(ICON :: any)[kind],
					(LABEL :: any)[kind],
					counts[i] or 0,
					if (counts[i] or 0) == 1 then "" else "s"
				)
				self.labels[i].Parent.Enabled = true
			else
				p.Transparency = 1
				self.labels[i].Parent.Enabled = false
			end
		end
	end

	function room.portalAt(self: ForkRoom, position: Vector3, optionCount: number): number?
		for i = 1, optionCount do
			if RoomBuilder.contains(self.portals[i], position) then
				return i
			end
		end
		return nil
	end

	function room.destroy(self: ForkRoom)
		self.folder:Destroy()
	end

	return (room :: any) :: ForkRoom
end

return RoomBuilder
