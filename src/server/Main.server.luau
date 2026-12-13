--!strict
-- Barish Bash! server entry point. Starts the services in order.

local Server = script.Parent
local DataService = require(Server:WaitForChild("DataService"))
local MapService = require(Server:WaitForChild("MapService"))
local FloodService = require(Server:WaitForChild("FloodService"))
local HazardService = require(Server:WaitForChild("HazardService"))
local ShopService = require(Server:WaitForChild("ShopService"))
local CosmeticService = require(Server:WaitForChild("CosmeticService"))
local MonetizationService = require(Server:WaitForChild("MonetizationService"))
local LobbyService = require(Server:WaitForChild("LobbyService"))
local PowerUpService = require(Server:WaitForChild("PowerUpService"))
local ProgressService = require(Server:WaitForChild("ProgressService"))
local RoundService = require(Server:WaitForChild("RoundService"))
local SelfTest = require(Server:WaitForChild("SelfTest"))

DataService.Start()
MapService.Start()
FloodService.Start()
HazardService.Start()
ShopService.Start()
CosmeticService.Start()
MonetizationService.Start()
LobbyService.Start()
PowerUpService.Start()
ProgressService.Start()
RoundService.Start()
SelfTest.Start()
