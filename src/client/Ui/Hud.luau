--!strict
-- Painel da bifurcação (votação andando) e telas de fim de partida.

local Players = game:GetService("Players")

local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

local Hud = {}
Hud.__index = Hud

function Hud.mount(parent: Instance, _remotes: { [string]: RemoteEvent })
	local root = Widgets.frame(parent, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	return setmetatable({ root = root }, Hud)
end

function Hud.destroy(self: any)
	self.root:Destroy()
end

function Hud.update(self: any, view: any)
	local root = self.root
	Widgets.clear(root)
	if view.phase == "ChoosingPath" then
		local banner = Widgets.frame(root, {
			Size = UDim2.fromOffset(760, 120),
			Position = UDim2.new(0.5, -380, 0, 10),
			BackgroundTransparency = 0.25,
		})
		Widgets.corner(banner, 14)
		local options = {}
		for _, o in view.options or {} do
			table.insert(options, (Theme.NODE :: any)[o] or o)
		end
		Widgets.label(
			banner,
			string.format("Etapa %d/%d · Vote andando até um portal", view.row + 1, view.rowCount),
			{ Size = UDim2.new(1, 0, 0, 40), Font = Theme.fontBold, TextSize = 26 }
		)
		local votes = {}
		for name, option in view.votes or {} do
			table.insert(votes, name .. " → " .. ((Theme.NODE :: any)[(view.options or {})[option]] or "?"))
		end
		table.sort(votes)
		Widgets.label(
			banner,
			table.concat(options, "   ")
				.. (if view.voteSecondsLeft then "   ·   " .. view.voteSecondsLeft .. " s" else ""),
			{ Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 42), TextSize = 22 }
		)
		Widgets.label(banner, if #votes > 0 then table.concat(votes, "  ·  ") else "Ninguém votou ainda", {
			Size = UDim2.new(1, 0, 0, 30),
			Position = UDim2.fromOffset(0, 80),
			TextSize = 18,
			TextColor3 = Theme.color.muted,
		})
		-- Vida do grupo.
		local party = {}
		for _, p in view.party do
			local name = if p.id == Players.LocalPlayer.UserId then "Você" else p.name
			table.insert(party, string.format("%s ❤ %d/%d", name, p.hp, p.maxHp))
		end
		Widgets.label(root, table.concat(party, "   ") .. "   ·   🪙 " .. view.me.gold, {
			Size = UDim2.new(1, -40, 0, 30),
			Position = UDim2.new(0, 20, 1, -40),
			TextColor3 = Theme.color.text,
			TextStrokeTransparency = 0.4,
		})
	elseif view.phase == "Victory" or view.phase == "Defeat" then
		local overlay = Widgets.frame(root, {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.color.bg,
			BackgroundTransparency = 0.1,
		})
		local won = view.phase == "Victory"
		Widgets.label(overlay, if won then "👑 Vitória!" else "💀 Derrota", {
			Size = UDim2.new(1, 0, 0, 90),
			Position = UDim2.fromOffset(0, 220),
			Font = Theme.fontBold,
			TextSize = 72,
			TextColor3 = if won then Theme.color.gold else Theme.color.bad,
		})
		Widgets.label(
			overlay,
			if won
				then "A Guardiã Corrompida caiu. Voltando ao lobby..."
				else "O grupo caiu na torre. Voltando ao lobby...",
			{ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 330), TextSize = 28 }
		)
	end
end

return Hud
