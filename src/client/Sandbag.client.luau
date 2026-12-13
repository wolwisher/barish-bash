--!strict
-- B56-1 sandbag button. While you have sandbags (player attribute Sandbags), the SANDBAG button shows how
-- many are left; tap it or press E to drop one under your feet.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local button = hud:WaitForChild("SandbagButton") :: TextButton
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PlaceSandbag") :: RemoteEvent

local function charges(): number
	return tonumber(player:GetAttribute("Sandbags")) or 0
end

local function drop()
	if charges() > 0 then
		remote:FireServer()
	end
end

local function refresh()
	local n = charges()
	button.Visible = n > 0
	button.Text = "SANDBAG (" .. n .. ")"
	if n > 0 then
		ContextActionService:BindAction("BB_Sandbag", function(_, state)
			if state == Enum.UserInputState.Begin then
				drop()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	else
		ContextActionService:UnbindAction("BB_Sandbag")
	end
end

button.Activated:Connect(drop)
player:GetAttributeChangedSignal("Sandbags"):Connect(refresh)
refresh()
