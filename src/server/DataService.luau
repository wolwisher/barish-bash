--!strict
-- B6-1 saved data with ProfileStore (vendored, Apache 2.0). Clients see data only as attributes:
-- Coins, Wins, Umbrellas (JSON), Trails (JSON), Pets (JSON), Umbrella, Trail, Pet, DataLoaded. leaderstats shows Wins, Level, Coins.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ProfileStore = require(script.Parent:WaitForChild("Vendor"):WaitForChild("ProfileStore"))
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"))

local S = Config.Shop

local DataService = {}

export type Data = {
	Coins: number,
	Wins: number,
	RoundsPlayed: number,
	RoundsSurvived: number,
	Umbrellas: { [string]: boolean },
	Trails: { [string]: boolean },
	Umbrella: string,
	Trail: string,
	Pets: { [string]: boolean }, -- B63-1
	Pet: string,
	PurchaseIds: { string },
	Level: number,
	XP: number,
	DailyDay: number,
	Streak: number,
	Quests: QuestState,
	ObbyDay: number,
	Settings: { [string]: boolean },
	BestStages: number,
	Codes: { [string]: boolean },
	Stats: { [string]: number },
	Weekly: WeeklyState,
	Achievements: { [string]: boolean }, -- B57-1 claimed ids
	Title: string, -- B57-1 achievement worn as a title, or ""
	Season: SeasonState, -- B61-1 Monsoon Pass
}

export type SeasonState = { Id: number, XP: number, Paid: number }

export type WeeklyState = { Week: number, Progress: number, Done: boolean }

export type QuestState = { Day: number, Progress: { [string]: number }, Done: { [string]: boolean } }

local TEMPLATE: Data = {
	Coins = Config.Data.StartingCoins,
	Wins = 0,
	RoundsPlayed = 0,
	RoundsSurvived = 0,
	Umbrellas = { [S.DefaultUmbrella] = true },
	Trails = { [S.DefaultTrail] = true },
	Umbrella = S.DefaultUmbrella,
	Trail = S.DefaultTrail,
	Pets = { [S.DefaultPet] = true },
	Pet = S.DefaultPet,
	PurchaseIds = {},
	Level = 1,
	XP = 0,
	DailyDay = -1,
	Streak = 0,
	Quests = { Day = -1, Progress = {}, Done = {} },
	ObbyDay = -1,
	Settings = {},
	BestStages = 0,
	Codes = {},
	Stats = {},
	Weekly = { Week = -1, Progress = 0, Done = false },
	Achievements = {},
	Title = "",
	Season = { Id = -1, XP = 0, Paid = 0 },
}

local store: any
local profiles: { [Player]: any } = {}

local function dataOf(player: Player): Data?
	local profile = profiles[player]
	return if profile then profile.Data :: Data else nil
end

-- B53-1 this week's challenge (the same for everyone) and the player's progress, reset each week.
local function weeklyState(data: Data): WeeklyState
	local week = Rules.WeekId(os.time())
	if data.Weekly.Week ~= week then
		data.Weekly = { Week = week, Progress = 0, Done = false }
	end
	return data.Weekly
end

