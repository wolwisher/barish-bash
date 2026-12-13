#!/usr/bin/env python3
"""E11-2: every button in the StarterGui layouts must be at least 44 px tall and wide on the
smallest supported phone screen. Scale sizes are measured against that screen (and any
UISizeConstraint on the way). Exit code 1 if a button is too small."""
import glob, json, os, sys

MIN = 44
SCREEN = (667, 375)  # small landscape phone (iPhone SE class), in points

def size_px(props, parent):
    s = props.get("Size", {}).get("UDim2")
    if not s:
        return parent
    (xs, xo), (ys, yo) = s
    return (xs * parent[0] + xo, ys * parent[1] + yo)

def walk(node, parent, path, problems):
    props = node.get("properties", {})
    size = size_px(props, parent)
    for child in node.get("children", []):
        if child.get("className") == "UISizeConstraint":
            mx = child["properties"].get("MaxSize", {}).get("Vector2")
            if mx:
                size = (min(size[0], mx[0]), min(size[1], mx[1]))
    name = path + "/" + node.get("name", "?")
    if node.get("className") in ("TextButton", "ImageButton"):
        if size[0] < MIN or size[1] < MIN:
            problems.append(f"{name}: {size[0]:.0f}x{size[1]:.0f}px")
    for child in node.get("children", []):
        walk(child, size, name, problems)

root = os.path.join(os.path.dirname(__file__), "..", "src", "gui")
problems = []
count = 0
for path in sorted(glob.glob(os.path.join(root, "*.model.json"))):
    tree = json.load(open(path))
    tree.setdefault("name", os.path.basename(path).split(".")[0])
    walk(tree, SCREEN, "", problems)
    count += 1
# HUD overlap check: top-level HUD elements must not overlap at the small screen, except pairs that are
# never visible together (or the Banner, which is click-through text over everything).
NEVER_TOGETHER = {
    frozenset(p) for p in [
        ("Effect", "Vote"),            # Effect only in a round, Vote only in the lobby
        ("Tip", "Vote"), ("Tip", "Spectate"), ("Tip", "InviteButton"),  # Tip only while alive in a round
        ("Vote", "Spectate"), ("InviteButton", "Spectate"),            # Spectate only in a round
        ("Quests", "Effect"), ("Quests", "Tip"), ("Quests", "Spectate"),  # player-opened panel on top
        ("Summary", "Effect"), ("Summary", "Tip"), ("Summary", "Vote"), ("Summary", "Spectate"),  # Summary only in Results
        ("Summary", "Quests"),         # Summary.client closes the Quests panel when it opens
        # Settings is a player-opened modal: Settings.client closes Quests and Shop when it opens
        ("Settings", "Quests"), ("Settings", "Effect"), ("Settings", "Tip"), ("Settings", "Vote"),
        ("Settings", "Summary"), ("Settings", "Spectate"), ("Settings", "Top"),
        # CheerButton only while spectating (out of the round); Tip only while in it
        ("CheerButton", "Tip"), ("CheerButton", "Quests"), ("CheerButton", "Settings"), ("CheerButton", "Summary"),
        # Feed: click-through text, top right; Vote only in the lobby, Settings/Summary are modal panels
        ("Feed", "Vote"), ("Feed", "Settings"), ("Feed", "Summary"),
        # Welcome: a one-time modal on first join (closes Quests/Settings); Countdown: big click-through text
        *[("Welcome", x) for x in ("Quests", "Settings", "Summary", "Vote", "Effect", "Tip", "Spectate", "CheerButton",
                                   "Countdown", "Top", "Feed")],
        *[("Countdown", x) for x in ("Quests", "Settings", "Summary", "Effect")],
        # SpiritButton (B41-1): only for players out of the round, like CheerButton
        *[("SpiritButton", x) for x in ("Tip", "Quests", "Settings", "Summary", "Stats", "Welcome", "Effect", "Vote")],
        # Calendar (B42-1): lobby-only card; Calendar.client waits for Welcome, closes other panels, hides at countdown
        *[("Calendar", x) for x in ("CheerButton", "Countdown", "Effect", "Quests", "Settings", "Spectate", "SpiritButton",
                                    "Stats", "Summary", "Tip", "Welcome")],
        # SandbagButton (B56-1): only during a round while you hold sandbags; Vote is lobby only
        *[("SandbagButton", x) for x in ("Vote", "Calendar", "Quests", "Settings", "Stats", "Summary", "Welcome",
                                         "QuickChat", "Spectate", "CheerButton", "SpiritButton")],
        # QuickChat (B54-1): a small popover the player opens; it closes after a pick or on any other panel
        *[("QuickChat", x) for x in ("Feed", "Vote", "Calendar", "Quests", "Settings", "Stats", "Summary", "Welcome",
                                     "Effect", "Countdown", "Spectate", "Tip", "CheerButton", "SpiritButton")],
        # SecondChance (B59-1): a short card right after you are knocked out (mid-round, so never with Countdown,
        # Summary, Vote, Welcome or Calendar); player-opened modals cover it and SecondChance.client hides it then
        *[("SecondChance", x) for x in ("Countdown", "Summary", "Vote", "Welcome", "Calendar", "Quests", "Settings",
                                        "Stats", "Effect")],
        # Stats (B34-1) is a player-opened modal like Settings: Stats.client keeps it the only open panel
        *[("Stats", x) for x in ("Quests", "Settings", "Summary", "Welcome", "Effect", "Tip", "Vote", "Spectate", "Top",
                                 "CheerButton", "Countdown", "Feed")],
    ]
}
hud_path = os.path.join(root, "HUD.model.json")
if os.path.exists(hud_path):
    hud = json.load(open(hud_path))
    rects = {}
    for c in hud.get("children", []):
        p = c.get("properties", {})
        if "Size" not in p or "Position" not in p:
            continue
        (sxs, sxo), (sys_, syo) = p["Size"]["UDim2"]
        (pxs, pxo), (pys, pyo) = p["Position"]["UDim2"]
        w, h = sxs * SCREEN[0] + sxo, sys_ * SCREEN[1] + syo
        ax, ay = p.get("AnchorPoint", {}).get("Vector2", [0, 0])
        x, y = pxs * SCREEN[0] + pxo - ax * w, pys * SCREEN[1] + pyo - ay * h
        rects[c["name"]] = (x, y, x + w, y + h)
        if x < 0 or y < 0 or x + w > SCREEN[0] or y + h > SCREEN[1]:
            problems.append(f"HUD/{c['name']} goes off the {SCREEN[0]}x{SCREEN[1]} screen")
    names = sorted(rects)
    for i, a in enumerate(names):
        for b in names[i + 1:]:
            if "Banner" in (a, b) or frozenset((a, b)) in NEVER_TOGETHER:
                continue
            ra, rb = rects[a], rects[b]
            if min(ra[2], rb[2]) > max(ra[0], rb[0]) and min(ra[3], rb[3]) > max(ra[1], rb[1]):
                problems.append(f"HUD/{a} overlaps HUD/{b}")
if problems:
    print("UI problems:\n  " + "\n  ".join(problems))
    sys.exit(1)
print(f"UI check: all buttons >= {MIN}px in {count} layouts at {SCREEN[0]}x{SCREEN[1]}; HUD has no overlaps")
