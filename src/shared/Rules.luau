--!strict
-- Barish Bash! pure rules (no Roblox APIs), unit-tested in tests/run.luau.

local Rules = {}

export type Stage = { Time: number, Level: number }
export type Phase = "Lobby" | "Round" | "Results"

-- Water level `t` seconds into the round, and how many stages have finished rising.
-- Each stage rises smoothly from the previous level over `riseSeconds`, starting at its Time.
function Rules.WaterLevel(t: number, startLevel: number, stages: { Stage }, riseSeconds: number): (number, number)
	local level = startLevel
	local done = 0
	for _, stage in stages do
		if t < stage.Time then
			break
		end
		local f = math.clamp((t - stage.Time) / riseSeconds, 0, 1)
		f = f * f * (3 - 2 * f) -- smoothstep
		level = level + (stage.Level - level) * f
		if f >= 1 then
			done += 1
		end
	end
	return level, done
end

-- The next stage (index) that has not started rising yet at time t, or nil.
function Rules.NextStage(t: number, stages: { Stage }): number?
	for i, stage in stages do
		if t < stage.Time then
			return i
		end
	end
	return nil
end

-- Stages for a round. Cyclone rounds come sooner and go higher.
function Rules.PlanStages(stages: { Stage }, cyclone: boolean, timeScale: number, extraLevel: number): { Stage }
	local out = {}
	for _, s in stages do
		table.insert(out, {
			Time = if cyclone then s.Time * timeScale else s.Time,
			Level = if cyclone then s.Level + extraLevel else s.Level,
		})
	end
	return out
end

-- Damage per second for a player whose feet and head are at these heights.
function Rules.FloodDamage(feetY: number, headY: number, waterLevel: number, dps: number, deepDps: number): number
	if headY < waterLevel then
		return deepDps
	elseif feetY < waterLevel then
		return dps
	end
	return 0
end

-- Should the round end now?
function Rules.RoundOver(elapsed: number, roundSeconds: number, alive: number, startedWith: number, endWhenOneLeft: boolean): boolean
	if elapsed >= roundSeconds or alive == 0 then
		return true
	end
	return endWhenOneLeft and startedWith >= 2 and alive <= 1
end

export type RewardSettings = {
	PerStageSurvived: number,
	Survived: number,
	LastStanding: number,
	Participation: number,
	CycloneMultiplier: number,
}

-- Coins for one player at the end of a round.
function Rules.Reward(r: RewardSettings, stagesSurvived: number, survived: boolean, lastStanding: boolean, cyclone: boolean): number
	local coins = r.Participation + r.PerStageSurvived * stagesSurvived
	if survived then
		coins += r.Survived
	end
	if lastStanding then
		coins += r.LastStanding
	end
	if cyclone then
		coins *= r.CycloneMultiplier
	end
	return coins
end

