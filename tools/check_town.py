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
    # Crates and ladders must not sink into any building (AABB overlap deeper than 0.6 studs).
    boxes = []
    for b in next(c for c in m["children"] if c["name"] == "Houses")["children"]:
        kids = {k["name"]: k["properties"] for k in b["children"]}
        boxes.append((b["name"], kids["Building"]["Position"], kids["Building"]["Size"]))
    def overlap(p1, s1, p2, s2):
        return all(min(p1[i] + s1[i] / 2, p2[i] + s2[i] / 2) - max(p1[i] - s1[i] / 2, p2[i] - s2[i] / 2) > 0.6 for i in range(3))
    for b in next(c for c in m["children"] if c["name"] == "Houses")["children"]:
        for k in b["children"]:
            if k["name"].startswith("Crate") or k["name"] == "Ladder":
                for other, bp, bs in boxes:
                    if overlap(k["properties"]["Position"], k["properties"]["Size"], bp, bs):
                        problems.append(f"{map_name}/{b['name']}/{k['name']} sinks into {other}")
    # B40-1 awnings: clear of every building, crate and ladder (not counting their own wall)...
    solids = []
    for b in next(c for c in m["children"] if c["name"] == "Houses")["children"]:
        for k in b["children"]:
            if k["name"] in ("Building", "Ladder") or k["name"].startswith("Crate") or k["name"] == "Awning":
                solids.append((b["name"], k["name"], k["properties"]["Position"], k["properties"]["Size"]))
    awnings = [(bn, p, s) for bn, kn, p, s in solids if kn == "Awning"]
    for bn, ap, asz in awnings:
        for on, kn, p, s in solids:
            if (on, kn) == (bn, "Awning") or (on == bn and kn == "Building"):
                continue
            if overlap(ap, asz, p, s):
                problems.append(f"{map_name}/{bn}/Awning hits {on}/{kn}")
        if not 3 <= ap[1] <= 30:
            problems.append(f"{map_name}/{bn}/Awning height {ap[1]}")
    # ...and of every bridge plank (sampled along the plank, 1.5 studs of clearance).
    for br in next(c for c in m["children"] if c["name"] == "Bridges")["children"]:
        plank = br["children"][0]["properties"]
        cf = plank["CFrame"]["CFrame"]
        (cx, cy, cz), rot = cf["position"], cf["orientation"]
        f = (-rot[0][2], -rot[1][2], -rot[2][2])
        half = plank["Size"][2] / 2
        for bn, ap, asz in awnings:
            for t in range(-10, 11):
                q = [(cx, cy, cz)[i] + f[i] * half * t / 10 for i in range(3)]
                if all(abs(q[i] - ap[i]) < asz[i] / 2 + 1.5 for i in range(3)):
                    problems.append(f"{map_name}/{bn}/Awning hits {br['name']}")
                    break
    total_awnings = len(awnings)
    if map_name == "OldBazaar" and total_awnings < 6:
        problems.append(f"OldBazaar has only {total_awnings} awnings")
    # Both ends of every bridge plank must rest on a roof edge (within 1.5 studs, at roof height).
    tops = []
    for b in next(c for c in m["children"] if c["name"] == "Houses")["children"]:
        kids = {k["name"]: k["properties"] for k in b["children"]}
        (bx, _, bz), (sx, sy, sz) = kids["Building"]["Position"], kids["Building"]["Size"]
        tops.append((bx, bz, sx / 2 + 0.5, sy + 1))
    for br in next(c for c in m["children"] if c["name"] == "Bridges")["children"]:
        plank = br["children"][0]["properties"]
        cf = plank["CFrame"]["CFrame"]
        (cx, cy, cz), rot = cf["position"], cf["orientation"]
        f = (-rot[0][2], -rot[1][2], -rot[2][2])
        half = plank["Size"][2] / 2
        for sgn in (-1, 1):
            ex, ey, ez = cx + sgn * f[0] * half, cy + sgn * f[1] * half, cz + sgn * f[2] * half
            if not any(abs(ex - tx) <= r + 1.5 and abs(ez - tz) <= r + 1.5 and abs(ey - ty) <= 1.5 for tx, tz, r, ty in tops):
                problems.append(f"{map_name}/{br['name']}: an end is not on a roof ({ex:.1f}, {ey:.1f}, {ez:.1f})")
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
# Sky Path: each jump (edge to edge) at most 5.5 studs across and 2.5 up, so a normal jump makes it.
lobby = next(c for c in town["children"] if c["name"] == "Lobby")
sky = next((c for c in lobby["children"] if c["name"] == "SkyPath"), None)
if not sky:
    problems.append("lobby has no SkyPath")
else:
    steps = [c["properties"] for c in sky["children"] if c["name"].startswith("Step") or c["name"] == "Goal"]
    floor = lobby["children"][0]["properties"]
    chain = [floor] + steps
    for a, b in zip(chain, chain[1:]):
        gaps = [max(0.0, abs(a["Position"][i] - b["Position"][i]) - (a["Size"][i] + b["Size"][i]) / 2) for i in (0, 2)]
        across = (gaps[0] ** 2 + gaps[1] ** 2) ** 0.5
        up = (b["Position"][1] + b["Size"][1] / 2) - (a["Position"][1] + a["Size"][1] / 2)
        if across > 5.5 or up > 2.5:
            problems.append(f"Sky Path jump to {b['Position']} too hard: {across:.1f} across, {up:.1f} up")
    print(f"Sky Path: {len(steps)} pads checked")
if lobby_y < max(levels) + extra + 50:
    problems.append("lobby too low")
for p in problems:
    print("PROBLEM:", p)
print(f"Town check: {len(maps)} maps, {total} roofs, {len(problems)} problems")
sys.exit(1 if problems else 0)
