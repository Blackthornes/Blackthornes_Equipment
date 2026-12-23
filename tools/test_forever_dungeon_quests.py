"""Tests for tools/forever_dungeon_quests.py. Run: python tools/test_forever_dungeon_quests.py"""

import os
import struct
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lupa import lua51  # noqa: E402
from forever_dungeon_quests import (STRING_BITS, from_cache, from_facts, from_save,  # noqa: E402
                                    known_dungeons, merge, read_cache, render, shared_from_save)

checks = 0
failures = 0


def expect(label, ok):
    global checks, failures
    checks += 1
    if not ok:
        failures += 1
        print("FAIL: " + label)


def record(qid, title, level, low, sort, after=0, texts=("Do the thing.", "Go on.")):
    """One made-up cache record, laid out as the game keeps them."""
    fields = [0] * 12
    fields[0], fields[1], fields[2], fields[4], fields[6], fields[9] = qid, 2, level, low, sort, after
    body = struct.pack("<12i", *fields) + b"\0" * 40
    strings = [title.encode()] + [t.encode() for t in texts]
    lengths = [len(s) for s in strings] + [0] * (len(STRING_BITS) - len(strings))
    value, used = 0, 0
    for width, n in zip(STRING_BITS, lengths):
        value = (value << width) | n
        used += width
    value <<= 96 - used
    body += value.to_bytes(12, "big") + b"".join(strings)
    return struct.pack("<II", qid, len(body)) + body


def cache(*records, locale=b"SUne"):
    head = b"TSQW" + b"2\x13\x01\x00" + locale + struct.pack("<III", 0, 12, 0)
    return head + b"".join(records) + struct.pack("<II", 0, 0)


AREAS = {9001: "2999", 9002: "3065"}

data = cache(record(95001, "Into the Ruins", 25, 20, 9001, after=95002),
             record(95002, "Deeper Still", 26, 21, 9001),
             record(95003, "Out in the Fields", 20, 15, 85),
             record(95004, "Thane's Due", 30, 28, 9002))
records = read_cache(data)
expect("every record is read", len(records) == 4)
expect("the title comes out whole", records[0]["title"] == "Into the Ruins")
expect("levels come out", records[0]["level"] == 25 and records[0]["min"] == 20)

found = from_cache(records, AREAS)
expect("only quests filed inside a dungeon", set(found) == {95001, 95002, 95004})
expect("the dungeon is the area's map", found[95001]["dungeon"] == "2999" and found[95004]["dungeon"] == "3065")
expect("the quest before comes from the one after", found[95002]["prev"] == 95001 and found[95001]["prev"] == 0)

expect("another language's cache is not read", read_cache(cache(record(1, "Eins", 1, 1, 9001), locale=b"EDed")) == [])
expect("a broken file reads as nothing", read_cache(b"junk") == [])

keys = known_dungeons()
expect("Forever's dungeons are known", "2999" in keys and "3065" in keys and "36" in keys)

save = """BlackthornesEquipmentDB = {
    learnedDungeonQuests = {
        [95002] = { dungeon = "2999", title = "Deeper Still", level = 26, min = 37, side = "H",
            giver = "Someone", npc = true, zone = "Tirisfal Glades", x = 61.5, y = 50.2, at = 1 },
        [95009] = { dungeon = "nowhere", title = "Lost" },
        [95010] = { dungeon = "2999", title = 7 },
    },
    characterGear = { ["Player-1"] = { name = "Never Copied" } },
}"""
with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False, encoding="utf-8") as f:
    f.write(save)
    path = f.name
try:
    learned = from_save(lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False), path, keys)
finally:
    os.remove(path)
expect("a learned quest is read", 95002 in learned and learned[95002]["giver"] == "Someone")
expect("an unknown dungeon is left out", 95009 not in learned)

# The save's lowest level is only the level of the character who took the
# quest (37 here). It wrote itself over the client's own (21), and the quest
# went missing under My Level Only until 37 (2026-12-07).
expect("the save's reading has the taker's level", learned[95002]["min"] == 37)
row = merge(found[95002], learned[95002], taken=True)
expect("the taker's level never raises the client's lowest level", row["min"] == 21)
lower = merge(dict(row, min=30), dict(learned[95002], min=24), taken=True)
expect("a lower taker's level brings it down", lower["min"] == 24)
alone = merge({"dungeon": "2999", "title": "Met Only", "level": 30}, {"min": 37, "level": 30}, taken=True)
expect("with nothing else known it opens by the quest's own level", alone["min"] == 30)
expect("the save fills in the giver and side", row["giver"] == "Someone" and row["side"] == "H")
expect("the cache's quest before is kept", row["prev"] == 95001)

text = render({95002: row})
expect("the row is written in the data's shape",
       '[95002] = { "2999", "Deeper Still", 21, 26, "H", 0, "Someone", "Tirisfal Glades", 61.5, 50.2, 0, 95001 },' in text)
