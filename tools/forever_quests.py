"""Writes Data/ForeverQuests.lua: quests and quest rewards met on WoW:
Forever that the Classic data in Data/Sources.lua lacks.

Run from the repository root:

    python tools/forever_quests.py [saved file ...]

A saved file is the addon's account save, Blackthornes_Equipment.lua from
the game's WTF/Account/<account>/SavedVariables folder. Only its
`learnedQuests` table is read (Logic/QuestLearn.lua: quest ID -> title,
levels, who gave it and where, the gear it rewards and, for a quest the
Classic data lacks, its other reward items, money and XP), so nothing about
the player or their characters is copied. A giver ships only when the save
says it is no player (`npc`) or the addon's own data names it: a quest
started from an item, or shared in a group, was saved with a player's name.

The quests already in Data/ForeverQuests.lua are kept, and a newer reading
of the same quest adds to them. The "rewards" part of tools/forever_facts.json
(quests, the quest before each, givers and spots, kept only when the Forever
client's game tables have the quest and the item) is folded in last and only
fills what nothing else says, so a quest seen in game always wins. A quest the Classic data already has, with
every reward linked, is left out, since there is nothing to add. A save
shows only the side of the character who took a quest, so a quest the
"rewards" part lists with no side that already ships open to both stays
open to both.

Options:
    --stdout   print the file instead of writing it
    --shared   also fold in the quests players sent (sharedData, from
               Logic/Contribute.lua). Only each sender's quests are read,
               never who sent them, and the save is never changed. They go
               in before the save's own, so the player's own readings win.
"""

import os
import sys

from lupa import lua51

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from forever_npcs import READ_SAVE, lua_string, num, run_file  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTPUT = os.path.join(ROOT, "Data", "ForeverQuests.lua")
FACTS = os.path.join(ROOT, "tools", "forever_facts.json")


def classic(lua):
    """({quest ID: the quest before it or None}, {itemID: (quest IDs, given
    quest IDs)}) from Data/Sources.lua."""
    lua.execute("ns = {}")
    run_file(lua, os.path.join(ROOT, "Data", "Sources.lua"))
    data = lua.eval("ns.Sources")
    quests = {int(q): (int(data.QUESTS[q].p) if data.QUESTS[q].p else None)
              for q in data.QUESTS}
    items = {}
    for item_id in data.ITEMS:
        row = data.ITEMS[item_id]
        q = {int(v) for v in (row.q or {}).values()}
        g = {int(v) for v in (row.g or {}).values()}
        items[int(item_id)] = (q, g)
    return quests, items


def opens_at(rec):
    """Keep the level a quest opens at at or below its own level. A save
    keeps the level of the character who first saw the quest, so a level 20
    quest first seen at 49 said 49 and stayed hidden until then (deep audit,
    2026-12-07)."""
    if rec.get("min") and rec.get("level") and rec["min"] > rec["level"]:
        rec["min"] = rec["level"]
    return rec


def clean(raw):
    """One quest record, checked field by field; None when it is unusable."""
    try:
        rec = {}
        if raw["title"]:
            rec["title"] = str(raw["title"])
        for key in ("level", "min"):
            if raw[key] is not None:
                rec[key] = int(raw[key])
        opens_at(rec)
        if raw["giver"] is not None:
            rec["giver"] = str(raw["giver"])
        if raw["zone"] is not None:
            rec["zone"] = str(raw["zone"])
        for key in ("x", "y"):
            if raw[key] is not None:
                rec[key] = float(raw[key])
        if raw["side"] in ("A", "H", "AH"):
            rec["side"] = str(raw["side"])
        if raw["prev"] is not None and int(raw["prev"]) > 0:
            rec["prev"] = int(raw["prev"])
        for key in ("classes", "races"):
            if raw[key] is not None and int(raw[key]) > 0:
                rec[key] = int(raw[key])
        rewards = []
        for i in sorted((raw["rewards"] or {}).keys()):
            r = raw["rewards"][i]
            rewards.append((int(r[1]), int(r[2] or 0), int(r[3] or 0), bool(r[4])))
        rec["rewards"] = rewards
        items = []
        for i in sorted((raw["items"] or {}).keys()):
            r = raw["items"][i]
            item_id, count = int(r[1]), int(r[2] or 1)
            if item_id > 0 and count > 0:
                items.append((item_id, count, bool(r[3])))
        if items:
            rec["items"] = items
        for key in ("money", "xp"):
            if raw[key] is not None and int(raw[key]) > 0:
                rec[key] = int(raw[key])
        # A quest with no title is kept only for its gear or the quest
        # before it; the game names it as it loads (Logic/QuestLearn.lua).
        if "title" not in rec and not rewards and "prev" not in rec:
            return None
        return rec
    except (TypeError, ValueError, KeyError):
        return None


