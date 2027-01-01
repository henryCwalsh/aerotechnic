"""The plan of Azulejo: where you can walk, what you can hide behind, and how
long each way takes. azulejo.py builds the map from it.

  python3 art/maps/azulejo_plan.py [picture.png]   measures the ways

Attackers start in the south (+Z), defenders in the north. The numbers that the
plan is measured against come from how Counter-Strike maps are laid out: three
lanes, a middle that joins both sites, three ways into each site, attackers at
a site in 15 to 20 seconds, defenders there first, and 10 to 15 seconds to
change sites.
"""
import sys

from bomb_plan import EAST, NORTH, SOUTH, WEST, BombPlan, inside

# name: x0, x1, z0, z1, floor, and if it slopes, the height at the other end and
# towards which side it changes.
FLOORS = {
    # Attackers
    "attackers": (-6, 14, 35, 45, 0.0),
    "east street": (14, 26, 36, 42, 0.0),
    "east corner": (26, 35, 27, 42, 0.0),
    "long doors": (31, 35, 25, 27, 0.0),
    "west street": (-22, -6, 36, 42, 0.0),
    "courtyard": (-35, -22, 24, 42, 0.0),
    # A long
    "long": (28, 35, 4, 25, 0.0),
    "long corner": (22, 36, -4, 4, 0.0),
    "long ramp": (25, 30, -9, -4, 0.0, 1.5, NORTH),
    # The middle
    "upper street": (5, 11, 27, 35, 0.0),
    "bend": (-5, 11, 21.5, 27, 0.0),
    "mid street": (-5, 2.5, 14, 21.5, 0.0),
    "gate": (-4, 1, 12, 14, 0.0),
    "square": (-10, 8, -6, 12, 0.0),
    "north steps": (-7, -1, -12, -6, 0.0, 1.5, NORTH),
    "north landing": (-7, -1, -20, -12, 1.5),
    "short steps": (8, 12, -2, 2, 0.0, 1.5, EAST),
    "short": (12, 18, -6, 3, 1.5),
    "short door": (14, 17, -9, -6, 1.5),
    # Site A
    "site A": (13, 36, -25, -9, 1.5),
    # B alley, from the middle
    "alley door": (-12, -10, -2, 1, 0.0),
    "alley": (-16, -12, -17, 1, 0.0),
    "alley east door": (-18, -16, -15, -12, 0.0),
    # Cellar, the far west lane
    "cellar ramp": (-32, -28, 17, 24, 0.0, -1.5, NORTH),
    "cellar": (-34, -23, 4, 17, -1.5),
    "cellar link": (-16, -10, 5, 8, 0.0),
    "cellar link steps": (-23, -16, 5, 8, -1.5, 0.0, EAST),
    "cellar stairs": (-33, -29, -2, 4, -1.5, 0.0, NORTH),
    "cellar landing": (-34, -25, -7, -2, 0.0),
    "south opening": (-32, -27, -9, -7, 0.0),
    # Site B
    "site B": (-36, -18, -27, -9, 0.0),
    "north door": (-25, -20, -29, -27, 0.0),
    # Defenders
    "defenders": (-10, 12, -43, -33, 1.5),
    "spawn arch": (2, 8, -33, -30, 1.5),
    "arcade": (-8, 8, -30, -20, 1.5),
    "A lane": (12, 21, -39, -33, 1.5),
    "A gate": (14.5, 19, -33, -25, 1.5),
    "arcade east door": (8, 13, -24, -21, 1.5),
    "B steps": (-16, -10, -41, -36, 0.0, 1.5, EAST),
    "B lane": (-26, -16, -41, -36, 0.0),
    "B yard": (-26, -19, -36, -29, 0.0),
    "arcade west steps": (-12, -8, -24, -20, 0.0, 1.5, EAST),
    "alley top": (-16, -12, -24, -17, 0.0),
}

SITES = {"A": (20, 30, -21, -13), "B": (-32, -23, -22, -14)}
ATTACKERS = [(-3, 42.5), (0, 39.5), (3, 42.5), (6, 39.5), (9, 42.5), (12, 39.5), (-3, 37), (9, 37)]
DEFENDERS = [(-7, -41), (-4, -38), (-1, -41), (2, -38), (5, -41), (8, -38), (-7, -35.5), (8, -35.5)]

