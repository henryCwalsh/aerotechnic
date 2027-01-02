"""The map Monolith: a sanctuary of white quartz over the sea. Fluted columns, round arches,
pediments with laurel in gold, and in the middle a temple gate that is still the landmark.
Red's end is trimmed with jasper, and blue's with lapis.

The patterns in the stone come from greek_art.py, which has to run only once.
"""
from greek_parts import *

GRAIN = {"grain": "world/atmosphere/grain.png"}
pattern = lambda name: {**GRAIN, "inlay": f"models/maps/textures/greek_{name}.png"}
WHITE = dict(base="#c3bcb0", deep="#a2adb2", vein="#766c64", cloudy=0.55, sparkle=0.6)
JASPER = dict(base="#9c3322", deep="#6e1f18", vein="#d9a08a", veins=0.2, vein_share=0.5, cloudy=0.8, rough=0.24, sparkle=0.5)
LAPIS = dict(base="#1d3f9a", deep="#10256a", vein="#8fa6cf", veins=0.2, vein_share=0.45, cloudy=0.8, rough=0.22, sparkle=0.5, flecks=0.05)
material("mono_quartz", "quartz", GRAIN, **WHITE, vein_share=0.5, rough=0.34)
material("mono_blocks", "quartz", GRAIN, **{**WHITE, "base": "#bcb3a4", "deep": "#a3a5a1"}, vein_share=0.5, joints=(1.6, 0.8), joint_dark=0.24, blocks=1.0, rough=0.5)
material("mono_floor", "quartz", GRAIN, **{**WHITE, "base": "#a89f90", "deep": "#95999a"}, vein_share=0.6, joints=(1.25, 1.25), joint_dark=0.22, blocks=1.0, checker=0.13, rough=0.2)
material("mono_smoke", "quartz", GRAIN, base="#8d8178", deep="#645c5a", vein="#d8cfc4", veins=0.16, vein_share=0.7, cloudy=0.8, rough=0.26, sparkle=0.9)
material("mono_red", "quartz", GRAIN, **JASPER)
material("mono_blue", "quartz", GRAIN, **LAPIS)
for name, art in (("band", "meander"), ("laurel", "laurel")):
    material(f"mono_{name}_red", "quartz", pattern(art), **JASPER)
    material(f"mono_{name}_blue", "quartz", pattern(art), **LAPIS)
material("mono_key", "quartz", pattern("meander"), **WHITE, vein_share=0.4, rough=0.3, inlay_color="#b98a3c")
material("mono_star", "quartz", pattern("star"), **{**WHITE, "base": "#e0dcd2"}, vein_share=0.4, rough=0.18, inlay_color="#b98a3c")
material("mono_gold", "quartz", GRAIN, base="#d9a242", deep="#c48a30", vein="#e8c070", vein_share=0.2, cloudy=0.4, rough=0.3, sparkle=0.3)
material("mono_bronze", "plain", GRAIN, base="#6d4a2c", high="#6d4a2c", cloudy=0.25, rough=0.38, metal=0.6)
material("mono_tile", "plain", GRAIN, base="#b5573a", high="#b5573a", cloudy=0.30, rough=0.85)
material("mono_clay", "plain", GRAIN, base="#bd6238", high="#bd6238", cloudy=0.16, rough=0.5)
material("mono_ink", "plain", GRAIN, base="#1d1a1a", high="#1d1a1a", cloudy=0.1, rough=0.3)
material("mono_band_clay", "quartz", pattern("meander"), base="#bd6238", deep="#a5502c", vein="#a5502c", cloudy=0.3, rough=0.5, sparkle=0.0, inlay_color="#1d1a1a", inlay_metal=0.0)
material("mono_crystal", "quartz", GRAIN, base="#eef4fa", deep="#9fb6d6", vein="#ffffff", veins=0.7, vein_share=0.7, cloudy=1.0, rough=0.06, sparkle=1.5)
material("mono_leaf", "swaying", GRAIN, base="#3d5a34", tip="#55743f", much=0.002, high=14.0)
material("mono_olive", "swaying", GRAIN, base="#5f6e4a", tip="#7f8a66", much=0.003, high=10.0)
material("mono_bloom", "swaying", GRAIN, base="#c22a72", tip="#e0559a", much=0.002, high=9.0)
material("mono_bark", "plain", GRAIN, base="#6b5a48", high="#6b5a48", cloudy=0.5, rough=0.95)
material("mono_flame", "flame", GRAIN)
material("mono_water", "water", GRAIN, deep="#0f5a68", ripple=0.05, speed=0.02, rough=0.03)
material("mono_sea", "water", GRAIN, deep="#0c4a78", ripple=0.10, speed=0.03, rough=0.12)
material("mono_rock", "quartz", GRAIN, base="#948874", deep="#77705f", vein="#6e6455", veins=0.05, vein_share=0.6, cloudy=1.0, rough=0.95, sparkle=0.0)
material("mono_hill", "quartz", GRAIN, base="#5c6a38", deep="#837a4a", vein="#35492a", veins=0.02, vein_share=0.6, cloudy=1.0, rough=1.0, sparkle=0.0)
mood("monolith", exposure=0.92, zenith="#2e6fc2", horizon="#d6e6ea", below="#5f93b3", haze=0.34, clouds=0.24, cloud_color="#ffffff", sun_glow="#fff0cc", sun_glow_strength=0.35,
     sun_side=-72.0, sun_height=46.0, sun_color="#ffedcf", sun_energy=1.6, sky_light=1.1, fog=0.07, fog_color="#bcd8e6", lamp_color="#ffe8cb", lamp_energy=2.2, lamp_bars=False,
     shadow_tint="#7e7f84", bright_tint="#85807a", contrast=1.06, saturation=1.08, motes=50, mote_color="#fff2d0", bloom=0.4, ambience="open_wind", ambience_volume=-22.0)

