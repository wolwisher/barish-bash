# Launch checklist (owner tasks)

## Before testing with friends
- Publish the place (File → Publish to Roblox), then turn on Game Settings → Security → Enable Studio Access to API Services, so data saves.
- Set `Config.Round.MinPlayers` to 2 for live servers (it is 1 so you can test alone).
- Playtest a few rounds and tune `Config.Flood` (stage times and levels), `Config.Hazards` and `Config.Rewards`.

## Monetization
Create each item in Creator Hub → your game → Monetization, then paste its id into `Config.Monetization`.

| Config key | Type | Suggested price |
|---|---|---|
| `Passes.DoubleCoins` | Game pass | 199 |
| `Passes.MonsoonPass` (B61-1) | Game pass "Monsoon Pass+" | 249 |
| `Products.CoinsSmall` | Developer product | 49 |
| `Products.CoinsLarge` | Developer product | 249 |
| `Config.SecondChance.ProductId` (B59-1) | Developer product "Second Chance" | 25 |

## Badges
Create each badge in Creator Hub → your game → Badges (an icon is required), then paste its id into
`Config.Badges`. A badge with id 0 is simply not awarded.

| Config key | Name | Awarded for |
|---|---|---|
| `FirstRound` | First Drops | playing a round |
| `FirstDry` | Still Dry | surviving a round |
| `LastOneDry` | Last One Dry | last survivor with 2+ players |
| `CycloneSurvivor` | Cyclone Survivor | surviving a cyclone round |
| `NightOwl` | Night Owl | surviving a Night Storm |
| `Level10` | Monsoon Veteran | reaching level 10 |
| `Streak7` | Every Day It Rains | a 7-day login streak |

## Sounds
The game is silent until you add audio. Pick sounds in the Creator Store (Toolbox → Audio) and paste each id
into `Config.Sounds` (none are bundled, as only the owner can choose licensed audio):
RainLoop (looped during a round), Thunder, Wind, Hail, Warning, Splash, Coins, LevelUp, PowerUp, Click.

## Codes
Starter codes are MONSOON (100), STAYDRY (150) and BARISH (50). Post new ones on your socials and add them to
`Config.Codes`; set `Active = false` to retire one.

## Store page
Icon, thumbnails and a short trailer of a cyclone round; fill in the maturity questionnaire.
