"""The plan of Brutal Defusal: where you can walk, what you can hide behind, and how long
each way takes. brutal_bomb.py builds the map from it.

  python3 art/maps/brutal_bomb_plan.py [picture.png]   measures the ways

Attackers start in the south (+Z). In the west the long way past the loading docks leads
to A, an open plaza. In the east the stair court and its terrace lead to B, a closed pump
hall. In the middle stands the drum: behind it the underpass leads to the crossing and up
to A, and the pipe alley to B. Each site has three ways in.
"""
import sys

from bomb_plan import EAST, NORTH, SOUTH, WEST, BombPlan, inside

# name: x0, x1, z0, z1, floor, and if it slopes, the height at the other end and
# towards which side it changes.
FLOORS = {
    # Attackers
    "forecourt": (-9, 11, 39, 50, 0.0),
    "west gate": (-15, -9, 44, 48, 0.0),
    "east gate": (11, 17, 39, 43, 0.0),
    # The docks, in the west
    "depot": (-29, -15, 31, 48, 0.0),
    "depot portal": (-28, -22, 28, 31, 0.0),
    "docks": (-29, -20, 8, 28, 0.0),
    "bend": (-29, -13, 0, 8, 0.0),
    "A ramp": (-19, -14, -6, 0, 0.0, 1.5, NORTH),
    "ramp head": (-19, -14, -11, -6, 1.5),
    # The stair court and the terrace, in the east
    "stair court": (17, 29, 30, 48, 0.0),
    "great stairs": (19, 26, 22, 30, 0.0, 3.0, NORTH),
    "terrace": (17, 29, 8, 22, 3.0),
    "terrace stairs": (23, 28, 0, 8, 3.0, 0.0, NORTH),
    "lobby": (19, 29, -5, 0, 0.0),
    "south door": (21, 25, -7, -5, 0.0),
    # The middle
    "passage": (-2, 3, 33, 39, 0.0),
    "mid street": (-6, 7, 22, 33, 0.0),
    "drum court": (-9, 9, -2, 22, 0.0),
    "underpass": (-2.5, 2.5, -14, -2, 0.0),
    "crossing": (-6, 8, -27, -14, 0.0),
    "plaza steps": (-10, -6, -23, -18, 0.0, 1.5, WEST),
    "pipe alley": (5, 8.5, -11, -2, 0.0),
    "alley door": (8.5, 11, -11, -8, 0.0),
    # The sites
    "site A": (-29, -10, -32, -11, 1.5),
    "site B": (11, 29, -27, -7, 0.0),
    # Defenders
    "defenders": (-10, 10, -50, -40, 1.5),
    "A street": (-20, -10, -48, -43, 1.5),
    "A gate": (-20, -15, -43, -32, 1.5),
    "centre door": (-1.5, 2.5, -40, -37, 1.5),
    "centre landing": (-6, 2.5, -37, -33, 1.5),
    "centre stairs": (-6, -2, -33, -27, 1.5, 0.0, SOUTH),
    "B ramp": (10, 14, -48, -43, 1.5, 0.0, EAST),
    "pump yard": (14, 27, -48, -31, 0.0),
    "north doors": (14, 18, -31, -27, 0.0),
    "valve corner": (4, 8, -35, -27, 0.0),
    "valve way": (8, 14, -35, -31.5, 0.0),
}

SITES = {"A": (-25, -15, -27, -17), "B": (16, 25, -22, -13)}
ATTACKERS = [(-5, 48), (-1.5, 48), (2, 48), (5.5, 48), (-3.5, 45), (0, 45), (3.5, 45), (7, 45)]
DEFENDERS = [(-6, -48), (-2.5, -48), (1, -48), (4.5, -48), (-4.5, -45), (-1, -45), (2.5, -45), (6, -45)]

