#!/usr/bin/env python3
"""Build the images for the CurseForge listing.

Reads the cleaned screenshots in curseforge/screenshots/ (names already blurred)
and writes the finished images to curseforge/images/. It also writes the two
icons the addon shows in game (addon list and minimap button) to media/.

    python scripts/make_listing_images.py

Needs Pillow (pip install pillow). The marks and their colors are repeated
here from src/Marks.lua and src/Util.lua: when a mark changes there, change it
here and run this again. Images 02 and 03 are drawn by this script; 01 and 04
are built around real screenshots. The numbers in the file names are the order
to upload them in.
"""

import math
import os
import random
import re
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, "curseforge", "screenshots")
OUT = os.path.join(ROOT, "curseforge", "images")

W, H = 1600, 900
BG_TOP, BG_BOTTOM = (22, 24, 32), (12, 13, 18)
PANEL, PANEL_EDGE = (30, 33, 43), (58, 62, 78)
GOLD, TEXT, MUTED = (255, 209, 0), (236, 234, 229), (160, 166, 178)

# quest number colors, from PALETTE in src/Util.lua
PALETTE = ["ffd100", "40c8ff", "7dff5a", "ff7d3c", "e68cff", "ffffff", "ff5a8c", "3cf0c8", "c8b46e", "9aa5ff"]
# marks, from MARKS in src/Marks.lua: (symbol, color, short meaning, explanation)
MARKS = [
    ("X", "ff3030", "Safe to destroy", "Every quest that used it is finished."),
    ("!", "ffd100", "Keep", "For a quest you haven't picked up."),
    ("!", "4da6ff", "Keep", "Hand-in for a repeatable quest."),
    ("!", "d580ff", "Keep", "For a holiday or seasonal event quest."),
    ("!", "7dff5a", "Keep", "It opens something, or it's a reward you reuse."),
    ("triangle", "ff9a3c", "Not sure", "A quest uses this item, but not whether you still need it. Check the tooltip."),
    ("?", "999999", "No data", "No quest is known for this item, so keep it if unsure."),
]


def rgb(hex_color):
    return tuple(int(hex_color[i:i + 2], 16) for i in (0, 2, 4))


def load_font(names, size):
    folders = ["C:/Windows/Fonts", "/usr/share/fonts/truetype/dejavu", "/Library/Fonts", ""]
    for name in names:
        for folder in folders:
            try:
                return ImageFont.truetype(os.path.join(folder, name), size)
            except OSError:
                pass
    return ImageFont.load_default()


def font(size, bold=False):
    return load_font(["segoeuib.ttf", "arialbd.ttf", "DejaVuSans-Bold.ttf"] if bold else ["segoeui.ttf", "arial.ttf", "DejaVuSans.ttf"], size)


def canvas(width=W, height=H):
    image = Image.new("RGB", (width, height))
    draw = ImageDraw.Draw(image)
    for y in range(height):
        t = y / max(1, height - 1)
        draw.line([(0, y), (width, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(BG_TOP, BG_BOTTOM)))
    return image, draw


def panel(draw, box, radius=18, fill=PANEL, outline=PANEL_EDGE):
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=2)


def wrap(draw, text, fnt, width):
    lines, line = [], ""
    for word in text.split():
        trial = (line + " " + word).strip()
        if draw.textlength(trial, font=fnt) <= width or not line:
            line = trial
        else:
            lines.append(line)
            line = word
    if line:
        lines.append(line)
    return lines


def paragraph(draw, xy, text, fnt, fill, width, spacing=8):
    x, y = xy
    for line in wrap(draw, text, fnt, width):
        draw.text((x, y), line, font=fnt, fill=fill)
        y += fnt.size + spacing
    return y


def triangle(draw, center, size, color):
    cx, cy = center
    half = size / 2
    points = [(cx, cy - half), (cx + half * 1.08, cy + half * 0.86), (cx - half * 1.08, cy + half * 0.86)]
    draw.polygon(points, fill=color, outline=(40, 28, 0))
    bang = font(int(size * 0.62), bold=True)
    draw.text((cx, cy + size * 0.12), "!", font=bang, fill=(40, 28, 0), anchor="mm")


