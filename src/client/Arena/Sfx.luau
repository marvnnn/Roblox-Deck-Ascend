--!strict
-- Sons do combate.
--
-- Por padrão usa os sons que vêm junto com o Roblox (content/sounds), que são poucos.
-- Para trocar por sons melhores (Creator Store): crie um Sound em
-- ReplicatedStorage.Assets.Sounds com o nome do efeito (ex.: "fire_cast") e o SoundId dele.
-- Volume e PlaybackSpeed do Sound criado são respeitados.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Sfx = {}

type Def = { id: string, speed: number, volume: number }

local function d(id: string, speed: number, volume: number): Def
	return { id = "rbxasset://sounds/" .. id, speed = speed, volume = volume }
end

-- Nome do efeito → som embutido, velocidade (tom) e volume.
local DEFAULTS: { [string]: Def } = {
	card = d("volume_slider.ogg", 1.2, 0.5),
	cast = d("action_jump.mp3", 1.5, 0.6), -- sopro da magia saindo
	fire_cast = d("action_jump.mp3", 1.1, 0.7),
	fire_hit = d("impact_explosion_03.mp3", 1, 0.6),
	meteor_hit = d("impact_explosion_03.mp3", 0.7, 0.9),
	ice_cast = d("action_jump.mp3", 1.9, 0.6),
	ice_hit = d("impact_water.mp3", 1.8, 0.6),
	spark_hit = d("volume_slider.ogg", 0.7, 0.8),
	arcane_hit = d("impact_water.mp3", 0.8, 0.5),
	hit = d("action_jump_land.mp3", 0.9, 0.9), -- golpe físico
	heavy_hit = d("action_jump_land.mp3", 0.6, 1),
	hurt = d("ouch.ogg", 1, 0.5), -- herói ferido
	lunge = d("action_jump.mp3", 0.8, 0.5),
	shield = d("action_get_up.mp3", 1.4, 0.6),
	blocked = d("volume_slider.ogg", 0.5, 0.8),
	heal = d("volume_slider.ogg", 1.6, 0.6),
	energy = d("volume_slider.ogg", 2, 0.5),
	debuff = d("impact_water.mp3", 0.6, 0.5),
	burn = d("impact_explosion_03.mp3", 1.6, 0.3),
	death = d("action_falling.ogg", 0.7, 0.7),
	dissolve = d("impact_explosion_03.mp3", 0.5, 0.5),
	coin = d("volume_slider.ogg", 2.4, 0.6),
	reward = d("action_get_up.mp3", 1.8, 0.6),
	victory = d("impact_water.mp3", 2.2, 0.5),
}

local function custom(name: string): Sound?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Sounds")
	local s = folder and folder:FindFirstChild(name)
	return if s and s:IsA("Sound") then s else nil
end

-- Toca um efeito. pitch multiplica o tom (pequenas variações deixam menos repetitivo).
function Sfx.play(name: string, pitch: number?)
	local sound: Sound
	local template = custom(name)
	if template then
		sound = template:Clone()
	else
		local def = DEFAULTS[name]
		if not def then
			return
		end
		sound = Instance.new("Sound")
		sound.SoundId = def.id
		sound.Volume = def.volume
		sound.PlaybackSpeed = def.speed
	end
	sound.PlaybackSpeed *= (pitch or 1) * (0.94 + math.random() * 0.12)
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	task.delay(6, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

return Sfx
