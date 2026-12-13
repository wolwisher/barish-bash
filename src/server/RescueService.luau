--!strict
-- B45-1 pull up. During a round, anyone whose feet are in the flood gets a "Pull up" ProximityPrompt; a dry
-- player who holds it hauls the swimmer up to stand beside them. The rescuer earns coins (capped per round)
-- and a lifetime Rescues stat; everyone sees ("Rescue", rescuer, swimmer) in the feed. Your own prompt is
-- hidden on your screen by Rescue.client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))
local BadgeAwardService = require(script.Parent:WaitForChild("BadgeAwardService"))

local C = Config.Rescue

local RescueService = {}

local events: RemoteEvent? = nil
local prompts: { [Player]: ProximityPrompt } = {}
local lastRescue: { [Player]: number } = {}
local earned: { [Player]: number } = {}
local rescues: { [Player]: number } = {} -- this round, for the B52-1 highlights

export type Round = { active: () -> boolean, alive: () -> { Player }, waterLevel: () -> number }

local function body(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

local function feetY(root: BasePart, humanoid: Humanoid): number
	return root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
end

local function removePrompt(player: Player)
	local prompt = prompts[player]
	if prompt then
		prompts[player] = nil
		prompt:Destroy()
	end
end

local function addPrompt(swimmer: Player, root: BasePart, round: Round)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PullUp"
	prompt.ActionText = "Pull up"
	prompt.ObjectText = swimmer.DisplayName
	prompt.HoldDuration = C.HoldSeconds
	prompt.MaxActivationDistance = C.Distance
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Parent = root
	prompts[swimmer] = prompt
	prompt.Triggered:Connect(function(rescuer: Player)
		if rescuer == swimmer or not round.active() or rescuer:GetAttribute("InRound") ~= true then
			return
		end
		local now = os.clock()
		if lastRescue[rescuer] and now - lastRescue[rescuer] < C.Cooldown then
			return
		end
		local rRoot, rHum = body(rescuer)
		local sRoot, sHum = body(swimmer)
		if not (rRoot and rHum and sRoot and sHum) then
			return
		end
		local level = round.waterLevel()
		if feetY(rRoot, rHum) < level + C.DryMargin or feetY(sRoot, sHum) >= level then
			return -- the rescuer must be dry and the swimmer still in the water
		end
		lastRescue[rescuer] = now
		removePrompt(swimmer)
		-- stand the swimmer just behind the rescuer, facing the same way
		local character = swimmer.Character
		if character then
			character:PivotTo(rRoot.CFrame * CFrame.new(0, 0.5, 2.5))
		end
		local got = earned[rescuer] or 0
		local coins = math.min(C.Coins, C.MaxCoinsPerRound - got)
		if coins > 0 then
			earned[rescuer] = got + coins
			DataService.AddCoins(rescuer, coins, "Rescue")
		end
		rescues[rescuer] = (rescues[rescuer] or 0) + 1
		QuestService.Add(rescuer, "Rescues", 1) -- quest progress + lifetime stat
		BadgeAwardService.Award(rescuer, "Lifeguard") -- B48-1
		if events then
			events:FireAllClients("Rescue", rescuer.DisplayName, swimmer.DisplayName, rescuer.UserId, coins)
		end
	end)
end

-- B52-1 the player with the most rescues this round (and how many), or nil.
function RescueService.TopRescuer(): (Player?, number)
	local best, count = nil, 0
	for player, n in rescues do
		if n > count and player.Parent then
			best, count = player, n
		end
	end
	return best, count
end

function RescueService.Run(round: Round)
	table.clear(earned)
	table.clear(rescues)
	while round.active() do
		local level = round.waterLevel()
		local alive = round.alive()
		for player in prompts do
			if not table.find(alive, player) then
				removePrompt(player)
			end
		end
		for _, player in alive do
			local root, humanoid = body(player)
			local swimming = root ~= nil and humanoid ~= nil and feetY(root, humanoid) < level and player:GetAttribute("Boat") ~= true
			if swimming and root and not prompts[player] then
				addPrompt(player, root, round)
			elseif not swimming then
				removePrompt(player)
			end
		end
		task.wait(C.CheckSeconds)
	end
	RescueService.Clear()
end

function RescueService.Clear()
	for player in prompts do
		removePrompt(player)
	end
end

function RescueService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	Players.PlayerRemoving:Connect(function(player)
		removePrompt(player)
		lastRescue[player] = nil
		earned[player] = nil
		rescues[player] = nil
	end)
end

return RescueService
