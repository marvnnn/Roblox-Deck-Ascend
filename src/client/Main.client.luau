--!strict
-- Ponto de entrada do cliente: recebe a view do servidor e mostra a tela certa.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Net.Remotes)
local Ui = script.Parent:WaitForChild("Ui")
local Theme = require(Ui.Theme)
local Widgets = require(Ui.Widgets)
local CombatScreen = require(Ui.CombatScreen)
local ChoiceScreens = require(Ui.ChoiceScreens)
local RpsScreen = require(Ui.RpsScreen)
local Hud = require(Ui.Hud)

local remotes = Remotes.client()

local gui = Instance.new("ScreenGui")
gui.Name = "DeckAscend"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

-- Fundo escuro só nas telas 2D (combate e escolhas).
local backdrop = Widgets.frame(gui, {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Theme.color.bg,
	Visible = false,
	ZIndex = 0,
})

-- Área de desenho de 1280×720, centralizada e escalada para a tela.
local stage = Widgets.frame(gui, {
	Size = UDim2.fromOffset(Theme.BASE.X, Theme.BASE.Y),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1,
})
local scale = Instance.new("UIScale")
scale.Parent = stage

local function rescale()
	local camera = Workspace.CurrentCamera
	if camera then
		local size = camera.ViewportSize
		scale.Scale = math.min(size.X / Theme.BASE.X, size.Y / Theme.BASE.Y)
	end
end
rescale()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end

local SCREENS: { [string]: any } = {
	Combat = CombatScreen,
	Reward = CombatScreen, -- o painel de recompensas abre por cima da arena
	Shop = ChoiceScreens,
	Rest = ChoiceScreens,
	Rps = RpsScreen,
	ChoosingPath = Hud,
	Victory = Hud,
	Defeat = Hud,
}

local currentKind: string? = nil
local currentModule: any = nil
local current: any = nil

local function kindOf(view: any): string
	if view.rps and view.rps.active then
		return "Rps"
	end
	return view.phase
end

local function applyView(view: any)
	local kind = kindOf(view)
	local module = SCREENS[kind]
	if module ~= currentModule then
		if current then
			current:destroy()
		end
		current = if module then module.mount(stage, remotes) else nil
		currentModule = module
	end
	currentKind = kind
	backdrop.Visible = kind == "Shop" or kind == "Rest"
	if current then
		local ok, err = pcall(current.update, current, view)
		if not ok then
			warn("[UI] " .. tostring(err))
		end
	end
end

-- Enquanto o combate anima (golpes, mortes), a próxima view espera; só a mais recente é aplicada.
-- Isso também segura a troca para a recompensa até o golpe final terminar.
local pendingView: any = nil

remotes.View.OnClientEvent:Connect(function(view: any)
	local fx = view.combatFx
	if fx and currentKind == "Combat" and current and current.playFx then
		current:playFx(fx.events, view)
	end
	if current and current.isBusy and current:isBusy() then
		local waiting = pendingView ~= nil
		pendingView = view
		if not waiting then
			current:whenIdle(function()
				local latest = pendingView
				pendingView = nil
				if latest then
					applyView(latest)
				end
			end)
		end
		return
	end
	pendingView = nil
	applyView(view)
end)

remotes.AimUpdate.OnClientEvent:Connect(function(name: string, target: number?)
	if currentKind == "Combat" and current and current.onAim then
		current:onAim(name, target)
	end
end)

remotes.ReactUpdate.OnClientEvent:Connect(function(name: string, emote: number)
	if currentKind == "Combat" and current and current.onReact then
		current:onReact(name, emote)
	end
end)
