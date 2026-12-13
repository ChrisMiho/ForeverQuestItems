#!/usr/bin/env python3
"""Build the images for the CurseForge listing.

Reads the cleaned screenshots in curseforge/screenshots/ (names already blurred)
and writes the finished images to curseforge/images/. It also writes the two
icons the addon shows in game (addon list and minimap button) to media/.

    python scripts/make_listing_images.py

Needs Pillow (pip install pillow). The marks and their colours are repeated
here from src/Marks.lua and src/Util.lua: when a mark changes there, change it
here and run this again. Images 02 and 03 are drawn by this script; 01 and 04
are built around real screenshots. The numbers in the file names are the order
to upload them in.
"""

import os
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, "curseforge", "screenshots")
OUT = os.path.join(ROOT, "curseforge", "images")

W, H = 1600, 900
BG_TOP, BG_BOTTOM = (22, 24, 32), (12, 13, 18)
PANEL, PANEL_EDGE = (30, 33, 43), (58, 62, 78)
GOLD, TEXT, MUTED = (255, 209, 0), (236, 234, 229), (160, 166, 178)

# quest number colours, from PALETTE in src/Util.lua
PALETTE = ["ffd100", "40c8ff", "7dff5a", "ff7d3c", "e68cff", "ffffff", "ff5a8c", "3cf0c8", "c8b46e", "9aa5ff"]
# marks, from MARKS in src/Marks.lua: (symbol, colour, short meaning, explanation)
MARKS = [
    ("X", "ff3030", "Safe to destroy", "Every quest that used it is finished."),
    ("!", "ffd100", "Keep", "A quest you have not picked up needs it, or it starts one."),
    ("!", "4da6ff", "Keep", "A hand-in for a repeatable quest."),
    ("!", "d580ff", "Keep", "For a holiday or seasonal event quest."),
    ("!", "7dff5a", "Keep", "It opens a dungeon, summons a boss, or is a quest reward you reuse."),
    ("triangle", "ffb020", "Not sure", "A quest is known for it, but not whether you still need it. Check the tooltip."),
    ("?", "999999", "No data", "No quest is known for it. Keep it if unsure."),
]


def rgb(hex_colour):
    return tuple(int(hex_colour[i:i + 2], 16) for i in (0, 2, 4))


def font(size, bold=False):
    names = ["segoeuib.ttf", "arialbd.ttf", "DejaVuSans-Bold.ttf"] if bold else ["segoeui.ttf", "arial.ttf", "DejaVuSans.ttf"]
    folders = ["C:/Windows/Fonts", "/usr/share/fonts/truetype/dejavu", "/Library/Fonts", ""]
    for name in names:
        for folder in folders:
            try:
                return ImageFont.truetype(os.path.join(folder, name), size)
            except OSError:
                pass
    return ImageFont.load_default()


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


def triangle(draw, centre, size, colour):
    cx, cy = centre
    half = size / 2
    points = [(cx, cy - half), (cx + half * 1.08, cy + half * 0.86), (cx - half * 1.08, cy + half * 0.86)]
    draw.polygon(points, fill=colour, outline=(40, 28, 0))
    bang = font(int(size * 0.62), bold=True)
    draw.text((cx, cy + size * 0.12), "!", font=bang, fill=(40, 28, 0), anchor="mm")


