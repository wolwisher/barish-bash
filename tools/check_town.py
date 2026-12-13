#!/usr/bin/env python3
"""Checks the town against the flood plan in Config.luau: at every stage (normal and cyclone) enough roofs
stay dry, every building has a ladder, and the lobby is far above the highest water.
Run after gen_town.py:  python3 tools/check_town.py"""
import json, os, re, sys

root = os.path.join(os.path.dirname(__file__), "..")
town = json.load(open(os.path.join(root, "src", "map", "Town.model.json")))
config = open(os.path.join(root, "src", "shared", "Config.luau")).read()
levels = [int(x) for x in re.findall(r"\{ Time = [\d.]+, Level = (\d+) \}", config)]
extra = int(re.search(r"ExtraLevel = (\d+)", config).group(1))

roofs, problems = [], []
for b in next(c for c in town["children"] if c["name"] == "Houses")["children"]:
    kids = {k["name"]: k for k in b["children"]}
    h = kids["Building"]["properties"]["Size"][1]
    roofs.append(h + 1)
    if "Ladder" not in kids:
        problems.append(f"{b['name']} has no ladder")
lobby_y = next(c for c in town["children"] if c["name"] == "Lobby")["children"][0]["properties"]["Position"][1]

MIN_DRY = 4
for label, add in (("normal", 0), ("cyclone", extra)):
    for i, level in enumerate(levels, 1):
        water = level + add
        dry = sum(1 for top in roofs if top > water + 1)
        print(f"{label:8} stage {i}: water {water:3}  dry roofs {dry:2}")
        if dry < MIN_DRY:
            problems.append(f"{label} stage {i}: only {dry} dry roofs")
if lobby_y < max(levels) + extra + 50:
    problems.append("lobby too low")
for p in problems:
    print("PROBLEM:", p)
print(f"Town check: {len(roofs)} roofs, {len(problems)} problems")
sys.exit(1 if problems else 0)
