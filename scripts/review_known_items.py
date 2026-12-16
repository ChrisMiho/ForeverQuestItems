#!/usr/bin/env python3
"""Check KnownItems.lua against the installed QuestieDB.

KnownItems.lua is a hand-picked list that patches gaps in the quest database.
QuestieDB keeps growing, so a line that was needed last month may be covered
now. This script reads QuestieDB's data straight from its .toc file (no game
needed) and says, for every line:

  - whether its item ID and name agree with the database,
  - for a repeatable hand-in ("again"): whether the database now ties the item
    to a quest, in which case the line can probably go,
  - for an access item: nothing to compare, only the ID check,
  - for a doubted item ("unsure"): which quest's X the line holds back,
  - for a hand-confirmed safe item: whether the database now knows a quest that
    uses it, in which case the "safe" claim needs another look.

Usage (from the repo root):

    python scripts/review_known_items.py
    python scripts/review_known_items.py --questiedb "D:/Games/.../AddOns/QuestieDB"
    python scripts/review_known_items.py --strict     # exit 1 if anything needs attention

The QuestieDB folder defaults to $WOW_ADDONS_DIR/QuestieDB, then to the
standard Forever install. scripts/build.sh runs this before every build.

Limits: it reads the data baked into the .toc. Corrections that QuestieDB and
Questie apply in Lua when the game starts are not evaluated; the script only
notes when an item ID is mentioned in those files, as a hint to look.
"""

import argparse
import base64
import glob
import os
import re
import sys

DEFAULT_ADDONS_DIR = "C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns"

# Field numbers, from QuestieDB/src/meta/questMeta.lua and itemMeta.lua
QUEST_NAME, QUEST_OBJECTIVES, QUEST_SOURCE_ITEM = 1, 10, 11
QUEST_REQUIRED_SOURCE_ITEMS, QUEST_FLAGS, QUEST_SPECIAL_FLAGS = 21, 23, 24
ITEM_NAME, ITEM_START_QUEST, ITEM_QUEST_REWARDS, ITEM_RELATED_QUESTS = 1, 5, 6, 15
OBJECTIVE_ITEMS, OBJECTIVE_SPELLS = 3, 6  # positions inside a quest's objectives
SPECIAL_REPEATABLE, FLAG_DAILY = 1, 4096


# --- CBOR, just enough of it --------------------------------------------------

class CborError(ValueError):
    pass


def cbor_decode(data):
    value, end = _cbor_item(data, 0)
    return value


def _cbor_item(data, at):
    if at >= len(data):
        raise CborError("ran off the end")
    first = data[at]
    major, info = first >> 5, first & 0x1F
    at += 1

    if major == 7:  # simple values and floats
        if info == 20:
            return False, at
        if info == 21:
            return True, at
        if info in (22, 23):
            return None, at
        if info in (25, 26, 27):
            import struct
            size = {25: 2, 26: 4, 27: 8}[info]
            fmt = {25: ">e", 26: ">f", 27: ">d"}[info]
            return struct.unpack(fmt, data[at:at + size])[0], at + size
        raise CborError("unsupported simple value %d" % info)

    if info < 24:
        count = info
    elif info in (24, 25, 26, 27):
        size = {24: 1, 25: 2, 26: 4, 27: 8}[info]
        count = int.from_bytes(data[at:at + size], "big")
        at += size
    else:
        raise CborError("indefinite lengths are not supported")

    if major == 0:
        return count, at
    if major == 1:
        return -1 - count, at
    if major == 2:  # QuestieDB stores its text as byte strings
        return data[at:at + count].decode("utf-8", "replace"), at + count
    if major == 3:
        return data[at:at + count].decode("utf-8", "replace"), at + count
    if major == 4:
        items = []
        for _ in range(count):
            item, at = _cbor_item(data, at)
            items.append(item)
        return items, at
    if major == 5:
        mapping = {}
        for _ in range(count):
            key, at = _cbor_item(data, at)
            value, at = _cbor_item(data, at)
            if isinstance(key, (int, str)):
                mapping[key] = value
        return mapping, at
    if major == 6:  # a tag: keep what it wraps
        return _cbor_item(data, at)
    raise CborError("unknown major type %d" % major)


