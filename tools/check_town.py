#!/usr/bin/env python3
"""Checks the town against the flood plan in Config.luau: at every stage (normal and cyclone) enough roofs
stay dry, every building has a ladder, and the lobby is far above the highest water.
Run after gen_town.py:  python3 tools/check_town.py"""
import json, os, re, sys

root = os.path.join(os.path.dirname(__file__), "..")
town = json.load(open(os.path.join(root, "src", "map", "Town.model.json")))
maps_dir = os.path.join(root, "src", "maps")
maps = {f[:-11]: json.load(open(os.path.join(maps_dir, f))) for f in sorted(os.listdir(maps_dir)) if f.endswith(".model.json")}
config = open(os.path.join(root, "src", "shared", "Config.luau")).read()
levels = [int(x) for x in re.findall(r"\{ Time = [\d.]+, Level = (\d+) \}", config)]
extra = int(re.search(r"ExtraLevel = (\d+)", config).group(1))

problems = []
for name in re.findall(r'"(\w+)"', re.search(r"Order = \{([^}]*)\}", config[config.index("Config.Maps"):]).group(1)):
    if name not in maps:
        problems.append(f"Config.Maps lists {name} but src/maps has no such map")
lobby_y = next(c for c in town["children"] if c["name"] == "Lobby")["children"][0]["properties"]["Position"][1]

MIN_DRY, HALF = 4, 122
total = 0
for map_name, m in maps.items():
    roofs, fair = [], 0
    for b in next(c for c in m["children"] if c["name"] == "Houses")["children"]:
        kids = {k["name"]: k for k in b["children"]}
        h = kids["Building"]["properties"]["Size"][1]
        x, _, z = kids["Building"]["properties"]["Position"]
        roofs.append(h + 1)
        fair += 8 <= h + 1 <= 40
        if "Ladder" not in kids:
            problems.append(f"{map_name}/{b['name']} has no ladder")
        if max(abs(x), abs(z)) + kids["Building"]["properties"]["Size"][0] / 2 > HALF - 2:
            problems.append(f"{map_name}/{b['name']} is outside the walls")
    if fair < 4:
        problems.append(f"{map_name}: only {fair} fair drop roofs")
    total += len(roofs)
    print(f"{map_name}: {len(roofs)} roofs, {fair} fair drop roofs")
    for label, add in (("normal", 0), ("cyclone", extra)):
        for i, level in enumerate(levels, 1):
            water = level + add
            dry = sum(1 for top in roofs if top > water + 1)
            if i == len(levels):
                print(f"  {label:8} final stage: water {water:3}  dry roofs {dry:2}")
            if dry < MIN_DRY:
                problems.append(f"{map_name} {label} stage {i}: only {dry} dry roofs")
if lobby_y < max(levels) + extra + 50:
    problems.append("lobby too low")
for p in problems:
    print("PROBLEM:", p)
print(f"Town check: {len(maps)} maps, {total} roofs, {len(problems)} problems")
sys.exit(1 if problems else 0)