local function weeklyDef(week: number)
	local pool = Config.Weekly.Pool
	return pool[Rules.PickQuests(week, 0, #pool, 1)[1]]
end

local events: RemoteEvent? = nil

-- B61-1 the player's Monsoon Pass for the current season (reset when a new season starts).
local function seasonState(data: Data): SeasonState
	local id = Rules.SeasonId(os.time(), Config.Season.Weeks)
	if typeof(data.Season) ~= "table" or data.Season.Id ~= id then
		data.Season = { Id = id, XP = 0, Paid = 0 }
	end
	return data.Season
end

-- B57-1 the stats achievements are measured on (the same view the Stats panel shows, plus the login streak).
local function statsView(data: Data): { [string]: number }
	local view: { [string]: number } = table.clone(data.Stats)
	view.Rounds = data.RoundsPlayed
	view.Survived = data.RoundsSurvived
	view.Wins = data.Wins
	view.Best = data.BestStages or 0
	view.Streak = data.Streak
	return view
end

-- B57-1 pay achievements just reached (coins at once, a banner for the player). Called before every publish.
local function awardAchievements(player: Player, data: Data)
	local A = Config.Achievements
	for _, id in Rules.NewAchievements(statsView(data), A.Order, A.List, data.Achievements) do
		local def = A.List[id]
		data.Achievements[id] = true
		data.Coins += def.Coins
		if events then
			events:FireClient(player, "Achievement", def.Name, def.Coins)
		end
	end
end

local function publish(player: Player)
	local data = dataOf(player)
	if not data or not player.Parent then
		return
	end
	awardAchievements(player, data)
	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("Wins", data.Wins)
	player:SetAttribute("Umbrellas", HttpService:JSONEncode(data.Umbrellas))
	player:SetAttribute("Trails", HttpService:JSONEncode(data.Trails))
	player:SetAttribute("Umbrella", data.Umbrella)
	player:SetAttribute("Trail", data.Trail)
	player:SetAttribute("Pets", HttpService:JSONEncode(data.Pets)) -- B63-1
	player:SetAttribute("Pet", data.Pet)
	player:SetAttribute("Level", data.Level)
	player:SetAttribute("XP", data.XP)
	player:SetAttribute("XPToNext", Rules.XPToNext(data.Level, Config.Levels.BaseXP, Config.Levels.PerLevelXP))
	player:SetAttribute("RoundsPlayed", data.RoundsPlayed)
	player:SetAttribute("Streak", data.Streak)
	player:SetAttribute("BestStages", data.BestStages or 0)
	-- B34-1 lifetime stats for the Stats panel; rounds, survivals, wins and best come from their own fields
	player:SetAttribute("Stats", HttpService:JSONEncode(statsView(data)))
	player:SetAttribute("Achievements", HttpService:JSONEncode(data.Achievements)) -- B57-1
	local season = seasonState(data) -- B61-1
	player:SetAttribute("Season", HttpService:JSONEncode({
		XP = season.XP,
		Paid = season.Paid,
		Ends = Rules.SeasonEnds(os.time(), Config.Season.Weeks),
	}))
	player:SetAttribute("TitleId", data.Title)
	local titleDef = Config.Achievements.List[data.Title]
	player:SetAttribute("AchievementTitle", if titleDef then titleDef.Name else "")
	player:SetAttribute("Quests", HttpService:JSONEncode(DataService.TodaysQuests(player)))
	local weekly = weeklyState(data) -- B53-1
	local wdef = weeklyDef(weekly.Week)
	player:SetAttribute("Weekly", HttpService:JSONEncode({
		Text = wdef.Text,
		Goal = wdef.Goal,
		Coins = wdef.Coins,
		Progress = weekly.Progress,
		Done = weekly.Done,
		Ends = Rules.WeekEnds(os.time()),
	}))
	for _, key in Config.Settings.Order do
		local value = data.Settings[key]
		player:SetAttribute("Set_" .. key, if typeof(value) == "boolean" then value else Config.Settings.Defaults[key])
	end
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		local wins = stats:FindFirstChild("Wins")
		local coins = stats:FindFirstChild("Coins")
		if wins and wins:IsA("IntValue") then
			wins.Value = data.Wins
		end
		if coins and coins:IsA("IntValue") then
			coins.Value = data.Coins
		end
		local level = stats:FindFirstChild("Level")
		if level and level:IsA("IntValue") then
			level.Value = data.Level
		end
	end
end

local function sanitize(data: Data)
	-- B57-1: only known achievements; a title must be one of them
	if typeof(data.Achievements) ~= "table" then
		data.Achievements = {}
	end
	for id, v in data.Achievements do
		if not Config.Achievements.List[id] or v ~= true then
			data.Achievements[id] = nil
		end
	end
	if typeof(data.Title) ~= "string" or data.Achievements[data.Title] ~= true then
		data.Title = ""
	end
	if typeof(data.Level) ~= "number" or data.Level < 1 then
		data.Level = 1
	end
	data.Level = math.min(math.floor(data.Level), Config.Levels.MaxLevel)
	if typeof(data.XP) ~= "number" or data.XP < 0 then
		data.XP = 0
	end
	if typeof(data.Coins) ~= "number" or data.Coins ~= data.Coins or data.Coins < 0 then
		data.Coins = 0
	end
	data.Coins = math.floor(data.Coins)
	for id in data.Umbrellas do
		if not S.Umbrellas[id] then
			data.Umbrellas[id] = nil
		end
	end
	for id in data.Trails do
		if not S.Trails[id] then
			data.Trails[id] = nil
		end
	end
	if typeof(data.Codes) ~= "table" then
		data.Codes = {}
	end
	if typeof(data.Settings) ~= "table" then
		data.Settings = {}
	end
	if typeof(data.Weekly) ~= "table" or typeof(data.Weekly.Progress) ~= "number" then -- B53-1
		data.Weekly = { Week = -1, Progress = 0, Done = false }
	end
	if typeof(data.Stats) ~= "table" then -- B34-1
		data.Stats = {}
	end
	for key, value in data.Stats do
		if not table.find(Config.Stats.Tracked, key) or typeof(value) ~= "number" or value ~= value or value < 0 then
			data.Stats[key] = nil
		end
	end
	for key, value in data.Settings do
		if Config.Settings.Defaults[key] == nil or typeof(value) ~= "boolean" then
			data.Settings[key] = nil
		end
	end
	data.Umbrellas[S.DefaultUmbrella] = true
	data.Trails[S.DefaultTrail] = true
	if not data.Umbrellas[data.Umbrella] then
		data.Umbrella = S.DefaultUmbrella
	end
	if not data.Trails[data.Trail] then
		data.Trail = S.DefaultTrail
	end
	-- B63-1 pets
	if typeof(data.Pets) ~= "table" then
		data.Pets = {}
	end
	for id in data.Pets do
		if not S.Pets[id] then
			data.Pets[id] = nil
		end
	end
	data.Pets[S.DefaultPet] = true
	if typeof(data.Pet) ~= "string" or not data.Pets[data.Pet] then
		data.Pet = S.DefaultPet
	end
end

-- B14-1: today's quest progress, reset when the UTC day changes.
local function questState(data: Data): QuestState
	local today = Rules.UtcDay(os.time())
	if typeof(data.Quests) ~= "table" or data.Quests.Day ~= today then
		data.Quests = { Day = today, Progress = {}, Done = {} }
	end
	return data.Quests
end

export type QuestView = { Id: string, Text: string, Stat: string, Goal: number, Coins: number, Progress: number, Done: boolean }

function DataService.TodaysQuests(player: Player): { QuestView }
	local data = dataOf(player)
	local list: { QuestView } = {}
	if not data then
		return list
	end
	local state = questState(data)
	local Q = Config.Quests
	for _, index in Rules.PickQuests(state.Day, player.UserId, #Q.Pool, Q.PerDay) do
		local def = Q.Pool[index]
		table.insert(list, {
			Id = def.Id,
			Text = def.Text,
			Stat = def.Stat,
			Goal = def.Goal,
			Coins = def.Coins,
			Progress = math.min(def.Goal, state.Progress[def.Id] or 0),
			Done = state.Done[def.Id] == true,
		})
	end
	return list
end

-- Adds to every unfinished quest of today that counts this stat. Pays finished quests and returns them.
-- B34-1 lifetime counters (only names in Config.Stats.Tracked are kept). Does not publish.
local function bump(data: Data, stat: string, amount: number)
	if amount > 0 and table.find(Config.Stats.Tracked, stat) then
		data.Stats[stat] = (data.Stats[stat] or 0) + math.floor(amount)
	end
end

function DataService.AddStat(player: Player, stat: string, amount: number)
	local data = dataOf(player)
	if data then
		bump(data, stat, amount)
		publish(player)
	end
end

function DataService.AddQuestStat(player: Player, stat: string, amount: number): { QuestView }
	local data = dataOf(player)
	local finished: { QuestView } = {}
	if not data or amount <= 0 then
		return finished
	end
	bump(data, stat, amount) -- every quest stat is a lifetime stat too
	local weekly = weeklyState(data) -- B53-1
	local wdef = weeklyDef(weekly.Week)
	if wdef.Stat == stat and not weekly.Done then
		weekly.Progress = math.min(wdef.Goal, weekly.Progress + amount)
		if weekly.Progress >= wdef.Goal then
			weekly.Done = true
			data.Coins += wdef.Coins
			table.insert(finished, {
				Id = wdef.Id,
				Text = "Weekly: " .. wdef.Text,
				Stat = wdef.Stat,
				Goal = wdef.Goal,
				Coins = wdef.Coins,
				Progress = wdef.Goal,
				Done = true,
			})
		end
	end
	local state = questState(data)
	for _, quest in DataService.TodaysQuests(player) do
		if quest.Stat == stat and not quest.Done then
			local progress = math.min(quest.Goal, (state.Progress[quest.Id] or 0) + amount)
			state.Progress[quest.Id] = progress
			if progress >= quest.Goal then
				state.Done[quest.Id] = true
				data.Coins += quest.Coins
				table.insert(finished, quest)
			end
		end
	end
	publish(player)
	return finished
end

function DataService.IsLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

-- reason "Round" coins are doubled by the 2x Coins pass; "Purchase" coins are not.
function DataService.AddCoins(player: Player, amount: number, reason: string?)
	local data = dataOf(player)
	if not data or amount == 0 then
		return
	end
	if amount > 0 and reason == "Round" and player:GetAttribute("Pass_DoubleCoins") == true then
		amount *= Config.Monetization.CoinMultiplier
	end
	data.Coins = math.max(0, data.Coins + math.floor(amount))
	if reason ~= "Purchase" then
		bump(data, "CoinsEarned", amount) -- B34-1 (bought coins don't count)
	end
	publish(player)
end

function DataService.TrySpend(player: Player, amount: number): boolean
	local data = dataOf(player)
	if not data or amount < 0 or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	publish(player)
	return true
end

-- kind: "Umbrella", "Trail" or "Pet" (B63-1)
local function ownedOf(data: Data, kind: string): { [string]: boolean }
	return if kind == "Umbrella" then data.Umbrellas elseif kind == "Pet" then data.Pets else data.Trails
end

function DataService.Owns(player: Player, kind: string, id: string): boolean
	local data = dataOf(player)
	if not data then
		return false
	end
	return ownedOf(data, kind)[id] == true
end

function DataService.Give(player: Player, kind: string, id: string)
	local data = dataOf(player)
	if not data then
		return
	end
	ownedOf(data, kind)[id] = true
	publish(player)
end

function DataService.Equip(player: Player, kind: string, id: string): boolean
	local data = dataOf(player)
	if not data or not DataService.Owns(player, kind, id) then
		return false
	end
	if kind == "Umbrella" then
		data.Umbrella = id
	elseif kind == "Pet" then
		data.Pet = id
	else
		data.Trail = id
	end
	publish(player)
	return true
end

-- Round results (B5-1): survived adds to RoundsSurvived; won adds a Win (last standing or solo survivor).
function DataService.RecordRound(player: Player, survived: boolean, won: boolean)
	local data = dataOf(player)
	if not data then
		return
	end
	data.RoundsPlayed += 1
	if survived then
		data.RoundsSurvived += 1
	end
	if won then
		data.Wins += 1
	end
	publish(player)
end

-- Grant a developer product once per purchase id, and confirm only after it is saved.
function DataService.HandlePurchase(player: Player, purchaseId: string, grant: () -> ()): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local data = profile.Data :: Data
	if not table.find(data.PurchaseIds, purchaseId) then
		grant()
		table.insert(data.PurchaseIds, purchaseId)
		while #data.PurchaseIds > Config.Monetization.ReceiptHistory do
			table.remove(data.PurchaseIds, 1)
		end
	end
	local function saved(): boolean
		local last = profile.LastSavedData
		return last ~= nil and typeof(last.PurchaseIds) == "table" and table.find(last.PurchaseIds, purchaseId) ~= nil
	end
	if saved() then
		return true
	end
	profile:Save()
	local deadline = os.clock() + Config.Monetization.SaveWaitSeconds
	while os.clock() < deadline and profile:IsActive() do
		if saved() then
			return true
		end
		task.wait(0.5)
	end
	return saved()
end

function DataService.GetLevel(player: Player): number
	local data = dataOf(player)
	return if data then data.Level else 1
end

-- B11-2: add XP; returns the new level if the player levelled up.
function DataService.AddXP(player: Player, amount: number): number?
	local data = dataOf(player)
	if not data or amount <= 0 then
		return nil
	end
	local L = Config.Levels
	local before = data.Level
	data.Level, data.XP = Rules.AddXP(data.Level, data.XP, amount, L.BaseXP, L.PerLevelXP, L.MaxLevel)
	-- B61-1 Monsoon Pass: the same XP fills the pass; pay every tier just reached
	local P = Config.Season
	local plus = player:GetAttribute("Pass_MonsoonPass") == true
	local season = seasonState(data)
	season.XP += math.floor(amount * (if plus then P.PlusXP else 1) + 0.5)
	local reached = Rules.SeasonTier(season.XP, P.TierXP, #P.Tiers)
	while season.Paid < reached do
		season.Paid += 1
		local tier = P.Tiers[season.Paid]
		local text: string
		if tier.Kind and tier.Id then
			local owned = if tier.Kind == "Umbrella" then data.Umbrellas else data.Trails
			local catalogue: { [string]: { DisplayName: string } } = if tier.Kind == "Umbrella" then Config.Shop.Umbrellas :: any else Config.Shop.Trails :: any
			local item = catalogue[tier.Id]
			if owned[tier.Id] or not item then
				data.Coins += P.DuplicateCoins
				text = P.DuplicateCoins .. " coins"
			else
				owned[tier.Id] = true
				text = item.DisplayName .. " " .. string.lower(tier.Kind)
			end
		else
			local coins = (tier.Coins or 0) * (if plus then P.PlusCoins else 1)
			data.Coins += coins
			text = coins .. " coins"
		end
		if events then
			events:FireClient(player, "SeasonTier", season.Paid, text)
		end
	end
	publish(player)
	return if data.Level > before then data.Level else nil
end

-- B11-1: pay today's login bonus once. Returns (coins, streak); coins = 0 if already paid today.
function DataService.ClaimDaily(player: Player): (number, number)
	local data = dataOf(player)
	if not data then
		return 0, 0
	end
	local D = Config.Daily
	local today = Rules.UtcDay(os.time())
	local streak, coins = Rules.DailyBonus(data.DailyDay, today, data.Streak, D.Base, D.PerDay, D.MaxDays)
	if coins > 0 then
		data.DailyDay = today
		data.Streak = streak
		DataService.AddCoins(player, coins, "Daily")
	end
	return coins, data.Streak
end

-- B30-1: redeem a code. Returns (ok, message).
function DataService.RedeemCode(player: Player, raw: string): (boolean, string)
	local data = dataOf(player)
	if not data then
		return false, "Your data is still loading"
	end
	local code = string.upper((string.gsub(raw, "%s", "")))
	local def = Config.Codes[code]
	if not def or not def.Active then
		return false, "That code doesn't work"
	end
	if data.Codes[code] then
		return false, "You already used this code"
	end
	data.Codes[code] = true
	DataService.AddCoins(player, def.Coins, "Code")
	return true, string.format("Code redeemed! +%d coins", def.Coins)
end

-- B23-1: personal best of water rises survived in one round. Returns true if this is a new best.
function DataService.RecordBest(player: Player, stages: number): boolean
	local data = dataOf(player)
	if not data or stages <= (data.BestStages or 0) then
		return false
	end
	data.BestStages = stages
	publish(player)
	return true
end

-- B21-1: save one on/off setting (unknown keys are ignored).
function DataService.SetSetting(player: Player, key: string, value: boolean)
	local data = dataOf(player)
	if not data or Config.Settings.Defaults[key] == nil then
		return
	end
	data.Settings[key] = value
	publish(player)
end

-- B17-1: Sky Path reward, once per UTC day. Returns the coins paid (0 if already today).
function DataService.ClaimObby(player: Player): number
	local data = dataOf(player)
	local today = Rules.UtcDay(os.time())
	if not data or data.ObbyDay == today then
		return 0
	end
	data.ObbyDay = today
	DataService.AddCoins(player, Config.Obby.Coins, "Obby")
	return Config.Obby.Coins
end

local function addLeaderstats(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, name in { "Wins", "Level", "Coins" } do -- the player list shows these columns, in this order
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = folder
	end
	folder.Parent = player
end

local function onPlayerAdded(player: Player)
	addLeaderstats(player)
	local profile = store:StartSessionAsync(Config.Data.KeyPrefix .. player.UserId, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if not profile then
		if player.Parent == Players then
			player:Kick("Your data could not be loaded. Please rejoin.")
		end
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick("Your data was loaded on another server. Please rejoin.")
		end
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	sanitize(profile.Data :: Data)
	profiles[player] = profile
	publish(player)
	player:SetAttribute("DataLoaded", true)
end

function DataService.Start()
	store = ProfileStore.New(Config.Data.StoreName, TEMPLATE)
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	-- B57-1 titles: (achievement id) to wear it on your name tag, "" to take it off
	local titleRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TitleRequest") :: RemoteEvent
	titleRemote.OnServerEvent:Connect(function(player: Player, id: any)
		local data = dataOf(player)
		if data and typeof(id) == "string" and (id == "" or data.Achievements[id] == true) then
			data.Title = id
			publish(player)
		end
	end)
	local codeRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RedeemCode") :: RemoteFunction
	local lastCode: { [Player]: number } = {}
	codeRemote.OnServerInvoke = function(player: Player, raw: any)
		if typeof(raw) ~= "string" or #raw > 40 then
			return { ok = false, message = "That code doesn't work" }
		end
		local now = os.clock()
		if lastCode[player] and now - lastCode[player] < 2 then
			return { ok = false, message = "Slow down a little" }
		end
		lastCode[player] = now
		local ok, message = DataService.RedeemCode(player, raw)
		return { ok = ok, message = message }
	end
	Players.PlayerRemoving:Connect(function(player)
		lastCode[player] = nil
	end)
	local settingsRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SettingsRequest") :: RemoteEvent
	local lastSet: { [Player]: number } = {}
	settingsRemote.OnServerEvent:Connect(function(player: Player, key: any, value: any)
		if typeof(key) ~= "string" or typeof(value) ~= "boolean" then
			return
		end
		local now = os.clock()
		if lastSet[player] and now - lastSet[player] < 0.2 then
			return
		end
		lastSet[player] = now
		DataService.SetSetting(player, key, value)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastSet[player] = nil
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			profile:EndSession()
		end
	end)
end

return DataService