k = Sanctuary("Monolith", swap=SWAP, sounds=dict.fromkeys((GOLD, BRONZE), "Color(0.45, 0.6, 0.7, 1)"))
X, Z = 23.0, 31.0
LOW, TOP = 7.0, 13.0    # The outer wall, and the colonnade on it.
DECK = 4.0
Q = QUARTZ


def steps(x, z, half, low, count=3, rise=.2, tread=.3, y=0.0, once=True):
    """Steps all around a floor of half[0] by half[1]. They touch the slope that is solid."""
    a, b = half
    high, out = count * rise, count * tread
    points = [(sx * p, h, sz * q) for p, q, h in ((a + out, b + out, 0), (a, b, high)) for sx in (-1, 1) for sz in (-1, 1)]

    def draw(m):
        for i in range(1, count + 1):
            e = (count - i) * tread
            with m.at(0, (i - 1) * rise, 0):
                m.box(((a + e) * 2, rise, (b + e) * 2), low if i < count else Q, 1.0 - .05 * (count - i), .012, top="mono_floor" if i == count else None, skip="-y")
    k.hull(points, draw, (x, y, z), once=once)


# --- The ground, and what is laid into it ---
k.box(-X - 1, X + 1, -1, 0, -Z - 1, Z + 1, "mono_floor", bevel=0, skip="+x-x-y+z-z", once=True)


def ground(m):
    for s in (-1, 1):  # A way of meanders from the home to the gate.
        floor_band(m, (s * 1.7, 21.6), (s * 1.7, 11.5), .55)
    # A border along the walls.
    for a, b in (((X - .9, Z - .9), (X - .9, 20.6)), ((-X + .9, 4.4), (-X + .9, 18.6)), ((-X + .9, 22.2), (-X + .9, Z - .9)), ((-X + 1.2, Z - .9), (-5.2, Z - .9)), ((5.2, Z - .9), (X - 1.2, Z - .9))):
        floor_band(m, a, b, .5, mat=KEY)
k.look(ground)


def pool(x0, x1, z0, z1):
    """Still water, a centimetre deep and as solid as the floor."""
    def draw(m):
        m.quad((x0, .008, z1), (x1, .008, z1), (x1, .008, z0), (x0, .008, z0), "mono_water")
        for a, b in (((x0 - .25, z1 + .5), (x0 - .25, z0 - .5)), ((x1 + .25, z0 - .5), (x1 + .25, z1 + .5)), ((x1, z1 + .25), (x0, z1 + .25)), ((x0, z0 - .25), (x1, z0 - .25))):
            floor_band(m, b, a, .5, .01)
    k.look(draw)
pool(10.1, 13.0, -7.0, 5.9)

# --- The gate in the middle: a temple that is open to the sky between its two fronts ---
FLOOR, HEAD, BEAM = .6, 12.0, 14.4
steps(0, 0, (8.4, 10.4), "mono_smoke")
k.look(lambda m: m.face([(x * 3.3, FLOOR + .006, z * 3.3) for x, z in ring(1, 64)], "mono_star", uvs=[(.5 + x / 2, .5 - z / 2) for x, z in ring(1, 64)]), once=True)
for x, z in ((-7.2, 9.2), (-3.4, 9.2), (3.4, 9.2), (7.2, 9.2), (7.2, 5.5), (7.2, 1.84), (7.2, -1.84), (7.2, -5.5)):
    column(k, x, z, .8, FLOOR, HEAD, rows=7)
entablature(k, -7.95, 7.95, 8.45, 9.95, HEAD, BEAM, "+z-z", .38, guttae=True)
entablature(k, 6.45, 7.95, -8.45, 8.45, HEAD, BEAM, "+x-x", .38, guttae=True, skip="+z-z")
gable(k, 0, BEAM, 8.25, 0, 8.35, 2.7, 4.2)


def porch(m):  # The ceiling behind the front, in coffers.
    for i in range(6):
        for j in range(2):
            with m.at(-6.2 + i * 2.48, BEAM, 6.72 + j * 1.1):
                m.quad((-.95, -.006, -.4), (.95, -.006, -.4), (.95, -.006, .4), (-.95, -.006, .4), TEAM)
                with m.at(0, 0, 0, basis=turn((1, 0, 0), 90)):
                    rosette(m, 0, 0, .008, .34)
k.look(porch)
# Two long walls make a street through it, with an arch in each, and windows above.
IN, OUT = 3.6, 4.4
for s in (-1, 1):
    k.wall((s * 4.0, 6.4), (s * 4.0, 0), HEAD, .8, "mono_blocks", [(2.6, 2.0, 7.4, "round")], y0=DECK, arch_steps=10)
