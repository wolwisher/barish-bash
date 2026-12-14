--!strict
-- Barish Bash! — every tunable number lives here. Server and client both read it.
-- Units: studs, seconds, studs/s.

local Config = {}

-- B1: rounds
Config.Round = {
	MinPlayers = 1, -- 1 so it can be tested alone in Studio; 2 is better live
	IntermissionSeconds = 20,
	RoundSeconds = 150, -- the storm passes after this
	ResultsSeconds = 8,
	EndWhenOneLeft = true, -- only if the round started with 2+ players
	DropHeight = 40, -- players are dropped this far above a random roof
	LobbyName = "Lobby", -- Workspace.Town.Lobby (spawn platform)
	-- B51-1 the last FinaleSeconds are the Final Downpour: heavier rain, hazards every FinaleGap seconds.
	FinaleSeconds = 25,
	FinaleMinGap = 4,
	FinaleMaxGap = 7,
}

-- B3: flood. Water rises to each stage's Level at its Time (seconds into the round).
Config.Flood = {
	StartLevel = -2,
	Stages = {
		{ Time = 15, Level = 6 },
		{ Time = 35, Level = 14 },
		{ Time = 60, Level = 24 },
		{ Time = 85, Level = 34 },
		{ Time = 110, Level = 44 },
		{ Time = 130, Level = 54 },
	},
	RiseSeconds = 6, -- how long each rise takes
	WarningSeconds = 5, -- banner before each rise
	-- Water is Terrain water, so players can swim. Swimming at the surface hurts a little (time to reach a
	-- ladder); going under hurts a lot.
	DamagePerSecond = 12, -- while your feet are under water (swimming)
	DeepDamagePerSecond = 40, -- while your head is under water
	TickSeconds = 0.25,
	AreaSize = 252, -- water covers the town (inside the edge walls)
	FloorLevel = 0, -- water is only filled above the ground
	FillStep = 0.2, -- studs of rise between terrain fills
	WaterColor = Color3.fromRGB(70, 120, 170),
	WaterTransparency = 0.5,
}

-- B4: weather hazards
Config.Hazards = {
	FirstAfter = 12,
	MinGap = 15,
	MaxGap = 25,
	Weights = { Lightning = 38, Hail = 21, Gust = 12, Signboard = 11, Whirlpool = 9, LiveWire = 9, Monkey = 8 } :: { [string]: number },
	Order = { "Lightning", "Hail", "Gust", "Signboard", "Whirlpool", "LiveWire", "Monkey" },
	Lightning = { Strikes = 3, WarnSeconds = 3, Radius = 9, Damage = 70 },
	Hail = { Stones = 18, Seconds = 6, Damage = 20, Radius = 3, Size = 1.6 },
	Gust = { Seconds = 4, Speed = 26 }, -- sideways push, studs/s, applied by each client
	-- B31-1 a sign flies across the roofs through a player's position (red line warns first)
	Signboard = { WarnSeconds = 2, Seconds = 3, Distance = 130, Width = 8, Height = 5, Damage = 30 },
	-- B49-1 a whirlpool opens in the flooded streets: swimmers within Radius are dragged in (each client applies
	-- the pull), and the inner ring hurts. Needs water: before the first rise a gust comes instead.
	Whirlpool = { Seconds = 8, Radius = 16, InnerRadius = 5, Pull = 14, Damage = 25, MinDepth = 2 },
	-- B60-1 live wire: a fallen power line sparks onto a roof someone is standing on. After WarnSeconds the
	-- roof is live for Seconds: standing on it hurts. Only when MinOtherDry other roofs are above the water.
	LiveWire = { WarnSeconds = 3, Seconds = 6, DamagePerSecond = 16, TickSeconds = 0.5, MinOtherDry = 4, Reach = 4 },
	-- B69-1 monkey raid: a langur sits on the edge of a roof someone is on for WarnSeconds, then bounds across it
	-- at Speed. Anyone within Radius is shoved (Shove studs/s for ShoveSeconds, applied by their client) and
	-- loses their timed power-up.
	Monkey = { WarnSeconds = 2, Speed = 14, Radius = 5, Reach = 5, Shove = 45, ShoveSeconds = 0.4 },
}

-- B15-1 round modifiers: a non-cyclone round may get one. It changes which hazards come and how often,
-- may set the time of day, and pays survivors a bonus.
Config.Modifiers = {
	Chance = 0.45,
	Order = { "NightStorm", "HailDay", "WindyDay", "FlashFlood" },
	Weights = { NightStorm = 30, HailDay = 25, WindyDay = 25, FlashFlood = 20 } :: { [string]: number },
	Kinds = {
		NightStorm = {
			DisplayName = "Night Storm",
			Banner = "NIGHT STORM! Lightning strikes more often.",
			HazardWeights = { Lightning = 70, Hail = 10, Gust = 8, LiveWire = 12 },
			GapScale = 0.8,
			ClockTime = 0.5,
			GustScale = 1,
			Bonus = 15,
		},
		HailDay = {
			DisplayName = "Hail Day",
			Banner = "HAIL DAY! Watch the sky for ice.",
			HazardWeights = { Lightning = 15, Hail = 70, Gust = 15 },
			GapScale = 0.85,
			GustScale = 1,
			Bonus = 10,
		},
		WindyDay = {
			DisplayName = "Windy Day",
			Banner = "WINDY DAY! Strong gusts. Hold on to your umbrella!",
			HazardWeights = { Lightning = 15, Hail = 15, Gust = 45, Signboard = 25 },
			GapScale = 0.8,
			GustScale = 1.25,
			Bonus = 10,
		},
		-- B35-1 the river bursts its banks: every rise comes sooner, but fewer hazards fall.
		FlashFlood = {
			DisplayName = "Flash Flood",
			Banner = "FLASH FLOOD! The water rises sooner. Climb fast!",
			HazardWeights = { Lightning = 35, Hail = 20, Gust = 15, Signboard = 10, Whirlpool = 20 },
			GapScale = 1.2,
			GustScale = 1,
			FloodTimeScale = 0.75,
			WaterColor = Color3.fromRGB(125, 100, 65), -- muddy river water
			Bonus = 15,
		},
	} :: {
		[string]: {
			DisplayName: string,
			Banner: string,
			HazardWeights: { [string]: number },
			GapScale: number,
			ClockTime: number?,
			GustScale: number,
			FloodTimeScale: number?,
			WaterColor: Color3?,
			Bonus: number,
		},
	},
}

