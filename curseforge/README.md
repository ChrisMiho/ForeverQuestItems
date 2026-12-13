# CurseForge listing

What is needed to list the addon on CurseForge, and to keep the listing in
step with the addon. None of this ships in the addon zip.

| File | What it is |
|---|---|
| `PROJECT.md` | Every field of the project form, with the value to paste. Start here. |
| `description.md` | The project description, in Markdown. |
| `images/logo.png` | The project logo, 400 x 400. |
| `images/01` to `04` | The gallery images, 1600 x 900. |
| `screenshots/` | The real screenshots the images are built from, cropped to the addon's windows, with names blurred. |

## Rebuilding the images

```bash
python scripts/make_listing_images.py
```

It needs Python 3 and Pillow (`pip install pillow`). Images 01 and 03 are built
around the screenshots in `screenshots/`; 02 and 04 are drawn by the script.
The marks and their colours are repeated at the top of the script: when a mark
changes in `src/Marks.lua`, change it there too and rebuild.

## Screenshots

Only two real screenshots are in use, because they were the only current ones
that showed the addon working:

- `bags.png`: Bagnon's inventory, with numbers, `X`, `!` and `?` on items.
- `checklist.png`: the checklist window.

To replace or add one: crop it to the addon's own window, blur any character,
guild or friend name (the bag title carries the character's name), save it in
`screenshots/`, and rebuild.

**`checklist.png` is out of date.** It shows the checklist before it was
grouped into collapsible zones, so image 03 no longer matches the addon. Take a
new screenshot of `/why list` and rebuild.

Worth taking, to make the listing stronger:

1. **The guide window** (`/why`). The existing screenshot of it predates the
   reworded lines and the `/why` change, so it is not used.
2. **The quest log** with numbers on the titles and a banker icon on one.
3. **A tooltip on a numbered item**, showing the quest number, zone and name.
4. **A tooltip on a red `X` item**, showing "Safe to destroy" and the quest.
5. **The default bags, without Bagnon.** The description says they are
   supported, and nobody has yet looked at them in game.

## Keeping it current

The listing goes stale when a mark, a command or a window changes. After such a
change: update `description.md`, rebuild the images, and paste the description
into CurseForge again. The gallery images have to be uploaded again by hand.
