# UI redesign: themed checklist with a slide-out drawer

Date: 2026-12-15. Status: design, awaiting the author's approval.

## Why

The addon works, but its windows don't feel premium. The author named three
problems:

- **The checklist is a wall of text.** Each zone is one long block of text:
  item links, counts, bank notes and drop sources all run together, so it's
  hard to see what you still need.
- **The guide reads like a manual.** The key to the marks is a paragraph of
  text in its own window.
- **The stock Blizzard window** (`BasicFrameTemplateWithInset`) looks generic
  next to the author's other addon, SoulDex, which has custom themed panels.

The author also wants the checklist to have themes they can pick from.

## Goals

- The checklist becomes the addon's main window, made of real rows: an item
  icon, a progress bar, a count, a bank tag and the item's source. You can
  read it at a glance.
- The guide and the settings live in a drawer that slides out of the
  checklist's right side.
- Five themes, switchable live: Parchment (the default), Stone, Night, Horde
  and Alliance.
- The look is consistent with SoulDex, so the author's addons feel like a
  family.

## Non-goals

- No change to how items are classified, numbered or marked
  (`Marks.lua`, `Quests.lua`, `Database.lua`). This is presentation only.
- No change to the marks on bag buttons, the tooltips, the quest log numbers
  or Questie's tracker.
- No resizable window and no compact tracker in this round.
- No hand-painted art: themes use colors plus textures the game already ships.

## Anti-goals: it fails if any of these happen, even if it works

- **The marks change meaning between themes.** `X`, every `!` color, `?`, the
  warning triangle and the quest-number colors are identical in every theme.
  Themes color the window, never the meaning.
- Text becomes hard to read in any theme. Body text must clearly contrast
  with its background in all five themes.
- A Lua error or taint. Every script handler keeps the existing `Safe(...)`
  wrapper, and the addon touches no Blizzard frame it doesn't own.
- Opening the checklist with a full quest log (25 quests, about 60 items)
  stutters. Rows are pooled and reused, never created on every refresh.
- A player who relies on `/why`, `/why list`, `/why guide` or `/why options`
  finds that it does nothing.

## Constraints

- Client: World of Warcraft: Forever, Interface 16001, Lua 5.1. Blizzard's
  own UI source for this client is the `forever` branch of
  `github.com/Gethe/wow-ui-source`. Check texture paths and templates there,
  not from memory.
- `BackdropTemplate` is available (SoulDex uses it on this client).
- No new libraries. The addon has none today and should stay that way.
- Settings are saved per character in `WhyDoIHaveThisItemDB`. New keys must
  get defaults the same way the existing `opts` and `collapsed` tables do
  (`src/Init.lua`, around line 111).
- Every new file must be added to `WhyDoIHaveThisItem.toc`.
- `luacheck .` and `luajit scripts/smoke_test.lua` must pass. The smoke test
  calls `ns.ChecklistSections()` today and checks what it returns.
- Source repo: `C:\Coding\WhyDoIHaveThisItem`. `scripts/build.sh` installs
  into the game.

## Approaches considered

1. **One window design that each theme fills in. (Chosen.)** A theme is a
   table of named color slots, the same idea as SoulDex's `src/Themes.lua`.
   Game-style themes also name background and border textures from the
   game's files. Every theme shares one window, one row layout and one
   drawer, so switching themes never moves anything, and a new theme is
   about 20 lines.
2. Two kinds of window: Blizzard templates for Parchment and Stone, custom
   frames for the dark themes. The game-style themes would look the most
   authentic, but there would be two layouts to maintain, and switching
   themes would visibly reflow the window. Rejected.
3. Hand-painted art for every theme, like SoulDex's rank images. The most
   premium look, but it needs art made for each theme. Rejected for this
   round.

The author picked approach 1.

## The design

### Layout (decided by the author: "layout D plus the gear")