def table_to_records(lua_table):
    found = {}
    for quest_id in lua_table or {}:
        rec = clean(lua_table[quest_id])
        if rec:
            if lua_table[quest_id]["npc"] is True:
                rec["npc"] = True
            found[int(quest_id)] = rec
        else:
            print(f"skipped a row that could not be read: {quest_id}", file=sys.stderr)
    return found


def known_givers():
    """Every NPC and quest giver the addon's own data and
    tools/forever_facts.json name."""
    import json
    lua = lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False)
    lua.execute("ns = {}")
    for name in ("Sources", "DungeonQuests", "ForeverNPCs", "ForeverVendors", "ForeverQuests",
                 "ForeverDungeonQuests"):
        path = os.path.join(ROOT, "Data", name + ".lua")
        if os.path.exists(path):
            run_file(lua, path)
    names = set()
    for table, field in (("Sources.NPCS", 1), ("Sources.QUESTS", 6), ("DUNGEON_QUESTS", 7), ("ForeverNPCs", 1),
                         ("ForeverVendors", "name"), ("ForeverQuests", "giver"), ("FOREVER_DUNGEON_QUESTS", 7)):
        rows = lua.eval("ns." + table)
        names |= {rows[key][field] for key in rows or {}}
    if os.path.exists(FACTS):
        with open(FACTS, encoding="utf-8") as f:
            raw = json.load(f) or {}
        for part in ("quests", "rewards"):
            names |= {rec.get("giver") for rec in (raw.get(part) or {}).values() if isinstance(rec, dict)}
    return names - {None, ""}


def drop_givers(records, bad):
    """Take out the giver, and the spot kept with it, where `bad` says so."""
    for rec in records.values():
        if "giver" in rec and bad(rec):
            for key in ("giver", "zone", "x", "y"):
                rec.pop(key, None)


def keep_npcs(records):
    """Drop every giver that may be a player: a quest started from an item
    was saved with the player's name, and one shared in a group with that of
    the player who shared it. A giver stays when the save says it is no
    player (`npc`, Logic/QuestLearn.lua) or the addon's data names it.
    Returns the records, without the `npc` mark."""
    unsure = any("giver" in rec and not rec.get("npc") for rec in records.values())
    known = known_givers() if unsure else set()
    drop_givers(records, lambda rec: not rec.get("npc") and rec["giver"] not in known)
    for rec in records.values():
        rec.pop("npc", None)
    return records


def from_save(lua, path):
    with open(path, encoding="utf-8") as f:
        db, why = lua.eval(READ_SAVE)(f.read())
    if why:
        print(f"could not read {path}: {why}", file=sys.stderr)
    return keep_npcs(table_to_records(db and db.learnedQuests))


def own_names(lua, path):
    """The names of the characters in one account save."""
    with open(path, encoding="utf-8") as f:
        db, _ = lua.eval(READ_SAVE)(f.read())
    gear = db and db.characterGear
    return {str(gear[key]["name"]) for key in gear or {} if gear[key]["name"]}


def drop_own_givers(records, names):
    """A second guard: no name of a character in the save ships as a giver,
    not even one already in the shipped data."""
    drop_givers(records, lambda rec: rec["giver"] in names)


def shared_from_save(lua, path):
    """What players sent, by Logic/Contribute.lua, in one account save: each
    sender's `quests` from `sharedData`. The sender ids are only keys."""
    with open(path, encoding="utf-8") as f:
        db, why = lua.eval(READ_SAVE)(f.read())
    if why:
        print(f"could not read {path}: {why}", file=sys.stderr)
    found = []
    shared = db and db.sharedData
    for sender in shared or {}:
        entry = shared[sender]
        try:
            found.append(keep_npcs(table_to_records(entry["quests"])))
        except (TypeError, KeyError):
            print("skipped a share that could not be read", file=sys.stderr)
    return found


def shipped(lua):
    if not os.path.exists(OUTPUT):
        return {}
    lua.execute("ns = {}")
    run_file(lua, OUTPUT)
    return table_to_records(lua.eval("ns.ForeverQuests"))


