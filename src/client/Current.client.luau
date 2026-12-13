--!strict
-- B39-1 river current (Riverside). While your feet are in the flood above a part tagged River, you are carried
-- downstream (+Z) at Config.River.Speed; swimming across still works. White foam drifts along the river at the
-- water's surface so the flow is visible. The local character is moved here because the client owns its
-- physics (the same way gusts work), and the foam is local only.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"))
local C = Config.River

local player = Players.LocalPlayer
local rng = Random.new()
local events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent

-- B49-1 whirlpools: ("Hazard", "Whirlpool", centre, radius, seconds, pull)
type Whirl = { center: Vector3, radius: number, pull: number, ends: number }
local whirls: { Whirl } = {}
events.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any, e: any)
	if kind == "Hazard" and a == "Whirlpool" and typeof(b) == "Vector3" then
		table.insert(whirls, {
			center = b,
			radius = tonumber(c) or Config.Hazards.Whirlpool.Radius,
			pull = tonumber(e) or Config.Hazards.Whirlpool.Pull,
			ends = os.clock() + (tonumber(d) or Config.Hazards.Whirlpool.Seconds),
		})
	end
end)

local foamFolder = Instance.new("Folder")
foamFolder.Name = "RiverFoam"
foamFolder.Parent = workspace.CurrentCamera

type Foam = { part: Part, river: BasePart, x: number, z: number }
local foam: { Foam } = {}

local function rivers(): { BasePart }
	local list = {}
	for _, inst in CollectionService:GetTagged("River") do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
			table.insert(list, inst)
		end
	end
	return list
end

local function clearFoam()
	foamFolder:ClearAllChildren()
	table.clear(foam)
end

local function makeFoam(river: BasePart)
	for _ = 1, C.FoamCount do
		local part = Instance.new("Part")
		part.Name = "Foam"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.new(1, 1, 1)
		part.Transparency = 0.35
		part.Shape = Enum.PartType.Cylinder
		local d = rng:NextNumber(1.2, 2.6)
		part.Size = Vector3.new(0.2, d, d)
		part.Parent = foamFolder
		table.insert(foam, {
			part = part,
			river = river,
			x = rng:NextNumber(-river.Size.X / 2 + 2, river.Size.X / 2 - 2),
			z = rng:NextNumber(-river.Size.Z / 2, river.Size.Z / 2),
		})
	end
end

local function refreshRivers()
	clearFoam()
	for _, river in rivers() do
		makeFoam(river)
	end
end
CollectionService:GetInstanceAddedSignal("River"):Connect(function()
	task.defer(refreshRivers)
end)
CollectionService:GetInstanceRemovedSignal("River"):Connect(function()
	task.defer(refreshRivers)
end)
refreshRivers()

RunService.Heartbeat:Connect(function(dt: number)
	local level = ReplicatedStorage:GetAttribute("WaterLevel")
	local waterY = if typeof(level) == "number" then level else -math.huge
	-- foam rides the surface while there is water above the riverbed
	for _, f in foam do
		local river = f.river
		local half = river.Size.Z / 2
		f.z += C.FoamSpeed * dt
		if f.z > half then
			f.z -= river.Size.Z
			f.x = rng:NextNumber(-river.Size.X / 2 + 2, river.Size.X / 2 - 2)
		end
		local surface = waterY > river.Position.Y + 0.5
		f.part.Transparency = if surface then 0.35 else 1
		if surface then
			f.part.CFrame = CFrame.new(river.Position.X + f.x, waterY + 0.05, river.Position.Z + f.z)
				* CFrame.Angles(0, 0, math.pi / 2)
		end
	end
	-- push the local swimmer
	if player:GetAttribute("InRound") ~= true or player:GetAttribute("Boat") == true then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid) or humanoid.Health <= 0 then
		return
	end
	local feet = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
	-- whirlpools first: they win over the river
	local now = os.clock()
	for i = #whirls, 1, -1 do
		if now > whirls[i].ends then
			table.remove(whirls, i)
		end
	end
	if feet < waterY then
		for _, w in whirls do
			local vx, vz = Rules.WhirlPull(root.Position.X - w.center.X, root.Position.Z - w.center.Z, w.radius, w.pull)
			if vx ~= 0 or vz ~= 0 then
				local v = root.AssemblyLinearVelocity
				local target = humanoid.MoveDirection * humanoid.WalkSpeed + Vector3.new(vx, 0, vz)
				local horizontal = Vector3.new(v.X, 0, v.Z):Lerp(target, C.Blend)
				root.AssemblyLinearVelocity = Vector3.new(horizontal.X, v.Y, horizontal.Z)
				return
			end
		end
	end
	for _, river in rivers() do
		local p, c = root.Position, river.Position
		if Rules.InCurrent(p.X, p.Z, feet, waterY, c.X, c.Z, river.Size.X / 2, river.Size.Z / 2) then
			local push = Vector3.new(0, 0, C.Speed)
			local v = root.AssemblyLinearVelocity
			local target = humanoid.MoveDirection * humanoid.WalkSpeed + push
			local horizontal = Vector3.new(v.X, 0, v.Z):Lerp(target, C.Blend)
			root.AssemblyLinearVelocity = Vector3.new(horizontal.X, v.Y, horizontal.Z)
			break
		end
	end
end)
