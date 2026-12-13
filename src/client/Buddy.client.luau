--!strict
-- B64-1 buddy rounds on the client: outline your buddy (seen through walls) and float a 🤝 tag over them
-- while the server's "Buddy" attribute on you names them. Both are local, so only you see them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local c = Config.Buddies.Color
local COLOR = Color3.fromRGB(c[1], c[2], c[3])

local highlight: Highlight? = nil
local tag: BillboardGui? = nil
local charConn: RBXScriptConnection? = nil

local function clearVisuals()
	if highlight then
		highlight:Destroy()
		highlight = nil
	end
	if tag then
		tag:Destroy()
		tag = nil
	end
end

local function decorate(character: Model)
	clearVisuals()
	local h = Instance.new("Highlight")
	h.Name = "BuddyOutline"
	h.FillTransparency = 1
	h.OutlineColor = COLOR
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Adornee = character
	h.Parent = character
	highlight = h
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local b = Instance.new("BillboardGui")
		b.Name = "BuddyTag"
		b.Size = UDim2.fromOffset(110, 26)
		b.StudsOffset = Vector3.new(0, 4.2, 0)
		b.AlwaysOnTop = true
		b.Adornee = head
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.TextColor3 = COLOR
		text.TextStrokeTransparency = 0.4
		text.Text = "🤝 BUDDY"
		text.Parent = b
		b.Parent = head
		tag = b
	end
end

local function refresh()
	if charConn then
		charConn:Disconnect()
		charConn = nil
	end
	clearVisuals()
	local id = player:GetAttribute("Buddy")
	local buddy = if typeof(id) == "number" then Players:GetPlayerByUserId(id) else nil
	if not buddy then
		return
	end
	if buddy.Character then
		decorate(buddy.Character)
	end
	charConn = buddy.CharacterAdded:Connect(decorate)
end

player:GetAttributeChangedSignal("Buddy"):Connect(refresh)
refresh()