```
┌─ Why Do I Have This Item? ──── 📖 ⚙ ✕ ┐┌─ What the marks mean ─┐
│ Westfall              2 quests · 1 bank ││  X  destroy           │
│ [3] The Defias Brotherhood              ││  !  keep: future quest│
│     ▪ Red bandana   ▓▓▓▓▓▓░░░░   9/15   ││  !  keep: repeatable  │
│       Defias Trapper, Westfall          ││  ?  no data           │
│ [5] Goretusk Liver Pie          ready   ││ [3] quest #3          │
│     ▪ Goretusk liver ▓▓▓▓▓▓▓▓▓▓  8/8    ││ 🏦  item in bank      │
└─────────────────────────────────────────┘└───────────────────────┘
```

- **The checklist is the main window.** It is movable, and its position is
  saved per character. It keeps the zone sections of today's checklist:
  the zone you are in first, collapsible, with the collapsed state still
  saved in `db.collapsed`.
- **The title bar** has the addon's name and three icon buttons on the
  right: a book (guide), a gear (settings) and close.
- **The drawer** is a panel attached to the checklist's right edge, the full
  height of the window. It moves with the window. The book shows the guide in
  it and the gear shows the settings. Pressing the button whose page is
  showing closes the drawer, and pressing the other one switches pages. The
  button for the open page is drawn highlighted.
- The drawer slides out with a short animation (about 0.15 s). If animating
  proves fiddly, showing it instantly is acceptable. That's the builder's
  call.
- The separate guide and options windows are removed. The debug dump window
  (`/why dump`) stays a separate plain window, but it is skinned with the
  current theme.

### Checklist rows

Each zone header shows the zone name, then a summary on the right
("2 quests · 1 still needs items · 1 in bank", same counts as today), with a
chevron for collapsed or expanded.

Under it, for each quest:

- **Quest row:** the quest's number as a small badge, the quest title and
  "ready" on the right when the quest can be turned in. The number keeps its
  color from `Tag(n)` (one of the quest-number colors), whatever the theme.
- **Item rows** (indented):
  - the item's icon (16 px),
  - the item's name, in the theme's text color (quality shows on the icon's
    border; see Chips),
  - a thin progress bar when the quest counts the item (`have/need`), full
    and in the theme's "done" color when complete,
  - the count `9/15`, or "in bags 3" when it isn't counted, or "none",
  - a red "2 in bank" tag when some are in the bank.
  - Hovering over an item row shows the game's item tooltip, which includes
    the addon's own tooltip lines. Shift-click links the item in chat, like
    a bag item.
- **Source line:** under a missing item that isn't in the bank, the blue
  "where to get it" line from `ItemSource`, as today.
- Quests with no items still fold into one dim line per zone
  ("+ 2 quests with no items").

Below the zones, the "Quest items with no active quest" heading and one
collapsible section per mark kind stay as they are today. Each item row there
shows the mark, the icon and the name, then where it is (bags or bank), with
the note line ("starts ...", "reward from ...", or the known-item note)
underneath.

An empty quest log shows a friendly empty state in the middle of the list.

### Data and view are split

`ChecklistSections()` currently returns pre-formatted text. It becomes a
function that returns plain data: sections, quests, and items with their
fields (item ID, name, have, need, in bags, in bank, source, ready, and so
on). A separate view turns that data into pooled row frames. The smoke test
is updated to check the data. Keeping the data free of formatting is what
lets the view change without touching the logic.

### The guide page (in the drawer)

A key you can scan, not a manual:

- "On your items": one line per mark, using `MARKS` and `MARK_ORDER` so it
  never drifts from the real marks. Each line is the mark, drawn large, then
  a short meaning. Also the `3` and `3/5` examples.
- "In your quest log": the `#3` number and the banker icon.
- One dim line at the bottom: "Hover over any item for its quest. The addon
  never deletes anything."
- Chat commands aren't listed here; `/why help` covers them.

### The settings page (in the drawer)

The existing `OPTIONS` groups (Numbers, Marks, Bank, Shortcuts) as themed
tick boxes with their one-line notes. The tracker option is still grayed out
without Questie. Changes still go through `SetOption`.

A new **Theme** group at the top: a row of five swatches, each a small
square in that theme's colors, with the name under it. Clicking one applies
it at once to the checklist, the drawer and the dump window, and saves it in
`db.opts.theme` (default `"parchment"`).

### Themes