k.wall((4.0, 6.4), (4.0, -6.4), DECK, .8, "mono_blocks", [(6.4, 2.6, 3.4, "round")], y0=FLOOR, arch_steps=12)


def street(m):
    for s in (-1, 1):  # Seen from both sides, on both halves.
        for x, ry in ((s * IN, -90 * s), (s * OUT, 90 * s)):
            with m.at(x, 0, 3.2, ry=ry):
                w = 3.2
                band(m, -w, w, HEAD - 1.5, HEAD - .8, .012)
                for y, h, o, mat in ((HEAD - .8, .1, .06, GOLD), (HEAD - 1.6, .1, .06, GOLD), (HEAD - .5, .5, .16, Q)):
                    with m.at(0, y, o / 2):
                        m.box((w * 2, h, o), mat, skip="-z")
                with m.at(-.6 * ry / 90, 0, 0):
                    archivolt(m, 2.0, 7.4, 0, broad=.26, y0=DECK)
        # The ends of the walls are pillars of their own.
        for z in (6.4,):
            with m.at(s * 4.0, 0, z):
                for y, h in ((HEAD - .55, .55), (DECK + .02, .3)):
                    with m.at(0, y, .05):
                        m.box((1.0, h, .1), Q, 1.0, .01, skip="-z")
                m.quad((-.26, DECK + .6, .01), (.26, DECK + .6, .01), (.26, HEAD - .9, .01), (-.26, HEAD - .9, .01), TEAM)
                for i in range(6):
                    leaf_flat(m, 0, DECK + 1.1 + i * .95, .012, math.pi / 2 + .6, .55, .11)
                    leaf_flat(m, 0, DECK + 1.1 + i * .95, .012, math.pi / 2 - .6, .55, .11)
k.look(street)


def low_arch(m):
    for x, ry in ((IN, -90), (OUT, 90)):
        with m.at(x, 0, 0, ry=ry):
            archivolt(m, 2.6, 3.4, 0, broad=.3 if x == OUT else .17, y0=FLOOR, key=x == OUT)
            for a, b in ((-6.4, -1.75), (1.75, 6.4)):
                with m.at((a + b) / 2, FLOOR, .04):
                    m.box((b - a, .75, .08), "mono_smoke", 1.0, .01, skip="-z-y")
                band(m, a, b, FLOOR + .85, FLOOR + 1.3, .01, KEY)
k.look(low_arch)
# A floor in each porch and a gallery along each wall, so the bridges lead from deck to deck.
k.box(-4.4, 8.4, DECK - .4, DECK, 6.4, 8.25, Q, top="mono_floor", bevel=.02)
k.box(2.2, IN, DECK - .4, DECK, -6.4, 6.4, Q, top="mono_floor", bevel=.02, skip="+x+z-z")


def edges(m):
    for x, z, ry, w in ((2.0, 8.25, 0, 12.8), (0, 6.4, 180, 4.4), (-4.4, 7.32, -90, 1.85), (2.2, 0, -90, 12.8)):
        with m.at(x, 0, z, ry=ry):
            band(m, -w / 2, w / 2, DECK - .36, DECK - .04, .006)
k.look(edges)
for z in (-4.6, -1.9, 1.9, 4.6):  # Brackets below the gallery.
    k.look(lambda m, z=z: m.prism([(2.35, DECK - .4), (2.5, DECK - .7), (3.1, DECK - .82), (3.6, DECK - 1.25), (3.6, DECK - .4)], z - .14, z + .14, Q))

# --- The bridge from the deck, over the water ---
k.wall((14.0, 7.35), (8.4, 7.35), DECK - .4, 1.7, "mono_blocks", [(2.8, 4.7, 3.25, "round")], arch_steps=14)
k.box(8.4, 14.0, DECK - .4, DECK, 6.5, 8.2, Q, top="mono_floor", skip="-x+x")


def bridge(m):
    for z, ry in ((8.2, 0), (6.5, 180)):
        with m.at(11.2, 0, z, ry=ry):
            archivolt(m, 4.7, 3.25, 0, broad=.3, stones=17)
            band(m, -2.8, 2.8, DECK - .36, DECK - .04, .006)
k.look(bridge)

# --- A wall with a round gate, across the lane on each side ---
GATE, T = 16.5, .6
k.wall((-9.5, GATE), (9.5, GATE), 7.2, T * 2, "mono_blocks", [(9.5, 5.6, 6.1, "round")], arch_steps=18)
entablature(k, -9.5, 9.5, GATE - T, GATE + T, 7.2, 9.0, "+x-x+z-z", .3, guttae=True)
for side in (-1, 1):
    for x in (-8.75, -3.95, 3.95, 8.75):
        column(k, x, GATE + side * (T + .05), .42, 0, 7.2, flutes=18, ry=0 if side > 0 else 180)


