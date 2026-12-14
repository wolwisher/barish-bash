--!strict
-- HUD: phase and timer, alive count, water level and next rise, coins, banners, round result, the shop
-- (B7-1) and the glide toggle. Reads ReplicatedStorage / player attributes set by the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Rules"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("HUD")
local shopGui = playerGui:WaitForChild("Shop") :: ScreenGui
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local events = remotes:WaitForChild("RoundEvents") :: RemoteEvent
local shopRequest = remotes:WaitForChild("ShopRequest") :: RemoteFunction

local top = hud:WaitForChild("Top") :: Frame
local phaseLabel = top:WaitForChild("Phase") :: TextLabel
local infoLabel = top:WaitForChild("Info") :: TextLabel
local banner = hud:WaitForChild("Banner") :: TextLabel
local popScale = banner:WaitForChild("PopScale") :: UIScale
local coinsLabel = hud:WaitForChild("Coins") :: TextLabel
local shopButton = hud:WaitForChild("ShopButton") :: TextButton
local umbrellaButton = hud:WaitForChild("UmbrellaButton") :: TextButton

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function num(name: string): number
	local v = ReplicatedStorage:GetAttribute(name)
	return if typeof(v) == "number" then v else 0
end

--------------------------------------------------------------------------------
-- Status line
--------------------------------------------------------------------------------

local roundStartedAt: number? = nil

local function refreshTop()
	local phase = ReplicatedStorage:GetAttribute("Phase")
	local left = num("PhaseEnds") - workspace:GetServerTimeNow()
	if ReplicatedStorage:GetAttribute("Waiting") == true then
		phaseLabel.Text = "Waiting for players..."
		infoLabel.Text = ""
	elseif phase == "Lobby" and player:GetAttribute("Afk") == true then
		phaseLabel.Text = "You're AFK"
		infoLabel.Text = "Move to join the next round"
	elseif phase == "Lobby" then
		phaseLabel.Text = "Next round in " .. clock(left)
		local map = ReplicatedStorage:GetAttribute("Map")
		local weekend = num("Weekend")
		infoLabel.Text = if weekend > 1 then string.format("WEEKEND DOWNPOUR: x%s coins!", tostring(weekend))
			elseif ReplicatedStorage:GetAttribute("VoteOpen") == true then "Vote for the next map!"
			elseif typeof(map) == "string" then "Next map: " .. map
			else "Grab an umbrella in the SHOP!"
		local goldenEnds = tonumber(ReplicatedStorage:GetAttribute("GoldenRainEnds")) or 0 -- B55-1
		if goldenEnds > os.time() then
			infoLabel.Text ..= string.format("  |  GOLDEN RAIN x%d: %s", Config.GoldenRain.Multiplier, clock(goldenEnds - os.time()))
		else
			infoLabel.Text ..= string.format("  |  Golden meter %d/%d", num("GoldenMeter"), Config.GoldenRain.Goal)
		end
		local boost = player:GetAttribute("Boost") -- B46-1 queued boost
		local boostDef = if typeof(boost) == "string" then Config.PowerUps.Kinds[boost] else nil
		if boostDef then
			infoLabel.Text ..= "  |  Boost: " .. boostDef.DisplayName
		end
	elseif phase == "Round" then
		local cyclone = ReplicatedStorage:GetAttribute("Cyclone") == true
		local mod = Config.Modifiers.Kinds[ReplicatedStorage:GetAttribute("Modifier") :: any]
		local finale = ReplicatedStorage:GetAttribute("Finale") == true -- B51-1
		phaseLabel.Text = (if finale then "FINAL DOWNPOUR " elseif cyclone then "CYCLONE " elseif mod then mod.DisplayName .. " " else "Storm ")
			.. clock(left) .. "  |  " .. num("Alive") .. " dry"
		local info = string.format("Water %d", math.floor(num("WaterLevel")))
		local heading = ReplicatedStorage:GetAttribute("NextWater") -- B37-1
		if typeof(heading) == "number" then
			info ..= " → " .. math.floor(heading)
		end
		if roundStartedAt then
			local stages = Rules.RoundStages(
				Config.Flood.Stages,
				cyclone,
				Config.Cyclone.TimeScale,
				Config.Cyclone.ExtraLevel,
				if mod then mod.FloodTimeScale else nil
			)
			local elapsed = workspace:GetServerTimeNow() - roundStartedAt
			local nextStage = Rules.NextStage(elapsed, stages)
			if nextStage then
				info ..= "  |  rises in " .. clock(stages[nextStage].Time - elapsed)
			end
		end
		infoLabel.Text = info
	elseif phase == "Results" then
		phaseLabel.Text = "Storm over!"
		infoLabel.Text = "Back to the lobby in " .. clock(left)
	end
