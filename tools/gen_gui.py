#!/usr/bin/env python3
"""Generates the StarterGui layouts (src/gui/HUD.model.json, Shop.model.json). Buttons are >= 44 px (B8-1).
Run: python3 tools/gen_gui.py"""
import json, os

def U2(xs, xo, ys, yo): return {"UDim2": [[xs, xo], [ys, yo]]}
def V2(x, y): return {"Vector2": [x, y]}
def UD(s, o): return {"UDim": [s, o]}
def corner(r=12): return {"name": "Corner", "className": "UICorner", "properties": {"CornerRadius": UD(0, r)}}
def stroke(): return {"name": "Stroke", "className": "UIStroke", "properties": {"Thickness": 2, "Transparency": 0.4}}
def node(name, cls, props, children=None):
    n = {"name": name, "className": cls, "properties": props}
    if children: n["children"] = children
    return n
def label(name, pos, size, text, font="GothamBold", align="Center", color=(1, 1, 1), extra=None, children=None):
    p = {"Position": pos, "Size": size, "BackgroundTransparency": 1, "Font": font, "Text": text,
         "TextScaled": True, "TextXAlignment": align, "TextColor3": list(color), "TextStrokeTransparency": 0.5}
    if extra: p.update(extra)
    return node(name, "TextLabel", p, children)
def button(name, pos, size, text, color, anchor=(0, 0), visible=True):
    return node(name, "TextButton", {"AnchorPoint": V2(*anchor), "Position": pos, "Size": size, "Visible": visible,
        "BackgroundColor3": list(color), "Font": "GothamBold", "Text": text, "TextScaled": True,
        "TextColor3": [0.1, 0.1, 0.1]}, [corner(10),
        node("Padding", "UIPadding", {"PaddingTop": UD(0.18, 0), "PaddingBottom": UD(0.18, 0),
                                       "PaddingLeft": UD(0, 6), "PaddingRight": UD(0, 6)})])
def frame(name, pos, size, anchor=(0, 0), color=(0.08, 0.1, 0.16), transparency=0.25, children=None, visible=True):
    return node(name, "Frame", {"AnchorPoint": V2(*anchor), "Position": pos, "Size": size, "Visible": visible,
        "BackgroundColor3": list(color), "BackgroundTransparency": transparency}, [corner(10)] + (children or []))

