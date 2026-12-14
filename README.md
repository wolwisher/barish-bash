# Barish Bash!

An original Roblox survival party game: a monsoon floods a rooftop town. Each round the water rises in 6
stages; climb ladders, crates and roofs, dodge lightning and hail, and ride out gusts. Stay dry until the storm
passes to win coins for umbrellas (they let you glide) and trails. Plan: [docs/PLAN.md](docs/PLAN.md).

## Layout

| Studio location | Source | What |
|---|---|---|
| `ReplicatedStorage.Shared` | `src/shared` | `Config` (every number) and `Rules` (pure round, water, damage, reward rules) |
| `ReplicatedStorage.Remotes` | project file | `RoundEvents` (server → clients), `ShopRequest` |
| `ServerScriptService.Server` | `src/server` | `RoundService`, `FloodService`, `HazardService`, `DataService`, `ShopService`, `CosmeticService` |
| `ServerStorage.Debug` | project file | `SkipIntermission`, `ForceCyclone`, `ForceModifier`, `RunSelfTest` |
| `StarterPlayer.StarterPlayerScripts.Client` | `src/client` | HUD and shop, weather, glide, spectate |
| `StarterGui.HUD` / `Shop` | `src/gui` (made by `tools/gen_gui.py`) | Layouts |
| `Workspace.Town` | `src/map/Town.model.json` (made by `tools/gen_town.py`) | 36 buildings, 4 towers, lobby, edge walls |