expect("nothing about the player is written", "Never Copied" not in text and "Player-1" not in text)

shared_save = """BlackthornesEquipmentDB = {
    learnedDungeonQuests = {},
    sharedData = {
        ["a1b2c3d4e5f6"] = { at = 5, quests = {}, vendors = {},
            dungeons = { [95020] = { dungeon = "2999", title = "Sent Down", level = 24, min = 31, side = "A" },
                         [95021] = { dungeon = "nowhere", title = "Lost" } } },
        ["olderolder12"] = { at = 4, quests = {}, vendors = {} },
        ["badbadbadbad"] = "junk",
    },
    sharedDataLog = { { at = 5, name = "Somebody", vendors = 0, quests = 1 } },
}"""
with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False, encoding="utf-8") as f:
    f.write(shared_save)
    path = f.name
try:
    shares = shared_from_save(lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False), path, keys)
finally:
    os.remove(path)
expect("a sender's dungeon quests are read", any(95020 in sh and sh[95020]["side"] == "A" for sh in shares))
expect("an unknown dungeon in a share is left out", not any(95021 in sh for sh in shares))
expect("an older sender with no dungeon quests is fine", len(shares) == 2)
sent = [sh for sh in shares if 95020 in sh][0][95020]
expect("a sender's level never raises the client's lowest level",
       merge({"dungeon": "2999", "title": "Sent Down", "level": 24, "min": 18}, sent, taken=True)["min"] == 18)

facts = {"quests": {
    "95030": {"dungeon": "3065", "title": "Checked Ahead", "min": 10, "level": 15, "side": "A",
              "giver": "Someone", "zone": "Ironforge", "x": 32.6, "y": 44.6, "reward": 279898},
    "95031": {"dungeon": "3065", "title": "Not in the Client", "min": 10, "level": 15},
    "95032": {"dungeon": "nowhere", "title": "Lost", "min": 1},
    "95033": {"dungeon": "2999", "title": "Class Only", "min": 16, "classes": 2},
}}
checked = from_facts(facts, keys, {95030, 95032, 95033})
expect("a fact the client has is read", checked[95030]["giver"] == "Someone" and checked[95030]["reward"] == 279898)
expect("a fact the client lacks is left out", 95031 not in checked)
expect("a fact in an unknown dungeon is left out", 95032 not in checked)
expect("a class quest keeps its classes", checked[95033]["classes"] == 2)
expect("a quest with no level takes its lowest", checked[95033]["level"] == 16)
later = merge(checked[95030], {"dungeon": "3065", "title": "Checked Ahead", "level": 16, "min": 11})
expect("the game's own reading wins over a fact", later["level"] == 16 and later["giver"] == "Someone")

# A taker's side is only the side of the character who took the quest. A
# quest checked by hand with no side, or seen offered to both sides, is open
# to both (deep audit, 2026-12-07: Willix the Importer and Extinguishing the
# Idol were hidden from the Alliance).
both_fact = checked[95033]
expect("a fact with no side is open to both sides", both_fact.get("both") is True and "side" not in both_fact)
expect("a fact with a side keeps it", checked[95030]["side"] == "A" and not checked[95030].get("both"))
taken_side = merge(both_fact, {"dungeon": "2999", "title": "Class Only", "side": "H"}, taken=True)
expect("a taker's side never sticks to a quest open to both", "side" not in taken_side)
healed = merge({"dungeon": "2999", "title": "Class Only", "side": "H", "min": 16, "level": 16}, both_fact)
expect("a side shipped before goes once the facts say both", "side" not in healed)
expect("and the rest of the row stays", healed["min"] == 16 and healed["dungeon"] == "2999")
expect("a taker's side still fills a quest nothing else knows",
       merge({"dungeon": "2999", "title": "New"}, {"dungeon": "2999", "title": "New", "side": "H"}, taken=True)["side"] == "H")
with tempfile.TemporaryDirectory() as tmp:
    both_save = os.path.join(tmp, "both.lua")
    with open(both_save, "w", encoding="utf-8") as f:
        f.write('BlackthornesEquipmentDB = { learnedDungeonQuests = { [95040] = { dungeon = "2999", '
                'title = "Seen By Both", level = 20, min = 20, side = "H" } }, '
                'learnedQuests = { [95040] = { title = "Seen By Both", side = "AH", rewards = {} } } }')
    seen_both = from_save(lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False), both_save, keys)
expect("a quest the save saw offered to both sides has no side", seen_both[95040].get("both") is True
       and "side" not in seen_both[95040])
# Two takers on different sides prove both sides take it. The Sparklematic
# 5200 (4601) was sent once by an Alliance player and once by a Horde one;
# the first share's side stuck and the refold hid it from the Horde.
sparkle = {"dungeon": "90", "title": "The Sparklematic 5200!", "min": 30, "level": 30}
for taker in ("A", "H"):
    sparkle = merge(sparkle, {"dungeon": "90", "title": "The Sparklematic 5200!", "min": 31,
                              "level": 30, "side": taker}, taken=True)
