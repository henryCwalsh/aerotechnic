"""The map Monolith: brutalism with everything taken away that is not needed. Pale smooth
concrete, black still water, one red line, and two slabs in the middle that reach for the sky.
"""
from stage import *

GRAIN = {"grain": "world/atmosphere/grain.png"}
material("mono_wall", "plain", GRAIN, base="#a39e96", high="#bdb8b0", fade_to=14.0, joints=(5.0, 2.5), joint_dark=0.42, cloudy=0.07, rough=0.9, bolts=0.9)
material("mono_slab", "plain", GRAIN, base="#77736d", high="#a19c94", fade_to=18.0, boards=0.10, joints=(0.0, 3.0), joint_dark=0.3, cloudy=0.08, rough=0.92)
material("mono_floor", "plain", GRAIN, base="#98948c", high="#a8a49c", fade_to=8.0, joints=(5.0, 5.0), joint_dark=0.32, cloudy=0.05, rough=0.62)
material("mono_dark", "plain", GRAIN, base="#2a2a2c", high="#333336", cloudy=0.06, rough=0.55)
material("mono_red", "plain", GRAIN, base="#c8271b", high="#c8271b", cloudy=0.02, rough=0.6)
material("mono_water", "water", GRAIN, deep="#0d0f12", ripple=0.012, speed=0.012, rough=0.03)
mood("monolith", exposure=0.9, zenith="#7f95ab", horizon="#dcdcd8", below="#a09c95", haze=0.5, clouds=0.22, cloud_color="#f2f1ee", sun_glow="#fff0d8", sun_glow_strength=0.3,
     sun_side=-72.0, sun_height=34.0, sun_color="#fff1dd", sun_energy=1.75, sky_light=0.8, fog=0.10, fog_color="#d4d4d0", lamp_color="#fff2de", lamp_energy=5.0, lamp_bars=True,
     shadow_tint="#7b7f86", bright_tint="#82807d", contrast=1.05, saturation=0.9, motes=40, ambience="high_wind", ambience_volume=-22.0)

k = Stage("Monolith")
W, S, F, D, R, A = "mono_wall", "mono_slab", "mono_floor", "mono_dark", "mono_red", "mono_water"
X, Z, TOP = 23.0, 31.0, 13.0
DECK = 4.0
k.shell(X, Z, TOP, W, floor=F)

# The two slabs, with a gap between them that is a street of its own.
for s in (-1, 1):
    k.box(*sorted((s * 1.9, s * 3.1)), 0, 21.0, -7.0 + s * 2.5, 7.0 + s * 2.5, S, once=True)
# The red line goes through that gap, from one end of the map to the other.
k.look(lambda m: m.quad((-.12, .006, Z), (.12, .006, Z), (.12, .006, 0), (-.12, .006, 0), R))
k.look(lambda m: m.quad((-.12, 0, Z - .006), (.12, 0, Z - .006), (.12, TOP, Z - .006), (-.12, TOP, Z - .006), R, flip=True))

# Water on both sides of the slabs. It is a centimetre deep, and as solid as the floor.
def pool(x0, x1, z0, z1):
    def draw(m):
        m.quad((x0, .008, z1), (x1, .008, z1), (x1, .008, z0), (x0, .008, z0), A)
        for a, b, c, d in ((x0 - .25, x0, z0 - .25, z1 + .25), (x1, x1 + .25, z0 - .25, z1 + .25), (x0, x1, z0 - .25, z0), (x0, x1, z1, z1 + .25)):
            m.quad((a, .009, d), (b, .009, d), (b, .009, c), (a, .009, c), D)
    k.look(draw)
pool(5.0, 12.0, -6.5, 9.0)

# A wall with a round gate, across the lane on each side.
k.wall((-9.5, 16.5), (9.5, 16.5), 9.0, 1.0, W, [(9.5, 7.0, 6.6, "moon")], arch_steps=16)
# Fins: a row of thin walls, close enough to hide behind, open enough to see through.
for i in range(6):
    z = 12.4 - i * 2.9
    k.box(-16.6, -14.2, 0, 8.6, z - .22, z + .22, W)
k.box(-17.0, -13.8, 8.6, 9.5, -3.1, 13.6, S)

# The long deck on the right, with a stair at one end and a slab to hold it.
k.box(14.0, X, DECK - .55, DECK, -4.0, 20.0, W, top=F, skip="+x")
k.box(17.6, 18.8, 0, DECK - .55, 14.0, 18.6, S, skip="+y")
k.box(17.6, 18.8, 0, DECK - .55, 2.0, 6.6, S, skip="+y")
k.ramp(18.5, 0, 25.0, 5.0, DECK, 10.0, F, steps=.25, side=W)
# A roof that hangs far out over the deck, on one thin wall.
k.box(13.2, X, 9.0, 9.9, 3.0, 15.0, S, skip="+x")
k.box(22.0, X, DECK, 9.0, 3.0, 15.0, W, skip="+x")
# Low walls on the deck.
k.box(14.0, 14.4, DECK, DECK + 1.05, 8.0, 14.0, W)
k.box(16.6, 19.0, DECK, DECK + 1.3, -1.6, -1.1, W)
# From the deck a beam leads to the slabs, and through a slot in the near one.
k.box(3.1, 14.0, DECK - .4, DECK, 8.0, 9.4, S, top=F)

# The home: a stepped base with the flag, and a block to hide behind.
k.box(-5.0, 5.0, 0, .45, 24.0, 28.0, D, top=F)
k.box(-4.0, 4.0, .45, .9, 24.8, 28.0, D, top=F)
k.box(-9.5, -7.5, 0, 3.0, 21.0, 27.0, S)
k.box(7.5, 9.1, 0, 1.3, 19.6, 22.6, S)
k.box(-X, -17.5, 0, 2.2, 19.0, 21.6, S, skip="-x")
k.box(-12.5, -11.0, 0, 1.2, 4.0, 7.0, D)
k.box(8.6, 10.4, 0, 1.3, 11.4, 12.6, D)
# The curved ramp throws you over the fins.
k.launch_ramp(-20.2, 8.0, 0, S, 3.2, 3.2, trim=R)
# Two floating blocks for the grapple.
k.box(-11.0, -9.0, 14.0, 15.2, 9.0, 11.0, S)
k.box(13.0, 15.0, 17.0, 18.2, 20.0, 22.0, S)

k.write(start=(0, 0, 21.0), spawns=[(-20, 0, 28), (13, 0, 28), (-13, 0, 23), (20.5, DECK, 16), (-20.3, 0, 15), (11.5, 0, 18.5), (-7.5, 0, 12)],
        home=[(-13, 0, 28), (-6.6, 0, 29.4), (7.5, 0, 28), (13, 0, 25)], hills=[(0, 0, 0), (18, DECK, 9), (-9, 0, 12), (-18, DECK, -9), (9, 0, -12)],
        zones=[(0, 0, 0), (18, DECK, 9), (-18, DECK, -9)], flag=(0, .9, 26.4), half=(X + 1, Z + 1),
        targets=[((0, .01, 5), 1, ""), ((8, .01, 4), 1, "strafes = true\n"), ((18, DECK + .01, 6), 2, "")])
