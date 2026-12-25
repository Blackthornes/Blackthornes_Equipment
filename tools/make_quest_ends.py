"""Writes Data/QuestEnds.lua: where a quest is done and where it is handed in.

Run from the repository root, after tools/make_sources.py, with the spawn database
checked out somewhere and a Farmer checkout beside this one:

    python tools/make_quest_ends.py <spawn database> [path to Blackthornes_Farmer]

Data/Sources.lua says who starts each quest. Once the quest is in the log,
that is the wrong place to send the player: The Ravaged Caravan is taken
from Morin Cloudstalker but done, and handed in, at a supply crate across
Mulgore. For every quest in Sources.QUESTS this writes who or what takes it
back (an NPC or an object, with one real spawn spot) and one place to work
on it: the first objective that has a spot, whether a mob to kill, an
object to use, or an item to collect (then the mob, object or vendor it
comes from, the dungeon for a dungeon boss). A quest with more than one
objective also lists a place for each of the others, so the steps can
move on once the log shows one done (Warsong Supplies wants four items
from four places).

For items, what Farmer saw dropping on WoW: Forever comes first (its
Data/Data_Harvested.lua names mob, zone and spot, never the player), then
the spawn database's Classic data. A spot is always one that a source gives; none is
made up, and a quest with nothing known is left out.

Options:
    --stdout   print the file instead of writing it
"""

import os
import sys
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sources import load_spawn_db, lua_string, num  # noqa: E402
from forever_drops import load_sources  # noqa: E402
from make_quest_starts import load_forever, spot  # noqa: E402
from lupa import lua51  # noqa: E402
from classic_maps import MARK  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTPUT = os.path.join(ROOT, "Data", "QuestEnds.lua")

# What the shipped file ends with: the reader of its own rows.
READER = r"""

--- The value that starts at `at` in a row, and where the text goes on.
local function Value(text, at)
    local first = text:sub(at, at)
    if first == '"' then
        local from = at + 1
        local to = from
        while true do
            local mark = text:sub(to, to)
            if mark == '"' or mark == "" then break end
            to = to + (mark == "\\" and 2 or 1)
        end
        return (text:sub(from, to - 1):gsub("\\(.)", "%1")), to + 1
    end
    if first ~= "{" then
        local number, after = text:match("^(-?[%d%.]+)()", at)
        return tonumber(number), after
    end
    local made, count = {}, 0
    at = text:match("^{%s*()", at)
    while at and text:sub(at, at) ~= "}" do
        local name, from = text:match("^(%a+) = ()", at)
        local value, after = Value(text, from or at)
        if value == nil then return nil end
        if name then
            made[name] = value
        else
            count = count + 1
            made[count] = value
        end
        at = text:match("^,?%s*()", after)
    end
    return made, at and at + 1
end

-- Quests asked about that have no row, so the text is not searched again.
local none = {}

Sources.ENDS = setmetatable({}, { __index = function(ends, questID)
    if type(questID) ~= "number" or none[questID] then return nil end
    local _, before = ROWS:find("\n[" .. questID .. "] = ", 1, true)
    if not before and ROWS:find("[" .. questID .. "] = ", 1, true) == 1 then
        before = #("[" .. questID .. "] = ")
    end
    local row = before and Value(ROWS, before + 1) or nil
    if row then ends[questID] = row else none[questID] = true end
    return row
end })
"""

# At most this many objective places a quest: no Classic quest asks for more.
MOST_GOALS = 6


def ids(table):
    """A spawn database list of IDs as a Python list, in its order."""
    if table is None:
        return []
    return [table[k] for k in sorted(table)]


