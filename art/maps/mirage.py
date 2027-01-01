"""The map Mirage: stairs, arches and terraces in the colors of a sunset, every surface clean.
After the houses by the sea that Ricardo Bofill built, and a dream of them.
"""
from stage import *

GRAIN = {"grain": "world/atmosphere/grain.png"}


def plaster(name, low, high, **more):
    material("mirage_" + name, "plain", GRAIN, **{**dict(base=low, high=high, fade_to=11.0, cloudy=0.035, rough=0.95), **more})
plaster("coral", "#d9644c", "#f0957a")
plaster("rose", "#d9797f", "#eda69c")
plaster("cream", "#dcb896", "#ecd2b4")
plaster("floor", "#cf9c7c", "#cf9c7c", joints=(3.0, 3.0), joint_dark=0.12, rough=0.8)
plaster("teal", "#2f8f94", "#63bdb6")
plaster("lilac", "#8f7fc0", "#b9a5da")
plaster("night", "#3c3b74", "#5a58a0")
plaster("sun", "#f2b544", "#f6c868")
material("mirage_water", "water", GRAIN, deep="#1f9fa8", ripple=0.05, speed=0.03, rough=0.05)
mood("mirage", exposure=0.92, zenith="#8fa2dc", horizon="#fbcbb6", below="#e0a58e", haze=0.55, clouds=0.30, cloud_color="#ffe3da", sun_glow="#ffd2a0", sun_glow_strength=0.5, sun_size=2.4,
     sun_side=70.0, sun_height=36.0, sun_color="#ffe0bd", sun_energy=1.15, sky_light=0.9, fog=0.10, fog_color="#f6c9ba", lamp_color="#ffd9b0", lamp_energy=4.0, lamp_bars=False, cloud_sea=True,
     shadow_tint="#7c7a92", bright_tint="#86807c", saturation=1.06, motes=40, ambience="open_wind", ambience_volume=-21.0)

k = Stage("Mirage", swap={"mirage_coral": "mirage_teal", "mirage_teal": "mirage_coral"})
A, R, C, F, T, L, N, S = ("mirage_" + one for one in ("coral", "rose", "cream", "floor", "teal", "lilac", "night", "sun"))
X, Z, TOP = 22.0, 30.0, 12.0
k.shell(X, Z, TOP, R, floor=F)
# The outer walls end in steps, as if they were stairs for giants.
for i, (a, b) in enumerate(((24, 30), (26.5, 30), (28.6, 30))):
    k.box(X, X + 1, TOP + i * 1.4, TOP + (i + 1) * 1.4, a, b, R)
    k.box(-X - 1, -X, TOP + i * 1.4, TOP + (i + 1) * 1.4, a, b, R)

# --- The tower in the middle: two storeys with a street through each way ---
P, Q = 7.2, 4.2
for x in (-1, 1):
    for z in (-1, 1):
        k.box(*sorted((x * 2.6, x * P)), 0, 3.5, *sorted((z * 2.6, z * P)), L, once=True)
k.box(-P, P, 3.5, 4.0, -P, P, L, top=C, once=True)
ARCH = [(2.6, 5.2, 3.3, "round")]
for s in (-1, 1):
    k.wall((-2.6, s * (P - .3)), (2.6, s * (P - .3)), 3.5, .6, L, ARCH, once=True)
    k.wall((s * (P - .3), 2.6), (s * (P - .3), -2.6), 3.5, .6, L, ARCH, once=True)
for x in (-1, 1):
    for z in (-1, 1):
        k.box(*sorted((x * 2.4, x * Q)), 4.0, 7.5, *sorted((z * 2.4, z * Q)), A if z > 0 else T, once=True)
k.box(-Q, Q, 7.5, 8.0, -Q, Q, S, top=C, once=True)
HIGH = [(2.4, 4.0, 7.1, "round")]
k.wall((-2.4, Q - .25), (2.4, Q - .25), 7.5, .5, A, HIGH, y0=4.0)
k.wall((Q - .25, 2.4), (Q - .25, -2.4), 7.5, .5, L, HIGH, y0=4.0)
k.box(-1.4, 1.4, 8.0, 8.9, 1.3, 1.6, S)
# Stairs: one flight up at each end, and then around the outside to the top.
k.ramp(-5.0, 0, 12.2, 3.0, 4.0, 10.0, C, steps=.25, side=L)
k.ramp(5.75, 4.0, 2.4, 2.7, 4.0, 9.0, C, steps=.25, side=N)
k.box(4.4, 7.1, 7.5, 8.0, -4.6, -2.1, N, top=C)
k.box(Q, 4.4, 7.5, 8.0, -4.2, -2.1, N, top=C)

