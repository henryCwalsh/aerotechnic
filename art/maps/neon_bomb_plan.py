"""The plan of Neon Ward Defusal: where you can walk, what you can hide behind, and how
long each way takes. neon_bomb.py builds the map from it.

  python3 art/maps/neon_bomb_plan.py [picture.png]   measures the ways

The city climbs towards the north. Attackers start at the bus depot in the south, at 0 m.
The market square, site A, lies at 0 m as well, in the west and open to the sky. The metro
station, site B, is a closed hall in the east, 3 m up. Defenders start behind both, at 3 m,
and have a terrace that looks down on A. Between the sites is the court, at 1.5 m.
"""
import sys

from bomb_plan import EAST, NORTH, BombPlan

# name: x0, x1, z0, z1, floor, and if it slopes, the height at the other end and
# towards which side it changes.
FLOORS = {
    # Attackers
    "depot": (-9, 11, 41, 52, 0.0),
    "west street": (-19, -9, 43, 49, 0.0),
    "east street": (11, 19, 43, 49, 0.0),
    # The back alley, west
    "yard": (-29, -19, 33, 49, 0.0),
    "alley": (-24, -19, 14, 33, 0.0),
    "alley bend": (-29, -19, 9, 14, 0.0),
    "fire stairs": (-29, -24.5, -4, 9, 0.0),
    # The street under the railway
    "south gate": (-3.5, 3.5, 37, 41, 0.0),
    "rail street": (-6, 6, 0, 37, 0.0),
    "laundry": (-19, -6, 10.5, 13.5, 0.0),
    "pipe alley": (-10, -6, 1.5, 5, 0.0),
    "pipe corner": (-14, -10, -4, 5, 0.0),
    "court steps": (2, 5.2, -7, 0, 0.0, 1.5, NORTH),
    "court": (-5, 7, -27, -7, 1.5),
    "court door": (-9, -5, -12.5, -8.5, 0.0, 1.5, EAST),
    "station side": (7, 11, -25, -21, 1.5, 3.0, EAST),
    # The shopping arcade, east
    "arcade": (19, 26, 24, 49, 0.0),
    "arcade bend": (11.5, 26, 18, 24, 0.0),
    "arcade north": (11.5, 17, 4, 18, 0.0),
    "east link": (6, 11.5, 7.5, 11, 0.0),
    "station square": (11, 28, -6, 4, 0.0),
    "station stairs": (14, 20, -15, -6, 0.0, 3.0, NORTH),
    # The sites
    "market": (-29, -9, -25, -4, 0.0),
    "station": (11, 29, -36, -15, 3.0),
    # Defenders
    "defenders": (-9, 9, -52, -41, 3.0),
    "garden": (-5, 7, -41, -33, 3.0),
    "garden steps": (-5, -0.5, -33, -27, 1.5, 3.0, NORTH),
    "A lane": (-25, -9, -48, -43, 3.0),
    "A stairs": (-18, -13, -43, -35, 0.0, 3.0, NORTH),
    "A gate": (-18, -13, -35, -25, 0.0),
    "terrace walk": (-25, -21, -43, -32, 3.0),
    "terrace": (-29, -21, -32, -25, 3.0),
    "B lane": (9, 22, -48, -43, 3.0),
    "B gate": (17, 22, -43, -36, 3.0),
}

SITES = {"A": (-25, -15, -20, -11), "B": (14.5, 24, -31, -22)}
ATTACKERS = [(-6, 49.5), (-3, 47), (0, 49.5), (3, 47), (6, 49.5), (8.5, 47), (-6, 44.5), (6, 44.5)]
DEFENDERS = [(-7, -50), (-4, -48), (-1, -50), (2, -48), (5, -50), (7.5, -48), (-6.5, -44.5), (5.5, -44.5)]