def gate(m):
    for side in (-1, 1):
        with m.at(0, 0, GATE + side * T, ry=0 if side > 0 else 180):
            archivolt(m, 5.6, 6.1, 0, broad=.5, stones=19, thick=.09)
            for s in (-1, 1):
                with m.at(s * 6.35, 0, 0):
                    with m.at(0, 0, .05):
                        m.box((3.8, .9, .1), "mono_smoke", 1.0, .01, skip="-z-y")
                    band(m, -1.9, 1.9, .98, 1.5, .012)
                    # A blind arch with a field of stone in the colour of the team.
                    pts = [(-1.15, 2.0), (1.15, 2.0)] + [(1.15 * math.cos(a), 4.55 + 1.15 * math.sin(a)) for a in np.linspace(0, math.pi, 17)]
                    m.face([(x, y, .008) for x, y in pts], TEAM)
                    archivolt(m, 2.3, 5.7, 0, broad=.24, y0=2.0)
                    with m.at(0, 1.86, .07):
                        m.box((3.0, .14, .14), Q, 1.0, .01, skip="-z")
                    wreath(m, 0, 4.35, .01, .68, 13)
                    rosette(m, 0, 4.35, .012, .3, 12)
                    for e in (-1, 1):
                        for i in range(4):
                            leaf_flat(m, 0, 2.35 + i * .27, .012, math.pi / 2 - e * .75, .5 - .04 * i, .09)
k.look(gate)


def gate_top(m):
    for x in (-9.2, 9.2):
        palmette(m, x, 9.0, GATE, .9)
    for x in np.linspace(-7.6, 7.6, 11):
        palmette(m, x, 9.0, GATE + T + .1, .42)
        palmette(m, x, 9.0, GATE - T - .1, .42)
k.look(gate_top)
for x in (-6.35, 6.35):
    jar(k, x, GATE + 1.15, 1.35, ry=90)
    jar(k, x, GATE - 1.15, 1.35, ry=90)

# --- On the left: a hall of columns, close enough to hide behind, open enough to see through ---
HALL = (5.0, 7.9, 10.8, 13.7)
for z in HALL:
    k.box(-16.6, -15.2, 0, 7.2, z - .36, z + .36, "mono_blocks", bevel=.02, skip="+y")
    column(k, -14.95, z, .46, 0, 7.2, flutes=18, ry=90)

    def pier(m, z=z):
        for zz, ry in ((z + .36, 0), (z - .36, 180)):
            with m.at(-15.95, 0, zz, ry=ry):
                with m.at(.0, 0, .03):
                    m.box((1.3, .8, .06), "mono_smoke", skip="-z-y")
                    with m.at(0, 6.75, 0):
                        m.box((1.34, .45, .1), Q, 1.0, .01, skip="-z")
                band(m, -.6, .6, 6.25, 6.7, .008)
        with m.at(-16.6, 0, z, ry=-90):
            with m.at(0, 6.75, .04):
                m.box((.86, .45, .08), Q, skip="-z")
            m.quad((-.22, 1.0, .008), (.22, 1.0, .008), (.22, 6.1, .008), (-.22, 6.1, .008), TEAM)
    k.look(pier)
entablature(k, -16.7, -14.45, 4.3, 14.4, 7.2, 9.5, "+x-x+z-z", .35, guttae=True)
k.look(lambda m: [palmette(m, x, 9.5, z, .8) for x in (-16.8, -14.35) for z in (4.2, 14.5)])

# --- The long deck on the right, on round arches ---
PIERS = (-3.45, -.85, 3.25, 7.35, 11.45, 15.55, 19.45)
ARCHES = [(20 - (a + b) / 2, min(3.0, b - a - 1.0), 3.0, "round") for a, b in zip(PIERS, PIERS[1:])]
k.wall((14.35, 20.0), (14.35, -4.0), DECK - .55, .7, "mono_blocks", ARCHES, arch_steps=12)
k.wall((14.7, -3.65), (X, -3.65), DECK - .55, .7, "mono_blocks", [(2.3, 3.0, 3.0, "round"), (6.1, 3.0, 3.0, "round")], arch_steps=12)
k.box(14.0, X, DECK - .55, DECK, -4.0, 20.0, Q, top="mono_floor", skip="+x")


def arcade(m):
    with m.at(14.0, 0, 8.0, ry=-90):
        for at, wide, high, _ in ARCHES:
            with m.at(12.0 - at, 0, 0):
                archivolt(m, wide, high, 0, broad=.24, stones=11)
        for z in PIERS[1:-1]:
            if z != 7.35:
                rosette(m, z - 8.0, 2.95, .01, .24, 8)
        band(m, -12, 12, DECK - .47, DECK - .08, .008)
        for y in (DECK - .05, DECK - .55):
            with m.at(0, y, .05):
                m.box((24.2, .07, .10), Q, 1.0, .01, skip="-z")
    with m.at(18.85, 0, -4.0, ry=180):
        for x in (1.85, -1.95):
            with m.at(x, 0, 0):
                archivolt(m, 3.0, 3.0, 0, broad=.24, stones=11)
        band(m, -4.15, 4.85, DECK - .47, DECK - .08, .008)
    with m.at(18.5, 0, 20.0):
        band(m, -4.5, 4.5, DECK - .47, DECK - .08, .008)
    for z in PIERS[1:-1]:  # Beams below the deck.
        with m.at(18.85, DECK - .77, z):
            m.box((8.3, .22, .5), Q, .95, .01, skip="+y")
    for z in (.9, 5.3, 9.4, 13.5, 17.5):
        for x in (16.3, 18.9, 21.4):
            m.quad((x - .95, DECK - .556, z - 1.2), (x + .95, DECK - .556, z - 1.2), (x + .95, DECK - .556, z + 1.2), (x - .95, DECK - .556, z + 1.2), TEAM)
            with m.at(x, DECK - .56, z, basis=turn((1, 0, 0), 90)):
                rosette(m, 0, 0, 0, .5, 12)