hud = node("HUD", "ScreenGui", {"ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "IgnoreGuiInset": False}, [
    frame("Top", U2(0.5, 0, 0, 8), U2(0, 300, 0, 58), anchor=(0.5, 0), children=[
        label("Phase", U2(0, 8, 0, 4), U2(1, -16, 0, 28), "Waiting for players"),
        label("Info", U2(0, 8, 0, 32), U2(1, -16, 0, 22), "", "GothamMedium", color=(0.75, 0.88, 1)),
    ]),
    label("Banner", U2(0.5, 0, 0.3, 0), U2(0.8, 0, 0.12, 0), "", "GothamBlack", color=(1, 0.92, 0.4),
          extra={"AnchorPoint": V2(0.5, 0.5)}, children=[node("PopScale", "UIScale", {"Scale": 1})]),
    label("Coins", U2(0, 12, 0, 8), U2(0, 150, 0, 40), "0 coins", "GothamBlack", "Left", (1, 0.85, 0.3)),
    button("ShopButton", U2(0, 12, 0, 56), U2(0, 120, 0, 48), "SHOP", (1, 0.77, 0)),
    button("UmbrellaButton", U2(0, 12, 0, 112), U2(0, 150, 0, 48), "GLIDE: ON", (0.55, 0.85, 1)),
    frame("Level", U2(0, 12, 0, 168), U2(0, 150, 0, 26), children=[
        label("Label", U2(0, 6, 0, 3), U2(0, 44, 0, 20), "Lv 1", "GothamBlack", "Left", (1, 0.9, 0.4)),
        frame("Bar", U2(0, 52, 0.5, -5), U2(1, -60, 0, 10), color=(0.05, 0.05, 0.08), transparency=0, children=[
            frame("Fill", U2(0, 0, 0, 0), U2(0, 0, 1, 0), color=(0.4, 0.85, 1), transparency=0)]),
    ]),
    button("QuestsButton", U2(0, 12, 0, 202), U2(0, 150, 0, 48), "QUESTS", (0.6, 1, 0.65)),
    button("InviteButton", U2(0, 12, 0, 258), U2(0, 150, 0, 48), "INVITE", (1, 0.6, 0.75)),
    button("SettingsButton", U2(1, -8, 0, 8), U2(0, 48, 0, 48), "⚙", (0.85, 0.87, 0.92), anchor=(1, 0)),
    frame("Settings", U2(0.5, 0, 0.5, 0), U2(0, 280, 0, 296), anchor=(0.5, 0.5), visible=False,
          color=(0.08, 0.1, 0.16), transparency=0.06, children=[
        label("Title", U2(0, 12, 0, 6), U2(1, -76, 0, 34), "Settings", "GothamBlack", "Left"),
        button("Close", U2(1, -6, 0, 4), U2(0, 48, 0, 48), "X", (0.95, 0.35, 0.3), anchor=(1, 0)),
        *[frame(f"Row{i}", U2(0, 8, 0, 60 + (i - 1) * 58), U2(1, -16, 0, 52), color=(0.16, 0.18, 0.26), transparency=0, children=[
            label("Name", U2(0, 10, 0, 0), U2(1, -110, 1, 0), "Setting", "GothamBold", "Left"),
            button("Toggle", U2(1, -6, 0.5, 0), U2(0, 90, 0, 44), "ON", (0.45, 0.9, 0.55), anchor=(1, 0.5)),
        ]) for i in (1, 2, 3)],
        frame("Codes", U2(0, 8, 0, 236), U2(1, -16, 0, 52), color=(0.16, 0.18, 0.26), transparency=0, children=[
            node("Box", "TextBox", {"Position": U2(0, 6, 0.5, -22), "Size": U2(1, -110, 0, 44),
                 "BackgroundColor3": [0.95, 0.95, 0.97], "Font": "GothamBold", "Text": "", "PlaceholderText": "Enter code",
                 "TextScaled": True, "ClearTextOnFocus": False, "TextColor3": [0.1, 0.1, 0.1]}, [corner(8)]),
            button("Redeem", U2(1, -6, 0.5, 0), U2(0, 90, 0, 44), "REDEEM", (1, 0.77, 0), anchor=(1, 0.5)),
        ]),
    ]),
    button("StatsButton", U2(1, -64, 0, 8), U2(0, 48, 0, 48), "📊", (0.75, 0.85, 1), anchor=(1, 0)),
    # B54-1 quick chat: 💬 opens four phrases under the top-right buttons
    button("ChatButton", U2(1, -120, 0, 8), U2(0, 48, 0, 48), "💬", (0.85, 0.95, 0.85), anchor=(1, 0)),
    frame("QuickChat", U2(1, -8, 0, 62), U2(0, 170, 0, 268), anchor=(1, 0), visible=False,
          color=(0.08, 0.1, 0.16), transparency=0.1, children=[
        *[button(f"Phrase{i}", U2(0, 8, 0, 8 + (i - 1) * 52), U2(1, -16, 0, 46), "...", (0.9, 0.93, 1)) for i in (1, 2, 3, 4)],
        # B58-1: swaps the four buttons between phrases and emotes
        button("Mode", U2(0, 8, 0, 216), U2(1, -16, 0, 46), "🕺 EMOTES", (1, 0.8, 0.45)),
    ]),
    # B59-1 Second Chance card: shown for a few seconds after you are knocked out
    frame("SecondChance", U2(0.5, 0, 0, 156), U2(0, 300, 0, 84), anchor=(0.5, 0), visible=False,
          color=(0.08, 0.1, 0.16), transparency=0.08, children=[
        label("Title", U2(0, 8, 0, 4), U2(1, -16, 0, 24), "Second chance? 10", "GothamBlack", "Center", (0.6, 0.9, 1)),
        button("Coins", U2(0, 8, 0, 32), U2(0.5, -12, 0, 46), "🪙 150", (1, 0.85, 0.3)),
        button("Robux", U2(0.5, 4, 0, 32), U2(0.5, -12, 0, 46), "R$ 25", (0.55, 0.95, 0.6)),
    ]),
    frame("Stats", U2(0.5, 0, 0.5, 0), U2(0, 300, 0, 346), anchor=(0.5, 0.5), visible=False,
          color=(0.08, 0.1, 0.16), transparency=0.06, children=[
        label("Title", U2(0, 12, 0, 6), U2(1, -124, 0, 34), "Your stats", "GothamBlack", "Left"),
        button("Close", U2(1, -6, 0, 4), U2(0, 48, 0, 48), "X", (0.95, 0.35, 0.3), anchor=(1, 0)),
        # B57-1: 🏆 swaps the stats list for the achievements view (a child covering the panel)
        button("AwardsButton", U2(1, -60, 0, 4), U2(0, 48, 0, 48), "🏆", (1, 0.85, 0.4), anchor=(1, 0)),
        *[frame(f"Row{i}", U2(0, 8, 0, 56 + (i - 1) * 26), U2(1, -16, 0, 24), color=(0.16, 0.18, 0.26),
                transparency=0 if i % 2 else 0.5, children=[
            label("Name", U2(0, 8, 0, 2), U2(0.68, -8, 1, -4), "Stat", "GothamMedium", "Left"),
            label("Value", U2(1, -8, 0, 2), U2(0.32, -8, 1, -4), "0", "GothamBlack", "Right", (1, 0.85, 0.3),
                  extra={"AnchorPoint": V2(1, 0)}),
        ]) for i in range(1, 12)],
        frame("Awards", U2(0, 0, 0, 0), U2(1, 0, 1, 0), visible=False, color=(0.08, 0.1, 0.16), transparency=0, children=[
            label("Title", U2(0, 12, 0, 6), U2(1, -124, 0, 34), "Achievements", "GothamBlack", "Left"),
            button("Back", U2(1, -60, 0, 4), U2(0, 48, 0, 48), "📊", (0.75, 0.85, 1), anchor=(1, 0)),
            button("Close", U2(1, -6, 0, 4), U2(0, 48, 0, 48), "X", (0.95, 0.35, 0.3), anchor=(1, 0)),
            label("Message", U2(0, 12, 0, 54), U2(1, -24, 0, 18), "", "GothamMedium", "Left", (1, 0.85, 0.4)),
            node("List", "ScrollingFrame", {"Position": U2(0, 6, 0, 76), "Size": U2(1, -12, 1, -82),
                 "BackgroundTransparency": 1, "BorderSizePixel": 0, "ScrollBarThickness": 6,
                 "AutomaticCanvasSize": "Y", "CanvasSize": U2(0, 0, 0, 0)},
                 [node("Layout", "UIListLayout", {"Padding": UD(0, 6), "SortOrder": "LayoutOrder"})]),
            frame("Template", U2(0, 0, 0, 0), U2(1, -8, 0, 58), visible=False, color=(0.16, 0.18, 0.26), transparency=0, children=[
                label("ItemName", U2(0, 8, 0, 4), U2(1, -112, 0, 20), "Achievement", "GothamBold", "Left"),
                label("Detail", U2(0, 8, 0, 24), U2(1, -112, 0, 16), "Detail", "GothamMedium", "Left", (0.8, 0.85, 0.95)),
                frame("Bar", U2(0, 8, 1, -12), U2(1, -112, 0, 6), color=(0.3, 0.32, 0.4), transparency=0, children=[
                    frame("Fill", U2(0, 0, 0, 0), U2(0, 0, 1, 0), color=(1, 0.8, 0.25), transparency=0)]),
                label("Reward", U2(1, -8, 0.5, 0), U2(0, 92, 0, 24), "+50", "GothamBlack", "Right", (1, 0.85, 0.4),
                      extra={"AnchorPoint": V2(1, 0.5)}),
                button("Wear", U2(1, -6, 0.5, 0), U2(0, 92, 0, 44), "WEAR", (1, 0.77, 0), anchor=(1, 0.5)),
            ]),
        ]),
    ]),
    frame("Quests", U2(0, 172, 0, 72), U2(0, 268, 0, 284), visible=False, color=(0.08, 0.1, 0.16), transparency=0.1, children=[
        label("Title", U2(0, 10, 0, 6), U2(1, -150, 0, 30), "Daily quests", "GothamBlack", "Left"),
        button("Close", U2(1, -6, 0, 4), U2(0, 48, 0, 48), "X", (0.95, 0.35, 0.3), anchor=(1, 0)),
        # B61-1: opens the Monsoon Pass view (a child covering the panel)
        button("PassButton", U2(1, -60, 0, 4), U2(0, 80, 0, 48), "PASS", (0.6, 0.85, 1), anchor=(1, 0)),
        *[frame(f"Row{i}", U2(0, 8, 0, 56 + (i - 1) * 56), U2(1, -16, 0, 50), color=(0.16, 0.18, 0.26), transparency=0, children=[
            label("Text", U2(0, 8, 0, 4), U2(1, -90, 0, 24), "Quest", "GothamBold", "Left"),
            label("Reward", U2(1, -8, 0, 4), U2(0, 78, 0, 24), "+0", "GothamBlack", "Right", (1, 0.85, 0.3),
                  extra={"AnchorPoint": V2(1, 0)}),
            frame("Bar", U2(0, 8, 0, 32), U2(1, -16, 0, 10), color=(0.05, 0.05, 0.08), transparency=0, children=[
                frame("Fill", U2(0, 0, 0, 0), U2(0, 0, 1, 0), color=(0.4, 0.9, 0.5), transparency=0)]),
        ]) for i in (1, 2, 3)],
        # B53-1 weekly challenge row (gold)
        frame("Weekly", U2(0, 8, 0, 226), U2(1, -16, 0, 50), color=(0.3, 0.24, 0.08), transparency=0, children=[
            label("Text", U2(0, 8, 0, 4), U2(1, -90, 0, 24), "Weekly", "GothamBold", "Left", (1, 0.92, 0.6)),
            label("Reward", U2(1, -8, 0, 4), U2(0, 78, 0, 24), "+0", "GothamBlack", "Right", (1, 0.85, 0.3),
                  extra={"AnchorPoint": V2(1, 0)}),
            frame("Bar", U2(0, 8, 0, 32), U2(1, -16, 0, 10), color=(0.05, 0.05, 0.08), transparency=0, children=[
                frame("Fill", U2(0, 0, 0, 0), U2(0, 0, 1, 0), color=(1, 0.78, 0.2), transparency=0)]),
        ]),
        frame("Pass", U2(0, 0, 0, 0), U2(1, 0, 1, 0), visible=False, color=(0.08, 0.1, 0.16), transparency=0, children=[
            label("Title", U2(0, 10, 0, 6), U2(1, -150, 0, 30), "Monsoon Pass", "GothamBlack", "Left", (0.6, 0.85, 1)),
            button("Close", U2(1, -6, 0, 4), U2(0, 48, 0, 48), "X", (0.95, 0.35, 0.3), anchor=(1, 0)),
            button("Back", U2(1, -60, 0, 4), U2(0, 80, 0, 48), "QUESTS", (0.6, 1, 0.65), anchor=(1, 0)),
            label("Tier", U2(0, 10, 0, 56), U2(0.5, -10, 0, 24), "Tier 0 / 20", "GothamBlack", "Left"),
            label("Ends", U2(1, -10, 0, 58), U2(0.5, -10, 0, 20), "Ends in 28d", "GothamMedium", "Right", (0.8, 0.85, 0.95),
                  extra={"AnchorPoint": V2(1, 0)}),
            frame("Bar", U2(0, 10, 0, 86), U2(1, -20, 0, 12), color=(0.05, 0.05, 0.08), transparency=0, children=[
                frame("Fill", U2(0, 0, 0, 0), U2(0, 0, 1, 0), color=(0.5, 0.8, 1), transparency=0)]),
            label("Next", U2(0, 10, 0, 104), U2(1, -20, 0, 20), "Next: 40 coins", "GothamMedium", "Left", (1, 0.85, 0.4)),
            frame("Tiles", U2(0, 6, 0, 130), U2(1, -12, 0, 70), transparency=1, children=[
                frame(f"Tile{i}", U2((i - 1) / 5, 3, 0, 0), U2(1 / 5, -6, 1, 0), color=(0.16, 0.18, 0.26), transparency=0, children=[
                    label("Number", U2(0, 2, 0, 4), U2(1, -4, 0, 18), str(i), "GothamBlack", "Center"),
                    label("Reward", U2(0, 2, 0, 26), U2(1, -4, 0, 36), "40", "GothamBold", "Center", (1, 0.85, 0.4)),
                ]) for i in range(1, 6)]),
            label("Plus", U2(0, 10, 0, 206), U2(1, -20, 0, 20), "Pass+: 50% faster, 2x pass coins", "GothamMedium", "Left", (0.75, 1, 0.8)),
            button("PlusButton", U2(0, 10, 0, 230), U2(1, -20, 0, 46), "GET PASS+", (0.3, 0.85, 0.55)),
        ]),
    ]),
    label("Effect", U2(0.5, 0, 0, 72), U2(0, 250, 0, 28), "", "GothamBold", color=(0.6, 1, 0.7),
          extra={"AnchorPoint": V2(0.5, 0)}),
    label("Tip", U2(0.5, 0, 1, -84), U2(0, 420, 0, 30), "", "GothamMedium", color=(1, 1, 1),
          extra={"AnchorPoint": V2(0.5, 1), "BackgroundTransparency": 0.4, "BackgroundColor3": [0.05, 0.07, 0.12]}),
    frame("Vote", U2(1, -12, 0.5, 0), U2(0, 210, 0, 236), anchor=(1, 0.5), visible=False, children=[
        label("Title", U2(0, 8, 0, 6), U2(1, -16, 0, 28), "VOTE FOR A MAP"),
        *[button(f"Map{i}", U2(0, 8, 0, 40 + (i - 1) * 64), U2(1, -16, 0, 56), "Map", (0.85, 0.9, 1)) for i in (1, 2, 3)],
    ]),
    frame("Summary", U2(0.5, 0, 0.5, 52), U2(0, 300, 0, 180), anchor=(0.5, 0.5), visible=False,
          color=(0.08, 0.1, 0.16), transparency=0.08, children=[
        label("Title", U2(0, 10, 0, 8), U2(1, -20, 0, 34), "You survived!", "GothamBlack"),
        label("Map", U2(0, 10, 0, 42), U2(1, -20, 0, 20), "Monsoon Town", "GothamMedium", color=(0.7, 0.8, 0.95)),
        *[label(f"Line{i}", U2(0, 16, 0, 66 + (i - 1) * 27), U2(1, -32, 0, 24), "", "GothamBold", "Left")
          for i in (1, 2, 3, 4)],
    ]),
    # B56-1 sandbag button: right side, above the phone jump button; only while you hold sandbags
    button("SandbagButton", U2(1, -12, 0.5, 0), U2(0, 150, 0, 48), "SANDBAG (3)", (0.85, 0.72, 0.5), anchor=(1, 0.5), visible=False),
    button("CheerButton", U2(0.5, 0, 1, -84), U2(0, 150, 0, 48), "CHEER!", (1, 0.75, 0.3), anchor=(0.5, 1), visible=False),
    button("SpiritButton", U2(0.5, 84, 1, -84), U2(0, 150, 0, 48), "SPIRIT 0/3", (0.75, 0.7, 1), anchor=(0, 1), visible=False),
    frame("Feed", U2(1, -8, 0, 72), U2(0, 200, 0, 78), anchor=(1, 0), transparency=1, children=[
        label(f"Line{i}", U2(0, 0, 0, (i - 1) * 26), U2(1, 0, 0, 24), "", "GothamBold", "Right")
        for i in (1, 2, 3)]),
    label("Countdown", U2(0.5, 0, 0.42, 0), U2(0, 160, 0, 110), "", "GothamBlack", color=(1, 0.9, 0.35),
          extra={"AnchorPoint": V2(0.5, 0.5)}, children=[node("Pop", "UIScale", {"Scale": 1})]),
    frame("Welcome", U2(0.5, 0, 0.5, 0), U2(0, 340, 0, 250), anchor=(0.5, 0.5), visible=False,
          color=(0.08, 0.1, 0.16), transparency=0.04, children=[
        label("Title", U2(0, 12, 0, 8), U2(1, -24, 0, 36), "Welcome to Barish Bash!", "GothamBlack"),
        *[label(f"Line{i}", U2(0, 16, 0, 50 + (i - 1) * 34), U2(1, -32, 0, 30), t, "GothamMedium", "Left")
          for i, t in enumerate(["The monsoon floods the town. Stay dry!",
                                 "Climb ladders, crates and bridges to high roofs.",
                                 "Dodge lightning and hail. Grab power-ups.",
                                 "Last one dry wins. Coins buy umbrellas!"], 1)],
        button("Play", U2(0.5, 0, 1, -10), U2(0, 160, 0, 48), "LET'S GO!", (0.45, 0.9, 0.55), anchor=(0.5, 1)),
    ]),
    # B42-1 daily streak calendar: 4 + 3 tiles, kept between the left buttons and the Vote panel
    frame("Calendar", U2(0.5, -14, 0.5, 24), U2(0, 236, 0, 230), anchor=(0.5, 0.5), visible=False,
          color=(0.08, 0.1, 0.16), transparency=0.04, children=[
        label("Title", U2(0, 10, 0, 8), U2(1, -66, 0, 30), "Day 1 streak!", "GothamBlack", "Left"),
        button("Close", U2(1, -4, 0, 4), U2(0, 48, 0, 48), "X", (0.95, 0.35, 0.3), anchor=(1, 0)),
        *[frame(f"Day{i}", U2(0, (8 + (i - 1) * 56) if i <= 4 else (36 + (i - 5) * 56), 0, 56 if i <= 4 else 132),
                U2(0, 52, 0, 72), color=(0.16, 0.18, 0.26), transparency=0, children=[
            label("Day", U2(0, 2, 0, 4), U2(1, -4, 0, 18), f"Day {i}", "GothamBold"),
            label("Coins", U2(0, 2, 0, 24), U2(1, -4, 0, 24), "25", "GothamBlack", color=(1, 0.85, 0.3)),
            label("Mark", U2(0, 2, 0, 50), U2(1, -4, 0, 18), "", "GothamBold", color=(0.6, 1, 0.65)),
        ]) for i in range(1, 8)],
        label("Hint", U2(0, 8, 1, -24), U2(1, -16, 0, 20), "Come back tomorrow for more!", "GothamMedium",
              color=(0.75, 0.88, 1)),
    ]),
    frame("Spectate", U2(0.5, 0, 1, -12), U2(0, 440, 0, 64), anchor=(0.5, 1), visible=False, children=[
        button("Prev", U2(0, 8, 0.5, 0), U2(0, 56, 0, 48), "<", (0.85, 0.85, 0.9), anchor=(0, 0.5)),
        label("Name", U2(0, 70, 0, 8), U2(1, -228, 1, -16), "Spectating"),
        # B65-1: pick the watched player to stay dry
        button("Pick", U2(1, -70, 0.5, 0), U2(0, 84, 0, 48), "PICK", (1, 0.85, 0.35), anchor=(1, 0.5)),
        button("Next", U2(1, -8, 0.5, 0), U2(0, 56, 0, 48), ">", (0.85, 0.85, 0.9), anchor=(1, 0.5)),
    ]),
])
hud.pop("name")

