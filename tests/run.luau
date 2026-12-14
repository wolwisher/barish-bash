-- Barish Bash! unit tests for the pure rules. Run: luau tests/run.luau
local Rules = require("../src/shared/Rules")

local passed, failed = 0, 0
local function check(name: string, ok: boolean)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

local stages = {
	{ Time = 15, Level = 6 },
	{ Time = 35, Level = 14 },
	{ Time = 60, Level = 24 },
}

do
	local level, done = Rules.WaterLevel(0, -2, stages, 6)
	check("water starts low", near(level, -2) and done == 0)
	level, done = Rules.WaterLevel(18, -2, stages, 6)
	check("water halfway up stage 1", near(level, 2) and done == 0)
	level, done = Rules.WaterLevel(21, -2, stages, 6)
	check("water at stage 1", near(level, 6) and done == 1)
	level, done = Rules.WaterLevel(41, -2, stages, 6)
	check("water stage 2 done", near(level, 14) and done == 2)
	level, done = Rules.WaterLevel(999, -2, stages, 6)
	check("water tops out", near(level, 24) and done == 3)
	local prev = -math.huge
	local rising = true
	for t = 0, 80, 0.5 do
		local l = Rules.WaterLevel(t, -2, stages, 6)
		if l < prev - 1e-9 then
			rising = false
		end
		prev = l
	end
	check("water never drops", rising)
end

check("next stage first", Rules.NextStage(0, stages) == 1)
check("next stage second", Rules.NextStage(20, stages) == 2)
check("no next stage", Rules.NextStage(70, stages) == nil)

do
	local c = Rules.PlanStages(stages, true, 0.8, 4)
	check("cyclone sooner", near(c[1].Time, 12) and near(c[3].Time, 48))
	check("cyclone higher", c[1].Level == 10 and c[3].Level == 28)
	local n = Rules.PlanStages(stages, false, 0.8, 4)
	check("normal unchanged", n[2].Time == 35 and n[2].Level == 14)
	check("plan copies", n[1] ~= stages[1])
end

check("dry no damage", Rules.FloodDamage(10, 15, 6, 25, 60) == 0)
check("wet feet damage", Rules.FloodDamage(5, 10, 6, 25, 60) == 25)
check("underwater damage", Rules.FloodDamage(1, 5, 6, 25, 60) == 60)

check("round over by time", Rules.RoundOver(150, 150, 3, 3, true))
check("round over nobody left", Rules.RoundOver(10, 150, 0, 1, true))
check("solo round keeps going", not Rules.RoundOver(10, 150, 1, 1, true))
check("last one standing ends", Rules.RoundOver(10, 150, 1, 4, true))
check("last one rule can be off", not Rules.RoundOver(10, 150, 1, 4, false))
check("two left keeps going", not Rules.RoundOver(10, 150, 2, 4, true))

do
	local R = { PerStageSurvived = 5, Survived = 40, LastStanding = 60, Participation = 5, CycloneMultiplier = 2 }
	check("reward eliminated early", Rules.Reward(R, 0, false, false, false) == 5)
	check("reward stages", Rules.Reward(R, 3, false, false, false) == 20)
	check("reward survivor", Rules.Reward(R, 6, true, false, false) == 75)
	check("reward last standing", Rules.Reward(R, 6, true, true, false) == 135)
	check("reward cyclone doubles", Rules.Reward(R, 6, true, false, true) == 150)
end

do
	local w = { Lightning = 50, Hail = 30, Gust = 20 }
	local order = { "Lightning", "Hail", "Gust" }
	check("pick low", Rules.WeightedPick(w, order, 0) == "Lightning")
	check("pick mid", Rules.WeightedPick(w, order, 0.6) == "Hail")
	check("pick high", Rules.WeightedPick(w, order, 0.99) == "Gust")
	local counts = { Lightning = 0, Hail = 0, Gust = 0 }
	for i = 0, 999 do
		local k = Rules.WeightedPick(w, order, i / 1000)
		counts[k] += 1
	end
	check("pick proportions", counts.Lightning == 500 and counts.Hail == 300 and counts.Gust == 200)
end

check("in radius", Rules.InRadius(3, 4, 5) and not Rules.InRadius(4, 4, 5))

