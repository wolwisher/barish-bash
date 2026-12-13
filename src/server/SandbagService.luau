--!strict
-- B56-1 sandbags. While a player has the Sandbags power-up (player attribute Sandbags = charges left), each
-- PlaceSandbag() drops an anchored bag under their feet and lifts them onto it, so they can stack up out of
-- the water. The server checks the spot is clear of buildings and other bags' insides; bags go with the round.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local C = Config.Sandbags
local SIZE = Vector3.new(C.Width, C.Height, C.Width)

local SandbagService = {}

local folder: Folder? = nil
local last: { [Player]: number } = {}

local function place(player: Player)
	local charges = tonumber(player:GetAttribute("Sandbags")) or 0
	local f = folder
	if charges <= 0 or not f or player:GetAttribute("InRound") ~= true then
		return
	end
	local now = os.clock()
	if last[player] and now - last[player] < C.Cooldown then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and root and root:IsA("BasePart") and humanoid) or humanoid.Health <= 0 then
		return
	end
	local feet = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
	local center = Vector3.new(root.Position.X, feet + SIZE.Y / 2, root.Position.Z)
	-- the bag's space (shrunk a little) must be free of everything but characters and water
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	local blockers = workspace:GetPartBoundsInBox(CFrame.new(center), SIZE - Vector3.new(0.6, 0.6, 0.6), params)
	for _, part in blockers do
		if part.CanCollide and part ~= workspace.Terrain then
			return -- no room (inside a wall or another bag)
		end
	end
	last[player] = now
	player:SetAttribute("Sandbags", charges - 1)
	local bag = Instance.new("Part")
	bag.Name = "Sandbag"
	bag.Anchored = true
	bag.Size = SIZE
	bag.Material = Enum.Material.Fabric
	bag.Color = C.Color
	bag.TopSurface = Enum.SurfaceType.Smooth
	bag.CFrame = CFrame.new(center)
	bag.Parent = f
	-- lift the player to stand on top
	character:PivotTo(character:GetPivot() + Vector3.new(0, SIZE.Y + 0.1, 0))
end

function SandbagService.Clear()
	if folder then
		folder:ClearAllChildren()
	end
end

function SandbagService.Start()
	local f = Instance.new("Folder")
	f.Name = "Sandbags"
	f.Parent = workspace
	folder = f
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PlaceSandbag") :: RemoteEvent
	remote.OnServerEvent:Connect(place)
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
end

return SandbagService
