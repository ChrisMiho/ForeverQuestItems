# CurseForge listing kit

Everything the CurseForge project needs, in the order the form asks for it.
Work down this page. None of this ships in the addon zip.

| What | Where |
|---|---|
| Summary (the short description) | [`summary.txt`](summary.txt) |
| Description (the long one) | [`description.md`](description.md) |
| Logo | [`images/logo.png`](images/logo.png) |
| Gallery images, numbered in upload order | [`images/`](images/) |
| Every other field | this page |

`screenshots/` holds the raw material the images are built from. Nothing in it
is uploaded.

## 1. Basics

| Field | Value |
|---|---|
| Game | World of Warcraft |
| Project type | Addons |
| Name | `Why Do I Have This Item?` |
| Summary | the one line in `summary.txt` (at most 100 characters) |
| Main category | Quests & Leveling |
| Additional categories | Bags & Inventory |
| License | GNU General Public License version 3 (GPLv3) |
| Language | English |

If the name with a question mark is refused or the web address comes out
oddly, use `WhyDoIHaveThisItem`.

## 2. Logo

Upload `images/logo.png` (400 x 400).

## 3. Description

Switch the editor to Markdown and paste the whole of `description.md`.

Its text is written to the page's column: 836 pixels of 16-pixel Lato, about
105 characters. Every bullet and table cell fits on one line there, so nothing
wraps to leave one word alone. Keep a new line under about 100 characters, and
keep the first column of a table to one or two short words.

Its five images load straight from this GitHub repository, so nothing has to
be uploaded or linked by hand for the description. Two things follow from
that:

- **Push to `main` before pasting.** The description shows whatever images are
  on GitHub's `main` branch. A rebuilt image appears on CurseForge by itself
  once it is pushed, though it can take a few minutes for the old copy to
  expire.
- **CurseForge keeps its own copy of each image.** If a rebuilt image does not
  show up, raise the `?v=2` at the end of the image addresses in
  `description.md` by one and paste the description again: a new address makes
  CurseForge fetch the image afresh.
- **The addresses contain the repository's name** (`ChrisMiho/WhyDoIHaveThisItem`).
  If the repository is renamed on GitHub, replace that name throughout
  `description.md` and here, and paste the description again.

If CurseForge ever refuses images from another site, upload the gallery
images first and swap each `https://raw.githubusercontent.com/...` address for
the one CurseForge gives that image.

## 4. Gallery images

Upload the five numbered files in `images/` in order. The first is the one
shown in search results.

| File | Title | Description |
|---|---|---|
| `01-bags.png` | Every quest item says which quest it is for | A real bag: numbers on the items of quests in the log, marks on the rest. |
| `02-how-it-works.png` | How it works | Quests get a number, their items carry it, the rest get a mark. |
| `03-marks.png` | What the marks mean | The full key: X to destroy, ! to keep, ? for no data. |
| `04-checklist.png` | The checklist | Your quests by zone, with each item's progress, what is in the bank, and where to get what is missing. |
| `05-themes.png` | Five themes | Parchment is the default; Stone, Night, Horde and Alliance are in the settings. |

## 5. Links

| Field | Value |
|---|---|
| Source | `https://github.com/ChrisMiho/WhyDoIHaveThisItem` |
| Issues | `https://github.com/ChrisMiho/WhyDoIHaveThisItem/issues` |
| Wiki | leave empty |

## 6. Relations

