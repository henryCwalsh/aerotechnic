"""The plan of Thornwick for the bomb: where you can walk, what you can hide behind, and
how long each way takes. thornwick_bomb.py builds the map from it.

  python3 art/maps/thornwick_bomb_plan.py [picture.png]   measures the ways

Attackers come from the village in the south (+Z) and climb up to the castle. In the west
a walled garden leads to the court of the old oak, which is site A. In the east the stables
lead to the great hall, site B. Between them lie the clock court, the passage under the
clock tower and the cloister.
"""
import sys

from bomb_plan import EAST, NORTH, SOUTH, WEST, BombPlan, inside

# name: x0, x1, z0, z1, floor, and if it slopes, the height at the other end and
# towards which side it changes.
FLOORS = {
    # The village
    "village": (-11, 11, 41, 52, 0.0),
    "west street": (-28, -11, 42, 47.5, 0.0),
    "east street": (11, 28, 42, 47.5, 0.0),
    # The garden
    "garden gate": (-18.5, -15, 39, 42, 0.0),
    "garden": (-28, -13, 14, 39, 0.0),
    "garden steps": (-27, -22.5, 7, 14, 0.0, 2.0, NORTH),
    "garden arch": (-27, -22.5, 3, 7, 2.0),
    # Site A
    "oak court": (-28, -11, -25, 3, 2.0),
    # The middle
    "bridge road": (3, 8, 35, 41, 0.0),
    "castle ramp": (3, 8, 25, 35, 0.0, 2.0, NORTH),
    "gatehouse": (3, 8, 20, 25, 2.0),
    "clock court": (-9, 9, -2, 20, 2.0),
    "short door": (-11, -9, -1.5, 2, 2.0),
    "clock passage": (-6.5, -3, -12, -2, 2.0),
    "cloister": (-9, 9, -26, -12, 2.0),
    "cloister west door": (-11, -9, -18, -14.5, 2.0),
    "cloister east door": (9, 12, -22.5, -19.5, 2.0, 1.2, EAST),
    # The east side
    "stable gate": (15.5, 19, 39, 42, 0.0),
    "stable yard": (14, 28, 27, 39, 0.0),
    "stables": (18, 28, 11, 27, 0.0),
    "stable steps": (23.5, 27.5, 5, 11, 0.0, 1.2, NORTH),
    "stable door": (23.5, 27.5, 2, 5, 1.2),
    "potions door": (9, 10.5, 11, 14, 2.0),
    "potions room": (10.5, 16.5, 6, 17, 2.0),
    "potions steps": (12.5, 15.5, 2, 6, 2.0, 1.2, NORTH),
    # Site B
    "great hall": (12, 28, -24, 2, 1.2),
    "kitchen door": (15, 18.5, -26, -24, 1.2),
    "kitchen": (14, 27, -36, -26, 1.2),
    "kitchen steps": (21, 25, -42, -36, 1.2, 3.0, NORTH),
    # Defenders
    "high court": (-12, 12, -52, -40, 3.0),
    "west gallery": (-22.5, -12, -47, -42, 3.0),
    "herb steps": (-22.5, -18.5, -42, -37, 2.0, 3.0, NORTH),
    "herb court": (-27, -13, -37, -27, 2.0),
    "herb gate": (-16.8, -13.3, -27, -25, 2.0),
    "east gallery": (12, 25, -47, -42, 3.0),
    "chapter steps": (3.5, 8, -40, -35, 2.0, 3.0, NORTH),
    "chapter passage": (3.5, 8, -35, -26, 2.0),
}

SITES = {"A": (-25, -15, -20.5, -10.5), "B": (15, 25, -19, -9)}
ATTACKERS = [(-8, 50), (-4, 47.5), (0, 50), (4, 47.5), (8, 50), (-8, 45), (0, 45), (8, 45)]
DEFENDERS = [(-8, -50), (-4, -47.5), (0, -50), (4, -47.5), (8, -50), (-8, -43), (0, -44.5), (8, -43)]