k.look(arcade)
for z0, z1 in ((2.0, 6.6), (14.0, 18.6)):  # Two walls below it, each with a niche on both sides.
    k.box(17.6, 18.8, 0, DECK - .55, z0, z1, "mono_blocks", skip="+y")

    def niche(m, z=(z0 + z1) / 2):
        for x, ry in ((18.8, 90), (17.6, -90)):
            with m.at(x, 0, z, ry=ry):
                with m.at(0, 0, .04):
                    m.box((4.6, .5, .08), "mono_smoke", skip="-z-y")
                m.face([(a, b, .008) for a, b in [(-.8, .8), (.8, .8)] + [(.8 * math.cos(t), 2.0 + .8 * math.sin(t)) for t in np.linspace(0, math.pi, 13)]], TEAM)
                archivolt(m, 1.6, 2.8, 0, broad=.2, stones=9, y0=.8)
                wreath(m, 0, 1.9, .01, .46, 10)
                for s in (-1, 1):
                    band(m, s * 1.65 - .55, s * 1.65 + .55, 2.5, 2.9, .008)
    k.look(niche)
k.ramp(18.5, 0, 25.0, 5.0, DECK, 10.0, Q, steps=.2, side="mono_blocks")
for x, z in ((16.2, 29.6), (20.8, 29.6)):  # Jars at the foot of the stairs.
    k.box(x - .45, x + .45, 0, .8, z + .55, z + 1.4, "mono_smoke", skip="-y")
    jar(k, x, z + .97, 1.15, .8)
# A small temple on the deck that looks at the large one.
POST = (3.55, 5.85, 8.85, 11.6, 14.4)
for z in POST:
    column(k, 14.75, z, .36, DECK, 8.4, "ionic", ry=90, flutes=18, parts=2)
for z in (3.55, 14.4):
    for x in (18.3, 21.9):
        column(k, x, z, .36, DECK, 8.4, "ionic", flutes=18, parts=2)
entablature(k, 14.2, X, 3.0, 15.0, 8.4, 9.9, "-x+z-z", .3, skip="+x")
gable(k, 18.55, 9.9, 9.0, -90, 6.3, 2.0, 9.3, tiles=True)


def ceiling(m):
    for i in range(3):
        for j in range(4):
            with m.at(16.1 + i * 2.5, 8.4, 4.9 + j * 2.75, basis=turn((1, 0, 0), 90)):
                m.quad((-1, -1.1, .006), (1, -1.1, .006), (1, 1.1, .006), (-1, 1.1, .006), TEAM)
                rosette(m, 0, 0, .008, .55, 12)
k.look(ceiling)
for z0, z1 in ((9.45, 11.1), (12.15, 13.9)):  # Low walls between its columns.
    k.box(14.55, 14.95, DECK, DECK + 1.05, z0, z1, Q, bevel=.03, skip="-y")

    def rail(m, z=(z0 + z1) / 2, w=(z1 - z0) / 2 - .08):
        for x, ry in ((14.55, -90), (14.95, 90)):
            with m.at(x, 0, z, ry=ry):
                band(m, -w, w, DECK + .28, DECK + .78, .008)
    k.look(rail)


def altar(k, x, z, wide, high, deep, y=0.0, ry=0.0, mat=BAND):
    """A block with a foot, a lid and a pattern around it."""
    with_lid = .16
    k.box(x - wide / 2, x + wide / 2, y, y + high, z - deep / 2, z + deep / 2, Q, ry=ry, skip="-y")

    def draw(m):
        with m.at(x, y, z, ry=ry):
            for a, w, d in ((0, wide, deep), (90, deep, wide), (180, wide, deep), (270, deep, wide)):
                with m.at(ry=a):
                    with m.at(0, 0, d / 2):
                        for h, t, o in ((0, .2, .07), (high - with_lid, with_lid - .03, .08)):
                            with m.at(0, h, o / 2):
                                m.box((w + o * 2, t, o), "mono_smoke" if h == 0 else Q, 1.0, .01, skip="-z")
                        band(m, -w / 2 + .05, w / 2 - .05, high * .42 - .05, high * .42 + min(.5, high * .4) - .05, .008, mat)
    k.look(draw)
altar(k, 17.8, -1.35, 2.4, 1.3, .7, DECK)

