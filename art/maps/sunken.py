"""The map Sunken: a temple that the sea took long ago. Light from the waves runs over the
marble, kelp grows through the roofs, and the surface shines far above.
"""
from stage import *

GRAIN = {"grain": "world/atmosphere/grain.png"}
material("sunken_marble", "sunken", GRAIN, base="#a3b0a8", growth="#3f7a5c", grown=0.35, caustics=0.8)
material("sunken_blocks", "sunken", GRAIN, base="#8fa79f", growth="#2f6a55", grown=0.55, joints=(1.8, 0.9), caustics=0.8)
material("sunken_walls", "sunken", GRAIN, base="#5f8086", growth="#28605a", grown=0.65, joints=(2.4, 1.2), caustics=0.6)
material("sunken_sand", "sunken", GRAIN, base="#9a8a62", growth="#5f8a62", grown=0.1, ripples=0.07, caustics=1.0)
material("sunken_rock", "sunken", GRAIN, base="#46605f", growth="#2c6a50", grown=0.8, caustics=0.7)
material("sunken_gold", "sunken", GRAIN, base="#d9a441", growth="#3f8f78", grown=0.3, caustics=1.2)
material("sunken_coral_red", "sunken", GRAIN, base="#e0564f", growth="#f08a5a", grown=0.4, caustics=0.7)
material("sunken_coral_blue", "sunken", GRAIN, base="#3f7fe0", growth="#58c6e8", grown=0.4, caustics=0.7)
material("sunken_coral_pink", "sunken", GRAIN, base="#d868a0", growth="#f0a0b0", grown=0.4, caustics=0.7)
material("sunken_kelp", "swaying", base="#1f5a3a", tip="#6f8438", much=0.05, high=8.0)
material("sunken_fish", "shoal", color="#ffc46a", speed=0.05)
material("sunken_top", "sea_top", GRAIN)
material("sunken_glow", "glow", color="#6affe0", strength=1.6, breathe=0.3)
mood("sunken", exposure=1.0, zenith="#2fb0b4", horizon="#1f8390", below="#0d4450", haze=0.8, clouds=0.0, sun_size=0.0, sun_glow="#a8fff0", sun_glow_strength=0.4,
     sun_side=-72.0, sun_height=58.0, sun_color="#c8fff0", sun_energy=0.85, sky_light=1.05, fog=0.2, fog_color="#1f8894", lamp_color="#6affe0", lamp_energy=3.0, lamp_bars=False, mist=0.003,
     shadow_tint="#6f8688", bright_tint="#7f8580", saturation=1.05, motes=220, mote_color="#c8fff0", ambience="cave_air", ambience_volume=-19.0)

k = Stage("Sunken", swap={"sunken_coral_red": "sunken_coral_blue", "sunken_coral_blue": "sunken_coral_red"})
M, B, W, S, R, G, RED, BLUE, PINK, K = ("sunken_" + one for one in ("marble", "blocks", "walls", "sand", "rock", "gold", "coral_red", "coral_blue", "coral_pink", "kelp"))
X, Z, TOP = 25.0, 31.0, 12.0
k.shell(X, Z, TOP, W, floor=S)
rng = np.random.default_rng(21)


def pillar(x, z, high, y0=0.0, r=.55, broken=False, once=False):
    """A fluted column, whole with a capital or snapped off."""
    def draw(m):
        n = 20
        with m.at(0, 0, 0):
            m.box((r * 2.5, .25, r * 2.5), M, skip="-y")
            line = [(r * 1.18, .25), (r * 1.1, .42), (r, .5), (r * .86, high - (.0 if broken else .6))]
            m.lathe(line, M, 1.0, n)
            for i in range(10):
                a = 2 * math.pi * i / 10
                q0, q1 = r * 1.01, r * .87
                p0, p1 = (math.sin(a) * q0, .5, math.cos(a) * q0), (math.sin(a) * q1, high - .6, math.cos(a) * q1)
                m.beam(p0, p1, .05, .05, B)
            if broken:
                m.face([(math.sin(a) * r * .86, high + .12 * math.sin(a * 2), math.cos(a) * r * .86) for a in np.linspace(0, 2 * math.pi, 13)[:-1]], B)
            else:
                m.lathe([(r * .86, high - .6), (r * 1.25, high - .25)], M, 1.0, n)
                with m.at(0, high - .25, 0):
                    m.box((r * 2.6, .25, r * 2.6), M)
    k.column(x, z, r * 1.1, y0, y0 + high, M, 10, once=once, draw=draw)


