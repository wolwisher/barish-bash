-- Barish Bash! Config consistency checks (run with: python3 tools/test_config.py path/to/luau).
-- `Config` is provided by tools/test_config.py.
local passed, failed = 0, 0
local function check(name: string, ok: boolean)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function orderMatches(name: string, order: { string }, list: { [string]: any })
	local seen = {}
	for _, id in order do
		check(name .. " order entry " .. id .. " exists", list[id] ~= nil)
		check(name .. " order entry " .. id .. " unique", not seen[id])
		seen[id] = true
	end
	for id in list do
		check(name .. " " .. id .. " is in Order", seen[id] == true)
	end
end

local function weightsOk(name: string, weights: { [string]: number }, order: { string })
	local total = 0
	for id, w in weights do
		check(name .. " weight " .. id .. " is a known id", table.find(order, id) ~= nil)
		check(name .. " weight " .. id .. " >= 0", w >= 0)
		total += w
	end
	check(name .. " weights add up to more than 0", total > 0)
end

-- Hazards
weightsOk("Hazards", Config.Hazards.Weights, Config.Hazards.Order)
for _, id in Config.Hazards.Order do
	check("hazard " .. id .. " has settings", Config.Hazards[id] ~= nil)
end
check("hazard gaps", Config.Hazards.MinGap > 0 and Config.Hazards.MaxGap >= Config.Hazards.MinGap)
local W = Config.Hazards.Whirlpool
check("whirlpool inner ring inside it", W.InnerRadius > 0 and W.InnerRadius < W.Radius)
check("whirlpool pull is escapable (walk speed 16)", W.Pull > 0 and W.Pull < 16)
check("whirlpool ends before the next hazard", W.Seconds < Config.Hazards.MinGap)
local Mk = Config.Hazards.Monkey
check("monkey raid is fair", Mk.WarnSeconds >= 1 and Mk.Speed > 0 and Mk.Radius > 0 and Mk.Shove > 0 and Mk.ShoveSeconds > 0 and Mk.ShoveSeconds < 2)

-- Flood
local last = -math.huge
local lastLevel = Config.Flood.StartLevel
for i, stage in Config.Flood.Stages do
	check("flood stage " .. i .. " later than the one before", stage.Time > last)
	check("flood stage " .. i .. " higher than the one before", stage.Level > lastLevel)
	check("flood stage " .. i .. " ends before the round", stage.Time + Config.Flood.RiseSeconds <= Config.Round.RoundSeconds)
	last, lastLevel = stage.Time + Config.Flood.RiseSeconds, stage.Level
end

-- Power-ups
orderMatches("PowerUps", Config.PowerUps.Order, Config.PowerUps.Kinds)
weightsOk("PowerUps", Config.PowerUps.Weights, Config.PowerUps.Order)
for id, def in Config.PowerUps.Kinds do
	if def.CoinBonus then -- B68-1 instant luck
		check("power-up " .. id .. " bonus is fair", def.CoinBonus > 0 and def.CoinBonus <= 1 and def.Seconds == 0)
	elseif def.Heal then -- instant
		check("power-up " .. id .. " heals a fair amount", def.Heal > 0 and def.Heal <= 100 and def.Seconds == 0)
	else
		check("power-up " .. id .. " lasts", def.Seconds > 0)
	end
end