# --- The home: a round temple for the flag, and things to hide behind ---
HX, HZ = 0.0, 26.3
k.hull([(a * r, y, b * r) for r, y in ((4.45, 0), (3.55, .6)) for a, b in ring(1, 20)],
       lambda m: [m.lathe([(3.55 + (2 - i) * .3, i * .2), (3.55 + (2 - i) * .3, i * .2 + .2)], "mono_smoke" if i < 2 else Q, 1.0, 48, caps=False) for i in range(3)]
       + [m.face([(a * (3.55 + (2 - i) * .3), i * .2 + .2, b * (3.55 + (2 - i) * .3)) for a, b in ring(1, 48)], ("mono_smoke", "mono_smoke", "mono_floor")[i]) for i in range(3)]
       + [m.face([(a * 2.3, .606, b * 2.3) for a, b in ring(1, 48)], "mono_star", uvs=[(.5 + a / 2, .5 - b / 2) for a, b in ring(1, 48)])], (HX, 0, HZ))
for a, b in ring(3.0, 8, math.pi / 8):
    column(k, HX + a, HZ + b, .27, .6, 4.9, "ionic", ry=math.degrees(math.atan2(a, b)), flutes=16, parts=2, rows=3)
for i in range(16):  # The ring on the columns.
    a0, a1 = 2 * math.pi * i / 16, 2 * math.pi * (i + 1) / 16
    k.hull([(r * math.sin(a), y, r * math.cos(a)) for a in (a0, a1) for r in (2.68, 3.4) for y in (4.9, 5.9)], None, (HX, 0, HZ))


def crown(m):
    with m.at(HX, 0, HZ):
        m.lathe([(2.68, 5.9), (2.68, 4.9), (3.33, 4.9), (3.33, 5.12), (3.36, 5.12), (3.36, 5.3), (3.42, 5.3), (3.42, 5.34), (3.33, 5.34), (3.33, 5.66), (3.6, 5.72), (3.66, 5.9), (3.3, 5.95)], Q, 1.0, 48, smooth=False, caps=False)
        for i in range(48):
            a0, a1 = 2 * math.pi * i / 48, 2 * math.pi * (i + 1) / 48
            p = lambda a, y: (3.345 * math.sin(a), y, 3.345 * math.cos(a))
            u = lambda a: a / (2 * math.pi) * 42
            m.face([p(a0, 5.34), p(a1, 5.34), p(a1, 5.66), p(a0, 5.66)], BAND, uvs=[(u(a0), 1), (u(a1), 1), (u(a1), 0), (u(a0), 0)])
        m.lathe([(3.43, 5.3), (3.45, 5.32), (3.43, 5.34)], GOLD, 1.0, 48, caps=False)
        m.lathe([(3.5, 5.9), (2.4, 6.55), (1.2, 7.1), (.28, 7.4), (.28, 7.5)], TILE_RED, 1.0, 32, caps=False)
        for i in range(32):
            a = 2 * math.pi * (i + .5) / 32
            line = [(r * math.sin(a), y + .02, r * math.cos(a)) for r, y in ((3.5, 5.9), (2.4, 6.55), (1.2, 7.1), (.28, 7.4))]
            m.tube(line, .055, TILE_RED, .88, 5, caps=False)
            with m.at(3.55 * math.sin(a), 5.9, 3.55 * math.cos(a), ry=math.degrees(a)):
                m.face([(-.12, 0, 0), (.12, 0, 0), (.1, .2, 0), (0, .3, 0), (-.1, .2, 0)], GOLD)
        m.lathe([(0, 5.9), (2.68, 5.9)], TEAM, 1.0, 32, caps=False)
        m.lathe([(.28, 7.5), (.34, 7.55), (.2, 7.65), (.1, 7.8), (.26, 8.0), (.3, 8.15), (.2, 8.35), (.0, 8.7)], GOLD, 1.0, 20, caps=False)
k.look(crown)
k.hull([(a * r, y, b * r) for a, b in ring(1, 16) for r, y in ((3.5, 5.9), (2.4, 6.55), (1.2, 7.1), (.25, 7.5))], None, (HX, 0, HZ))
k.hull([(a * .28, y, b * .28) for a, b in ring(1, 6) for y in (7.5, 8.5)], None, (HX, 0, HZ))
for x in (-6.2, 6.2):
    brazier(k, x, 22.6)
for x in (-6.6, 6.6):
    brazier(k, x, 12.9)

# The corner of an older house, with crystals in its stone.
for z0, z1, high in ((21.0, 23.1, 3.0), (23.1, 25.2, 2.2), (25.2, 27.0, 1.4)):
    k.box(-9.5, -7.9, 0, high, z0, z1, "mono_blocks", 1.0, .05, skip="-y")


def ruin(m):
    for x, ry in ((-7.9, 90), (-9.5, -90)):
        with m.at(x, 0, 24.0, ry=ry):
            for a, b in ((-3, 3),):
                with m.at(0, 0, .03):
                    m.box((6.0, .45, .06), "mono_smoke", skip="-z-y")
                band(m, -3, 3, .55, 1.05, .008, KEY)
    with m.at(-8.7, 0, 21.0, ry=180):
        band(m, -.8, .8, .55, 1.05, .008, KEY)
    crystals(m, -8.7, 2.2, 23.3, .8, 8, seed=1)
    crystals(m, -8.2, 1.4, 25.5, .5, 6, seed=2)
    crystals(m, -7.8, .0, 27.15, .55, 6, seed=3)
