--!strict
-- Cores, fontes e textos de status da interface.

local Theme = {}

-- A interface é desenhada para 1280×720 e escalada (UIScale) para qualquer tela.
Theme.BASE = Vector2.new(1280, 720)

Theme.color = {
	bg = Color3.fromRGB(22, 20, 32),
	panel = Color3.fromRGB(42, 38, 60),
	panelLight = Color3.fromRGB(62, 56, 88),
	enemy = Color3.fromRGB(70, 36, 44),
	ally = Color3.fromRGB(34, 52, 78),
	card = Color3.fromRGB(236, 226, 200),
	cardAttack = Color3.fromRGB(196, 72, 60),
	cardSkill = Color3.fromRGB(64, 120, 196),
	cardLegendary = Color3.fromRGB(230, 170, 40),
	text = Color3.fromRGB(245, 242, 255),
	textDark = Color3.fromRGB(30, 26, 40),
	muted = Color3.fromRGB(150, 145, 170),
	good = Color3.fromRGB(90, 200, 120),
	bad = Color3.fromRGB(230, 80, 80),
	gold = Color3.fromRGB(250, 205, 70),
	highlight = Color3.fromRGB(255, 230, 120),
	disabled = Color3.fromRGB(110, 105, 120),
	shield = Color3.fromRGB(120, 180, 255),
	status = Color3.fromRGB(196, 150, 255),
	hpBack = Color3.fromRGB(20, 16, 26),
	hpFill = Color3.fromRGB(220, 70, 70),
}

Theme.font = Enum.Font.GothamMedium
Theme.fontBold = Enum.Font.GothamBold

Theme.STATUS = { Weak = "Fraqueza", Vulnerable = "Vulnerável", Burn = "Queimadura" }
Theme.NODE = {
	Fight = "⚔ Luta",
	Elite = "💀 Elite",
	Shop = "🪙 Loja",
	Rest = "🔥 Fogueira",
	Boss = "👑 Chefe",
}
Theme.REACTIONS = { "👍", "😂", "😱", "❤" }

-- Aparência dos inimigos na tela de combate. Para usar imagem, troque por "rbxassetid://...".
Theme.ENEMY_ART = {
	lobo_sombrio = "🐺",
	cogumelo_toxico = "🍄",
	goblin_lanceiro = "👺",
	espirito_do_musgo = "👻",
	ent_furioso = "🌳",
	guardia_corrompida = "👹",
}
Theme.PLAYER_ART = "🧙" -- enquanto a foto do avatar não carrega

-- Projétil das cartas de ataque, pelo nome do id da carta.
function Theme.cardProjectile(cardId: string): string
	for _, pair in
		{
			{ "gel", "❄" },
			{ "fogo", "🔥" },
			{ "bras", "🔥" },
			{ "fenix", "🔥" },
			{ "meteoro", "☄" },
			{ "fagulha", "✦" },
			{ "faisca", "✦" },
		}
	do
		if string.find(cardId, pair[1], 1, true) then
			return pair[2]
		end
	end
	return "✨"
end

function Theme.statusText(statuses: { [string]: number }?): string
	local parts = {}
	for key, n in statuses or {} do
		if n > 0 then
			table.insert(parts, ((Theme.STATUS :: any)[key] or key) .. " " .. n)
		end
	end
	table.sort(parts)
	return table.concat(parts, " · ")
end

function Theme.intentText(intent: any): string
	if not intent then
		return ""
	end
	if intent.kind == "Attack" then
		return if intent.hits > 1
			then string.format("⚔ %d×%d", intent.amount, intent.hits)
			else "⚔ " .. intent.amount
	elseif intent.kind == "Block" then
		return "🛡 " .. intent.amount
	elseif intent.kind == "Debuff" then
		return "✦ " .. ((Theme.STATUS :: any)[intent.status] or intent.status) .. " " .. intent.amount
	end
	return "?"
end

return Theme