# What stands in the way: name, x, z, width, depth, height, turned. Up to 1.2 m
# you see over it when standing, above 1.9 m it hides you.
COVERS = [
    # Site A: stalls around the projector
    ("projector", -20, -15.5, 2.6, 2.6, 1.1, 0),
    ("stall", -14, -18.5, 2.9, 2.1, 2.3, 90),
    ("stall", -25.5, -9.5, 2.9, 2.1, 2.3, 0),
    ("stall", -26.5, -20, 2.9, 2.1, 2.3, 90),
    ("planter", -16.5, -8, 3.2, 0.9, 1.1, 0),
    ("crates", -20.5, -22.6, 2.4, 0.8, 1.1, 0),
    ("machines", -9.5, -16, 1.0, 3.3, 2.0, 0),
    ("planter", -23.5, -25.7, 3.0, 0.9, 1.1, 0),
    ("machines", -25.6, -29.4, 2.2, 1.6, 2.0, 0),
    # Site B
    ("booth", 17, -26.5, 2.4, 3.2, 2.6, 0),
    ("pillar", 14, -31.5, 0.9, 0.9, 6.0, 0),
    ("pillar", 14, -20, 0.9, 0.9, 6.0, 0),
    ("pillar", 23.5, -31.5, 0.9, 0.9, 6.0, 0),
    ("pillar", 23.5, -20, 0.9, 0.9, 6.0, 0),
    ("planter", 23.6, -25.5, 0.9, 2.8, 1.1, 0),
    ("gates", 18.6, -18.6, 3.6, 1.2, 1.1, 0),
    ("crates", 12.2, -34.2, 1.9, 0.8, 1.1, 0),
    ("machines", 11.5, -18, 1.0, 2.2, 2.0, 0),
    ("train", 27.6, -25.5, 2.8, 20.8, 3.0, 0),
    # The street under the railway
    ("pier", 0, 31.5, 1.4, 1.4, 5.0, 0),
    ("pier", 0, 23, 1.4, 1.4, 5.0, 0),
    ("pier", 0, 14.5, 1.4, 1.4, 5.0, 0),
    ("pier", 0, 5.5, 1.4, 1.4, 5.0, 0),
    ("van", 4, 27, 2.0, 4.6, 2.1, 0),
    ("cart", -4.2, 19.5, 1.9, 2.6, 2.3, 0),
    ("planter", -2.6, 9, 2.2, 0.8, 1.1, 0),
    ("crates", 4.9, 15.5, 0.8, 1.8, 1.1, 0),
    # The court, around the noodle bar
    ("bar", 3.1, -12, 5.0, 2.4, 2.9, 0),
    ("planter", -3.6, -19, 0.9, 2.8, 1.1, 0),
    ("crates", 5.9, -18.5, 0.8, 1.8, 1.1, 0),
    # The back alley
    ("van", -26.5, 40, 2.0, 4.6, 2.1, 0),
    ("skip", -23.3, 27, 1.1, 2.0, 1.1, 0),
    ("skip", -19.7, 20.5, 1.1, 2.0, 1.1, 0),
    ("containers", -24.6, 11.4, 1.8, 2.0, 2.1, 0),
    ("crates", -28.5, 4, 0.8, 1.9, 1.1, 0),
    ("crates", -13.4, 1, 0.8, 1.9, 1.1, 0),
    # The arcade
    ("stall", 23.9, 36, 2.9, 2.1, 2.3, 90),
    ("stall", 20.6, 29, 2.9, 2.1, 2.3, 90),
    ("planter", 17.5, 21.4, 2.6, 0.9, 1.1, 0),
    ("machines", 16.5, 13.5, 1.0, 2.2, 2.0, 0),
    ("kiosk", 22.5, -0.5, 3.0, 2.6, 2.9, 0),
    ("planter", 15, 0.5, 2.6, 0.9, 1.1, 0),
    # Streets of the attackers
    ("shelter", 1, 43.8, 4.0, 1.2, 2.4, 0),
    ("van", -14, 46.2, 4.6, 2.0, 2.1, 0),
    ("crates", 14.5, 46, 1.9, 0.8, 1.1, 0),
    # Streets of the defenders
    ("machines", -2.6, -35.8, 2.2, 1.6, 2.0, 0),
    ("crates", -16.5, -30, 1.9, 0.8, 1.1, 0),
    ("planter", 19, -45.5, 0.9, 2.2, 1.1, 0),
]

# What is roofed: x0, x1, z0, z1, and how high the ceiling is.
LIDS = [
    (-3.5, 3.5, 37, 41, 4.7), (-19, -6, 10.5, 13.5, 3.2), (6, 11.5, 7.5, 11, 3.4), (2, 5.2, -7, 0, 5.0), (-9, -5, -12.5, -8.5, 4.6),
    (7, 11, -25, -21, 6.0), (11, 29, -36, -15, 8.6), (14, 20, -15, -6, 7.0), (17, 22, -43, -36, 6.2), (19, 26, 26, 43, 4.9), (-18, -13, -31, -25, 4.4),
]

WAYS = {  # Site: the last stretch of each way in, and what to close to measure it.
    "A": {"alley": "fire stairs", "pipes": "pipe corner", "court": "court door", "gate": "A gate", "terrace": "terrace"},
    "B": {"stairs": "station stairs", "side": "station side", "gate": "B gate"},
}

PLAN = BombPlan(FLOORS, SITES, ATTACKERS, DEFENDERS, COVERS, WAYS, size=(-32, 32, -56, 56), middle_shut=("garden", "defenders"))
floor_at = PLAN.floor_at

if __name__ == "__main__":
    sys.exit(PLAN.main(sys.argv))
