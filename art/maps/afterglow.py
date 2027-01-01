"""The map Afterglow: a night market after the rain, with neon bent into words, windows where
somebody is home, and a striped sun that never quite sets behind the towers.
"""
from strokes import strokes
from stage import *
from mapkit import _f

GRAIN = {"grain": "world/atmosphere/grain.png"}
material("night_street", "night", GRAIN, base="#3a3a4c", joints=(2.0, 2.0), rough=0.5, wet=0.6)
material("night_wall", "night", GRAIN, base="#4b4762", joints=(3.0, 3.0), rough=0.7)
material("night_house", "night", GRAIN, base="#3f3b58", rough=0.7, windows=(1.5, 2.0), lit_share=0.42, light_a="#ffb35c", light_b="#55d6ff", from_height=4.0)
material("night_tower", "night", GRAIN, base="#1d1a30", rough=0.8, windows=(2.6, 3.4), lit_share=0.34, light_a="#ff9d5c", light_b="#ff4fa0", from_height=0.0)
material("night_deck", "night", GRAIN, base="#55536a", joints=(1.0, 1.0), rough=0.45, metal=0.4, wet=0.5)
material("night_shutter", "night", GRAIN, base="#6a5f86", folded=0.25, rough=0.5, metal=0.4)
material("night_metal", "night", GRAIN, base="#2c2b38", rough=0.4, metal=0.6)
material("night_crate", "night", GRAIN, base="#7a4f8f", joints=(0.8, 0.8), rough=0.55)
for one, color, strong in (("pink", "#ff1f80", 1.15), ("cyan", "#10d0ff", 1.0), ("orange", "#ff7a18", 1.1), ("violet", "#8a48ff", 1.3), ("red", "#ff2028", 1.2), ("blue", "#2a6dff", 1.4)):
    material(("glow_" if one in ("pink", "cyan", "violet") else "neon_") + one, "glow", color=color, strength=strong, breathe=0.10)
material("neon_screen", "glow", color="#3ee6d8", strength=0.7, core=0.0, breathe=0.15, scan=0.35)
material("neon_warm", "glow", color="#ffc98a", strength=0.85, core=0.0)
material("evening_sun", "evening_sun")
mood("afterglow", exposure=1.35, zenith="#14122e", horizon="#a33d7c", below="#241c3a", haze=0.34, clouds=0.45, cloud_color="#4a2c66", sun_glow="#ff6a5a", sun_glow_strength=0.9, sun_size=0.0,
     sun_side=-84.0, sun_height=30.0, sun_color="#8f86ff", sun_energy=0.55, sky_light=1.35, fog=0.13, fog_color="#5b3168", lamp_color="#ffc48e", lamp_energy=7.0, lamp_bars=True,
     shadow_tint="#7a7592", bright_tint="#88797f", saturation=1.12, contrast=1.04, motes=120, mote_color="#ffb0d8", ambience="night_air", ambience_volume=-18.0)

k = Stage("Afterglow", swap={"neon_red": "neon_blue"}, sounds=dict.fromkeys(("night_deck", "night_shutter", "night_metal"), "Color(0.45, 0.6, 0.7, 1)"))
T, W, H, D, U, M, C = "night_street", "night_wall", "night_house", "night_deck", "night_shutter", "night_metal", "night_crate"
X, Z, TOP = 22.0, 30.0, 13.0
DECK = 4.0
k.shell(X, Z, TOP, H, floor=T)
lights = []


def lamp(x, y, z, color, strong=2.2, far=8.0):
    """A real light, because neon should color the street. Blue's end gets one too."""
    swap = {"#ff3038": "#3a7dff"}
    for s, c in ((1, color), (-1, swap.get(color, color))):
        r, g, b = (int(c[i:i + 2], 16) / 255 for i in (1, 3, 5))
        lights.append(f'\n[node name="Neon{len(lights)}" type="OmniLight3D" parent="."]\nposition = Vector3({_f((x * s, y, z * s))})\nlight_color = Color({r:.3g}, {g:.3g}, {b:.3g}, 1)\nlight_energy = {strong:g}\n'
                      f'light_specular = 1.4\nomni_range = {far:g}\nomni_attenuation = 1.3\ndistance_fade_enabled = true\ndistance_fade_begin = 32.0\ndistance_fade_length = 8.0\n')


HEX = {"glow_pink": "#ff2e88", "glow_cyan": "#22e0ff", "neon_orange": "#ff8a2a", "glow_violet": "#9a5cff", "neon_red": "#ff3038"}