# --- Reading QuestieDB's .toc ---------------------------------------------------

ROW = re.compile(rb"^## X-(Quest|Item)-(\d+)-(\w+): (.*)$")
CHUNK_HEADER = re.compile(r"^~(\d+)~$")


class Database:
    """Quest and item fields, decoded on demand from the baked .toc rows."""

    def __init__(self, folder):
        tocs = sorted(glob.glob(os.path.join(folder, "QuestieDB_Forever.toc"))) or \
            sorted(glob.glob(os.path.join(folder, "QuestieDB*.toc")))
        if not tocs:
            raise FileNotFoundError("no QuestieDB .toc in %s" % folder)
        self.path = tocs[0]
        self.version = "?"
        self.mode = "?"
        self.raw = {"Quest": {}, "Item": {}}  # kind -> id -> field -> base64 text

        with open(self.path, "rb") as handle:
            for line in handle:
                line = line.rstrip(b"\r\n")
                if line.startswith(b"## Version:"):
                    self.version = line.split(b":", 1)[1].strip().decode("utf-8", "replace")
                elif line.startswith(b"## X-Mode:"):
                    self.mode = line.split(b":", 1)[1].strip().decode("utf-8", "replace")
                match = ROW.match(line)
                if match:
                    kind, entity, field, value = match.groups()
                    self.raw[kind.decode()].setdefault(int(entity), {})[field.decode()] = value.decode("ascii", "replace")

        self.folder = folder
        self._scalars = {"Quest": {}, "Item": {}}

    def _decode(self, text):
        return cbor_decode(base64.b64decode(text))

    def _scalar_row(self, kind, entity):
        cache = self._scalars[kind]
        if entity not in cache:
            text = self.raw[kind].get(entity, {}).get("S")
            try:
                row = self._decode(text) if text else {}
            except (CborError, ValueError):
                row = {}
            cache[entity] = row if isinstance(row, dict) else {}
        return cache[entity]

    def field(self, kind, entity, index):
        """One field of a quest or item, or None."""
        rows = self.raw[kind].get(entity)
        if rows is None:
            return None
        text = rows.get(str(index))
        if text is not None:
            chunks = CHUNK_HEADER.match(text)
            if chunks:  # a long value split over several rows
                text = "".join(rows.get("%d-%d" % (index, part), "") for part in range(1, int(chunks.group(1)) + 1))
            try:
                return self._decode(text)
            except (CborError, ValueError):
                return None
        return self._scalar_row(kind, entity).get(index)

    def quest_name(self, quest):
        name = self.field("Quest", quest, QUEST_NAME)
        return name if isinstance(name, str) else "quest %d" % quest

    def item_name(self, item):
        name = self.field("Item", item, ITEM_NAME)
        return name if isinstance(name, str) else None

    def is_repeatable(self, quest):
        special = self.field("Quest", quest, QUEST_SPECIAL_FLAGS)
        flags = self.field("Quest", quest, QUEST_FLAGS)
        return (isinstance(special, int) and special & SPECIAL_REPEATABLE != 0) or \
            (isinstance(flags, int) and flags & FLAG_DAILY != 0)


def position(table, index):
    """Entry `index` (1-based) of a Lua table decoded as a list or a map."""
    if isinstance(table, list):
        return table[index - 1] if len(table) >= index else None
    if isinstance(table, dict):
        return table.get(index)
    return None


def entries(table):
    if isinstance(table, list):
        return [entry for entry in table if entry is not None]
    if isinstance(table, dict):
        return list(table.values())
    return []