# What stands in the way: name, x, z, width, depth, height, turned. Up to 1.2 m
# you see over it when standing, above 1.9 m it hides you.
COVERS = [
    # Site A
    ("sculpture", -20, -22, 3.4, 3.4, 5.0, 0),
    ("planter", -11.6, -14.4, 1.4, 4.0, 1.1, 0),
    ("planter", -26.6, -14.5, 3.6, 1.4, 1.1, 0),
    ("slab", -25.5, -24.5, 0.8, 3.0, 2.0, 0),
    ("slab", -16.6, -14.6, 3.0, 0.8, 2.0, 0),
    ("bench", -20.5, -28.6, 4.0, 0.9, 1.0, 0),
    ("planter", -12.4, -27.5, 1.4, 4.0, 1.1, 0),
    # Site B
    ("pump", 20.5, -17.5, 3.0, 3.0, 2.6, 0),
    ("pump", 26.4, -23.6, 2.4, 2.4, 2.6, 0),
    ("console", 26.6, -16.5, 1.0, 3.6, 1.1, 0),
    ("console", 17.5, -11.0, 3.0, 1.0, 1.1, 0),
    ("crates", 19.2, -24.4, 1.6, 1.6, 2.0, 0),
    ("tank", 27.4, -9.6, 2.0, 3.0, 2.2, 0),
    ("column", 15.5, -12.5, 0.8, 0.8, 6.2, 0),
    ("column", 24.5, -12.5, 0.8, 0.8, 6.2, 0),
    ("column", 15.5, -18.5, 0.8, 0.8, 6.2, 0),
    ("column", 24.5, -20.5, 0.8, 0.8, 6.2, 0),
    # The drum court
    ("drum", 0, 10, 6.4, 6.4, 16.0, 0),
    ("planter", -7.4, 2.5, 1.4, 4.4, 1.1, 0),
    ("slab", 6.6, 15.0, 3.0, 0.8, 2.0, 0),
    ("barrier", 4.6, 1.6, 2.6, 0.6, 1.0, 0),
    ("slab", 1.4, 29.6, 3.6, 0.8, 2.0, 0),
    ("bench", 5.8, 26.5, 0.9, 3.4, 1.0, 0),
    # The crossing
    ("slab", 0.4, -18.0, 3.8, 0.8, 2.0, 0),
    ("barrier", 4.6, -24.0, 0.6, 2.4, 1.0, 0),
    # The docks
    ("truck", -25.2, 39.0, 2.6, 7.4, 3.2, 0),
    ("crates", -17.2, 33.6, 2.0, 2.0, 2.0, 0),
    ("dock", -27.5, 19.0, 3.0, 9.0, 1.1, 0),
    ("container", -22.2, 12.6, 2.4, 5.0, 2.6, 0),
    ("barrier", -23.0, 24.0, 2.6, 0.6, 1.0, 0),
    ("spool", -27.0, 2.4, 1.6, 1.6, 1.1, 0),
    ("crates", -14.4, 6.4, 1.6, 1.6, 2.0, 0),
    # The stair court, the terrace and the lobby
    ("planter", 23.0, 37.5, 4.4, 1.4, 1.1, 0),
    ("slab", 27.0, 33.0, 2.6, 0.8, 2.0, 0),
    ("planter", 20.0, 16.0, 1.4, 4.0, 1.1, 0),
    ("slab", 25.6, 14.5, 0.8, 3.0, 2.0, 0),
    ("crates", 20.0, -3.9, 1.4, 1.4, 2.0, 0),
    # Streets of the defenders
    ("planter", -13.0, -44.0, 3.0, 1.2, 1.1, 0),
    ("container", 24.6, -41.0, 2.4, 5.0, 2.6, 0),
    ("barrier", 18.0, -37.0, 2.6, 0.6, 1.0, 0),
]

# What is roofed: x0, x1, z0, z1, the height of the ceiling, and the top of what is above.
LIDS = [
    (-15, -9, 44, 48, 3.6, 7.0), (11, 17, 39, 43, 3.6, 7.0), (-28, -22, 28, 31, 4.0, 7.4), (-2, 3, 33, 39, 3.6, 8.2), (-19, -14, -11, -8, 5.3, 8.6),
    (-2.5, 2.5, -13, -3, 3.6, 8.4), (8.5, 11, -11, -8, 3.0, 8.0), (21, 25, -7, -5, 3.0, 8.0), (14, 18, -31, -27, 3.2, 8.0), (4, 8, -35, -29, 3.4, 6.6), (8, 14, -35, -31.5, 3.4, 6.6),
    (-1.5, 2.5, -40, -37, 4.9, 8.0), (-20, -15, -41, -36, 5.1, 8.6),
]

WAYS = {  # Site: the last stretch of each way in, and what to close to measure it.
    "A": {"docks": "ramp head", "crossing": "plaza steps", "gate": "A gate"},
    "B": {"terrace": "south door", "alley": "alley door", "yard": "north doors"},
}

PLAN = BombPlan(FLOORS, SITES, ATTACKERS, DEFENDERS, COVERS, WAYS, size=(-32, 32, -52, 52), middle_shut=("valve corner", "defenders"))
floor_at = PLAN.floor_at

if __name__ == "__main__":
    sys.exit(PLAN.main(sys.argv))