-- Weighted pick with roll in [0, 1).
function Rules.WeightedPick(weights: { [string]: number }, order: { string }, roll: number): string
	local total = 0
	for _, k in order do
		total += math.max(0, weights[k] or 0)
	end
	local target = roll * total
	for _, k in order do
		target -= math.max(0, weights[k] or 0)
		if target < 0 then
			return k
		end
	end
	return order[#order]
end

-- Points on a circle that are inside a strike radius (for lightning tests).
function Rules.InRadius(dx: number, dz: number, radius: number): boolean
	return dx * dx + dz * dz <= radius * radius
end

-- Daily login bonus (B11-1). Days are UTC day numbers. Returns the new streak and the coins to pay
-- (0 if already paid today). Missing a day resets the streak to 1.
function Rules.DailyBonus(lastDay: number, today: number, streak: number, base: number, perDay: number, maxDays: number): (number, number)
	if lastDay == today then
		return streak, 0
	end
	local newStreak = if lastDay == today - 1 then streak + 1 else 1
	return newStreak, base + perDay * (math.min(newStreak, maxDays) - 1)
end

-- B42-1 the 7 tiles of the streak calendar: the week of days the streak is in (days 1-7, 8-14, ...), each with
-- its coins and whether it is collected, today, or still to come.
export type CalendarTile = { day: number, coins: number, state: string }
function Rules.DailyCalendar(streak: number, base: number, perDay: number, maxDays: number): { CalendarTile }
	local s = math.max(1, streak)
	local first = math.floor((s - 1) / 7) * 7 + 1
	local tiles: { CalendarTile } = {}
	for day = first, first + 6 do
		table.insert(tiles, {
			day = day,
			coins = base + perDay * (math.min(day, maxDays) - 1),
			state = if day < s then "done" elseif day == s then "today" else "next",
		})
	end
	return tiles
end

function Rules.UtcDay(unixTime: number): number
	return math.floor(unixTime / 86400)
end

-- Weeks start Monday 00:00 UTC (1970-01-05 was the first Monday after the epoch).
function Rules.WeekId(unixTime: number): number
	return math.floor((unixTime - 4 * 86400) / (7 * 86400))
end

function Rules.WeekEnds(unixTime: number): number
	return (Rules.WeekId(unixTime) + 1) * 7 * 86400 + 4 * 86400
end

-- Levels (B11-2): XP to go from `level` to the next.
function Rules.XPToNext(level: number, base: number, perLevel: number): number
	return base + perLevel * (level - 1)
end

-- Add XP; returns the new level and leftover XP.
function Rules.AddXP(level: number, xp: number, gained: number, base: number, perLevel: number, maxLevel: number): (number, number)
	xp += gained
	while level < maxLevel and xp >= Rules.XPToNext(level, base, perLevel) do
		xp -= Rules.XPToNext(level, base, perLevel)
		level += 1
	end
	if level >= maxLevel then
		xp = 0
	end
	return level, xp
end

-- XP for one round.
function Rules.RoundXP(perRound: number, perStage: number, survivedBonus: number, stages: number, survived: boolean): number
	return perRound + perStage * stages + (if survived then survivedBonus else 0)
end

-- B13-1: the map with the most votes; ties (and no votes at all) are broken by roll in [0, 1).
function Rules.TallyVotes(votes: { [any]: string }, options: { string }, roll: number): string
	local counts: { [string]: number } = {}
	for _, choice in votes do
		counts[choice] = (counts[choice] or 0) + 1
	end
	local best, top = 0, {}
	for _, name in options do
		local c = counts[name] or 0
		if c > best then
			best, top = c, { name }
		elseif c == best then
			table.insert(top, name)
		end
	end
	return top[math.clamp(math.floor(roll * #top) + 1, 1, #top)]
end

-- B14-1: which quests (indexes into a pool) a player gets on a UTC day. Same day + user = same quests.
function Rules.PickQuests(day: number, userId: number, poolSize: number, count: number): { number }
	local state = (day * 7919 + (userId % 1000003) * 104729) % 2147483647
	local bag = {}
	for i = 1, poolSize do
		bag[i] = i
	end
	local picked = {}
	for _ = 1, math.min(count, poolSize) do
		state = (state * 48271) % 2147483647
		local j = state % #bag + 1
		table.insert(picked, bag[j])
		table.remove(bag, j)
	end
	return picked
end

-- B13-2: up to `count` vote options from `pool`, leaving out `exclude` (the map just played) when the pool
-- is big enough. `roll` returns numbers in [0, 1). Order follows the pool so buttons stay predictable.
function Rules.VoteOptions(pool: { string }, count: number, exclude: string?, roll: () -> number): { string }
	local bag = {}
	for _, name in pool do
		if name ~= exclude or #pool <= count then
			table.insert(bag, name)
		end
	end
	local chosen: { [string]: boolean } = {}
	for _ = 1, math.min(count, #bag) do
		local i = math.clamp(math.floor(roll() * #bag) + 1, 1, #bag)
		chosen[bag[i]] = true
		table.remove(bag, i)
	end
	local list = {}
	for _, name in pool do
		if chosen[name] then
			table.insert(list, name)
		end
	end
	return list
end

-- ISO weekday of a UTC time: 1 = Monday ... 7 = Sunday (1970-01-01 was a Thursday).
function Rules.Weekday(unixTime: number): number
	return (math.floor(unixTime / 86400) + 3) % 7 + 1
end

-- B22-1: the coin multiplier at a UTC time (1 outside the listed days).
function Rules.WeekendMultiplier(unixTime: number, days: { number }, multiplier: number): number
	return if table.find(days, Rules.Weekday(unixTime)) then multiplier else 1
end

-- B29-1: index of the highest title level that is <= level (levels sorted ascending).
function Rules.TitleIndex(levels: { number }, level: number): number
	local best = 1
	for i, need in levels do
		if level >= need then
			best = i
		end
	end
	return best
end

-- B33-1 a half circle (0..pi) of the given radius split into n straight pieces: each piece's centre (x, y),
-- length, and the angle to roll a part about Z so its X axis lies along the arc.
export type ArcSegment = { x: number, y: number, length: number, angle: number }
function Rules.ArcSegments(radius: number, n: number): { ArcSegment }
	local list: { ArcSegment } = {}
	local step = math.pi / n
	local inner = radius * math.cos(step / 2) -- chord midpoints sit just inside the circle
	for k = 0, n - 1 do
		local mid = (k + 0.5) * step
		table.insert(list, {
			x = inner * math.cos(mid),
			y = inner * math.sin(mid),
			length = 2 * radius * math.sin(step / 2),
			angle = mid + math.pi / 2,
		})
	end
	return list
end

-- B34-1 the text for one Stats panel row. stats is the decoded Stats attribute; "Rate" is survived / rounds.
-- B57-1: achievements reached by these stats and not yet claimed, in Order.
function Rules.NewAchievements(
	stats: { [string]: number },
	order: { string },
	list: { [string]: { Name: string, Text: string, Stat: string, Goal: number, Coins: number } },
	claimed: { [string]: boolean }
): { string }
	local out = {}
	for _, id in order do
		local def = list[id]
		if def and not claimed[id] and (stats[def.Stat] or 0) >= def.Goal then
			table.insert(out, id)
		end
	end
	return out
end

function Rules.AchievementProgress(stats: { [string]: number }, goal: number, stat: string): number
	if goal <= 0 then
		return 1
	end
	return math.clamp((stats[stat] or 0) / goal, 0, 1)
end

-- B61-1 seasons: blocks of `weeks` weeks counted from the first Monday after the epoch.
function Rules.SeasonId(unixTime: number, weeks: number): number
	return math.floor(Rules.WeekId(unixTime) / weeks)
end

function Rules.SeasonEnds(unixTime: number, weeks: number): number
	return ((Rules.SeasonId(unixTime, weeks) + 1) * weeks) * 7 * 86400 + 4 * 86400
end

-- Tiers reached with this much pass XP (capped), and progress 0..1 toward the next one.
function Rules.SeasonTier(xp: number, tierXP: number, tiers: number): (number, number)
	local reached = math.min(tiers, math.floor(math.max(0, xp) / tierXP))
	if reached >= tiers then
		return tiers, 1
	end
	return reached, (math.max(0, xp) - reached * tierXP) / tierXP
end

function Rules.StatText(key: string, stats: { [string]: number }): string
	if key == "Rate" then
		local rounds = stats.Rounds or 0
		if rounds <= 0 then
			return "-"
		end
		return math.floor((stats.Survived or 0) / rounds * 100 + 0.5) .. "%"
	end
	local n = math.floor(stats[key] or 0)
	local text = tostring(n)
	local formatted = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if formatted:sub(1, 1) == "," then
		formatted = formatted:sub(2)
	end
	return formatted
end

-- The stages one round really uses: a modifier with a flood time scale (B35-1 Flash Flood) wins, else a
-- cyclone's scale and extra height, else the base stages. Server and HUD both call this so they agree.
function Rules.RoundStages(
	base: { Stage },
	cyclone: boolean,
	cycloneScale: number,
	cycloneExtra: number,
	floodScale: number?
): { Stage }
	if floodScale then
		return Rules.PlanStages(base, true, floodScale, 0)
	end
	return Rules.PlanStages(base, cyclone, cycloneScale, cycloneExtra)
end

-- B37-1 forecast: the level the water is heading to, from WarningSeconds before a rise until it finishes;
-- nil while the water is calm.
function Rules.Forecast(elapsed: number, stages: { Stage }, warningSeconds: number, riseSeconds: number): number?
	for _, s in stages do
		if elapsed >= s.Time - warningSeconds and elapsed < s.Time + riseSeconds then
			return s.Level
		end
	end
	return nil
end

-- B39-1 river current: whether a swimmer at (x, z) with feet at feetY is carried by a river strip centred on
-- (cx, cz) with half sizes halfX/halfZ: feet in the water and inside the strip.
function Rules.InCurrent(
	x: number,
	z: number,
	feetY: number,
	waterLevel: number,
	cx: number,
	cz: number,
	halfX: number,
	halfZ: number
): boolean
	return feetY < waterLevel and math.abs(x - cx) <= halfX and math.abs(z - cz) <= halfZ
end

-- B43-1 dry streak: rounds survived in a row this session. The first is just a survival; each one after adds
-- perRound coins, up to maxBonus.
function Rules.StreakBonus(streak: number, perRound: number, maxBonus: number): number
	if streak <= 1 then
		return 0
	end
	return math.min(maxBonus, perRound * (streak - 1))
end

-- B44-1 mist density at height y: lowDensity at or below lowY, highDensity at or above highY, linear between.
function Rules.MistDensity(y: number, lowY: number, highY: number, lowDensity: number, highDensity: number): number
	local t = math.clamp((y - lowY) / (highY - lowY), 0, 1)
	return lowDensity + (highDensity - lowDensity) * t
end

-- B47-1 lightning rods: the index of the closest rod within radius (XZ) of a strike at (x, z), or nil.
-- rods is a flat list { x1, z1, x2, z2, ... } so it stays plain numbers.
function Rules.NearestRod(x: number, z: number, rods: { number }, radius: number): number?
	local best, bestD = nil, radius * radius
	for i = 1, #rods - 1, 2 do
		local dx, dz = rods[i] - x, rods[i + 1] - z
		local d = dx * dx + dz * dz
		if d <= bestD then
			best, bestD = (i + 1) // 2, d
		end
	end
	return best
end

-- B49-1 whirlpool pull on a swimmer at offset (dx, dz) from the centre: inward (stronger near the middle) plus a
-- sideways swirl. Returns the velocity (vx, vz); zero outside the radius or right at the centre.
-- B67-1 deal of the day: one "Kind:Id" key from the sellable list per UTC day (steps by 7 so neighbouring
-- days differ), and its sale price rounded to 5 coins.
function Rules.DealOf(day: number, keys: { string }): string?
	if #keys == 0 then
		return nil
	end
	return keys[(day * 7) % #keys + 1]
end

function Rules.SalePrice(price: number, discount: number): number
	return math.max(5, math.floor(price * (1 - discount) / 5 + 0.5) * 5)
end

-- B64-1 buddy rounds: shuffle the user ids and pair them two by two. With an odd count one player
-- has no buddy. Returns userId -> buddy userId (both directions). roll() gives a number in [0, 1).
function Rules.PairUp(ids: { number }, roll: () -> number): { [number]: number }
	local list = table.clone(ids)
	for i = #list, 2, -1 do
		local j = math.min(i, math.floor(roll() * i) + 1)
		list[i], list[j] = list[j], list[i]
	end
	local pairs: { [number]: number } = {}
	for i = 1, #list - 1, 2 do
		pairs[list[i]] = list[i + 1]
		pairs[list[i + 1]] = list[i]
	end
	return pairs
end

function Rules.WhirlPull(dx: number, dz: number, radius: number, strength: number): (number, number)
	local d = math.sqrt(dx * dx + dz * dz)
	if d > radius or d < 0.5 then
		return 0, 0
	end
	local inward = strength * (0.4 + 0.6 * (1 - d / radius))
	local swirl = strength * 0.5
	local ux, uz = dx / d, dz / d
	return -ux * inward - uz * swirl, -uz * inward + ux * swirl
end

return Rules
