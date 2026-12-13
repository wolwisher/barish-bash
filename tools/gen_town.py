#!/usr/bin/env python3
"""Generates src/map/Town.model.json: a 6x6 rooftop town for the flood, four tall towers in the middle,
a lobby platform in the sky and invisible walls around the edge. Every building has a ladder (TrussPart,
climbable) and low roofs get crate stairs, so there is always a way up.
Re-run after changing the numbers:  python3 tools/gen_town.py"""
import json, os, random

COLS = ROWS = 6
FOOT = 20            # building footprint
STREET = 14
HEIGHTS = [8, 12, 16, 20, 26, 32, 38, 44, 50, 56, 62]
TOWER_H = 72         # above the highest water (54, or 58 in a cyclone round)
LOBBY_Y = 160
SEED = 11
COLORS = [[0.93, 0.62, 0.48], [0.98, 0.83, 0.5], [0.62, 0.8, 0.9], [0.76, 0.88, 0.62],
          [0.9, 0.7, 0.85], [0.85, 0.85, 0.78], [0.7, 0.72, 0.92], [0.95, 0.76, 0.55]]

def v3(x, y, z): return [round(x, 3), round(y, 3), round(z, 3)]
def part(name, size, pos, color, material="SmoothPlastic", cls="Part", extra=None, tags=None, attrs=None):
    props = {"Anchored": True, "Size": v3(*size), "Position": v3(*pos), "Color": color, "Material": material,
             "TopSurface": "Smooth", "BottomSurface": "Smooth"}
    if extra: props.update(extra)
    if tags: props["Tags"] = tags
    node = {"name": name, "className": cls, "properties": props}
    if attrs: node["attributes"] = attrs
    return node

rng = random.Random(SEED)
pitch = FOOT + STREET
buildings = []
heights = [rng.choice(HEIGHTS) for _ in range(COLS * ROWS)]
# Make sure there are enough high roofs to survive late stages.
for k in rng.sample(range(COLS * ROWS), 6):
    heights[k] = max(heights[k], 56 + 6 * (k % 2))
idx = 0
for j in range(ROWS):
    for i in range(COLS):
        h = heights[idx]; idx += 1
        bx = (i - (COLS - 1) / 2) * pitch
        bz = (j - (ROWS - 1) / 2) * pitch
        color = COLORS[idx % len(COLORS)]
        is_tower = i in (2, 3) and j in (2, 3)
        if is_tower:
            h = TOWER_H
        kids = [
            part("Building", (FOOT, h, FOOT), (bx, h / 2, bz), [0.55, 0.5, 0.6] if is_tower else color, "Brick"),
            part("Roof", (FOOT + 1, 1, FOOT + 1), (bx, h + 0.5, bz), [0.82, 0.8, 0.76], "Concrete", tags=["Roof"]),
        ]
        # Ladder on a side facing a street; side alternates so streets get variety.
        side = (i + j) % 4
        off = FOOT / 2 + 1
        lx, lz = [(0, -off), (off, 0), (0, off), (-off, 0)][side]
        kids.append(part("Ladder", (2, h + 2, 2), (bx + lx, (h + 2) / 2, bz + lz), [0.45, 0.32, 0.22], "Wood", cls="TrussPart"))
        # Crate stairs for roofs up to 20 high: steps of 4 studs, next to the ladder.
        if h <= 20 and not is_tower:
            steps = int(h // 4)
            for s in range(steps):
                sx = bx + lx + (3 + s * 3 if lz != 0 else 0)
                sz = bz + lz + (3 + s * 3 if lx != 0 else 0)
                top = (steps - s) * 4  # tallest next to the ladder and roof, stepping down outward
                kids.append(part(f"Crate{s+1}", (3, top, 3), (sx, top / 2, sz), [0.62, 0.45, 0.26], "WoodPlanks"))
        buildings.append({"name": f"House{idx:02d}" if not is_tower else f"Tower{idx:02d}", "className": "Model", "children": kids})

# B10-2 rope bridges: planks between neighbouring roofs whose heights are close, so players can cross
# without going down to the water. Each is a sloped plank with two thin rope rails.
import math
bridges = []
grid = {}
for k, b in enumerate(buildings):
    i, j = k % COLS, k // COLS
    size = b["children"][0]["properties"]["Size"]
    pos = b["children"][0]["properties"]["Position"]
    grid[(i, j)] = (pos[0], size[1] + 1, pos[2])  # x, roof top, z
def plank(name, a, b, width, thick, color, material):
    dx, dy, dz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    f = [dx / length, dy / length, dz / length]           # forward (the plank's -Z axis)
    up = [0, 1, 0]
    r = [f[1] * up[2] - f[2] * up[1], f[2] * up[0] - f[0] * up[2], f[0] * up[1] - f[1] * up[0]]  # right = f x up
    rl = math.sqrt(sum(c * c for c in r)); r = [c / rl for c in r]
    u = [r[1] * f[2] - r[2] * f[1], r[2] * f[0] - r[0] * f[2], r[0] * f[1] - r[1] * f[0]]      # up = r x f
    back = [-c for c in f]                                 # +Z axis points backwards
    rot = [[r[0], u[0], back[0]], [r[1], u[1], back[1]], [r[2], u[2], back[2]]]
    mid = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2]
    return {"name": name, "className": "Part", "properties": {
        "Anchored": True, "Size": v3(width, thick, length), "Color": color, "Material": material,
        "TopSurface": "Smooth", "BottomSurface": "Smooth",
        "CFrame": {"CFrame": {"position": v3(*mid), "orientation": [[round(c, 5) for c in row] for row in rot]}}}}