# What stands in the way: name, x, z, width, depth, height, turned. Up to 1.2 m
# you see over it when standing, above 1.9 m it hides you.
COVERS = [
    # The oak court, around the tree
    ("oak", -20, -15.5, 1.5, 1.5, 5.0, 45),
    ("oak ring", -20, -15.5, 3.3, 3.3, 0.9, 22.5),
    ("hedge", -14.0, -9.2, 1.1, 4.0, 1.1, 0),
    ("hedge", -19.4, -21.6, 3.6, 1.1, 1.1, 0),
    ("cargo", -26.4, -23.6, 2.4, 1.6, 2.0, 0),
    ("tomb", -16.8, -4.4, 2.6, 1.3, 1.1, 0),
    ("hedge", -24.0, -3.4, 4.4, 1.1, 2.1, 0),
    ("crate", -26.9, -11, 1.3, 1.3, 1.1, 0),
    # The great hall
    ("table", 17.2, -14, 1.5, 8.0, 1.0, 0),
    ("table", 22.8, -14, 1.5, 8.0, 1.0, 0),
    ("bookcase", 25.9, -8.0, 4.2, 0.8, 2.4, 0),
    ("bookcase", 14.1, -6.2, 4.2, 0.8, 2.4, 0),
    ("bookcase", 21, -4.0, 4.4, 0.8, 2.4, 0),
    ("chests", 26.8, -19, 1.2, 2.4, 1.1, 0),
    ("chests", 13.2, -12.5, 1.3, 1.3, 1.1, 0),
    # The clock court
    ("statue", 1.6, 9, 3.0, 3.0, 4.6, 0),
    ("hedge", -6.4, 12.5, 1.1, 4.0, 1.1, 0),
    ("hedge", 6.2, 3.4, 3.6, 1.1, 1.1, 0),
    ("cargo", -7.6, 4.4, 1.6, 2.0, 2.0, 0),
    # The cloister: low walls between the arches around its well, with a door at each corner
    ("arcade", 0, -23, 7.0, 0.5, 0.9, 0),
    ("arcade", 0, -15, 7.0, 0.5, 0.9, 0),
    ("arcade", -6, -19, 0.5, 2.9, 0.9, 0),
    ("arcade", 6, -19, 0.5, 2.9, 0.9, 0),
    ("corner", -6, -23, 0.8, 0.8, 3.0, 0),
    ("corner", 6, -23, 0.8, 0.8, 3.0, 0),
    ("corner", -6, -15, 0.8, 0.8, 3.0, 0),
    ("corner", 6, -15, 0.8, 0.8, 3.0, 0),
    ("well", 0, -19, 2.2, 2.2, 0.95, 0),
    # The garden
    ("hedge", -24.35, 20, 7.3, 1.2, 2.6, 0),
    ("hedge", -15.5, 24.5, 5.0, 1.2, 2.6, 0),
    ("hedge", -23.8, 30, 1.2, 5.0, 1.1, 0),
    ("fountain", -19.5, 29, 2.8, 2.8, 1.1, 0),
    ("hedge", -16.6, 17, 1.2, 3.6, 1.1, 0),
    # The stables
    ("cart", 20.5, 33, 1.7, 3.0, 2.0, 14),
    ("hay", 26.6, 30, 2.8, 2.0, 2.1, 0),
    ("stall", 19.6, 21, 3.2, 0.3, 2.0, 0),
    ("stall", 26.4, 21, 3.2, 0.3, 2.0, 0),
    ("stall", 26.4, 16.5, 3.2, 0.3, 2.0, 0),
    ("hay", 22.4, 16, 1.6, 1.6, 1.1, 0),
    # The potions room
    ("desk", 13.6, 11.2, 1.4, 3.0, 1.1, 0),
    # Streets of the village
    ("cart", -19, 45.9, 3.0, 1.7, 2.0, 90),
    ("barrels", 21, 46.5, 1.6, 1.6, 1.1, 0),
    ("tent", 12.5, 44.7, 2.6, 2.6, 2.2, 0),
    # Where the defenders come from
    ("hedge", -19, -32, 4.0, 1.1, 1.1, 0),
    ("desk", 20.5, -31, 3.0, 1.4, 1.0, 0),
    ("armour", 1.6, -41, 1.0, 1.0, 2.0, 0),
]

WAYS = {  # Site: the last stretch of each way in, and what to close to measure it.
    "A": {"garden": "garden arch", "short": "short door", "cloister": "cloister west door", "herbs": "herb gate"},
    "B": {"stables": "stable door", "potions": "potions steps", "cloister": "cloister east door", "kitchen": "kitchen door"},
}

PLAN = BombPlan(FLOORS, SITES, ATTACKERS, DEFENDERS, COVERS, WAYS, size=(-33, 33, -57, 57), middle_shut=("cloister", "high court"))
floor_at = PLAN.floor_at

if __name__ == "__main__":
    sys.exit(PLAN.main(sys.argv))