-- B5: rewards
Config.Rewards = {
	PerStageSurvived = 5,
	Survived = 40,
	LastStanding = 60,
	Participation = 5,
	CycloneMultiplier = 2,
}

-- B9-1: cyclone rounds
Config.Cyclone = {
	Chance = 1 / 6,
	TimeScale = 0.8, -- stages come sooner (times × this)
	ExtraLevel = 4, -- and water goes higher
	SkyTint = Color3.fromRGB(120, 130, 160),
}

-- B9-2: lobby board and safety net
Config.Lobby = {
	BoardRows = 8,
	BoardRefreshSeconds = 5,
	FallRescueDepth = 30, -- players not in the round who fall this far below the lobby are put back
}

-- Monetization. Create items in Creator Hub and paste the ids; anything with Id = 0 stays hidden.
Config.Monetization = {
	Passes = {
		DoubleCoins = { Id = 0, DisplayName = "2x Coins", Description = "Double coins from every round", Robux = 199 },
		MonsoonPass = { Id = 0, DisplayName = "Monsoon Pass+", Description = "Pass tiers 50% faster, double pass coins", Robux = 249 }, -- B61-1
	} :: { [string]: { Id: number, DisplayName: string, Description: string, Robux: number } },
	PassOrder = { "DoubleCoins", "MonsoonPass" },
	Products = {
		CoinsSmall = { Id = 0, DisplayName = "Coin Pouch", Coins = 300, Robux = 49 },
		CoinsLarge = { Id = 0, DisplayName = "Coin Chest", Coins = 2000, Robux = 249 },
	} :: { [string]: { Id: number, DisplayName: string, Coins: number, Robux: number } },
	ProductOrder = { "CoinsSmall", "CoinsLarge" },
	CoinMultiplier = 2,
	ReceiptHistory = 50,
	SaveWaitSeconds = 10,
}

-- B10-1: power-ups that appear on dry roofs during a round. Touch one to use it.
Config.PowerUps = {
	SpawnEvery = 12,
	MaxActive = 4,
	FirstAfter = 8,
	MinHeightAboveWater = 4, -- only on roofs at least this far above the water
	Lifetime = 30, -- unclaimed power-ups fade after this
	Weights = { SpeedChai = 27, SpringChappals = 22, Raincoat = 16, PaperBoat = 11, Pakora = 13, Sandbags = 11, Taaveez = 7 } :: { [string]: number },
	Order = { "SpeedChai", "SpringChappals", "Raincoat", "PaperBoat", "Pakora", "Sandbags", "Taaveez" },
	Kinds = {
		SpeedChai = { DisplayName = "Speed Chai", Seconds = 10, Color = Color3.fromRGB(200, 120, 60), WalkSpeed = 26 },
		SpringChappals = { DisplayName = "Spring Chappals", Seconds = 10, Color = Color3.fromRGB(90, 200, 120), JumpHeight = 13 },
		Raincoat = { DisplayName = "Raincoat", Seconds = 40, Color = Color3.fromRGB(255, 220, 40) }, -- blocks one lightning or hail hit
		PaperBoat = { DisplayName = "Paper Boat", Seconds = 8, Color = Color3.fromRGB(245, 245, 235) }, -- no flood damage while it lasts
		-- B38-1 hot pakoras: an instant heal that keeps whatever power-up you already have
		Pakora = { DisplayName = "Hot Pakoras", Seconds = 0, Color = Color3.fromRGB(235, 160, 40), Heal = 50 },
		-- B56-1 sandbags: drop up to 3 under your feet (E / SANDBAG button) to stand higher
		Sandbags = { DisplayName = "Sandbags", Seconds = 20, Color = Color3.fromRGB(190, 160, 110) },
		-- B68-1 lucky taaveez: instant; if you stay dry this round your round coins get +CoinBonus (keeps your power-up)
		Taaveez = { DisplayName = "Lucky Taaveez", Seconds = 0, Color = Color3.fromRGB(80, 140, 255), CoinBonus = 0.5 },
	} :: {
		[string]: {
			DisplayName: string,
			Seconds: number,
			Color: Color3,
			WalkSpeed: number?,
			JumpHeight: number?,
			Heal: number?,
			CoinBonus: number?,
		},
	},
}

