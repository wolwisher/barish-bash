# Progress and project memory

## Status (2026-12-13)
- Started on its own after Bo Kata! was finished (the owner asked for a new game once that one was done and tested).
- Done: B1-1, B1-2, B2-1, B3-1, B3-2, B4-1, B4-2, B5-1, B5-2, B6-1, B7-1, B8-1, B9-1, B9-2, in-Studio self-test, monetization (2x Coins pass, coin packs; needs ids), B9-3, B10-1, B10-2, B11-1, B11-2, B12-1.
- Next: sounds (need audio asset IDs from the owner), playtest tuning, a weekly global board.
- Not tested in a live Studio session yet: built, type-checked, unit-tested and map-checked offline only.

## Decisions
- Water is Terrain water (FillBlock every 0.2 studs of rise), so players can swim to a ladder. A plain part
  can't be swum in, and the first version would have drowned anyone who dropped to the street.
- Damage is a server height check every 0.25 s (feet under = 12/s, head under = 40/s), not Touched events.
- Gust push and umbrella glide run on each client for its own character (characters are client-owned). They
  are effects and perks; coins only come from the server's round results.
- Lightning targets land near (not on) random alive players, so strikes matter but can be dodged.
- Power-up effects are set on the server (Humanoid WalkSpeed / JumpHeight replicate). Hazards go through
  PowerUpService.HazardDamage so a Raincoat can block one hit; flood damage can't be blocked.
- Daily bonus is paid when data loads (ProgressService), not on a button, so it can't be farmed.
- Win = survived the round (or last one dry). Rewards: Rules.Reward (unit-tested).
- No GitHub remote: committed locally; backups are zipped to the owner.

## Tooling used offline
- Rojo 7.4.4, luau-lsp analyze (clean), `luau tests/run.luau` (45 tests),
  `tools/check_ui.py`, `tools/check_names.py`, `tools/check_town.py` (dry roofs at every stage).
