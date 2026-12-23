"""Tests for tools/forever_quests.py. Run: python tools/test_forever_quests.py"""

import os
import re
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
from lupa import lua51  # noqa: E402
from forever_quests import from_save, shared_from_save, merge, new_to_classic, render, fill  # noqa: E402

checks = 0
failures = 0


def expect(label, ok):
    global checks, failures
    checks += 1
    if not ok:
        failures += 1
        print("FAIL: " + label)


def read(text):
    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False, encoding="utf-8") as f:
        f.write(text)
        path = f.name
    try:
        return from_save(lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False), path)
    finally:
        os.remove(path)

def read_shared(text):
    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False, encoding="utf-8") as f:
        f.write(text)
        path = f.name
    try:
        return shared_from_save(lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False), path)
    finally:
        os.remove(path)



SAVE = """
BlackthornesEquipmentDB = {
    ["learnedQuests"] = {
        [90001] = { title = "A New Errand", level = 12, min = 10, giver = "Bob", npc = true, zone = "Elwynn Forest",
            x = 40.5, y = 60, side = "H",
            rewards = { { 1001, 8, 14, false }, { 1002, 8, 14, true } }, at = 5 },
        [90002] = { level = 3 },
    },
    ["characters"] = { ["Player-1-2"] = { name = "Private" } },
}
"""
found = read(SAVE)
expect("a quest is read", 90001 in found and found[90001]["title"] == "A New Errand")
expect("with its rewards", found[90001]["rewards"] == [(1001, 8, 14, False), (1002, 8, 14, True)])
expect("a row without a title is skipped", 90002 not in found)

quests, items = {5}, {1001: ({90001}, set())}
expect("a quest Classic lacks is new", new_to_classic(90001, found[90001], quests, items))
expect("a Classic quest with every reward linked is not",
       not new_to_classic(5, {"title": "x", "rewards": [(1001, 0, 0, False)]}, quests, {1001: ({5}, set())}))
expect("a Classic quest with a new reward is",
       new_to_classic(5, {"title": "x", "rewards": [(1003, 0, 0, False)]}, quests, items))

merged = merge(found[90001], {"title": "A New Errand", "min": 8, "rewards": [(1001, 8, 14, True)]})
expect("a newer reading lowers the level it opens at", merged["min"] == 8)
expect("and adds that a reward is given outright", (1001, 8, 14, True) in merged["rewards"])

expect("the side it was offered to is read", found[90001]["side"] == "H")
expect("a reading from the other side makes it both sides'",
       merge(found[90001], {"title": "x", "side": "A", "rewards": []})["side"] == "AH")
expect("an older reading without a side takes the newer one's",
       merge({"title": "x", "rewards": []}, {"title": "x", "side": "A", "rewards": []})["side"] == "A")

text = render({90001: found[90001]})
expect("the file keeps the side", 'side = "H"' in text)
expect("the file names the quest", "[90001] = { title = \"A New Errand\"" in text)
expect("and leaves out anything private", "Private" not in text and "Player-1-2" not in text)

SHARED = """
BlackthornesEquipmentDB = {
    ["learnedQuests"] = {},
    ["sharedData"] = {
        ["a1b2c3d4e5f6"] = { at = 5, hash = "x", vendors = {},
            quests = { [90007] = { title = "Sent Along", level = 9, rewards = { { 1007, 5, 10, false } } } } },
        ["badbadbadbad"] = "junk",
    },
    ["sharedDataLog"] = { { at = 5, name = "Somebody", vendors = 0, quests = 1 } },
}
"""
shares = read_shared(SHARED)
expect("a sender's quests are read from sharedData", any(90007 in s for s in shares))
expect("junk in sharedData is skipped", len(shares) == 1)
expect("the save's own list is still empty", read(SHARED) == {})

EXTRAS = """
BlackthornesEquipmentDB = {
    ["learnedQuests"] = {
        [90010] = { title = "Bring Bread", level = 6, rewards = {},
            items = { { 4540, 5, true }, { -3, 1, false } }, money = 250, xp = 300 },
    },
}
"""
extra = read(EXTRAS)[90010]
expect("other reward items are read with their counts", extra["items"] == [(4540, 5, True)])
expect("money and XP are read", extra["money"] == 250 and extra["xp"] == 300)
expect("a quest with no gear Classic lacks is new", new_to_classic(90010, extra, quests, items))
expect("a quest before it that Classic lacks is new",
       new_to_classic(665, {"title": "x", "prev": 663, "rewards": []}, {665: None}, {}))
expect("but not when Classic names one",
       not new_to_classic(666, {"title": "x", "prev": 663, "rewards": []}, {666: 665}, {}))
again = merge(extra, {"title": "Bring Bread", "rewards": [], "items": [(4541, 1, False)], "money": 999})
expect("a newer reading adds an item", (4541, 1, False) in again["items"])
expect("money stays as first read", again["money"] == 250)
text = render({90010: extra})
expect("the file keeps the items", "items = { { 4540, 5, true } }" in text)
expect("and the money and XP", "money = 250" in text and "xp = 300" in text)
lua = lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False)
lua.execute("ns = {}")
lua.execute(text.replace("local _, ns = ...", ""))
expect("the file loads", lua.eval("ns.ForeverQuests[90010].items[1][2]") == 5)