-- B11-1: daily login bonus (paid on join, once per UTC day). Streak adds PerDay up to MaxDays.
Config.Daily = { Base = 25, PerDay = 10, MaxDays = 7 }
-- B56-1 sandbags (from the Sandbags power-up): each one is a block dropped under your feet that lifts you.
Config.Sandbags = { Charges = 3, Width = 4, Height = 1.6, Cooldown = 0.4, Color = Color3.fromRGB(170, 140, 95) }

-- B55-1 Golden Rain: every survival fills this server's meter; at Goal, round coins are x Multiplier for
-- everyone for Minutes, and the rain turns gold.
Config.GoldenRain = { Goal = 30, Minutes = 5, Multiplier = 2, RainColor = Color3.fromRGB(255, 215, 90) }

-- B54-1 quick chat: tap 💬 and a phrase; it shows as a speech bubble over your head for everyone.
Config.QuickChat = {
	Phrases = { "Help!", "Over here!", "Thanks!", "GG!" },
	Cooldown = 3,
}

-- B58-1 emotes, from the same 💬 popover (EMOTES swaps the phrases for these). Ids are Roblox's default R15
-- character animations; they play on your own character (character animations replicate to everyone).
-- Moving or jumping stops an emote; Loop ones also stop after LoopSeconds.
Config.Emotes = {
	List = {
		{ Name = "👋 Wave", Id = 507770239, Loop = false },
		{ Name = "👉 Point", Id = 507770453, Loop = false },
		{ Name = "🎉 Cheer", Id = 507770677, Loop = false },
		{ Name = "💃 Dance", Id = 507771019, Loop = true },
	} :: { { Name: string, Id: number, Loop: boolean } },
	LoopSeconds = 8,
	StopSpeed = 2, -- studs/s of walking that cancels an emote
}

-- B53-1 weekly challenge: one per week for everyone (weeks start Monday 00:00 UTC), counted from the same
-- stats as daily quests, with a bigger reward.
Config.Weekly = {
	Pool = {
		{ Id = "Survive25", Text = "Survive 25 rounds", Stat = "Survived", Goal = 25, Coins = 400 },
		{ Id = "Rounds40", Text = "Play 40 rounds", Stat = "Rounds", Goal = 40, Coins = 350 },
		{ Id = "Stages120", Text = "Survive 120 water rises", Stat = "Stages", Goal = 120, Coins = 450 },
		{ Id = "Power30", Text = "Grab 30 power-ups", Stat = "PowerUps", Goal = 30, Coins = 400 },
		{ Id = "Rescue10", Text = "Pull up 10 players", Stat = "Rescues", Goal = 10, Coins = 450 },
		{ Id = "Drops10", Text = "Grab 10 supply drops", Stat = "Drops", Goal = 10, Coins = 400 },
	} :: { { Id: string, Text: string, Stat: string, Goal: number, Coins: number } },
}

-- B52-1 round highlights in the feed at the end of a round.
Config.Highlights = { CloseCallHealth = 35 } -- a survivor this hurt or worse gets "Closest call"

-- B50-1 what knocked you out: shown as the summary title and in the feed. A hazard hit counts if it was
-- within RecentSeconds of going out; otherwise the flood (or a fall when your character is gone) gets the blame.
export type Cause = { Title: string, Feed: string }
Config.Causes = {
	RecentSeconds = 3,
	Kinds = {
		Flood = { Title = "Washed away", Feed = "was washed away" },
		Lightning = { Title = "Struck by lightning", Feed = "was struck by lightning" },
		Hail = { Title = "Knocked out by hail", Feed = "was knocked out by hail" },
		Signboard = { Title = "Hit by a flying sign", Feed = "was hit by a flying sign" },
		Whirlpool = { Title = "Pulled under", Feed = "was pulled under by a whirlpool" },
		LiveWire = { Title = "Zapped by a live wire", Feed = "was zapped by a live wire" },
		Monkey = { Title = "Shoved by a monkey", Feed = "was shoved off by a monkey" },
		Fell = { Title = "Fell out of town", Feed = "fell out of town" },
	} :: { [string]: Cause },
}

-- B47-1 lightning rods (Monsoon Town towers): a strike aimed within Radius studs of a rod hits the rod.
-- B66-1 coin lotuses: Count bloom in the streets AfterSeconds into a round (StreetGap studs out from a
-- building, at least BelowRoof under its roof). First touch pays Coins; the flood takes the rest.
Config.Lotus = { Count = 6, Coins = 4, AfterSeconds = 4, StreetGap = 4, BelowRoof = 6 }

-- B65-1 spectator picks: players who are out pick someone still dry; Coins if that player stays dry.
-- Picks lock when fewer than LockBelow players are left.
Config.Picks = { Coins = 10, LockBelow = 3 }

-- B64-1 buddy rounds: with MinPlayers or more in a round everyone gets a buddy (shown with an outline);
-- if both stay dry each gets Bonus coins (before the weekend / golden multipliers).
Config.Buddies = { MinPlayers = 4, Bonus = 15, Color = { 90, 230, 255 } }

Config.Rods = { Radius = 18 }

-- B46-1 boosts: bought in the shop for coins, one at a time; the power-up starts when your next round does.
Config.Boosts = {
	Order = { "SpeedChai", "SpringChappals", "Raincoat", "Sandbags" },
	Prices = { SpeedChai = 20, SpringChappals = 20, Raincoat = 35, Sandbags = 40 } :: { [string]: number },
}