def main(argv):
    args = [a for a in argv if not a.startswith("--")]
    if not args:
        raise SystemExit(__doc__)
    spawn = load_spawn_db(Path(args[0]))
    farmer = args[1] if len(args) > 1 else os.path.join(os.path.dirname(ROOT), "Blackthornes_Farmer")

    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    sources = load_sources(lua)
    forever = load_forever(lua, farmer)

    sp_quests = spawn["quests"]["data"]
    sp_items = spawn["items"]["data"]
    units, objects = spawn["units"]["data"], spawn["objects"]["data"]
    unit_names, object_names = spawn["units"]["enUS"], spawn["objects"]["enUS"]
    item_names, zone_names = spawn["items"]["enUS"], spawn["zones"]["enUS"]

    # Where a mob stands in two zones, the one the quest is given in wins:
    # Supervisor Fizsprocket has a stray spawn in The Barrens beside his
    # mine in Mulgore.
    home = [None]

    def unit_place(uid, kind="mob"):
        """(kind, name, zone, x, y) for an NPC, or a boss's dungeon."""
        who = unit_names[uid]
        if not who:
            return None
        boss = sources.BOSSES[uid]
        if boss and sources.DUNGEONS[boss[2]]:
            return ("boss", who, sources.DUNGEONS[boss[2]][1], 0, 0)
        where = spot(units[uid], home[0])
        if not (where and zone_names[where[0]]):
            return None
        return (kind, who, zone_names[where[0]], where[1], where[2])

    def object_place(oid):
        what, where = object_names[oid], spot(objects[oid], home[0])
        if not (what and where and zone_names[where[0]]):
            return None
        return ("object", what, zone_names[where[0]], where[1], where[2])

    def item_place(iid):
        """Where to get an item: in the quest's own zone first (Tough Wolf
        Meat for a Dun Morogh quest is not fetched from Elwynn's wolves),
        Forever's best drop before Classic's, then anywhere the same way."""
        name = item_names[iid]
        if not name:
            return None
        rows = sorted(forever.get(name, []), key=lambda r: -(r[6] or 0))
        ours = [("mob", r[0], r[1], r[2], r[3]) for r in rows]
        found = []
        entry = sp_items[iid]
        if entry:
            for key, kind in (("U", "mob"), ("O", "object")):
                table = entry[key]
                for k in (table or {}):
                    place = unit_place(k) if kind == "mob" else object_place(k)
                    if place:
                        found.append((float(table[k] or 0), place))
            for uid in ([k for k in entry["V"]] if entry["V"] else []):
                place = unit_place(uid, "vendor")
                if place:
                    found.append((100.0, place))
        classic = [f[1] for f in sorted(found, key=lambda f: (-f[0], f[1][1]))]
        here = zone_names[home[0]] if home[0] else None
        for place in [p for p in ours if p[2] == here] + [p for p in classic if p[2] == here] + ours + classic:
            return place
        return None

    ends = {}
    for qid in sources.QUESTS:
        pq = sp_quests[qid]
        if not pq:
            continue
        home[0] = sources.QUESTS[qid][7] or None
        done = None
        end = pq["end"]
        if end:
            for uid in ids(end["U"]):
                done = unit_place(uid, "npc")
                if done:
                    break
            if not done:
                for oid in ids(end["O"]):
                    done = object_place(oid)
                    if done:
                        break
        # Every objective's place, in the spawn database's order (mobs, objects, then
        # items), the first being the one a quest with one objective shows.
        goals = []
        obj = pq["obj"]
        if obj:
            for uid in ids(obj["U"]):
                place = unit_place(uid)
                if place:
                    goals.append((place, None))
            for oid in ids(obj["O"]):
                place = object_place(oid)
                if place:
                    goals.append((place, None))
            for iid in ids(obj["I"]):
                place = item_place(iid)
                if place:
                    goals.append((place, item_names[iid]))
        seen, unique = set(), []
        for goal in goals:
            key = goal[1] or goal[0][1]
            if key not in seen:
                seen.add(key)
                unique.append(goal)
        goals = unique[:MOST_GOALS]
        if done or goals:
            ends[qid] = (done, goals)

    def row(place):
        kind, name, zone, x, y = place
        return f"\"{kind}\", {lua_string(name)}, {lua_string(zone)}, {num(x)}, {num(y)}"

    out = []
    w = out.append
    w("-- Blackthornes Equipment -- Data/QuestEnds.lua")
    w("-- Where a quest in Sources.QUESTS is done and where it is handed in, so")
    w("-- a quest already in the log sends the player there, not to its giver.")
    w("--")
    w("-- Generated by tools/make_quest_ends.py, never typed by hand: the spawn database's")
    w("-- Classic data, with what Farmer saw dropping on WoW: Forever first for")
    w("-- items. Every spot is one a source gives (a real spawn), never a made-up one.")
    w("")
    w(MARK)
    w("")
    w("local _, ns = ...")
    w("")
    w("local Sources = ns.Sources")
    w("")
    w("-- [quest] = { who or what takes it back: kind (\"npc\" or \"object\"), name,")
    w("-- zone, x, y; o = where to work on it: kind (\"mob\", \"object\", \"vendor\"")
    w("-- or \"boss\", whose zone is its dungeon with x and y 0), name, zone, x, y,")
    w("-- and the item to collect there, if that is the objective; m = the same")
    w("-- for each other objective, when the quest has more than one }.")
    w("-- Either part can be missing when the data does not say.")
    w("--")
    w("-- Kept as text: a quest's row is made into a table when it is first asked")
    w("-- for, since a session needs only a few of them.")
    w("local ROWS = [==[")
    for qid in sorted(ends):
        done, goals = ends[qid]
        parts = [row(done)] if done else []

        def goal_row(goal):
            place, item = goal
            extra = f", {lua_string(item)}" if item else ""
            return f"{{ {row(place)}{extra} }}"
        if goals:
            parts.append(f"o = {goal_row(goals[0])}")
        if len(goals) > 1:
            parts.append("m = { " + ", ".join(goal_row(g) for g in goals[1:]) + " }")
        w(f"[{qid}] = {{ " + ", ".join(parts) + " },")
    w("]==]")
    out.extend(READER.strip("\n").split("\n"))
    text = "\n".join(out) + "\n"
    if "--stdout" in argv:
        sys.stdout.write(text)
        return
    with open(OUTPUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print(f"wrote {OUTPUT}: {len(ends)} quests, "
          f"{sum(1 for e in ends.values() if e[0])} with a hand-in, "
          f"{sum(1 for e in ends.values() if e[1])} with a place to work on it, "
          f"{sum(1 for e in ends.values() if len(e[1]) > 1)} with more than one")


if __name__ == "__main__":
    main(sys.argv[1:])