def rock(x, z, size, high, y=0.0):
    """Sharp-edged stone, solid as it looks."""
    points = []
    for a in np.linspace(0, 2 * math.pi, 9)[:-1]:
        for t, q in ((0, 1.0), (.55, .9), (1.0, .45)):
            s = size * q * rng.uniform(.8, 1.1)
            points.append((math.cos(a + t * .5) * s, high * t * rng.uniform(.85, 1.0) if t else -.05, math.sin(a + t * .5) * s))
    from scipy.spatial import ConvexHull
    h = ConvexHull(points)

    def draw(m):
        for tri, plane in zip(h.simplices, h.equations):
            a, b, c = (vec(*points[i]) for i in tri)
            if np.dot(np.cross(b - a, c - a), plane[:3]) < 0:
                b, c = c, b
            if plane[1] > -.9:
                m.face([a, b, c], R)
    k.hull(points, draw, (x, y, z))


def fan(x, y, z, size, mat):
    """A branching coral. Only to see."""
    def branch(m, p, way, long, thick, deep):
        q = p + way * long
        m.tube([tuple(p), tuple((p + q) / 2 + vec(*rng.uniform(-.05, .05, 3)) * long), tuple(q)], thick, mat, sides=5)
        if deep:
            for s in (-1, 1):
                turn = way + vec(s * rng.uniform(.35, .7), rng.uniform(0, .3), rng.uniform(-.35, .35))
                branch(m, q, turn / np.linalg.norm(turn), long * .72, thick * .7, deep - 1)
    shape = rng.bit_generator.state

    def draw(m):
        rng.bit_generator.state = shape
        for i in range(3):
            way = vec(math.cos(i * 2.1) * .5, 1, math.sin(i * 2.1) * .5)
            branch(m, vec(x, y, z), way / np.linalg.norm(way), size * .42, size * .07, 3)
    k.look(draw)


def kelp(x, z, high, y=0.0, count=3):
    places = [(x + rng.uniform(-.5, .5), z + rng.uniform(-.5, .5), high * rng.uniform(.7, 1.0), rng.uniform(0, 3)) for _ in range(count)]

    def draw(m):
        for px, pz, h, a in places:
            n = max(5, int(h / .7))
            c, s = math.cos(a), math.sin(a)
            for i in range(n):
                y0, y1 = y + h * i / n, y + h * (i + 1) / n
                w0, w1 = .11 * (1 - .6 * i / n), .11 * (1 - .6 * (i + 1) / n)
                m.quad((px - c * w0, y0, pz - s * w0), (px + c * w0, y0, pz + s * w0), (px + c * w1, y1, pz + s * w1), (px - c * w1, y1, pz - s * w1), K)
                if i:  # Leaves to both sides, in turn.
                    b = a + i * 2.1
                    u, v = math.cos(b), math.sin(b)
                    m.quad((px, y0, pz), (px + u * .3, y0 + .1, pz + v * .3), (px + u * .62, y0 + .42, pz + v * .62), (px + u * .1, y0 + .25, pz + v * .1), K, .9)
    k.look(draw)


# --- The temple in the middle: two steps, eight columns and what is left of the roof ---
k.box(-8.4, 8.4, 0, .45, -8.4, 8.4, B, top=M, once=True)
k.box(-7.4, 7.4, .45, .9, -7.4, 7.4, M, once=True)
for s in (1, -1):  # Smooth ways up, hidden as worn steps.
    k.ramp(0 if s > 0 else 9.5, 0, 9.5 if s > 0 else 0, 7.0, .9, 2.1 * 2, M, ry=0 if s > 0 else 90, steps=.3, side=B)
for x, z, broken in ((-6.2, 6.2, False), (-2.4, 6.2, True), (2.4, 6.2, False), (6.2, 6.2, False), (6.2, 2.4, True)):
    pillar(x, z, 2.1 if broken else 5.0, .9, broken=broken)
pillar(-6.2, 2.4, 5.0, .9)
k.box(-6.9, 6.9, 5.9, 6.5, 5.5, 6.9, B, top=M)
k.box(5.5, 6.9, 5.9, 6.5, 0, 5.5, B, top=M)
k.box(-6.9, -5.5, 5.9, 6.5, 0, 5.5, B, top=M)
k.look(lambda m: m.quad((-6.9, 6.05, 6.91), (6.9, 6.05, 6.91), (6.9, 6.3, 6.91), (-6.9, 6.3, 6.91), G))


def seal(m):
    with m.at(0, .9, 0):
        m.lathe([(1.9, 0), (1.85, .03)], B, 1.0, 32)
        m.lathe([(1.5, 0), (1.45, .045)], G, 1.0, 32)
k.look(seal, once=True)