-- B45-1 pull up: a dry player within Distance can hold the prompt on a swimmer to haul them out.
Config.Rescue = {
	HoldSeconds = 0.8,
	Distance = 12,
	DryMargin = 0.5, -- the rescuer's feet must be this far above the water
	Cooldown = 10, -- per rescuer
	Coins = 8,
	MaxCoinsPerRound = 24,
	CheckSeconds = 0.3,
}

-- B44-1 hill mist (Tea Gardens, during a round): thick near the ground, clearing as the camera climbs.
Config.Mist = {
	Maps = { "TeaGardens" },
	LowY = 15, -- at or below: full mist
	HighY = 55, -- at or above: clear
	LowDensity = 0.5,
	HighDensity = 0.12,
	Color = Color3.fromRGB(210, 225, 215),
}

-- B43-1 dry streak (rounds survived in a row this session): bonus coins, a 🔥 on your name tag from ShowFrom,
-- and a feed shout-out at each Announce count.
Config.DryStreak = { PerRound = 5, MaxBonus = 25, ShowFrom = 2, Announce = { 3, 5, 10, 15, 20 } }
-- B42-1 the streak calendar card: shown for Seconds; waits up to MaxWait for the lobby if you join mid-round.
Config.Calendar = { Seconds = 10, MaxWait = 240 }

-- B11-2: levels from XP earned each round.
Config.Levels = {
	BaseXP = 100,
	PerLevelXP = 50,
	MaxLevel = 50,
	PerRound = 10,
	PerStage = 5,
	SurvivedBonus = 20,
}

-- B12-1: tips for new players (shown in their first rounds).
Config.Tips = {
	ForRounds = 3,
	Lines = {
		"Water rises in stages. Climb ladders and crates to higher roofs!",
		"Red circle on the ground? Lightning is coming. Move!",
		"Glowing pickups are power-ups. A Paper Boat keeps you safe in the water!",
		"Falling? Your umbrella lets you glide down slowly.",
		"Between rounds, climb the Sky Path off the lobby for free coins!",
		"Playing with a friend gives you extra coins. Tap INVITE!",
		"See a glowing blue sheet? That's how high the water will rise. Get above it!",
		"Someone swimming near you? Hold the Pull up prompt to save them for coins!",
		"In Old Bazaar, jump on the striped awnings to bounce onto the roofs!",
		"Survive rounds in a row for a dry streak bonus!",
		"In Monsoon Town, the tower lightning rods catch any strike nearby!",
		"Got Sandbags? Jump, then press E at the top to climb higher!",
		"A roof flickering blue is about to go live. Jump to the next roof!",
		"In Fishing Harbour the wooden docks float up with the flood, until their ropes run out!",
		"Knocked out early? Grab a Second Chance before the timer runs out.",
	},
	EverySeconds = 9,
}

-- B9-3: weekly global board of wins (OrderedDataStore, resets Monday 00:00 UTC).
Config.WeeklyBoard = {
	StoreName = "BarishBashWeeklyWins_v1",
	FlushSeconds = 60,
	RefreshSeconds = 120,
	Rows = 8,
}

-- B6: data
Config.Data = {
	StoreName = "BarishBashData_v1",
	KeyPrefix = "Player_",
	StartingCoins = 0,
}

-- B7: shop. Umbrellas let you glide (fall slower while holding jump in the air).
Config.Shop = {
	RequestCooldown = 0.25,
	DealDiscount = 0.25, -- B67-1 deal of the day: this much off one umbrella, trail or pet each UTC day
	Umbrellas = {
		Plain = { DisplayName = "Plain Umbrella", Price = 0, Color = Color3.fromRGB(40, 40, 50), FallSpeed = 18 },
		Sunflower = { DisplayName = "Sunflower", Price = 150, Color = Color3.fromRGB(255, 200, 40), FallSpeed = 14 },
		Lotus = { DisplayName = "Lotus", Price = 400, Color = Color3.fromRGB(255, 120, 180), FallSpeed = 11, Level = 3 },
		Peacock = { DisplayName = "Peacock", Price = 900, Color = Color3.fromRGB(20, 140, 150), FallSpeed = 8, Level = 6 },
		Mango = { DisplayName = "Mango Leaf", Price = 1500, Color = Color3.fromRGB(110, 190, 60), FallSpeed = 7, Level = 10 },
		MonsoonGold = { DisplayName = "Monsoon Gold", Price = 2500, Color = Color3.fromRGB(240, 190, 50), FallSpeed = 6, Level = 15 },
		-- B61-1 Monsoon Pass reward: not sold
		StormCloud = { DisplayName = "Storm Cloud", Price = 0, Color = Color3.fromRGB(90, 100, 130), FallSpeed = 5, Season = true },
	} :: { [string]: { DisplayName: string, Price: number, Color: Color3, FallSpeed: number, Level: number?, Season: boolean? } },
	UmbrellaOrder = { "Plain", "Sunflower", "Lotus", "Peacock", "Mango", "MonsoonGold", "StormCloud" },
	DefaultUmbrella = "Plain",
	Trails = {
		None = { DisplayName = "No Trail", Price = 0, Color = Color3.fromRGB(255, 255, 255) },
		Raindrop = { DisplayName = "Raindrop Trail", Price = 120, Color = Color3.fromRGB(120, 190, 255) },
		Firefly = { DisplayName = "Firefly Trail", Price = 350, Color = Color3.fromRGB(230, 255, 120) },
		Rainbow = { DisplayName = "Rainbow Trail", Price = 600, Color = Color3.fromRGB(255, 120, 60) },
		Lightning = { DisplayName = "Lightning Trail", Price = 1200, Color = Color3.fromRGB(170, 200, 255), Level = 8 },
		MonsoonMist = { DisplayName = "Monsoon Mist", Price = 0, Color = Color3.fromRGB(190, 230, 240), Season = true }, -- B61-1
	} :: { [string]: { DisplayName: string, Price: number, Color: Color3, Level: number?, Season: boolean? } },
	TrailOrder = { "None", "Raindrop", "Firefly", "Rainbow", "Lightning", "MonsoonMist" },
	DefaultTrail = "None",
	-- B63-1 pets: a little friend that follows you around (cosmetic only). Shape picks the model.
	Pets = {
		None = { DisplayName = "No Pet", Price = 0, Color = Color3.fromRGB(200, 200, 200), Shape = "None" },
		Duck = { DisplayName = "Rubber Duck", Price = 300, Color = Color3.fromRGB(255, 215, 50), Shape = "Duck" },
		Frog = { DisplayName = "Monsoon Frog", Price = 600, Color = Color3.fromRGB(90, 190, 70), Shape = "Frog", Level = 3 },
		Turtle = { DisplayName = "Pond Turtle", Price = 1000, Color = Color3.fromRGB(60, 120, 70), Shape = "Turtle", Level = 6 },
		Peacock = { DisplayName = "Little Peacock", Price = 2000, Color = Color3.fromRGB(30, 110, 200), Shape = "Peacock", Level = 12 },
	} :: { [string]: { DisplayName: string, Price: number, Color: Color3, Shape: string, Level: number? } },
	PetOrder = { "None", "Duck", "Frog", "Turtle", "Peacock" },
	DefaultPet = "None",
}

