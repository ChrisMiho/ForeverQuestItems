# UI Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the addon's three stock windows with one themed checklist window that has a slide-out drawer (guide and settings), five live-switchable themes, real item rows, and clearer wording everywhere the addon speaks.

**Architecture:** Data and presentation are split. `Checklist.lua` returns plain data; `ChecklistView.lua` draws it with pooled rows. `Themes.lua` holds palette tables; `Skin.lua` builds themed pieces and repaints them when the theme changes. `Window.lua` owns the main window, the drawer, the minimap button and the dump. `Words.lua` holds the shared phrases and plural helper so every message says things the same way.

**Tech Stack:** Lua 5.1, the WoW Forever client API (Interface 16001), `BackdropTemplate`, no libraries. Tests: the mock-game smoke test, run with `luajit` (CI uses `lua` 5.1). Lint: luacheck.

**Spec:** `docs/superpowers/specs/2026-12-15-ui-redesign-design.md`. Read it before any task; it is the source for every look-and-feel and wording decision not pinned below.

## Global Constraints

- Read `CLAUDE.md` first. Every rule there applies (every file starts `local _, ns = ...` / `if ns.disabled then return end`; exports at the end via `ns.X = X`; later-file calls go through `ns.` at the call site; every handler wrapped in `Safe(...)`; no fields written on Blizzard frames; new WoW API names added to `read_globals` in `.luacheckrc`; new saved fields defaulted in `ADDON_LOADED`).
- Every new file is listed in `WhyDoIHaveThisItem.toc` in load order.
- Check Blizzard texture paths and templates against the `forever` branch of `github.com/Gethe/wow-ui-source` (sparse, blobless clone; see `CLAUDE.md`), not from memory.
- The colors of the marks (`MARKS[kind].mark`) and quest numbers (`Tag(n)` / `Color(n)`) never change with the theme. They always sit on a dark chip in these windows.
- Wording: verdict first; the five verdict phrases exactly "Safe to destroy", "Probably safe", "Keep", "Not sure", "No data"; contractions; `·` (U+00B7, written `"\194\183"` in Lua source) between short facts; no ` - ` separators; correct plurals via `ns.Plural`; about the item, never about the game.
- Chat prefix: `|cffffd100Why?|r ` (gold "Why?" then a space).
- Lint `cmd //c "luacheck.bat ."` and `bash scripts/run_tests.sh` (added in Task 1) pass at the end of every task.
- Changelog: one line per player-visible change under `## [Unreleased]` in `CHANGELOG.md`. Each task adds its own lines.
- Nothing here can run the game. Each task's final report lists what to look at in game.

## Review Focus

- 1. **Parchment readability.** The default theme is light; every text slot must contrast with `BG`. Test: every theme's `TEXT`/`BG` contrast ratio is at least 4.5, and `MUTED`, `SOURCE`, `HEADER_TEXT`, `TITLE` against their backgrounds at least 3.0 (Task 2).
- 2. **A saved theme id that no longer exists** (renamed or a damaged save). Expected: falls back to Parchment, no error. Test in Task 2.
- 3. **A full quest log refreshed repeatedly** (every bag update). Expected: rows are reused, not re-created. Test: rendering the same data twice creates no new frames (Task 5).
- 4. **Items whose data hasn't arrived yet** (`ItemName` returns nil). Expected: the row shows "Loading…" style placeholder text from the item ID and fills in on the next refresh; no error. Test in Task 3 (data) and Task 5 (row).
- 5. **Old saves with `opts.whyList = true`** from 1.2.0. Expected: ignored, `/why` opens the checklist, no error. Test in Task 6.

---

## Waves (for parallel execution)

| Wave | Tasks | Why this order |
|---|---|---|
| 1 | Task 1 | Test harness and shared helpers every other task uses. |
| 2 | Tasks 2, 3, 4 in parallel | Theme engine, checklist data, wording pass: disjoint files. |
| 3 | Tasks 5, 6 in parallel | View needs 2 and 3; window needs 2. Disjoint files; they meet only through the interface `ns.RenderChecklist`. |
| 4 | Task 7 | Docs, listing text and final checks over the merged branch. |

Each parallel task works on its own branch off `ui-redesign` and is merged back before the next wave. File ownership per task is listed under **Files**; a task touches nothing else.

