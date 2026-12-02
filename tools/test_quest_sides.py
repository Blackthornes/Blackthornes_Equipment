"""Tests for tools/quest_sides.py. Run: python tools/test_quest_sides.py"""

import json
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import quest_sides as tool  # noqa: E402

checks = 0
failures = 0


def expect(label, ok):
    global checks, failures
    checks += 1
    if not ok:
        failures += 1
        print("FAIL: " + label)


expect("Alliance race bits", tool.races_side(77) == "A")
expect("Horde race bits", tool.races_side(2) == "H")
expect("no race bits is silent", tool.races_side(0) == "")
expect("both sides' races", tool.races_side(1 + 2) == "AH")

shipped = {1: "", 2: "A", 3: "", 4: "", 5: "", 6: ""}
seen = {4: "H", 5: "AH", 6: "A"}
facts = {1: "A", 2: "H", 3: "H", 4: "A", 5: "H", 6: "A"}
found = tool.build(shipped, seen, facts)
expect("a silent quest takes the facts' side", found.get(1) == "A" and found.get(3) == "H")
expect("a side the data gives is kept", 2 not in found)
expect("a side seen in game that disagrees wins", 4 not in found and 5 not in found)
expect("a side seen in game that agrees is written", found.get(6) == "A")

path = os.path.join(tempfile.mkdtemp(), "quest.json")
with open(path, "w", encoding="utf-8") as f:
    json.dump([{"id": 7, "r": 1}, {"id": 8, "r": 2}, {"id": 9}, {"id": "x", "r": 1}], f)
expect("facts read 1 as Horde and 2 as Alliance", tool.read_facts(path) == {7: "H", 8: "A"})

text = tool.render({8: "A", 7: "H"})
expect("the file sets ns.QUEST_SIDES in order", "ns.QUEST_SIDES = {" in text
       and text.index("[7]") < text.index("[8]"))

shipped, seen = tool.shipped_sides()
expect("the shipped data is read", len(shipped) > 1000 and shipped.get(166) == "A")
expect("Victory for the Alliance is silent in the data", shipped.get(7495) == "")

print("%d checks, %d failures" % (checks, failures))
sys.exit(1 if failures else 0)