-- B67-1 the items that can be the deal of the day ("Kind:Id"): everything with a price that isn't a pass reward.
function Config.DealKeys(): { string }
	local S = Config.Shop
	local keys = {}
	local lists: { { kind: string, order: { string }, items: { [string]: any } } } = {
		{ kind = "Umbrella", order = S.UmbrellaOrder, items = S.Umbrellas },
		{ kind = "Trail", order = S.TrailOrder, items = S.Trails },
		{ kind = "Pet", order = S.PetOrder, items = S.Pets },
	}
	for _, l in lists do
		for _, id in l.order do
			local item = l.items[id]
			if item and item.Price > 0 and item.Season ~= true then
				table.insert(keys, l.kind .. ":" .. id)
			end
		end
	end
	return keys
end

-- Glide (client, own character only): while airborne and holding jump with an umbrella.
Config.Glide = {
	MinHeightAboveGround = 4,
}

-- B8: UI
Config.UI = {
	MinButton = 44,
}

-- B14-1 daily quests: PerDay quests a day for each player (picked from the pool by UTC day and UserId).
-- Stat names are counted by QuestService: Rounds, Survived, Stages, PowerUps, Blocked, Votes, Obby, Drops.
Config.Quests = {
	PerDay = 3,
	Pool = {
		{ Id = "Play3", Text = "Play 3 rounds", Stat = "Rounds", Goal = 3, Coins = 40 },
		{ Id = "Play6", Text = "Play 6 rounds", Stat = "Rounds", Goal = 6, Coins = 75 },
		{ Id = "Survive2", Text = "Survive 2 rounds", Stat = "Survived", Goal = 2, Coins = 60 },
		{ Id = "Survive4", Text = "Survive 4 rounds", Stat = "Survived", Goal = 4, Coins = 100 },
		{ Id = "Stages10", Text = "Stay dry through 10 water rises", Stat = "Stages", Goal = 10, Coins = 50 },
		{ Id = "Stages20", Text = "Stay dry through 20 water rises", Stat = "Stages", Goal = 20, Coins = 90 },
		{ Id = "PowerUps3", Text = "Grab 3 power-ups", Stat = "PowerUps", Goal = 3, Coins = 45 },
		{ Id = "Blocked1", Text = "Block a hit with a Raincoat", Stat = "Blocked", Goal = 1, Coins = 50 },
		{ Id = "Vote1", Text = "Vote for a map", Stat = "Votes", Goal = 1, Coins = 20 },
		{ Id = "Obby1", Text = "Climb the Sky Path in the lobby", Stat = "Obby", Goal = 1, Coins = 30 },
		{ Id = "Drop1", Text = "Grab a supply drop", Stat = "Drops", Goal = 1, Coins = 40 },
		{ Id = "Rescue1", Text = "Pull a player out of the water", Stat = "Rescues", Goal = 1, Coins = 50 },
	} :: { { Id: string, Text: string, Stat: string, Goal: number, Coins: number } },
}

-- B32-1 AFK: no movement for this long (outside a round) = sit out the next round until you move.
Config.Afk = { Seconds = 180, MoveStuds = 2 }

-- B30-1 redeem codes (case-insensitive). Each player can use each code once. Add or retire codes here;
-- set Active = false to switch one off without forgetting who used it.
Config.Codes = {
	MONSOON = { Coins = 100, Active = true },
	STAYDRY = { Coins = 150, Active = true },
	BARISH = { Coins = 50, Active = true },
	RAINRUSH = { Coins = 150, Active = true },
} :: { [string]: { Coins: number, Active: boolean } }