def orb(m):
    with m.at(0, 3.1, 0):
        m.sphere(.75, G, 1.0, 28, 16)
    for tilt in (25, -40):
        ring = [yaw(tilt) @ vec(1.25 * math.cos(a), 1.25 * math.sin(a) * math.cos(.6), 1.25 * math.sin(a) * math.sin(.6)) + vec(0, 3.1, 0) for a in np.linspace(0, 2 * math.pi, 25)]
        m.tube([tuple(p) for p in ring], .035, "sunken_glow", sides=6)
k.look(orb, once=True)

# --- On the right: an aqueduct to walk on, broken once ---
def aqueduct(z0, z1, doors):
    for x in (15.2, 18.8):
        k.wall((x, z1), (x, z0), 4.4, .7, B, doors, arch_steps=8)
    k.box(14.6, 19.4, 4.4, 5.0, z0, z1, B, top=M)
    k.box(19.1, 19.4, 5.0, 5.9, z0, z1, B)
aqueduct(9.0, 21.0, [(2.4, 3.0, 3.9, "round"), (6.0, 3.0, 3.9, "round"), (9.6, 3.0, 3.9, "round")])
aqueduct(-2.0, 5.0, [(3.5, 3.4, 3.9, "round")])
k.ramp(17.0, 0, 26.0, 3.6, 5.0, 10.0, M, steps=.25, side=B)
k.ramp(11.0, 0, 3.0, 3.0, 5.0, 7.3, M, ry=-90, steps=.25, side=B)
k.box(17.6, 18.6, 5.0, 6.1, 14.0, 16.0, B)
rock(21.8, 7.0, 2.0, 2.4)
# Pieces that fell out of the gap.
k.box(15.6, 17.4, 0, 1.0, 6.2, 7.8, B, ry=24)

# --- On the left: a sunken court with statues' feet, rocks and a garden of coral ---
k.box(-X, -17.0, 0, 3.0, 9.0, 19.0, B, top=M, skip="-x")
k.ramp(-15.3, 0, 21.9, 3.4, 3.0, 6.0, M, steps=.25, side=B)
k.box(-17.0, -13.6, 2.6, 3.0, 16.0, 18.9, B, top=M)
k.box(-17.4, -17.0, 3.0, 4.1, 9.0, 14.0, B)
k.box(-22.6, -20.6, 3.0, 4.3, 13.0, 15.0, B)
k.look(lambda m: [m.beam((-22.0 + i * .8, 4.3, 14.0), (-22.0 + i * .8, 5.2 + i * .4, 14.0), .36, .5, M) for i in range(2)])
rock(-12.6, 11.4, 1.7, 1.7)
rock(-22.4, 24.6, 2.2, 2.8)
rock(9.4, 17.4, 1.3, 1.4)
rock(23.4, 17.0, 1.4, 3.2)
for x, z in ((-10.5, 2.0), (-10.5, 7.0)):
    pillar(x, z, 2.6 if z == 2.0 else 1.4, broken=True, r=.6)
# A column that fell over, to jump on.


def drum(m):
    with m.at(0, .7, 0):
        m.tube([(-2.4, 0, 0), (2.4, 0, 0)], .7, M, sides=14)
        for s in (-1, 1):
            m.face([(s * 2.4, math.sin(a) * .7, s * -math.cos(a) * .7) for a in np.linspace(0, 2 * math.pi, 15)[:-1]], B)
for x, z, ry in ((-3.6, 14.6, 20), (5.4, 20.4, -32)):
    k.hull([(s * 2.4, .7 + .7 * math.sin(a), .7 * math.cos(a)) for s in (-1, 1) for a in np.linspace(0, 2 * math.pi, 13)[:-1]], drum, (x, 0, z), ry)

# --- Red's end: a gate of honor ---
k.wall((-7.0, 24.6), (7.0, 24.6), 8.6, 1.6, B, [(2.2, 2.0, 3.6, "round"), (7.0, 4.4, 6.0, "round"), (11.8, 2.0, 3.6, "round")], arch_steps=12)
k.box(-7.4, 7.4, 8.6, 9.2, 23.6, 25.6, M)
k.look(lambda m: [m.quad((-6.9, 7.3, z), (6.9, 7.3, z), (6.9, 7.9, z), (-6.9, 7.9, z), G) if z > 24.6 else m.quad((6.9, 7.3, z), (-6.9, 7.3, z), (-6.9, 7.9, z), (6.9, 7.9, z), G) for z in (23.79, 25.41)])
k.box(-2.0, 2.0, 0, .35, 26.6, 30.0, M)
k.box(8.6, 10.6, 0, 1.2, 23.0, 24.4, B)
k.launch_ramp(22.2, 25.4, 0, M, 3.0, 3.0, trim=RED)