edge = FOOT / 2 + 0.5
n = 0
for (i, j), (x, top, z) in sorted(grid.items()):
    for di, dj in ((1, 0), (0, 1)):
        other = grid.get((i + di, j + dj))
        if not other or top < 12 or other[1] < 12 or abs(top - other[1]) > 8 or rng.random() > 0.5:
            continue
        ox, otop, oz = other
        a = (x + di * edge, top, z + dj * edge)
        b = (ox - di * edge, otop, oz - dj * edge)
        n += 1
        kids = [plank("Plank", a, b, 3, 0.5, [0.55, 0.4, 0.25], "WoodPlanks")]
        side = (dj, 0, di)  # perpendicular to the bridge, horizontal
        for k, sgn in (("RopeL", 1), ("RopeR", -1)):
            ra = (a[0] + side[0] * 1.6 * sgn, a[1] + 2.2, a[2] + side[2] * 1.6 * sgn)
            rb = (b[0] + side[0] * 1.6 * sgn, b[1] + 2.2, b[2] + side[2] * 1.6 * sgn)
            rope = plank(k, ra, rb, 0.2, 0.2, [0.75, 0.65, 0.45], "Fabric")
            rope["properties"]["CanCollide"] = False
            kids.append(rope)
        bridges.append({"name": f"Bridge{n:02d}", "className": "Model", "children": kids})

half = COLS * pitch / 2 + 20
walls = []
for name, size, pos in (
    ("WallN", (half * 2, 240, 2), (0, 120, -half)), ("WallS", (half * 2, 240, 2), (0, 120, half)),
    ("WallW", (2, 240, half * 2), (-half, 120, 0)), ("WallE", (2, 240, half * 2), (half, 120, 0)),
):
    walls.append(part(name, size, pos, [1, 1, 1], extra={"Transparency": 1, "CanQuery": False}))

lobby = {"name": "Lobby", "className": "Model", "children": [
    part("Floor", (44, 2, 44), (0, LOBBY_Y, 0), [0.35, 0.65, 0.9], "SmoothPlastic"),
    {"name": "Spawn", "className": "SpawnLocation", "properties": {
        "Anchored": True, "Size": v3(10, 1, 10), "Position": v3(0, LOBBY_Y + 1.5, 0), "Neutral": True,
        "Duration": 0, "Color": [1, 0.85, 0.3], "Material": "Neon", "TopSurface": "Smooth"}},
    part("RailN", (44, 5, 1), (0, LOBBY_Y + 3.5, -22), [0.9, 0.9, 0.95], extra={"Transparency": 0.5}),
    part("RailS", (44, 5, 1), (0, LOBBY_Y + 3.5, 22), [0.9, 0.9, 0.95], extra={"Transparency": 0.5}),
    part("RailW", (1, 5, 44), (-22, LOBBY_Y + 3.5, 0), [0.9, 0.9, 0.95], extra={"Transparency": 0.5}),
    part("RailE", (1, 5, 44), (22, LOBBY_Y + 3.5, 0), [0.9, 0.9, 0.95], extra={"Transparency": 0.5}),
    part("Board", (20, 12, 1), (0, LOBBY_Y + 9, -21), [0.12, 0.12, 0.18]),
    part("WeeklyBoard", (1, 12, 20), (21, LOBBY_Y + 9, 0), [0.1, 0.14, 0.22]),
]}

town = {"className": "Folder", "children": [
    part("Ground", (half * 2 + 40, 1, half * 2 + 40), (0, -0.5, 0), [0.4, 0.55, 0.3], "Grass"),
    part("Streets", (COLS * pitch + STREET, 0.2, ROWS * pitch + STREET), (0, 0.1, 0), [0.3, 0.3, 0.34], "Asphalt"),
    {"name": "Houses", "className": "Folder", "children": buildings},
    {"name": "Walls", "className": "Folder", "children": walls},
    {"name": "Bridges", "className": "Folder", "children": bridges},
    lobby,
]}
out = os.path.join(os.path.dirname(__file__), "..", "src", "map", "Town.model.json")
with open(out, "w") as f:
    json.dump(town, f, indent=1)
tall = sum(1 for b in buildings if b["children"][0]["properties"]["Size"][1] >= 58)
print(f"wrote {out}: {len(buildings)} buildings, {tall} at 58+ studs, {len(bridges)} bridges, half-size {half}")
