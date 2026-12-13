--!strict
-- Barish Bash! server entry point. Starts the services in order.

local Server = script.Parent
local DataService = require(Server:WaitForChild("DataService"))
local FloodService = require(Server:WaitForChild("FloodService"))
local HazardService = require(Server:WaitForChild("HazardService"))
local ShopService = require(Server:WaitForChild("ShopService"))
local CosmeticService = require(Server:WaitForChild("CosmeticService"))
local LobbyService = require(Server:WaitForChild("LobbyService"))
local RoundService = require(Server:WaitForChild("RoundService"))
local SelfTest = require(Server:WaitForChild("SelfTest"))

DataService.Start()
FloodService.Start()
HazardService.Start()
ShopService.Start()
CosmeticService.Start()
LobbyService.Start()
RoundService.Start()
SelfTest.Start()