end

ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
	if ReplicatedStorage:GetAttribute("Phase") == "Round" then
		roundStartedAt = num("PhaseEnds") - Config.Round.RoundSeconds
	else
		roundStartedAt = nil
	end
end)
if ReplicatedStorage:GetAttribute("Phase") == "Round" then
	roundStartedAt = num("PhaseEnds") - Config.Round.RoundSeconds
end

task.spawn(function()
	while true do
		refreshTop()
		task.wait(0.25)
	end
end)

--------------------------------------------------------------------------------
-- Banners and results
--------------------------------------------------------------------------------

-- Banners queue up so a personal one (coins, level up, quest) is not replaced by a server-wide one sent
-- in the same moment. Each shows for BANNER_SECONDS; a long queue drops its oldest entries.
local BANNER_SECONDS, BANNER_QUEUE_MAX = 2.2, 6
local queue: { { text: string, color: Color3? } } = {}
local showing = false

local function pump()
	if showing then
		return
	end
	showing = true
	task.spawn(function()
		while #queue > 0 do
			local item = table.remove(queue, 1) :: { text: string, color: Color3? }
			banner.Text = item.text
			banner.TextColor3 = item.color or Color3.fromRGB(255, 235, 100)
			popScale.Scale = 0.6
			TweenService:Create(popScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			task.wait(if #queue > 0 then BANNER_SECONDS else 3)
		end
		banner.Text = ""
		showing = false
	end)
end

local function showBanner(text: string, color: Color3?)
	table.insert(queue, { text = text, color = color })
	while #queue > BANNER_QUEUE_MAX do
		table.remove(queue, 1)
	end
	pump()
end

local HAZARD_TEXT: { [string]: string } = {
	Lightning = "Lightning! Get out of the red circles!",
	Hail = "Hailstorm! Keep moving!",
	Gust = "Gust of wind! Hold on!",
	Signboard = "Flying signboard! Jump or step off the red line!",
	Whirlpool = "Whirlpool! Swim away or climb out!",
	LiveWire = "Live wire! Jump off the sparking roof!",
	Monkey = "Monkey raid! Get out of its way!",
}

events.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any)
	if kind == "Banner" then
		showBanner(tostring(a))
	elseif kind == "Hazard" then
		showBanner(HAZARD_TEXT[a] or tostring(a), Color3.fromRGB(255, 160, 90))
	elseif kind == "Eliminated" and a == player.UserId then
		local cause = if typeof(b) == "string" then Config.Causes.Kinds[b] else nil -- B50-1
		showBanner((if cause then cause.Title else "Washed away") .. "! Watch the rest from above.", Color3.fromRGB(150, 200, 255))
	elseif kind == "Daily" then
		showBanner("Daily bonus! +" .. tostring(a) .. " coins (day " .. tostring(b) .. " streak)", Color3.fromRGB(255, 200, 80))
	elseif kind == "LevelUp" then
		showBanner("Level " .. tostring(a) .. "!", Color3.fromRGB(120, 210, 255))
	elseif kind == "PowerUp" then
		local def = Config.PowerUps.Kinds[a]
		if def then
			showBanner(def.DisplayName .. (if def.Heal then " +" .. def.Heal .. " health!"
				elseif def.CoinBonus then "! Stay dry for +" .. math.floor(def.CoinBonus * 100 + 0.5) .. "% coins"
				else "!"), def.Color)
		end
	elseif kind == "Shove" then -- B69-1 (velocity, seconds, stolen power-up)
		local def = if typeof(c) == "string" then Config.PowerUps.Kinds[c] else nil
		showBanner(if def then "🐒 The monkey stole your " .. def.DisplayName .. "!" else "🐒 Shoved by a monkey!", Color3.fromRGB(210, 170, 120))
	elseif kind == "Lotus" then -- B66-1
		showBanner("🌸 +" .. tostring(a) .. " coins", Color3.fromRGB(255, 150, 210))
	elseif kind == "Pick" then -- B65-1 (name, won, coins)
		if b == true then
			showBanner("🔮 Good pick! " .. tostring(a) .. " stayed dry  +" .. tostring(c) .. " coins", Color3.fromRGB(200, 160, 255))
		else
			showBanner("🔮 " .. tostring(a) .. " didn't make it this time.", Color3.fromRGB(180, 170, 210))
		end
	elseif kind == "Buddy" then -- B64-1
		showBanner("🤝 Your buddy: " .. tostring(a) .. ". Both stay dry for +" .. tostring(b) .. " coins!", Color3.fromRGB(110, 230, 255))
	elseif kind == "SeasonTier" then -- B61-1
		showBanner("🌧 Monsoon Pass tier " .. tostring(a) .. "!  " .. tostring(b), Color3.fromRGB(150, 210, 255))
	elseif kind == "Achievement" then -- B57-1
		showBanner("🏆 " .. tostring(a) .. "!  +" .. tostring(b) .. " coins", Color3.fromRGB(255, 205, 90))
	elseif kind == "Quest" then
		showBanner("Quest done: " .. tostring(a) .. "  +" .. tostring(b) .. " coins", Color3.fromRGB(130, 240, 150))
	elseif kind == "Drop" then
		if a == "Coming" then
			showBanner("SUPPLY DROP! Follow the light beam!", Color3.fromRGB(255, 225, 90))
		elseif a == "Taken" then
			showBanner(tostring(b) .. " grabbed the supply drop!", Color3.fromRGB(255, 200, 120))
		end
	elseif kind == "Obby" then
		local coins = tonumber(a) or 0
		showBanner(
			if coins > 0 then "Sky Path done! +" .. coins .. " coins" else "Sky Path done! (coins once a day)",
			Color3.fromRGB(255, 215, 80)
		)
	elseif kind == "Blocked" then
		showBanner("Your raincoat blocked the hit!", Color3.fromRGB(255, 220, 40))
	elseif kind == "Result" then
		-- shown on the round summary panel (Summary.client)
	end
end)