k.look(ruin)
altar(k, 8.3, 21.1, 1.6, 1.3, 3.0)
# A raised bed with trees, against the wall.
k.box(-X, -17.5, 0, 1.6, 19.0, 21.6, "mono_blocks", top="mono_hill", skip="-x")


def bed(m):
    own = np.random.default_rng(3)
    for x, z, ry, w in ((-20.25, 21.6, 0, 5.5), (-20.25, 19.0, 180, 5.5), (-17.5, 20.3, 90, 2.6)):
        with m.at(x, 0, z, ry=ry):
            band(m, -w / 2, w / 2, .7, 1.2, .008)
            for h, t, o in ((0, .3, .06), (1.46, .14, .08)):
                with m.at(0, h, o / 2):
                    m.box((w + o * 2, t, o), "mono_smoke" if h == 0 else Q, 1.0, .01, skip="-z")
    cypress(m, -21.9, 1.5, 20.3, 6.6, .8, own, 620)
    cypress(m, -19.7, 1.5, 20.4, 4.8, .6, own, 460)
    for x in (-20.9, -18.7, -18.0):
        leaves(m, (x, 1.72, 20.3), (.5, .28, .8), 150, .2, .05, LEAF, own)
        leaves(m, (x, 1.8, 20.3), (.5, .28, .8), 60, .1, .05, BLOOM, own)
k.look(bed)

fallen(k, -12.0, 5.6, .58, 3.6, 78)
stump(k, 9.7, 12.9, .55, 2.0)
stump(k, 12.2, 14.2, .55, 1.15)
stump(k, -11.6, 9.9, .55, 1.3)


def lost_head(m):
    with m.at(0, .1, 0, basis=turn((1, 0, .3), 14)):
        head_ionic(m, .5, 0)
k.hull([(sx * .72, y, sz * .62) for sx in (-1, 1) for sz in (-1, 1) for y in (0, .68)], lost_head, (13.1, 0, 12.5), 30)
k.look(lambda m: [crystals(m, -13.2, 0, 4.4, .5, 7, seed=5), crystals(m, 10.6, 0, 13.3, .42, 6, seed=6), crystals(m, -12.3, 0, 10.1, .36, 5, seed=7)])
# The curved ramp throws you over the hall.
k.launch_ramp(-20.2, 8.0, 0, Q, 3.2, 3.2, trim=TEAM)


def slide(m):
    line = launch_outline(3.2)
    with m.at(-20.2, 0, 8.0):
        for s in (-1, 1):
            run = 0.0
            for (d0, h0), (d1, h1) in zip(line, line[1:-1]):
                n = unit(vec(0, d0 - d1, h1 - h0)) * .008
                long = math.hypot(d0 - d1, h1 - h0)
                a, b = s * 1.3 - .2, s * 1.3 + .2
                u0, u1 = run / .58, (run + long) / .58
                m.face([vec(a, h0, d0) + n, vec(b, h0, d0) + n, vec(b, h1, d1) + n, vec(a, h1, d1) + n], BAND, uvs=[(u0, 0), (u0, 1), (u1, 1), (u1, 0)])
                run += long
k.look(slide)


# --- Two pieces of a temple that float, for the grapple ---
def island(x, y, z):
    k.box(x - 1, x + 1, y, y + 1.2, z - 1, z + 1, Q, bevel=.05)

    def draw(m):
        with m.at(x, y, z):
            for ry in range(0, 360, 90):
                with m.at(ry=ry):
                    with m.at(0, 0, 1.0):
                        band(m, -.95, .95, .3, .85, .008)
                        for h, o in ((1.02, .12), (.0, .07)):
                            with m.at(0, h, o / 2):
                                m.box((2 + o * 2, .15, o), GOLD if h else Q, 1.0, .01, skip="-z")
            crystals(m, 0, .1, 0, 1.5, 11, True, int(x), 1.0)
    k.look(draw)
island(-10.4, 14.0, 11.0)
island(14.0, 17.0, 21.0)


