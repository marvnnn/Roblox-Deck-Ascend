--!strict
-- Desempate de portais: pedra, papel e tesoura.

local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

local GESTURES = {
	{ id = "Rock", emoji = "✊", name = "Pedra" },
	{ id = "Paper", emoji = "✋", name = "Papel" },
	{ id = "Scissors", emoji = "✌", name = "Tesoura" },
}
local EMOJI = { Rock = "✊", Paper = "✋", Scissors = "✌" }

local RpsScreen = {}
RpsScreen.__index = RpsScreen

function RpsScreen.mount(parent: Instance, remotes: { [string]: RemoteEvent })
	local root = Widgets.frame(parent, {
		Size = UDim2.fromOffset(760, 420),
		Position = UDim2.new(0.5, -380, 0.5, -210),
		BackgroundColor3 = Theme.color.panel,
	})
	Widgets.corner(root, 16)
	return setmetatable({ root = root, remotes = remotes }, RpsScreen)
end

function RpsScreen.destroy(self: any)
	self.root:Destroy()
end

function RpsScreen.update(self: any, view: any)
	local root = self.root
	local rps = view.rps
	local titleText = if rps.decided
		then "Resultado do desempate!"
		else string.format(
			"Empate! Pedra, papel e tesoura · rodada %d · %d s",
			rps.round,
			rps.secondsLeft
		)
	-- Só recria os botões quando a estrutura muda; o relógio é atualizado no lugar.
	local key = table.concat({
		tostring(rps.inTie),
		tostring(rps.mine),
		tostring(rps.round),
		tostring(rps.decided),
		tostring(rps.last and #rps.last or 0),
	}, "|")
	if key == self.key and self.titleLabel then
		self.titleLabel.Text = titleText
		return
	end
	self.key = key
	Widgets.clear(root)
	self.titleLabel = Widgets.label(root, titleText, {
		Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.fromOffset(0, 14),
		Font = Theme.fontBold,
		TextSize = 26,
	})
	if rps.last then
		local parts = {}
		for _, t in rps.last do
			table.insert(parts, t.name .. " " .. ((EMOJI :: any)[t.gesture] or "?"))
		end
		Widgets.label(root, "Última rodada: " .. table.concat(parts, "   "), {
			Size = UDim2.new(1, -20, 0, 40),
			Position = UDim2.fromOffset(10, 66),
			TextColor3 = Theme.color.muted,
		})
	end
	if rps.decided then
		Widgets.label(root, "Indo para o portal vencedor...", {
			Size = UDim2.new(1, -40, 0, 120),
			Position = UDim2.fromOffset(20, 180),
			TextSize = 28,
		})
		return
	end
	if not rps.inTie then
		Widgets.label(root, "Os jogadores dos portais empatados estão decidindo...", {
			Size = UDim2.new(1, -40, 0, 120),
			Position = UDim2.fromOffset(20, 180),
			TextSize = 24,
		})
		return
	end
	if rps.mine then
		Widgets.label(
			root,
			"Você escolheu " .. ((EMOJI :: any)[rps.mine] or "") .. "\nAguardando os outros...",
			{
				Size = UDim2.new(1, -40, 0, 160),
				Position = UDim2.fromOffset(20, 160),
				TextSize = 30,
			}
		)
		return
	end
	local row = Widgets.frame(root, {
		Size = UDim2.new(1, 0, 0, 220),
		Position = UDim2.fromOffset(0, 140),
		BackgroundTransparency = 1,
	})
	Widgets.row(row, 30)
	for i, g in GESTURES do
		Widgets.button(row, g.emoji .. "\n" .. g.name, function()
			self.remotes.RpsThrow:FireServer(g.id)
		end, { Size = UDim2.fromOffset(190, 190), TextSize = 44, LayoutOrder = i })
	end
end

return RpsScreen