seen = {"title": "Seen", "level": 20, "rewards": [(1001, 20, 25, False)]}
fact = {"title": "Fact", "level": 18, "giver": "Ann", "prev": 77,
        "rewards": [(1001, 0, 0, True), (1003, 20, 25, False)]}
both = fill(seen, fact)
expect("what the game showed wins", both["title"] == "Seen" and both["level"] == 20)
expect("a fact fills what nothing else says", both["giver"] == "Ann" and both["prev"] == 77)
expect("a fact adds only rewards not seen", both["rewards"] == [(1001, 20, 25, False), (1003, 20, 25, False)])
text = render({90020: both})
expect("the file writes the quest before", "prev = 77" in text)
lua.execute(text.replace("local _, ns = ...", ""))
expect("and it loads", lua.eval("ns.ForeverQuests[90020].prev") == 77)

# A fact with no title (the game names it) and a class quest's bits
from forever_quests import clean  # noqa: E402
untitled = clean({"title": None, "level": None, "min": 47, "giver": None, "zone": "Azshara",
                  "x": 41.4, "y": 20, "side": None, "prev": None, "classes": None, "races": None,
                  "money": None, "xp": None, "items": None,
                  "rewards": {1: {1: 2070, 2: 0, 3: 0, 4: False}}})
expect("a fact with gear and no title is kept", untitled and "title" not in untitled and untitled["min"] == 47)
bare = clean({"title": None, "level": 5, "min": 5, "giver": None, "zone": None, "x": None, "y": None,
              "side": None, "prev": None, "classes": None, "races": None, "money": None, "xp": None,
              "items": None, "rewards": {}})
expect("one with no title, no gear and no quest before is not", bare is None)
classy = clean({"title": "Paladin Test", "level": 22, "min": 20, "giver": None, "zone": None, "x": None,
                "y": None, "side": "A", "prev": None, "classes": 2, "races": 5, "money": None, "xp": None,
                "items": None, "rewards": {}})
expect("a class quest keeps its class and race bits", classy["classes"] == 2 and classy["races"] == 5)
text = render({90070: untitled, 90080: classy})
expect("the file leaves the title out and writes the bits",
       "[90070] = { min = 47" in text and "classes = 2, races = 5" in text)
lua.execute(text.replace("local _, ns = ...", ""))
expect("and it loads", lua.eval("ns.ForeverQuests[90070].title") is None
       and lua.eval("ns.ForeverQuests[90080].classes") == 2)

# A save keeps the level of the character who first saw a quest as the level
# it opens at; a quest never opens above its own level (deep audit,
# 2026-12-07: a level 20 quest first seen at 49 stayed hidden until 49).
late = clean({"title": "Seen Late", "level": 20, "min": 49, "giver": None, "zone": None, "x": None,
              "y": None, "side": "H", "prev": None, "classes": None, "races": None, "money": None,
              "xp": None, "items": None, "rewards": {1: {1: 2070, 2: 0, 3: 0, 4: False}}})
expect("a quest seen above its level opens at its own level", late["min"] == 20)
early = clean({"title": "Seen Early", "level": 20, "min": 15, "giver": None, "zone": None, "x": None,
               "y": None, "side": "H", "prev": None, "classes": None, "races": None, "money": None,
               "xp": None, "items": None, "rewards": {1: {1: 2070, 2: 0, 3: 0, 4: False}}})
expect("one seen below its level keeps that level", early["min"] == 15)
shipped_text = open(os.path.join(ROOT, "Data", "ForeverQuests.lua"), encoding="utf-8").read()
over = [m for m in re.finditer(r"level = (\d+), min = (\d+)", shipped_text) if int(m.group(2)) > int(m.group(1))]
expect("no shipped quest opens above its own level", not over)

# A dungeon quest checked by hand with no side is open to both sides, whatever
# side the save saw take it (deep audit, 2026-12-07).
from forever_quests import dungeon_sides  # noqa: E402
sides = dungeon_sides()
expect("Extinguishing the Idol, checked with no side, is both sides", sides.get(3525) == "AH")
expect("a dungeon quest checked for one side keeps it", sides.get(1013) == "H")
idol = re.search(r"\[3525\] = \{[^\n]*", shipped_text)
expect("and the shipped quest says both", idol and 'side = "AH"' in idol.group(0))

# A quest the facts' rewards part lists with no side, already shipped as
# open to both, stays open to both when a save sees it: a save only shows the
# side of the character who took it (bug pass, 2026-12-10: a Horde save
# narrowed ten Mount Hyjal quests to Horde, and Alliance lost them).
import contextlib  # noqa: E402
import io  # noqa: E402
import json  # noqa: E402
import forever_quests  # noqa: E402

