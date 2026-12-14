--!strict
-- B10-1 power-ups. During a round they appear on dry roofs; touching one gives an effect for a few seconds:
--   Speed Chai (faster walking), Spring Chappals (higher jumps), Raincoat (blocks the next lightning/hail hit).
-- Effects are set on the server (Humanoid properties replicate). Player attributes PowerUp / PowerUpEnds
-- tell the HUD what is active; Raincoat sets Shield = true until used or expired. Paper Boat sets Boat = true
-- (RoundService skips flood damage) and welds a paper boat around the character's feet.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Rules"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))

local P = Config.PowerUps

local PowerUpService = {}

local rng = Random.new()
local folder: Folder? = nil
local events: RemoteEvent? = nil
local tokens: { [Player]: number } = {}
local defaults: { [Humanoid]: { walk: number, jump: number } } = {}

local function clearEffect(player: Player, humanoid: Humanoid?)
	if humanoid and defaults[humanoid] then
		humanoid.WalkSpeed = defaults[humanoid].walk
		humanoid.JumpHeight = defaults[humanoid].jump
		defaults[humanoid] = nil
	end
	if player.Parent then
		player:SetAttribute("PowerUp", nil)
		player:SetAttribute("PowerUpEnds", nil)
		player:SetAttribute("Shield", nil)
		player:SetAttribute("Boat", nil)
		player:SetAttribute("Sandbags", nil)
	end
	local character = player.Character
	local boat = character and character:FindFirstChild("PaperBoat")
	if boat then
		boat:Destroy()
	end
end

-- A simple folded-paper boat: a hull and two raised sides, welded to the root part, no collisions.
local function addBoat(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		return
	end
	local model = Instance.new("Model")
	model.Name = "PaperBoat"
	local feet = -(root.Size.Y / 2 + humanoid.HipHeight)
	local color = P.Kinds.PaperBoat.Color
	type Piece = { name: string, size: Vector3, offset: Vector3, tilt: number }
	local pieces: { Piece } = {
		{ name = "Hull", size = Vector3.new(4, 0.6, 6), offset = Vector3.new(0, feet + 0.3, 0), tilt = 0 },
		{ name = "SideL", size = Vector3.new(0.3, 1.4, 6), offset = Vector3.new(-2.1, feet + 0.9, 0), tilt = -20 },
		{ name = "SideR", size = Vector3.new(0.3, 1.4, 6), offset = Vector3.new(2.1, feet + 0.9, 0), tilt = 20 },
		{ name = "Sail", size = Vector3.new(0.2, 2.6, 2.4), offset = Vector3.new(0, feet + 2.2, -1.4), tilt = 0 },
	}
	for _, spec in pieces do
		local part = Instance.new("Part")
		part.Name = spec.name
		part.Size = spec.size
		part.Color = color
		part.Material = Enum.Material.Fabric
		part.CanCollide = false
		part.CanQuery = false
		part.Massless = true
		part.CFrame = root.CFrame * CFrame.new(spec.offset) * CFrame.Angles(0, 0, math.rad(spec.tilt))
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
	end
	model.Parent = character
end

local function apply(player: Player, kind: string)
	local def = P.Kinds[kind]
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not def or not humanoid then
		return
	end
	if def.Heal or def.CoinBonus then -- B38-1 instant heal / B68-1 luck: no timer, the current power-up stays
		if def.Heal then
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + def.Heal)
		end
		if def.CoinBonus then
			player:SetAttribute("Lucky", def.CoinBonus) -- RoundService pays it if you stay dry
		end
		local burst = Instance.new("Sparkles")
		burst.SparkleColor = def.Color
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			burst.Parent = root
			Debris:AddItem(burst, 1.5)
		end
		if events then
			events:FireClient(player, "PowerUp", kind)
		end
		return
	end
	clearEffect(player, humanoid) -- one power-up at a time; a new one replaces the old
	defaults[humanoid] = { walk = humanoid.WalkSpeed, jump = humanoid.JumpHeight }
	if def.WalkSpeed then
		humanoid.WalkSpeed = def.WalkSpeed
	end
	if def.JumpHeight then
		humanoid.UseJumpPower = false
		humanoid.JumpHeight = def.JumpHeight
	end
	if kind == "Raincoat" then
		player:SetAttribute("Shield", true)
	elseif kind == "Sandbags" then -- B56-1 charges; SandbagService places them
		player:SetAttribute("Sandbags", Config.Sandbags.Charges)
	elseif kind == "PaperBoat" then
		player:SetAttribute("Boat", true)
		if player.Character then
			addBoat(player.Character)
		end
	end
	player:SetAttribute("PowerUp", kind)
	player:SetAttribute("PowerUpEnds", workspace:GetServerTimeNow() + def.Seconds)
	tokens[player] = (tokens[player] or 0) + 1
	local token = tokens[player]
	task.delay(def.Seconds, function()
		if tokens[player] == token then
			clearEffect(player, humanoid)
		end
	end)
	if events then
		events:FireClient(player, "PowerUp", kind)
	end
