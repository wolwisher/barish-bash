# Barish Bash! — plan

An original Roblox survival party game. A monsoon floods a rooftop town. Every round the water rises in
stages; players climb crates, ladders and roofs to stay dry, dodge lightning and hail, and ride out gusts.
Whoever is still dry when the storm passes wins coins, spent on umbrellas (they let you glide) and trails.

Rounds are short (about 3 minutes), easy to understand on a phone, and fun with 2–20 players.

## Core loop
1. Lobby (floating platform above the town). Intermission countdown.
2. Round: everyone drops onto the town. Water rises in 6 stages, with a warning before each.
   Weather hazards every 15–25 s. Touching the water hurts, and staying in it eliminates you.
3. Results: survivors get coins (more for the last one standing). Eliminated players spectate.

## Epics and stories

| ID | Epic | Story | Done when | Release |
|---|---|---|---|---|
| B1-1 | Rounds | As a player, I want a lobby and an intermission countdown so I know when the round starts | Phases Lobby → Round → Results loop on the server, shown on the HUD | MVP |
| B1-2 | Rounds | As a player, I want the round to end when the storm passes or only one player is left | Round ends by time, or early when 1 is left (if it started with 2+) | MVP |
| B2-1 | Town | As a player, I want a town with roofs at many heights and ways to climb | Generated town with ladders, crate stairs and towers | MVP |
| B3-1 | Flood | As a player, I want the water to rise in stages with a warning | 6 stages, 5 s warning banner, smooth rise | MVP |
| B3-2 | Flood | As a player, I want the water to hurt so climbing matters | Server checks height; damage per second; eliminated when health is 0 | MVP |
| B4-1 | Weather | As a player, I want lightning strikes with a visible warning circle | Marked circle 3 s, then a strike that damages anyone inside | MVP |
| B4-2 | Weather | As a player, I want hail and gusts to keep me moving | Hailstones fall on random roofs; gusts push everyone one way | MVP |
| B5-1 | Rewards | As a survivor, I want coins for surviving and for each stage I lasted | Coins paid on the server at round end | MVP |
| B5-2 | Rewards | As an eliminated player, I want to spectate so I still watch the end | Camera follows an alive player; tap to switch | MVP |
| B6-1 | Data | As a player, I want my coins, wins and items saved | ProfileStore save; leaderstats Wins and Coins | MVP |
| B7-1 | Shop | As a player, I want umbrellas that let me glide and trails to show off | Shop with coin prices; equip; glide slows falling | MVP |
| B8-1 | UI | As a phone player, I want big, clear buttons | All buttons ≥ 44 px on a 667×375 screen | MVP |
| B9-1 | Events | As a player, I want a rare Cyclone round with faster water and double coins | 1 in 6 rounds; announced at start | v1.1 |
| B9-3 | Social | As a competitor, I want a weekly global board of wins | OrderedDataStore per week, board in the lobby | v1.1 |
| B10-1 | Power-ups | As a player, I want power-ups on roofs (Speed Chai, Spring Chappals, Raincoat) | Spawn on dry roofs; touch to use; Raincoat blocks one hazard hit | v1.1 |
| B10-2 | Town | As a player, I want rope bridges between nearby roofs | Generated planks with rope rails between close roofs | v1.1 |
| B11-1 | Retention | As a player, I want a daily login bonus that grows with my streak | Paid once per UTC day; streak up to 7 days | v1.1 |
| B11-2 | Progression | As a player, I want levels so I see progress and unlock better umbrellas | XP each round; Lotus at Lv 3, Peacock at Lv 6 | v1.1 |
| B12-1 | Onboarding | As a new player, I want tips during my first rounds | Tips for the first 3 rounds | v1.1 |
| B13-1 | Maps | As a player, I want different towns and a say in which one we play | 3 maps (Monsoon Town, Old Bazaar, Riverside); vote in the lobby, most votes wins, ties random | v1.2 |
| B13-2 | Maps | As a regular, I want the vote to offer variety | 4th map (Tea Gardens hill); each vote offers 3 random maps, not the last one played | v1.2 |
| B14-1 | Retention | As a player, I want daily quests so each day has a small goal | 3 quests a day from a pool of 9; coins paid when done; QUESTS panel with progress bars | v1.2 |
| B10-3 | Power-ups | As a player caught low, I want a Paper Boat so the water can't hurt me for a moment | Paper Boat power-up: 8 s with no flood damage, boat model at the feet | v1.2 |
| B15-1 | Variety | As a player, I want rounds to feel different | Night Storm / Hail Day / Windy Day modifiers change the hazard mix, gaps and time of day; survivor bonus | v1.2 |
| B16-1 | Badges | As a player, I want badges for milestones | 7 badges; ids in Config, skipped while 0 | v1.2 |
| B17-1 | Lobby | As a player waiting for the next round, I want something to do | Sky Path obby off the lobby, daily coin reward, quest | v1.2 |
| B18-1 | Audio | As a player, I want to hear the storm | Sound hooks for every round event; ids in Config.Sounds | v1.2 |
| B19-1 | Social | As a player, I want to invite friends easily | INVITE button using the Roblox invite prompt | v1.2 |
| B20-1 | Results | As a player, I want to see how my round went | Summary panel in the Results phase: result, map, rises survived, coins, XP | v1.2 |
| B21-1 | Comfort | As a player on a slow phone, I want to turn effects off | Settings panel: rain, sounds, lightning flash; saved | v1.2 |
| B22-1 | Events | As a player, I want a reason to come back at weekends | Round coins x1.5 Sat/Sun UTC; lobby notice | v1.2 |
| B23-1 | Progress | As a player, I want to beat my own record | Best rises survived saved; NEW BEST! on the summary | v1.2 |
| B24-1 | Social | As a player who is out, I want to help my friends | Event feed; CHEER! button while spectating gives coins (capped); server-checked | v1.2 |
| B25-1 | Flood | As a player caught low, I want a way to survive | Floating rafts in the streets rise with the water | v1.2 |
| B26-1 | Onboarding | As a new player, I want to know what to do at once | Welcome card until the first round; 3-2-1 countdown | v1.2 |
| B27-1 | Rounds | As a player, I want a reason to race across roofs | Two supply drops a round: coins + random power-up for the first to grab it; quest | v1.2 |
| B28-1 | Social | As a player, I want playing with friends to pay off | +10% round coins with a friend in the round | v1.2 |
| B29-1 | Status | As a player, I want others to see how far I've come | Name tag with level and a title that changes with level | v1.2 |
| B30-1 | Community | As a fan, I want codes from the game's socials | Codes box in Settings; once per player; server-checked | v1.2 |
| B31-1 | Hazards | As a player, I want new dangers to dodge | Flying signboard with a warning line; Windy Day favours it | v1.2 |
| B32-1 | Rounds | As a player, I want rounds to be with people who are actually playing | Idle 3 min outside a round = AFK, skipped by round start until they move | v1.2 |
| B33-1 | Results | As a winner, I want a moment of glory | Rainbow + clear sky at Results, confetti on survivors, crown for the last one dry | v1.2 |
| B34-1 | Progress | As a player, I want to see how far I have come | 📊 Stats panel with 10 saved lifetime numbers; quest stats double as lifetime stats | v1.2 |
| B35-1 | Modifiers | As a player, I want rounds to feel different | Flash Flood: rises 25% sooner, muddy water, fewer hazards, +15 coins | v1.2 |
| B36-1 | Feel | As a player, I want to feel the danger | Blue pulsing edges + warning while in water; red flash on damage | v1.2 |
| B37-1 | Clarity | As a player, I want to know how high to climb | Ghost waterline at the next level during warnings; HUD shows the target level | v1.2 |
| B38-1 | Power-ups | As a player, I want a way to recover after a close call | Hot Pakoras: instant +50 health, keeps the current power-up | v1.2 |
| B39-1 | Maps | As a player, I want each map to play differently | Riverside river current pushes swimmers downstream; drifting foam shows it | v1.2 |
| B40-1 | Maps | As a player, I want each map to play differently | Old Bazaar bouncy awnings launch you onto roofs | v1.2 |
| B41-1 | Spectating | As a player who is out, I want to still play a part | SPIRIT button: pooled presses send a weaker gust at the survivors (capped, spaced) | v1.2 |
| B42-1 | Retention | As a player, I want a reason to come back tomorrow | 7-day streak calendar card on the daily bonus | v1.2 |
| B43-1 | Rewards | As a good player, I want to be rewarded for consistency | Session dry streak: bonus coins, 🔥 on name tag, feed shout-outs | v1.2 |
| B44-1 | Maps | As a player, I want each map to feel different | Tea Gardens mist: thick low down, clear up high | v1.2 |
| B45-1 | Teamwork | As a player, I want to help others survive | Pull-up prompt on swimmers; coins, stat, quest and feed for rescuers | v1.2 |
| B46-1 | Economy | As a player, I want something to spend coins on every round | Shop boosts: queue one power-up for your next round | v1.2 |
| B47-1 | Maps | As a player, I want each map to play differently | Monsoon Town tower lightning rods ground nearby strikes | v1.2 |
| B48-1 | Badges | As a player, I want recognition for the new things I do | Lifeguard, Hot Streak, Storm Spirit, Flash Flood Survivor | v1.2 |
| B49-1 | Hazards | As a player, I want staying in the water to be risky | Whirlpool: drags swimmers in, eye hurts; needs flooded streets | v1.2 |
| B50-1 | Clarity | As a player, I want to know what knocked me out | Cause on the banner, summary title and feed | v1.2 |
| B51-1 | Pacing | As a player, I want rounds to end with a climax | Final Downpour: last 25 s, heavy rain, hazards every 4-7 s | v1.2 |
| B52-1 | Social | As a player, I want my moments noticed | Feed highlights: highest perch, closest call, top lifeguard | v1.2 |
| B53-1 | Retention | As a regular, I want a bigger goal than daily quests | Weekly challenge (same for everyone), gold row in the Quests panel | v1.2 |
| B54-1 | Social | As a phone player, I want to talk without typing | 💬 quick chat: 4 fixed phrases as speech bubbles | v1.2 |
| B55-1 | Social | As a server, we want a goal to reach together | Golden meter fills with survivals; Golden Rain = x2 coins for 5 min | v1.2 |
| B56-1 | Power-ups | As a player, I want to build my way out of trouble | Sandbags: 3 placeable blocks that lift you, server-validated | v1.2 |
| B57-1 | Progression | As a player, I want long-term goals and something to show off | 14 achievements with progress; each pays once; wear one as a name-tag title | v1.2 |
| B58-1 | Social | As a player, I want to wave, cheer and dance with others without typing | 4 emotes in the quick-chat popover; movement cancels | v1.2 |
| B59-1 | Monetization | As a player, I want one more go after a bad fall | Revive once per round within 10 s for coins or Robux; lands above water; server-checked | v1.2 |
| B60-1 | Hazards | As a player, I want hazards that make me move between roofs | Live wire: warned, then damaging roof; only with 4+ other dry roofs | v1.2 |
| B61-1 | Progression | As a player, I want a season track with rewards I can't buy | 20-tier, 4-week pass from XP; exclusive trail and umbrella; optional Pass+ | v1.2 |
| B62-1 | Maps | As a player, I want a new map with its own trick | Fishing Harbour: floating docks rise with the water to a limit; lighthouse; passes the town check | v1.2 |
| B63-1 | Cosmetics | As a player, I want a pet that follows me | 4 pets in the shop; smooth follow; cosmetic only; saved and equipped like umbrellas | v1.2 |
| B64-1 | Social | As a player, I want a reason to help one stranger each round | Random buddy pairs with 4+ players; outline and tag; +15 coins each when both stay dry | v1.2 |
| B65-1 | Social | As a spectator, I want something to do after I'm out | PICK a player still dry; changeable until 2 are left; +10 coins if they survive; server-checked | v1.2 |
| B66-1 | Risk and reward | As a player, I want a reason to leave the roofs early | 6 street lotuses per round, +4 coins each, gone when flooded; server-checked touch | v1.2 |
| B67-1 | Shop | As a player, I want a daily deal so the shop feels fresh | One cosmetic per UTC day at 25% off, the same for everyone, priced on the server | v1.2 |
| B68-1 | Power-ups | As a player, I want a power-up that rewards surviving | Lucky Taaveez: instant, +50% round coins if you stay dry; keeps your current power-up | v1.2 |
| B69-1 | Hazards | As a player, I want a hazard that's funny as well as dangerous | Monkey raid: warned, crosses an occupied roof, shoves and steals timed power-ups; server-checked, client-applied push | v1.2 |
| B7-2 | Shop | As a long-time player, I want new things to work towards | 2 high-level umbrellas, 2 new trails (one level-gated) | v1.2 |
| B9-2 | Social | As a player, I want a server leaderboard of wins this session and all-time | leaderstats + board in the lobby | v1.1 |

## Server authority
The server owns rounds, water height, hazards, damage, elimination and coins. Clients only send shop requests
and "switch spectate target". Umbrella glide and gust pushes are applied by each client to its own
character, as Roblox characters are client-owned. They are perks and effects, not a way to win coins.

## Building it
Rojo project (`default.project.json`), the same layout and offline tools as Bo Kata!. All numbers are in
`src/shared/Config.luau`. Pure rules (round phases, water plan, rewards, hazard picks) are in shared modules
with unit tests in `tests/run.luau`.