do
	local s, c = Rules.DailyBonus(-1, 100, 0, 25, 10, 7)
	check("daily first ever", s == 1 and c == 25)
	s, c = Rules.DailyBonus(100, 100, 1, 25, 10, 7)
	check("daily same day pays nothing", s == 1 and c == 0)
	s, c = Rules.DailyBonus(100, 101, 1, 25, 10, 7)
	check("daily streak 2", s == 2 and c == 35)
	s, c = Rules.DailyBonus(101, 102, 9, 25, 10, 7)
	check("daily streak capped", s == 10 and c == 85)
	s, c = Rules.DailyBonus(98, 101, 5, 25, 10, 7)
	check("daily missed day resets", s == 1 and c == 25)
	check("utc day", Rules.UtcDay(86399) == 0 and Rules.UtcDay(86400) == 1)
	check("week starts monday", Rules.WeekId(1797206400) == Rules.WeekId(1797206399) + 1)
	check("week ends", Rules.WeekEnds(1797206400 + 10) == 1797206400 + 7 * 86400)
end

do
	check("xp to next", Rules.XPToNext(1, 100, 50) == 100 and Rules.XPToNext(3, 100, 50) == 200)
	local l, x = Rules.AddXP(1, 0, 90, 100, 50, 30)
	check("xp below level", l == 1 and x == 90)
	l, x = Rules.AddXP(1, 90, 170, 100, 50, 30)
	check("xp two levels", l == 3 and x == 10)
	l, x = Rules.AddXP(29, 0, 99999, 100, 50, 30)
	check("xp max level", l == 30 and x == 0)
	check("round xp", Rules.RoundXP(10, 5, 20, 6, true) == 60 and Rules.RoundXP(10, 5, 20, 2, false) == 20)
end

do
	local opts = { "A", "B", "C" }
	check("vote: most votes wins", Rules.TallyVotes({ [1] = "B", [2] = "B", [3] = "A" }, opts, 0) == "B")
	check("vote: tie low roll", Rules.TallyVotes({ [1] = "A", [2] = "C" }, opts, 0) == "A")
	check("vote: tie high roll", Rules.TallyVotes({ [1] = "A", [2] = "C" }, opts, 0.99) == "C")
	check("vote: no votes picks any", Rules.TallyVotes({}, opts, 0.5) == "B")
	check("vote: unknown choice ignored", Rules.TallyVotes({ [1] = "Z", [2] = "C" }, opts, 0) == "C")
end