A theme is a table: `id`, `name`, a `colors` table of named slots, and,
optionally, `textures` (background and border). Suggested slots, to be
refined by the builder: `BG`, `BORDER`, `TITLE_BG`, `TITLE`, `TEXT`, `MUTED`,
`HEADER_BG`, `HEADER_TEXT`, `ROW_HOVER`, `DIVIDER`, `BAR_TRACK`, `BAR_FILL`,
`BAR_DONE`, `SOURCE`, `DRAWER_BG`, `BUTTON_BG`, `BUTTON_EDGE`, `ACCENT`.

| Theme | Mood | Notes |
|---|---|---|
| Parchment (default) | the quest log's paper, brown ink, gold headings | Uses the game's parchment texture for the background. Dark text on light paper; the marks and numbers stay readable on their chips (below). |
| Stone | the game's gray stone dialog boxes with gold trim | Uses the game's dialog background and gold border. |
| Night | deep blue with twilight purple | The author asked for purple: purple zone bars, drawer edge and row hover; silver text. |
| Horde | iron and blood red | Dark iron background, red accents, bone-white text. |
| Alliance | navy and gold | Navy background, gold accents and headings. |

The exact hex values, and the exact game textures, are the builder's call,
within these moods. Texture paths must be checked against the `forever`
branch of `wow-ui-source`.

The colors of the marks and the quest numbers are **not** theme slots.

### Chips: how fixed colors stay readable on every theme (decided by the author)

The marks and quest numbers use bright colors made for dark bag slots, which
are unreadable on light parchment. The author chose to keep them **exactly
the same hex everywhere, on a small dark chip**: a rounded dark backing
(about 80% black, with a faint 1 px edge) behind the mark or number. Chips
are used in every theme, not only light ones, so every theme looks the same
apart from its colors. Everywhere a mark or a quest number appears in these
windows (quest rows, the mark sections, the guide page), it sits on a chip.
The marks on bag buttons are unchanged.

