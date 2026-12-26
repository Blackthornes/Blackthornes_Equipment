"""Writes Data/Bags.lua: the bags that hold anything, how many slots each
has, and which of them players make.

Run from the repository root:

    python tools/make_bags.py <tables folder> [--build 1.60.1.71619]
        [--tradeskills <Tradeskills' Data folder>] [--stdout]

The tables folder holds the Forever client's game tables as CSV, one file
per table. Read: Item and ItemSparse. The tables are never copied into the
repository. The recipes are Tradeskills' (its Data/RecipeBook.lua,
Data/ForeverRecipes.lua and Data/LearnSpots.lua, read from the sister
repository beside this one unless --tradeskills names the folder).

What goes in:
  * every bag for anything (item class 1, subclass 0, no bag family), with
    its slots, its item level and its name. Quivers, ammo pouches, soul bags
    and bags for one trade have no row, so nothing compares them. Leftovers
    and test bags are left out.
  * every recipe that makes one of them, in the shape Data/Crafts.lua keeps
    gear in, so Logic/Crafting.lua reads both. They stay out of Crafts.ITEMS:
    the gear scans walk that table.
  * a bag one creature drops often (DROPS below). Bags that drop all over
    the world are only worth a trip to the auction house.

Rerun it whenever the client tables are pulled again.

Options:
    --build        the client build, written in the file's header
    --tradeskills  Tradeskills' Data folder
    --stdout       print the file instead of writing it
"""

import csv
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTPUT = os.path.join(ROOT, "Data", "Bags.lua")
CRAFTS = os.path.join(ROOT, "Data", "Crafts.lua")
SISTER = os.path.join(os.path.dirname(ROOT), "Blackthornes_Tradeskills", "Data")

BAG_CLASS, ANY_BAG = 1, 0
# ItemSparse Flags_0: the game's own mark for an item it no longer uses.
UNUSED = 16
JUNK = re.compile(r"\bTest\b|Deprecated|\(old\)|A Very Large Bag|A Reasonably Large Bag", re.I)

# A real client has tens of thousands of items; fewer means a bad export.
FEWEST_ITEMS = 10000

# Bags one creature drops at least one time in ten, from Farmer's shipped
# drop rates: item ID to { creature, dungeon, percent }. Look again when
# Farmer's drop data is refreshed.
DROPS = {1470: ("Gelihast", "48", 11)}


def num(value, default=0):
    try:
        return int(value)
    except (TypeError, ValueError):
        return default


def rows(folder, name):
    with open(os.path.join(folder, name + ".csv"), newline="", encoding="utf-8") as f:
        yield from csv.DictReader(f)


def read_bags(folder):
    """{ item ID: (slots, item level, name, unique) } and how many items there are."""
    kinds = {num(r["ID"]): (num(r["ClassID"]), num(r["SubclassID"])) for r in rows(folder, "Item")}
    bags, seen = {}, 0
    for r in rows(folder, "ItemSparse"):
        seen += 1
        item, slots = num(r["ID"]), num(r["ContainerSlots"])
        if slots <= 0 or kinds.get(item) != (BAG_CLASS, ANY_BAG) or num(r["BagFamily"]) != 0:
            continue
        if num(r["Flags_0"]) & UNUSED or JUNK.search(r["Display_lang"]):
            continue
        bags[item] = (slots, num(r["ItemLevel"]), r["Display_lang"], num(r["MaxCount"]) == 1,
                      num(r["Bonding"]) == 1)
    return bags, seen


def text_of(*parts):
    path = os.path.join(*parts)
    if not os.path.exists(path):
        raise SystemExit("Missing " + path)
    with open(path, encoding="utf-8") as f:
        return f.read()


def numbers(text):
    return [int(n) for n in re.findall(r"\d+", text or "")]


