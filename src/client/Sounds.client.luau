--!strict
-- B18-1 sounds. Plays Config.Sounds on this client for round events; any sound with Id 0 is skipped, so the
-- game is silent until the owner pastes audio ids into Config.Sounds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
local player = Players.LocalPlayer

local sounds: { [string]: Sound } = {}
for name, def in Config.Sounds do
	if def.Id ~= 0 then
		local sound = Instance.new("Sound")
		sound.Name = "BB_" .. name
		sound.SoundId = "rbxassetid://" .. tostring(def.Id)
		sound.Volume = def.Volume
		sound.Looped = name == "RainLoop"
		sound.Parent = SoundService
		sounds[name] = sound
	end
end

local function soundsOn(): boolean
	return player:GetAttribute("Set_Sounds") ~= false -- B21-1 setting
end

local function play(name: string)
	local sound = sounds[name]
	if sound and soundsOn() then
		sound.TimePosition = 0
		sound:Play()
	end
end

local function updateRain()
	local rain = sounds.RainLoop
	if not rain then
		return
	end
	if ReplicatedStorage:GetAttribute("Phase") == "Round" and soundsOn() then
		if not rain.IsPlaying then
			rain:Play()
		end
	else
		rain:Stop()
	end
end
ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(updateRain)
player:GetAttributeChangedSignal("Set_Sounds"):Connect(updateRain)
updateRain()

events.OnClientEvent:Connect(function(kind: string, a: any)
	if kind == "Strike" then
		play("Thunder")
	elseif kind == "Hazard" then
		if a == "Gust" or a == "Signboard" then
			play("Wind")
		elseif a == "Hail" then
			play("Hail")
		elseif a == "Whirlpool" then
			play("Splash")
		elseif a == "LiveWire" then
			play("Thunder")
		elseif a == "Monkey" then
			play("Warning")
		end
	elseif kind == "Banner" and typeof(a) == "string" and string.find(a, "Water rising", 1, true) then
		play("Warning")
	elseif kind == "Eliminated" and a == player.UserId then
		play("Splash")
	elseif kind == "Result" or kind == "Daily" or kind == "Quest" or kind == "Achievement" or (kind == "Obby" and (tonumber(a) or 0) > 0) then
		play("Coins")
	elseif kind == "LevelUp" then
		play("LevelUp")
	elseif kind == "PowerUp" then
		play("PowerUp")
	end
end)

player:GetAttributeChangedSignal("VotedMap"):Connect(function()
	if player:GetAttribute("VotedMap") ~= nil then
		play("Click")
	end
end)
