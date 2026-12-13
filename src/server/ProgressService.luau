--!strict
-- B11-1 daily login bonus (paid once data loads) and B9-3 weekly global board of wins (OrderedDataStore per
-- week, shown on the lobby's WeeklyBoard part). Wins are batched and sent every Config.WeeklyBoard.FlushSeconds.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Rules"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local BadgeAwardService = require(script.Parent:WaitForChild("BadgeAwardService"))

local W = Config.WeeklyBoard

local ProgressService = {}

local pending: { [number]: number } = {}
local rows: { TextLabel } = {}
local footer: TextLabel? = nil
local names: { [number]: string } = {}
local events: RemoteEvent? = nil

local function storeNow(): any
	local ok, store = pcall(function()
		return DataStoreService:GetOrderedDataStore(W.StoreName .. "_W" .. Rules.WeekId(os.time()))
	end)
	return if ok then store else nil
end

function ProgressService.AddWin(player: Player)
	pending[player.UserId] = (pending[player.UserId] or 0) + 1
end

local function flush()
	local store = storeNow()
	if not store then
		return
	end
	for id, count in pending do
		pending[id] = nil
		local ok = pcall(function()
			store:IncrementAsync(tostring(id), count)
		end)
		if not ok then
			pending[id] = (pending[id] or 0) + count
		end
	end
end

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	local name = if p then p.DisplayName else nil
	if not name then
		local ok, result = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		name = if ok and typeof(result) == "string" then result else "Player"
	end
	names[userId] = name :: string
	return name :: string
end

local function buildBoard()
	local town = workspace:FindFirstChild("Town")
	local lobby = town and town:FindFirstChild(Config.Round.LobbyName)
	local board = lobby and lobby:FindFirstChild("WeeklyBoard")
	if not board or not board:IsA("BasePart") then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Weekly"
	gui.Face = Enum.NormalId.Left -- faces the middle of the lobby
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
	line(0, "Most wins this week", 44, Color3.fromRGB(120, 200, 255))
	for i = 1, W.Rows do
		table.insert(rows, line(i, i .. ". -", 26, Color3.new(1, 1, 1)))
	end
	footer = line(W.Rows + 1, "", 20, Color3.fromRGB(170, 175, 190))
	gui.Parent = board
end

local function refresh()
	local store = storeNow()
	local entries: { any }? = nil
	if store then
		local ok, result = pcall(function()
			return store:GetSortedAsync(false, W.Rows):GetCurrentPage()
		end)
		if ok then
			entries = result
		end
	end
	for i, label in rows do
		local entry = entries and entries[i]
		label.Text = if entry then string.format("%d. %s   %d", i, nameOf(tonumber(entry.key) or 0), entry.value) else i .. ". -"
	end
	if footer then
		local left = Rules.WeekEnds(os.time()) - os.time()
		footer.Text = if entries
			then string.format("Resets in %dd %dh", math.floor(left / 86400), math.floor(left % 86400 / 3600))
			else "Board offline (Studio needs API access)"
	end
end

local function claimDaily(player: Player)
	local coins, streak = DataService.ClaimDaily(player)
	if coins > 0 then
		player:SetAttribute("DailyPaid", streak) -- B42-1 the calendar card reads this (it can't miss it)
		if events then
			events:FireClient(player, "Daily", coins, streak)
		end
	end
	if streak >= 7 then
		BadgeAwardService.Award(player, "Streak7")
	end
end

function ProgressService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	local function watch(player: Player)
		if player:GetAttribute("DataLoaded") then
			task.spawn(claimDaily, player)
		else
			player:GetAttributeChangedSignal("DataLoaded"):Once(function()
				claimDaily(player)
			end)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	game:BindToClose(function()
		if next(pending) then
			flush()
		end
	end)
	buildBoard()
	task.spawn(function()
		local sinceRefresh = math.huge
		while true do
			if sinceRefresh >= W.RefreshSeconds then
				sinceRefresh = 0
				refresh()
			end
			task.wait(W.FlushSeconds)
			sinceRefresh += W.FlushSeconds
			flush()
		end
	end)
end

return ProgressService