def slot(draw, xy, size, stamp=None, color=None, second=None):
    """A bag slot the way the addon stamps it: the mark sits in the top-left corner."""
    x, y = xy
    draw.rounded_rectangle((x, y, x + size, y + size), radius=size // 9, fill=(16, 17, 22), outline=(96, 90, 70), width=3)
    draw.rounded_rectangle((x + 5, y + 5, x + size - 5, y + size - 5), radius=size // 12, outline=(44, 46, 58), width=2)
    if stamp is None:
        return
    stamp_font = font(int(size * 0.42), bold=True)
    if stamp == "triangle":
        triangle(draw, (x + size * 0.27, y + size * 0.29), size * 0.4, color)
        return
    tx, ty = x + size * 0.12, y + size * 0.03
    draw.text((tx, ty), stamp, font=stamp_font, fill=color, stroke_width=4, stroke_fill=(0, 0, 0))
    if second:
        tx += draw.textlength(stamp, font=stamp_font)
        draw.text((tx, ty), "/", font=stamp_font, fill=(170, 170, 170), stroke_width=4, stroke_fill=(0, 0, 0))
        tx += draw.textlength("/", font=stamp_font)
        draw.text((tx, ty), second[0], font=stamp_font, fill=second[1], stroke_width=4, stroke_fill=(0, 0, 0))


def heading(draw, title, subtitle=None, y=58):
    draw.text((70, y), title, font=font(58, bold=True), fill=GOLD)
    if subtitle:
        draw.text((72, y + 78), subtitle, font=font(28), fill=TEXT)


def footer(draw, text):
    draw.text((70, H - 58), text, font=font(22), fill=MUTED)
    draw.text((W - 70, H - 58), "WhyDoIHaveThisItem", font=font(22, bold=True), fill=(110, 116, 130), anchor="ra")


def framed(image, shot, xy, height):
    """Paste a screenshot scaled to `height` with a thin frame; returns its box and scale."""
    scale = height / shot.height
    resized = shot.resize((round(shot.width * scale), height), Image.LANCZOS)
    x, y = xy
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((x - 6, y - 6, x + resized.width + 6, y + resized.height + 6), radius=10, fill=(0, 0, 0), outline=PANEL_EDGE, width=2)
    image.paste(resized, (x, y))
    return (x, y, x + resized.width, y + resized.height), scale


def pin(draw, center, number, radius=17):
    """A small numbered marker that ties a spot on a screenshot to its explanation."""
    cx, cy = center
    draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=GOLD, outline=(0, 0, 0), width=3)
    draw.text((cx, cy - 1), str(number), font=font(int(radius * 1.25), bold=True), fill=(20, 16, 0), anchor="mm")


# ---------------------------------------------------------------------------
# The addon's window, drawn the way src/Skin.lua and src/ChecklistView.lua
# build it. The theme colors are read from src/Themes.lua, so a changed theme
# only needs a rebuild. The layout numbers below repeat the ones in
# ChecklistView.lua ("The grid every row follows") and Window.lua.
# ---------------------------------------------------------------------------

PAD, CHIP_X, CHIP_MIN, MARK_MIN, INDENT, ICON_SIZE = 8, 31, 30, 22, 52, 16
TEXT_X = INDENT + ICON_SIZE + 6
COUNT_W, BAR_W, BAR_H, BANK_W = 56, 54, 4, 64
HEADER_H, QUEST_H, ITEM_H, QUEST_GAP = 20, 20, 20, 4
TITLE_HEIGHT, LIST_LEFT, LIST_RIGHT = 24, 12, 16
INSET = {"parchment": 4, "stone": 11}  # how far a textured theme's inside starts from its edge
READY_GREEN, BANK_RED = (125, 255, 90), (255, 80, 80)


def load_themes():
    """Every theme in src/Themes.lua, in its order: id -> {id, name, colors}."""
    with open(os.path.join(ROOT, "src", "Themes.lua"), encoding="utf-8") as handle:
        text = handle.read()
    themes = {}
    for match in re.finditer(r'id = "(\w+)",\s*name = "(\w+)",\s*colors = \{(.*?)\}', text, re.S):
        colors = {slot: rgb(value) for slot, value in re.findall(r'(\w+) = "([0-9a-fA-F]{6})"', match.group(3))}
        themes[match.group(1)] = {"id": match.group(1), "name": match.group(2), "colors": colors}
    return themes


def game_font(size, bold=False):
    """A stand-in for the game's font. Drop FRIZQT__.TTF into the system fonts for the real one."""
    return load_font(["FRIZQT__.TTF", "palab.ttf" if bold else "pala.ttf",
                      "georgiab.ttf" if bold else "georgia.ttf",
                      "DejaVuSerif-Bold.ttf" if bold else "DejaVuSerif.ttf"], size)


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def blend(image, box, color, alpha=1.0, radius=0):
    """Fill a box with a color at some opacity, like a texture with an alpha."""
    x0, y0, x1, y1 = (round(v) for v in box)
    if x1 <= x0 or y1 <= y0:
        return
    mask = Image.new("L", (x1 - x0, y1 - y0), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, x1 - x0 - 1, y1 - y0 - 1), radius=round(radius), fill=round(255 * alpha))
    image.paste(Image.new("RGB", mask.size, color), (x0, y0), mask)