-- Modifiers
orderMatches("Modifiers", Config.Modifiers.Order, Config.Modifiers.Kinds)
weightsOk("Modifiers", Config.Modifiers.Weights, Config.Modifiers.Order)
check("modifier chance in 0..1", Config.Modifiers.Chance >= 0 and Config.Modifiers.Chance <= 1)
for id, mod in Config.Modifiers.Kinds do
	weightsOk("Modifier " .. id .. " hazards", mod.HazardWeights, Config.Hazards.Order)
	check("modifier " .. id .. " gap scale", mod.GapScale > 0)
	check("modifier " .. id .. " gust scale", mod.GustScale > 0)
	check("modifier " .. id .. " clock", mod.ClockTime == nil or (mod.ClockTime >= 0 and mod.ClockTime < 24))
	check("modifier " .. id .. " bonus", mod.Bonus >= 0)
	if mod.FloodTimeScale then
		local scale = mod.FloodTimeScale
		check("modifier " .. id .. " flood scale", scale > 0.4 and scale < 1)
		local last = Config.Flood.Stages[#Config.Flood.Stages]
		check("modifier " .. id .. " last rise inside the round", last.Time * scale + Config.Flood.RiseSeconds < Config.Round.RoundSeconds)
		local first = Config.Flood.Stages[1]
		check("modifier " .. id .. " first rise after the drop", first.Time * scale > Config.Flood.WarningSeconds)
	end
end

-- Maps
check("default map is listed", table.find(Config.Maps.Order, Config.Maps.Default) ~= nil)
for _, id in Config.Maps.Order do
	check("map " .. id .. " has a display name", typeof(Config.Maps.Display[id]) == "string")
end
check("vote closes inside the lobby", Config.Maps.VoteCloseSeconds < Config.Round.IntermissionSeconds)
check("vote offers 1 to 3 maps (3 buttons)", Config.Maps.Options >= 1 and Config.Maps.Options <= 3)

-- Quests
local ids = {}
local stats = { Rounds = true, Survived = true, Stages = true, PowerUps = true, Blocked = true, Votes = true, Obby = true, Drops = true, Rescues = true }
for _, q in Config.Quests.Pool do
	check("quest " .. q.Id .. " unique", not ids[q.Id])
	ids[q.Id] = true
	check("quest " .. q.Id .. " stat is counted", stats[q.Stat] == true)
	check("quest " .. q.Id .. " goal", q.Goal >= 1)
	check("quest " .. q.Id .. " coins", q.Coins > 0)
end
check("enough quests for a day", #Config.Quests.Pool >= Config.Quests.PerDay)
check("quest panel has rows for a day", Config.Quests.PerDay <= 3)

-- Badges
local badgeIds = {}
for key, badge in Config.Badges do
	check("badge " .. key .. " has a name", #badge.Name > 0)
	check("badge " .. key .. " id ok", badge.Id >= 0 and badge.Id == math.floor(badge.Id))
	if badge.Id ~= 0 then
		check("badge " .. key .. " id unique", not badgeIds[badge.Id])
		badgeIds[badge.Id] = true
	end
end

-- Sounds
for key, sound in Config.Sounds do
	check("sound " .. key .. " id ok", sound.Id >= 0 and sound.Id == math.floor(sound.Id))
	check("sound " .. key .. " volume", sound.Volume > 0 and sound.Volume <= 1)
end

-- Settings
orderMatches("Settings", Config.Settings.Order, Config.Settings.Defaults)
check("at most 3 settings (3 rows)", #Config.Settings.Order <= 3)
for _, key in Config.Settings.Order do
	check("setting " .. key .. " has a label", typeof(Config.Settings.Labels[key]) == "string")
end

-- Weekend
check("weekend multiplier >= 1", Config.Weekend.Multiplier >= 1)
for _, day in Config.Weekend.Days do
	check("weekend day " .. day .. " is 1..7", day >= 1 and day <= 7)
end

-- Cheers
check("cheer coins fit the round cap", Config.Cheer.Coins > 0 and Config.Cheer.Coins <= Config.Cheer.MaxCoinsPerRound)
check("cheer cooldown", Config.Cheer.Cooldown > 0)
check("feed lines fit the HUD (3)", Config.Cheer.FeedLines >= 1 and Config.Cheer.FeedLines <= 3)

-- Rafts
check("rafts float (density < 1)", Config.Rafts.Density > 0 and Config.Rafts.Density < 1)
check("rafts fit inside the walls", Config.Rafts.Area + Config.Rafts.Size / 2 < 120)
check("raft count", Config.Rafts.Count >= 0 and Config.Rafts.Count <= 20)

-- Supply drops
for i, t in Config.SupplyDrop.Times do
	check("supply drop " .. i .. " inside the round", t > 0 and t + Config.SupplyDrop.FallSeconds < Config.Round.RoundSeconds)
end
check("supply drop coins", Config.SupplyDrop.Coins > 0)

-- Friends
check("friends bonus 0..1", Config.Friends.Bonus >= 0 and Config.Friends.Bonus <= 1)

-- Titles
check("first title at level 1", Config.Titles[1].Level == 1)
for i = 2, #Config.Titles do
	check("titles sorted " .. i, Config.Titles[i].Level > Config.Titles[i - 1].Level)
	check("title " .. i .. " within max level", Config.Titles[i].Level <= Config.Levels.MaxLevel)
end

-- Codes
for code, def in Config.Codes do
	check("code " .. code .. " is upper case, no spaces", code == string.upper(code) and not string.find(code, "%s"))
	check("code " .. code .. " coins", def.Coins > 0 and def.Coins <= 1000)
end

-- AFK
check("afk time longer than a lobby", Config.Afk.Seconds > Config.Round.IntermissionSeconds)

-- Shop
orderMatches("Umbrellas", Config.Shop.UmbrellaOrder, Config.Shop.Umbrellas)
check("default umbrella is free", Config.Shop.Umbrellas[Config.Shop.DefaultUmbrella].Price == 0)
for id, u in Config.Shop.Umbrellas do
	check("umbrella " .. id .. " level within max", (u.Level or 1) <= Config.Levels.MaxLevel)
	check("umbrella " .. id .. " falls", u.FallSpeed > 0)
end
orderMatches("Trails", Config.Shop.TrailOrder, Config.Shop.Trails)
for id, t in Config.Shop.Trails do
	check("trail " .. id .. " level within max", (t.Level or 1) <= Config.Levels.MaxLevel)
end
check("default trail exists", Config.Shop.Trails[Config.Shop.DefaultTrail] ~= nil)
-- B63-1 pets
orderMatches("Pets", Config.Shop.PetOrder, Config.Shop.Pets)
for id, pet in Config.Shop.Pets do
	check("pet " .. id .. " level within max", (pet.Level or 1) <= Config.Levels.MaxLevel)
	check("pet " .. id .. " has a known shape", table.find({ "None", "Duck", "Frog", "Turtle", "Peacock" }, pet.Shape) ~= nil)
end
check("default pet exists and is free", Config.Shop.Pets[Config.Shop.DefaultPet] ~= nil and Config.Shop.Pets[Config.Shop.DefaultPet].Price == 0)

-- Sandbags (B56-1)
local Sb = Config.Sandbags
check("sandbag charges", Sb.Charges >= 1 and Sb.Charges <= 5)
check("sandbags lift less than a jump each", Sb.Height > 0.5 and Sb.Height <= 3 and Sb.Width >= 2)
check("sandbag power-up lasts long enough to use", Config.PowerUps.Kinds.Sandbags.Seconds >= 10)

-- Golden Rain (B55-1)
local G = Config.GoldenRain
check("golden goal takes a few rounds", G.Goal >= 10)
check("golden rain lasts a few rounds", G.Minutes * 60 >= Config.Round.RoundSeconds * 2)
check("golden multiplier is fair", G.Multiplier > 1 and G.Multiplier <= 3)

-- Quick chat (B54-1)
check("quick chat fits its 4 buttons", #Config.QuickChat.Phrases >= 1 and #Config.QuickChat.Phrases <= 4)
check("quick chat cooldown", Config.QuickChat.Cooldown >= 1)
for _, phrase in Config.QuickChat.Phrases do
	check("quick chat phrase short: " .. phrase, #phrase <= 16)
end

-- Weekly (B53-1)
for _, w in Config.Weekly.Pool do
	check("weekly " .. w.Id .. " uses a quest stat", stats[w.Stat] == true)
	check("weekly " .. w.Id .. " is a real goal", w.Goal >= 5 and w.Coins >= 200)
end

-- Highlights (B52-1)
check("closest call is a real scare", Config.Highlights.CloseCallHealth > 0 and Config.Highlights.CloseCallHealth < 100)
check("feed fits the 3 highlight lines", Config.Cheer.FeedLines >= 3)

-- Finale (B51-1)
local Rd = Config.Round
check("finale is the end of the round", Rd.FinaleSeconds > 0 and Rd.FinaleSeconds < Rd.RoundSeconds / 3)
check("finale gaps are quick but fair", Rd.FinaleMinGap >= 3 and Rd.FinaleMaxGap >= Rd.FinaleMinGap and Rd.FinaleMaxGap < Config.Hazards.MinGap)

-- Causes (B50-1)
for _, id in Config.Hazards.Order do
	if id ~= "Gust" then -- gusts push, they never hurt
		check("hazard " .. id .. " has a knock-out cause", Config.Causes.Kinds[id] ~= nil)
	end
end
check("flood cause", Config.Causes.Kinds.Flood ~= nil and Config.Causes.Kinds.Fell ~= nil)
check("cause window", Config.Causes.RecentSeconds > 0 and Config.Causes.RecentSeconds <= 10)

-- Rods (B47-1)
check("rod radius covers a tower roof", Config.Rods.Radius >= 12 and Config.Rods.Radius <= 30)

-- Boosts (B46-1)
for _, id in Config.Boosts.Order do
	local def = Config.PowerUps.Kinds[id]
	check("boost " .. id .. " is a power-up", def ~= nil)
	check("boost " .. id .. " has a fair price", (Config.Boosts.Prices[id] or 0) >= 10 and (Config.Boosts.Prices[id] or 0) <= 100)
	check("boost " .. id .. " is timed (not instant)", def ~= nil and def.Heal == nil and def.CoinBonus == nil and def.Seconds > 0)
end

-- Rescue (B45-1)
local Re = Config.Rescue
check("rescue reach is close range", Re.Distance >= 6 and Re.Distance <= 20)
check("rescue hold is quick", Re.HoldSeconds > 0 and Re.HoldSeconds <= 2)
check("rescue coins capped", Re.Coins > 0 and Re.MaxCoinsPerRound >= Re.Coins)
check("rescue cooldown stops farming", Re.Cooldown >= 5)
check("rescues are a lifetime stat", table.find(Config.Stats.Tracked, "Rescues") ~= nil)
check("deal of the day has items and a fair discount", #Config.DealKeys() >= 2 and Config.Shop.DealDiscount > 0 and Config.Shop.DealDiscount < 1)
check("lotus spawns and pays", Config.Lotus.Count >= 1 and Config.Lotus.Coins > 0 and Config.Lotus.AfterSeconds >= 0 and Config.Lotus.StreetGap > 0)
check("picks pay and lock with players left", Config.Picks.Coins > 0 and Config.Picks.LockBelow >= 2)
check("buddies need pairs", Config.Buddies.MinPlayers >= 2 and Config.Buddies.Bonus > 0 and #Config.Buddies.Color == 3)

-- Mist (B44-1)
local Mi = Config.Mist
check("mist band", Mi.LowY < Mi.HighY)
check("mist thins as you climb", Mi.LowDensity > Mi.HighDensity and Mi.HighDensity >= 0 and Mi.LowDensity <= 0.7)
for _, id in Mi.Maps do
	check("mist map " .. id .. " exists", table.find(Config.Maps.Order, id) ~= nil)
end

-- Dry streak (B43-1)
local DS = Config.DryStreak
check("dry streak bonus is modest", DS.PerRound > 0 and DS.MaxBonus >= DS.PerRound and DS.MaxBonus <= 50)
check("dry streak tag from 2+", DS.ShowFrom >= 2)
for i = 2, #DS.Announce do
	check("dry streak announcements ascend " .. i, DS.Announce[i] > DS.Announce[i - 1])
end

-- Calendar (B42-1)
check("calendar shows long enough to read", Config.Calendar.Seconds >= 4 and Config.Calendar.Seconds <= 30)
check("calendar waits about a round", Config.Calendar.MaxWait >= Config.Round.RoundSeconds)

-- Spirit (B41-1)
local Sp = Config.Spirit
check("spirit charge needs a few presses", Sp.ChargeNeeded >= 1 and Sp.ChargeNeeded <= 10)
check("spirit gust weaker than a natural one", Sp.GustScale > 0 and Sp.GustScale <= 1)
check("spirit gusts spaced past one gust", Sp.GapSeconds > Config.Hazards.Gust.Seconds)
check("spirit gusts fit in a round", Sp.MaxPerRound * Sp.GapSeconds < Config.Round.RoundSeconds)
check("spirit cooldown", Sp.Cooldown > 0)

-- Bounce (B40-1)
local rise = Config.Bounce.Speed ^ 2 / (2 * 196.2)
check("awning bounce reaches the roof (12 up + clearance)", rise > 14)
check("awning bounce doesn't fling you into orbit", rise < 30)
check("bounce cooldown", Config.Bounce.Cooldown > 0 and Config.Bounce.Cooldown < 1)

-- River (B39-1)
check("river current is swimmable", Config.River.Speed > 0 and Config.River.Speed < 16)
check("river blend in 0..1", Config.River.Blend > 0 and Config.River.Blend < 1)
check("river foam count", Config.River.FoamCount >= 0 and Config.River.FoamCount <= 40)

-- Forecast (B37-1)
local Fc = Config.Forecast
check("ghost waterline is see-through", Fc.MinTransparency >= 0.4 and Fc.MinTransparency < Fc.MaxTransparency and Fc.MaxTransparency < 1)
check("ghost waterline is thin", Fc.Thickness > 0 and Fc.Thickness <= 1)
check("warning comes before the rise", Config.Flood.WarningSeconds > 0)

-- Danger (B36-1)
local D = Config.Danger
check("danger edges leave the middle clear", D.EdgeSize > 0 and D.EdgeSize <= 0.25)
check("danger strengths in 0..1", D.WaterStrength <= 1 and D.HurtStrength <= D.HurtStrengthLow and D.HurtStrengthLow <= 1)
check("danger low health in 0..1", D.LowHealth > 0 and D.LowHealth < 1)
local swimTick = Config.Flood.DamagePerSecond * Config.Flood.TickSeconds
local deepTick = Config.Flood.DeepDamagePerSecond * Config.Flood.TickSeconds
check("swimming ticks don't flash red", swimTick < D.WaterFlashDamage)
check("going under still flashes red", deepTick >= D.WaterFlashDamage)
check("hurt flash is shorter than a flood tick burst", D.HurtFadeSeconds > 0 and D.HurtFadeSeconds < 2)

-- Stats (B34-1)
check("stats panel fits its 11 rows", #Config.Stats.Rows >= 1 and #Config.Stats.Rows <= 11)
for _, quest in Config.Quests.Pool do
	check("quest stat " .. quest.Stat .. " is tracked", table.find(Config.Stats.Tracked, quest.Stat) ~= nil)
end
for _, row in Config.Stats.Rows do
	local derived = row.Key == "Rate" or row.Key == "Wins" or row.Key == "Best"
	check("stat row " .. row.Key .. " has data", derived or table.find(Config.Stats.Tracked, row.Key) ~= nil)
end

-- Celebration (B33-1)
local Cel = Config.Celebration
check("rainbow has 7 bands", #Cel.RainbowColors == 7)
check("rainbow inner band has room", Cel.Radius - #Cel.RainbowColors * Cel.BandWidth > 40)
check("rainbow stands behind the far wall", Cel.Depth < -120)
check("rainbow top is above the roofs", Cel.BaseHeight + Cel.Radius > 100)
check("confetti stops before the round results end", Cel.ConfettiSeconds <= Config.Round.ResultsSeconds)
for i, rgb in Cel.RainbowColors do
	check("rainbow colour " .. i, #rgb == 3 and rgb[1] <= 255 and rgb[2] <= 255 and rgb[3] <= 255)
end

-- B57-1 achievements
do
	local A = Config.Achievements
	local known: { [string]: boolean } = { Rounds = true, Survived = true, Wins = true, Best = true, Streak = true }
	for _, key in Config.Stats.Tracked do
		known[key] = true
	end
	local seen: { [string]: boolean } = {}
	for _, id in A.Order do
		local def = A.List[id]
		check("achievement " .. id .. " is listed", def ~= nil)
		check("achievement " .. id .. " once in Order", not seen[id])
		seen[id] = true
		if def then
			check("achievement " .. id .. " uses a known stat", known[def.Stat] == true)
			check("achievement " .. id .. " goal and coins", def.Goal > 0 and def.Coins > 0)
			check("achievement " .. id .. " name and text", #def.Name > 0 and #def.Text > 0)
		end
	end
	for id in A.List do
		check("achievement " .. id .. " is in Order", seen[id] == true)
	end
	check("High Ground goal is every flood stage", A.List.HighGround.Goal == #Config.Flood.Stages)
end

-- B58-1 emotes: they share the four quick-chat buttons
check("emotes fit the 4 buttons", #Config.Emotes.List >= 1 and #Config.Emotes.List <= 4)
for i, e in Config.Emotes.List do
	check("emote " .. i .. " has a name and id", #e.Name > 0 and e.Id > 0)
end
check("emote loop time and stop speed", Config.Emotes.LoopSeconds > 0 and Config.Emotes.StopSpeed > 0)

-- B59-1 Second Chance
do
	local C = Config.SecondChance
	check("second chance costs coins", C.Coins > 0 and C.RefundCoins >= C.Coins)
	check("second chance window", C.WindowSeconds >= 3 and C.WindowSeconds <= 30)
	check("second chance lands above water", C.MinAboveWater > 0)
	check("second chance product id is a number", C.ProductId >= 0 and C.Robux > 0)
end

-- B61-1 Monsoon Pass
do
	local S = Config.Season
	check("season length and tier xp", S.Weeks >= 1 and S.TierXP > 0 and S.PlusXP >= 1 and S.PlusCoins >= 1)
	check("season has tiers for the 5 tiles", #S.Tiers >= 5)
	for i, tier in S.Tiers do
		if tier.Kind then
			local list: { [string]: any } = if tier.Kind == "Umbrella" then Config.Shop.Umbrellas else Config.Shop.Trails
			check("season tier " .. i .. " item exists", (tier.Kind == "Umbrella" or tier.Kind == "Trail") and tier.Id ~= nil and list[tier.Id] ~= nil)
			check("season tier " .. i .. " item is pass-only", tier.Id ~= nil and list[tier.Id] ~= nil and list[tier.Id].Season == true)
		else
			check("season tier " .. i .. " pays coins", (tier.Coins or 0) > 0)
		end
	end
	check("Monsoon Pass+ is a listed pass", Config.Monetization.Passes.MonsoonPass ~= nil and table.find(Config.Monetization.PassOrder, "MonsoonPass") ~= nil)
end

print(string.format("config: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("config tests failed")
end
