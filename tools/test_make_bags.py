"""Tests for tools/make_bags.py. Run: python tools/test_make_bags.py"""

import os
import shutil
import sys
import tempfile

from make_bags import build, trainer_set, write  # noqa: E402

checks = 0
failures = 0


def expect(label, ok):
    global checks, failures
    checks += 1
    if not ok:
        failures += 1
        print("FAIL: " + label)


def put(folder, name, text):
    with open(os.path.join(folder, name), "w", encoding="utf-8") as f:
        f.write(text)


folder = tempfile.mkdtemp()
try:
    put(folder, "Item.csv", """ID,ClassID,SubclassID
10051,1,0
9587,1,0
2101,11,2
22246,1,3
23162,1,0
500,1,0
""")
    put(folder, "ItemSparse.csv", """ID,ContainerSlots,BagFamily,Flags_0,Display_lang,ItemLevel,MaxCount,Bonding
10051,14,0,0,"Red Mageweave Bag",1,0,0
9587,14,0,0,"Thawpelt Sack",44,1,1
2101,6,1,0,"Light Quiver",1,0,0
22246,16,64,0,"Enchanted Mageweave Pouch",45,0,0
23162,36,0,0,"Foror's Crate of Endless Resist Gear Test",1,0,0
500,8,0,16,"An Unused Bag",1,0,0
4339,0,0,0,"Bolt of Mageweave",45,0,0
99999,0,0,0,"A Thread of Ours",1,0,0
888,0,0,0,"Pattern: Red Mageweave Bag",47,0,0
""")
    put(folder, "RecipeBook.lua", """
    [12079] = { 197, 235, 10051, 1, 1, { 4339, 4, 99999, 2 }, "Red Mageweave Bag", t = 5850 },
    [12080] = { 197, 100, 4339, 1, 1, { 1, 4 }, "Bolt of Mageweave" },
    [888] = { 12079, 5000, d = 120 },
""")
    put(folder, "ForeverRecipes.lua", """
    [12079] = { 197, { 4339, 5, 99999, 2 } }, -- Red Mageweave Bag
""")
    put(folder, "LearnSpots.lua", """
    [12079] = { 195, 210, 240 },
""")
    bags, crafts, recipes, more, seen = build(folder, folder)
    text = write(bags, crafts, recipes, more, "1.2.3")
finally:
    shutil.rmtree(folder)

expect("ordinary bags are kept", 10051 in bags and 9587 in bags)
expect("quivers and bags for one trade are not", 2101 not in bags and 22246 not in bags)
expect("nor test bags or ones the game no longer uses", 23162 not in bags and 500 not in bags)
expect("a bag with no level of its own goes by its recipe's skill", bags[10051][:2] == (14, 39))
expect("a bag with a level keeps it", bags[9587][:2] == (14, 44))
expect("one of a kind and bound are marked", '[9587] = { 14, 44, "Thawpelt Sack", u = 1, b = 1 }' in text)
expect("only bags are crafts", list(crafts) == [10051])
expect("Forever's materials and skill win", crafts[10051].startswith("{ 197, 195, 12079,")
       and "m = { 4339, 5, 99999, 2 }" in crafts[10051])
expect("the recipe item is named", "888" in str(crafts[10051]) and recipes[888].startswith('{ "Pattern: Red Mageweave Bag", 195, 0'))
expect("a material no gear uses gets its name", more.get(99999) == "A Thread of Ours")
expect("every item row is counted", seen == 9)
expect("the build is in the header", "(build 1.2.3)" in text)
expect("the nearest trainers below teach it", trainer_set({197: [(100, 1), (200, 2), (200, 3)]}, {2: 4, 3: 9}, 197, 235) == 3)
expect("the lowest teach what is below them all", trainer_set({197: [(100, 1)]}, {}, 197, 20) == 1)
expect("no trainers, no set", trainer_set({}, {}, 197, 20) is None)

print("%d checks, %d failure(s)" % (checks, failures))
sys.exit(1 if failures else 0)
