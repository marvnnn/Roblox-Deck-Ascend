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

-- Arte de cada carta: elemento da magia (efeito na arena), ícone e duas cores de fundo.
-- Para usar uma imagem de verdade, troque o ícone por "rbxassetid://...".
type CardArt = { element: string, icon: string, from: Color3, to: Color3 }
local FIRE = { Color3.fromRGB(255, 170, 50), Color3.fromRGB(170, 30, 20) }
local ICE = { Color3.fromRGB(200, 240, 255), Color3.fromRGB(40, 110, 200) }
local SPARK = { Color3.fromRGB(255, 245, 150), Color3.fromRGB(200, 130, 20) }
local ARCANE = { Color3.fromRGB(210, 170, 255), Color3.fromRGB(70, 30, 140) }
local SHIELD = { Color3.fromRGB(190, 220, 255), Color3.fromRGB(50, 80, 150) }
local LIFE = { Color3.fromRGB(190, 255, 190), Color3.fromRGB(30, 130, 70) }
local GOLD = { Color3.fromRGB(255, 240, 170), Color3.fromRGB(190, 130, 20) }
local function art(element: string, icon: string, colors: { Color3 }): CardArt
	return { element = element, icon = icon, from = colors[1], to = colors[2] }
end
Theme.CARD_ART = {
	faisca = art("spark", "⚡", SPARK),
	fagulha_dupla = art("spark", "✨", SPARK),
	bola_de_fogo = art("fire", "🔥", FIRE),
	chuva_de_brasas = art("fire", "☄", FIRE),
	chama_da_fenix = art("fire", "🦅", FIRE),
	incendiar = art("fire", "🔥", FIRE),
	meteoro = art("meteor", "☄", FIRE),
	toque_gelido = art("ice", "❄", ICE),
	lanca_de_gelo = art("ice", "🧊", ICE),
	muralha_de_gelo = art("ice", "🧊", ICE),
	tempestade_arcana = art("arcane", "🌀", ARCANE),
	marca_arcana = art("arcane", "🎯", ARCANE),
	dobra_do_tempo = art("arcane", "⏳", ARCANE),
	barreira_arcana = art("shield", "🛡", SHIELD),
	escudo_compartilhado = art("shield", "🛡", SHIELD),
	egide_eterna = art("shield", "🛡", GOLD),
	toque_curativo = art("heal", "💚", LIFE),
	transferir_mana = art("energy", "🔮", ARCANE),
	estudo_rapido = art("draw", "📖", GOLD),
} :: { [string]: CardArt }

function Theme.cardArt(cardId: string): CardArt
	return Theme.CARD_ART[cardId] or art("arcane", "✨", ARCANE)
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
		-- intent.damage já vem do servidor com fraqueza/vulnerável aplicados.
		local n = intent.damage or intent.amount
		local mark = if n < intent.amount then "↓" elseif n > intent.amount then "↑" else ""
		return if intent.hits > 1
			then string.format("⚔ %d%s×%d", n, mark, intent.hits)
			else "⚔ " .. n .. mark
	elseif intent.kind == "Block" then
		return "🛡 " .. intent.amount
	elseif intent.kind == "Debuff" then
		return "✦ " .. ((Theme.STATUS :: any)[intent.status] or intent.status) .. " " .. intent.amount
	end
	return "?"
end

return Theme