for x, y, z, size, mat in ((-11.2, 0, 13.4, 1.2, RED), (-14.0, 0, 10.0, .9, PINK), (-20.8, 0, 26.6, 1.4, RED), (-23.6, 0, 6.6, 1.3, PINK), (20.4, 0, 9.0, 1.1, RED), (23.4, 0, 3.4, 1.3, PINK), (8.6, 0, 18.8, .9, RED),
                           (-16.9, 3.0, 9.8, .8, PINK), (5.9, 6.5, 6.2, .8, RED), (-9.2, 0, 24.2, 1.1, PINK), (21.6, 0, 23.0, 1.3, RED), (10.4, 0, 9.8, .8, PINK), (-24.2, 3.0, 17.9, 1.0, RED)):
    fan(x, y, z, size, mat)
for x, z, h in ((-24.0, 21.6, 9), (-22.8, 7.4, 8), (24.0, 14.0, 9), (23.8, 24.4, 8), (24.0, 0.8, 7.5), (-12.0, 29.8, 8), (11.4, 29.8, 8), (-13.2, 8.6, 5), (20.6, 17.6, 7), (-9.8, 17.4, 4.5), (-24.2, 1.6, 8)):
    kelp(x, z, h)

# --- Outside: more ruins in the blue, a shoal in a circle, and the surface ---
far = Model((400.0, 400.0))
rng = np.random.default_rng(4)
for i in range(26):
    a = 2 * math.pi * (i + rng.uniform(-.3, .3)) / 26
    d = rng.uniform(46, 90)
    x, z, h = math.cos(a) * d, math.sin(a) * d * 1.1, rng.uniform(9, 26)
    with far.at(x, 0, z, ry=rng.uniform(0, 360)):
        if i % 3 == 0:
            for j in range(4):
                with far.at(j * 6 - 9, 0, 0):
                    far.cylinder(1.3, h if j != 2 else h * .6, M, .8, 10)
            with far.at(-6, h, 0):
                far.box((9, 1.6, 3.4), B, .8)
        else:
            far.lathe([(h * .5, 0), (h * .42, h * .3), (h * .24, h * .7), (.3, h)], R, .8, 7)
far.quad((-420, 0, 420), (420, 0, 420), (420, 0, -420), (-420, 0, -420), S)
far.quad((-420, 38, -420), (420, 38, -420), (420, 38, 420), (-420, 38, 420), "sunken_top")
for i in range(170):
    a = rng.normal(0, .5) + (i % 3) * 2.1
    d, y, n = rng.normal(17, 2.2), rng.normal(10.5, 1.2) + (i % 3) * 2, rng.random()
    nose, side = vec(-math.sin(a), 0, math.cos(a)), vec(math.cos(a), 0, math.sin(a))
    p = side * d + UP * y
    s = rng.uniform(.22, .4)
    q = [p + nose * s, p + UP * s * .36, p - nose * s * .7, p - UP * s * .36, p - nose * s * 1.3 + UP * s * .4, p - nose * s * 1.3 - UP * s * .4]
    far.face([tuple(q[i]) for i in (0, 1, 2, 3)], "sunken_fish", uvs=[(n, 0), (n, .3), (n, .8), (n, .3)])
    far.face([tuple(q[i]) for i in (2, 4, 5)], "sunken_fish", uvs=[(n, .8), (n, 1), (n, 1)])
far.save("sunken_skyline")

k.write(start=(0, 0, 22.4), spawns=[(-10.0, 0, 28.6), (11.0, 0, 26.4), (22.4, 0, 11.6), (17.0, 5.0, 11.0), (-21.0, 3.0, 17.0), (-18.6, 0, 27.6), (12.4, 0, 13.0), (-20.0, 0, 5.0)],
        home=[(-10.0, 0, 28.6), (10.0, 0, 28.4), (-4.6, 0, 27.4), (4.8, 0, 27.4)], hills=[(0, .9, 4.0), (0, .9, -4.0), (17.0, 5.0, 12.4), (-17.0, 5.0, -12.4), (0, 0, 17.4), (0, 0, -17.4)],
        zones=[(-14.6, 0, 6.0), (0, .9, 0), (14.6, 0, -6.0)], flag=(0, .35, 28.0), half=(X + 1, Z + 1), looks=("sunken_skyline",),
        targets=[((0, .01, 17.5), 1, ""), ((3.0, .01, 13.0), 1, "strafes = true\n"), ((3.0, .91, 4.5), 2, "rotation_degrees = Vector3(0, 180, 0)\n")])
