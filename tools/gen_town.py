#!/usr/bin/env python3
"""Generates the world:
  src/map/Town.model.json        ground, edge walls and the lobby in the sky (always in Workspace)
  src/maps/<Map>.model.json      the round maps (in ServerStorage.Maps; RoundService loads the voted one)
Every building has a ladder (TrussPart, climbable); low roofs get crate stairs; close roofs get rope bridges;
tall towers stay above the highest water. Re-run after changing the numbers:  python3 tools/gen_town.py"""
import json, math, os, random

ROOT = os.path.join(os.path.dirname(__file__), "..")
HALF = 122           # edge walls at +-HALF; every map must fit inside
LOBBY_Y = 160
COLORS = [[0.93, 0.62, 0.48], [0.98, 0.83, 0.5], [0.62, 0.8, 0.9], [0.76, 0.88, 0.62],
          [0.9, 0.7, 0.85], [0.85, 0.85, 0.78], [0.7, 0.72, 0.92], [0.95, 0.76, 0.55]]

MAPS = [
    # name, seed, grid, footprint, street, heights, tower cells, tower height, empty lots, look
    dict(name="MonsoonTown", display="Monsoon Town", seed=11, grid=6, foot=20, street=14,
         heights=[8, 12, 16, 20, 26, 32, 38, 44, 50, 56, 62], towers=[(2, 2), (2, 3), (3, 2), (3, 3)], tower_h=72,
         empty=0, rods=True, roof=[0.82, 0.8, 0.76], tower_color=[0.55, 0.5, 0.6]),
    dict(name="OldBazaar", display="Old Bazaar", seed=23, grid=7, foot=16, street=12,
         heights=[8, 10, 12, 16, 20, 24, 28, 34, 40, 48, 56, 62], towers=[(3, 3), (1, 5), (5, 1)], tower_h=74,
         empty=0, awnings=True, roof=[0.85, 0.72, 0.55], tower_color=[0.78, 0.62, 0.42]),
    dict(name="Riverside", display="Riverside", seed=37, grid=7, foot=20, street=10,
         heights=[10, 14, 20, 28, 36, 44, 52, 60, 64], towers=[(0, 0), (6, 6)], tower_h=76,
         empty=0, river=3, bridge_chance=0.75, roof=[0.7, 0.78, 0.82], tower_color=[0.45, 0.55, 0.62]),
    # Few, wide buildings far apart, joined by many bridges: more running across roofs, less climbing.
    dict(name="TeaGardens", display="Tea Gardens", seed=53, grid=5, foot=28, street=16,
         heights=[12, 18, 24, 30, 38, 46, 54, 60], towers=[(2, 2)], tower_h=80,
         empty=0, bridge_chance=0.9, max_rise=12, hill=[[26, 30, 34, 38], [60, 62, 64]], roof=[0.55, 0.72, 0.45], tower_color=[0.42, 0.55, 0.38]),
    # B62-1 fishing harbour: empty lots hold wooden docks that float up with the flood (DockService) until their
    # ropes run out; a lighthouse in one corner is the highest roof.
    dict(name="Harbour", display="Fishing Harbour", seed=71, grid=6, foot=18, street=14,
         heights=[8, 10, 14, 18, 22, 28, 34, 40, 48, 56, 62], towers=[(5, 0)], tower_h=82,
         empty=4, docks=True, lighthouse=True, roof=[0.62, 0.42, 0.32], tower_color=[0.95, 0.95, 0.95]),
    # Neon Market: a tight night bazaar of tall shops with glowing signs (decoration) and lightning rods on
    # the towers. Narrow streets and many bridges make it a fast rooftop-running map.
    dict(name="NeonMarket", display="Neon Market", seed=89, grid=7, foot=16, street=10,
         heights=[12, 16, 20, 26, 32, 40, 48, 56, 62], towers=[(1, 1), (5, 5), (1, 5), (5, 1)], tower_h=78,
         empty=0, rods=True, signs=True, bridge_chance=0.8, roof=[0.3, 0.3, 0.36], tower_color=[0.25, 0.25, 0.35]),
    # Mango Orchard: a village on a hill. Empty lots hold mango trees: climb the trunk (TrussPart) and stand
    # on the round canopy, a safe spot above the early water.
    dict(name="MangoOrchard", display="Mango Orchard", seed=97, grid=6, foot=18, street=16,
         heights=[8, 12, 16, 20, 26, 32], towers=[(2, 3)], tower_h=76, empty=6, trees=True, bridge_chance=0.7,
         hill=[[10, 14, 18, 24], [34, 44, 56, 60], [58, 62, 64]], roof=[0.75, 0.45, 0.3], tower_color=[0.85, 0.75, 0.55]),
]
SIGN_COLORS = [[1, 0.2, 0.6], [0.2, 0.9, 1], [1, 0.85, 0.2], [0.5, 1, 0.3], [0.75, 0.4, 1]]

