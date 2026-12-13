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

return Rules
