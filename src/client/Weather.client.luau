--!strict
-- Weather effects on this client: rain around the camera, a darker sky during rounds (darker still in a
-- cyclone), lightning flashes, and gust pushes on the local character (characters are client-owned).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent

-- Rain: an emitter on an invisible part that follows the camera.
local rainPart = Instance.new("Part")
rainPart.Name = "RainEmitter"
rainPart.Anchored = true
rainPart.CanCollide = false
rainPart.CanQuery = false
rainPart.CanTouch = false
rainPart.Transparency = 1
rainPart.Size = Vector3.new(120, 1, 120)
rainPart.Parent = workspace

local rain = Instance.new("ParticleEmitter")
rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
rain.Color = ColorSequence.new(Color3.fromRGB(190, 215, 255))
rain.LightEmission = 0.2
rain.Size = NumberSequence.new(0.15)
rain.Transparency = NumberSequence.new(0.3)
rain.Lifetime = NumberRange.new(1.2)
rain.Speed = NumberRange.new(80, 90)
rain.EmissionDirection = Enum.NormalId.Bottom
rain.SpreadAngle = Vector2.new(4, 4)
rain.Rate = 0
rain.Parent = rainPart

local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "MonsoonTint"
tint.Parent = Lighting

local function applyWeather()
	local phase = ReplicatedStorage:GetAttribute("Phase")
	local cyclone = ReplicatedStorage:GetAttribute("Cyclone") == true
	local storm = phase == "Round"
	local windy = ReplicatedStorage:GetAttribute("Modifier") == "WindyDay"
	local rainOn = player:GetAttribute("Set_Rain") ~= false -- B21-1 setting
	local clearing = phase == "Results" -- B33-1 the rain stops for the rainbow
	local finale = storm and ReplicatedStorage:GetAttribute("Finale") == true -- B51-1
	local golden = (tonumber(ReplicatedStorage:GetAttribute("GoldenRainEnds")) or 0) > os.time() -- B55-1
	rain.Color = ColorSequence.new(if golden then Config.GoldenRain.RainColor else Color3.fromRGB(190, 215, 255))
	rain.Rate = if not rainOn or clearing then 0
		elseif finale then 1100
		elseif storm then (if cyclone then 900 elseif windy then 700 else 500)
		else 60
	local goal = if storm
		then {
			TintColor = if cyclone then Config.Cyclone.SkyTint else Color3.fromRGB(190, 200, 220),
			Brightness = if finale then -0.15 elseif cyclone then -0.12 else -0.06,
			Saturation = -0.2,
		}
		elseif clearing then { TintColor = Color3.fromRGB(255, 245, 225), Brightness = 0.04, Saturation = 0.15 }
		else { TintColor = Color3.new(1, 1, 1), Brightness = 0, Saturation = 0 }
	TweenService:Create(tint, TweenInfo.new(2), goal):Play()
end
ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(applyWeather)
ReplicatedStorage:GetAttributeChangedSignal("Cyclone"):Connect(applyWeather)
ReplicatedStorage:GetAttributeChangedSignal("Modifier"):Connect(applyWeather)
ReplicatedStorage:GetAttributeChangedSignal("Finale"):Connect(applyWeather)
ReplicatedStorage:GetAttributeChangedSignal("GoldenRainEnds"):Connect(applyWeather)
player:GetAttributeChangedSignal("Set_Rain"):Connect(applyWeather)
applyWeather()

RunService.RenderStepped:Connect(function()
	local camera = workspace.CurrentCamera
	if camera then
		local p = camera.CFrame.Position
		rainPart.CFrame = CFrame.new(p.X, p.Y + 40, p.Z)
	end
end)

-- Gust: push the local character sideways for a few seconds.
local gustUntil = 0
local gustVelocity = Vector3.zero
RunService.Heartbeat:Connect(function()
	if os.clock() > gustUntil or player:GetAttribute("InRound") ~= true then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid then
		-- Your own walking plus the gust: walking against it still works, but slowly.
		local v = root.AssemblyLinearVelocity
		local target = humanoid.MoveDirection * humanoid.WalkSpeed + gustVelocity
		local horizontal = Vector3.new(v.X, 0, v.Z):Lerp(target, 0.2)
		root.AssemblyLinearVelocity = Vector3.new(horizontal.X, v.Y, horizontal.Z)
	end
end)

local flash = Instance.new("ColorCorrectionEffect")
flash.Name = "LightningFlash"
flash.Parent = Lighting

-- ("Hazard", "Gust", direction, seconds, speed)
events.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any)
	if kind == "Hazard" and a == "Gust" and typeof(b) == "Vector3" then
		gustVelocity = b * (if typeof(d) == "number" then d else Config.Hazards.Gust.Speed)
		gustUntil = os.clock() + (if typeof(c) == "number" then c else Config.Hazards.Gust.Seconds)
	elseif kind == "Shove" and typeof(a) == "Vector3" then -- B69-1 monkey raid
		gustVelocity = a
		gustUntil = os.clock() + (if typeof(b) == "number" then b else 0.4)
	elseif kind == "Strike" and player:GetAttribute("Set_Shake") ~= false then
		flash.Brightness = 0.5
		TweenService:Create(flash, TweenInfo.new(0.4), { Brightness = 0 }):Play()
	end
end)
