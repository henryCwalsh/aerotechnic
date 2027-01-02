"""Makes the guns, impacts, footsteps, hits and the air of each map, in layers.
Run from the project folder: python3 art/world_sounds.py
Always comes out the same. Names that end in a number are takes of one sound."""
import wave
import numpy as np

RATE = 44100
random = np.random.default_rng(23)


def time(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(t):
    return random.normal(size=len(t))


def band(sound, low, high, rate=RATE, steep=2):
    """Keeps low to high Hz."""
    spectrum = np.fft.rfft(sound)
    pitch = np.fft.rfftfreq(len(sound), 1 / rate)
    keep = 1 / (1 + (pitch / high) ** (2 * steep))
    if low > 0:
        keep *= 1 - 1 / (1 + (pitch / low) ** (2 * steep))
    return np.fft.irfft(spectrum * keep, len(sound))


def fall(t, half, attack=0.0005):
    """Starts within attack seconds and halves every half seconds."""
    return np.minimum(t / attack, 1) * 0.5 ** (t / half)


def drop(t, start, end, speed):
    """A tone that falls from start to end Hz."""
    return np.sin(2 * np.pi * (end * t + (start - end) * (1 - np.exp(-t * speed)) / speed))


def ring(t, pitches, half, spread=0.01):
    """Struck metal: a few tones that do not fit together."""
    out = np.zeros(len(t))
    for i, pitch in enumerate(pitches):
        out += np.sin(2 * np.pi * pitch * (1 + random.uniform(-spread, spread)) * t + random.uniform(0, 6)) \
               * fall(t, half / (1 + 0.5 * i), 0.0003) / (1 + 0.6 * i)
    return out


def late(sound, seconds, length):
    """Starts later, in a sound of this many samples."""
    out = np.zeros(length)
    start = int(seconds * RATE)
    size = min(len(sound), length - start)
    out[start:start + size] = sound[:size]
    return out


def even(sound):
    return sound / max(np.abs(sound).max(), 1e-9)


def hot(sound, drive):
    """Pushed until it folds over, like a loud thing close by."""
    return np.tanh(even(sound) * drive) / np.tanh(drive)


def write(name, sound, peak, rate=RATE, loop=False):
    sound = np.atleast_2d(sound)
    sound = sound - sound.mean(axis=1, keepdims=True)
    sound = sound / np.abs(sound).max() * peak
    if not loop:
        fade = min(int(0.02 * rate), sound.shape[1] // 4)
        sound[:, -fade:] *= np.linspace(1, 0, fade) ** 2
        sound[:, :8] *= np.linspace(0, 1, 8)
    with wave.open(f"audio/{name}.wav", "wb") as file:
        file.setnchannels(sound.shape[0])
        file.setsampwidth(2)
        file.setframerate(rate)
        file.writeframes((sound.T * 32767).astype("<i2").tobytes())


# --- Guns: click, body, thump, mechanism and tail ---

def gun(seconds, click, body, body_half, thump, thump_half, tail, tail_half, tail_high, drive, machine=()):
    t = time(seconds)
    n = len(t)
    snap = band(noise(t), 2500, 14000) * fall(t, 0.004, 0.0002) * click
    crack = band(noise(t), body[0], body[1]) * fall(t, body_half)
    low = drop(t, thump[0], thump[1], 38) * fall(t, thump_half, 0.001)
    front = hot(snap + 1.0 * even(crack) + 0.45 * low, drive)
    # The tail is the shot coming back from walls near and far.
    back = np.zeros(n)
    for wait, share in [(0.021, 0.5), (0.037, 0.4), (0.061, 0.32), (0.094, 0.25), (0.147, 0.18)]:
        back += late(band(front, 120, tail_high * (1 - wait * 3)), wait * random.uniform(0.9, 1.1), n) * share
    wash = even(band(noise(t), 90, tail_high)) * fall(t, tail_half, 0.02)
    out = 0.7 * low + front + tail * (back + 0.5 * wash)
    for wait, pitches, half, loud in machine:
        tick = ring(time(0.08), pitches, half) + 0.6 * band(noise(time(0.08)), 1500, 9000) * fall(time(0.08), 0.004)
        out += late(even(tick), wait, n) * loud
    return out


def far(sound, seconds, high):
    """The same shot from across the map: no click, all boom and echo."""
    t = time(seconds)
    base = band(late(sound, 0.0, len(t)), 110, high)
    out = base.copy()
    for wait, share in [(0.06, 0.55), (0.13, 0.42), (0.22, 0.3), (0.36, 0.2)]:
        out += late(band(base, 60, high * 0.7), wait, len(t)) * share
    return out + 0.05 * even(band(noise(t), 80, high * 0.5)) * fall(t, 0.16, 0.03)


for take in range(1, 4):
    rifle = gun(0.42, 1.5, (700, 7000), 0.017, (210, 80), 0.020, 0.42, 0.055, 4200, 1.8,
                [(0.045, (2300, 3650, 5200), 0.008, 0.10), (0.072, (1700, 2900, 4700), 0.007, 0.08)])
    write(f"rifle_{take}", rifle, 0.8)
    shotgun = gun(0.75, 1.1, (260, 4200), 0.036, (150, 50), 0.050, 0.5, 0.11, 2800, 2.6)
    write(f"shotgun_{take}", shotgun, 0.9)
    sniper = gun(1.1, 1.8, (420, 7500), 0.030, (175, 45), 0.060, 0.6, 0.18, 3400, 3.0,
                 [(0.09, (1500, 2450, 4100), 0.010, 0.05)])
    write(f"sniper_{take}", sniper, 0.92)
write("rifle_far", far(rifle, 0.7, 2400), 0.7)
write("shotgun_far", far(shotgun, 0.95, 1700), 0.8)
write("sniper_far", far(sniper, 1.4, 2000), 0.9)

t = time(0.4)  # A hollow tube with a spring in it.
write("launcher", hot(drop(t, 260, 95, 30) * fall(t, 0.04, 0.002) + 0.7 * even(band(noise(t), 150, 1400)) * fall(t, 0.028), 1.8)
      + 0.10 * ring(t, (840, 1490, 2380), 0.05), 0.8)

t = time(0.05)  # The last bullets: a drier, higher clack on top of the shot.
write("low_ammo", ring(t, (2900, 4400, 6100), 0.007) + 0.4 * band(noise(t), 3000, 12000) * fall(t, 0.003), 0.45)
t = time(0.09)  # Nothing in it.
write("empty_click", late(ring(time(0.05), (1900, 3300, 5100), 0.006), 0, len(t)) + 0.5 * late(ring(time(0.04), (1300, 2500), 0.007), 0.034, len(t)), 0.5)
for take in range(1, 4):  # Brass on the floor, two bounces.
    t = time(0.34)
    out = np.zeros(len(t))
    at = 0.0
    for bounce in range(3):
        out += late(ring(time(0.12), (5200, 7400, 9800), 0.016, 0.05), at, len(t)) * 0.55 ** bounce
        at += random.uniform(0.07, 0.11) * 0.8 ** bounce
    write(f"casing_{take}", out, 0.4)

# --- What bullets do ---

for take in range(1, 4):
    t = time(0.2)
    grit = np.where(random.random(len(t)) < 0.02 * np.exp(-t * 16), noise(t), 0)
    write(f"hit_concrete_{take}", hot(band(noise(t), 500, 6500) * fall(t, 0.007) + 0.8 * drop(t, 320, 130, 60) * fall(t, 0.012), 1.8)
          + 1.2 * band(grit, 1200, 9000), 0.7)
    t = time(0.32)
    pitch = random.uniform(0.9, 1.12)
    write(f"hit_metal_{take}", 0.5 * hot(band(noise(t), 900, 9000) * fall(t, 0.004), 1.6)
          + 0.7 * ring(t, [p * pitch for p in (610, 1370, 2240, 3510, 5030)], 0.045, 0.02), 0.62)
    t = time(0.16)
    write(f"hit_wood_{take}", hot(band(noise(t), 300, 3200) * fall(t, 0.006), 1.6)
          + 1.1 * ring(t, (210 * pitch, 470 * pitch, 890 * pitch), 0.014), 0.68)
    t = time(0.26)  # Air torn open next to your head, falling as it leaves.
    where = (t - 0.055) / 0.03
    rush = band(noise(t), 1400, 9000)
    write(f"whiz_{take}", rush / (1 + where ** 2) + 0.5 * drop(t, 3600 * pitch, 900, 13) * np.exp(-((t - 0.06) / 0.05) ** 2), 0.6)

# --- Feedback: short, dry and clearly different ---

t = time(0.07)  # You hit: one dry tick.
write("mark_hit", 0.8 * ring(t, (1450, 2900), 0.009, 0) + 0.5 * band(noise(t), 2000, 9000) * fall(t, 0.0025), 0.6)
t = time(0.16)  # The head: a bright double ping.
write("mark_head", late(ring(time(0.12), (2350, 3530), 0.02, 0), 0, len(t)) + 0.9 * late(ring(time(0.1), (3140, 4710), 0.022, 0), 0.035, len(t)), 0.6)
t = time(0.42)  # A kill: a low knock and two falling notes that settle.
write("mark_kill", drop(t, 210, 70, 34) * fall(t, 0.045, 0.001) + 0.4 * late(ring(time(0.3), (1175, 2350), 0.05, 0), 0.01, len(t))
      + 0.45 * late(ring(time(0.32), (784, 1568), 0.075, 0), 0.075, len(t)), 0.75)
t = time(0.16)  # A light hit on you: a dull slap.
write("hurt_light", hot(band(noise(t), 250, 1900) * fall(t, 0.013) + drop(t, 190, 90, 40) * fall(t, 0.02), 1.7), 0.6)
t = time(0.42)  # A heavy one: it goes through your chest and ears.
write("hurt_heavy", hot(drop(t, 150, 42, 22) * fall(t, 0.07, 0.002) + 0.8 * even(band(noise(t), 150, 1400)) * fall(t, 0.026), 2.4)
      + 0.05 * np.sin(2 * np.pi * 3100 * t) * fall(t, 0.12, 0.02), 0.85)
t = time(0.95)  # Low health: a heart, felt more than heard.
beat = drop(time(0.2), 78, 46, 24) * fall(time(0.2), 0.04, 0.008)
write("heart", late(beat, 0.0, len(t)) + 0.7 * late(beat, 0.24, len(t)), 0.7)

# --- Feet ---

for take in range(1, 5):
    t = time(0.15)
    pitch = random.uniform(0.92, 1.08)
    sole = band(noise(t), 180, 1500 * pitch) * fall(t, 0.014, 0.003)
    scuff = band(noise(t), 1500, 6000) * fall(np.maximum(t - 0.018, 0), 0.016, 0.006) * (t > 0.018)
    write(f"step_concrete_{take}", even(sole) + 0.22 * even(scuff) + 0.7 * drop(t, 130 * pitch, 65, 40) * fall(t, 0.016, 0.002), 0.7)
    t = time(0.24)
    write(f"step_metal_{take}", 0.8 * even(band(noise(t), 200, 1800)) * fall(t, 0.010, 0.002)
          + 0.55 * ring(t, [p * pitch for p in (172, 391, 655, 1140, 1890)], 0.04, 0.03), 0.7)
    t = time(0.17)
    write(f"step_wood_{take}", 0.6 * even(band(noise(t), 200, 1500)) * fall(t, 0.009, 0.002)
          + 0.9 * ring(t, (118 * pitch, 243 * pitch, 415 * pitch), 0.026, 0.02), 0.72)
t = time(0.24)
write("land_light", hot(drop(t, 120, 58, 30) * fall(t, 0.028, 0.003) + 0.7 * even(band(noise(t), 160, 1500)) * fall(t, 0.018, 0.003), 1.4), 0.7)
t = time(0.55)
grit = np.where(random.random(len(t)) < 0.03 * np.exp(-t * 9), noise(t), 0)
write("land_heavy", hot(drop(t, 110, 36, 18) * fall(t, 0.07, 0.003) + 0.9 * even(band(noise(t), 90, 1100)) * fall(t, 0.035, 0.003), 2.2)
      + 0.5 * band(grit, 900, 6000), 0.85)

# --- Events of the match ---

t = time(0.5)  # Something changed: two calm notes upwards.
write("news", late(ring(time(0.4), (587, 1174), 0.07, 0), 0, len(t)) + late(ring(time(0.4), (880, 1760), 0.08, 0), 0.11, len(t)), 0.5)
t = time(1.1)  # A minute left: a low bell, struck twice.
bell = ring(time(0.8), (294, 589, 811, 1262), 0.16, 0)
write("last_minute", late(bell, 0, len(t)) + late(bell, 0.26, len(t)), 0.55)

# --- Loops. Made of waves that fit a whole number of times, so no click ---


def loop(seconds, rate, low, high, slope, swell=0.0, waves=3):
    """Noise that repeats without a seam. swell is how much it comes and goes."""
    n = int(seconds * rate)
    pitch = np.fft.rfftfreq(n, 1 / rate)
    level = np.zeros(len(pitch))
    level[1:] = pitch[1:] ** -slope / (1 + (low / pitch[1:]) ** 4) / (1 + (pitch[1:] / high) ** 6)
    sound = np.fft.irfft(level * np.exp(2j * np.pi * random.random(len(pitch))), n)
    t = np.arange(n) / n
    move = sum(np.sin(2 * np.pi * (k * t + random.random())) / k ** 0.5 for k in range(1, waves + 1))
    return even(sound) * (1 + swell * even(move))


def hum(seconds, rate, tones):
    n = int(seconds * rate)
    t = np.arange(n) / rate
    return sum(np.sin(2 * np.pi * round(pitch * seconds) / seconds * t + random.uniform(0, 6)) * loud for pitch, loud in tones)


LONG = 12.0
SLOW = 16000


def air(*layers):
    """Two sides, each with its own noise."""
    return np.array([sum(np.asarray(layer()) for layer in layers) for _ in range(2)])


write("ambience/open_wind", air(lambda: loop(LONG, SLOW, 70, 700, 0.8, 0.45), lambda: 0.22 * loop(LONG, SLOW, 900, 3200, 0.4, 0.7, 5)), 0.5, SLOW, True)
write("ambience/high_wind", air(lambda: loop(LONG, SLOW, 110, 1100, 0.6, 0.6, 5), lambda: 0.4 * loop(LONG, SLOW, 480, 680, 0.0, 0.85, 4),
                                lambda: 0.25 * loop(LONG, SLOW, 1500, 5000, 0.3, 0.8, 6)), 0.5, SLOW, True)
write("ambience/dry_evening", air(lambda: loop(LONG, SLOW, 60, 420, 0.9, 0.35), lambda: 0.05 * loop(LONG, SLOW, 4100, 4700, 0.0, 0.9, 9),
                                  lambda: 0.12 * loop(LONG, SLOW, 1200, 2600, 0.3, 0.6, 5)), 0.45, SLOW, True)
both = hum(LONG, SLOW, [(50, 1.0), (100, 0.55), (150, 0.16), (200, 0.14), (300, 0.05)])
write("ambience/hall_hum", air(lambda: 0.5 * even(both), lambda: 0.8 * loop(LONG, SLOW, 45, 260, 0.9, 0.2), lambda: 0.09 * loop(LONG, SLOW, 700, 2500, 0.6, 0.3)), 0.42, SLOW, True)
write("ambience/night_air", air(lambda: loop(LONG, SLOW, 50, 300, 1.0, 0.3), lambda: 0.10 * even(hum(LONG, SLOW, [(110, 1), (164.8, 0.6), (220, 0.3)])),
                                lambda: 0.10 * loop(LONG, SLOW, 900, 2400, 0.5, 0.7, 4)), 0.42, SLOW, True)
write("ambience/room_air", air(lambda: loop(LONG, SLOW, 50, 500, 1.0, 0.1)), 0.35, SLOW, True)
write("rush", loop(4.0, 22050, 140, 2600, 0.55, 0.18, 7) + 0.35 * loop(4.0, 22050, 700, 1100, 0.0, 0.5, 5), 0.6, 22050, True)
creak = loop(3.0, 22050, 90, 420, 0.4, 0.3, 6)
write("rope", creak * (0.55 + 0.45 * np.sin(2 * np.pi * 33 / 3.0 * np.arange(len(creak)) / 22050) ** 8) + 0.14 * loop(3.0, 22050, 1300, 2600, 0, 0.5), 0.55, 22050, True)


# --- The city at night, dry and in the rain. Last, so that nothing above changes ---

def drops(seconds, rate, each_second, low, high, half):
    """Single drops at random moments, going on over the seam."""
    n = int(seconds * rate)
    out = np.zeros(n)
    t = np.arange(int(rate * half * 9)) / rate
    for start in random.integers(0, n, int(seconds * each_second)):
        drop_now = np.sin(2 * np.pi * random.uniform(low, high) * t * (1 + 6 * t)) * fall(t, half, 0.0006) * random.uniform(0.15, 1) ** 2
        out[(start + np.arange(len(t))) % n] += drop_now
    return even(out)


CITY = [(50, 1.0), (100, 0.6), (150, 0.12), (200, 0.2), (300, 0.08), (400, 0.05)]
WET = 24000
write("ambience/neon_night", air(lambda: loop(LONG, SLOW, 45, 260, 0.9, 0.35), lambda: 0.3 * loop(LONG, SLOW, 260, 900, 0.5, 0.75, 4),
                                 lambda: 0.22 * even(hum(LONG, SLOW, CITY)), lambda: 0.03 * loop(LONG, SLOW, 2600, 4200, 0.0, 0.5, 7)), 0.42, SLOW, True)
write("ambience/neon_rain", air(lambda: loop(LONG, WET, 500, 6500, 0.25, 0.12, 5), lambda: 0.5 * loop(LONG, WET, 120, 700, 0.6, 0.2, 4),
                                lambda: 0.5 * drops(LONG, WET, 90, 1100, 3800, 0.006), lambda: 0.3 * drops(LONG, WET, 14, 500, 1100, 0.014),
                                lambda: 0.1 * even(hum(LONG, WET, CITY))), 0.45, WET, True)

# --- A stream in a garden: a soft rush, with bubbles in it ---
STREAM = 22050
write("ambience/stream", loop(8.0, STREAM, 260, 1500, 0.5, 0.16, 7) + 0.35 * loop(8.0, STREAM, 1500, 5200, 0.3, 0.3, 9)
      + 0.55 * drops(8.0, STREAM, 46, 420, 1150, 0.016) + 0.25 * drops(8.0, STREAM, 60, 1100, 2300, 0.007), 0.5, STREAM, True)
