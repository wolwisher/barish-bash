--!strict
-- B13-1 map rotation and voting. Map templates live in ServerStorage.Maps; the current one is cloned into
-- Workspace as Config.Maps.ArenaName. During the lobby players vote with the MapVote remote ("Vote", mapName).
-- Each vote offers Config.Maps.Options maps (not the one just played, when there are enough).
-- ReplicatedStorage attributes for the HUD: Map (display name of the loaded map), VoteOpen, VoteOptions
-- (comma-separated map ids), Votes_<MapName>.
-- Player attribute VotedMap = the map they voted for.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Rules"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))

local M = Config.Maps

local MapService = {}

local votes: { [Player]: string } = {}
local options: { string } = {}
local voteOpen = false
local currentName: string? = nil
local rng = Random.new()

local function isOption(name: any): boolean
	return typeof(name) == "string" and table.find(options, name) ~= nil
end

local function publishVotes()
	local counts: { [string]: number } = {}
	for _, choice in votes do
		counts[choice] = (counts[choice] or 0) + 1
	end
	for _, name in M.Order do
		ReplicatedStorage:SetAttribute("Votes_" .. name, if table.find(options, name) then counts[name] or 0 else nil)
	end
end

-- The loaded map model in Workspace, if any.
function MapService.Arena(): Instance?
	return workspace:FindFirstChild(M.ArenaName)
end

function MapService.Current(): string?
	return currentName
end

-- Clones the named map into Workspace, replacing the old one. Falls back to the default map.
function MapService.Load(name: string): boolean
	local maps = ServerStorage:FindFirstChild("Maps")
	local template = maps and (maps:FindFirstChild(name) or maps:FindFirstChild(M.Default))
	if not template then
		warn("[Map] no map named " .. name .. " in ServerStorage.Maps")
		return false
	end
	if currentName == template.Name and MapService.Arena() then
		return true
	end
	local old = MapService.Arena()
	if old then
		old:Destroy()
	end
	local arena = template:Clone()
	arena.Name = M.ArenaName
	arena.Parent = workspace
	currentName = template.Name
	ReplicatedStorage:SetAttribute("Map", M.Display[template.Name] or template.Name)
	ReplicatedStorage:SetAttribute("MapId", template.Name) -- for map-specific client effects (B44-1 mist)
	ReplicatedStorage:SetAttribute("MapId", template.Name)
	return true
end

function MapService.OpenVote()
	table.clear(votes)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("VotedMap", nil)
	end
	options = Rules.VoteOptions(M.Order, M.Options, currentName, function()
		return rng:NextNumber()
	end)
	ReplicatedStorage:SetAttribute("VoteOptions", table.concat(options, ","))
	voteOpen = true
	ReplicatedStorage:SetAttribute("VoteOpen", true)
	publishVotes()
end

-- Closes the vote and loads the winning map. Returns its id.
function MapService.CloseVote(): string
	voteOpen = false
	ReplicatedStorage:SetAttribute("VoteOpen", false)
	local winner = Rules.TallyVotes(votes, if #options > 0 then options else M.Order, rng:NextNumber())
	MapService.Load(winner)
	return winner
end

function MapService.Start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("MapVote") :: RemoteEvent
	remote.OnServerEvent:Connect(function(player: Player, action: any, name: any)
		if action ~= "Vote" or not voteOpen or not isOption(name) then
			return
		end
		if votes[player] == nil then
			QuestService.Add(player, "Votes", 1)
		end
		votes[player] = name :: string
		player:SetAttribute("VotedMap", name)
		publishVotes()
	end)
	Players.PlayerRemoving:Connect(function(player)
		if votes[player] then
			votes[player] = nil
			publishVotes()
		end
	end)
	MapService.Load(M.Default)
end

return MapService