def build_item_index(database):
    """itemID -> set of quests that use it, the way the addon builds it in game."""
    index = {}

    def add(item, quest):
        if isinstance(item, int) and item > 0:
            index.setdefault(item, set()).add(quest)

    for quest in database.raw["Quest"]:
        objectives = database.field("Quest", quest, QUEST_OBJECTIVES)
        for objective in entries(position(objectives, OBJECTIVE_ITEMS)):
            add(position(objective, 1), quest)
        for objective in entries(position(objectives, OBJECTIVE_SPELLS)):
            add(position(objective, 3), quest)
        for item in entries(database.field("Quest", quest, QUEST_REQUIRED_SOURCE_ITEMS)):
            add(item, quest)
        add(database.field("Quest", quest, QUEST_SOURCE_ITEM), quest)
    return index


def quests_for_item(database, index, item):
    quests = set(index.get(item, ()))
    for quest in entries(database.field("Item", item, ITEM_RELATED_QUESTS)):
        if isinstance(quest, int) and quest > 0:
            quests.add(quest)
    start = database.field("Item", item, ITEM_START_QUEST)
    if isinstance(start, int) and start > 0:
        quests.add(start)
    return sorted(quests)


# --- Reading KnownItems.lua -----------------------------------------------------

LINE = re.compile(r"^\s*\{(.*)\},\s*(?:--.*)?$")


def read_known_items(path):
    items = []
    with open(path, encoding="utf-8") as handle:
        for number, line in enumerate(handle, 1):
            match = LINE.match(line)
            if not match:
                continue
            body = match.group(1)
            name = re.search(r'name\s*=\s*"((?:[^"\\]|\\.)*)"', body)
            mark = re.search(r'mark\s*=\s*"(\w+)"', body)
            ident = re.search(r"\bid\s*=\s*(\d+)", body)
            if name and mark:
                items.append({
                    "line": number,
                    "name": name.group(1).replace('\\"', '"'),
                    "mark": mark.group(1),
                    "id": int(ident.group(1)) if ident else None,
                })
    return items


def mentioned_in_corrections(addons_dir, item):
    """Correction files (Lua, applied in game) that mention the item ID."""
    hits = []
    pattern = re.compile(r"(?<!\d)%d(?!\d)" % item)
    folders = [
        os.path.join(addons_dir, "QuestieDB", "src", "corrections"),
        os.path.join(addons_dir, "Questie", "Database", "Corrections"),
    ]
    for folder in folders:
        for path in glob.glob(os.path.join(folder, "**", "*.lua"), recursive=True):
            try:
                with open(path, encoding="utf-8", errors="replace") as handle:
                    if pattern.search(handle.read()):
                        hits.append(os.path.relpath(path, addons_dir).replace("\\", "/"))
            except OSError:
                pass
    return hits


# --- The review ----------------------------------------------------------------

