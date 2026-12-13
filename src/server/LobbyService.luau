--!strict
-- B9-2 lobby: a board of the top players in this server (wins this session, and all-time wins), and a
-- safety net that puts anyone not in the round back on the lobby if they fall off it, and the B17-1 Sky Path
-- obby (Goal pad pays Config.Obby.Coins once per UTC day; event ("Obby", coins), coins 0 = already today).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))

local L = Config.Lobby

local LobbyService = {}

local sessionWins: { [Player]: number } = {}
local rows: { TextLabel } = {}
local events: RemoteEvent? = nil

function LobbyService.AddSessionWin(player: Player)
	sessionWins[player] = (sessionWins[player] or 0) + 1
end

local function lobbyModel(): Model?
	local town = workspace:FindFirstChild("Town")
	local lobby = town and town:FindFirstChild(Config.Round.LobbyName)
	return if lobby and lobby:IsA("Model") then lobby else nil
end

local function buildBoard()
	local lobby = lobbyModel()
	local board = lobby and lobby:FindFirstChild("Board")
	if not board or not board:IsA("BasePart") then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Leaders"
	gui.Face = Enum.NormalId.Back -- faces the middle of the lobby
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	gui.LightInfluence = 0
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 4)
	layout.Parent = gui
	local function line(order: number, text: string, height: number, color: Color3): TextLabel
		local t = Instance.new("TextLabel")
		t.LayoutOrder = order
		t.Size = UDim2.new(0.94, 0, 0, height)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.TextColor3 = color
		t.Text = text
		t.Parent = gui
		return t
	end
	line(0, "Driest players here", 44, Color3.fromRGB(255, 215, 80))
	line(1, "name   wins today / all time", 22, Color3.fromRGB(170, 190, 220))
	for i = 1, L.BoardRows do
		table.insert(rows, line(i + 1, "", 26, Color3.new(1, 1, 1)))
	end
	gui.Parent = board
end

local function refreshBoard()
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		local sa, sb = sessionWins[a] or 0, sessionWins[b] or 0
		if sa ~= sb then
			return sa > sb
		end
		return (tonumber(a:GetAttribute("Wins")) or 0) > (tonumber(b:GetAttribute("Wins")) or 0)
	end)
	for i, label in rows do
		local p = list[i]
		label.Text = if p
			then string.format("%d. %s   %d / %d", i, p.DisplayName, sessionWins[p] or 0, tonumber(p:GetAttribute("Wins")) or 0)
			else ""
	end
end

local function rescue()
	local lobby = lobbyModel()
	local spawn = lobby and lobby:FindFirstChild("Spawn")
	if not spawn or not spawn:IsA("BasePart") then
		return
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InRound") ~= true then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and root.Position.Y < spawn.Position.Y - L.FallRescueDepth then
				player.Character:PivotTo(spawn.CFrame + Vector3.new(0, 4, 0))
			end
		end
	end
end

-- B17-1 Sky Path: touching the Goal pad (outside a round) pays once per UTC day, then sends you back.
local function setupSkyPath()
	local lobby = lobbyModel()
	local path = lobby and lobby:FindFirstChild("SkyPath")
	local goal = path and path:FindFirstChild("Goal")
	local spawn = lobby and lobby:FindFirstChild("Spawn")
	if not goal or not goal:IsA("BasePart") or not spawn or not spawn:IsA("BasePart") then
		warn("[Lobby] Sky Path goal missing")
		return
	end
	local sign = path and path:FindFirstChild("Sign")
	if sign and sign:IsA("BasePart") then
		local gui = Instance.new("SurfaceGui")
		gui.Name = "SignText"
		gui.Face = Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.LightInfluence = 0
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.TextColor3 = Color3.fromRGB(255, 215, 80)
		text.Text = string.format("SKY PATH  +%d coins a day", Config.Obby.Coins)
		text.Parent = gui
		gui.Parent = sign
	end
	local busy: { [Player]: boolean } = {}
	goal.Touched:Connect(function(other: BasePart)
		local model = other:FindFirstAncestorOfClass("Model")
		local player = model and Players:GetPlayerFromCharacter(model)
		if not player or busy[player] or player:GetAttribute("InRound") == true then
			return
		end
		busy[player] = true
		local coins = DataService.ClaimObby(player)
		QuestService.Add(player, "Obby", 1)
		if events then
			events:FireClient(player, "Obby", coins)
		end
		task.wait(1)
		if player.Character and player:GetAttribute("InRound") ~= true then
			player.Character:PivotTo(spawn.CFrame + Vector3.new(0, 4, 0))
		end
		busy[player] = nil
	end)
end

function LobbyService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	buildBoard()
	Players.PlayerRemoving:Connect(function(player)
		sessionWins[player] = nil
	end)
	task.spawn(function()
		local nextBoard = 0
		while true do
			rescue() -- often, so a fall off the lobby or the Sky Path is caught quickly
			if os.clock() >= nextBoard then
				nextBoard = os.clock() + L.BoardRefreshSeconds
				refreshBoard()
			end
			task.wait(0.25)
		end
	end)
	setupSkyPath()
end

return LobbyService