| Addon | Relation | Why |
|---|---|---|
| [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) | **Required dependency** | The quest database. The CurseForge app installs it with the addon and keeps it updated by itself. |
| [Questie](https://www.curseforge.com/wow/addons/questie) | Optional dependency | Adds seasonal event information. |
| [Bagnon](https://www.curseforge.com/wow/addons/bagnon) | Optional dependency | Numbers on Bagnon's buttons, and its memory of the bank. |

QuestieDB is required, not bundled. It stays its own addon with its own
updates, so players get its newest quest data without a new release of this
addon. This is how Questie itself lists it.

Set the relations by hand for the first file. After automatic uploads are
switched on, `.pkgmeta` sets them on every release.

## 7. The first file

Upload the plain zip from the latest GitHub release
(`WhyDoIHaveThisItem-<version>-forever.zip` from
https://github.com/ChrisMiho/WhyDoIHaveThisItem/releases/latest). Do not upload the
one ending in `-with-QuestieDB.zip`: on CurseForge QuestieDB is a required
dependency and must not be bundled.

| Field | Value |
|---|---|
| Display name | the version, for example `v1.0.5` |
| Release type | Release |
| Game version | the World of Warcraft: Forever version that matches Interface 16001 |
| Changelog | the matching section of `CHANGELOG.md`, type Markdown |

## 8. Once the project is approved: automatic uploads

Releases can then go to CurseForge by themselves. The release workflow already
passes the key to the packager; it needs these two things from you, and
uploads nothing until both are there.

1. **Project ID.** Done: the project's ID is 1873599, and
   `WhyDoIHaveThisItem.toc` carries it as `## X-Curse-Project-ID: 1873599`.

2. **API token.** On CurseForge, create one under your account's API tokens.
   In the GitHub repository go to Settings, Secrets and variables, Actions, and
   add a repository secret named `CF_API_KEY` with the token as its value.

From then on, pushing a version tag publishes to GitHub and CurseForge
together. Check the first automatic upload by hand: the packager has to
recognize the Forever game version, and the first run is the test of that.

---

# Keeping the listing current

The listing goes stale when a mark, a command or a window changes. Then:

1. Update `description.md` (and `summary.txt` if the pitch changed).
2. Rebuild the images, below.
3. Commit and push. The description's images update by themselves.
4. Paste `description.md` into CurseForge again if its text changed.
5. Upload the changed gallery images again; the gallery does not follow GitHub.

## Rebuilding the images

```bash
python scripts/make_listing_images.py
```

It needs Python 3 and Pillow (`pip install pillow`). Only `01` uses a
screenshot. Everything else is drawn by the script, the addon's window
included: `02`, `04` and `05` draw it the way `src/Skin.lua` and
`src/ChecklistView.lua` build it, in the colors read from `src/Themes.lua`.
`01` to `04` show the Parchment theme, the default; `05` shows the other four.

- CurseForge shows these images at about half their size. Keep type at 26
  pixels or more, and draw the window at about twice the game's size (the
  `scale` in each panel). `05` is taller than the rest to make room for that.
- A changed theme color needs only a rebuild.
- A changed row layout (the grid at the top of `src/ChecklistView.lua`) or
  window piece has to be repeated in the script's "The addon's window" part.
- The marks and their colors are repeated at the top of the script: when a
  mark changes in `src/Marks.lua`, change it there too.
- The drawn windows use Palatino in place of the game's font, and a drawn
  paper and gold trim in place of the game's textures. They are a likeness,
  not a capture.

The script also writes the two in-game icons in `media/`.

## Screenshots

| File | Shows | Used in |
|---|---|---|
| `bags.png` | Bagnon's inventory with numbers, `X`, `!` and `?` on items | `01` |
| `icons/*.png` | Six item icons, cut from a screenshot of the checklist | `04`, `05` |

To replace `bags.png`: crop the screenshot to the inside of the bag window,
leaving out the title bar (it carries the character's name) and blurring any
other character, guild or friend name. Save it under the same name and
rebuild. The callout circles on `01` sit at fixed spots on `bags.png`: after
replacing it, move them (`callouts` in `image_bags`).

Not yet shown anywhere, and worth a screenshot each:

1. **The drawer**: the guide page and the settings page beside the checklist.
2. **Small, normal and large stamps** side by side, and a bag with the numbers
   turned off.
3. **The quest log** with numbers on the titles and a banker icon on one.
4. **A tooltip on a numbered item**, showing the quest number, zone and name.
5. **A tooltip on a red `X` item**, showing "Safe to destroy" and the quest.
6. **The default bags, without Bagnon.** The description says they are
   supported, and nobody has yet looked at them in game.