def sign(text, p, ry, high, mat, frame=None, light=2.2, upright=False):
    """Words of neon tubes on a dark board. p is the middle of its foot, on the wall."""
    def draw(m):
        with m.at(*p, ry=ry):
            if upright:
                lines = [[(x, y - i * high * 1.35) for x, y in one] for i, c in enumerate(text) for one in strokes(c, high, 0, 0)]
                w, low, top = high * .62, -(len(text) - 1) * high * 1.35 - high * .35, high * 1.35
            else:
                lines = strokes(text, high)
                w, low, top = max(abs(x) for one in lines for x, _ in one) + high * .35, -high * .35, high * 1.35
            with m.at(0, low, .09):
                m.box((w * 2, top - low, .14), M, skip="-z")
            for one in lines:
                m.tube([(x, y, .24) for x, y in one], high * .045, mat, sides=6)
            if frame:
                q = [(-w + .08, low + .08, .2), (w - .08, low + .08, .2), (w - .08, top - .08, .2), (-w + .08, top - .08, .2)]
                m.tube(q + [q[0]], .035, frame, sides=5)
    k.look(draw)
    if light:
        n = yaw(ry) @ vec(0, 0, 1.3)
        lamp(p[0] + n[0], p[1] + high * .5, p[2] + n[2], HEX[mat], light)


def tube(points, mat, r=.04):
    k.look(lambda m: m.tube(points, r, mat, sides=6))


# --- The middle: a ring of a deck, high over the crossing, with a light in its eye ---
for x0, x1, z0, z1 in ((-7.5, -3.6, -7.5, 7.5), (3.6, 7.5, -7.5, 7.5), (-3.6, 3.6, 3.6, 7.5), (-3.6, 3.6, -7.5, -3.6)):
    k.box(x0, x1, DECK - .35, DECK, z0, z1, M, top=D, once=True)
for x in (-7.0, 7.0):
    for z in (-7.0, 7.0):
        k.column(x, z, .32, 0, DECK - .35, W, 8, once=True)
for y, mat in ((DECK - .18, "glow_pink"),):
    k.look(lambda m: [m.beam(a, b, .05, .07, mat) for a, b in (((-7.53, y, 7.53), (7.53, y, 7.53)), ((7.53, y, 7.53), (7.53, y, 0)), ((-7.53, y, 7.53), (-7.53, y, 0)))])
    k.look(lambda m: [m.beam(a, b, .05, .07, "glow_cyan") for a, b in (((-3.57, y, 3.57), (3.57, y, 3.57)), ((3.57, y, 3.57), (3.57, y, 0)), ((-3.57, y, 3.57), (-3.57, y, 0)))])
k.ramp(-5.6, 0, 12.0, 3.0, DECK, 9.0, D, steps=.25, side=W)
k.box(1.0, 5.4, DECK, DECK + 1.1, 6.9, 7.1, M)
k.box(-7.5, -7.3, DECK, DECK + 1.1, -3.0, 3.0, M)
# A low stage below the eye, with a pyramid of light lines over it.
k.column(0, 0, 2.7, 0, .35, M, 8, once=True)


def holo(m):
    y0, y1, r = 1.5, 4.6, 1.25
    foot = [(r * math.cos(a), y0, r * math.sin(a)) for a in (math.pi * (i / 2 + .25) for i in range(4))]
    for i in range(4):
        m.beam(foot[i], foot[(i + 1) % 4], .035, .035, "glow_cyan")
        m.beam(foot[i], (0, y1, 0), .035, .035, "glow_violet")
    for t in (.33, .66):
        ring = [tuple(np.array(f) * (1 - t) + vec(0, y1, 0) * t) for f in foot]
        for i in range(4):
            m.beam(ring[i], ring[(i + 1) % 4], .02, .02, "glow_cyan")
k.look(holo, once=True)
lamp(.01, 2.6, .01, "#7fb8ff", 1.6, 9.0)

