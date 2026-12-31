"""One of every material and shape, to judge them: world/sampler.tscn is not in the game."""
import map_textures as t
from mapkit import *
m = Model((200, 200))
for i, name in enumerate(list(t.SURFACES) + list(t.PLAIN)):
    x, z = (i % 9) * 3.4 - 13.6, -(i // 9) * 5
    with m.at(x, z * -0.75, z):
        m.box((3, 3, .4), name, bevel=.05)
with m.at(-12, 0, 8): m.lathe([(1, 0), (1, 3), (1.2, 3.2), (1.2, 3.6)], "stone"); 
with m.at(-12, 3.6, 8): m.lathe([(1.5, 0), (0, 4)], "slate", caps=False)
with m.at(-7, 0, 8): m.stairs(3, 2.4, 4, "stone_trim", side_mat="stone")
with m.at(-3, 0, 8):
    a = [(1, 0)] + arch(2, 2) + [(-1, 0)]; b = [(1.3, 0)] + arch(2.6, 2) + [(-1.3, 0)]; m.strip(a, b, 0, .4, "stone_trim"); m.prism(a, .1, .15, "window_warm")
with m.at(2, 0, 8): m.tube(smooth([(0, 0, 0), (0, 2, 0), (1, 3, 0), (3, 3, 0)], 6), .15, "rust"); m.sphere(.5, "gold")
m.beam((6, 0, 8), (9, 3, 8), .3, .3, "timber", bevel=.03)
with m.at(0, -.2, 3): m.box((34, .2, 20), "flagstone")
m.save("sampler")
k = Map("Sampler", m); k.save(["sampler"], (0, 0, 5), [(0, 0, 5)], [(0, 0, 5)], [(0, 0, 0)], (0, 0, 5), (0, 40, 10), (40, 40))
