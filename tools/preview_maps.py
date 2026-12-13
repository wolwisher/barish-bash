#!/usr/bin/env python3
"""Draws a top-down preview of each round map (docs/maps/<Map>.png): buildings shaded by roof height,
towers outlined, ladders, crates and bridges, plus the water line at the last stage. Needs Pillow.
Run after gen_town.py:  python3 tools/preview_maps.py"""
import json, math, os, re
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..")
HALF, SCALE, PAD = 122, 3, 40
config = open(os.path.join(ROOT, "src", "shared", "Config.luau")).read()
final = max(int(x) for x in re.findall(r"\{ Time = [\d.]+, Level = (\d+) \}", config))
out_dir = os.path.join(ROOT, "docs", "maps")
os.makedirs(out_dir, exist_ok=True)

def px(x, z):
    return (PAD + (x + HALF) * SCALE, PAD + (z + HALF) * SCALE)

def rect(draw, pos, size, **kw):
    x, _, z = pos
    sx, _, sz = size
    draw.rectangle([px(x - sx / 2, z - sz / 2), px(x + sx / 2, z + sz / 2)], **kw)

font = ImageFont.load_default()
maps_dir = os.path.join(ROOT, "src", "maps")
for f in sorted(os.listdir(maps_dir)):
    if not f.endswith(".model.json"):
        continue
    m = json.load(open(os.path.join(maps_dir, f)))
    name = m.get("attributes", {}).get("DisplayName", f[:-11])
    w = int(HALF * 2 * SCALE + PAD * 2)
    img = Image.new("RGB", (w, w + 30), (46, 70, 110))  # flood water colour
    d = ImageDraw.Draw(img)
    rect(d, (0, 0, 0), (HALF * 2, 0, HALF * 2), outline=(255, 255, 255), width=2)
    dry = 0
    for folder in (c for c in m["children"] if c.get("name") == "Docks"):  # B62-1 floating docks
        for dock in folder["children"]:
            p = dock["properties"]
            rect(d, p["Position"], p["Size"], fill=(120, 88, 55), outline=(200, 160, 110), width=2)
    for b in next(c for c in m["children"] if c["name"] == "Houses")["children"]:
        kids = {k["name"]: k["properties"] for k in b["children"]}
        h = kids["Building"]["Size"][1]
        t = min(1, h / 76)
        above = h + 1 > final + 1
        dry += above
        color = (int(120 + 120 * t), int(90 + 110 * t), int(70 + 60 * t)) if above else (95, 105, 120)
        rect(d, kids["Building"]["Position"], kids["Building"]["Size"], fill=color,
             outline=(255, 230, 120) if b["name"].startswith("Tower") else (30, 30, 30), width=2)
        for k, props in kids.items():
            if k == "Ladder":
                rect(d, props["Position"], props["Size"], fill=(120, 80, 40))
            elif k.startswith("Crate"):
                rect(d, props["Position"], props["Size"], fill=(170, 120, 60))
        x, _, z = kids["Building"]["Position"]
        d.text(px(x - 3, z - 2), str(int(h)), fill=(20, 20, 20), font=font)
    for br in next(c for c in m["children"] if c["name"] == "Bridges")["children"]:
        plank = br["children"][0]["properties"]
        cf = plank["CFrame"]["CFrame"]
        (cx, _, cz), rot = cf["position"], cf["orientation"]
        length = plank["Size"][2]
        fx, fz = -rot[0][2], -rot[2][2]  # -Z axis = along the bridge
        a = px(cx - fx * length / 2, cz - fz * length / 2)
        b2 = px(cx + fx * length / 2, cz + fz * length / 2)
        d.line([a, b2], fill=(230, 200, 140), width=6)
    d.text((PAD, w + 6), f"{name}: grey = under water at the last stage ({final}); {dry} roofs stay dry. Numbers = height.",
           fill=(255, 255, 255), font=font)
    img.save(os.path.join(out_dir, f[:-11] + ".png"))
    print("wrote docs/maps/" + f[:-11] + ".png")