work = tempfile.mkdtemp()
shipped_path = os.path.join(work, "ForeverQuests.lua")
facts_path = os.path.join(work, "facts.json")
save_path = os.path.join(work, "save.lua")
with open(shipped_path, "w", encoding="utf-8") as f:
    f.write(render({
        97001: {"level": 55, "min": 54, "zone": "Mount Hyjal", "x": 50.0, "y": 50.0,
                "rewards": [(97101, 50, 60, False)]},
        97002: {"title": "Old Reading", "level": 55, "min": 54, "rewards": [(97102, 50, 60, False)]},
        97004: {"title": "Seen By Horde", "level": 55, "min": 54, "side": "H",
                "rewards": [(97104, 50, 60, False)]},
    }))
with open(facts_path, "w", encoding="utf-8") as f:
    json.dump({"rewards": {
        "97001": {"min": 54, "zone": "Mount Hyjal", "x": 50, "y": 50, "rewards": [[97101, 50, 60, False]]},
        "97004": {"min": 54, "rewards": [[97104, 50, 60, False]]},
    }, "quests": {}}, f)
with open(save_path, "w", encoding="utf-8") as f:
    f.write("""BlackthornesEquipmentDB = { ["learnedQuests"] = {
    [97001] = { title = "Open Camp", level = 55, min = 54, side = "H", rewards = { { 97101, 50, 60, false } } },
    [97002] = { title = "Old Reading", level = 55, min = 54, side = "H", rewards = { { 97102, 50, 60, false } } },
    [97003] = { title = "Brand New", level = 55, min = 54, side = "H", rewards = { { 97103, 50, 60, false } } },
} }""")
old_paths = (forever_quests.OUTPUT, forever_quests.FACTS)
forever_quests.OUTPUT, forever_quests.FACTS = shipped_path, facts_path
out = io.StringIO()
try:
    with contextlib.redirect_stdout(out):
        forever_quests.main(["--stdout", save_path])
finally:
    forever_quests.OUTPUT, forever_quests.FACTS = old_paths


def row(quest_id):
    m = re.search(r"\[%d\] = \{[^\n]*" % quest_id, out.getvalue())
    return m.group(0) if m else ""


expect("a checked quest shipped open to both stays both after a Horde save",
       row(97001) and "side =" not in row(97001))
expect("and still takes the save's title", 'title = "Open Camp"' in row(97001))
expect("an older reading the facts don't list still takes the save's side", 'side = "H"' in row(97002))
expect("a quest new to the file takes the side that saw it", 'side = "H"' in row(97003))
expect("a checked quest already shipped for one side keeps it", 'side = "H"' in row(97004))
tools_row = re.search(r"\[92533\] = \{[^\n]*", open(os.path.join(ROOT, "Data", "ForeverQuests.lua"),
                                                     encoding="utf-8").read())
expect("and the shipped Twisted Tools is open to both", tools_row and "side =" not in tools_row.group(0))

own_path = os.path.join(tempfile.mkdtemp(), "own.lua")
with open(own_path, "w", encoding="utf-8") as f:
    f.write('BlackthornesEquipmentDB = { characterGear = { ["Player-1-1"] = { name = "Testchar" } }, learnedQuests = { '
            '[97011] = { title = "From a Bag", giver = "Testchar", zone = "Durotar", x = 5, y = 6, rewards = {} }, '
            '[97012] = { title = "From an NPC", giver = "Orokk", npc = true, zone = "Orgrimmar", x = 7, y = 8, rewards = {} }, '
            '[97013] = { title = "From a Group", giver = "Groupmate", zone = "Durotar", x = 5, y = 6, rewards = {} }, '
            '[97014] = { title = "From a Known NPC", giver = "Executor Arren", zone = "Durotar", x = 5, y = 6, rewards = {} } }, '
            'sharedData = { ["a1b2c3d4e5f6"] = { quests = { '
            '[97015] = { title = "Sent From a Bag", giver = "Sendername", zone = "Durotar", x = 5, y = 6, rewards = {} }, '
            '[97016] = { title = "Sent From an NPC", giver = "Vela", npc = true, zone = "Durotar", x = 5, y = 6, rewards = {} } } } } }')
out = io.StringIO()
with contextlib.redirect_stdout(out):
    forever_quests.main(["--stdout", "--shared", own_path])
expect("a quest the player's own character \"gave\" ships without the name or spot",
       "From a Bag" in row(97011) and "Testchar" not in out.getvalue() and "zone" not in row(97011))
expect("a name nothing vouches for ships without it or its spot",
       "From a Group" in row(97013) and "Groupmate" not in out.getvalue() and "zone" not in row(97013))
expect("a giver the game's data names stays", 'giver = "Executor Arren", zone = "Durotar"' in row(97014))
expect("a sender's own name never ships",
       "Sent From a Bag" in row(97015) and "Sendername" not in out.getvalue() and "zone" not in row(97015))
expect("an NPC a sender met does", 'giver = "Vela", zone = "Durotar"' in row(97016))
expect("the file says nothing of the check", "npc =" not in out.getvalue())
expect("an NPC's name and spot stay", 'giver = "Orokk", zone = "Orgrimmar"' in row(97012))

print(f"{checks - failures}/{checks} checks passed")
sys.exit(1 if failures else 0)