do
	local a = Rules.PickQuests(20000, 123456, 9, 3)
	local b = Rules.PickQuests(20000, 123456, 9, 3)
	check("quests: three picked", #a == 3)
	check("quests: same day same quests", a[1] == b[1] and a[2] == b[2] and a[3] == b[3])
	check("quests: all different", a[1] ~= a[2] and a[2] ~= a[3] and a[1] ~= a[3])
	local inRange = true
	for _, i in a do
		inRange = inRange and i >= 1 and i <= 9
	end
	check("quests: in range", inRange)
	local changed = false
	for day = 20001, 20010 do
		local c = Rules.PickQuests(day, 123456, 9, 3)
		changed = changed or c[1] ~= a[1] or c[2] ~= a[2] or c[3] ~= a[3]
	end
	check("quests: change over days", changed)
	check("quests: small pool", #Rules.PickQuests(5, 1, 2, 3) == 2)
	local other = Rules.PickQuests(20000, 999, 9, 3)
	check("quests: valid for other users", #other == 3)
end

do
	local pool = { "A", "B", "C", "D" }
	local function seq(...: number)
		local values, i = { ... }, 0
		return function()
			i += 1
			return values[i] or 0
		end
	end
	local opts = Rules.VoteOptions(pool, 3, "B", seq(0, 0, 0))
	check("vote options: three", #opts == 3)
	check("vote options: skip the map just played", table.find(opts, "B") == nil)
	check("vote options: pool order", opts[1] == "A" and opts[2] == "C" and opts[3] == "D")
	local small = Rules.VoteOptions({ "A", "B", "C" }, 3, "B", seq(0.9, 0.9, 0.9))
	check("vote options: small pool keeps all", #small == 3)
	local picked = Rules.VoteOptions(pool, 2, nil, seq(0.99, 0.99))
	check("vote options: last ones", picked[1] == "C" and picked[2] == "D")
end

do
	-- 1797206400 = Monday 2026-12-14 00:00 UTC
	check("weekday: Monday", Rules.Weekday(1797206400) == 1)
	check("weekday: Sunday night", Rules.Weekday(1797206400 - 1) == 7)
	check("weekday: Saturday", Rules.Weekday(1797206400 - 86400 - 1) == 6)
	check("weekday: Thursday 1970", Rules.Weekday(0) == 4)
	check("weekend: Saturday pays more", Rules.WeekendMultiplier(1797206400 - 86400 * 2 + 10, { 6, 7 }, 1.5) == 1.5)
	check("weekend: Monday normal", Rules.WeekendMultiplier(1797206400 + 10, { 6, 7 }, 1.5) == 1)
end

do
	local titles = { 1, 5, 10 }
	check("title: level 1", Rules.TitleIndex(titles, 1) == 1)
	check("title: level 4", Rules.TitleIndex(titles, 4) == 1)
	check("title: level 5", Rules.TitleIndex(titles, 5) == 2)
	check("title: level 50", Rules.TitleIndex(titles, 50) == 3)
end

do
	local vx, vz = Rules.WhirlPull(10, 0, 16, 14)
	check("whirl: pulls inward", vx < 0)
	check("whirl: swirls sideways", vz > 0)
	local ox, oz = Rules.WhirlPull(20, 0, 16, 14)
	check("whirl: nothing outside", ox == 0 and oz == 0)
	local nearX = Rules.WhirlPull(2, 0, 16, 14)
	check("whirl: stronger near the middle", math.abs(nearX) > math.abs(vx))
end

do
	local rods = { 10, 10, -10, -10 }
	check("rod: near the first", Rules.NearestRod(12, 9, rods, 5) == 1)
	check("rod: near the second", Rules.NearestRod(-8, -11, rods, 5) == 2)
	check("rod: none in range", Rules.NearestRod(0, 40, rods, 5) == nil)
	check("rod: no rods", Rules.NearestRod(0, 0, {}, 5) == nil)
	check("rod: picks the closer", Rules.NearestRod(4, 4, rods, 30) == 1)
end

do
	check("mist: low", Rules.MistDensity(0, 15, 55, 0.5, 0.1) == 0.5)
	check("mist: high", math.abs(Rules.MistDensity(90, 15, 55, 0.5, 0.1) - 0.1) < 1e-9)
	check("mist: halfway", math.abs(Rules.MistDensity(35, 15, 55, 0.5, 0.1) - 0.3) < 1e-9)
end

do
	check("streak: first survival", Rules.StreakBonus(1, 5, 25) == 0)
	check("streak: none", Rules.StreakBonus(0, 5, 25) == 0)
	check("streak: third", Rules.StreakBonus(3, 5, 25) == 10)
	check("streak: capped", Rules.StreakBonus(40, 5, 25) == 25)
end

do
	local cal = Rules.DailyCalendar(3, 25, 10, 7)
	check("calendar: 7 tiles", #cal == 7 and cal[1].day == 1 and cal[7].day == 7)
	check("calendar: states", cal[2].state == "done" and cal[3].state == "today" and cal[4].state == "next")
	check("calendar: coins match the bonus", cal[3].coins == select(2, Rules.DailyBonus(5, 6, 2, 25, 10, 7)))
	local wk2 = Rules.DailyCalendar(9, 25, 10, 7)
	check("calendar: second week", wk2[1].day == 8 and wk2[2].state == "today" and wk2[1].coins == 85)
	check("calendar: no streak yet", Rules.DailyCalendar(0, 25, 10, 7)[1].state == "today")
end

do
	check("current: swimmer in the river", Rules.InCurrent(22, 50, 2, 5, 20, 0, 10, 100))
	check("current: dry feet", not Rules.InCurrent(22, 50, 8, 5, 20, 0, 10, 100))
	check("current: beside the river", not Rules.InCurrent(35, 50, 2, 5, 20, 0, 10, 100))
	check("current: past the end", not Rules.InCurrent(22, 120, 2, 5, 20, 0, 10, 100))
end

do
	local base = { { Time = 10, Level = 5 }, { Time = 30, Level = 15 } }
	check("forecast: calm at start", Rules.Forecast(0, base, 5, 6) == nil)
	check("forecast: warning window", Rules.Forecast(6, base, 5, 6) == 5)
	check("forecast: while rising", Rules.Forecast(15, base, 5, 6) == 5)
	check("forecast: calm after the rise", Rules.Forecast(17, base, 5, 6) == nil)
	check("forecast: second stage", Rules.Forecast(26, base, 5, 6) == 15)
	check("forecast: calm at the end", Rules.Forecast(99, base, 5, 6) == nil)
	local flash = Rules.RoundStages(base, false, 0.6, 10, 0.5)
	check("round stages: flood scale wins", flash[1].Time == 5 and flash[1].Level == 5)
	local cyc = Rules.RoundStages(base, true, 0.6, 10, nil)
	check("round stages: cyclone", cyc[2].Time == 18 and cyc[2].Level == 25)
	local plain = Rules.RoundStages(base, false, 0.6, 10, nil)
	check("round stages: plain", plain[2].Time == 30 and plain[2].Level == 15)
end

do
	check("stat: plain number", Rules.StatText("PowerUps", { PowerUps = 42 }) == "42")
	check("stat: thousands", Rules.StatText("CoinsEarned", { CoinsEarned = 1234567 }) == "1,234,567")
	check("stat: exactly 3 digits", Rules.StatText("CoinsEarned", { CoinsEarned = 100 }) == "100")
	check("stat: missing is 0", Rules.StatText("Drops", {}) == "0")
	check("stat: rate", Rules.StatText("Rate", { Rounds = 3, Survived = 2 }) == "67%")
	check("stat: rate with no rounds", Rules.StatText("Rate", {}) == "-")
end

do
	local segs = Rules.ArcSegments(10, 4)
	check("arc: segment count", #segs == 4)
	local first, last = segs[1], segs[4]
	check("arc: starts on the right", first.x > 0 and first.y > 0)
	check("arc: ends on the left", last.x < 0 and math.abs(last.y - first.y) < 1e-9)
	local r = math.sqrt(first.x ^ 2 + first.y ^ 2)
	check("arc: centres just inside the radius", r < 10 and r > 9)
	local total = 0
	for _, seg in Rules.ArcSegments(10, 16) do
		total += seg.length
	end
	check("arc: total length near half the circumference", math.abs(total - math.pi * 10) < 0.6)
	check("arc: top piece is flat", math.abs(math.sin(Rules.ArcSegments(10, 3)[2].angle)) < 1e-9)
end

do
	local list = {
		A = { Name = "A", Text = "", Stat = "Survived", Goal = 1, Coins = 1 },
		B = { Name = "B", Text = "", Stat = "Survived", Goal = 10, Coins = 1 },
		C = { Name = "C", Text = "", Stat = "Wins", Goal = 2, Coins = 1 },
	}
	local got = Rules.NewAchievements({ Survived = 3, Wins = 2 }, { "A", "B", "C" }, list, { C = true })
	check("achievements: only new ones", #got == 1 and got[1] == "A")
	check("achievements: none without stats", #Rules.NewAchievements({}, { "A", "B", "C" }, list, {}) == 0)
	check("achievement progress", Rules.AchievementProgress({ Survived = 5 }, 10, "Survived") == 0.5
		and Rules.AchievementProgress({ Survived = 50 }, 10, "Survived") == 1
		and Rules.AchievementProgress({}, 10, "Survived") == 0)
end

do
	-- B61-1 seasons
	local t = 1700000000
	local id = Rules.SeasonId(t, 4)
	check("season id is 4 weeks of week ids", id == math.floor(Rules.WeekId(t) / 4))
	local ends = Rules.SeasonEnds(t, 4)
	check("season ends after now, next season starts there", ends > t and Rules.SeasonId(ends, 4) == id + 1 and Rules.SeasonId(ends - 1, 4) == id)
	local r0, p0 = Rules.SeasonTier(0, 100, 20)
	local r1, p1 = Rules.SeasonTier(250, 100, 20)
	local r2, p2 = Rules.SeasonTier(99999, 100, 20)
	check("season tiers", r0 == 0 and p0 == 0 and r1 == 2 and math.abs(p1 - 0.5) < 1e-9 and r2 == 20 and p2 == 1)
end

do -- B67-1 deal of the day
	check("deal rotates", Rules.DealOf(0, { "a", "b", "c" }) == "a" and Rules.DealOf(1, { "a", "b", "c" }) == "b" and Rules.DealOf(9, {}) == nil)
	check("deal price", Rules.SalePrice(400, 0.25) == 300 and Rules.SalePrice(150, 0.25) == 115 and Rules.SalePrice(4, 0.9) == 5)
end

do -- B64-1 buddies
	local seq, k = { 0.1, 0.7, 0.3, 0.9, 0.5 }, 0
	local function roll()
		k += 1
		return seq[(k - 1) % #seq + 1]
	end
	local p = Rules.PairUp({ 1, 2, 3, 4, 5, 6 }, roll)
	local n, ok = 0, true
	for a, b in p do
		n += 1
		ok = ok and p[b] == a and a ~= b
	end
	check("buddies: everyone paired both ways", n == 6 and ok)
	local odd = Rules.PairUp({ 1, 2, 3 }, roll)
	local m = 0
	for _ in odd do
		m += 1
	end
	check("buddies: odd count leaves one out", m == 2)
	check("buddies: input unchanged", #({ 1, 2 }) == 2 and next(Rules.PairUp({ 7 }, roll)) == nil)
	check("buddies: roll of 0.999 stays in range", Rules.PairUp({ 1, 2 }, function() return 0.9999 end)[1] == 2)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("tests failed")
end