expect("a quest taken by both sides has no side", "side" not in sparkle and sparkle.get("both") is True)
again = merge(sparkle, {"dungeon": "90", "title": "The Sparklematic 5200!", "side": "A"}, taken=True)
expect("and a later taker never narrows it", "side" not in again)
home = merge({"dungeon": "3065", "title": "Important Heirlooms", "side": "A", "zone": "Ironforge"},
             {"dungeon": "3065", "title": "Important Heirlooms", "side": "H"}, taken=True)
expect("a quest given in a home zone keeps that side", home["side"] == "A" and not home.get("both"))
home_new = merge({"dungeon": "3065", "title": "Given Here", "side": "A"},
                 {"dungeon": "3065", "title": "Given Here", "side": "H", "zone": "Ironforge"}, taken=True)
expect("even when the taker's row names the zone", home_new["side"] == "A")

shipped_rows = open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Data",
                                 "ForeverDungeonQuests.lua"), encoding="utf-8").read()
one_sided = []
for qid in ("1144", "3525", "2904", "2278", "2418", "709"):
    row = [line for line in shipped_rows.splitlines() if line.strip().startswith("[%s] = {" % qid)]
    if row and (', "A", ' in row[0] or ', "H", ' in row[0]):
        one_sided.append(qid)
expect("shipped quests the facts say both sides take have no side (%s)" % ", ".join(one_sided), not one_sided)

lua = lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False)
lua.execute("ns = {}")
lua.execute(text.replace("local _, ns = ...", ""))
expect("the file loads", lua.eval("ns.FOREVER_DUNGEON_QUESTS[95002][2]") == "Deeper Still")

# The side check reads the zone a doubtful giver's name was kept with.
with tempfile.TemporaryDirectory() as tmp:
    home_save = os.path.join(tmp, "home.lua")
    with open(home_save, "w", encoding="utf-8") as f:
        f.write('BlackthornesEquipmentDB = { learnedDungeonQuests = { [95041] = { dungeon = "2999", '
                'title = "Home", side = "H", giver = "Groupmate", zone = "Durotar", x = 5, y = 6 } }, '
                'learnedQuests = { [95041] = { title = "Home", side = "AH", rewards = {} } } }')
    at_home = from_save(lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False), home_save, keys)[95041]
expect("a doubtful giver goes but the home zone's side stays",
       at_home.get("side") == "H" and "giver" not in at_home and "zone" not in at_home)

# A quest started from an item named the player as its giver, and one shared
# in a group the player who shared it. No such name may ship.
import contextlib  # noqa: E402
import io  # noqa: E402
import forever_dungeon_quests  # noqa: E402

with tempfile.TemporaryDirectory() as tmp:
    with open(os.path.join(tmp, "QuestV2.csv"), "w", encoding="utf-8") as f:
        f.write("ID\n")
    name_save = os.path.join(tmp, "names.lua")
    spot = 'zone = "Durotar", x = 5, y = 6'
    with open(name_save, "w", encoding="utf-8") as f:
        f.write('BlackthornesEquipmentDB = { characterGear = { ["Player-1-1"] = { name = "Testchar" } }, '
                'learnedDungeonQuests = { '
                '[97021] = { dungeon = "2999", title = "Own", giver = "Testchar", npc = true, %s }, '
                '[97022] = { dungeon = "2999", title = "Group", giver = "Groupmate", %s }, '
                '[97023] = { dungeon = "2999", title = "Met", giver = "Orokk", npc = true, %s }, '
                '[97024] = { dungeon = "2999", title = "Known", giver = "Executor Arren", %s } }, '
                'sharedData = { ["a1b2c3d4e5f6"] = { dungeons = { '
                '[97025] = { dungeon = "2999", title = "Sent", giver = "Sendername", %s } } } } }' % ((spot,) * 5))
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        forever_dungeon_quests.main(["--tables", tmp, "--stdout", "--shared", name_save])
folded = {line.split("]")[0].strip(" ["): line for line in out.getvalue().splitlines() if line.startswith("    [")}
for qid, name in (("97021", "Testchar"), ("97022", "Groupmate"), ("97025", "Sendername")):
    expect("the quest %s \"gave\" ships without the name or spot" % name,
           qid in folded and name not in out.getvalue() and '0, "", "", 0, 0' in folded[qid])
expect("an NPC met in game stays", '"Orokk", "Durotar", 5, 6' in folded["97023"])
expect("so does a giver the game's data names", '"Executor Arren", "Durotar", 5, 6' in folded["97024"])

print(f"{checks - failures}/{checks} checks passed")
sys.exit(1 if failures else 0)