# What stands in the way: name, x, z, width, depth, height, turned. Up to 1.2 m
# you see over it when standing, above 1.9 m it hides you.
COVERS = [
    # Site A
    ("kiosk", 25, -18, 3.2, 3.2, 3.0, 45),
    ("planter", 20.5, -14.5, 3.4, 1.2, 1.1, 0),
    ("crates", 31.5, -12, 2.0, 2.0, 2.0, 0),
    ("crate", 33.2, -11.7, 1.1, 1.1, 1.1, 8),
    ("cart", 17.5, -17.5, 1.5, 2.8, 2.0, 0),
    ("planter", 32.5, -19, 1.2, 4.0, 1.1, 0),
    ("crate", 28, -22.5, 1.2, 1.2, 1.1, 12),
    # Site B
    ("oven", -27.5, -18, 3.0, 3.0, 2.8, 0),
    ("rack", -34, -17, 1.2, 4.0, 2.1, 0),
    ("crates", -23.5, -12.5, 2.2, 1.4, 1.1, 0),
    ("bench", -21.5, -21, 1.2, 3.2, 1.1, 0),
    ("pallet", -30.5, -24, 2.4, 1.6, 1.1, 0),
    ("post", -31.6, -22.3, 0.6, 0.6, 6.0, 0),
    ("post", -23.4, -14.0, 0.6, 0.6, 6.0, 0),
    ("post", -31.6, -14.0, 0.6, 0.6, 6.0, 0),
    ("post", -23.4, -22.3, 0.6, 0.6, 6.0, 0),
    ("rack", -31, -11.8, 3.0, 1.0, 2.1, 0),
    # The square
    ("fountain", -0.5, 3, 4.4, 4.4, 1.1, 0),
    ("stall", 5.5, 9, 2.0, 3.0, 2.2, 0),
    ("planter", -7.5, -1, 1.2, 3.4, 1.1, 0),
    ("crate", 4, -4.8, 1.3, 1.3, 1.1, 10),
    ("crate", 1.5, 23, 1.3, 1.3, 1.1, -8),
    # Long
    ("crates", 29.2, 17, 2.0, 2.0, 2.0, 0),
    ("planter", 34, 9, 1.2, 3.4, 1.1, 0),
    ("stall", 32, 0.5, 3.6, 2.0, 2.2, 0),
    ("barrels", 23.2, 2.8, 1.6, 1.6, 1.1, 0),
    # Short
    ("crate", 17.2, 1.8, 1.3, 1.3, 1.1, 0),
    # Cellar
    ("casks", -31.5, 12, 1.6, 5.0, 2.2, 0),
    ("casks", -26, 9, 1.6, 4.0, 2.2, 0),
    ("barrels", -33, 5, 1.2, 1.2, 1.1, 0),
    ("crate", -26, -3, 1.3, 1.3, 1.1, 6),
    # Alley
    ("crate", -15.2, -6, 1.2, 1.2, 1.1, 0),
    ("crates", -12.8, -11, 1.2, 2.0, 2.0, 0),
    # Streets of the defenders
    ("pillar", -5, -25, 0.7, 0.7, 4.5, 0),
    ("pillar", 0, -25, 0.7, 0.7, 4.5, 0),
    ("pillar", 5, -25, 0.7, 0.7, 4.5, 0),
    ("planter", -2.5, -21.5, 1.2, 1.2, 1.1, 0),
    ("crates", 19.6, -37.8, 1.6, 1.6, 2.0, 0),
    ("cart", -24.5, -33, 1.5, 2.8, 2.0, 0),
    # Streets of the attackers
    ("cart", -14, 37, 2.8, 1.5, 2.0, 0),
    ("crates", 28, 32, 2.0, 2.0, 2.0, 0),
    ("well", -28.5, 32, 2.4, 2.4, 1.1, 0),
]

# What is roofed: x0, x1, z0, z1, how high the ceiling is at most, and its form:
# a vault along x or z, or flat beams.
LIDS = [
    (-4, 1, 12, 14, 4.2, "z"), (31, 35, 25, 27, 3.8, "z"), (-32, -27, -9, -7, 3.6, "z"), (-25, -20, -29, -27, 3.6, "z"),
    (2, 8, -33, -30, 5.6, "z"), (14, 17, -9, -6, 4.9, "z"), (-12, -10, -2, 1, 3.3, "x"), (-18, -16, -15, -12, 3.3, "x"),
    (8, 13, -24, -21, 4.9, "x"), (-16, -10, 5, 8, 3.0, "x"), (-23, -16, 5, 8, 3.0, "x"),
    (-34, -23, 4, 17, 2.1, "flat"), (-8, 8, -30, -25, 6.0, "flat"),
    # The workshop is open to the sky over the oven.
    (-36, -18, -27, -22, 6.0, "flat"), (-36, -18, -14, -9, 6.0, "flat"), (-36, -31.3, -22, -14, 6.0, "flat"), (-23.7, -18, -22, -14, 6.0, "flat"),
]


WAYS = {  # Site: the last stretch of each way in, and what to close to measure it.
    "A": {"long": "long ramp", "short": "short door", "arcade": "arcade east door", "gate": "A gate"},
    "B": {"cellar": "south opening", "alley": "alley east door", "north": "north door"},
}


PLAN = BombPlan(FLOORS, SITES, ATTACKERS, DEFENDERS, COVERS, WAYS, size=(-40, 40, -46, 46), middle_shut=("arcade", "north landing", "defenders"))
floor_at = PLAN.floor_at

if __name__ == "__main__":
    sys.exit(PLAN.main(sys.argv))