# --- Around it all: a wall, and on it a colonnade with the sea behind ---
def rim(ax, line, a, b, low):
    """A stretch of the outer wall from a to b: ax "x" runs along x at z = line."""
    s = 1 if line > 0 else -1
    box = lambda y0, y1, mat, out=0.0, **more: (k.box(a, b, y0, y1, *sorted((line - s * out, line + s)), mat, bevel=.0 if not out else .02, **more) if ax == "x"
                                                else k.box(*sorted((line - s * out, line + s)), y0, y1, a, b, mat, bevel=.0 if not out else .02, **more))
    box(0, low - .25, "mono_blocks", skip="-y+y")
    box(low - .25, low, Q, .14)
    box(11.5, TOP - .3, Q)
    box(TOP - .3, TOP, Q, .25)
    wide = b - a
    count = max(1, round(wide / 4.15))
    middle = (a + b) / 2

    def draw(m):
        x, z, ry = (middle, line, 180 if s > 0 else 0) if ax == "x" else (line, middle, -90 * s)
        flip = {("x", 1): -1, ("x", -1): 1, ("z", 1): 1, ("z", -1): -1}[(ax, s)]
        with m.at(x, 0, z, ry=ry):
            frieze(m, wide, 11.5, 1.2, 1.38)
            band(m, -wide / 2, wide / 2, low - .85, low - .35, .01) if low > 6 else None
            with m.at(0, 0, .05):
                m.box((wide, .9, .1), "mono_smoke", 1.0, .01, skip="-z-y") if low > 6 or ax == "x" else None
            if low < 6:
                band(m, -wide / 2, wide / 2, DECK + .22, DECK + .72, .01, KEY)
            for i in range(count + 1):
                if low > 6:
                    with m.at(-wide / 2 + wide * i / count, 0, .06):
                        m.box((.62, low - .9, .12), Q, 1.0, .01, skip="-z-y")
                        for y, h in ((0, .95), (low - 1.25, .3)):
                            with m.at(0, y, .03):
                                m.box((.76, h, .18), "mono_smoke" if y == 0 else Q, 1.0, .015, skip="-z-y")
            for i in range(count):
                c = -wide / 2 + wide * (i + .5) / count
                if low < 6 or i % 2:
                    continue
                r = min(1.15, wide / count / 2 - .75)
                with m.at(c, 0, 0):
                    m.face([(p, q, .008) for p, q in [(-r, 1.3), (r, 1.3)] + [(r * math.cos(t), 4.3 + r * math.sin(t)) for t in np.linspace(0, math.pi, 17)]], TEAM)
                    archivolt(m, r * 2, 4.3 + r, 0, broad=.22, stones=11, y0=1.3)
                    with m.at(0, 1.16, .07):
                        m.box((r * 2 + .7, .14, .14), Q, 1.0, .01, skip="-z")
                    wreath(m, 0, 4.0, .01, r * .6, 12)
                    rosette(m, 0, 4.0, .012, r * .26, 12)
                    for j in range(5):
                        for e in (-1, 1):
                            leaf_flat(m, 0, 1.55 + j * .28, .012, math.pi / 2 - e * .7, .55 - .05 * j, .1)
    k.look(draw)
    for i in range(count + 1):
        c = a + wide * i / count
        if i == 0 and (a != -X if ax == "x" else True) and a not in (-4.15,):
            continue
        x, z = (c, line + s * .5) if ax == "x" else (line + s * .5, c)
        column(k, x, z, .34, low, 11.5, sides=8, flutes=14, parts=2, rows=3)


rim("x", Z, -X, X, LOW)
rim("z", X, 20.0, Z, LOW)
rim("z", X, -4.15, 20.0, DECK + 1.05)
rim("z", -X, 4.15, Z, LOW)
for s in (-1, 1):  # Corners.
    k.box(*sorted((s * X, s * (X + 1))), 0, 11.5, Z, Z + 1, "mono_blocks", bevel=0, skip="-y")
    k.box(*sorted((s * X, s * (X + 1.0))), 11.5, TOP, Z, Z + 1.0, Q, skip="-y")
    k.look(lambda m, s=s: palmette(m, s * (X + .4), TOP, Z + .4, 1.2))

# Pink flowers that climb over the stone.
def climbers(m):
    own = np.random.default_rng(9)
    for x, y, z, sx, sy, sz, n in ((22.9, 5.05, 17.6, .4, .32, 2.0, 300), (22.85, 4.55, 18.5, .2, .6, .7, 150), (13.95, 3.5, 19.6, .22, .55, .8, 200), (13.9, 2.8, 19.9, .2, .6, .35, 110),
                                   (-22.8, 6.6, 28.6, .3, .7, 1.4, 260), (-22.8, 5.4, 29.4, .25, 1.1, .8, 200), (-9.6, 2.9, 21.6, .2, .4, .6, 110)):
        leaves(m, (x, y, z), (sx, sy, sz), n, .2, .055, LEAF, own)
        leaves(m, (x, y + .05, z), (sx * 1.15, sy * 1.05, sz * 1.05), int(n * .9), .12, .06, BLOOM, own)
k.look(climbers)

# Nobody gets between the columns on the outer wall: above the deck's sill the air over it is solid for players.
k.more_nodes += f'\n[node name="SkyEaves" type="StaticBody3D" parent="."]\nposition = Vector3(0, {DECK + .9:g}, 0)\nscript = ExtResource("sky")\nhalf_size = Vector2({X:g}, {Z:g})\n'
k.write(start=(0, 0, 20.6), spawns=[(-20, 0, 28), (13, 0, 28), (-13, 0, 23), (20.5, DECK, 16), (-20.3, 0, 15), (11.5, 0, 18.5), (-7.5, 0, 13.4)],
        home=[(-13, 0, 28), (-6.6, 0, 29.4), (7.5, 0, 28), (13, 0, 25)], hills=[(0, FLOOR, 0), (18, DECK, 9), (-9, 0, 13.0), (-18, DECK, -9), (9, 0, -13.0)],
        zones=[(18, DECK, 9), (0, FLOOR, 0), (-18, DECK, -9)], flag=(HX, FLOOR, HZ), half=(X + 1, Z + 1), looks=("monolith_skyline",),
        targets=[((0, FLOOR + .01, 5), 1, ""), ((9.6, .01, 8), 1, "strafes = true\n"), ((18, DECK + .01, 6), 2, "")])
import monolith_skyline  # noqa: E402, F401