---

### Task 1: Test harness split and shared word helpers

**Files:**
- Create: `scripts/mock.lua` (the mock game API and `Load()` that loads the `.toc` files, moved out of `smoke_test.lua`)
- Create: `scripts/run_tests.sh` (runs `smoke_test.lua` then every `scripts/test_*.lua`, exits non-zero on any failure; uses `luajit` if present, else `lua`)
- Create: `scripts/test_words.lua`
- Create: `src/Words.lua` (load right after `src/Util.lua` in the `.toc`)
- Modify: `scripts/smoke_test.lua` (use `mock.lua`; same checks as today)
- Modify: `src/Quests.lua` (gains `ObjectiveProgress`, moved from `src/Windows.lua:341-358`; `Windows.lua` then imports it from `ns`)
- Modify: `src/Windows.lua` (only: delete the local `ObjectiveProgress`, import `ns.ObjectiveProgress`)
- Modify: `.github/workflows/ci.yml` (run `bash scripts/run_tests.sh` instead of `lua scripts/smoke_test.lua`)
- Modify: `CLAUDE.md` (Checks table: the test command is `bash scripts/run_tests.sh`)

**Interfaces:**
- Produces, in `scripts/mock.lua` (returned table `M`):
  - `M.Load(repo) -> ns, env` loads the addon fresh into new mock state; `env` has `frames`, `printed`, `timers`, `fire(event, ...)`, `runTimers()`, `strip(s)` (removes color codes and textures), `ok(name, passed)` (prints `ok`/`FAIL` and counts), `Finish()` (exits 1 if anything failed).
  - The widget mock additionally supports `SetBackdrop`, `SetBackdropColor`, `SetBackdropBorderColor`, `SetColorTexture`, `SetVertexColor`, `GetStringWidth`, `SetItemByID`, `SetHyperlink` as no-ops or fixed returns, and records `_color` on `SetColorTexture`/`SetTextColor` calls.
- Produces, in `src/Words.lua`:
  - `ns.CHAT = "|cffffd100Why?|r "`; `ns.PREFIX` (in `Util.lua`) is changed to the same value.
  - `ns.DOT = " \194\183 "` (space, middle dot, space).
  - `ns.VERDICT = { safe = "Safe to destroy", probably = "Probably safe", keep = "Keep", unsure = "Not sure", nodata = "No data" }`.
  - `ns.Plural(count: number, one: string, many: string?) -> string`: `"1 quest"`, `"2 quests"`; `many` defaults to `one .. "s"`.
  - `ns.JoinFacts(list: {string}) -> string`: joins non-empty strings with `ns.DOT`.
  - `ns.ListWithMore(items: {string}, shown: number) -> string`: `{"A"}` → `"A"`; `{"A","B"}` → `"A and B"`; `{"A","B","C","D"}` with 2 → `"A, B and 2 more"`.
- Produces, in `src/Quests.lua`: `ns.ObjectiveProgress(questID) -> { [itemName] = { have = n, need = n } }` (unchanged behavior).

- [ ] **Step 1:** Move the mock and loader from `smoke_test.lua` into `scripts/mock.lua`; make `smoke_test.lua` use it. Run `luajit scripts/smoke_test.lua`. Expected: identical `ok` lines to before the move, exit 0.
- [ ] **Step 2: Write the failing test** `scripts/test_words.lua`:

```lua
local M = dofile((arg[1] or ".") .. "/scripts/mock.lua")
local ns, env = M.Load(arg[1] or ".")
env.ok("plural one", ns.Plural(1, "quest") == "1 quest")
env.ok("plural many", ns.Plural(2, "quest") == "2 quests")
env.ok("plural irregular", ns.Plural(3, "quest item", "quest items") == "3 quest items")
env.ok("facts", ns.JoinFacts({ "2 quests", "", "1 in bank" }) == "2 quests \194\183 1 in bank")
env.ok("list 1", ns.ListWithMore({ "A" }, 2) == "A")
env.ok("list 2", ns.ListWithMore({ "A", "B" }, 2) == "A and B")
env.ok("list 4", ns.ListWithMore({ "A", "B", "C", "D" }, 2) == "A, B and 2 more")
env.ok("verdicts", ns.VERDICT.probably == "Probably safe" and ns.VERDICT.nodata == "No data")
env.ok("chat prefix", ns.PREFIX == "|cffffd100Why?|r ")
env.Finish()
```