## Stories done
- **B1-1 / B1-2** Lobby, intermission, round and results loop. A round ends when the storm passes, or early when one player is left (if it started with 2+).
- **B2-1** Generated town with roofs from 8 to 62 studs, ladders on every building, crate stairs on low ones and 72-stud towers.
- **B3-1 / B3-2** Terrain-water flood in 6 stages with a warning before each rise. Swimming hurts a little and going under hurts a lot (server height check).
- **B4-1 / B4-2** Lightning (red warning circles near players, then strikes), hail (falling ice) and gusts (push everyone one way).
- **B5-1 / B5-2** Coins for each stage survived, surviving, and being last one dry. Eliminated players spectate (< and >).
- **B6-1** ProfileStore data: coins, wins, rounds, umbrellas, trails. leaderstats shows Wins and Coins.
- **B7-1** Shop: 4 umbrellas (lower glide fall speed = better) and 3 trails. Auto-glide while falling (GLIDE on/off button).
- **B8-1** All buttons ≥ 44 px on a 667×375 phone (`tools/check_ui.py`).
- **B9-2** Lobby board: driest players in the server (wins this session / all time). Players who fall off the lobby are put back.
- Monetization: a 2x Coins pass and coin packs (ProcessReceipt with a saved purchase-id history). Hidden until ids are set; see [docs/LAUNCH_CHECKLIST.md](docs/LAUNCH_CHECKLIST.md).
- **B10-1** Power-ups on dry roofs: Speed Chai (fast for 10 s), Spring Chappals (high jumps for 10 s), Raincoat (blocks the next lightning or hail hit).
- **B10-2** Rope bridges between nearby roofs (14 in the current town).
- **B11-1** Daily login bonus: 25 coins, +10 per streak day up to 7 days.
- **B11-2** Levels from round XP (level bar on the HUD). Lotus umbrella unlocks at Lv 3, Peacock at Lv 6.
- **B12-1** Tips at the bottom of the screen during a new player's first 3 rounds.
- **B13-1** Four maps (top-down previews in docs/maps/, drawn by `tools/preview_maps.py`) (Monsoon Town, Old Bazaar, Riverside with a river and long bridges, Tea Gardens: a terraced hill) in ServerStorage.Maps. Each vote offers 3 of them, never the map just played. Vote buttons appear on the right during the lobby; the winning map is loaded into Workspace.Arena 3 s before the round.
- **B14-1** Daily quests: 3 a day per player (play rounds, survive, stay dry through rises, grab power-ups, block a hit, vote). Coins are paid the moment one is done. QUESTS button on the HUD.
- **B10-3** Paper Boat power-up: 8 s of no flood damage, with a paper boat welded around your feet.
- **B15-1** Round modifiers: some normal rounds become a Night Storm (dark, more lightning), Hail Day or Windy Day (stronger gusts). Survivors get a small bonus.
- **B16-1** Badges (first round, first survival, last one dry, cyclone survivor, night owl, level 10, 7-day streak). Ids go in `Config.Badges`; see docs/LAUNCH_CHECKLIST.md.
- **B17-1** Sky Path: a short obby off the west side of the lobby. The gold Goal pays 30 coins once a day (and counts for a quest). Falling off just puts you back on the lobby.
- **B18-1** Sound hooks: rain loop, thunder, wind, hail, warning, splash, coins, level up, power-up, click. Silent until audio ids are pasted into `Config.Sounds`.
- **B19-1** INVITE button (Roblox invite prompt; hidden during rounds and where invites aren't allowed).
- **B20-1** Round summary panel after each round: result, map and round type, water rises survived, coins (with any bonus) and XP.
- **B21-1** Settings (gear button, top right): rain effects, sounds and lightning flash on/off, saved with your data.
- **B22-1** Weekend Downpour: round coins x1.5 on Saturdays and Sundays (UTC), shown in the lobby and on the round summary.
- **B23-1** Personal best (water rises survived in one round), shown on the round summary with NEW BEST!
- **B24-1** Event feed (top right: who was washed away, who cheered) and cheers: while spectating, press CHEER! to give the player you watch +2 coins (up to 10 a round, one cheer every 8 s).
- **B25-1** Rafts: 6 light wooden rafts start in the streets each round and float up with the flood, a second chance for anyone caught low.
- **B26-1** Welcome card for new players (what to do in four lines) and a big 3-2-1 countdown before each drop.
- **B27-1** Supply drops: at 0:50 and 1:40 into a round a crate parachutes onto a dry roof under a light beam. First to touch it gets 20 coins and a random power-up.
- **B28-1** Friends bonus: +10% round coins when a Roblox friend played the same round (shown on the summary).
- **B29-1** Overhead name tag with level and title (Puddle Jumper → Roof Runner → Monsoon Veteran → Storm Chaser → Cyclone Legend).
- **B30-1** Redeem codes in the Settings panel (each once per player): MONSOON, STAYDRY, BARISH to start. Add more in `Config.Codes`.
- **B31-1** Flying signboard hazard: a red line marks its path for 2 s, then a tumbling shop sign sweeps across at a player's height (30 damage; a Raincoat blocks it). More common on Windy Days.
- **B32-1** AFK filter: a player who hasn't moved for 3 minutes in the lobby sits out rounds (HUD says "You're AFK") until they move again, so the arena isn't full of idle bodies.
- **B33-1** Celebration: when anyone survives, the rain stops, a rainbow arcs over the arena and survivors burst with confetti; the last one dry wears a glowing golden crown until the next round.
- **B34-1** Stats panel: the 📊 button (next to ⚙) shows lifetime numbers: rounds, times dry, survival rate, last-one-dry wins, best round, power-ups, hazards blocked, supply drops, coins earned and cheers given. Every quest stat is saved as a lifetime stat too.
- **B35-1** Flash Flood modifier: the river bursts its banks, so every rise comes 25% sooner and the water runs muddy brown, but hazards fall less often (+15 coins for staying dry).
- **B36-1** Danger feedback: the screen edges pulse blue with a "Get out of the water!" warning while you are in the flood, and flash red when you get hurt (deeper red at low health). Small swimming ticks don't flash, so it never strobes.
- **B37-1** Ghost waterline: during each "Water rising!" warning a pulsing see-through sheet shows exactly where the water will reach, and the HUD reads e.g. "Water 14 → 24". Also fixed the HUD rise countdown in Flash Flood rounds (server and HUD now share `Rules.RoundStages`).
- **B38-1** Hot Pakoras power-up: an instant +50 health that stacks with whatever power-up you already have (can also come out of supply drops).
- **B39-1** Riverside current: once the flood covers the river, swimmers above it are carried downstream (you can still swim across) and white foam drifts along the surface to show the flow.
- **B40-1** Bouncy awnings (Old Bazaar): 15 striped market canopies hang 12 studs under their shop roofs; land on one and it launches you up onto the roof. A fast early-round route before the water covers them. `check_town.py` checks they never cut into buildings, crates, ladders or bridges.
- **B41-1** Storm spirits: players who are out get a SPIRIT button next to CHEER. Every 3 presses (from anyone, 6 s cooldown each) blow a gust across the arena at 80% strength, up to 3 per round and 20 s apart. The feed names the spirits who did it.
- **B42-1** Daily streak calendar: when the daily bonus is paid, a card shows the week of your streak: collected days ticked, today's reward popping, and the bigger rewards still to come. It waits for the lobby (and the Welcome card) and closes itself at the countdown.
- **B43-1** Dry streak: survive rounds in a row this session for +5 coins per round after the first (up to +25). From 2 in a row your name tag shows 🔥N, the round summary shows the streak, and the feed calls out 3, 5, 10, 15 and 20 in a row.
- **B44-1** Hill mist (Tea Gardens): during a round, mist lies thick over the low terraces and clears as you climb, so the view from the top is the reward.
- **B45-1** Pull up: anyone swimming gets a "Pull up" prompt (F / tap and hold) that dry players within 12 studs can use to haul them up beside them. The rescuer earns 8 coins (24 a round max, 10 s cooldown) and a lifetime "Players pulled up" stat, there is a new daily quest for it, and the feed shows every rescue.
- **B46-1** Shop boosts: spend coins on a Speed Chai (20), Spring Chappals (20), Raincoat (35) or Sandbags (40) boost that starts your next round with that power-up. One at a time, so coins always have a use.
- **B47-1** Lightning rods (Monsoon Town): the four central towers carry metal rods. Any strike aimed within 18 studs of one crackles harmlessly down the rod, so the tower tops are safe from lightning (but not from hail, gusts or signs).
- **B48-1** Four more badges (ids 0 until created): Lifeguard (first rescue), Hot Streak (5 rounds dry in a row), Storm Spirit (help send a spirit gust), Flash Flood Survivor.
- Accessibility: the "Screen flashes" setting (was "Lightning flash") now also stops the red hurt flash and the pulsing of the water glow and ghost waterline.
- **B49-1** Whirlpool hazard: once the streets are flooded, a swirling vortex opens in the water. Swimmers within 16 studs are dragged around and in, and the dark eye hurts (25/s). Swim away, climb out, or ride a Paper Boat. Flash Flood rounds get more of them.
- **B50-1** Knock-out causes: the banner, round summary and feed say what got you (struck by lightning, knocked out by hail, hit by a flying sign, pulled under, washed away, fell out of town), so players learn what to avoid.
- **B51-1** Final Downpour: the last 25 seconds of every round bring the heaviest rain, a darker sky and a hazard every 4 to 7 seconds, so rounds end with a bang instead of a timer.
- **B52-1** Round highlights: at the end of a round the feed calls out the highest perch, the closest call (a survivor on 35 health or less) and the round's top lifeguard.
- **B53-1** Weekly challenge: one big goal per week, the same for everyone (e.g. "Survive 25 rounds", "Pull up 10 players"), worth 350 to 450 coins. It shows as a gold row under the daily quests with days left, and resets Monday 00:00 UTC.
- **B54-1** Quick chat: the 💬 button (top right) offers "Help!", "Over here!", "Thanks!" and "GG!", shown as speech bubbles over your head for everyone. Made for phones; only fixed phrases are sent, so there is nothing to filter.
- **B55-1** Golden Rain: every survival fills this server's Golden meter (shown in the lobby). At 30, Golden Rain falls for 5 minutes: double round coins for everyone, and the rain turns gold.
- **B56-1** Sandbags power-up: 3 sandbags for 20 s. Press E (or tap SANDBAG) to drop one under your feet and stand on it; jump and drop at the top of the jump to climb higher. The server checks every bag has room, and bags are cleared after the round.
- **B57-1** Achievements: tap 🏆 in the Stats panel for 14 lifetime milestones (stay dry, wins, rounds, outlasting every flood, power-ups, blocks, rescues, drops, cheers, a 7-day streak) with progress bars. Each pays coins once. WEAR an unlocked one to show it as a gold title on your name tag. List in `Config.Achievements`.
- **B58-1** Emotes: in the 💬 popover, tap 🕺 EMOTES for Wave, Point, Cheer and Dance (R15 avatars). Everyone sees them; walking or jumping stops one. Ids in `Config.Emotes`.
- **B59-1** Second Chance: knocked out mid-round? A card offers one revive for 10 s: 150 coins, or Robux once `Config.SecondChance.ProductId` is set. You land on a roof well above the water and everyone sees "💫 X got a second chance!". Once per round, not in the Final Downpour; if a Robux purchase lands too late you get 300 coins instead.
- **B60-1** Live wire hazard: a power line falls onto a roof someone is standing on. It flickers blue for 3 s, then sparks for 6 s and hurts anyone on it, so jump to the next roof. It only happens while at least 4 other roofs are dry. More common in a Night Storm.
- **B61-1** Monsoon Pass: a 4-week season. All XP you earn also fills 20 pass tiers that pay at once: coins, plus a Monsoon Mist trail at tier 10 and a Storm Cloud umbrella at tier 20 (not sold in the shop). Open it with PASS in the Quests panel. Monsoon Pass+ (game pass, hidden until its id is set) fills it 50% faster and doubles pass coins. Tune in `Config.Season`.
- **B62-1** Fishing Harbour, a fifth map: four wooden docks on the open lots float up with the flood (until their ropes run out at 30 studs) and a striped lighthouse is the highest roof. Preview in [docs/maps/Harbour.png](docs/maps/Harbour.png).
- **B63-1** Pets: buy a Rubber Duck, Monsoon Frog, Pond Turtle or Little Peacock in the shop and it follows you around (cosmetic; it never blocks or pushes you). Built from plain parts, so no assets are needed. List in `Config.Shop.Pets`.
- **B64-1** Buddy rounds: with 4 or more players, everyone is paired with a random buddy at the start of a round. Your buddy has a blue outline you can see through walls and a 🤝 BUDDY tag. If you both stay dry you each get +15 coins. A new stat and the Best Buddies achievement count these rounds.
- **B65-1** Spectator picks: once you're out (or while you wait in the lobby), tap PICK on the spectate bar to back the player you're watching. You can change your pick until only 2 players are left. If your pick stays dry you get +10 coins, and the Fortune Teller achievement counts good picks.
- **B66-1** Coin lotuses: a few seconds into each round, 6 glowing pink lotuses bloom down in the streets. The first player to touch one gets +4 coins, but they're low and the water is coming, and the flood takes any that are left. The Lotus Picker achievement counts them.
- **B67-1** Deal of the day: each UTC day one umbrella, trail or pet is ⭐ featured at the top of the shop at 25% off. It's the same item for everyone, the server charges the sale price, and pass rewards are never picked.
- **B68-1** Lucky Taaveez: a new blue power-up you pick up and use straight away. If you stay dry that round your round coins get +50% (shown as 🧿lucky in the results). It doesn't replace the power-up you already have.
- **B69-1** Monkey raid: a grey langur jumps onto a roof someone is standing on, bounces at the edge for 2 s, then bounds across. Anyone it passes gets shoved (maybe off the roof!) and loses their timed power-up ("🐒 The monkey stole your Speed Chai!"). Being shoved into the flood counts as "Shoved by a monkey".
- More shop items: Mango Leaf (Lv 10) and Monsoon Gold (Lv 15) umbrellas; Firefly and Lightning (Lv 8) trails.
- **B9-3** Weekly global board of wins in the lobby (resets Monday 00:00 UTC).
- **B9-1** Cyclone rounds (1 in 6): water comes sooner and goes higher, double coins.

## Offline checks
Run every check (map generation, build, type check, unit and config tests, map/UI/name checks) with:

```bash
tools/check_all.sh path/to/folder/with/rojo-luau-luau-lsp
```

## Testing in Studio
1. Open `BarishBash.rbxlx` (or `rojo serve` + the Rojo plugin).
2. Test → Clients and Servers → 2 players → Start (or just Play to test alone).
3. Server command bar:

```lua
game.ServerStorage.Debug.SkipIntermission:Fire()
```

```lua
game.ServerStorage.Debug.ForceCyclone:Fire()
game.ServerStorage.Debug.ForceModifier:Fire("NightStorm") -- or "HailDay", "WindyDay", "FlashFlood"
```

```lua
game.ServerStorage.Debug.RunSelfTest:Fire()
```

Saving in Studio needs *Game Settings → Security → Enable Studio Access to API Services*.

## Building and checking offline

```bash
rojo build default.project.json -o BarishBash.rbxlx
```

```bash
luau tests/run.luau
```

```bash
python3 tools/check_ui.py
```

```bash
python3 tools/check_names.py
```

```bash
python3 tools/check_town.py
```

## Third-party
`src/server/Vendor/ProfileStore.luau` — ProfileStore by MadStudio, Apache 2.0 (`third_party/ProfileStore`).

## License
MIT, see [LICENSE](LICENSE). The vendored ProfileStore library (third_party/ProfileStore, src/server/Vendor) keeps its own Apache 2.0 licence.
