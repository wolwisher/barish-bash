--!strict
-- In-Studio self-test. Start a test, then in the server command bar run:
--     game.ServerStorage.Debug.RunSelfTest:Fire()
-- Prints PASS / FAIL lines for the map, data, round state, and a short flood fill-and-drain.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local SelfTest = {}

local function run()
	local passed, failed = 0, 0
	local function check(name: string, ok: boolean, detail: string?)
		if ok then
			passed += 1
			print("[SelfTest] PASS " .. name)
		else
			failed += 1
			warn("[SelfTest] FAIL " .. name .. (if detail then " (" .. detail .. ")" else ""))
		end
	end
	local arena = workspace:FindFirstChild(Config.Maps.ArenaName)
	check("map loaded into workspace", arena ~= nil, tostring(ReplicatedStorage:GetAttribute("Map")))
	local roofs = 0
	for _, roof in CollectionService:GetTagged("Roof") do
		if roof:IsDescendantOf(workspace) then
			roofs += 1
		end
	end
	check("roofs tagged in the arena", roofs >= 20, tostring(roofs))
	local maps = ServerStorage:FindFirstChild("Maps")
	for _, name in Config.Maps.Order do
		local map = maps and maps:FindFirstChild(name)
		local houses = map and map:FindFirstChild("Houses")
		check("map template " .. name, houses ~= nil and #houses:GetChildren() > 0)
	end
	local town = workspace:FindFirstChild("Town")
	local lobby = town and town:FindFirstChild(Config.Round.LobbyName)
	check("lobby with spawn", lobby ~= nil and lobby:FindFirstChild("Spawn") ~= nil)
	local board = lobby and lobby:FindFirstChild("Board")
	check("lobby board built", board ~= nil and board:FindFirstChild("Leaders") ~= nil)
	local weekly = lobby and lobby:FindFirstChild("WeeklyBoard")
	check("weekly board built", weekly ~= nil and weekly:FindFirstChild("Weekly") ~= nil)
	local skyPath = lobby and lobby:FindFirstChild("SkyPath")
	check("sky path with goal", skyPath ~= nil and skyPath:FindFirstChild("Goal") ~= nil)
	local signPart = skyPath and skyPath:FindFirstChild("Sign")
	check("sky path sign built", signPart ~= nil and signPart:FindFirstChild("SignText") ~= nil)
	local bridges = arena and arena:FindFirstChild("Bridges")
	check("rope bridges present", bridges ~= nil and #bridges:GetChildren() > 0)
	check("power-up folder", workspace:FindFirstChild("PowerUps") ~= nil)
	check("raft folder", workspace:FindFirstChild("Rafts") ~= nil)
	check("supply drop folder", workspace:FindFirstChild("SupplyDrops") ~= nil)
	local phase = ReplicatedStorage:GetAttribute("Phase")
	check("round loop running", phase == "Lobby" or phase == "Round" or phase == "Results", tostring(phase))
	for _, player in Players:GetPlayers() do
		check(player.Name .. ": data loaded", player:GetAttribute("DataLoaded") == true)
		check(player.Name .. ": leaderstats", player:FindFirstChild("leaderstats") ~= nil)
		check(player.Name .. ": level published", typeof(player:GetAttribute("Level")) == "number")
		check(player.Name .. ": daily streak published", typeof(player:GetAttribute("Streak")) == "number")
		check(player.Name .. ": quests published", typeof(player:GetAttribute("Quests")) == "string")
		check(player.Name .. ": settings published", typeof(player:GetAttribute("Set_Rain")) == "boolean")
		check(player.Name .. ": umbrella on character", player.Character ~= nil and player.Character:FindFirstChild("Umbrella") ~= nil)
	end
	if phase ~= "Round" then
		-- Terrain water test: fill a small block and read it back.
		local terrain = workspace.Terrain
		local region = Region3.new(Vector3.new(-200, 300, -200), Vector3.new(-196, 304, -196)):ExpandToGrid(4)
		terrain:FillBlock(CFrame.new(-198, 302, -198), Vector3.new(4, 4, 4), Enum.Material.Water)
		local materials = terrain:ReadVoxels(region, 4)
		check("terrain water can be filled", materials[1][1][1] == Enum.Material.Water)
		terrain:FillBlock(CFrame.new(-198, 302, -198), Vector3.new(4, 4, 4), Enum.Material.Air)
	end
	print(string.format("[SelfTest] done: %d passed, %d failed", passed, failed))
end

function SelfTest.Start()
	local debugFolder = ServerStorage:FindFirstChild("Debug")
	local event = debugFolder and debugFolder:FindFirstChild("RunSelfTest")
	if event and event:IsA("BindableEvent") then
		event.Event:Connect(function()
			task.spawn(run)
		end)
	end
end

return SelfTest
