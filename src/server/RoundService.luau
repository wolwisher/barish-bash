--!strict
-- B1 round loop on the server: Lobby (intermission) → Round → Results, forever.
-- ReplicatedStorage attributes for the HUD: Phase, PhaseEnds (server time), Alive, Cyclone, RoundNumber.
-- Player attribute InRound = true while they are alive in the current round.
-- Clients get RoundEvents: ("Banner", text), ("Eliminated", userId), ("Result", coins, survived, won).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Rules"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local FloodService = require(script.Parent:WaitForChild("FloodService"))
local MapService = require(script.Parent:WaitForChild("MapService"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))
local BadgeAwardService = require(script.Parent:WaitForChild("BadgeAwardService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local SupplyDropService = require(script.Parent:WaitForChild("SupplyDropService"))
local CelebrationService = require(script.Parent:WaitForChild("CelebrationService"))
local RescueService = require(script.Parent:WaitForChild("RescueService"))
local GoldenRainService = require(script.Parent:WaitForChild("GoldenRainService"))
local SandbagService = require(script.Parent:WaitForChild("SandbagService"))
local FriendService = require(script.Parent:WaitForChild("FriendService"))
local AfkService = require(script.Parent:WaitForChild("AfkService"))
local HazardService = require(script.Parent:WaitForChild("HazardService"))
local LobbyService = require(script.Parent:WaitForChild("LobbyService"))
local PowerUpService = require(script.Parent:WaitForChild("PowerUpService"))
local ProgressService = require(script.Parent:WaitForChild("ProgressService"))
local SecondChanceService = require(script.Parent:WaitForChild("SecondChanceService"))
local PickService = require(script.Parent:WaitForChild("PickService"))
local LotusService = require(script.Parent:WaitForChild("LotusService"))

local R, F = Config.Round, Config.Flood

local RoundService = {}

type Entry = {
	player: Player,
	alive: boolean,
	stages: number,
	cause: string?,
	outAt: number?, -- B59-1 when knocked out (os.clock)
	revived: boolean?, -- B59-1 used their second chance
}

local events: RemoteEvent? = nil
local entries: { [Player]: Entry } = {}
local roundActive = false
local skipIntermission = false
local forceCyclone = false
local forceModifier: string? = nil
local dayClockTime = Lighting.ClockTime
local rng = Random.new()

local function fireAll(...: any)
	if events then
		events:FireAllClients(...)
	end
end

local function setPhase(phase: Rules.Phase, seconds: number)
	ReplicatedStorage:SetAttribute("Phase", phase)
	ReplicatedStorage:SetAttribute("PhaseEnds", workspace:GetServerTimeNow() + seconds)
end

local function aliveList(): { Player }
	local list = {}
	for player, e in entries do
		if e.alive and player.Parent then
			table.insert(list, player)
		end
	end
	return list
end

local function publishAlive()
	ReplicatedStorage:SetAttribute("Alive", #aliveList())
end

local function eliminate(player: Player)
	local e = entries[player]
	if not e or not e.alive then
		return
	end
	e.alive = false
	e.outAt = os.clock()
	e.stages = FloodService.StagesDone()
	-- B50-1 the cause: a recent hazard hit, else the flood (or a fall when the character is gone)
	local hitAt = tonumber(player:GetAttribute("LastHitAt"))
	local hit = player:GetAttribute("LastHit")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	e.cause = if typeof(hit) == "string" and hitAt and os.clock() - hitAt <= Config.Causes.RecentSeconds then hit
		elseif not humanoid then "Fell"
		else "Flood"
	if player.Parent then
		player:SetAttribute("InRound", nil)
	end
	fireAll("Eliminated", player.UserId, e.cause)
	publishAlive()
end

local function ready(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return DataService.IsLoaded(player) and humanoid ~= nil and humanoid.Health > 0 and not AfkService.IsAfk(player)
end

-- A random roof that is high enough to be a fair start.
local function dropPoint(): Vector3
	local roofs = {}
	for _, roof in CollectionService:GetTagged("Roof") do
		if roof:IsDescendantOf(workspace) then -- map templates in ServerStorage are tagged too
			table.insert(roofs, roof)
		end
	end
	local fair = {}
	for _, roof in roofs do
		if roof:IsA("BasePart") and roof.Position.Y >= 8 and roof.Position.Y <= 40 then
			table.insert(fair, roof)
		end
	end
	local pick = if #fair > 0 then fair[rng:NextInteger(1, #fair)] else roofs[rng:NextInteger(1, math.max(1, #roofs))]
	if pick and pick:IsA("BasePart") then
		local spread = pick.Size.X / 2 - 2
		return pick.Position + Vector3.new(rng:NextNumber(-spread, spread), R.DropHeight, rng:NextNumber(-spread, spread))
	end
	return Vector3.new(0, 60, 0)
end

-- B59-1 a roof top well above the water for a revived player, or nil if the flood is too high.
local function safeRoofPoint(): Vector3?
	local level = FloodService.Level()
	local safe = {}
	for _, roof in CollectionService:GetTagged("Roof") do
		if roof:IsA("BasePart") and roof:IsDescendantOf(workspace) then
			local top = roof.Position.Y + roof.Size.Y / 2
			if top >= level + Config.SecondChance.MinAboveWater then
				table.insert(safe, roof)
			end
		end
	end
	if #safe == 0 then
		return nil
	end
	local pick = safe[rng:NextInteger(1, #safe)] :: BasePart
	return pick.Position + Vector3.new(0, pick.Size.Y / 2 + 3, 0)
end

local function canRevive(player: Player): boolean
	local e = entries[player]
	local C = Config.SecondChance
	return roundActive
		and e ~= nil
		and not e.alive
		and not e.revived
		and e.outAt ~= nil
		and os.clock() - e.outAt <= C.WindowSeconds
		and player.Parent ~= nil
		and not (C.NotInFinale and ReplicatedStorage:GetAttribute("Finale") == true)
		and safeRoofPoint() ~= nil
end

-- Marks the second chance used at once (so it can't be bought twice), then respawns the player on a safe roof.
-- onFail runs if the respawn can't finish (the round ended or no roof is dry any more), to refund the payment.
local function revive(player: Player, onFail: (() -> ())?): boolean
	if not canRevive(player) then
		return false
	end
	local e = entries[player] :: Entry
	e.revived = true
	task.spawn(function()
		pcall(player.LoadCharacterAsync, player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local point = safeRoofPoint()
		if not roundActive or not character or not humanoid or not point or entries[player] ~= e then
			if onFail and player.Parent then
				onFail()
			end
			return
		end
		character:PivotTo(CFrame.new(point))
		humanoid.Health = humanoid.MaxHealth
		player:SetAttribute("LastHit", nil)
		player:SetAttribute("LastHitAt", nil)
		player:SetAttribute("InRound", true)
		e.alive = true
		e.cause = nil
		humanoid.Died:Once(function()
			eliminate(player)
		end)
		publishAlive()
		fireAll("Revived", player.UserId, player.DisplayName)
		-- If Roblox's own respawn (from the earlier death) replaces this character, put the new one back too.
		local guard = player.CharacterAdded:Connect(function(newCharacter: Model)
			local point2 = safeRoofPoint()
			local newHumanoid = newCharacter:WaitForChild("Humanoid", 5) :: Humanoid?
			if roundActive and e.alive and entries[player] == e and point2 and newHumanoid then
				newCharacter:WaitForChild("HumanoidRootPart", 5)
				newCharacter:PivotTo(CFrame.new(point2))
				newHumanoid.Died:Once(function()
					eliminate(player)
				end)
			end
		end)
		task.delay(Players.RespawnTime + 2, function()
			guard:Disconnect()
		end)
	end)
	return true
end

--------------------------------------------------------------------------------
-- Phases
--------------------------------------------------------------------------------

local function intermission()
	while true do
		local count = 0
		for _, player in Players:GetPlayers() do
			if ready(player) then
				count += 1
			end
		end
		if count >= R.MinPlayers then
			break
		end
		setPhase("Lobby", 0)
		ReplicatedStorage:SetAttribute("Waiting", true)
		task.wait(1)
	end
	ReplicatedStorage:SetAttribute("Waiting", false)
	setPhase("Lobby", R.IntermissionSeconds)
	ReplicatedStorage:SetAttribute("Weekend", Rules.WeekendMultiplier(os.time(), Config.Weekend.Days, Config.Weekend.Multiplier))
	MapService.OpenVote() -- B13-1
	local ends = os.clock() + R.IntermissionSeconds
	while os.clock() < ends - Config.Maps.VoteCloseSeconds and not skipIntermission do
		task.wait(0.25)
	end
	local winner = MapService.CloseVote()
	fireAll("Banner", "Next map: " .. (Config.Maps.Display[winner] or winner))
	while os.clock() < ends and not skipIntermission do
		task.wait(0.25)
	end
	skipIntermission = false
end

local function playRound()
	local cyclone = forceCyclone or rng:NextNumber() < Config.Cyclone.Chance
	forceCyclone = false
	ReplicatedStorage:SetAttribute("Cyclone", cyclone)
	-- B15-1 round modifier (never on top of a cyclone).
	local modifierId: string? = forceModifier
	forceModifier = nil
	if not modifierId and not cyclone and rng:NextNumber() < Config.Modifiers.Chance then
		modifierId = Rules.WeightedPick(Config.Modifiers.Weights, Config.Modifiers.Order, rng:NextNumber())
	end
	local modifier = if modifierId then Config.Modifiers.Kinds[modifierId] else nil
	ReplicatedStorage:SetAttribute("Modifier", if modifier then modifierId else nil)
	if modifier and modifier.ClockTime then
		Lighting.ClockTime = modifier.ClockTime
	end
	local stages = Rules.RoundStages( -- B35-1 Flash Flood rises come sooner
		F.Stages,
		cyclone,
		Config.Cyclone.TimeScale,
		Config.Cyclone.ExtraLevel,
		if modifier then modifier.FloodTimeScale else nil
	)
	ReplicatedStorage:SetAttribute("RoundNumber", (tonumber(ReplicatedStorage:GetAttribute("RoundNumber")) or 0) + 1)

	table.clear(entries)
	PickService.Clear() -- B65-1
	for _, player in Players:GetPlayers() do
		if ready(player) then
			entries[player] = { player = player, alive = true, stages = 0 }
			player:SetAttribute("LastHit", nil)
			player:SetAttribute("LastHitAt", nil)
			player:SetAttribute("Lucky", nil)
			player:SetAttribute("InRound", true)
			local character = player.Character :: Model
			character:PivotTo(CFrame.new(dropPoint()))
			local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
			humanoid.Health = humanoid.MaxHealth
			humanoid.Died:Once(function()
				eliminate(player)
			end)
		end
	end
	local startedWith = 0
	for _ in entries do
		startedWith += 1
	end
	publishAlive()
	if startedWith == 0 then
		return
	end
	-- B64-1 buddy rounds
	local buddies: { [number]: number } = {}
	if startedWith >= Config.Buddies.MinPlayers then
		local ids: { number } = {}
		for p in entries do
			table.insert(ids, p.UserId)
		end
		buddies = Rules.PairUp(ids, function()
			return rng:NextNumber()
		end)
		for p in entries do
			local buddyId = buddies[p.UserId]
			p:SetAttribute("Buddy", buddyId)
			local buddy = if buddyId then Players:GetPlayerByUserId(buddyId) else nil
			if buddy and events then
				events:FireClient(p, "Buddy", buddy.DisplayName, Config.Buddies.Bonus)
			end
		end
	end

	roundActive = true
	setPhase("Round", R.RoundSeconds)
	FloodService.Begin(stages, if modifier then modifier.WaterColor else nil)
	RaftService.Spawn(MapService.Arena()) -- B25-1
	for player in entries do -- B46-1 boosts bought in the shop start now
		local boost = player:GetAttribute("Boost")
		if typeof(boost) == "string" then
			player:SetAttribute("Boost", nil)
			PowerUpService.Give(player, boost)
		end
	end
	fireAll(
		"Banner",
		if cyclone then "CYCLONE ROUND! Water rises faster. Double coins!"
			elseif modifier then modifier.Banner
			else "The monsoon is here! Stay dry!"
	)
	task.spawn(LotusService.Run, { -- B66-1
		active = function()
			return roundActive
		end,
		waterLevel = FloodService.Level,
	})
	task.spawn(SupplyDropService.Run, { -- B27-1
		active = function()
			return roundActive
		end,
		waterLevel = FloodService.Level,
	})
	task.spawn(PowerUpService.Run, {
		active = function()
			return roundActive
		end,
		waterLevel = FloodService.Level,
	})
	task.spawn(RescueService.Run, { -- B45-1
		active = function()
			return roundActive
		end,
		alive = aliveList,
		waterLevel = FloodService.Level,
	})
	task.spawn(HazardService.Run, {
		active = function()
			return roundActive
		end,
		alive = aliveList,
		waterLevel = FloodService.Level,
	})

	local started = os.clock()
	local warned: { [number]: boolean } = {}
	while true do
		task.wait(F.TickSeconds)
		local elapsed = os.clock() - started
		-- B51-1 Final Downpour
		if elapsed >= R.RoundSeconds - R.FinaleSeconds and ReplicatedStorage:GetAttribute("Finale") ~= true then
			ReplicatedStorage:SetAttribute("Finale", true)
			fireAll("Banner", "FINAL DOWNPOUR! Hold on!")
		end
		-- Warnings before each rise (B3-1).
		local nextStage = Rules.NextStage(elapsed, stages)
		if nextStage and not warned[nextStage] and stages[nextStage].Time - elapsed <= F.WarningSeconds then
			warned[nextStage] = true
			fireAll("Banner", "Water rising! Climb higher!")
		end
		-- Flood damage (B3-2).
		local level = FloodService.Level()
		for _, player in aliveList() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local head = character and character:FindFirstChild("Head")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and root:IsA("BasePart") and humanoid then
				local feet = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
				local headY = if head and head:IsA("BasePart") then head.Position.Y else root.Position.Y + 1.5
				local dps = Rules.FloodDamage(feet, headY, level, F.DamagePerSecond, F.DeepDamagePerSecond)
				if dps > 0 and player:GetAttribute("Boat") ~= true then -- B10-3 Paper Boat floats you
					humanoid:TakeDamage(dps * F.TickSeconds)
				end
			else
				eliminate(player) -- no character: fell out of the world or reset
			end
		end
		if Rules.RoundOver(elapsed, R.RoundSeconds, #aliveList(), startedWith, R.EndWhenOneLeft) then
			break
		end
	end
	roundActive = false

	-- Results (B5-1).
	local survivors = aliveList()
	local weekend = Rules.WeekendMultiplier(os.time(), Config.Weekend.Days, Config.Weekend.Multiplier)
	local golden = GoldenRainService.Multiplier() -- B55-1 (this round's coins, if it is falling now)
	local playedRound: { Player } = {}
	for p in entries do
		table.insert(playedRound, p)
	end
	local stagesDone = FloodService.StagesDone()
	local lastStanding = startedWith >= 2 and #survivors == 1
	for player, e in entries do
		if player.Parent then
			local survived = e.alive
			local stagesSurvived = if survived then stagesDone else e.stages
			local coins = Rules.Reward(Config.Rewards, stagesSurvived, survived, survived and lastStanding, cyclone)
			if survived and modifier then
				coins += modifier.Bonus
			end
			local buddyId = buddies[player.UserId]
			local buddyPlayer = if buddyId then Players:GetPlayerByUserId(buddyId) else nil
			local buddyEntry = if buddyPlayer then entries[buddyPlayer] else nil
			local buddyDry = survived and buddyEntry ~= nil and buddyEntry.alive -- B64-1
			if buddyDry then
				coins += Config.Buddies.Bonus
				DataService.AddStat(player, "BuddyRounds", 1)
			end
			player:SetAttribute("Buddy", nil)
			-- B43-1 dry streak: survive rounds in a row for bonus coins
			local streak = if survived then (tonumber(player:GetAttribute("DryStreak")) or 0) + 1 else 0
			player:SetAttribute("DryStreak", streak)
			local streakBonus = Rules.StreakBonus(streak, Config.DryStreak.PerRound, Config.DryStreak.MaxBonus)
			coins += streakBonus
			if table.find(Config.DryStreak.Announce, streak) then
				fireAll("Streak", player.DisplayName, streak)
			end
			coins = math.floor(coins * weekend * golden) -- B22-1 Weekend Downpour, B55-1 Golden Rain
			local lucky = tonumber(player:GetAttribute("Lucky")) -- B68-1
			player:SetAttribute("Lucky", nil)
			if survived and lucky then
				coins = math.floor(coins * (1 + lucky) + 0.5)
			end
			local withFriend = FriendService.HasFriendAmong(player, playedRound) -- B28-1
			if withFriend then
				coins = math.floor(coins * (1 + Config.Friends.Bonus) + 0.5)
			end
			DataService.AddCoins(player, coins, "Round")
			if player:GetAttribute("Pass_DoubleCoins") == true then
				coins *= Config.Monetization.CoinMultiplier -- for the result banner
			end
			local newBest = DataService.RecordBest(player, stagesSurvived) -- B23-1
			local L = Config.Levels
			local xp = Rules.RoundXP(L.PerRound, L.PerStage, L.SurvivedBonus, stagesSurvived, survived)
			if events then -- the result first; quest and level banners queue after it
				events:FireClient(player, "Result", coins, survived, survived and lastStanding, {
					stages = stagesSurvived,
					totalStages = #stages,
					xp = xp,
					map = ReplicatedStorage:GetAttribute("Map"),
					cyclone = cyclone,
					modifier = modifierId,
					bonus = if survived and modifier then modifier.Bonus else 0,
					weekend = weekend,
					golden = golden,
					friend = withFriend,
					buddy = buddyDry,
					lucky = survived and lucky ~= nil,
					newBest = newBest,
					streak = streak,
					streakBonus = streakBonus,
					cause = if survived then nil else e.cause,
					best = player:GetAttribute("BestStages"),
				})
			end
			DataService.RecordRound(player, survived, survived)
			-- B14-1 quests
			QuestService.Add(player, "Rounds", 1)
			QuestService.Add(player, "Stages", stagesSurvived)
			if survived then
				QuestService.Add(player, "Survived", 1)
			end
			-- B16-1 badges
			BadgeAwardService.Award(player, "FirstRound")
			if survived then
				BadgeAwardService.Award(player, "FirstDry")
				if lastStanding then
					BadgeAwardService.Award(player, "LastOneDry")
					DataService.AddStat(player, "LastOneDry", 1) -- B34-1
				end
				if cyclone then
					BadgeAwardService.Award(player, "CycloneSurvivor")
				end
				if modifierId == "NightStorm" then
					BadgeAwardService.Award(player, "NightOwl")
				elseif modifierId == "FlashFlood" then
					BadgeAwardService.Award(player, "FlashFlood") -- B48-1
				end
				if streak >= 5 then
					BadgeAwardService.Award(player, "HotStreak") -- B48-1
				end
			end
			if survived then
				LobbyService.AddSessionWin(player)
				ProgressService.AddWin(player)
			end
			-- B11-2 XP and levels.
			local newLevel = DataService.AddXP(player, xp)
			if newLevel and events then
				events:FireClient(player, "LevelUp", newLevel)
			end
			if DataService.GetLevel(player) >= 10 then
				BadgeAwardService.Award(player, "Level10")
			end
			player:SetAttribute("InRound", nil)
		end
	end
	PickService.Settle(survivors) -- B65-1
	CelebrationService.Celebrate(survivors, lastStanding) -- B33-1
	GoldenRainService.Add(#survivors) -- B55-1 fill the server meter (after this round's coins)
	-- B52-1 round highlights in the feed
	local highlights: { string } = {}
	if #survivors >= 2 then
		local top, topY, close, closeHp = nil, -math.huge, nil, math.huge
		for _, p in survivors do
			local character = p.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and root:IsA("BasePart") and root.Position.Y > topY then
				top, topY = p, root.Position.Y
			end
			if humanoid and humanoid.Health < closeHp then
				close, closeHp = p, humanoid.Health
			end
		end
		if top then
			table.insert(highlights, "🏆 Highest perch: " .. top.DisplayName)
		end
		if close and closeHp < Config.Highlights.CloseCallHealth then
			table.insert(highlights, "😅 Closest call: " .. close.DisplayName .. " (" .. math.ceil(closeHp) .. " health)")
		end
	end
	local lifeguard, saves = RescueService.TopRescuer()
	if lifeguard then
		table.insert(highlights, "🛟 Lifeguard: " .. lifeguard.DisplayName .. " (" .. saves .. (if saves == 1 then " rescue)" else " rescues)"))
	end
	if #highlights > 0 then
		fireAll("Highlights", table.concat(highlights, "\n"))
	end
	if #survivors == 0 then
		fireAll("Banner", "The flood won this time!")
	elseif lastStanding then
		fireAll("Banner", survivors[1].DisplayName .. " is the last one dry!")
	else
		fireAll("Banner", #survivors .. " survived the monsoon!")
	end
end

local function results()
	setPhase("Results", R.ResultsSeconds)
	task.wait(R.ResultsSeconds)
	FloodService.Drain()
	HazardService.Clear()
	RaftService.Clear()
	SupplyDropService.Clear()
	LotusService.Clear()
	CelebrationService.Clear()
	RescueService.Clear()
	SandbagService.Clear()
	ReplicatedStorage:SetAttribute("Modifier", nil)
	ReplicatedStorage:SetAttribute("Finale", nil)
	Lighting.ClockTime = dayClockTime
	PowerUpService.Clear()
	-- Everyone back to the lobby.
	for player in entries do
		if player.Parent then
			task.spawn(function()
				pcall(player.LoadCharacterAsync, player)
			end)
		end
	end
	table.clear(entries)
	publishAlive()
end

function RoundService.IsActive(): boolean
	return roundActive
end

function RoundService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	SecondChanceService.canRevive = canRevive -- B59-1
	SecondChanceService.revive = revive
	Players.PlayerRemoving:Connect(function(player)
		eliminate(player)
		entries[player] = nil
	end)
	local debugFolder = ServerStorage:FindFirstChild("Debug")
	if debugFolder then
		local skip = debugFolder:FindFirstChild("SkipIntermission")
		if skip and skip:IsA("BindableEvent") then
			skip.Event:Connect(function()
				skipIntermission = true
			end)
		end
		local modifierEvent = debugFolder:FindFirstChild("ForceModifier")
		if modifierEvent and modifierEvent:IsA("BindableEvent") then
			-- ServerStorage.Debug.ForceModifier:Fire("NightStorm")
			modifierEvent.Event:Connect(function(id: any)
				if typeof(id) == "string" and Config.Modifiers.Kinds[id] then
					forceModifier = id
					skipIntermission = true
				end
			end)
		end
		local cyclone = debugFolder:FindFirstChild("ForceCyclone")
		if cyclone and cyclone:IsA("BindableEvent") then
			cyclone.Event:Connect(function()
				forceCyclone = true
				skipIntermission = true
			end)
		end
	end
	task.spawn(function()
		while true do
			intermission()
			xpcall(playRound, function(err)
				warn("[Round] round failed: " .. tostring(err) .. "\n" .. debug.traceback())
				roundActive = false
			end)
			results()
		end
	end)
end

return RoundService
