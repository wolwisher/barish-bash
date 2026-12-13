--!strict
-- B25-1 rafts: at the start of a round a few wooden rafts are placed in the streets of the arena. They are
-- unanchored and light, so Terrain water lifts them as the flood rises: a second chance for anyone caught low.
-- Cleared with the round.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local C = Config.Rafts

local RaftService = {}

local folder: Folder? = nil
local rng = Random.new()

-- Footprints (x, z, half size) of every building in the arena, to keep rafts in the streets.
local function footprints(arena: Instance): { { x: number, z: number, r: number } }
	local list = {}
	for _, part in arena:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "Building" then
			table.insert(list, { x = part.Position.X, z = part.Position.Z, r = math.max(part.Size.X, part.Size.Z) / 2 })
		end
	end
	return list
end

local function makeRaft(position: Vector3): Model
	local model = Instance.new("Model")
	model.Name = "Raft"
	local deck = Instance.new("Part")
	deck.Name = "Deck"
	deck.Size = Vector3.new(C.Size, 1, C.Size)
	deck.Material = Enum.Material.WoodPlanks
	deck.Color = Color3.fromRGB(150, 105, 60)
	deck.CustomPhysicalProperties = PhysicalProperties.new(C.Density, 0.6, 0.2)
	deck.CFrame = CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
	deck.Parent = model
	for _, side in { -1, 1 } do -- two logs under the deck
		local log = Instance.new("Part")
		log.Name = "Log"
		log.Shape = Enum.PartType.Cylinder
		log.Size = Vector3.new(C.Size, 1.2, 1.2)
		log.Material = Enum.Material.Wood
		log.Color = Color3.fromRGB(110, 75, 45)
		log.CustomPhysicalProperties = PhysicalProperties.new(C.Density, 0.6, 0.2)
		log.CFrame = deck.CFrame * CFrame.new(0, -0.9, side * (C.Size / 2 - 1))
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = deck
		weld.Part1 = log
		weld.Parent = log
		log.Parent = model
	end
	model.PrimaryPart = deck
	return model
end

function RaftService.Spawn(arena: Instance?)
	RaftService.Clear()
	local f = folder
	if not arena or not f then
		return
	end
	local blocked = footprints(arena)
	local placed: { Vector3 } = {}
	local tries = 0
	while #placed < C.Count and tries < C.Count * 40 do
		tries += 1
		local x, z = rng:NextNumber(-C.Area, C.Area), rng:NextNumber(-C.Area, C.Area)
		local ok = true
		for _, b in blocked do
			if math.max(math.abs(x - b.x), math.abs(z - b.z)) < b.r + C.Size / 2 + 2 then
				ok = false
				break
			end
		end
		for _, p in placed do
			if (Vector3.new(x, 0, z) - p).Magnitude < C.Spacing then
				ok = false
				break
			end
		end
		if ok then
			table.insert(placed, Vector3.new(x, 0, z))
			local raft = makeRaft(Vector3.new(x, 2.5, z))
			raft.Parent = f
			pcall(function()
				(raft.PrimaryPart :: BasePart):SetNetworkOwner(nil) -- the server moves them: smooth for everyone
			end)
		end
	end
end

function RaftService.Clear()
	if folder then
		folder:ClearAllChildren()
	end
end

function RaftService.Start()
	local f = Instance.new("Folder")
	f.Name = "Rafts"
	f.Parent = workspace
	folder = f
end

return RaftService