def read_recipes(folder, bags):
    """{ bag: { line, skill, spell, m, cost, items } } from Tradeskills' data."""
    book = text_of(folder, "RecipeBook.lua")
    forever = text_of(folder, "ForeverRecipes.lua")
    spots = text_of(folder, "LearnSpots.lua")
    made = re.compile(r"^    \[(\d+)\] = \{ (\d+), (\d+), (\d+), \d+, \d+, \{([^}]*)\}, \"(?:[^\"\\]|\\.)*\"(.*)\},",
                      re.M)
    recipes = {}
    for source in (book, forever):
        for m in made.finditer(source):
            spell, line, skill, item = (int(m.group(i)) for i in range(1, 5))
            if item not in bags:
                continue
            cost = re.search(r"\bt = (\d+)", m.group(6))
            recipes[spell] = {
                "item": item, "line": line, "classic": skill, "skill": skill, "m": numbers(m.group(5)),
                "cost": int(cost.group(1)) if cost else None, "items": [],
            }
    for spell, recipe in recipes.items():
        # Forever's own materials and skill, where they differ.
        changed = re.search(r"^    \[%d\] = \{ \d+, \{([^}]*)\} \}," % spell, forever, re.M)
        if changed:
            recipe["m"] = numbers(changed.group(1))
        skill = re.search(r"^    \[%d\] = \{ (\d+), \d+, \d+ \}," % spell, spots, re.M)
        if skill:
            recipe["skill"] = int(skill.group(1))
        for source in (book, forever):
            for m in re.finditer(r"^    \[(\d+)\] = \{ %d, (\d+)(.*?)\},?(?: --.*)?$" % spell, source, re.M):
                recipe["items"].append((int(m.group(1)), int(m.group(2)), m.group(3)))
    return recipes


def read_crafts():
    """The NPCs by name, the materials and each profession's trainer sets
    by skill, from Data/Crafts.lua."""
    text = text_of(CRAFTS)
    npcs = {}
    start = text.index("Crafts.NPCS = {")
    for m in re.finditer(r"\[(\d+)\] = \{ \"((?:[^\"\\]|\\.)*)\",", text[start:text.index("\n}", start)]):
        npcs[m.group(2)] = int(m.group(1))
    start = text.index("Crafts.MATERIALS = {")
    materials = {int(n) for n in re.findall(r"^    \[(\d+)\] =", text[start:text.index("\n}", start)], re.M)}
    sets = {}
    for m in re.finditer(r"= \{ (\d+), (\d+), [^\n]*\bt = \{ \d+, (\d+) \}", text):
        sets.setdefault(int(m.group(1)), []).append((int(m.group(2)), int(m.group(3))))
    start = text.index("Crafts.TRAINERS = {")
    teachers = {int(m.group(1)): len(numbers(m.group(2)))
                for m in re.finditer(r"\[(\d+)\] = \{([^}]*)\}", text[start:text.index("\n}", start)])}
    return npcs, materials, sets, teachers


def trainer_set(sets, teachers, line, skill):
    """The trainers who teach gear at this skill: the set of the nearest
    recipe at or below it. Where two share that skill, the one with more
    trainers: the other is a few who teach one special line."""
    known = [(s, group) for s, group in sets.get(line, []) if s <= skill]
    if not known:
        known = sets.get(line, [])
        if not known:
            return None
        return min(known)[1]
    top = max(s for s, _ in known)
    near = {group for s, group in known if s == top}
    return max(sorted(near), key=lambda group: teachers.get(group, 0))