AWNING_COLORS = [[0.85, 0.2, 0.2], [0.95, 0.55, 0.1], [0.1, 0.6, 0.6], [0.8, 0.2, 0.55], [0.95, 0.8, 0.15]]

def v3(x, y, z): return [round(x, 3), round(y, 3), round(z, 3)]
def part(name, size, pos, color, material="SmoothPlastic", cls="Part", extra=None, tags=None):
    props = {"Anchored": True, "Size": v3(*size), "Position": v3(*pos), "Color": color, "Material": material,
             "TopSurface": "Smooth", "BottomSurface": "Smooth"}
    if extra: props.update(extra)
    if props.get("CanCollide") is False: props["CastShadow"] = False   # decoration: no shadow (cheaper on phones)
    if tags: props["Tags"] = tags
    return {"name": name, "className": cls, "properties": props}

def plank(name, a, b, width, thick, color, material):
    """A part from point a to point b (its -Z axis points from a to b)."""
    dx, dy, dz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    f = [dx / length, dy / length, dz / length]
    r = [-f[2], 0, f[0]]                       # f x up, up = (0, 1, 0)
    rl = math.sqrt(r[0] ** 2 + r[2] ** 2); r = [r[0] / rl, 0, r[2] / rl]
    u = [r[1] * f[2] - r[2] * f[1], r[2] * f[0] - r[0] * f[2], r[0] * f[1] - r[1] * f[0]]
    back = [-c for c in f]
    rot = [[r[0], u[0], back[0]], [r[1], u[1], back[1]], [r[2], u[2], back[2]]]
    mid = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2]
    return {"name": name, "className": "Part", "properties": {
        "Anchored": True, "Size": v3(width, thick, length), "Color": color, "Material": material,
        "TopSurface": "Smooth", "BottomSurface": "Smooth",
        "CFrame": {"CFrame": {"position": v3(*mid), "orientation": [[round(c, 5) for c in row] for row in rot]}}}}