-- B29-1 titles shown on the overhead name tag, by level (highest reached wins).
Config.Titles = {
	{ Level = 1, Name = "Puddle Jumper", Color = Color3.fromRGB(200, 220, 255) },
	{ Level = 5, Name = "Roof Runner", Color = Color3.fromRGB(140, 230, 160) },
	{ Level = 10, Name = "Monsoon Veteran", Color = Color3.fromRGB(110, 200, 255) },
	{ Level = 20, Name = "Storm Chaser", Color = Color3.fromRGB(255, 190, 90) },
	{ Level = 35, Name = "Cyclone Legend", Color = Color3.fromRGB(255, 120, 200) },
} :: { { Level: number, Name: string, Color: Color3 } }

-- B28-1 friends bonus: extra round coins (fraction) when a Roblox friend played the same round.
Config.Friends = { Bonus = 0.1 }

-- B27-1 supply drops: at these round times a crate parachutes onto a dry roof; first to touch it gets Coins
-- and a random power-up. A light beam marks it so everyone can race for it.
Config.SupplyDrop = {
	Times = { 50, 100 },
	Coins = 20,
	FallSeconds = 5,
	FallHeight = 70,
	MinHeightAboveWater = 6,
	Lifetime = 30,
}

-- B41-1 storm spirits: players who are out press SPIRIT (once per Cooldown each); every ChargeNeeded presses
-- (from anyone) blow a gust at GustScale strength, at most MaxPerRound a round and GapSeconds apart.
Config.Spirit = { Cooldown = 6, ChargeNeeded = 3, GustScale = 0.8, MaxPerRound = 3, GapSeconds = 20 }

-- B40-1 bouncy awnings (Old Bazaar): landing on one launches you up at Speed studs/s.
-- Rise = Speed^2 / (2 * gravity 196.2): 80 gives about 16 studs, and awnings sit 12 under their roof.
Config.Bounce = { Speed = 80, Cooldown = 0.35 } -- sound: Config.Sounds.Bounce

-- B39-1 Riverside current: swimmers above the river (parts tagged River) drift along it; foam shows the flow.
Config.River = {
	Speed = 9, -- studs/s downstream (walk speed is 16, so you can still swim across)
	Blend = 0.12, -- how strongly the push wins over your own swimming each frame
	FoamCount = 14,
	FoamSpeed = 9,
}

-- B37-1 ghost waterline: a pulsing see-through sheet where the water will reach, shown during each warning.
Config.Forecast = {
	Color = Color3.fromRGB(120, 200, 255),
	Thickness = 0.3,
	MinTransparency = 0.6,
	MaxTransparency = 0.85,
	PulseSpeed = 4,
}

-- B36-1 danger feedback on screen (client only).
Config.Danger = {
	EdgeSize = 0.18, -- fraction of the screen each edge glow covers
	WaterColor = Color3.fromRGB(40, 120, 230),
	WaterStrength = 0.55,
	PulseSpeed = 6,
	WarningText = "Get out of the water!",
	HurtColor = Color3.fromRGB(220, 30, 30),
	HurtStrength = 0.45,
	HurtStrengthLow = 0.75,
	LowHealth = 0.3, -- fraction of max health
	MinFlashDamage = 1,
	WaterFlashDamage = 5, -- while in the water only bigger hits flash (swimming ticks are about 3)
	HurtFadeSeconds = 0.6,
}

-- B34-1 Stats panel: lifetime numbers. Tracked = the counters DataService stores (quest stats count too);
-- Rows = what the panel shows, in order. Rounds/Survived/Wins/Best come from their own saved fields.
export type StatRow = { Key: string, Label: string }
Config.Stats = {
	Tracked = { "Rounds", "Survived", "Stages", "PowerUps", "Blocked", "Votes", "Obby", "Drops", "LastOneDry", "CoinsEarned", "Cheers", "Rescues", "BuddyRounds", "GoodPicks", "Lotus" },
	Rows = {
		{ Key = "Rounds", Label = "Rounds played" },
		{ Key = "Survived", Label = "Times stayed dry" },
		{ Key = "Rate", Label = "Survival rate" },
		{ Key = "LastOneDry", Label = "Last one dry" },
		{ Key = "Best", Label = "Best stages (one round)" },
		{ Key = "PowerUps", Label = "Power-ups grabbed" },
		{ Key = "Blocked", Label = "Hazards blocked" },
		{ Key = "Drops", Label = "Supply drops opened" },
		{ Key = "CoinsEarned", Label = "Coins earned" },
		{ Key = "Rescues", Label = "Players pulled up" },
		{ Key = "BuddyRounds", Label = "Dry with your buddy" },
	} :: { StatRow },
}

-- B33-1 celebration: a rainbow over the arena and confetti on survivors when a round ends; the last one dry
-- also gets a golden crown until the next round.
Config.Celebration = {
	ConfettiSeconds = 4,
	ConfettiRate = 45,
	Radius = 150, -- outer band radius, studs
	BandWidth = 4,
	Segments = 28, -- pieces per band
	BaseHeight = -20, -- the arc's centre sits below ground so its feet hide behind the walls
	Depth = -150, -- z of the arc: behind the far wall
	Transparency = 0.35,
	RainbowColors = {
		{ 230, 60, 60 },
		{ 245, 140, 40 },
		{ 250, 220, 60 },
		{ 80, 200, 90 },
		{ 60, 140, 230 },
		{ 90, 80, 200 },
		{ 160, 90, 200 },
	},
}