def merge(old, new):
    """Add a newer reading of a quest to an older one."""
    rec = dict(old)
    for key in ("title", "level", "giver", "zone", "x", "y", "prev", "classes", "races"):
        if key in new and (key not in rec or key == "level"):
            rec[key] = new[key]
    if "min" in new:
        rec["min"] = min(rec.get("min", new["min"]), new["min"])
    if "side" in new:
        old_side = rec.get("side")
        rec["side"] = new["side"] if old_side in (None, new["side"]) else "AH"
    rewards = {r[0]: r for r in rec["rewards"]}
    for r in new["rewards"]:
        have = rewards.get(r[0])
        if have:
            rewards[r[0]] = (r[0], have[1] or r[1], have[2] or r[2], have[3] or r[3])
        else:
            rewards[r[0]] = r
    rec["rewards"] = [rewards[k] for k in sorted(rewards)]
    items = {r[0]: r for r in rec.get("items", [])}
    for r in new.get("items", []):
        have = items.get(r[0])
        items[r[0]] = (r[0], have[1], have[2] or r[2]) if have else r
    if items:
        rec["items"] = [items[k] for k in sorted(items)]
    for key in ("money", "xp"):
        if key in new and key not in rec:
            rec[key] = new[key]
    return rec


def facts():
    """The quest records in tools/forever_facts.json, each checked as a
    saved one is; {} when there are none."""
    import json
    if not os.path.exists(FACTS):
        return {}
    with open(FACTS, encoding="utf-8") as f:
        raw = (json.load(f) or {}).get("rewards") or {}
    found = {}
    for quest_id, rec in raw.items():
        if not isinstance(rec, dict):
            continue
        row = {key: rec.get(key) for key in (
            "title", "level", "min", "giver", "zone", "x", "y", "side", "prev",
            "classes", "races", "money", "xp")}
        row["rewards"] = {i + 1: {j + 1: v for j, v in enumerate(r)}
                          for i, r in enumerate(rec.get("rewards") or [])
                          if isinstance(r, list) and len(r) == 4}
        row["items"] = None
        try:
            quest_id = int(quest_id)
        except ValueError:
            continue
        clean_rec = clean(row)
        if clean_rec and quest_id > 0:
            found[quest_id] = clean_rec
    return found


def dungeon_sides():
    """Each quest's side from the "quests" part of tools/forever_facts.json
    (Forever's dungeon quests), "A" or "H"; {} when there are none. A quest
    listed there may sit in the rewards part without its side (Remember
    That I Love You did, and was offered to Horde)."""
    import json
    if not os.path.exists(FACTS):
        return {}
    with open(FACTS, encoding="utf-8") as f:
        raw = (json.load(f) or {}).get("quests") or {}
    found = {}
    for quest_id, rec in raw.items():
        try:
            quest_id = int(quest_id)
        except ValueError:
            continue
        if isinstance(rec, dict) and rec.get("side") in ("A", "H"):
            found[quest_id] = rec["side"]
        elif isinstance(rec, dict) and not rec.get("side"):
            # Checked by hand with no side: both sides take it, whatever
            # side the save saw take it (deep audit, 2026-12-07).
            found[quest_id] = "AH"
    return found


def checked_both(records, checked):
    """Quests the "rewards" part of tools/forever_facts.json lists with no
    side that already ship with no side, so open to both. A save shows only
    the side of the character who took a quest, so it never narrows one of
    these (bug pass, 2026-12-10: a Horde save narrowed ten Mount Hyjal
    quests to Horde, and Alliance lost them). One already shipped for one
    side keeps that side."""
    return {quest_id for quest_id, rec in checked.items()
            if "side" not in rec and quest_id in records and "side" not in records[quest_id]}


def fill(rec, extra):
    """rec with what only extra says added; rec wins wherever both say."""
    out = dict(rec)
    for key, value in extra.items():
        if key not in ("rewards", "items") and key not in out:
            out[key] = value
    have = {r[0] for r in out["rewards"]}
    out["rewards"] = sorted(out["rewards"] + [r for r in extra["rewards"] if r[0] not in have])
    return out


def new_to_classic(quest_id, rec, quests, items):
    """Does the record say anything Classic's data does not?"""
    if quest_id not in quests:
        return True
    # Forever asks for a quest first that Classic does not (Land Ho! before
    # Sunken Treasure).
    if rec.get("prev") and isinstance(quests, dict) and not quests.get(quest_id):
        return True
    for item_id, _req, _ilvl, given in rec["rewards"]:
        q, g = items.get(item_id, (set(), set()))
        if quest_id not in q or (given and quest_id not in g):
            return True
    return False