The "in bank" tag and "ready" use the same chip, with their fixed colors
(today's red `ff5050` and green `7dff5a`).

The designer's calls for the remaining colored text:
- **Item names** are drawn in the theme's text color, not the quality color.
  The item's quality shows as a colored 1 px border on its icon instead,
  which reads on any background. The tooltip still shows the real name.
- **The source line** ("Defias Trapper, Westfall") is a theme slot,
  `SOURCE`: blue-ish on dark themes, a deep blue on Parchment and Stone.
- The smoke test checks that every theme defines every slot.

### Commands and entry points

| Entry point | New behavior |
|---|---|
| `/why` | Opens the checklist. (The `whyList` option, which used to choose between the guide and the checklist, is removed, along with `/why swap`; both now open the checklist. `/why swap` says so in chat.) |
| `/why list` | Opens the checklist. |
| `/why guide` | Opens the checklist with the guide drawer out. |
| `/why options` | Opens the checklist with the settings drawer out. |
| Minimap left-click | Toggles the checklist. |
| Minimap right-click | Opens the checklist with the settings drawer out. |
| Addon list button | Same as the minimap button. |
| Escape | Closes the window (and the drawer with it), as today via `UISpecialFrames`. |

The minimap tooltip's text changes to match.

Toggling (the designer's call, to keep players' habits): every entry point
toggles, as today. `/why`, `/why list` and minimap left-click close the window
if it is open. `/why guide` and `/why options` open the window with that page
out; if that page is already out, they close the whole window; if the other
page is out, they switch to theirs. The window always reopens with the drawer
closed, unless the command asked for a page. All entry points go through one
shared function.

## Words: every message, rewritten for clarity (approved by the author)

The author wants every line the addon shows to be clear, grammatical and
helpful, so it feels premium. This covers item tooltips, chat messages, the
checklist, the guide page, the settings page, the minimap tooltip, `/why help`,
the README and the CurseForge text.

Problems found today: grammar slips ("1 still need items", "in bags 3"), the
same mark described several ways (`X` is "Safe to destroy", "destroy" and
"confirmed by players"; the triangle is "Not sure" and "Probably safe"),
dashes used as separators ("Keep - it starts a quest:"), and messages that
leave out the useful part (the bank reminder doesn't say which items).

### Rules

1. **Verdict first, then the reason.** Each mark has one fixed phrase, used
   everywhere: "Safe to destroy", "Probably safe", "Keep", "Not sure",
   "No data". Keep these phrases in one table (next to `MARKS`) and have every
   place read them from there.
2. **Plain, friendly sentences:** contractions, correct plurals everywhere
   (one helper for "1 quest / 2 quests"), `·` between short facts, no dashes
   as separators, no trailing colons on headlines.
3. **Each message carries the next useful fact:** your progress, which items,
   or where to get them.
4. **Chat stays quiet.** A short gold `Why?` tag replaces the long
   `WhyDoIHaveThisItem:` prefix. The "loaded" line shows only once after the
   addon is installed or updated, saying what's new; otherwise it's silent.
5. **About your item, never about the game**, as `docs/DESIGN.md` requires.

### Before and after (the agreed examples)

| Where | Now | After |
|---|---|---|
| Tooltip, item for a quest you have | `3  Westfall  The Defias Brotherhood` | `[3] The Defias Brotherhood`, then a second line `Westfall · 9/15 collected` |
| Tooltip, leftover item | `Probably safe - left over from a quest you turned in:` | `Probably safe to destroy`, then `Left over from The Defias Brotherhood (turned in)` |
| Bank reminder in chat | `3 quest items still in your bank, 5 in your bags. /why list shows them.` | `Why? You left 3 quest items in the bank: [Red Bandana], [Murloc Fin] and 1 more.` |
| Zone summary | `2 quests, 1 still need items, 1 in bank` | `2 quests · 1 needs items · 1 in bank` |
| Item status | `in bags 3` / `none` | `3 in bags` / `none yet` |
| Ready quest | `ready` | `Ready to turn in` |
| Empty checklist | `Your quest log is empty.` | `No quests yet. Pick some up and their items show up here.` |
| Error in chat | `error in tooltip - type /why dump for details.` | `Something went wrong in the tooltip. Type /why dump to copy a report.` |

New behavior in two places: the tooltip shows your progress on the item
(from the quest's objectives, when the quest counts it), and the bank reminder
names up to two items as item links, then "and N more".

Everything else gets the same pass by the builder, following the rules:
the other tooltip headlines (starts a quest, abandoned quest, later quest in
the chain, confirmed by players, still checking), the guide lines, the
settings notes, `/why help`, the toggle messages ("Numbers in the quest log:
on"), the QuestieDB-missing message, the minimap tooltip, the README and the
CurseForge listing. The smoke test's checks on wording are updated to match.

## Files

- New `src/Themes.lua`: the theme tables, the current theme, and a way for
  frames to register for a repaint when the theme changes.
- New `src/Skin.lua` (or similar): helpers that build themed pieces (window,
  title bar, icon button, tick box, zone header, row, progress bar) from the
  current theme.
- `src/Windows.lua`: split. The checklist's data, its view, the drawer
  (guide and settings pages), the minimap button and the dump may each get
  their own file. File boundaries are the builder's call; each file keeps a
  header comment saying what it owns, as the others do.
- `src/Init.lua`: defaults for `opts.theme` and the window position; the
  slash-command changes above.
- `WhyDoIHaveThisItem.toc`: new files, in load order.
- `scripts/smoke_test.lua`: checks the checklist data and that every theme
  has every slot. Its game-API mock may need the new frame calls stubbed.
- `README.md`, `CHANGELOG.md` (under `[Unreleased]`) and the CurseForge
  listing text: describe the new window, the drawer and the themes. New
  screenshots are needed later, in game; flag them, don't fake them.

## Left to the builder

- Exact colors, textures, sizes, fonts and spacing within the moods above.
- File boundaries inside `src/`.
- Whether the drawer animates or simply appears.
- The window's default size (today's checklist is 460 by 480; the drawer
  adds roughly 220 to the width).

## How it's checked

- `luacheck .` and `luajit scripts/smoke_test.lua` pass.
- In game (the author does this): each of the five themes, with a full quest
  log, a collapsed zone, an item in the bank, a ready quest and an empty
  quest log; the drawer on both pages, and switching between them; every
  command in the table above; and moving the window, then `/reload`, to check
  its position is kept.