-- B25-1 rafts: light wooden rafts in the streets that float up with the flood.
Config.Rafts = {
	Count = 6,
	Size = 7, -- studs across
	Density = 0.3, -- water is 1: lower floats higher
	Spacing = 30, -- min distance between rafts
	Area = 110, -- placed within +-Area studs of the centre
}

-- B24-1 cheers: players who are out can cheer for someone still dry; that player gets Coins per cheer, up to
-- MaxCoinsPerRound. Each spectator can cheer once every Cooldown seconds.
Config.Cheer = { Coins = 2, MaxCoinsPerRound = 10, Cooldown = 8, FeedLines = 3, FeedSeconds = 6 }

-- B22-1 Weekend Downpour: round coins are multiplied on Saturdays and Sundays (UTC).
Config.Weekend = { Multiplier = 1.5, Days = { 6, 7 } } -- ISO weekday: 1 = Monday ... 7 = Sunday

-- B21-1 player settings (saved). Each is on/off; published as player attributes Set_<Name>.
Config.Settings = {
	Order = { "Rain", "Sounds", "Shake" },
	Defaults = { Rain = true, Sounds = true, Shake = true } :: { [string]: boolean },
	Labels = { Rain = "Rain effects", Sounds = "Sounds", Shake = "Screen flashes" } -- key kept as Shake for saved data :: { [string]: string },
}

-- B18-1 sounds. Paste audio asset ids (numbers) from the Creator Store; 0 = no sound. Played on each client.
Config.Sounds = {
	RainLoop = { Id = 0, Volume = 0.35 }, -- loops during a round
	Thunder = { Id = 0, Volume = 0.8 }, -- each lightning strike
	Wind = { Id = 0, Volume = 0.6 }, -- gust
	Hail = { Id = 0, Volume = 0.6 }, -- hailstorm starts
	Warning = { Id = 0, Volume = 0.5 }, -- "water rising" warning
	Splash = { Id = 0, Volume = 0.6 }, -- you were washed away
	Coins = { Id = 0, Volume = 0.5 }, -- round result, daily bonus, quest, Sky Path
	LevelUp = { Id = 0, Volume = 0.6 },
	PowerUp = { Id = 0, Volume = 0.5 },
	Click = { Id = 0, Volume = 0.3 }, -- vote button
	Bounce = { Id = 0, Volume = 0.6 }, -- B40-1 awning bounce (played by Bounce.client)
} :: { [string]: { Id: number, Volume: number } }

-- B17-1 Sky Path obby off the lobby: coins for reaching the goal, once per UTC day.
Config.Obby = { Coins = 30 }

-- B16-1 badges. Create each badge in Creator Hub and paste its id; badges with Id 0 are skipped.
-- B57-1 achievements: one-time coin rewards for lifetime milestones. Stat is a key of the published Stats
-- (Rounds, Survived, Wins, Best and Config.Stats.Tracked) or Streak (daily login streak). Any unlocked one can
-- be worn as a title on your name tag.
Config.Achievements = {
	Order = {
		"StillDry", "Survivor", "Unsinkable",
		"Champion", "StormKing",
		"RainRegular", "OldHand",
		"HighGround", "Collector", "UmbrellaPro",
		"Lifesaver", "CrateHunter", "Cheerleader", "DailyDrops", "BestBuddies", "FortuneTeller", "LotusPicker",
	},
	List = {
		StillDry = { Name = "Still Dry", Text = "Stay dry for a round", Stat = "Survived", Goal = 1, Coins = 50 },
		Survivor = { Name = "Monsoon Survivor", Text = "Stay dry 25 times", Stat = "Survived", Goal = 25, Coins = 300 },
		Unsinkable = { Name = "Unsinkable", Text = "Stay dry 100 times", Stat = "Survived", Goal = 100, Coins = 1000 },
		Champion = { Name = "Champion", Text = "Win a round", Stat = "Wins", Goal = 1, Coins = 100 },
		StormKing = { Name = "Storm King", Text = "Win 25 rounds", Stat = "Wins", Goal = 25, Coins = 800 },
		RainRegular = { Name = "Rain Regular", Text = "Play 50 rounds", Stat = "Rounds", Goal = 50, Coins = 200 },
		OldHand = { Name = "Old Hand", Text = "Play 250 rounds", Stat = "Rounds", Goal = 250, Coins = 800 },
		HighGround = { Name = "High Ground", Text = "Outlast all 6 floods in one round", Stat = "Best", Goal = 6, Coins = 300 },
		Collector = { Name = "Collector", Text = "Grab 50 power-ups", Stat = "PowerUps", Goal = 50, Coins = 200 },
		UmbrellaPro = { Name = "Umbrella Pro", Text = "Block 25 hazards", Stat = "Blocked", Goal = 25, Coins = 250 },
		Lifesaver = { Name = "Lifesaver", Text = "Pull up 10 players", Stat = "Rescues", Goal = 10, Coins = 300 },
		CrateHunter = { Name = "Crate Hunter", Text = "Open 10 supply drops", Stat = "Drops", Goal = 10, Coins = 200 },
		Cheerleader = { Name = "Cheerleader", Text = "Cheer 25 times", Stat = "Cheers", Goal = 25, Coins = 150 },
		DailyDrops = { Name = "Daily Drops", Text = "Reach a 7-day login streak", Stat = "Streak", Goal = 7, Coins = 300 },
		LotusPicker = { Name = "Lotus Picker", Text = "Grab 50 coin lotuses", Stat = "Lotus", Goal = 50, Coins = 250 },
		FortuneTeller = { Name = "Fortune Teller", Text = "Pick 10 players who stayed dry", Stat = "GoodPicks", Goal = 10, Coins = 200 },
		BestBuddies = { Name = "Best Buddies", Text = "Stay dry with your buddy 10 times", Stat = "BuddyRounds", Goal = 10, Coins = 250 },
	} :: { [string]: { Name: string, Text: string, Stat: string, Goal: number, Coins: number } },
	TitleColor = Color3.fromRGB(255, 205, 90), -- a worn achievement title on the name tag
}