local function refreshCoins()
	local coins = player:GetAttribute("Coins")
	coinsLabel.Text = (if typeof(coins) == "number" then tostring(coins) else "0") .. " coins"
end
player:GetAttributeChangedSignal("Coins"):Connect(refreshCoins)
refreshCoins()

--------------------------------------------------------------------------------
-- Level bar (B11-2) and the active power-up (B10-1)
--------------------------------------------------------------------------------

local levelFrame = hud:WaitForChild("Level") :: Frame
local levelLabel = levelFrame:WaitForChild("Label") :: TextLabel
local levelFill = levelFrame:WaitForChild("Bar"):WaitForChild("Fill") :: Frame
local effectLabel = hud:WaitForChild("Effect") :: TextLabel

local function refreshLevel()
	local level = tonumber(player:GetAttribute("Level")) or 1
	local xp = tonumber(player:GetAttribute("XP")) or 0
	local need = math.max(1, tonumber(player:GetAttribute("XPToNext")) or 1)
	levelLabel.Text = "Lv " .. level
	levelFill.Size = UDim2.fromScale(math.clamp(xp / need, 0, 1), 1)
end
for _, name in { "Level", "XP", "XPToNext" } do
	player:GetAttributeChangedSignal(name):Connect(refreshLevel)
end
refreshLevel()

task.spawn(function()
	while true do
		local kind = player:GetAttribute("PowerUp")
		local def = if typeof(kind) == "string" then Config.PowerUps.Kinds[kind] else nil
		local ends = tonumber(player:GetAttribute("PowerUpEnds"))
		if def and ends then
			effectLabel.Text = string.format("%s  %ds", def.DisplayName, math.max(0, math.ceil(ends - workspace:GetServerTimeNow())))
			effectLabel.TextColor3 = def.Color
		else
			effectLabel.Text = ""
		end
		task.wait(0.25)
	end
end)

--------------------------------------------------------------------------------
-- Glide toggle (Glide.client reads the local GlideOn attribute)
--------------------------------------------------------------------------------

player:SetAttribute("GlideOn", true)
umbrellaButton.Activated:Connect(function()
	local on = player:GetAttribute("GlideOn") ~= true
	player:SetAttribute("GlideOn", on)
	umbrellaButton.Text = if on then "GLIDE: ON" else "GLIDE: OFF"
end)