def review(database, known, addons_dir):
    index = build_item_index(database)
    names = {}
    for item in database.raw["Item"]:
        name = database.item_name(item)
        if name:
            names.setdefault(name, []).append(item)

    attention = 0
    lines = []
    for entry in known:
        notes = []
        flagged = False
        item = entry["id"]
        by_name = names.get(entry["name"], [])

        # the ID, against the database's own item names
        if item is None:
            if len(by_name) == 1:
                item = by_name[0]
                notes.append("no ID written: the database says id = %d" % item)
                flagged = True
            elif by_name:
                notes.append("no ID written: several items have this name: %s" % ", ".join(map(str, by_name)))
                flagged = True
            else:
                notes.append("no ID written, and the database has no item with this name")
        else:
            actual = database.item_name(item)
            if actual is None:
                notes.append("id %d is not in the database" % item)
                if by_name:
                    notes.append("an item with this name is id %s" % ", ".join(map(str, by_name)))
                    item = by_name[0]
                    flagged = True
            elif actual != entry["name"]:
                notes.append("WRONG ID: %d is '%s'" % (item, actual))
                flagged = True
                if by_name:
                    notes.append("'%s' is id %s" % (entry["name"], ", ".join(map(str, by_name))))
                    item = by_name[0]
                else:
                    item = None

        # what the database knows about it
        if item is not None:
            quests = quests_for_item(database, index, item)
            if entry["mark"] == "again":
                repeatable = [quest for quest in quests if database.is_repeatable(quest)]
                if repeatable:
                    notes.append("THE DATABASE NOW KNOWS THIS as a repeatable hand-in (%s): the line can go" % ", ".join(
                        "%d %s" % (quest, database.quest_name(quest)) for quest in repeatable[:3]))
                    flagged = True
                elif quests:
                    notes.append("the database ties it to %s, none repeatable: check which is right" % ", ".join(
                        "%d %s" % (quest, database.quest_name(quest)) for quest in quests[:3]))
                    flagged = True
                else:
                    notes.append("still needed: the database has no quest for it")
            elif entry["mark"] == "safe":
                if quests:
                    notes.append("the database ties it to %s: check that it is really safe to destroy" % ", ".join(
                        "%d %s" % (quest, database.quest_name(quest)) for quest in quests[:3]))
                    flagged = True
                else:
                    notes.append("confirmed safe by hand: the database has no quest for it")
            elif entry["mark"] == "unsure":
                if quests:
                    notes.append("X held back by hand (the database ties it to %s): remove the line, or make it "
                                 "access, once a player has checked" % ", ".join(
                                     "%d %s" % (quest, database.quest_name(quest)) for quest in quests[:3]))
                else:
                    notes.append("THE DATABASE HAS NO QUEST FOR IT, so there is no X to hold back: the line does nothing")
                    flagged = True
            else:
                rewards = [quest for quest in entries(database.field("Item", item, ITEM_QUEST_REWARDS))
                           if isinstance(quest, int)]
                notes.append("kept by hand" + (
                    " (reward of %s)" % ", ".join(database.quest_name(quest) for quest in rewards[:2]) if rewards else ""))

            # Corrections are Lua that only runs in game. A bare number match is a weak hint
            # (IDs of quests, NPCs and items overlap), so it is noted, never flagged.
            if entry["mark"] == "again" and not quests:
                corrections = mentioned_in_corrections(addons_dir, item)
                if corrections:
                    notes.append("the number %d appears in %s" % (item, ", ".join(corrections[:2])))

        attention += flagged
        lines.append("%s %-6s %-34s %s" % ("!" if flagged else " ", entry["mark"], entry["name"], "; ".join(notes)))
    return lines, attention


def main():
    parser = argparse.ArgumentParser(description="Check KnownItems.lua against the installed QuestieDB.")
    parser.add_argument("--questiedb", help="path to the QuestieDB addon folder")
    parser.add_argument("--known", help="path to KnownItems.lua")
    parser.add_argument("--strict", action="store_true", help="exit 1 when a line needs attention")
    args = parser.parse_args()

    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    known_path = args.known or os.path.join(root, "KnownItems.lua")
    addons_dir = os.environ.get("WOW_ADDONS_DIR") or DEFAULT_ADDONS_DIR
    folder = args.questiedb or os.path.join(addons_dir, "QuestieDB")
    if args.questiedb:
        addons_dir = os.path.dirname(os.path.abspath(folder))

    known = read_known_items(known_path)
    if not known:
        print("review: no lines found in %s" % known_path)
        return 1
    try:
        database = Database(folder)
    except (FileNotFoundError, OSError) as problem:
        print("review: skipped, QuestieDB not found (%s)" % problem)
        return 0

    lines, attention = review(database, known, addons_dir)
    print("Known items review against QuestieDB %s (%s, %d quests, %d items)" % (
        database.version, database.mode, len(database.raw["Quest"]), len(database.raw["Item"])))
    for line in lines:
        print(line)
    print("%d lines, %d need attention%s" % (len(lines), attention, "" if attention else ": nothing to do"))
    return 1 if (attention and args.strict) else 0


if __name__ == "__main__":
    sys.exit(main())