# --- On the right: a house with shops below and a roof to walk on, and an alley behind it ---
k.box(10.6, 16.4, 0, DECK, 4.0, 20.0, W, top=D)
k.box(7.5, 10.6, DECK - .3, DECK, 4.6, 7.2, M, top=D)
k.box(12.4, 16.4, DECK, 8.6, 12.4, 17.4, H, top=D)
k.ramp(19.2, 0, 11.4, 3.6, DECK, 9.6, D, steps=.25, side=W, ry=180)
k.box(16.4, 21.0, DECK - .3, DECK, 16.2, 19.2, M, top=D)
k.box(10.6, 10.8, DECK, DECK + 1.1, 8.2, 11.6, M)
for z, mat in ((6.0, "neon_warm"), (10.0, "neon_screen"), (14.0, "neon_warm"), (18.0, "neon_warm")):
    def shop(m, z=z, mat=mat):
        with m.at(10.6, 0, z, ry=-90):
            m.quad((-1.5, .5, .006), (1.5, .5, .006), (1.5, 2.6, .006), (-1.5, 2.6, .006), mat if mat != "neon_warm" or z != 14.0 else U)
            for x in (-.5, .5):
                m.quad((x - .03, .5, .012), (x + .03, .5, .012), (x + .03, 2.6, .012), (x - .03, 2.6, .012), M)
        with m.at(10.6, 2.75, z, ry=-90):
            m.face([(-1.7, .55, 0), (-1.7, .1, .9), (1.7, .1, .9), (1.7, .55, 0)], C)
            m.face([(-1.7, .55, 0), (1.7, .55, 0), (1.7, .1, .9), (-1.7, .1, .9)], C)
    k.look(shop)
    lamp(9.4, 1.7, z, "#ffb878" if mat == "neon_warm" else "#3ee6d8", 1.1, 5.0) if z != 14.0 else None
sign("RAMEN", (10.6, 4.25, 15.4), -90, .85, "glow_pink", "glow_cyan")
sign("ARCADE", (12.4, 6.4, 14.9), -90, .72, "glow_cyan", "glow_pink", 1.6)
sign("BAR", (16.4, 3.0, 7.0), 90, .62, "neon_orange", None, 1.8, upright=True)

# --- On the left: a covered market, open on two sides ---
k.box(-X, -11.4, DECK - .35, DECK, 5.0, 19.0, M, top=D, skip="-x")
for z in (5.5, 9.8, 14.2, 18.5):
    k.box(-12.1, -11.5, 0, DECK - .35, z - .3, z + .3, W)
for z in (7.6, 12.0, 16.4):
    k.box(-19.8, -17.0, 0, 1.1, z - .9, z + .9, C)

    def stall(m, z=z):
        m.beam((-19.6, 2.5, z), (-17.2, 2.5, z), .9, .05, "glow_violet" if z == 12.0 else "neon_warm")
        for x in (-19.7, -17.1):
            m.beam((x, 1.1, z + .7), (x, 3.65, z + .7), .05, .05, M)
    k.look(stall)
k.box(-15.0, -14.6, 0, 2.7, 9.0, 14.6, U)
k.ramp(-13.8, 0, 23.4, 3.2, DECK, 8.8, D, steps=.25, side=W)
k.box(-11.6, -11.4, DECK, DECK + 1.1, 6.0, 11.0, M)
k.box(-X, -18.0, DECK, 6.6, 10.0, 14.0, H, top=D, skip="-x")
sign("MARKET", (-11.4, 4.15, 15.0), 90, .7, "glow_violet", None, 2.0)
tube([(-11.38, DECK - .18, 5.0), (-11.38, DECK - .18, 19.0)], "glow_violet")
lamp(-16.0, 2.4, 12.0, "#9a5cff", 1.6)

# --- Red's end: the hotel ---
k.box(-6.0, 6.0, 0, 8.4, 26.6, Z, H, top=D, skip="+z")
k.box(-3.0, 3.0, 2.9, 3.2, 24.6, 26.6, M)
k.box(-2.0, 2.0, 0, .3, 22.4, 26.0, M, top=D)
k.look(lambda m: m.quad((1.3, 0, 26.594), (-1.3, 0, 26.594), (-1.3, 2.6, 26.594), (1.3, 2.6, 26.594), "neon_warm"))
sign("HOTEL", (0, 4.2, 26.6), 180, 1.15, "neon_red", "neon_red", 2.8)
sign("2045", (-5.6, 7.8, 26.6), 180, .55, "neon_orange", None, 0, upright=True)
tube([(-6.02, 8.4, 26.56), (6.02, 8.4, 26.56)], "neon_red")
lamp(0, 2.0, 24.6, "#ffb878", 1.2, 6.0)


# --- Cover in the streets ---
def machine(x, z, ry, mat):
    """Sells something cold."""
    k.box(x - .6, x + .6, 0, 2.0, z - .45, z + .45, M, ry=ry)

    def front(m):
        with m.at(x, 0, z, ry=ry):
            m.quad((-.48, .5, .456), (.3, .5, .456), (.3, 1.85, .456), (-.48, 1.85, .456), mat)
            for i in range(3):
                for j in range(4):
                    m.quad((-.42 + j * .18, .62 + i * .42, .462), (-.32 + j * .18, .62 + i * .42, .462), (-.32 + j * .18, .88 + i * .42, .462), (-.42 + j * .18, .88 + i * .42, .462), ("glow_pink", "neon_orange", "glow_violet", C)[(i + j) % 4], .8)
    k.look(front)
    n = yaw(ry) @ vec(0, 0, 1.0)
    lamp(x + n[0], 1.2, z + n[2], "#3ee6d8", .9, 4.0)