--------------------------------------------------------------------------------
-- Shop (B7-1)
--------------------------------------------------------------------------------

local panel = shopGui:WaitForChild("Panel") :: Frame
local list = panel:WaitForChild("List") :: ScrollingFrame
local template = panel:WaitForChild("Template") :: Frame
local message = panel:WaitForChild("Message") :: TextLabel
local close = panel:WaitForChild("Close") :: TextButton

local function owned(attribute: string): { [string]: boolean }
	local raw = player:GetAttribute(attribute)
	if typeof(raw) ~= "string" then
		return {}
	end
	local ok, value = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(value) == "table" then value else {}
end

local function rebuildShop()
	if not shopGui.Enabled then
		return
	end
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local coins = tonumber(player:GetAttribute("Coins")) or 0
	local order = 0
	local deal = Rules.DealOf(Rules.UtcDay(workspace:GetServerTimeNow()), Config.DealKeys()) -- B67-1
	local dealOrder = 0 -- the deal row goes first, ahead of the boosts
	local function add(kind: string, id: string, name: string, detail: string, color: Color3, price: number, have: boolean, equipped: boolean)
		order += 1
		local row = template:Clone()
		row.Name = kind .. id
		row.LayoutOrder = order
		if deal == kind .. ":" .. id and not have and price ~= math.huge then
			detail = "⭐ Deal of the day! Was " .. price .. " | " .. detail
			price = Rules.SalePrice(price, Config.Shop.DealDiscount)
			row.LayoutOrder = dealOrder
		end
		row.Visible = true
		;(row:WaitForChild("Swatch") :: Frame).BackgroundColor3 = color
		;(row:WaitForChild("ItemName") :: TextLabel).Text = name
		;(row:WaitForChild("Detail") :: TextLabel).Text = detail
		local action = row:WaitForChild("Action") :: TextButton
		local enabled = not equipped and (have or coins >= price)
		action.Text = if equipped then "EQUIPPED" elseif have then "EQUIP" elseif price == math.huge then "LOCKED" else price .. " coins"
		action.AutoButtonColor = enabled
		action.BackgroundColor3 = if enabled then Color3.fromRGB(255, 196, 0) else Color3.fromRGB(120, 125, 140)
		action.Activated:Connect(function()
			if not enabled then
				return
			end
			local ok, result = pcall(shopRequest.InvokeServer, shopRequest, if have then "Equip" else "Buy", kind, id)
			if ok and typeof(result) == "table" then
				message.Text = tostring(result.message)
				message.TextColor3 = if result.ok then Color3.fromRGB(130, 230, 130) else Color3.fromRGB(255, 140, 120)
			end
		end)
		row.Parent = list
	end
	-- B46-1 boosts for the next round, first: the thing you buy most
	local queued = player:GetAttribute("Boost")
	for _, id in Config.Boosts.Order do
		local def = Config.PowerUps.Kinds[id]
		local price = Config.Boosts.Prices[id]
		order += 1
		local row = template:Clone()
		row.Name = "Boost" .. id
		row.LayoutOrder = order
		row.Visible = true
		;(row:WaitForChild("Swatch") :: Frame).BackgroundColor3 = def.Color
		;(row:WaitForChild("ItemName") :: TextLabel).Text = def.DisplayName .. " boost"
		;(row:WaitForChild("Detail") :: TextLabel).Text = "Start your next round with it (1 at a time)"
		local action = row:WaitForChild("Action") :: TextButton
		local mine = queued == id
		local enabled = queued == nil and coins >= price
		action.Text = if mine then "READY" else price .. " coins"
		action.AutoButtonColor = enabled
		action.BackgroundColor3 = if mine then Color3.fromRGB(110, 220, 130)
			elseif enabled then Color3.fromRGB(255, 196, 0)
			else Color3.fromRGB(120, 125, 140)
		action.Activated:Connect(function()
			if not enabled then
				return
			end
			local ok, result = pcall(shopRequest.InvokeServer, shopRequest, "Buy", "Boost", id)
			if ok and typeof(result) == "table" then
				message.Text = tostring(result.message)
				message.TextColor3 = if result.ok then Color3.fromRGB(130, 230, 130) else Color3.fromRGB(255, 140, 120)
			end
		end)
		row.Parent = list
	end
	local S = Config.Shop
	local umbrellas, trails = owned("Umbrellas"), owned("Trails")
	local myLevel = tonumber(player:GetAttribute("Level")) or 1
	for _, id in S.UmbrellaOrder do
		local u = S.Umbrellas[id]
		local needLevel = u.Level or 1
		local season = u.Season == true and umbrellas[id] ~= true -- B61-1 pass reward, not sold
		local locked = season or (myLevel < needLevel and umbrellas[id] ~= true)
		add("Umbrella", id, u.DisplayName,
			string.format("Umbrella | glide fall speed %d", u.FallSpeed)
				.. (if season then " | Monsoon Pass reward" elseif locked then " | unlocks at Lv " .. needLevel else ""),
			u.Color, if locked then math.huge else u.Price, umbrellas[id] == true, player:GetAttribute("Umbrella") == id)
	end
	for _, id in S.TrailOrder do
		local t = S.Trails[id]
		local needLevel = t.Level or 1
		local season = t.Season == true and trails[id] ~= true
		local locked = season or (myLevel < needLevel and trails[id] ~= true)
		add("Trail", id, t.DisplayName,
			"Trail" .. (if season then " | Monsoon Pass reward" elseif locked then " | unlocks at Lv " .. needLevel else ""), t.Color,
			if locked then math.huge else t.Price, trails[id] == true, player:GetAttribute("Trail") == id)
	end
	local pets = owned("Pets") -- B63-1
	for _, id in S.PetOrder do
		local pet = S.Pets[id]
		local needLevel = pet.Level or 1
		local locked = myLevel < needLevel and pets[id] ~= true
		add("Pet", id, pet.DisplayName, "Pet | follows you around" .. (if locked then " | unlocks at Lv " .. needLevel else ""),
			pet.Color, if locked then math.huge else pet.Price, pets[id] == true, player:GetAttribute("Pet") == id)
	end
	-- Robux items (hidden until their ids are set in Config.Monetization).
	local M = Config.Monetization
	local function robuxRow(name: string, detail: string, buttonText: string, enabled: boolean, prompt: () -> ())
		order += 1
		local row = template:Clone()
		row.Name = "Robux" .. name
		row.LayoutOrder = order
		row.Visible = true
		;(row:WaitForChild("Swatch") :: Frame).BackgroundColor3 = Color3.fromRGB(0, 176, 111)
		;(row:WaitForChild("ItemName") :: TextLabel).Text = name
		;(row:WaitForChild("Detail") :: TextLabel).Text = detail
		local action = row:WaitForChild("Action") :: TextButton
		action.Text = buttonText
		action.AutoButtonColor = enabled
		action.BackgroundColor3 = if enabled then Color3.fromRGB(0, 200, 120) else Color3.fromRGB(120, 125, 140)
		action.Activated:Connect(function()
			if enabled then
				prompt()
			end
		end)
		row.Parent = list
	end
	for _, key in M.PassOrder do
		local pass = M.Passes[key]
		if pass.Id ~= 0 then
			local has = player:GetAttribute("Pass_" .. key) == true
			robuxRow(pass.DisplayName, pass.Description, if has then "OWNED" else "R$ " .. pass.Robux, not has, function()
				MarketplaceService:PromptGamePassPurchase(player, pass.Id)
			end)
		end
	end
	for _, key in M.ProductOrder do
		local product = M.Products[key]
		if product.Id ~= 0 then
			robuxRow(product.DisplayName, product.Coins .. " coins", "R$ " .. product.Robux, true, function()
				MarketplaceService:PromptProductPurchase(player, product.Id)
			end)
		end
	end
end

shopButton.Activated:Connect(function()
	shopGui.Enabled = not shopGui.Enabled
	message.Text = "Boosts start your next round with a power-up. Umbrellas let you glide."
	message.TextColor3 = Color3.fromRGB(255, 217, 102)
	rebuildShop()
end)
close.Activated:Connect(function()
	shopGui.Enabled = false
end)
for _, name in { "Coins", "Umbrellas", "Trails", "Umbrella", "Trail", "Pets", "Pet", "Pass_DoubleCoins", "Level", "Boost" } do
	player:GetAttributeChangedSignal(name):Connect(rebuildShop)
end