def lua_string(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def lua_list(values):
    return "{ " + ", ".join(str(v) for v in values) + " }"


def build(folder, tradeskills):
    bags, seen = read_bags(folder)
    names = {num(r["ID"]): r["Display_lang"] for r in rows(folder, "ItemSparse")}
    recipes = read_recipes(tradeskills, bags)
    npcs, materials, sets, teachers = read_crafts()
    crafts, recipe_items, more = {}, {}, {}
    for spell in sorted(recipes):
        r = recipes[spell]
        if any(r["m"][i] not in names for i in range(0, len(r["m"]), 2)):
            continue
        slots, level, name, unique, bop = bags[r["item"]]
        # A bag the game gives no level of its own goes by its recipe's skill.
        if level <= 1:
            level = max(1, r["skill"] // 5)
            bags[r["item"]] = (slots, level, name, unique, bop)
        row = ["%d, %d, %d, 0, %d, 0, 0, %d" % (r["line"], r["skill"], spell, level, 1 if bop else 0),
               "m = " + lua_list(r["m"])]
        if r["cost"] is not None:
            group = trainer_set(sets, teachers, r["line"], r["classic"])
            if group:
                row.append("t = " + lua_list([r["cost"], group]))
        taught = []
        for item, price, rest in r["items"]:
            if item not in names:
                continue
            taught.append(item)
            sellers = []
            sold = re.search(r"\bv = \{([^}]*)\}", rest)
            if sold:
                who = re.findall(r"\"((?:[^\"\\]|\\.)*)\"", sold.group(1))
                sellers = [npcs[n] for n in who[0::3] if n in npcs]
            parts = [lua_string(names[item]), str(r["skill"]), str(price if sellers else 0)]
            if sellers:
                # Patterns are sold one at a time, so each is limited stock.
                parts.append("v = " + lua_list(x for npc in sellers for x in (npc, 1)))
            drops = re.search(r"\bd = (\d+)", rest)
            if drops:
                parts.append("d = " + drops.group(1))
                few = re.search(r"\bn = \{([^}]*)\}", rest)
                if few:
                    parts.append("n = {" + few.group(1) + "}")
            recipe_items[item] = "{ " + ", ".join(parts) + " }"
        if taught:
            row.append("r = " + lua_list(taught))
        crafts[r["item"]] = "{ " + ", ".join(row) + " }"
        for i in range(0, len(r["m"]), 2):
            if r["m"][i] not in materials:
                more[r["m"][i]] = names[r["m"][i]]
    return bags, crafts, recipe_items, more, seen


def write(bags, crafts, recipe_items, more, build_name):
    out = [
        "-- Blackthornes Equipment -- Data/Bags.lua",
        "-- The bags that hold anything: how many slots each has, which of them",
        "-- players make and which one creature drops often.",
        "--",
        "-- Generated by tools/make_bags.py from the Forever client's game tables"
        + (" (build %s)" % build_name if build_name else ""),
        "-- and Tradeskills' recipes, never typed by hand.",
        "",
        "local _, ns = ...",
        "",
        "local BagData = {}",
        "ns.BagData = BagData",
        "",
        "-- [item ID] = { slots, item level, name }; u = 1 when only one can be",
        "-- carried; b = 1 when it binds on pickup. A bag with no row is a quiver,",
        "-- an ammo pouch or a bag for one trade.",
        "BagData.ITEMS = {",
    ]
    for item in sorted(bags):
        slots, level, name, unique, bop = bags[item]
        out.append("    [%d] = { %d, %d, %s%s%s }," % (
            item, slots, level, lua_string(name), ", u = 1" if unique else "", ", b = 1" if bop else ""))
    out += ["}", "",
            "-- [item ID] = how players make it, a row as in Data/Crafts.lua:",
            "-- { profession, skill, recipe, level, item level, classes, races, binds;",
            "--   m = materials, t = { cost, trainers }, r = { recipe item } }",
            "BagData.CRAFTS = {"]
    out += ["    [%d] = %s," % (item, crafts[item]) for item in sorted(crafts)]
    out += ["}", "",
            "-- The recipe items those name, as in Data/Crafts.lua.",
            "BagData.RECIPES = {"]
    out += ["    [%d] = %s," % (item, recipe_items[item]) for item in sorted(recipe_items)]
    out += ["}", "",
            "-- [item ID] = name, for the materials Data/Crafts.lua has none for.",
            "BagData.MATERIALS = {"]
    out += ["    [%d] = %s," % (item, lua_string(more[item])) for item in sorted(more)]
    out += ["}", "",
            "-- [item ID] = { creature, dungeon, percent }.",
            "BagData.DROPS = {"]
    out += ["    [%d] = { %s, %s, %d }," % (item, lua_string(d[0]), lua_string(d[1]), d[2])
            for item, d in sorted(DROPS.items()) if item in bags]
    out += ["}", ""]
    return "\n".join(out)


def main(argv):
    args = list(argv)
    folder, build_name, tradeskills, to_stdout = None, None, SISTER, False
    while args:
        a = args.pop(0)
        if a == "--build":
            build_name = args.pop(0)
        elif a == "--tradeskills":
            tradeskills = args.pop(0)
        elif a == "--stdout":
            to_stdout = True
        elif folder is None:
            folder = a
        else:
            raise SystemExit(__doc__)
    if not folder:
        raise SystemExit(__doc__)
    bags, crafts, recipe_items, more, seen = build(folder, tradeskills)
    if seen < FEWEST_ITEMS:
        raise SystemExit("ItemSparse has only %d rows; is the export whole?" % seen)
    text = write(bags, crafts, recipe_items, more, build_name)
    if to_stdout:
        sys.stdout.write(text)
        return
    with open(OUTPUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("%d bags, %d made by players" % (len(bags), len(crafts)))


if __name__ == "__main__":
    main(sys.argv[1:])