def render(records):
    lines = [
        "-- Blackthornes Equipment -- Data/ForeverQuests.lua",
        "-- Quests and quest rewards met on WoW: Forever that the Classic data in",
        "-- Data/Sources.lua lacks.",
        "--",
        "-- Generated by tools/forever_quests.py from quests seen in game",
        "-- (Logic/QuestLearn.lua keeps one whenever a quest is offered or handed",
        "-- in) and tools/forever_facts.json. Do not edit by hand: rerun the tool.",
        "-- Each quest ID lists",
        "-- { title, level, min, giver, zone, x, y, side, prev, rewards = { { itemID,",
        "-- required level, item level, given }, ... }, items = { { itemID, count,",
        "-- given }, ... }, money, xp }, as Logic/QuestLearn.lua keeps them. side",
        "-- is \"A\", \"H\" or \"AH\", the sides it was offered to. items, money and",
        "-- xp are the rewards that are not gear, for quests the Classic data lacks.",
        "-- prev is the quest to do before this one. classes and races, when",
        "-- given, are the game's class and race bits of who may take it. A quest",
        "-- with no title is named by the game as it loads.",
        "",
        "local _, ns = ...",
        "",
        "ns.ForeverQuests = {",
    ]
    for quest_id in sorted(records):
        rec = records[quest_id]
        parts = [f"title = {lua_string(rec['title'])}"] if "title" in rec else []
        for key in ("level", "min"):
            if key in rec:
                parts.append(f"{key} = {rec[key]}")
        for key in ("giver", "zone"):
            if key in rec:
                parts.append(f"{key} = {lua_string(rec[key])}")
        for key in ("x", "y"):
            if key in rec:
                parts.append(f"{key} = {num(rec[key])}")
        if "side" in rec:
            parts.append(f"side = {lua_string(rec['side'])}")
        if "prev" in rec:
            parts.append(f"prev = {rec['prev']}")
        for key in ("classes", "races"):
            if key in rec:
                parts.append(f"{key} = {rec[key]}")
        rewards = ", ".join(
            "{ %d, %d, %d, %s }" % (i, req, ilvl, "true" if given else "false")
            for i, req, ilvl, given in rec["rewards"]
        )
        parts.append("rewards = { " + rewards + " }" if rewards else "rewards = {}")
        if rec.get("items"):
            parts.append("items = { " + ", ".join(
                "{ %d, %d, %s }" % (i, count, "true" if given else "false")
                for i, count, given in rec["items"]) + " }")
        for key in ("money", "xp"):
            if key in rec:
                parts.append(f"{key} = {rec[key]}")
        lines.append(f"    [{quest_id}] = {{ " + ", ".join(parts) + " },")
    lines.append("}")
    return "\n".join(lines) + "\n"


def main(argv):
    to_stdout = "--stdout" in argv
    with_shared = "--shared" in argv
    saves = [a for a in argv if a not in ("--stdout", "--shared")]
    lua = lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False)
    quests, items = classic(lua)
    records = shipped(lua)
    checked = facts()
    both = checked_both(records, checked)
    if with_shared:
        for path in saves:
            for share in shared_from_save(lua, path):
                for quest_id, rec in share.items():
                    records[quest_id] = merge(records[quest_id], rec) if quest_id in records else rec
    for path in saves:
        for quest_id, rec in from_save(lua, path).items():
            records[quest_id] = merge(records[quest_id], rec) if quest_id in records else rec
    for path in saves:
        drop_own_givers(records, own_names(lua, path))
    for quest_id, rec in checked.items():
        records[quest_id] = fill(records[quest_id], rec) if quest_id in records else rec
    for quest_id in both:
        records[quest_id].pop("side", None)
    for quest_id, side in dungeon_sides().items():
        if quest_id in records and ("side" not in records[quest_id] or side == "AH"):
            records[quest_id]["side"] = side
    kept = {q: opens_at(r) for q, r in records.items() if new_to_classic(q, r, quests, items)}
    text = render(kept)
    if to_stdout:
        sys.stdout.write(text)
    else:
        with open(OUTPUT, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        print(f"{len(kept)} quests written to Data/ForeverQuests.lua")


if __name__ == "__main__":
    main(sys.argv[1:])
