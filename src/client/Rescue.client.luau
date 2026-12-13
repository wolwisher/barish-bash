--!strict
-- B45-1 hides the "Pull up" prompt on your own character (only other players can pull you out), and shows
-- rescues in the event feed via Cheer.client.

local Players = game:GetService("Players")

local player = Players.LocalPlayer

local function hideOwn(character: Model)
	local function check(inst: Instance)
		if inst:IsA("ProximityPrompt") and inst.Name == "PullUp" then
			inst.Enabled = false -- local only: other players still see and use it
		end
	end
	for _, inst in character:GetDescendants() do
		check(inst)
	end
	character.DescendantAdded:Connect(check)
end

if player.Character then
	hideOwn(player.Character)
end
player.CharacterAdded:Connect(hideOwn)