row = node("Template", "Frame", {"Visible": False, "Size": U2(1, -12, 0, 64), "BackgroundColor3": [0.16, 0.18, 0.26]}, [
    corner(10),
    node("Swatch", "Frame", {"Position": U2(0, 8, 0.5, -22), "Size": U2(0, 44, 0, 44), "BackgroundColor3": [1, 1, 1]}, [corner(22)]),
    label("ItemName", U2(0, 64, 0, 6), U2(0.55, -64, 0, 28), "Item", align="Left"),
    label("Detail", U2(0, 64, 0, 34), U2(0.55, -64, 0, 22), "Detail", "GothamMedium", "Left", (0.8, 0.85, 0.95)),
    button("Action", U2(1, -8, 0.5, 0), U2(0, 132, 0, 48), "BUY", (1, 0.77, 0), anchor=(1, 0.5)),
])
shop = node("Shop", "ScreenGui", {"Enabled": False, "ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "DisplayOrder": 5}, [
    node("Panel", "Frame", {"Active": True, "AnchorPoint": V2(0.5, 0.5), "Position": U2(0.5, 0, 0.5, 0), "Size": U2(0.9, 0, 0.82, 0),
        "BackgroundColor3": [0.1, 0.12, 0.18], "BackgroundTransparency": 0.05}, [
        corner(16),
        node("SizeLimit", "UISizeConstraint", {"MaxSize": V2(720, 560)}),
        label("Title", U2(0, 16, 0, 10), U2(1, -96, 0, 40), "Monsoon Shop", "GothamBlack", "Left"),
        button("Close", U2(1, -10, 0, 8), U2(0, 48, 0, 48), "X", (0.95, 0.35, 0.3), anchor=(1, 0)),
        label("Message", U2(0, 16, 0, 54), U2(1, -32, 0, 24), "", "GothamMedium", "Left", (1, 0.85, 0.4)),
        node("List", "ScrollingFrame", {"Position": U2(0, 12, 0, 84), "Size": U2(1, -24, 1, -96),
            "BackgroundTransparency": 1, "BorderSizePixel": 0, "ScrollBarThickness": 8,
            "AutomaticCanvasSize": "Y", "CanvasSize": U2(0, 0, 0, 0)},
            [node("Layout", "UIListLayout", {"Padding": UD(0, 8), "SortOrder": "LayoutOrder"})]),
        row,
    ]),
])
shop.pop("name")

out = os.path.join(os.path.dirname(__file__), "..", "src", "gui")
os.makedirs(out, exist_ok=True)
for name, tree in (("HUD", hud), ("Shop", shop)):
    with open(os.path.join(out, name + ".model.json"), "w") as f:
        json.dump(tree, f, indent=1)
print("wrote HUD and Shop layouts")
