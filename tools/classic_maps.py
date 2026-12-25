"""Moves Classic's map spots onto Forever's own maps.

Classic's spots (vendors, trainers, quest givers, mobs and objects in
Data/Sources.lua, Data/Crafts.lua, Data/DungeonQuests.lua,
Data/QuestStarts.lua and Data/QuestEnds.lua) are numbers on a zone's map.
Most of Forever's zone maps cover the same ground as Classic's, so the
numbers point at the same place. Mulgore's does not: Forever's map reaches
further on every side, so a Classic spot read on it lands north and west of
where the NPC stands. Thunder Bluff's vendors and trainers are kept on
Mulgore's map in that data, so they landed just north of the city.
Tradeskills found it first (2026-11-17); its tools/classic_maps.py holds
the same bounds.

The bounds below are where each map starts and ends in the world, as
{ left, right, top, bottom } in world Y (east to west) and world X (north to
south). Forever's come from its client's UiMapAssignment table. Classic's
are the ones its numbers were measured on. Every other zone already
matched, Thunder Bluff's own map too, so only Mulgore is listed.

make_sources.py's place() and make_quest_starts.py's spot() call
forever_spot() on every Classic spot, so the files they write (and
make_crafts.py, make_dungeon_quests.py and make_quest_ends.py, which use
them) are on Forever's map. Each says so in its header (MARK).
"""

# zone: (Classic's bounds, Forever's bounds)
MOVED = {
    "Mulgore": (
        (2047.917, -3089.583, -272.917, -3697.917),
        (2479.167, -3675.0, 266.666, -3835.416),
    ),
}
# The Classic data's zone IDs for the zones above.
ZONE_IDS = {215: "Mulgore"}

MARK = "-- Mulgore's spots are on Forever's Mulgore map (tools/classic_maps.py)."


def forever_spot(zone, x, y):
    """(x, y) on Forever's map of the zone (a name, or a Classic zone ID),
    from Classic's x, y on it."""
    zone = ZONE_IDS.get(zone, zone)
    if zone not in MOVED:
        return x, y
    (cl, cr, ct, cb), (fl, fr, ft, fb) = MOVED[zone]
    world_y = cl - x / 100 * (cl - cr)
    world_x = ct - y / 100 * (ct - cb)
    return (fl - world_y) / (fl - fr) * 100, (ft - world_x) / (ft - fb) * 100