# --- On the right: a terrace on arches, with a bridge to the tower ---
k.box(13.0, X, 3.5, 4.0, 3.0, 19.0, T, top=C, skip="+x")
k.wall((13.3, 19.0), (13.3, 3.0), 3.5, .6, T, [(2.9, 3.4, 3.1, "round"), (8.0, 3.4, 3.1, "round"), (13.1, 3.4, 3.1, "round")])
k.wall((13.6, 18.7), (X, 18.7), 3.5, .6, T, [(3.6, 3.4, 3.1, "round")])
k.wall((13.6, 3.3), (X, 3.3), 3.5, .6, T, [(4.4, 3.4, 3.1, "round")])
k.box(P, 13.0, 3.5, 4.0, 3.6, 6.2, N, top=C)
k.ramp(19.9, 0, 23.6, 3.4, 4.0, 9.2, C, steps=.25, side=T)
# Stairs that lead nowhere but up, and a wall of steps.
for i in range(5):
    k.box(19.0 + i * .6, X, 4.0 + i * 1.1, 5.1 + i * 1.1, 8.0, 14.0, (T, T, S, T, T)[i], top=C, skip="+x")
k.box(13.0, 13.4, 4.0, 5.1, 8.4, 13.6, T)
k.box(15.2, 16.8, 4.0, 5.2, 15.4, 17.0, N)

# --- On the left: a pool, a round tower, and two houses like dice ---


def pool(x0, x1, z0, z1):
    def draw(m):
        m.quad((x0, .008, z1), (x1, .008, z1), (x1, .008, z0), (x0, .008, z0), "mirage_water")
        for a, b, c, d in ((x0 - .4, x0, z0 - .4, z1 + .4), (x1, x1 + .4, z0 - .4, z1 + .4), (x0, x1, z0 - .4, z0), (x0, x1, z1, z1 + .4)):
            m.quad((a, .009, d), (b, .009, d), (b, .009, c), (a, .009, c), C)
    k.look(draw)
pool(-18.6, -11.0, 7.4, 13.6)
k.column(-18.0, 18.6, 2.6, 0, 9.4, A, 20)
k.column(-18.0, 18.6, 3.0, 9.4, 9.9, S, 20)
k.column(-18.0, 18.6, 2.4, 9.9, 11.4, A, 20, top=.05)
k.box(-X, -16.4, 0, 3.0, 2.0, 5.6, A, top=C, skip="-x")
k.ramp(-12.9, 0, 3.8, 2.2, 3.0, 7.0, C, ry=90, steps=.25, side=A)
k.box(-X, -18.8, 3.0, 5.6, 2.0, 5.6, S, top=C, skip="-x")
k.box(-11.0, -9.4, 0, 1.3, 15.4, 17.4, N)
k.box(-15.2, -14.4, 0, .9, 10.0, 10.8, S)

# --- Red's end: a gate of three arches, one in the other ---
for i, (wide, high, mat) in enumerate(((7.0, 7.6, A), (5.4, 6.2, S), (3.8, 4.8, N))):
    k.wall((-5.2, 22.6 + i * .8), (5.2, 22.6 + i * .8), 9.4 - i * .7, .8, mat, [(5.2, wide, high, "round")], arch_steps=12)
k.box(-2.0, 2.0, 0, .35, 25.0, 28.6, C)
k.box(-12.4, -10.2, 0, 1.4, 22.4, 24.6, T)
k.box(-11.8, -10.8, 1.4, 2.4, 23.0, 24.0, S)
k.box(9.6, 11.6, 0, 1.3, 20.4, 22.4, L)
k.box(1.6, 3.6, 0, 1.2, 15.6, 16.6, A)
k.box(-1.6, .2, 0, 1.2, 11.0, 11.9, N)
k.box(9.4, 10.6, 0, 1.3, 9.6, 12.0, A)
k.launch_ramp(13.4, 26.0, 90, N, 3.0, 3.0, trim=S)
# Balls and a ring in the sky.
for x, y, z, r, mat in ((-9.0, 13.5, 12.0, 1.2, S), (11.0, 15.5, 20.0, 1.0, C)):
    q = [(r * math.sin(a) * math.cos(b), r + r * math.cos(a), r * math.sin(a) * math.sin(b)) for a in np.linspace(.3, math.pi - .3, 5) for b in np.linspace(0, 2 * math.pi, 9)[:-1]]
    def ball(m, r=r, mat=mat):
        with m.at(0, r, 0):
            m.sphere(r, mat, 1.0, 24, 14)
    k.hull(q, ball, (x, y, z))

k.write(start=(0, 0, 21.0), spawns=[(-8.0, 0, 28), (20.0, 0, 29.1), (17.0, 0, 11.0), (17.0, 4.0, 5.6), (-20.4, 0, 23.6), (-20.2, 0, 11.0), (7.0, 0, 18.0), (-8.6, 0, 19.6)],
        home=[(-8.0, 0, 28), (8.0, 0, 28), (-7.6, 0, 24.6), (7.2, 0, 24.6)], hills=[(0, 8.0, 0), (16.6, 4.0, 10.6), (0, 0, 0), (-16.6, 4.0, -10.6), (0, 0, 18.6), (0, 0, -18.6)],
        zones=[(17.6, 0, 11.0), (0, 0, 0), (-17.6, 0, -11.0)], flag=(0, .35, 26.8), half=(X + 1, Z + 1),
        targets=[((0, .01, 14.5), 1, ""), ((1.0, .01, 9.5), 1, "strafes = true\n"), ((0, 4.01, 5.8), 2, "rotation_degrees = Vector3(0, 180, 0)\n")])