machine(8.0, 24.6, 200, "neon_screen")
machine(-8.9, 9.4, 90, "neon_screen")
for x, z, w, h, ry in ((2.6, 11.6, 1.8, 1.3, 15), (5.6, 16.0, 1.6, 1.3, -20), (-1.8, 17.2, 2.0, 1.2, 8), (-8.6, 15.8, 1.5, 1.4, 30), (13.6, 23.4, 2.0, 1.4, -12), (19.6, 24.6, 1.6, 1.3, 20), (-19.6, 23.6, 1.8, 1.4, 5), (9.0, 1.2, 1.5, 1.3, 10)):
    k.box(x - w / 2, x + w / 2, 0, h, z - w / 2, z + w / 2, C, ry=ry)
k.box(13.2, 14.8, DECK, DECK + 1.2, 6.0, 8.0, U)
k.launch_ramp(17.6, 27.4, 90, M, 3.0, 3.0, trim="glow_pink")
# Lanterns on wires across the street.
for z in (11.0, 18.0):
    a, b = vec(-11.4, 5.4, z), vec(10.6, 5.6, z - 1.5)
    path = [a + (b - a) * t - UP * 1.1 * math.sin(math.pi * t) for t in np.linspace(0, 1, 13)]

    def wire(m, path=path):
        m.tube(path, .015, M, sides=4)
        for i, p in enumerate(path[1:-1]):
            with m.at(p[0], p[1] - .42, p[2]):
                m.lathe([(.05, 0), (.17, .1), (.2, .2), (.17, .3), (.05, .4)], ("neon_orange", "neon_red")[i % 2], .75, 8)
    k.look(wire)
for x, y, z in ((9.0, 13.5, 2.0), (-8.0, 15.0, 20.0)):
    k.box(x - 1.1, x + 1.1, y, y + .6, z - 1.1, z + 1.1, M)
    tube([(x - 1.12, y + .3, z - 1.12), (x + 1.12, y + .3, z - 1.12), (x + 1.12, y + .3, z + 1.12), (x - 1.12, y + .3, z + 1.12), (x - 1.12, y + .3, z - 1.12)], "glow_cyan", .035)

# --- The city around it, and the sun behind ---
far = Model((400.0, 400.0))
rng = np.random.default_rng(8)
for ring, (near, count, low, high) in enumerate(((44, 26, 14, 34), (80, 34, 24, 62), (130, 40, 36, 96))):
    for i in range(count):
        a = 2 * math.pi * (i + rng.uniform(-.3, .3)) / count
        x, z = math.cos(a) * near * 1.05, math.sin(a) * near * 1.15
        h = rng.uniform(low, high) * (.45 if x < 0 and abs(z) < near * .42 else 1.0)
        w = rng.uniform(7, 13) * (1 + ring * .35)
        with far.at(x, -8, z, ry=round(rng.uniform(0, 4)) * 90):
            far.box((w, h + 8, w * rng.uniform(.7, 1.2)), "night_tower", .75 + .1 * ring, skip="-y")
            if rng.random() < .3:
                far.beam((0, h + 8, 0), (0, h + 8 + rng.uniform(4, 12), 0), .3, .3, "neon_red")
far.quad((-420, -120, 210), (-420, -120, -210), (-420, 300, -210), (-420, 300, 210), "evening_sun", uvs=[(0, 1), (1, 1), (1, 0), (0, 0)])
far.save("afterglow_skyline")
k.more_nodes = "".join(lights)

k.write(start=(0, .3, 23.6), spawns=[(-8.6, 0, 27.6), (10.4, 0, 27.6), (20.0, 0, 21.6), (18.6, 0, 3.4), (-20.6, 0, 14.2), (-20.4, 0, 27.6), (14.4, DECK, 10.2), (-16.0, DECK, 8.0)],
        home=[(-8.6, 0, 27.6), (8.6, 0, 27.6), (-4.0, 0, 24.0), (4.4, 0, 24.0)], hills=[(0, .35, 0), (13.6, DECK, 9.8), (0, 0, 14.4), (-13.6, DECK, -9.8), (0, 0, -14.4)],
        flag=(0, .3, 24.0), half=(X + 1, Z + 1), looks=("afterglow_skyline",),
        targets=[((0, .01, 14.0), 1, ""), ((3.0, .01, 9.5), 1, "strafes = true\n"), ((5.5, DECK + .01, 0), 2, "rotation_degrees = Vector3(0, 180, 0)\n")])
