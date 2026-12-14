--!strict
-- B4 weather hazards during a round: lightning (warning circle, then a strike), hail (falling ice that hurts),
-- live wires on roofs (B60-1) and gusts (everyone is pushed one way; each client pushes its own character).
-- Clients get ("Hazard", name, ...) on RoundEvents for banners and sounds.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Rules"))
local PowerUpService = require(script.Parent:WaitForChild("PowerUpService"))

local H = Config.Hazards

local HazardService = {}

export type Round = {
	active: () -> boolean,
	alive: () -> { Player },
	waterLevel: () -> number,
}

local rng = Random.new()
local events: RemoteEvent? = nil
local folder: Folder? = nil

local function fire(...: any)
	if events then
		events:FireAllClients(...)
	end
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

-- The surface under a point (roofs, crates, ground), ignoring players and hazard parts.
local function surfaceBelow(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local include = {}
	for _, name in { "Town", Config.Maps.ArenaName } do
		local model = workspace:FindFirstChild(name)
		if model then
			table.insert(include, model)
		end
	end
	params.FilterDescendantsInstances = include
	local hit = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -400, 0), params)
	return if hit then hit.Position.Y else 0
end

local function neon(name: string, size: Vector3, cf: CFrame, color: Color3, transparency: number, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency
	p.Size = size
	p.CFrame = cf
	if shape then
		p.Shape = shape
	end
	p.Parent = folder
	return p
end

--------------------------------------------------------------------------------
-- Lightning (B4-1)
--------------------------------------------------------------------------------

local function lightning(round: Round)
	local L = H.Lightning
	local targets = {}
	local onRod: { [number]: boolean } = {} -- B47-1 strikes caught by a lightning rod
	local rodParts: { BasePart } = {}
	local rodXZ: { number } = {}
	for _, rod in CollectionService:GetTagged("LightningRod") do
		if rod:IsA("BasePart") and rod:IsDescendantOf(workspace) then
			table.insert(rodParts, rod)
			table.insert(rodXZ, rod.Position.X)
			table.insert(rodXZ, rod.Position.Z)
		end
	end
	local alive = round.alive()
	for _ = 1, L.Strikes do
		local victim = if #alive > 0 then alive[rng:NextInteger(1, #alive)] else nil
		local root = victim and rootOf(victim)
		local x, z
		if root then
			-- Near a player, never exactly on them, so there is time and room to dodge.
			x = root.Position.X + rng:NextNumber(-6, 6)
			z = root.Position.Z + rng:NextNumber(-6, 6)
		else
			x, z = rng:NextNumber(-90, 90), rng:NextNumber(-90, 90)
		end
		local rodIndex = Rules.NearestRod(x, z, rodXZ, Config.Rods.Radius)
		if rodIndex then
			local rod = rodParts[rodIndex]
			table.insert(targets, rod.Position + Vector3.new(0, rod.Size.Y / 2, 0))
			onRod[#targets] = true
		else
			table.insert(targets, Vector3.new(x, math.max(surfaceBelow(x, z), round.waterLevel()), z))
		end
	end
	fire("Hazard", "Lightning")
	local rings = {}
	for i, t in targets do
		if onRod[i] then -- the rod takes it: a crackle on the rod instead of a warning ring
			local glow = neon("RodGlow", Vector3.new(1.4, 1.4, 1.4), CFrame.new(t), Color3.fromRGB(150, 200, 255), 0.3, Enum.PartType.Ball)
			table.insert(rings, glow)
			continue
		end
		local ring = neon("StrikeWarning", Vector3.new(0.3, L.Radius * 2, L.Radius * 2),
			CFrame.new(t + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 60, 60), 0.5, Enum.PartType.Cylinder)
		table.insert(rings, ring)
	end
	task.wait(L.WarnSeconds)
	for i, t in targets do
		rings[i]:Destroy()
		if not round.active() then
			continue
		end
		local bolt = neon("Bolt", Vector3.new(1.2, 200, 1.2), CFrame.new(t + Vector3.new(0, 100, 0)), Color3.fromRGB(220, 230, 255), 0)
		local light = Instance.new("PointLight")
		light.Range = 60
		light.Brightness = 8
		light.Color = Color3.fromRGB(200, 210, 255)
		light.Parent = bolt
		Debris:AddItem(bolt, 0.35)
		fire("Strike", t)
		if onRod[i] then
			local sparks = Instance.new("Sparkles")
			sparks.SparkleColor = Color3.fromRGB(180, 210, 255)
			sparks.Parent = bolt
			task.wait(0.15)
			continue -- grounded by the rod: nobody is hurt
		end
		for _, player in round.alive() do
			local root = rootOf(player)
			local humanoid = humanoidOf(player)
			if root and humanoid then
				local d = root.Position - t
				if Rules.InRadius(d.X, d.Z, L.Radius) and math.abs(d.Y) < 14 then
					PowerUpService.HazardDamage(player, humanoid, L.Damage, "Lightning")
				end
			end
		end
		task.wait(0.15)
	end
end

--------------------------------------------------------------------------------
-- Hail (B4-2)
--------------------------------------------------------------------------------

local function hail(round: Round)
	local A = H.Hail
	fire("Hazard", "Hail")
	local interval = A.Seconds / A.Stones
	for _ = 1, A.Stones do
		if not round.active() then
			return
		end
		local alive = round.alive()
		local victim = if #alive > 0 and rng:NextNumber() < 0.7 then alive[rng:NextInteger(1, #alive)] else nil
		local root = victim and rootOf(victim)
		local x = if root then root.Position.X + rng:NextNumber(-10, 10) else rng:NextNumber(-100, 100)
		local z = if root then root.Position.Z + rng:NextNumber(-10, 10) else rng:NextNumber(-100, 100)
		local stone = Instance.new("Part")
		stone.Name = "Hailstone"
		stone.Shape = Enum.PartType.Ball
		stone.Size = Vector3.new(A.Size, A.Size, A.Size)
		stone.Material = Enum.Material.Ice
		stone.Color = Color3.fromRGB(220, 240, 255)
		stone.CanQuery = false
		stone.Position = Vector3.new(x, (if root then root.Position.Y else 60) + 70, z)
		stone.AssemblyLinearVelocity = Vector3.new(0, -60, 0)
		stone.Parent = folder
		stone:SetNetworkOwner(nil)
		local hit: { [Humanoid]: boolean } = {}
		stone.Touched:Connect(function(other: BasePart)
			local model = other:FindFirstAncestorOfClass("Model")
			local humanoid = model and model:FindFirstChildOfClass("Humanoid")
			local victim = model and Players:GetPlayerFromCharacter(model)
			if humanoid and victim and not hit[humanoid] and stone.AssemblyLinearVelocity.Magnitude > 20 then
				hit[humanoid] = true
				PowerUpService.HazardDamage(victim, humanoid, A.Damage, "Hail")
			end
		end)
		Debris:AddItem(stone, 5)
		task.wait(interval)
	end
end

--------------------------------------------------------------------------------
-- Gust (B4-2)
--------------------------------------------------------------------------------

local function gust(_round: Round)
	local G = H.Gust
	local angle = rng:NextNumber(0, math.pi * 2)
	local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local mod = Config.Modifiers.Kinds[ReplicatedStorage:GetAttribute("Modifier") :: any]
	fire("Hazard", "Gust", direction, G.Seconds, G.Speed * (if mod then mod.GustScale else 1))
	task.wait(G.Seconds)
end

-- B41-1 storm spirits: a gust sent by players who are out (SpiritService), a little weaker than a natural one.
function HazardService.SpiritGust(scale: number)
	local G = H.Gust
	local angle = rng:NextNumber(0, math.pi * 2)
	local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
	fire("Hazard", "Gust", direction, G.Seconds, G.Speed * scale)
end

--------------------------------------------------------------------------------
-- Signboard (B31-1): a sign torn off by the wind sweeps across the roofs at a player's height. A red line on
-- its path warns first. Damage uses a box query each step (reliable for a part moved by script).
--------------------------------------------------------------------------------

local function signboard(round: Round)
	local B = H.Signboard
	local alive = round.alive()
	if #alive == 0 then
		return
	end
	local victim = alive[rng:NextInteger(1, #alive)]
	local root = rootOf(victim)
	if not root then
		return
	end
	local alongX = rng:NextNumber() < 0.5
	local sign = if rng:NextNumber() < 0.5 then 1 else -1
	local dir = if alongX then Vector3.new(sign, 0, 0) else Vector3.new(0, 0, sign)
	local through = root.Position
	local from = through - dir * B.Distance
	local to = through + dir * B.Distance
	fire("Hazard", "Signboard")

	-- warning line along the path
	local line = Instance.new("Part")
	line.Name = "SignWarning"
	line.Anchored = true
	line.CanCollide = false
	line.CanQuery = false
	line.CanTouch = false
	line.Material = Enum.Material.Neon
	line.Color = Color3.fromRGB(255, 60, 50)
	line.Transparency = 0.4
	line.Size = if alongX then Vector3.new(B.Distance * 2, 0.3, 1) else Vector3.new(1, 0.3, B.Distance * 2)
	line.CFrame = CFrame.new(through.X, through.Y - 2.6, through.Z)
	line.Parent = folder
	task.wait(B.WarnSeconds)
	line:Destroy()
	if not round.active() then
		return
	end

	local board = Instance.new("Part")
	board.Name = "Signboard"
	board.Anchored = true
	board.CanCollide = false
	board.CanQuery = false
	board.Material = Enum.Material.Wood
	board.Color = Color3.fromRGB(230, 70, 60)
	board.Size = Vector3.new(1, B.Height, B.Width)
	local face = CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, math.rad(90), 0) -- the flat side faces the way it flies
	local label = Instance.new("SurfaceGui")
	label.Face = Enum.NormalId.Right
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Text = "CHAI"
	text.Parent = label
	label.Parent = board
	board.Parent = folder

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if folder then { folder } else {}
	local hit: { [Humanoid]: boolean } = {}
	local started = os.clock()
	while round.active() do
		local t = (os.clock() - started) / B.Seconds
		if t >= 1 then
			break
		end
		local pos = from:Lerp(to, t)
		board.CFrame = CFrame.new(pos) * face * CFrame.Angles(t * 12, 0, 0) -- tumbling
		for _, p in workspace:GetPartBoundsInBox(CFrame.new(pos), Vector3.new(B.Width, B.Height, B.Width), params) do
			local model = p:FindFirstAncestorOfClass("Model")
			local humanoid = model and model:FindFirstChildOfClass("Humanoid")
			local player = model and Players:GetPlayerFromCharacter(model)
			if humanoid and player and not hit[humanoid] then
				hit[humanoid] = true
				PowerUpService.HazardDamage(player, humanoid, B.Damage, "Signboard")
			end
		end
		task.wait()
	end
	board:Destroy()
end

--------------------------------------------------------------------------------
-- Whirlpool (B49-1): a swirl in the flooded streets. Clients drag their own swimmer in (Current.client); the
-- server hurts swimmers in the inner ring. Only where the water is at least MinDepth deep.
--------------------------------------------------------------------------------

local function whirlpool(round: Round)
	local W = H.Whirlpool
	local level = round.waterLevel()
	local spot: Vector3? = nil
	for _ = 1, 30 do
		local x, z = rng:NextNumber(-100, 100), rng:NextNumber(-100, 100)
		if surfaceBelow(x, z) < level - W.MinDepth then
			spot = Vector3.new(x, 0, z)
			break
		end
	end
	if not spot then
		gust(round) -- no water deep enough yet
		return
	end
	local center = spot :: Vector3
	local outer = neon("Whirlpool", Vector3.new(0.3, W.Radius * 2, W.Radius * 2), CFrame.new(), Color3.fromRGB(60, 110, 160), 0.55, Enum.PartType.Cylinder)
	outer.Material = Enum.Material.Glass
	local inner = neon("WhirlpoolEye", Vector3.new(0.35, W.InnerRadius * 2, W.InnerRadius * 2), CFrame.new(), Color3.fromRGB(15, 30, 55), 0.25, Enum.PartType.Cylinder)
	local swirl = Instance.new("ParticleEmitter")
	swirl.Color = ColorSequence.new(Color3.fromRGB(220, 235, 255))
	swirl.Size = NumberSequence.new(0.8, 0)
	swirl.Lifetime = NumberRange.new(0.8, 1.2)
	swirl.Rate = 60
	swirl.Speed = NumberRange.new(4, 8)
	swirl.SpreadAngle = Vector2.new(180, 0)
	swirl.RotSpeed = NumberRange.new(200, 360)
	swirl.Parent = outer
	fire("Hazard", "Whirlpool", center, W.Radius, W.Seconds, W.Pull)
	local started = os.clock()
	local angle = 0
	while round.active() and os.clock() - started < W.Seconds do
		local y = round.waterLevel() + 0.1
		angle += 0.6
		local spin = CFrame.Angles(0, angle, 0) * CFrame.Angles(0, 0, math.rad(90))
		outer.CFrame = CFrame.new(center.X, y, center.Z) * spin
		inner.CFrame = CFrame.new(center.X, y + 0.05, center.Z) * spin
		for _, player in round.alive() do
			local root = rootOf(player)
			local humanoid = humanoidOf(player)
			if root and humanoid and player:GetAttribute("Boat") ~= true then
				local feet = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
				local d = root.Position - center
				if feet < y and Rules.InRadius(d.X, d.Z, W.InnerRadius) then
					PowerUpService.MarkHit(player, "Whirlpool")
					humanoid:TakeDamage(W.Damage * 0.2)
				end
			end
		end
		task.wait(0.2)
	end
	outer:Destroy()
	inner:Destroy()
end

--------------------------------------------------------------------------------
-- Live wire (B60-1): a roof someone stands on sparks (warning), then hurts anyone on it for a few seconds.
--------------------------------------------------------------------------------

local function onRoof(root: BasePart, roof: BasePart, reach: number): boolean
	local rel = roof.CFrame:PointToObjectSpace(root.Position)
	local top = roof.Size.Y / 2
	return math.abs(rel.X) <= roof.Size.X / 2 and math.abs(rel.Z) <= roof.Size.Z / 2 and rel.Y >= top - 0.5 and rel.Y <= top + reach
end

local function liveWire(round: Round)
	local W = H.LiveWire
	local level = round.waterLevel()
	local dry: { BasePart } = {}
	for _, roof in CollectionService:GetTagged("Roof") do
		if roof:IsA("BasePart") and roof:IsDescendantOf(workspace) and roof.Position.Y + roof.Size.Y / 2 > level + 2 then
			table.insert(dry, roof)
		end
	end
	if #dry < W.MinOtherDry + 1 then
		return -- not enough places to jump to
	end
	-- roofs with someone on them
	local occupied: { BasePart } = {}
	for _, roof in dry do
		for _, player in round.alive() do
			local root = rootOf(player)
			if root and onRoof(root, roof, W.Reach) then
				table.insert(occupied, roof)
				break
			end
		end
	end
	if #occupied == 0 then
		return
	end
	local roof = occupied[rng:NextInteger(1, #occupied)]
	fire("Hazard", "LiveWire", roof.Position)

	local top = roof.Position + Vector3.new(0, roof.Size.Y / 2 + 0.06, 0)
	local glow = neon("LiveRoof", Vector3.new(roof.Size.X, 0.1, roof.Size.Z), CFrame.new(top) * roof.CFrame.Rotation, Color3.fromRGB(120, 200, 255), 0.75)
	-- the wire: a dark cable dropping from above onto the roof corner
	local corner = top + Vector3.new(roof.Size.X / 2 - 1, 0, roof.Size.Z / 2 - 1)
	local cable = neon("LiveCable", Vector3.new(0.3, 30, 0.3), CFrame.new(corner + Vector3.new(0, 15, 0)), Color3.fromRGB(30, 30, 35), 0)
	cable.Material = Enum.Material.SmoothPlastic
	local attachment = Instance.new("Attachment")
	attachment.Parent = glow
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromRGB(180, 230, 255))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.4, 0)
	sparks.Lifetime = NumberRange.new(0.2, 0.5)
	sparks.Speed = NumberRange.new(6, 14)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Rate = 25
	sparks.Shape = Enum.ParticleEmitterShape.Box
	sparks.Parent = glow

	-- warning: flicker
	local warnEnds = os.clock() + W.WarnSeconds
	while round.active() and os.clock() < warnEnds do
		glow.Transparency = if glow.Transparency > 0.6 then 0.45 else 0.8
		task.wait(0.25)
	end
	if not round.active() then
		glow:Destroy()
		cable:Destroy()
		return
	end
	-- live
	sparks.Rate = 120
	glow.Transparency = 0.3
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(150, 210, 255)
	light.Range = 18
	light.Brightness = 3
	light.Parent = glow
	local ends = os.clock() + W.Seconds
	while round.active() and os.clock() < ends do
		for _, player in round.alive() do
			local root = rootOf(player)
			local humanoid = humanoidOf(player)
			if root and humanoid and humanoid.Health > 0 and onRoof(root, roof, W.Reach) then
				PowerUpService.HazardDamage(player, humanoid, W.DamagePerSecond * W.TickSeconds, "LiveWire")
			end
		end
		glow.Transparency = 0.2 + rng:NextNumber() * 0.3
		task.wait(W.TickSeconds)
	end
	glow:Destroy()
	cable:Destroy()
end

--------------------------------------------------------------------------------
-- Monkey raid (B69-1): a langur sits on the edge of an occupied roof, then bounds across it. Anyone it passes
-- is shoved (their client applies it, like a gust) and loses their timed power-up.
--------------------------------------------------------------------------------

local function monkey(round: Round)
	local M = H.Monkey
	local level = round.waterLevel()
	local occupied: { BasePart } = {}
	for _, roof in CollectionService:GetTagged("Roof") do
		if roof:IsA("BasePart") and roof:IsDescendantOf(workspace) and roof.Position.Y + roof.Size.Y / 2 > level + 2 then
			for _, player in round.alive() do
				local root = rootOf(player)
				if root and onRoof(root, roof, M.Reach) then
					table.insert(occupied, roof)
					break
				end
			end
		end
	end
	if #occupied == 0 then
		return
	end
	local roof = occupied[rng:NextInteger(1, #occupied)]
	local top = roof.Position.Y + roof.Size.Y / 2
	local hx, hz = roof.Size.X / 2 - 1, roof.Size.Z / 2 - 1
	local sx, sz = if rng:NextNumber() < 0.5 then -1 else 1, if rng:NextNumber() < 0.5 then -1 else 1
	local from = Vector3.new(roof.Position.X + sx * hx, top + 1.2, roof.Position.Z + sz * hz)
	local to = Vector3.new(roof.Position.X - sx * hx, top + 1.2, roof.Position.Z - sz * hz)
	fire("Hazard", "Monkey", roof.Position)

	local model = Instance.new("Model")
	model.Name = "Monkey"
	local fur = Color3.fromRGB(150, 140, 125)
	local body = neon("Body", Vector3.new(1.6, 1.8, 1.6), CFrame.new(from), fur, 0, Enum.PartType.Ball)
	local head = neon("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(from + Vector3.new(0, 1.3, 0)), Color3.fromRGB(40, 35, 35), 0, Enum.PartType.Ball)
	local tail = neon("Tail", Vector3.new(0.3, 0.3, 2.6), CFrame.new(from + Vector3.new(0, 0.6, 1.4)), fur, 0)
	for _, p in { body, head, tail } do
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = model
	end
	model.Parent = folder
	local dir = (to - from).Unit
	local facing = CFrame.lookAt(Vector3.zero, dir)
	local function place(at: Vector3, hop: number)
		local base = CFrame.new(at + Vector3.new(0, hop, 0)) * facing
		body.CFrame = base
		head.CFrame = base * CFrame.new(0, 1.2, -0.6)
		tail.CFrame = base * CFrame.new(0, 0.4, 1.4) * CFrame.Angles(math.rad(30), 0, 0)
	end
	place(from, 0)
	local warnEnds = os.clock() + M.WarnSeconds
	while round.active() and os.clock() < warnEnds do
		place(from, if math.floor(os.clock() * 4) % 2 == 0 then 0.4 else 0) -- an excited little bounce
		task.wait(0.125)
	end
	local distance = (to - from).Magnitude
	local travelled, t = 0, 0
	local hit: { [Player]: boolean } = {}
	while round.active() and travelled < distance and model.Parent do
		local dt = task.wait(0.05)
		t += dt
		travelled = math.min(distance, travelled + M.Speed * dt)
		local at = from + dir * travelled
		place(at, math.abs(math.sin(t * 9)) * 1.2)
		for _, player in round.alive() do
			local root = rootOf(player)
			if root and not hit[player] then
				local flat = Vector3.new(root.Position.X - at.X, 0, root.Position.Z - at.Z)
				if flat.Magnitude <= M.Radius and math.abs(root.Position.Y - at.Y) <= M.Reach then
					hit[player] = true
					local away = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(dir.Z, 0, -dir.X)
					PowerUpService.MarkHit(player, "Monkey")
					local stolen = PowerUpService.TakeAway(player)
					if events then
						events:FireClient(player, "Shove", away * M.Shove, M.ShoveSeconds, stolen)
					end
				end
			end
		end
	end
	model:Destroy()
end

local RUN: { [string]: (Round) -> () } = {
	Lightning = lightning,
	Hail = hail,
	Gust = gust,
	Signboard = signboard,
	Whirlpool = whirlpool,
	LiveWire = liveWire,
	Monkey = monkey,
}

-- Runs hazards until the round ends. Call in its own thread.
function HazardService.Run(round: Round)
	task.wait(H.FirstAfter)
	while round.active() do
		-- B15-1: a round modifier changes the hazard mix and the gaps.
		local mod = Config.Modifiers.Kinds[ReplicatedStorage:GetAttribute("Modifier") :: any]
		local name = Rules.WeightedPick(if mod then mod.HazardWeights else H.Weights, H.Order, rng:NextNumber())
		xpcall(RUN[name], function(err)
			warn("[Hazard] " .. name .. " failed: " .. tostring(err) .. "\n" .. debug.traceback())
		end, round)
		local R = Config.Round
		local function finale(): boolean
			return ReplicatedStorage:GetAttribute("Finale") == true
		end
		local gap = if finale() then rng:NextNumber(R.FinaleMinGap, R.FinaleMaxGap)
			else rng:NextNumber(H.MinGap, H.MaxGap) * (if mod then mod.GapScale else 1)
		local until_ = os.clock() + gap
		while round.active() and os.clock() < until_ do
			-- B51-1 the Final Downpour cuts a long wait short
			if finale() and until_ - os.clock() > R.FinaleMaxGap then
				until_ = os.clock() + rng:NextNumber(R.FinaleMinGap, R.FinaleMaxGap)
			end
			task.wait(0.5)
		end
	end
end

function HazardService.Clear()
	if folder then
		folder:ClearAllChildren()
	end
end

function HazardService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	local f = Instance.new("Folder")
	f.Name = "Hazards"
	f.Parent = workspace
	folder = f
end

return HazardService