def build_map(m):
    rng = random.Random(m["seed"])
    n, foot, street = m["grid"], m["foot"], m["street"]
    pitch = foot + street
    # outermost wall + ladder and crate stairs (they can run up to ~6 studs past a corner)
    assert (n - 1) / 2 * pitch + foot / 2 + 8 < HALF - 2, m["name"] + " does not fit inside the walls"
    cells = [(i, j) for j in range(n) for i in range(n)]
    river = m.get("river")
    empty = set(rng.sample([c for c in cells if c not in m["towers"] and c[0] != river], m["empty"]))
    if river is not None:
        empty |= {c for c in cells if c[0] == river}   # a river runs down this column
    heights = {c: rng.choice(m["heights"]) for c in cells}
    if "hill" in m:   # terraces: rings around the centre get higher towards the middle
        mid = (n - 1) / 2
        for c in cells:
            ring = int(max(abs(c[0] - mid), abs(c[1] - mid)))
            heights[c] = rng.choice(m["hill"][min(len(m["hill"]) - 1, int(mid) - ring)])
    else:
        for c in rng.sample([c for c in cells if c not in m["towers"] and c not in empty], 6):
            heights[c] = max(heights[c], 56 + 6 * (c[0] % 2))   # enough high roofs for late stages
    buildings, grid = [], {}
    for idx, (i, j) in enumerate(cells, 1):
        if (i, j) in empty:
            continue
        is_tower = (i, j) in m["towers"]
        h = m["tower_h"] if is_tower else heights[(i, j)]
        bx, bz = (i - (n - 1) / 2) * pitch, (j - (n - 1) / 2) * pitch
        color = m["tower_color"] if is_tower else COLORS[idx % len(COLORS)]
        kids = [
            part("Building", (foot, h, foot), (bx, h / 2, bz), color, "Brick"),
            part("Roof", (foot + 1, 1, foot + 1), (bx, h + 0.5, bz), m["roof"], "Concrete", tags=["Roof"]),
        ]
        side = (i + j) % 4
        off = foot / 2 + 1
        lx, lz = [(0, -off), (off, 0), (0, off), (-off, 0)][side]
        kids.append(part("Ladder", (2, h + 2, 2), (bx + lx, (h + 2) / 2, bz + lz), [0.45, 0.32, 0.22], "Wood", cls="TrussPart"))
        if h <= 24 and not is_tower:
            steps = int(h // 4)
            for s in range(steps):
                sx = bx + lx + (3 + s * 3 if lz != 0 else 0)
                sz = bz + lz + (3 + s * 3 if lx != 0 else 0)
                top = (steps - s) * 4   # tallest next to the ladder and roof, stepping down outward
                kids.append(part(f"Crate{s+1}", (3, top, 3), (sx, top / 2, sz), [0.62, 0.45, 0.26], "WoodPlanks"))
        # B47-1 lightning rods on the towers (Monsoon Town): strikes near a rod hit the rod instead.
        if m.get("rods") and is_tower:
            kids.append(part("LightningRod", (0.6, 8, 0.6), (bx, h + 1 + 4, bz), [0.75, 0.75, 0.8], "Metal",
                             extra={"CanCollide": False}, tags=["LightningRod"]))
        # B40-1 bouncy market awnings (Old Bazaar): on the wall opposite the ladder, 12 studs under the roof;
        # tagged Bouncer, Bounce.client launches you up onto the roof.
        if m.get("awnings") and not is_tower and 14 <= h <= 30:
            ay = max(4, h - 12)
            depth, length = 5, foot * 0.7
            nx, nz = (-lx / off, -lz / off)   # outward normal of the opposite wall
            cx, cz = bx + nx * (foot / 2 + depth / 2), bz + nz * (foot / 2 + depth / 2)
            size = (depth, 0.6, length) if nx != 0 else (length, 0.6, depth)
            kids.append(part("Awning", size, (cx, ay, cz), AWNING_COLORS[idx % len(AWNING_COLORS)], "Fabric",
                             tags=["Bouncer"]))
        # Neon Market glowing shop signs on two walls (decoration only, not solid)
        if m.get("signs") and not is_tower and h >= 16:
            for k, (sx, sz) in enumerate(((0, -1), (0, 1))):
                if (lx, lz) == (sx * off, sz * off):
                    continue
                sy = min(h - 4, 10 + (idx % 3) * 6)
                kids.append(part(f"Sign{k+1}", (foot * 0.7, 3, 0.4), (bx, sy, bz + sz * (foot / 2 + 0.3)),
                                 SIGN_COLORS[(idx + k) % len(SIGN_COLORS)], "Neon",
                                 extra={"CanCollide": False, "CanQuery": False, "CanTouch": False}))
        # B62-1 lighthouse lamp on top of the harbour tower (decoration, not solid)
        if m.get("lighthouse") and is_tower:
            kids.append(part("Lamp", (6, 4, 6), (bx, h + 1 + 2, bz), [1, 0.9, 0.5], "Neon", extra={"CanCollide": False, "CanQuery": False}))
            for k in range(3):
                kids.append(part(f"Stripe{k+1}", (foot + 0.2, 4, foot + 0.2), (bx, 12 + k * 22, bz), [0.85, 0.15, 0.15], "SmoothPlastic",
                                 extra={"CanCollide": False, "CanQuery": False}))
        name = ("Tower" if is_tower else "House") + f"{idx:02d}"
        buildings.append({"name": name, "className": "Model", "children": kids})
        grid[(i, j)] = (bx, h + 1, bz)

    bridges, edge = [], foot / 2 + 0.5
    chance = m.get("bridge_chance", 0.5)
    for (i, j), (x, top, z) in sorted(grid.items()):
        links = [(1, 0), (0, 1)]
        if river is not None and i == river - 1:
            links.append((2, 0))   # long bridge across the river
        for di, dj in links:
            other = grid.get((i + di, j + dj))
            across = di == 2
            if not other or top < 12 or other[1] < 12 or abs(top - other[1]) > (12 if across else m.get("max_rise", 8)):
                continue
            if not across and rng.random() > chance:
                continue
            ox, otop, oz = other
            ux, uz = (1 if di else 0), (1 if dj else 0)   # unit direction (di is 2 across the river)
            a = (x + ux * edge, top, z + uz * edge)
            b = (ox - ux * edge, otop, oz - uz * edge)
            kids = [plank("Plank", a, b, 3, 0.5, [0.55, 0.4, 0.25], "WoodPlanks")]
            for rope_name, sgn in (("RopeL", 1), ("RopeR", -1)):
                ra = (a[0] + uz * 1.6 * sgn, a[1] + 2.2, a[2] + ux * 1.6 * sgn)
                rb = (b[0] + uz * 1.6 * sgn, b[1] + 2.2, b[2] + ux * 1.6 * sgn)
                rope = plank(rope_name, ra, rb, 0.2, 0.2, [0.75, 0.65, 0.45], "Fabric")
                rope["properties"]["CanCollide"] = False
                rope["properties"]["CastShadow"] = False
                kids.append(rope)
            bridges.append({"name": f"Bridge{len(bridges)+1:02d}", "className": "Model", "children": kids})

    span = n * pitch + street
    extras = []
    if m.get("docks"):
        # B62-1 floating docks on the empty lots; tagged FloatingDock (DockService lifts them with the water)
        docks = []
        for k, (i, j) in enumerate(sorted(empty), 1):
            dx, dz = (i - (n - 1) / 2) * pitch, (j - (n - 1) / 2) * pitch
            docks.append(part(f"Dock{k}", (foot + 4, 1.2, foot + 4), (dx, 1.0, dz), [0.55, 0.4, 0.25], "WoodPlanks",
                              tags=["FloatingDock"]))
        extras.append({"name": "Docks", "className": "Folder", "children": docks})
    if m.get("trees"):
        # Mango trees on the empty lots: climbable trunk, solid round canopy to stand on, a few mangoes
        trees = []
        for k, (i, j) in enumerate(sorted(empty), 1):
            tx, tz = (i - (n - 1) / 2) * pitch, (j - (n - 1) / 2) * pitch
            th = 18 + (k % 3) * 6
            kids = [part("Trunk", (3, th, 3), (tx, th / 2, tz), [0.42, 0.28, 0.18], "Wood", cls="TrussPart"),
                    part("Canopy", (16, 7, 16), (tx, th + 2.5, tz), [0.25, 0.6, 0.25], "Grass")]
            for q, (ox, oz) in enumerate(((5, 3), (-4, 5), (3, -6)), 1):
                kids.append(part(f"Mango{q}", (1.4, 1.8, 1.4), (tx + ox, th - 1.2, tz + oz), [1, 0.75, 0.1], "SmoothPlastic",
                                 extra={"CanCollide": False, "CanQuery": False}))
            trees.append({"name": f"MangoTree{k}", "className": "Model", "children": kids})
        extras.append({"name": "Trees", "className": "Folder", "children": trees})
    if river is not None:
        rx = (river - (n - 1) / 2) * pitch
        # tagged River: swimmers above it are carried along +Z by the current (B39-1, Current.client)
        extras.append(part("Riverbed", (pitch, 0.3, span), (rx, 0.2, 0), [0.25, 0.45, 0.6], "Slate", tags=["River"]))
    model = {"className": "Model", "attributes": {"DisplayName": m["display"]}, "children": extras + [
        part("Streets", (span, 0.2, span), (0, 0.1, 0), [0.3, 0.3, 0.34], "Asphalt"),
        {"name": "Houses", "className": "Folder", "children": buildings},
        {"name": "Bridges", "className": "Folder", "children": bridges},
    ]}
    return model, buildings, bridges

os.makedirs(os.path.join(ROOT, "src", "maps"), exist_ok=True)
for m in MAPS:
    model, buildings, bridges = build_map(m)
    with open(os.path.join(ROOT, "src", "maps", m["name"] + ".model.json"), "w") as f:
        json.dump(model, f, indent=1)
    tall = sum(1 for b in buildings if b["children"][0]["properties"]["Size"][1] >= 58)
    print(f"{m['name']}: {len(buildings)} buildings, {tall} at 58+ studs, {len(bridges)} bridges")

walls = [part(name, size, pos, [1, 1, 1], extra={"Transparency": 1, "CanQuery": False}) for name, size, pos in (
    ("WallN", (HALF * 2, 240, 2), (0, 120, -HALF)), ("WallS", (HALF * 2, 240, 2), (0, 120, HALF)),
    ("WallW", (2, 240, HALF * 2), (-HALF, 120, 0)), ("WallE", (2, 240, HALF * 2), (HALF, 120, 0)))]
lobby = {"name": "Lobby", "className": "Model", "children": [
    part("Floor", (44, 2, 44), (0, LOBBY_Y, 0), [0.35, 0.65, 0.9]),
    {"name": "Spawn", "className": "SpawnLocation", "properties": {
        "Anchored": True, "Size": v3(10, 1, 10), "Position": v3(0, LOBBY_Y + 1.5, 0), "Neutral": True,
        "Duration": 0, "Color": [1, 0.85, 0.3], "Material": "Neon", "TopSurface": "Smooth"}},
    *[part(n_, s, p, [0.9, 0.9, 0.95], extra={"Transparency": 0.5}) for n_, s, p in (
        ("RailN", (44, 5, 1), (0, LOBBY_Y + 3.5, -22)), ("RailS", (44, 5, 1), (0, LOBBY_Y + 3.5, 22)),
        ("RailW1", (1, 5, 19), (-22, LOBBY_Y + 3.5, -12.5)), ("RailW2", (1, 5, 19), (-22, LOBBY_Y + 3.5, 12.5)),
        ("RailE", (1, 5, 44), (22, LOBBY_Y + 3.5, 0)))],
    part("Board", (20, 12, 1), (0, LOBBY_Y + 9, -21), [0.12, 0.12, 0.18]),
    part("WeeklyBoard", (1, 12, 20), (21, LOBBY_Y + 9, 0), [0.1, 0.14, 0.22]),
]}
# B17-1 Sky Path: a short obby off the west side of the lobby (gap in RailW). Falling off is safe: the
# lobby rescue puts you back. The Goal pad pays once per UTC day (LobbyService).
path_points = [(-28, 0), (-36, 0), (-44, 0), (-52, 0), (-52, -8), (-52, -16), (-52, -24), (-44, -24), (-36, -24)]
obby = []
for i, (x, z) in enumerate(path_points, 1):
    narrow = i in (5, 8)
    size = (2, 1, 5) if narrow and i == 8 else (5, 1, 2) if narrow else (5, 1, 5)
    obby.append(part(f"Step{i:02d}", size, (x, LOBBY_Y + 1.5 * i, z), [0.55, 0.85, 1] if i % 2 else [1, 0.8, 0.45]))
obby.append(part("Goal", (8, 1, 8), (-27, LOBBY_Y + 1.5 * (len(path_points) + 1), -24), [1, 0.82, 0.25], "Neon",
                 tags=["ObbyGoal"]))
obby.append(part("Sign", (8, 3, 0.5), (-27, LOBBY_Y + 1.5 * (len(path_points) + 1) + 4, -28), [0.12, 0.12, 0.18]))
lobby["children"].append({"name": "SkyPath", "className": "Model", "children": obby})

town = {"className": "Folder", "children": [
    part("Ground", (HALF * 2 + 40, 1, HALF * 2 + 40), (0, -0.5, 0), [0.4, 0.55, 0.3], "Grass"),
    {"name": "Walls", "className": "Folder", "children": walls},
    lobby,
]}
with open(os.path.join(ROOT, "src", "map", "Town.model.json"), "w") as f:
    json.dump(town, f, indent=1)
print("wrote Town (ground, walls, lobby)")
