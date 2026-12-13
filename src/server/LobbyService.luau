--!strict
-- B9-2 lobby: a board of the top players in this server (wins this session, and all-time wins), and a
-- safety net that puts anyone not in the round back on the lobby if they fall off it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local L = Config.Lobby

local LobbyService = {}

local sessionWins: { [Player]: number } = {}
local rows: { TextLabel } = {}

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

function LobbyService.Start()
	buildBoard()
	Players.PlayerRemoving:Connect(function(player)
		sessionWins[player] = nil
	end)
	task.spawn(function()
		local t = 0
		while true do
			rescue()
			if t % L.BoardRefreshSeconds == 0 then
				refreshBoard()
			end
			t += 1
			task.wait(1)
		end
	end)
end

return LobbyService