- [ ] **Step 3:** Run `luajit scripts/test_words.lua`. Expected: FAIL (`ns.Plural` is nil).
- [ ] **Step 4:** Implement `src/Words.lua`, add it to the `.toc`, change `PREFIX` in `src/Util.lua`, move `ObjectiveProgress`. Write `scripts/run_tests.sh`; update CI and `CLAUDE.md`.
- [ ] **Step 5:** Run `bash scripts/run_tests.sh` and lint. Expected: all `ok`, exit 0. (The smoke test's login-line and reminder checks that match on text may need their expected prefix updated; change only the prefix.)
- [ ] **Step 6: Commit** `git commit -m "Split the test mock out, add shared word helpers"`

---

### Task 2: Themes and skin pieces

**Files:**
- Create: `src/Themes.lua`, `src/Skin.lua` (load after `src/Words.lua`, before `src/Windows.lua`)
- Create: `scripts/test_themes.lua`
- Modify: `src/Init.lua` (only the `opts` defaults table: add `theme = "parchment"`)
- Modify: `.luacheckrc` (any new API names)

**Interfaces:**
- Consumes: `ns.Safe`, `scripts/mock.lua`.
- Produces, `ns.Themes`:
  - `ns.Themes.SLOTS`: `BG, BORDER, TITLE_BG, TITLE, TEXT, MUTED, HEADER_BG, HEADER_TEXT, ROW_HOVER, DIVIDER, BAR_TRACK, BAR_FILL, BAR_DONE, SOURCE, DRAWER_BG, BUTTON_BG, BUTTON_EDGE, ACCENT`.
  - `ns.Themes.LIST`: ordered `{ { id, name, colors = { SLOT = "rrggbb" }, textures = { bg = path?, border = path?, edgeSize = n? } } }` with ids `parchment, stone, night, horde, alliance` and names `Parchment, Stone, Night, Horde, Alliance`. Moods per the spec's theme table; Night uses deep blue with purple `HEADER_BG`, `ROW_HOVER`, `ACCENT` (drawer edge). For textured themes, `BG` is the texture's approximate average color (it is what the contrast test checks).
  - `ns.Themes.Current() -> theme` (reads `ns.db.opts.theme`; unknown or missing id → parchment).
  - `ns.Themes.Set(id)`: saves to `ns.db.opts.theme` and repaints every registered piece.
  - `ns.Themes.RGB(slot) -> r, g, b` (0–1) and `ns.Themes.Hex(slot) -> "rrggbb"` for the current theme.
  - `ns.Themes.Register(fn)`: `fn(theme)` is called now and on every `Set`.
- Produces, `ns.Skin` (every constructor registers its own repaint):
  - `Window(name, title, width, height) -> frame`: `BackdropTemplate` frame, themed title bar (`frame.titleBar`, height 24), close button, movable, clamped, `HIGH` strata, toplevel, added to `UISpecialFrames`, `frame.body` (the area under the title bar).
  - `IconButton(parent, texture, tooltipText, onClick) -> button` with `button:SetActive(bool)` (active = drawn in `ACCENT`).
  - `Check(parent, label, note, onClick) -> checkbutton` with `.caption`, `.note`; `SetEnabled(false)` greys both.
  - `Chip(parent) -> frame` with `chip:SetChip(text)` (sizes to text + 4 px padding each side; backing `0,0,0,0.8`, 1 px edge `1,1,1,0.15`; never themed).
  - `Bar(parent, width, height) -> frame` with `bar:SetProgress(have, need)` (`BAR_DONE` when `have >= need`, else `BAR_FILL`, on `BAR_TRACK`).
  - `Header(parent, width) -> button` with `.title`, `.summary`, `header:SetCollapsed(bool)` (chevron), `HEADER_BG`/`HEADER_TEXT`, hover `ROW_HOVER`.
  - `Swatch(parent, theme, onClick) -> button` (a 28×28 square split into the theme's `BG`/`ACCENT`/`HEADER_BG`, name below, `:SetSelected(bool)`).

- [ ] **Step 1: Write the failing test** `scripts/test_themes.lua` with these checks:
  - `every theme has every slot`: for each theme in `ns.Themes.LIST`, each slot in `SLOTS` is a 6-hex-digit string.
  - `five themes in order`: ids are exactly `parchment, stone, night, horde, alliance`.
  - `text contrast`: WCAG contrast ratio of `TEXT` on `BG` ≥ 4.5, and of `MUTED`, `SOURCE`, `HEADER_TEXT` on `BG`/`HEADER_BG` (as applicable), and `TITLE` on `TITLE_BG`, ≥ 3.0, for every theme. Put the ratio function in the test file.
  - `bad saved theme falls back`: set `ns.db.opts.theme = "nope"`; `ns.Themes.Current().id == "parchment"`; no error printed.
  - `set repaints`: register a counter; `ns.Themes.Set("night")` calls it; `ns.db.opts.theme == "night"`.
  - `skin pieces build`: each `ns.Skin` constructor runs against the mock without error; `Chip():SetChip("3")` and `Bar():SetProgress(9, 15)` don't error.
- [ ] **Step 2:** Run it. Expected: FAIL (`ns.Themes` is nil).
- [ ] **Step 3:** Implement `src/Themes.lua` and `src/Skin.lua`; find the Parchment and Stone textures in the `forever` UI source (quest log paper; dialog box background and gold border).
- [ ] **Step 4:** Run `bash scripts/run_tests.sh` and lint. Expected: all `ok`.
- [ ] **Step 5: Commit** `git commit -m "Add themes and themed skin pieces"`

---

### Task 3: Checklist data

**Files:**
- Create: `src/Checklist.lua` (load after `src/Tooltip.lua`, before `src/Windows.lua`)
- Create: `scripts/test_checklist.lua`
- Do not modify `src/Windows.lua`: the old view keeps using `ChecklistSections` until Task 6 deletes it.

**Interfaces:**
- Consumes: `ns.ObjectiveProgress`, `ns.ItemSource`, `ns.CountBags`, `ns.Lookup`, `ns.Classify`, `ns.IsMarkable`, `ns.QuestLabel`, `ns.MARKS`, `ns.MARK_ORDER`, `ns.ItemName`, `ns.Secret`.
- Produces: `ns.ChecklistData() -> data`, plain values only (no color codes, no formatting):

```
data = {
  zones = { {                       -- the zone you are in first, then by name
    key = "Westfall", name = "Westfall",
    quests = 2, needing = 1, inBank = 1, empty = 1,   -- inBank counts items, as today
    rows = { {
      n = 3, questID = 123, title = "The Defias Brotherhood", ready = false,
      items = { {                   -- sorted by name; unnamed items last, by ID
        itemID = 501, name = "Red Bandana" | nil,      -- nil while item data is loading
        have = 9 | nil, need = 15 | nil,               -- from the objective, when counted
        inBags = 9, inBank = 0,
        missing = true,             -- still needed and none in the bank
        source = "Defias Trapper, Westfall" | nil,     -- only when missing
      } },
    } },
  } },
  loose = { { kind = "safe", items = { {             -- one group per mark, MARK_ORDER; kind "wait" last
    itemID = 504, name = "...", inBags = 1, inBank = 0,
    note = "Opens Upper Blackrock Spire." | nil,      -- class.note, or "starts"/"reward from" + quest, or class.label
  } } } },
}
```

- [ ] **Step 1: Write the failing test** `scripts/test_checklist.lua`, reusing the smoke test's fixture (quests 100/101 in Mount Hyjal, Bear Paw 2 in bank, Wolf Fang 1/3 from Angry Bear):
  - `zone first`: `data.zones[1].name == "Mount Hyjal"` (the mock's current zone).
  - `zone counts`: Mount Hyjal has `quests == 2`, `needing == 1`, `inBank == 1`.
  - `progress`: the Wolf Fang item has `have == 1`, `need == 3`, `missing == true`, and `source` contains `"Angry Bear"`.
  - `bank`: the Bear Paw item has `inBank == 2`.
  - `no formatting`: no string anywhere in `data` contains `"|c"`.
  - `loose groups`: `data.loose[1].kind == "safe"` and there are at least 4 groups.
  - `loading item`: an item whose `ItemName` returns nil appears with `name == nil` and its `itemID`, and no error.
- [ ] **Step 2:** Run it. Expected: FAIL (`ns.ChecklistData` is nil).
- [ ] **Step 3:** Implement `ns.ChecklistData()` in `src/Checklist.lua`, porting the logic of `ChecklistSections` (`ChecklistSections` in `src/Windows.lua`, about lines 375-560) and `QuestIsReady`/`CurrentZone`, without formatting.
- [ ] **Step 4:** Run `bash scripts/run_tests.sh` and lint. Expected: all `ok`.
- [ ] **Step 5: Commit** `git commit -m "Return the checklist as plain data"`

---

### Task 4: Wording pass (tooltips, chat, marks)

**Files:**
- Modify: `src/Marks.lua` (the `tip`, `name`, `guide` strings in `MARKS`), `src/Tooltip.lua`, `src/Quests.lua` (`Describe` only), `src/Bags.lua` (`WarnLeftInBank` message only), `src/Util.lua` (error and unsupported-client messages), `src/Init.lua` (only: the login message, the QuestieDB-missing message, `Toggle` messages, the `help` lines; not the command routing, which Task 6 owns)
- Create: `scripts/test_words_shown.lua`
- Modify: `src/Init.lua` defaults table: add `seenVersion = nil` handling (a top-level `saved.seenVersion`, not in `opts`)

**Interfaces:**
- Consumes: Task 1's `ns.VERDICT`, `ns.Plural`, `ns.JoinFacts`, `ns.ListWithMore`, `ns.DOT`, `ns.ObjectiveProgress`.
- Produces: `MARKS[kind].name` becomes the fixed verdict phrase plus its reason, used by the guide and the checklist (Tasks 5 and 6), e.g. `"Keep" .. DOT .. "for a quest you haven't picked up"`. Field names in `MARKS` don't change.

Exact copy (from the spec; everything else follows the spec's five rules):

| Where | Text |
|---|---|
| Tooltip, item for a quest you have | line 1: `Tag(n) .. "  " .. title` (title white); line 2 (dim): `JoinFacts({ zone, progress and (have .. "/" .. need .. " collected") })` |
| Tooltip, leftover headline | `Probably safe to destroy` (orange `ff9a3c`), then `Left over from <quest> (turned in)` |
| Bank reminder | `Why? You left <Plural(n, "quest item")> in the bank: <ListWithMore(itemLinks, 2)>.` |
| Error | `Something went wrong in the <where>. Type /why dump to copy a report.` |
| Toggle | `<Label>: on` / `<Label>: off` (`on` green, `off` red; no `X ! ?` in labels) |
| Login, first install (no `seenVersion`) | `Why? Ready. Type /why to see your quest items.` |
| Login, version changed | `Why? Updated to <VERSION>: a new themed checklist. Type /why to open it.` |
| Login, same version | nothing |

- [ ] **Step 1: Write the failing test** `scripts/test_words_shown.lua` (drive the mock as the smoke test does):
  - `tooltip quest line`: hovering Wolf Fang gives a second line equal (after `strip`) to `"Mount Hyjal \194\183 1/3 collected"`.
  - `leftover headline`: hovering Plain Leftover gives `"Probably safe to destroy"` as a line.
  - `bank reminder`: after closing the bank, exactly one printed line, stripped, matches `^Why%? You left 1 quest item in the bank: %[?Bear Paw%]?%.$`.
  - `no dash separators`: no tooltip line or printed line contains `" - "`.
  - `login once`: a first load prints the "Ready" line; a second load with `seenVersion == VERSION` prints no login line.
  - `error wording`: forcing a `Safe` handler to error prints a line starting `Why? Something went wrong in the`.
- [ ] **Step 2:** Run it. Expected: FAIL.
- [ ] **Step 3:** Rewrite the strings in the files above, following the spec's rules for every line not in the table (other tooltip headlines, `MARKS` text, `/why help`, the QuestieDB-missing message). Update the old smoke test's text expectations (`still in your bank`, `error in`, login line) to the new wording.
- [ ] **Step 4:** Run `bash scripts/run_tests.sh` and lint. Expected: all `ok`.
- [ ] **Step 5: Commit** `git commit -m "Rewrite tooltips and chat messages for clarity"`

---

### Task 5: Checklist view (rows)

**Files:**
- Create: `src/ChecklistView.lua` (load after `src/Checklist.lua` and `src/Skin.lua`)
- Create: `scripts/test_checklist_view.lua`

**Interfaces:**
- Consumes: `ns.ChecklistData()` (Task 3), `ns.Skin.Header/Chip/Bar` and `ns.Themes.Register/RGB/Hex` (Task 2), `ns.Plural/JoinFacts/DOT` (Task 1), `ns.Tag`, `ns.MARKS`, `ns.db.collapsed`.
- Produces: `ns.RenderChecklist(parent: Frame, width: number) -> height: number`. Draws into `parent` (a scroll child Task 6 owns), reusing pooled rows, and returns the content height. Clicking a header toggles `ns.db.collapsed[key]` and calls `ns.RefreshList()` (Task 6 defines it).

Row content (see the spec's "Checklist rows"):
- Zone header summary: `JoinFacts({ Plural(quests, "quest"), needing > 0 and (needing .. (needing == 1 and " needs items" or " need items")), inBank > 0 and (inBank .. " in bank") })`.
- Quest row: chip with `Tag(n)`, title in `TEXT`, right-aligned chip `Ready to turn in` (green `7dff5a`) when ready.
- Item row: 16 px icon with a 1 px border in the item's quality color; name in `TEXT` (`"Loading…"` in `MUTED` while `name == nil`); `Bar` when counted; count text `have/need`, else `Plural(inBags, ...)` as `"3 in bags"`, else `none yet` (`MUTED`); chip `2 in bank` (red `ff5050`). `OnEnter` → `GameTooltip:SetItemByID(itemID)`; shift-click → `ChatEdit_InsertLink(link)` (add to `.luacheckrc`).
- Source line under a missing item: `SOURCE` color.
- Zone's quests with no items: one `MUTED` line `+ <Plural(empty, "quest")> with no items`.
- Loose items: label `Quest items with no active quest` (`MUTED`), then one header per group titled `MARKS[kind].mark` (on a chip) and `MARKS[kind].name`; rows show the mark chip, icon, name, where (`3 in bags`, `2 in bank` chip) and the note line (`MUTED`).
- Empty data: centered `No quests yet. Pick some up and their items show up here.` (`MUTED`).

- [ ] **Step 1: Write the failing test** `scripts/test_checklist_view.lua`:
  - `renders`: `ns.RenderChecklist(parent, 410)` returns a number > 0, no error.
  - `summary`: the Mount Hyjal header's summary, stripped, is `"2 quests \194\183 1 needs items \194\183 1 in bank"`.
  - `rows reused`: count `env.frames`, render again with the same data, count again: equal.
  - `collapse`: clicking the Mount Hyjal header sets `ns.db.collapsed["Mount Hyjal"] == true`; clicking again sets it to nil.
  - `empty`: with no quests and no loose items, a shown font string reads the empty-state sentence.
  - `loading`: an item with no name renders `Loading…` and no error.
- [ ] **Step 2:** Run it. Expected: FAIL (`ns.RenderChecklist` is nil). Stub `ns.RefreshList` in the test if Task 6 hasn't landed.
- [ ] **Step 3:** Implement `src/ChecklistView.lua`.
- [ ] **Step 4:** Run `bash scripts/run_tests.sh` and lint. Expected: all `ok`.
- [ ] **Step 5: Commit** `git commit -m "Draw the checklist as themed rows"`

---

### Task 6: Main window, drawer, commands and minimap

**Files:**
- Create: `src/Window.lua` (main window, drawer with guide and settings pages, `OpenWindow`, `RefreshList`, minimap button, dump window, addon-list button)
- Delete: `src/Windows.lua` (its `OPTIONS` table, `SetOption`, minimap and dump code move to `Window.lua`, reworded per the spec)
- Modify: `WhyDoIHaveThisItem.toc` (replace `src\Windows.lua` with `src\Window.lua`, after `src\ChecklistView.lua`)
- Modify: `src/Init.lua` (command routing, imports, defaults: drop `whyList`; add top-level `saved.window` table)
- Modify: `scripts/smoke_test.lua` (replace the old guide/checklist/options window checks with the new ones below)
- Create: `scripts/test_window.lua`

**Interfaces:**
- Consumes: `ns.Skin.*`, `ns.Themes.*` (Task 2), `ns.RenderChecklist` (Task 5; until it lands, `Window.lua` calls it through `ns.` so a stub works), `ns.MARKS`, `ns.MARK_ORDER`, `ns.BANK_ICON`, `ns.Tag`.
- Produces:
  - `ns.OpenWindow(page: nil|"guide"|"settings")`: the single entry point. Toggle rules exactly as the spec's "Toggling" paragraph.
  - `ns.RefreshList()`: redraws the checklist if shown.
  - `ns.SetOption(key, value)`, `ns.ShowDump()`, `ns.CreateMinimapButton()` (same names as today, so other files don't change).
  - Frames: `WhyDoIHaveThisItemFrame` (460×480, in `UISpecialFrames`), `WhyDoIHaveThisItemDrawer` (220 wide, anchored to the frame's right edge, full height, `DRAWER_BG`, 1 px `ACCENT` left edge).
  - Saved: `ns.db.window = { point, relativePoint, x, y }` written on drag stop, applied on creation.

Routing: `""`, `list`, `checklist` → `OpenWindow()`; `guide`, `key` → `OpenWindow("guide")`; `options`, `config`, `settings` → `OpenWindow("settings")`; `swap` → prints `Why? /why always opens the checklist now. The guide is behind the book button.` Minimap and addon-list button: left → `OpenWindow()`, right → `OpenWindow("settings")`; minimap tooltip lines: `Why Do I Have This Item?`, `Click: your quest items`, `Right-click: settings`, `Drag: move this button`.

Guide page: per the spec's "The guide page". Settings page: a `Theme` group of five `Skin.Swatch`es (click → `ns.Themes.Set(id)`), then the existing `OPTIONS` groups minus the `whyList` row, as `Skin.Check`s with the reworded notes.

- [ ] **Step 1: Write the failing test** `scripts/test_window.lua`:
  - `/why opens and closes`: `SlashCmdList.WHYDOIHAVETHISITEM("")` shows `WhyDoIHaveThisItemFrame`; again hides it.
  - `guide page`: `/why guide` shows the frame and the drawer on the guide page; `/why options` switches to settings; `/why options` again hides the frame.
  - `reopens closed`: after that, `/why` shows the frame with the drawer hidden.
  - `old swap save`: with `opts.whyList = true` set before load, `/why` shows the checklist, not an error.
  - `swatch sets theme`: clicking the Night swatch makes `ns.db.opts.theme == "night"`.
  - `position saved`: calling the frame's `OnDragStop` writes `ns.db.window.point`.
  - `minimap right-click`: the minimap button's `OnClick` with `"RightButton"` shows the drawer on settings.
- [ ] **Step 2:** Run it. Expected: FAIL.
- [ ] **Step 3:** Implement `src/Window.lua`, delete `src/Windows.lua`, update the `.toc`, `src/Init.lua` and `scripts/smoke_test.lua`.
- [ ] **Step 4:** Run `bash scripts/run_tests.sh` and lint. Expected: all `ok`.
- [ ] **Step 5: Commit** `git commit -m "One themed window with a guide and settings drawer"`

---

### Task 7: Docs, listing and final checks

**Files:**
- Modify: `README.md` (what you see, the minimap button, commands table, themes), `CHANGELOG.md` (merge the tasks' lines into a clean `[Unreleased]` with a one-line summary on top), `curseforge/description.md`, `curseforge/summary.txt`, `docs/DESIGN.md` (the checklist and wording sections), `CLAUDE.md` (file list in "How the files share code" if it names files)

- [ ] **Step 1:** Rewrite the docs to match the merged branch. Every command in the README table must exist in `src/Init.lua`'s routing; `/why swap` is described as retired.
- [ ] **Step 2:** Run `bash scripts/run_tests.sh`, lint, and `scripts/build.sh --no-install`. Expected: all pass, zip written.
- [ ] **Step 3:** Write the in-game checklist for the author (from the spec's "How it's checked"), and note that the `.toc` gained files, so the game needs a full restart, not `/reload`. Note that `curseforge/images` screenshots are now stale.
- [ ] **Step 4: Commit** `git commit -m "Document the new window, themes and wording"`
