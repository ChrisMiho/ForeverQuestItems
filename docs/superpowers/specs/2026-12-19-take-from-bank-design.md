# Take from the bank: design

A small change, agreed in conversation on 2026-12-19.

## Why

At endgame the bank is full. The numbers say which item a quest needs, but
the player still hunts for it by eye between the quest log and the bank. The
checklist already knows what is in the bank for each quest, so it should
fetch it.

## Rule change

The owner lifted "the addon never moves an item" for this feature only. It
may now move an item from the bank into the bags, and only when the player
clicks. It still never deletes, destroys, sells, or moves anything anywhere
else.

## What the player sees

- While the bank is open, the red "3 in bank" chip on a quest's item row
  becomes a button reading **Take 3**. A click moves every bank stack of that
  item into the bags.
- While the bank is open, a zone header with items in the bank shows a
  **Take all** button. A click moves every bank stack of every item listed
  under that zone's quests.
- With the bank closed, both are back to the plain red chip and the header
  summary.
- The "Quest items with no active quest" sections (leftovers, `X`, `?` and so
  on) never get a button.

## Approaches considered

- **Buttons in the checklist (picked).** It fits how the player reads the
  list zone by zone, and it builds on the bank counts the checklist already
  has.
- A single button on the bank window that takes everything for every quest.
  It is fast, but there is no choice: at endgame with 35 quests it fills the
  bags.
- Highlighting the item in the bank and letting the player drag it. No rule
  change, but it keeps the manual step the player wants gone.

## How it moves

- One stack every 0.15 s, the pace Mastercraft uses on this client.
- Each step checks that the bank is still open, the slot still holds the same
  item and is not locked, and the cursor is empty. Then it picks the stack up
  and puts it into an empty slot of a plain bag (not a profession bag). If
  anything is left on the cursor, it is put back with `ClearCursor`.
- No empty bag slot: it stops and says so in chat, with how many stacks were
  left in the bank.
- A whole stack moves, even if the quest needs fewer.
- A second click while it is moving adds to the queue, and a stack is never
  queued twice.
- The bank closing stops it.
- One chat line at the end says how many stacks were taken.

## Addendum: Put all in bank

Agreed the same day. The rule is widened to moves between bank and bags, both
ways, still only on a click.

- **Where:** a strip at the top of the checklist, shown only while the bank is
  open, with a **Put all in bank** button.
- **What moves:** quest items in the bags, in the owner's priority order, so a
  bank too small for all of them keeps the most useful ones:
  1. green `!` (`access`, `look`)
  2. items for quests in the log (a number), and yellow `!` (`future`)
  3. blue `!` (`again`)
  4. purple `!` (`event`)
  5. `?` (`unknown`), the triangle (`unsure`), still checking (`wait`)
  6. red `X` (`safe`)
- Items of a quest that is ready to turn in stay in the bags (my call).
- **Where it goes:** empty slots of plain bank containers only.
- **Bank full:** it stops. Chat says how many stacks are left and the group it
  stopped at.
- Items that are not quest items never move.
