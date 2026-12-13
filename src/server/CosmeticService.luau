--!strict
-- B7-1 cosmetics: the equipped umbrella (held open above the head) and trail, rebuilt on every spawn and
-- whenever the player equips something else. Built from plain parts, welded to the character.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"))

local S = Config.Shop

local CosmeticService = {}

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

local function piece(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

local function dress(player: Player, character: Model)
	for _, name in { "Umbrella", "RainTrail" } do
		local old = character:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	for _, name in { "TrailTop", "TrailBottom" } do -- old trail attachments (and their Firefly sparks)
		local old = root:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end

	-- Umbrella: a stick from the right side of the body up to a wide canopy over the head.
	local umbrellaId = player:GetAttribute("Umbrella")
	local umbrella = if typeof(umbrellaId) == "string" then S.Umbrellas[umbrellaId] else nil
	if umbrella then
		local model = Instance.new("Model")
		model.Name = "Umbrella"
		local base = root.CFrame * CFrame.new(1.4, 0, 0)
		local stick = piece(model, "Stick", Vector3.new(0.15, 5.5, 0.15), base * CFrame.new(0, 2.2, 0), Color3.fromRGB(90, 70, 50), Enum.Material.Wood)
		local canopy = piece(model, "Canopy", Vector3.new(0.6, 6, 6), base * CFrame.new(-1.2, 5, 0) * CFrame.Angles(0, 0, math.rad(90)), umbrella.Color, Enum.Material.Fabric, Enum.PartType.Cylinder)
		local tip = piece(model, "Tip", Vector3.new(0.3, 0.8, 0.3), base * CFrame.new(-1.2, 5.6, 0), Color3.fromRGB(230, 230, 230), Enum.Material.Metal)
		weld(root, stick)
		weld(stick, canopy)
		weld(canopy, tip)
		model.Parent = character
	end

	-- Trail between two attachments on the root.
	local trailId = player:GetAttribute("Trail")
	local trailDef = if typeof(trailId) == "string" and trailId ~= S.DefaultTrail then S.Trails[trailId] else nil
	if trailDef then
		local a0 = Instance.new("Attachment")
		a0.Name = "TrailTop"
		a0.Position = Vector3.new(0, 0.8, 0)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Name = "TrailBottom"
		a1.Position = Vector3.new(0, -0.8, 0)
		a1.Parent = root
		local trail = Instance.new("Trail")
		trail.Name = "RainTrail"
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Lifetime = 0.6
		trail.LightEmission = 0.6
		if trailId == "Rainbow" then
			trail.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
				ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 200, 60)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 220, 110)),
				ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 160, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 90, 255)),
			})
		elseif trailId == "Lightning" then
			trail.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), trailDef.Color)
			trail.LightEmission = 1
			trail.Lifetime = 0.35
			trail.WidthScale = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0.3),
				NumberSequenceKeypoint.new(0.6, 0.9),
				NumberSequenceKeypoint.new(1, 0.1),
			})
		else
			trail.Color = ColorSequence.new(trailDef.Color)
		end
		trail.Transparency = NumberSequence.new(0.2, 1)
		if trailId == "Firefly" then
			-- little glowing sparks that drift off behind you
			local sparks = Instance.new("ParticleEmitter")
			sparks.Name = "Fireflies"
			sparks.Color = ColorSequence.new(trailDef.Color)
			sparks.LightEmission = 1
			sparks.Size = NumberSequence.new(0.25, 0)
			sparks.Lifetime = NumberRange.new(0.8, 1.4)
			sparks.Rate = 14
			sparks.Speed = NumberRange.new(0.5, 1.5)
			sparks.SpreadAngle = Vector2.new(180, 180)
			sparks.Parent = a1
		end
		trail.Parent = character
	end
end

-- B29-1 overhead tag: name, level and title. Rebuilt with the character and when the level changes.
local function tag(player: Player, character: Model)
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local old = head:FindFirstChild("BashTag")
	if old then
		old:Destroy()
	end
	local level = tonumber(player:GetAttribute("Level")) or 1
	local levels = {}
	for i, t in Config.Titles do
		levels[i] = t.Level
	end
	local title = Config.Titles[Rules.TitleIndex(levels, level)]
	local gui = Instance.new("BillboardGui")
	gui.Name = "BashTag"
	gui.Size = UDim2.fromOffset(200, 46)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 80
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	local function line(name: string, y: number, h: number, text: string, color: Color3, font: Enum.Font)
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromOffset(0, y)
		t.Size = UDim2.new(1, 0, 0, h)
		t.Font = font
		t.TextScaled = true
		t.TextColor3 = color
		t.TextStrokeTransparency = 0.4
		t.Text = text
		t.Parent = gui
	end
	local streak = tonumber(player:GetAttribute("DryStreak")) or 0 -- B43-1
	local name = if streak >= Config.DryStreak.ShowFrom then "🔥" .. streak .. " " .. player.DisplayName else player.DisplayName
	line("Name", 0, 24, name, if streak >= Config.DryStreak.ShowFrom then Color3.fromRGB(255, 190, 110) else Color3.new(1, 1, 1), Enum.Font.GothamBold)
	local worn = player:GetAttribute("AchievementTitle") -- B57-1: a worn achievement replaces the level title
	if typeof(worn) == "string" and worn ~= "" then
		line("Title", 24, 20, string.format("Lv %d  « %s »", level, worn), Config.Achievements.TitleColor, Enum.Font.GothamBold)
	else
		line("Title", 24, 20, string.format("Lv %d  %s", level, title.Name), title.Color, Enum.Font.GothamMedium)
	end
	gui.Parent = head
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- our tag replaces the default name
	end
end

function CosmeticService.Start()
	local function watch(player: Player)
		local function redo()
			if player.Character then
				dress(player, player.Character)
				tag(player, player.Character)
			end
		end
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			character:WaitForChild("Head", 10)
			dress(player, character)
			tag(player, character)
		end)
		player:GetAttributeChangedSignal("Umbrella"):Connect(redo)
		player:GetAttributeChangedSignal("Trail"):Connect(redo)
		local function retag()
			if player.Character then
				tag(player, player.Character)
			end
		end
		player:GetAttributeChangedSignal("Level"):Connect(retag)
		player:GetAttributeChangedSignal("DryStreak"):Connect(retag)
		player:GetAttributeChangedSignal("AchievementTitle"):Connect(retag)
		redo()
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return CosmeticService
