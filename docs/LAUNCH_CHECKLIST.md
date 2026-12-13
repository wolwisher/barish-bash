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
| `Products.CoinsSmall` | Developer product | 49 |
| `Products.CoinsLarge` | Developer product | 249 |

## Sounds
Add rain, thunder and splash sounds from the Creator Store and put their ids in a script if you want audio
(none are bundled, as only the owner can choose licensed audio).

## Store page
Icon, thumbnails and a short trailer of a cyclone round; fill in the maturity questionnaire.