def ink(draw, xy, text, fnt, color, anchor="lm"):
    """Themes.Ink: light ink keeps the game's black drop shadow, dark ink is drawn without one."""
    if 0.299 * color[0] + 0.587 * color[1] + 0.114 * color[2] >= 127.5:
        off = max(1, round(fnt.size / 12))
        draw.text((xy[0] + off, xy[1] + off), text, font=fnt, fill=(0, 0, 0), anchor=anchor)
    draw.text(xy, text, font=fnt, fill=color, anchor=anchor)


def fit(draw, text, fnt, width):
    if draw.textlength(text, font=fnt) <= width:
        return text
    while text and draw.textlength(text + "\u2026", font=fnt) > width:
        text = text[:-1]
    return text.rstrip() + "\u2026"


def noise(size, grid, rnd):
    field = Image.new("L", grid)
    field.putdata([rnd.randrange(256) for _ in range(grid[0] * grid[1])])
    return field.resize(size, Image.BICUBIC)


def parchment(width, height, seed=7):
    """The quest log's paper, near enough: mottled tan, darker toward the edges. Same every run."""
    rnd = random.Random(seed)
    size = (width, height)
    blotches = Image.blend(noise(size, (5, 4), rnd), noise(size, (22, 14), rnd), 0.35)
    paper = Image.composite(Image.new("RGB", size, (236, 200, 142)), Image.new("RGB", size, (196, 156, 100)), blotches)
    grain = noise(size, (max(2, width // 3), max(2, height // 3)), rnd)
    paper = Image.blend(paper, Image.merge("RGB", [grain] * 3), 0.035)
    edge = Image.radial_gradient("L").resize(size).point(lambda v: int(max(0, v - 120) * 0.75))
    return Image.composite(Image.new("RGB", size, (150, 108, 62)), paper, edge)


def chip(image, s, x, cy, parts, min_w=0, anchor="center", fnt=None, height=16):
    """Skin.Chip: the dark rounded chip that numbers, marks and tags sit on. parts: [(text, color)]."""
    draw = ImageDraw.Draw(image)
    fnt = fnt or game_font(round(10 * s))
    widths = [11 * s if text == "triangle" else draw.textlength(text, font=fnt) for text, _ in parts]
    w = max(sum(widths) + 8 * s, min_w * s)
    x0 = x - w / 2 if anchor == "center" else x - w
    box = (x0, cy - height * s / 2, x0 + w, cy + height * s / 2)
    blend(image, box, (0, 0, 0), 0.8, radius=3 * s)
    draw.rounded_rectangle(tuple(round(v) for v in box), radius=round(3 * s), outline=(70, 64, 54))
    tx = x0 + (w - sum(widths)) / 2
    for (text, color), tw in zip(parts, widths):
        if text == "triangle":
            triangle(draw, (tx + tw / 2, cy - s), 11 * s, color)
        else:
            draw.text((tx, cy), text, font=fnt, fill=color, anchor="lm")
        tx += tw
    return box


def item_icon(name, size):
    return Image.open(os.path.join(SHOTS, "icons", name + ".png")).convert("RGB").resize((size, size), Image.LANCZOS)


def draw_list(layer, theme, s, zones, loose=()):
    """RenderChecklist: zone headers, quests, items, then the leftover items by mark.

    zones: [{name, summary, collapsed, quests: [{n, title, ready, bare, pin, items: [
               {icon, name, have, need, bank, bags, source, quality, pin, source_pin}]}]}]
    loose: [{mark: (symbol, color), name, summary, pin}]   (drawn folded)
    Returns {pin: y in pixels} and the height the rows take, in pixels.
    """
    c = theme["colors"]
    draw = ImageDraw.Draw(layer)
    width = layer.width / s
    f12, f10 = game_font(round(12 * s)), game_font(round(10 * s))
    pins = {}

    def header(y, title, summary, collapsed, mark=None):
        blend(layer, (0, y * s, width * s, (y + HEADER_H) * s), c["HEADER_BG"], 0.95)
        cx, cy, r = 11 * s, (y + HEADER_H / 2) * s, 4 * s
        points = [(cx - r * 0.7, cy - r), (cx + r * 0.8, cy), (cx - r * 0.7, cy + r)] if collapsed else \
                 [(cx - r, cy - r * 0.7), (cx + r, cy - r * 0.7), (cx, cy + r * 0.8)]
        draw.polygon(points, fill=c["HEADER_TEXT"])
        summary_w = draw.textlength(summary, font=f10)
        ink(draw, ((width - 8) * s, cy), summary, f10, mix(c["HEADER_BG"], c["HEADER_TEXT"], 0.85), anchor="rm")
        left = 22
        if mark:
            chip(layer, s, CHIP_X * s, cy, [mark], MARK_MIN, fnt=f10)
            left = INDENT
        ink(draw, (left * s, cy), fit(draw, title, f12, (width - 8 - left - 10) * s - summary_w), f12, c["HEADER_TEXT"])

    def item_row(y, item, column):
        cy = (y + ITEM_H / 2) * s
        edge = item.get("quality") or c["DIVIDER"]
        draw.rectangle((round((INDENT - 1) * s), round(cy - 9 * s), round((INDENT + 17) * s), round(cy + 9 * s)), fill=edge)
        size = round(16 * s)
        layer.paste(item_icon(item["icon"], size), (round(INDENT * s), round(cy - size / 2)))
        right = width - PAD
        if item.get("bank"):
            chip(layer, s, right * s, cy, [("%d in bank" % item["bank"], BANK_RED)], anchor="right", fnt=f10)
        right -= column
        name_right = right - COUNT_W - 8
        if item.get("need"):
            have, need = item["have"], item["need"]
            ink(draw, (right * s, cy), "%d/%d" % (have, need), f10, c["TEXT"], anchor="rm")
            bar_right = right - COUNT_W - 6
            box = ((bar_right - BAR_W) * s, cy - BAR_H * s / 2, bar_right * s, cy + BAR_H * s / 2)
            blend(layer, box, c["BAR_TRACK"])
            part = min(have / need, 1)
            if part > 0:
                blend(layer, (box[0], box[1], box[0] + BAR_W * s * part, box[3]), c["BAR_DONE" if part >= 1 else "BAR_FILL"])
            name_right = bar_right - BAR_W - 10
        elif item.get("bags"):
            ink(draw, (right * s, cy), "%d in bags" % item["bags"], f10, c["TEXT"], anchor="rm")
        elif not item.get("bank"):
            ink(draw, (right * s, cy), "none yet", f10, c["MUTED"], anchor="rm")
        ink(draw, (TEXT_X * s, cy), fit(draw, item["name"], f12, (name_right - TEXT_X) * s), f12, c["TEXT"])

    y = 4
    for zone in zones:
        header(y, zone["name"], zone["summary"], zone.get("collapsed"))
        if "pin" in zone:
            pins[zone["pin"]] = (y + HEADER_H / 2) * s
        y += HEADER_H + 4
        if not zone.get("collapsed"):
            for index, quest in enumerate(zone["quests"]):
                if index > 0:
                    blend(layer, (INDENT * s, y * s, (width - PAD) * s, y * s + max(1, round(s))), c["DIVIDER"], 0.55)
                    y += QUEST_GAP + 1
                cy = (y + QUEST_H / 2) * s
                if "pin" in quest:
                    pins[quest["pin"]] = cy
                number = quest["n"]
                chip(layer, s, CHIP_X * s, cy, [("#%d" % number, rgb(PALETTE[(number - 1) % len(PALETTE)]))], CHIP_MIN, fnt=f10)
                title_right = width - PAD
                if quest.get("ready"):
                    box = chip(layer, s, (width - PAD) * s, cy, [("Ready to turn in", READY_GREEN)], anchor="right", fnt=f10)
                    title_right = box[0] / s - 8
                ink(draw, (INDENT * s, cy), fit(draw, quest["title"], f12, (title_right - INDENT) * s), f12, c["TEXT"])
                y += QUEST_H
                items = quest.get("items", [])
                if not items and not quest.get("bare"):
                    ink(draw, (INDENT * s, (y + 6) * s), "No items to collect", f10, c["MUTED"])
                    y += 14 + 2
                column = BANK_W if any(item.get("bank") for item in items) else 0
                for item in items:
                    item_row(y, item, column)
                    if "pin" in item:
                        pins[item["pin"]] = (y + ITEM_H / 2) * s
                    y += ITEM_H
                    if item.get("source"):
                        ink(draw, (TEXT_X * s, (y + 6) * s), item["source"], f10, c["SOURCE"])
                        if "source_pin" in item:
                            pins[item["source_pin"]] = (y + 6) * s
                        y += 14 + 2
                y += QUEST_GAP
        y += 8

    if loose:
        y += 6
        label = "Quest items with no active quest"
        ink(draw, (PAD * s, (y + 6) * s), label, f10, c["MUTED"])
        start = PAD * s + draw.textlength(label, font=f10) + 8 * s
        blend(layer, (start, (y + 6) * s, (width - PAD) * s, (y + 6) * s + max(1, round(s))), c["DIVIDER"])
        pins["loose"] = (y + 6) * s
        y += 14 + 8
        for group in loose:
            header(y, group["name"], group["summary"], True, group["mark"])
            y += HEADER_H + 4 + 8
    return pins, y * s


def gear_icon(draw, center, radius, color, hole):
    cx, cy = center
    points = []
    for step in range(32):  # eight teeth
        angle = math.pi * 2 * step / 32
        r = radius if step % 4 in (0, 1) else radius * 0.74
        points.append((cx + math.cos(angle - 0.1) * r, cy + math.sin(angle - 0.1) * r))
    draw.polygon(points, fill=color)
    draw.ellipse((cx - radius * 0.32, cy - radius * 0.32, cx + radius * 0.32, cy + radius * 0.32), fill=hole)


def book_icon(draw, center, radius, color, gap):
    cx, cy = center
    for side in (-1, 1):
        draw.polygon([(cx + side * radius * 0.12, cy - radius * 0.55), (cx + side * radius, cy - radius * 0.78),
                      (cx + side * radius, cy + radius * 0.55), (cx + side * radius * 0.12, cy + radius * 0.8)], fill=color)
    draw.line([(cx, cy - radius * 0.6), (cx, cy + radius * 0.85)], fill=gap, width=max(1, round(radius * 0.12)))


def draw_window(theme, s, width, height, zones, loose=()):
    """Skin.Window with the checklist in it. Sizes are in the game's units; s scales them to pixels.

    Returns the window as an image, its outline as a mask, and {pin: y in pixels} for callouts.
    """
    c, kind = theme["colors"], theme["id"]
    w, h = round(width * s), round(height * s)
    inset = INSET.get(kind, 1)
    line = max(1, round(s))

    if kind == "parchment":
        image = parchment(w, h)
    elif kind == "stone":  # the game's dialog box: near-black stone
        image = Image.blend(Image.new("RGB", (w, h), (27, 25, 23)),
                            Image.merge("RGB", [noise((w, h), (w // 4, h // 4), random.Random(3))] * 3), 0.03)
    else:  # a flat theme: its background, shaded a little darker toward the bottom
        image = Image.new("RGB", (w, h), c["BG"])
        image.paste((0, 0, 0), (0, 0), Image.linear_gradient("L").resize((w, h)).point(lambda v: int(v * 0.35)))

    # the list, clipped to its scroll area
    box = (round((inset + LIST_LEFT) * s), round((inset + TITLE_HEIGHT + 8) * s),
           round((width - inset - LIST_RIGHT) * s), round((height - inset - 8) * s))
    layer = image.crop(box)
    pins, used = draw_list(layer, theme, s, zones, loose)
    image.paste(layer, box[:2])
    pins = {name: y + box[1] for name, y in pins.items()}
    draw = ImageDraw.Draw(image)
    view = box[3] - box[1]
    if used > view:  # the thin scroll thumb
        blend(image, (box[2] + 3 * s, box[1], box[2] + 6 * s, box[1] + max(16 * s, view * view / used)), c["MUTED"])

    # title bar: the title, then the book, the gear and the close button
    top, bottom = inset * s, (inset + TITLE_HEIGHT) * s
    blend(image, (inset * s, top, w - inset * s, bottom), c["TITLE_BG"], 0.85 if kind == "stone" else 1)
    blend(image, (inset * s, bottom - line, w - inset * s, bottom), c["DIVIDER"])
    mid = (top + bottom) / 2
    ink(draw, ((inset + 10) * s, mid), "Why Do I Have This Item?", game_font(round(12 * s)), c["TITLE"])
    quiet = mix(c["TITLE_BG"], c["TITLE"], 0.8)
    close_x = w - (inset + 14) * s
    arm = 3.6 * s
    for dx in (-1, 1):
        draw.line([(close_x - arm, mid - arm * dx), (close_x + arm, mid + arm * dx)], fill=quiet, width=max(2, round(1.3 * s)))
    gear_icon(draw, (close_x - 22 * s, mid), 6.5 * s, quiet, c["TITLE_BG"])
    book_icon(draw, (close_x - 44 * s, mid), 6.5 * s, quiet, c["TITLE_BG"])

    # the resize grip in the corner
    gx, gy = w - (inset + 2) * s, h - (inset + 2) * s
    for step in (4, 8, 12):
        draw.line([(gx - step * s, gy), (gx, gy - step * s)], fill=c["MUTED"], width=line)

    # the window's edge
    mask = Image.new("L", (w, h), 0)
    if kind == "parchment":  # a tooltip's rounded edge, tinted brown
        radius = round(5 * s)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, fill=255)
        draw.rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, outline=mix(c["BORDER"], (0, 0, 0), 0.45), width=round(3.2 * s))
        draw.rounded_rectangle((line, line, w - 1 - line, h - 1 - line), radius=radius, outline=c["BORDER"], width=round(1.6 * s))
    elif kind == "stone":  # the dialog box's gold trim
        radius = round(7 * s)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, fill=255)
        draw.rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, outline=(18, 15, 10), width=round(10.5 * s))
        for offset, color, thick in ((2.5, (122, 92, 34), 6.2), (3.4, (214, 174, 84), 3.6), (4.2, (255, 226, 140), 1.2), (8.4, (92, 68, 26), 1)):
            o = round(offset * s)
            draw.rounded_rectangle((o, o, w - 1 - o, h - 1 - o), radius=max(1, radius - o // 2), outline=color, width=max(1, round(thick * s)))
    else:
        mask.paste(255, (0, 0, w, h))
        draw.rectangle((0, 0, w - 1, h - 1), outline=c["BORDER"], width=line)
    return image, mask, pins


def place(image, window, mask, xy):
    """Paste a drawn window with a soft shadow under it."""
    x, y = xy
    margin = 48
    shadow = Image.new("L", (window.width + margin * 2, window.height + margin * 2), 0)
    shadow.paste(mask.point(lambda v: int(v * 0.7)), (margin, margin + 10))
    image.paste((0, 0, 0), (x - margin, y - margin), shadow.filter(ImageFilter.GaussianBlur(16)))
    image.paste(window, (x, y), mask)


# What the drawn windows show: real quests, with their icons cut from a screenshot
QUALITY_GREEN = (30, 255, 0)
LOVE_POTION = {"n": 1, "title": "The Love Potion", "pin": "quest", "items": [
    {"icon": "giant-silver-vein", "name": "Giant Silver Vein", "have": 6, "need": 10,
     "source": "Cliff Breaker +2 more, Azshara", "pin": "progress"},
    {"icon": "gromsblood", "name": "Gromsblood", "have": 2, "need": 4,
     "source": "Razorlash, Maraudon", "source_pin": "source"},
    {"icon": "nagmaras-filled-vial", "name": "Nagmara's Filled Vial", "have": 0, "need": 1, "bank": 1, "pin": "bank"},
]}
ROYAL_RESCUE = {"n": 3, "title": "The Royal Rescue", "ready": True}


def image_bags():
    image, draw = canvas()
    heading(draw, "Why do I have this item?", "Every quest item in your bags and bank says which quest it is for.")
    shot = Image.open(os.path.join(SHOTS, "bags.png")).convert("RGB")
    box, scale = framed(image, shot, (70, 200), 600)
    draw = ImageDraw.Draw(image)

    # (position of the mark in the screenshot, stamp, color, title, text)
    callouts = [
        ((82, 246), "6", PALETTE[5], "A number is a quest", "This item is for quest #6 in your quest log. The number stays the same until that quest is done."),
        ((315, 303), "X", "ff3030", "Safe to destroy", "Every quest that used this item is finished."),
        ((255, 303), "!", "4da6ff", "Keep", "This is a hand-in for a repeatable quest. The color of the ! tells you why to keep an item."),
        ((489, 303), "?", "999999", "No data", "No quest is known for this item, so the addon does not guess."),
    ]
    left, top, gap = box[2] + 60, 196, 152
    for index, (point, stamp, color, title, text) in enumerate(callouts):
        y = top + index * gap
        panel(draw, (left, y, W - 70, y + gap - 20))
        pin(draw, (left + 2, y + 2), index + 1, radius=20)
        slot(draw, (left + 34, y + 20), 92, stamp, rgb(color))
        draw.text((left + 152, y + 16), title, font=font(31, bold=True), fill=rgb(color) if stamp != "?" else TEXT)
        paragraph(draw, (left + 152, y + 58), text, font(23), TEXT, W - 70 - left - 176, spacing=5)
        # the same number on the screenshot, just below the mark it explains
        px, py = box[0] + point[0] * scale, box[1] + point[1] * scale
        draw.ellipse((px - 20, py - 20, px + 20, py + 20), outline=(255, 255, 255), width=3)
        pin(draw, (px + 20, py + 24), index + 1, radius=13)
    footer(draw, "Shown here with Bagnon. The default bags and bank are supported too.")
    image.save(os.path.join(OUT, "01-bags.png"))


def image_marks():
    image, draw = canvas()
    heading(draw, "What the marks mean", "X = destroy     ! = keep (the color says why)     ? = no data")

    panel(draw, (70, 200, 560, 800))
    draw.text((100, 222), "For a quest in your log", font=font(30, bold=True), fill=GOLD)
    slot(draw, (100, 290), 110, "3", rgb(PALETTE[1]))
    draw.text((236, 300), "A number", font=font(30, bold=True), fill=TEXT)
    paragraph(draw, (236, 344), "This item is for quest #3 in your quest log.", font(24), MUTED, 300)
    slot(draw, (100, 440), 110, "3", rgb(PALETTE[1]), second=("5", rgb(PALETTE[4])))
    draw.text((236, 450), "Two numbers", font=font(30, bold=True), fill=TEXT)
    paragraph(draw, (236, 494), "Both quest #3 and quest #5 use this item.", font(24), MUTED, 300)
    paragraph(draw, (100, 610), "Any item can carry a number, cloth and meat included, when a quest in your log asks for it.",
              font(24), TEXT, 430)

    panel(draw, (590, 200, W - 70, 800))
    draw.text((620, 222), "Quest items that match no quest in your log", font=font(30, bold=True), fill=GOLD)
    y = 280
    for stamp, color, title, text in MARKS:
        slot(draw, (620, y), 62, stamp, rgb(color))
        draw.text((704, y + 2), title, font=font(26, bold=True), fill=rgb(color) if stamp != "?" else TEXT)
        draw.text((704, y + 34), text, font=font(22), fill=TEXT)
        y += 73
    footer(draw, "In game, the book button on the checklist shows this key. The addon never deletes anything.")
    image.save(os.path.join(OUT, "03-marks.png"))


def image_checklist():
    image, draw = canvas()
    heading(draw, "The checklist", "Every quest by zone: what you have, what is missing, and where to get it.")
    zones = [
        {"name": "Blackrock Depths", "summary": "3 quests \u00b7 1 needs items \u00b7 1 in bank", "quests": [
            LOVE_POTION, {"n": 2, "title": "Operation: Death to Angerforge"}, ROYAL_RESCUE]},
        {"name": "Blackrock Spire", "summary": "5 quests \u00b7 4 need items \u00b7 3 in bank", "collapsed": True},
        {"name": "Burning Steppes", "summary": "1 quest \u00b7 1 needs items", "collapsed": True},
    ]
    loose = [
        {"mark": ("X", rgb("ff3030")), "name": "Safe to destroy \u00b7 every quest that used it is finished", "summary": "2 items"},
        {"mark": ("!", rgb("ffd100")), "name": "Keep \u00b7 for a quest you haven't picked up", "summary": "1 item"},
        {"mark": ("?", rgb("999999")), "name": "No data \u00b7 no quest is known for this item, so keep it if unsure", "summary": "3 items"},
    ]
    scale = 1.36
    window, mask, pins = draw_window(load_themes()["parchment"], scale, 460, 466, zones, loose)
    x, y = W - 70 - window.width, 192
    place(image, window, mask, (x, y))
    draw = ImageDraw.Draw(image)

    points = [
        ("quest", "Every quest, under its number", "Grouped by zone like your quest log, with the zone you are standing in first. Click a zone to fold it away."),
        ("progress", "Progress on every item", "A bar and a count for what the quest still needs. A quest you can hand in says \"Ready to turn in\"."),
        ("source", "Where to get what is missing", "The blue line names what drops, holds or sells the item, and the zone."),
        ("bank", "What you left in the bank", "A red tag on the item, and a count in its zone's header."),
        ("loose", "Leftovers, sorted by mark", "Quest items for no quest in your log come last, one section per mark."),
    ]
    right = x - 70
    top = 200
    for index, (name, title, text) in enumerate(points):
        pin(draw, (90, top + 20), index + 1, radius=20)
        draw.text((130, top - 2), title, font=font(29, bold=True), fill=TEXT)
        top = paragraph(draw, (130, top + 40), text, font(22), MUTED, right - 130, spacing=5) + 24
        pin(draw, (x - 2, y + pins[name]), index + 1, radius=12)
    # the last one points at the two buttons in the title bar
    pin(draw, (90, top + 20), len(points) + 1, radius=20)
    draw.text((130, top - 2), "The key and the settings, one click away", font=font(29, bold=True), fill=TEXT)
    paragraph(draw, (130, top + 40), "The book shows what every mark means. The gear holds the themes, the size of the "
              "numbers on your items, and a switch for everything else.", font(22), MUTED, right - 130, spacing=5)
    pin(draw, (x + window.width - round(52 * scale), y), len(points) + 1, radius=12)
    footer(draw, "Type /why, or click the minimap button. Drag the corner to resize the window.")
    image.save(os.path.join(OUT, "04-checklist.png"))


def image_themes():
    image, draw = canvas()
    heading(draw, "Five themes", "Parchment is the default. Stone, Night, Horde and Alliance are one click away.")
    themes = load_themes()
    zones = [{"name": "Blackrock Depths", "summary": "3 quests \u00b7 1 needs items \u00b7 1 in bank",
              "quests": [LOVE_POTION, ROYAL_RESCUE]}]
    scale = 1.33
    others = [theme for theme in themes.values() if theme["id"] != "parchment"]
    for index, theme in enumerate(others):
        window, mask, _ = draw_window(theme, scale, 500, 212, zones)
        gap = 50
        x = (W - 2 * window.width - gap) // 2 + (index % 2) * (window.width + gap)
        y = 218 + (index // 2) * (window.height + 44)
        draw = ImageDraw.Draw(image)
        draw.text((x + 2, y - 38), theme["name"], font=font(27, bold=True), fill=TEXT)
        place(image, window, mask, (x, y))
    draw = ImageDraw.Draw(image)
    footer(draw, "Pick one in the settings: the gear button, or /why options. Marks and numbers keep their colors.")
    image.save(os.path.join(OUT, "05-themes.png"))


def image_how():
    image, draw = canvas()
    heading(draw, "How it works", "Three things to know.")
    card_w, gap, top, bottom = 466, 31, 200, 740
    quests = ["Rubble Rummage", "Violence Into Verdure", "Head Scratcher"]
    for index in range(3):
        x = 70 + index * (card_w + gap)
        panel(draw, (x, top, x + card_w, bottom))
        draw.text((x + 30, top + 24), str(index + 1), font=font(64, bold=True), fill=(70, 76, 96))
        title = ["Quests get a number", "Their items carry it", "The rest get a mark"][index]
        draw.text((x + 84, top + 40), title, font=font(32, bold=True), fill=GOLD)
        inner_top = top + 140
        if index == 0:
            theme = load_themes()["parchment"]
            paper = parchment(card_w - 60, 200, seed=11)
            zone = {"name": "Mount Hyjal", "summary": "3 quests", "quests": [
                {"n": row + 1, "title": name, "bare": True} for row, name in enumerate(quests)]}
            draw_list(paper, theme, 1.85, [zone])
            edge = Image.new("L", paper.size, 0)
            ImageDraw.Draw(edge).rounded_rectangle((0, 0, paper.width - 1, paper.height - 1), radius=9, fill=255)
            image.paste(paper, (x + 30, inner_top), edge)
            draw.rounded_rectangle((x + 30, inner_top, x + 29 + paper.width, inner_top + paper.height - 1), radius=9,
                                   outline=theme["colors"]["BORDER"], width=3)
            text = "Each quest in your log gets a number. It never changes until you turn the quest in or drop it."
        elif index == 1:
            for col in range(3):
                slot(draw, (x + 40 + col * 132, inner_top + 20), 118, str(col + 1), rgb(PALETTE[col]))
            text = "The number appears on the quest's items in your bags and bank. Match the number and grab the item."
        else:
            for col, (stamp, color) in enumerate([("X", "ff3030"), ("!", "ffd100"), ("?", "999999")]):
                slot(draw, (x + 40 + col * 132, inner_top + 20), 118, stamp, rgb(color))
                label = ["destroy", "keep", "no data"][col]
                draw.text((x + 40 + col * 132 + 59, inner_top + 158), label, font=font(22), fill=MUTED, anchor="ma")
            text = "Quest items that match no quest in your log get a mark instead. Hover over one to see why."
        paragraph(draw, (x + 30, inner_top + 230), text, font(24), TEXT, card_w - 60)
    footer(draw, "The addon only labels items. It never deletes or moves anything.")
    image.save(os.path.join(OUT, "02-how-it-works.png"))


def image_logo():
    size = 400
    image = Image.new("RGB", (size, size), BG_BOTTOM)
    draw = ImageDraw.Draw(image)
    for y in range(size):
        t = y / (size - 1)
        draw.line([(0, y), (size, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip((34, 37, 50), (12, 13, 18))))
    draw.rounded_rectangle((44, 44, 356, 356), radius=34, fill=(16, 17, 22), outline=(150, 128, 60), width=8)
    draw.rounded_rectangle((60, 60, 340, 340), radius=24, outline=(52, 54, 68), width=3)
    draw.text((200, 222), "?", font=font(250, bold=True), fill=GOLD, anchor="mm", stroke_width=6, stroke_fill=(0, 0, 0))
    draw.text((74, 52), "3", font=font(92, bold=True), fill=rgb(PALETTE[1]), stroke_width=7, stroke_fill=(0, 0, 0))
    image.save(os.path.join(OUT, "logo.png"))


def image_game_icons():
    """The icons the addon itself shows in game. The game wants power-of-two sizes."""
    media = os.path.join(ROOT, "media")
    os.makedirs(media, exist_ok=True)

    # addon list icon: the logo, square
    Image.open(os.path.join(OUT, "logo.png")).resize((128, 128), Image.LANCZOS).save(os.path.join(media, "icon.png"))

    # minimap button: round, with clear corners, and only the question mark (the 3 is unreadable that small)
    big = 256
    image = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    draw.ellipse((4, 4, big - 4, big - 4), fill=(16, 17, 22, 255))
    draw.text((big / 2, big / 2 + 6), "?", font=font(250, bold=True), fill=GOLD, anchor="mm", stroke_width=8, stroke_fill=(0, 0, 0))
    image.resize((64, 64), Image.LANCZOS).save(os.path.join(media, "minimap.png"))


def main():
    os.makedirs(OUT, exist_ok=True)
    missing = [name for name in ("bags.png", "icons") if not os.path.exists(os.path.join(SHOTS, name))]
    if missing:
        print("missing screenshots in %s: %s" % (SHOTS, ", ".join(missing)))
        return 1
    for build in (image_bags, image_marks, image_checklist, image_how, image_themes, image_logo, image_game_icons):
        build()
    for name in sorted(os.listdir(OUT)):
        print("wrote curseforge/images/" + name)
    print("wrote media/icon.png and media/minimap.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
