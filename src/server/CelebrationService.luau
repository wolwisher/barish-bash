--!strict
-- B33-1 celebration: when a round ends with someone still dry, the rain clears to a rainbow over the arena and
-- every survivor bursts with confetti. The last one standing also wears a golden crown until the next round.
-- Everything is cleared with the round (RoundService calls Clear after Results).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"))

local C = Config.Celebration

local CelebrationService = {}

local folder: Folder? = nil
local extras: { Instance } = {} -- confetti and crowns parented to characters

local function confettiSequence(): ColorSequence
	local keys = {}
	for i, rgb in C.RainbowColors do
		local t = (i - 1) / (#C.RainbowColors - 1)
		table.insert(keys, ColorSequenceKeypoint.new(t, Color3.fromRGB(rgb[1], rgb[2], rgb[3])))
	end
	return ColorSequence.new(keys)
end

local function addConfetti(root: BasePart)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Confetti"
	emitter.Color = confettiSequence()
	emitter.Rate = C.ConfettiRate
	emitter.Lifetime = NumberRange.new(1.5, 2.5)
	emitter.Speed = NumberRange.new(12, 20)
	emitter.SpreadAngle = Vector2.new(35, 35)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Acceleration = Vector3.new(0, -18, 0)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-180, 180)
	emitter.Size = NumberSequence.new(0.35)
	emitter.Parent = root
	table.insert(extras, emitter)
	task.delay(C.ConfettiSeconds, function()
		emitter.Enabled = false
	end)
end

local function addCrown(head: BasePart)
	local crown = Instance.new("Part")
	crown.Name = "WinnerCrown"
	crown.Shape = Enum.PartType.Cylinder -- an upright gold band (cylinder axis is X, so turn it on its side)
	crown.Size = Vector3.new(0.7, 1.5, 1.5)
	crown.Material = Enum.Material.Foil
	crown.Color = Color3.fromRGB(255, 200, 40)
	crown.CanCollide = false
	crown.CanQuery = false
	crown.CanTouch = false
	crown.Massless = true
	crown.CFrame = head.CFrame * CFrame.new(0, head.Size.Y / 2 + 0.4, 0) * CFrame.Angles(0, 0, math.pi / 2)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = head
	weld.Part1 = crown
	weld.Parent = crown
	local light = Instance.new("PointLight")
	light.Color = crown.Color
	light.Range = 8
	light.Brightness = 1.5
	light.Parent = crown
	crown.Parent = head.Parent
	table.insert(extras, crown)
end

-- A rainbow of neon segments: band i sits at radius Radius - i*BandWidth, the arc spans the whole arena.
local function buildRainbow(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Rainbow"
	for i, rgb in C.RainbowColors do
		local radius = C.Radius - (i - 1) * C.BandWidth
		for _, seg in Rules.ArcSegments(radius, C.Segments) do
			local part = Instance.new("Part")
			part.Name = "Band"
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Material = Enum.Material.Neon
			part.Transparency = C.Transparency
			part.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
			part.Size = Vector3.new(seg.length + 0.2, C.BandWidth, 1)
			-- the arc stands in the X-Y plane, a little behind the arena's far side
			part.CFrame = CFrame.new(seg.x, C.BaseHeight + seg.y, C.Depth) * CFrame.Angles(0, 0, seg.angle)
			part.Parent = model
		end
	end
	model.Parent = parent
end

-- Called by RoundService once results are known.
function CelebrationService.Celebrate(survivors: { Player }, lastStanding: boolean)
	local f = folder
	if not f or #survivors == 0 then
		return
	end
	buildRainbow(f)
	for _, player in survivors do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			addConfetti(root)
		end
		local head = character and character:FindFirstChild("Head")
		if lastStanding and head and head:IsA("BasePart") then
			addCrown(head)
		end
	end
end

function CelebrationService.Clear()
	if folder then
		folder:ClearAllChildren()
	end
	for _, inst in extras do
		inst:Destroy()
	end
	table.clear(extras)
end

function CelebrationService.Start()
	local f = Instance.new("Folder")
	f.Name = "Celebration"
	f.Parent = workspace
	folder = f
end

return CelebrationService
