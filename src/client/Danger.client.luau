--!strict
-- B36-1 danger feedback. While your feet are in the floodwater the screen edges pulse blue and a warning says
-- to climb out; every time you lose health the edges flash red (redder when health is low). Pure client
-- visuals: the overlay sits under the HUD and never blocks clicks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.Danger

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "Danger"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = -1 -- under the HUD
gui.Parent = playerGui

-- Four edge strips whose gradients fade towards the centre.
local function edges(name: string, color: Color3): Frame
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.Active = false
	holder.Parent = gui
	local sides = {
		{ pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(1, C.EdgeSize), rot = 90 },
		{ pos = UDim2.fromScale(0, 1 - C.EdgeSize), size = UDim2.fromScale(1, C.EdgeSize), rot = -90 },
		{ pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(C.EdgeSize, 1), rot = 0 },
		{ pos = UDim2.fromScale(1 - C.EdgeSize, 0), size = UDim2.fromScale(C.EdgeSize, 1), rot = 180 },
	}
	for i, side in sides do
		local strip = Instance.new("Frame")
		strip.Name = "Edge" .. i
		strip.Position = side.pos
		strip.Size = side.size
		strip.BorderSizePixel = 0
		strip.BackgroundColor3 = color
		strip.BackgroundTransparency = 0
		strip.Active = false
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = side.rot
		gradient.Transparency = NumberSequence.new(0, 1)
		gradient.Parent = strip
		strip.Parent = holder
	end
	return holder
end

local water = edges("Water", C.WaterColor)
local hurt = edges("Hurt", C.HurtColor)

local warning = Instance.new("TextLabel")
warning.Name = "Warning"
warning.AnchorPoint = Vector2.new(0.5, 0)
warning.Position = UDim2.new(0.5, 0, 0.62, 0)
warning.Size = UDim2.fromOffset(300, 34)
warning.BackgroundTransparency = 1
warning.Font = Enum.Font.GothamBlack
warning.TextScaled = true
warning.TextColor3 = Color3.fromRGB(150, 210, 255)
warning.TextStrokeTransparency = 0.3
warning.Text = C.WarningText
warning.Visible = false
warning.Parent = gui

-- 0 = invisible, 1 = full strength
local function setStrength(holder: Frame, strength: number)
	for _, strip in holder:GetChildren() do
		if strip:IsA("Frame") then
			strip.BackgroundTransparency = 1 - strength
		end
	end
end
setStrength(water, 0)
setStrength(hurt, 0)

local inWaterNow = false

local hurtValue = Instance.new("NumberValue")
hurtValue.Value = 0
hurtValue.Changed:Connect(function(v: number)
	setStrength(hurt, v)
end)

local function watchHumanoid(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	local last = humanoid.Health
	humanoid.HealthChanged:Connect(function(health: number)
		local lost = last - health
		last = health
		-- small swimming ticks are already shown by the blue glow; a hit or going under still flashes
		local minimum = if inWaterNow then C.WaterFlashDamage else C.MinFlashDamage
		local flashesOn = player:GetAttribute("Set_Shake") ~= false -- B21-1 "Screen flashes" setting
		if lost >= minimum and health > 0 and flashesOn then
			local low = health / math.max(humanoid.MaxHealth, 1) < C.LowHealth
			hurtValue.Value = if low then C.HurtStrengthLow else C.HurtStrength
			TweenService:Create(hurtValue, TweenInfo.new(C.HurtFadeSeconds), { Value = 0 }):Play()
		end
	end)
end
if player.Character then
	task.spawn(watchHumanoid, player.Character)
end
player.CharacterAdded:Connect(watchHumanoid)

RunService.RenderStepped:Connect(function()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local level = ReplicatedStorage:GetAttribute("WaterLevel")
	local inWater = false
	if
		root
		and root:IsA("BasePart")
		and humanoid
		and humanoid.Health > 0
		and typeof(level) == "number"
		and player:GetAttribute("InRound") == true
		and player:GetAttribute("Boat") ~= true -- the Paper Boat keeps you dry
	then
		local feet = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
		inWater = feet < level
	end
	if inWater then
		local pulse = if player:GetAttribute("Set_Shake") == false then 0.5 -- steady glow, no pulsing
			else (math.sin(os.clock() * C.PulseSpeed) + 1) / 2
		setStrength(water, C.WaterStrength * (0.6 + 0.4 * pulse))
	else
		setStrength(water, 0)
	end
	inWaterNow = inWater
	warning.Visible = inWater
end)