end

-- B69-1 a monkey grabbed it: end the player's timed power-up now. Returns the kind taken, if any.
function PowerUpService.TakeAway(player: Player): string?
	local kind = player:GetAttribute("PowerUp")
	if typeof(kind) ~= "string" then
		return nil
	end
	tokens[player] = (tokens[player] or 0) + 1 -- cancel its timer
	clearEffect(player, player.Character and player.Character:FindFirstChildOfClass("Humanoid"))
	return kind
end

-- Hazards call this instead of TakeDamage, so a Raincoat can block the hit.
-- Gives a power-up directly (supply drops).
function PowerUpService.Give(player: Player, kind: string)
	apply(player, kind)
end

-- B50-1 remember what last hurt this player, so a knock-out can name its cause.
function PowerUpService.MarkHit(player: Player, cause: string)
	player:SetAttribute("LastHit", cause)
	player:SetAttribute("LastHitAt", os.clock())
end

function PowerUpService.HazardDamage(player: Player, humanoid: Humanoid, amount: number, cause: string?)
	if player:GetAttribute("Shield") == true then
		player:SetAttribute("Shield", nil)
		if player:GetAttribute("PowerUp") == "Raincoat" then
			player:SetAttribute("PowerUp", nil)
			player:SetAttribute("PowerUpEnds", nil)
		end
		if events then
			events:FireClient(player, "Blocked")
		end
		QuestService.Add(player, "Blocked", 1)
		return
	end
	if cause then
		PowerUpService.MarkHit(player, cause)
	end
	humanoid:TakeDamage(amount)
end

local function spawnOne(waterLevel: number)
	local f = folder
	if not f or #f:GetChildren() >= P.MaxActive then
		return
	end
	local dry = {}
	for _, roof in CollectionService:GetTagged("Roof") do
		if roof:IsA("BasePart") and roof:IsDescendantOf(workspace) and roof.Position.Y + roof.Size.Y / 2 > waterLevel + P.MinHeightAboveWater then
			table.insert(dry, roof)
		end
	end
	if #dry == 0 then
		return
	end
	local roof = dry[rng:NextInteger(1, #dry)] :: BasePart
	local kind = Rules.WeightedPick(P.Weights, P.Order, rng:NextNumber())
	local def = P.Kinds[kind]
	local spread = roof.Size.X / 2 - 3
	local pickup = Instance.new("Part")
	pickup.Name = kind
	pickup.Shape = Enum.PartType.Ball
	pickup.Size = Vector3.new(2.4, 2.4, 2.4)
	pickup.Anchored = true
	pickup.CanCollide = false
	pickup.Material = Enum.Material.Neon
	pickup.Color = def.Color
	pickup.Position = roof.Position + Vector3.new(rng:NextNumber(-spread, spread), roof.Size.Y / 2 + 2.5, rng:NextNumber(-spread, spread))
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = def.Color
	sparkles.Parent = pickup
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(150, 30)
	sign.StudsOffset = Vector3.new(0, 2.5, 0)
	sign.MaxDistance = 90
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = def.Color
	label.TextStrokeTransparency = 0.3
	label.Text = def.DisplayName
	label.Parent = sign
	sign.Parent = pickup
	local claimed = false
	pickup.Touched:Connect(function(other: BasePart)
		if claimed then
			return
		end
		local model = other:FindFirstAncestorOfClass("Model")
		local player = model and Players:GetPlayerFromCharacter(model)
		if player and player:GetAttribute("InRound") == true then
			claimed = true
			pickup:Destroy()
			apply(player, kind)
			QuestService.Add(player, "PowerUps", 1)
		end
	end)
	pickup.Parent = f
	Debris:AddItem(pickup, P.Lifetime)
end

export type Round = { active: () -> boolean, waterLevel: () -> number }

function PowerUpService.Run(round: Round)
	task.wait(P.FirstAfter)
	while round.active() do
		spawnOne(round.waterLevel())
		local untilTime = os.clock() + P.SpawnEvery
		while round.active() and os.clock() < untilTime do
			task.wait(0.5)
		end
	end
end

function PowerUpService.Clear()
	if folder then
		folder:ClearAllChildren()
	end
	for _, player in Players:GetPlayers() do
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		tokens[player] = (tokens[player] or 0) + 1
		clearEffect(player, humanoid)
	end
end

function PowerUpService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	local f = Instance.new("Folder")
	f.Name = "PowerUps"
	f.Parent = workspace
	folder = f
	Players.PlayerRemoving:Connect(function(player)
		tokens[player] = nil
	end)
end

return PowerUpService