-- B59-1 Second Chance: when you are knocked out, a card offers one revive this round for a few seconds.
-- You land on a roof well above the water. Pay with coins, or Robux once ProductId is set (0 hides that button).
Config.SecondChance = {
	Coins = 150,
	ProductId = 0, -- developer product id
	Robux = 25, -- shown on the button; the real price is set on the product
	RefundCoins = 300, -- if a Robux purchase arrives after the window closed
	WindowSeconds = 10,
	MinAboveWater = 8, -- landing roofs must be this far above the water
	NotInFinale = true, -- no revives during the Final Downpour
}

-- B61-1 Monsoon Pass: a 4-week season (starts Monday 00:00 UTC). All XP you earn also fills the pass; each
-- tier pays at once. Tier 10 and 20 give items you can't buy (coins instead if you already have them).
-- Monsoon Pass+ (game pass Config.Monetization.Passes.MonsoonPass) fills it 50% faster and doubles its coins.
Config.Season = {
	Weeks = 4,
	TierXP = 100,
	PlusXP = 1.5,
	PlusCoins = 2,
	DuplicateCoins = 500,
	Tiers = {
		{ Coins = 40 }, { Coins = 50 }, { Coins = 60 }, { Coins = 70 }, { Coins = 150 },
		{ Coins = 80 }, { Coins = 90 }, { Coins = 100 }, { Coins = 110 }, { Kind = "Trail", Id = "MonsoonMist" },
		{ Coins = 120 }, { Coins = 130 }, { Coins = 140 }, { Coins = 150 }, { Coins = 300 },
		{ Coins = 160 }, { Coins = 170 }, { Coins = 180 }, { Coins = 200 }, { Kind = "Umbrella", Id = "StormCloud" },
	} :: { { Coins: number?, Kind: string?, Id: string? } },
}

Config.Badges = {
	FirstRound = { Id = 0, Name = "First Drops" }, -- play a round
	FirstDry = { Id = 0, Name = "Still Dry" }, -- survive a round
	LastOneDry = { Id = 0, Name = "Last One Dry" }, -- be the last survivor (2+ players)
	CycloneSurvivor = { Id = 0, Name = "Cyclone Survivor" }, -- survive a cyclone round
	NightOwl = { Id = 0, Name = "Night Owl" }, -- survive a Night Storm
	Level10 = { Id = 0, Name = "Monsoon Veteran" }, -- reach level 10
	Streak7 = { Id = 0, Name = "Every Day It Rains" }, -- 7-day login streak
	Lifeguard = { Id = 0, Name = "Lifeguard" }, -- B48-1 pull someone out of the water
	HotStreak = { Id = 0, Name = "Hot Streak" }, -- B48-1 survive 5 rounds in a row
	StormSpirit = { Id = 0, Name = "Storm Spirit" }, -- B48-1 help send a spirit gust
	FlashFlood = { Id = 0, Name = "Flash Flood Survivor" }, -- B48-1 survive a Flash Flood
} :: { [string]: { Id: number, Name: string } }

-- B13-1 map rotation: the maps live in ServerStorage.Maps (tools/gen_town.py). Players vote during the lobby.
-- B62-1 Fishing Harbour docks float up with the water (Offset studs above it) until they reach RiseUntil.
Config.Docks = { Offset = 0.7, RiseUntil = 30 }

Config.Maps = {
	Order = { "MonsoonTown", "OldBazaar", "Riverside", "TeaGardens", "Harbour", "NeonMarket", "MangoOrchard" },
	Display = {
		MonsoonTown = "Monsoon Town",
		OldBazaar = "Old Bazaar",
		Riverside = "Riverside",
		TeaGardens = "Tea Gardens",
		Harbour = "Fishing Harbour",
		NeonMarket = "Neon Market",
		MangoOrchard = "Mango Orchard",
	},
	Options = 3, -- maps offered in each vote (the HUD has 3 buttons)
	Default = "MonsoonTown",
	ArenaName = "Arena",
	VoteCloseSeconds = 3, -- votes lock this long before the round starts
}

-- Playtime gifts (PlaytimeService): coins after this many minutes in one visit, plus one favourite reminder.
Config.PlaytimeGifts = {
	Steps = {
		{ Minutes = 5, Coins = 20 },
		{ Minutes = 10, Coins = 30 },
		{ Minutes = 20, Coins = 50 },
		{ Minutes = 30, Coins = 75 },
		{ Minutes = 45, Coins = 100 },
		{ Minutes = 60, Coins = 150 },
	},
	FavouriteReminderMinutes = 8,
}

return Config