def slot(draw, xy, size, stamp=None, colour=None, second=None):
    """A bag slot the way the addon stamps it: the mark sits in the top-left corner."""
    x, y = xy
    draw.rounded_rectangle((x, y, x + size, y + size), radius=size // 9, fill=(16, 17, 22), outline=(96, 90, 70), width=3)
    draw.rounded_rectangle((x + 5, y + 5, x + size - 5, y + size - 5), radius=size // 12, outline=(44, 46, 58), width=2)
    if stamp is None:
        return
    stamp_font = font(int(size * 0.42), bold=True)
    if stamp == "triangle":
        triangle(draw, (x + size * 0.27, y + size * 0.29), size * 0.4, colour)
        return
    tx, ty = x + size * 0.12, y + size * 0.03
    draw.text((tx, ty), stamp, font=stamp_font, fill=colour, stroke_width=4, stroke_fill=(0, 0, 0))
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


def pin(draw, centre, number, radius=17):
    """A small numbered marker that ties a spot on a screenshot to its explanation."""
    cx, cy = centre
    draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=GOLD, outline=(0, 0, 0), width=3)
    draw.text((cx, cy - 1), str(number), font=font(int(radius * 1.25), bold=True), fill=(20, 16, 0), anchor="mm")


def image_bags():
    image, draw = canvas()
    heading(draw, "Why do I have this item?", "Every quest item in your bags and bank says which quest it is for.")
    shot = Image.open(os.path.join(SHOTS, "bags.png")).convert("RGB")
    box, scale = framed(image, shot, (70, 200), 600)
    draw = ImageDraw.Draw(image)

    # (position of the mark in the screenshot, stamp, colour, title, text)
    callouts = [
        ((82, 246), "6", PALETTE[5], "A number is a quest", "This item is for quest #6 in your quest log. The number stays the same until that quest is done."),
        ((315, 303), "X", "ff3030", "Safe to destroy", "Every quest that used this item is finished."),
        ((255, 303), "!", "4da6ff", "Keep", "This is a hand-in for a repeatable quest. The colour of the ! tells you why to keep an item."),
        ((489, 303), "?", "999999", "No data", "No quest is known for this item, so the addon does not guess."),
    ]
    left, top, gap = box[2] + 60, 196, 152
    for index, (point, stamp, colour, title, text) in enumerate(callouts):
        y = top + index * gap
        panel(draw, (left, y, W - 70, y + gap - 20))
        pin(draw, (left + 2, y + 2), index + 1, radius=20)
        slot(draw, (left + 34, y + 20), 92, stamp, rgb(colour))
        draw.text((left + 152, y + 16), title, font=font(31, bold=True), fill=rgb(colour) if stamp != "?" else TEXT)
        paragraph(draw, (left + 152, y + 58), text, font(23), TEXT, W - 70 - left - 176, spacing=5)
        # the same number on the screenshot, just below the mark it explains
        px, py = box[0] + point[0] * scale, box[1] + point[1] * scale
        draw.ellipse((px - 20, py - 20, px + 20, py + 20), outline=(255, 255, 255), width=3)
        pin(draw, (px + 20, py + 24), index + 1, radius=13)
    footer(draw, "Shown here with Bagnon. The default bags and bank are supported too.")
    image.save(os.path.join(OUT, "01-bags.png"))


def image_marks():
    image, draw = canvas()
    heading(draw, "What the marks mean", "X = destroy     ! = keep (the colour says why)     ? = no data")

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
    for stamp, colour, title, text in MARKS:
        slot(draw, (620, y), 62, stamp, rgb(colour))
        draw.text((704, y + 2), title, font=font(26, bold=True), fill=rgb(colour) if stamp != "?" else TEXT)
        draw.text((704, y + 34), text, font=font(22), fill=TEXT)
        y += 73
    footer(draw, "Hover over any item to see its quest, zone and reason. The addon never deletes anything.")
    image.save(os.path.join(OUT, "03-marks.png"))


def image_checklist():
    image, draw = canvas()
    heading(draw, "The checklist", "Every quest by zone: what you have, what is missing, and where to get it.")
    zone = Image.open(os.path.join(SHOTS, "checklist-zone.png")).convert("RGB")
    zones = Image.open(os.path.join(SHOTS, "checklist-zones.png")).convert("RGB")
    box, _ = framed(image, zone, (W - 70 - round(zone.width * 610 / zone.height), 200), 610)
    draw = ImageDraw.Draw(image)
    right = box[0] - 60

    points = [
        ("Progress on every item", "3/6 means three of six collected. A quest you can hand in says ready."),
        ("Where to get what is missing", "The blue line names what drops, holds or sells the item, and the zone."),
        ("Nothing left in the bank", "Items sitting in the bank show in red, on the item and on its zone."),
    ]
    y = 204
    for index, (title, text) in enumerate(points):
        colour = rgb(PALETTE[index % len(PALETTE)])
        draw.ellipse((70, y + 2, 110, y + 42), fill=(16, 17, 22), outline=colour, width=3)
        draw.text((90, y + 21), str(index + 1), font=font(22, bold=True), fill=colour, anchor="mm")
        draw.text((130, y - 2), title, font=font(29, bold=True), fill=TEXT)
        y = paragraph(draw, (130, y + 40), text, font(22), MUTED, right - 130, spacing=5) + 22

    # the same window with every zone folded
    strip_h = 246
    strip_w = round(zones.width * strip_h / zones.height)
    top = H - 84 - strip_h
    draw.text((70, top - 46), "Fold a zone away with a click. Each one says what it still needs.", font=font(22, bold=True), fill=GOLD)
    framed(image, zones, (76, top), strip_h)
    draw = ImageDraw.Draw(image)
    footer(draw, "/why list, or right-click the minimap button")
    image.save(os.path.join(OUT, "04-checklist.png"))


def image_how():
    image, draw = canvas()
    heading(draw, "How it works", "Three things to know.")
    card_w, gap, top, bottom = 466, 31, 200, 740
    quests = [("#1", "[58] Rubble Rummage"), ("#2", "[56] Violence Into Verdure"), ("#3", "[57] Head Scratcher")]
    for index in range(3):
        x = 70 + index * (card_w + gap)
        panel(draw, (x, top, x + card_w, bottom))
        draw.text((x + 30, top + 24), str(index + 1), font=font(64, bold=True), fill=(70, 76, 96))
        title = ["Quests get a number", "Their items carry it", "The rest get a mark"][index]
        draw.text((x + 84, top + 40), title, font=font(32, bold=True), fill=GOLD)
        inner_top = top + 140
        if index == 0:
            for row, (number, name) in enumerate(quests):
                ry = inner_top + row * 66
                draw.rounded_rectangle((x + 30, ry, x + card_w - 30, ry + 52), radius=8, fill=(16, 17, 22), outline=(44, 46, 58))
                draw.text((x + 46, ry + 9), number, font=font(26, bold=True), fill=rgb(PALETTE[row]))
                draw.text((x + 100, ry + 9), name, font=font(26), fill=(230, 190, 60))
            text = "Each quest in your log gets a number. It never changes until you turn the quest in or drop it."
        elif index == 1:
            for col in range(3):
                slot(draw, (x + 40 + col * 132, inner_top + 20), 118, str(col + 1), rgb(PALETTE[col]))
            text = "The number appears on the quest's items in your bags and bank. Match the number and grab the item."
        else:
            for col, (stamp, colour) in enumerate([("X", "ff3030"), ("!", "ffd100"), ("?", "999999")]):
                slot(draw, (x + 40 + col * 132, inner_top + 20), 118, stamp, rgb(colour))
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
    missing = [name for name in ("bags.png", "checklist-zone.png", "checklist-zones.png") if not os.path.exists(os.path.join(SHOTS, name))]
    if missing:
        print("missing screenshots in %s: %s" % (SHOTS, ", ".join(missing)))
        return 1
    for build in (image_bags, image_marks, image_checklist, image_how, image_logo, image_game_icons):
        build()
    for name in sorted(os.listdir(OUT)):
        print("wrote curseforge/images/" + name)
    print("wrote media/icon.png and media/minimap.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
