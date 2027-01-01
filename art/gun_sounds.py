"""Makes the sounds of the two pistols, the machine pistols and the railgun.
Run from the project folder: python3 art/gun_sounds.py
Always comes out the same. Names that end in a number are takes of one sound.
Built from the same layers as the other guns in art/world_sounds.py."""
import wave
import numpy as np

RATE = 44100
random = np.random.default_rng(41)


def time(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(t):
    return random.normal(size=len(t))


def band(sound, low, high):
    spectrum = np.fft.rfft(sound)
    pitch = np.fft.rfftfreq(len(sound), 1 / RATE)
    keep = (1 - 1 / (1 + (pitch / low) ** 4)) / (1 + (pitch / high) ** 4)
    return np.fft.irfft(spectrum * keep, len(sound))


def fall(t, half, attack=0.0005):
    return np.minimum(t / attack, 1) * 0.5 ** (t / half)


def drop(t, start, end, speed):
    return np.sin(2 * np.pi * (end * t + (start - end) * (1 - np.exp(-t * speed)) / speed))


def ring(t, pitches, half, spread=0.01):
    out = np.zeros(len(t))
    for i, pitch in enumerate(pitches):
        out += np.sin(2 * np.pi * pitch * (1 + random.uniform(-spread, spread)) * t + random.uniform(0, 6)) \
               * fall(t, half / (1 + 0.5 * i), 0.0003) / (1 + 0.6 * i)
    return out


def late(sound, seconds, length):
    out = np.zeros(length)
    start = int(seconds * RATE)
    size = min(len(sound), length - start)
    out[start:start + size] = sound[:size]
    return out


def even(sound):
    return sound / max(np.abs(sound).max(), 1e-9)


def hot(sound, drive):
    return np.tanh(even(sound) * drive) / np.tanh(drive)


def write(name, sound, peak, fade=0.02):
    sound = sound - sound.mean()
    sound = sound / np.abs(sound).max() * peak
    end = min(int(fade * RATE), len(sound) // 4)
    sound[-end:] *= np.linspace(1, 0, end) ** 2
    sound[:8] *= np.linspace(0, 1, 8)
    with wave.open(f"audio/{name}.wav", "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())


def tick(pitches, half, loud=0.6, seconds=0.09):
    """A small part of the gun that hits another."""
    t = time(seconds)
    return even(ring(t, pitches, half) + loud * band(noise(t), 1500, 9000) * fall(t, 0.004))


def rub(seconds, low, high):
    """Metal or plastic that slides along."""
    t = time(seconds)
    return even(band(noise(t), low, high)) * np.sin(np.pi * t / seconds).clip(0) ** 0.7


def gun(seconds, click, body, body_half, thump, thump_half, tail, tail_half, tail_high, drive, machine=()):
    t = time(seconds)
    n = len(t)
    snap = band(noise(t), 2500, 14000) * fall(t, 0.004, 0.0002) * click
    crack = band(noise(t), body[0], body[1]) * fall(t, body_half)
    low = drop(t, thump[0], thump[1], 38) * fall(t, thump_half, 0.001)
    front = hot(snap + even(crack) + 0.45 * low, drive)
    back = np.zeros(n)
    for wait, share in [(0.021, 0.5), (0.037, 0.4), (0.061, 0.32), (0.094, 0.25), (0.147, 0.18)]:
        if wait < seconds * 0.5:
            back += late(band(front, 120, tail_high * (1 - wait * 3)), wait * random.uniform(0.9, 1.1), n) * share
    wash = even(band(noise(t), 90, tail_high)) * fall(t, tail_half, 0.02)
    out = 0.7 * low + front + tail * (back + 0.5 * wash)
    for wait, pitches, half, loud in machine:
        out += late(tick(pitches, half), wait, n) * loud
    return out


def far(sound, seconds, high):
    """The same shot from across the map: no click, all boom and echo."""
    t = time(seconds)
    base = band(late(sound, 0.0, len(t)), 110, high)
    out = base.copy()
    for wait, share in [(0.06, 0.55), (0.13, 0.42), (0.22, 0.3), (0.36, 0.2)]:
        if wait < seconds * 0.6:
            out += late(band(base, 60, high * 0.7), wait, len(t)) * share
    return out + 0.05 * even(band(noise(t), 80, high * 0.5)) * fall(t, 0.16, 0.03)


def gliding(pitch):
    """The angle of a tone whose pitch is given for every sample."""
    return np.cumsum(pitch) / RATE * 2 * np.pi


# --- Shots ---

for take in range(1, 4):
    # A short heavy boom with a hard front, and the big slide that comes after.
    deagle = gun(0.8, 1.9, (240, 4800), 0.034, (185, 44), 0.062, 0.55, 0.12, 2900, 3.0,
                 [(0.055, (980, 1650, 2900), 0.012, 0.11), (0.105, (1250, 2150, 3900), 0.010, 0.10)])
    write(f"deagle_{take}", deagle, 0.9)
    # Dry, and as thin as it can be: one comes every 67 thousandths of a second.
    uzi = gun(0.17, 1.3, (950, 8200), 0.0085, (270, 130), 0.0085, 0.20, 0.018, 4600, 1.5,
              [(0.030, (2600, 4150, 6300), 0.005, 0.11)])
    write(f"uzi_{take}", uzi, 0.66, 0.05)
    # Like a pistol, and then it rings like a struck glass.
    golden = gun(1.25, 1.6, (420, 6200), 0.024, (200, 62), 0.045, 0.45, 0.10, 3600, 2.4)
    t = time(1.25)
    bell = sum(np.sin(2 * np.pi * pitch * t + random.uniform(0, 6)) * fall(t, half, 0.004) * loud
               for pitch, half, loud in [(1318.5, 0.20, 1.0), (1322.9, 0.20, 0.7), (2637, 0.14, 0.55), (3951, 0.10, 0.35), (5917, 0.06, 0.22), (1975.5, 0.16, 0.4)])
    golden = even(golden) + 0.17 * even(bell)
    write(f"golden_{take}", golden, 0.85, 0.1)
    # The rails let go: a crack, a zap that dives, and air that fizzles out.
    t = time(1.3)
    zap = np.sin(gliding(95 + 3900 * np.exp(-t * 46)) + 2.2 * np.sin(gliding(61 + 900 * np.exp(-t * 30)))) * fall(t, 0.050, 0.0004)
    sparks = np.where(random.random(len(t)) < 0.012 * np.exp(-t * 7), noise(t), 0)
    fizz = band(noise(t), 2600, 9500) * fall(t, 0.085, 0.01) * (0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 100 * t)))
    railgun = even(gun(1.3, 2.0, (330, 8800), 0.026, (150, 36), 0.095, 0.6, 0.20, 3200, 3.2))
    railgun = hot(railgun + 0.65 * zap, 1.5) + 0.10 * even(fizz) + 0.22 * even(band(sparks, 1500, 9000))
    write(f"railgun_{take}", railgun, 0.94, 0.1)
write("deagle_far", far(deagle, 1.0, 1900), 0.85)
write("uzi_far", far(uzi, 0.26, 2600), 0.5, 0.08)
write("golden_far", even(far(golden, 1.2, 2300)) + 0.10 * late(even(bell), 0.0, int(1.2 * RATE)), 0.8)
write("railgun_far", far(railgun, 1.5, 2200), 0.92)

# --- The railgun charges. As long as RailgunTuning.charge_time, and a little more ---

FULL = 1.0
t = time(FULL + 0.15)
share = np.minimum(t / FULL, 1)
pitch = 70 * 2 ** (2.9 * share ** 1.25)
hum = sum(np.sin(k * gliding(pitch) + k) * loud for k, loud in [(1, 1.0), (2, 0.55), (3, 0.42), (5, 0.20), (7, 0.10)])
whine = np.sin(gliding(900 + 2300 * share ** 2)) * share ** 2 * 0.20
# Each of the five coils comes on with a knock, as they light up.
knock = time(0.12)
knocks = sum(late(0.7 * drop(knock, 240 + 45 * i, 90, 40) * fall(knock, 0.018, 0.001) + 0.25 * tick((1700 + 260 * i, 2900 + 300 * i), 0.008, 0.3, 0.12),
                  FULL * (0.04 + 0.17 * i), len(t)) for i in range(5))
beat = 1 - 0.35 * (0.5 + 0.5 * np.sin(gliding(9 + 34 * share)))
write("railgun_charge", hot(hum * beat * (0.25 + 0.75 * share) * np.minimum(t / 0.05, 1) + whine, 1.2) + 0.55 * knocks
      + 0.10 * even(band(noise(t), 2500, 8000)) * share ** 2, 0.72, 0.05)
t = time(0.45)  # Let go too early: it runs down.
run = gliding(330 * np.exp(-t * 6) + 45)
write("railgun_down", np.sin(run) * fall(t, 0.11, 0.004) + 0.3 * np.sin(2 * run) * fall(t, 0.07, 0.004), 0.5, 0.1)

# --- Reloads ---


def sequence(seconds, *parts):
    out = np.zeros(int(seconds * RATE))
    for wait, sound, loud in parts:
        out += late(sound, wait, len(out)) * loud
    return out


write("pistol_out", sequence(0.22, (0, tick((1900, 3100, 4600), 0.006), 0.7), (0.015, rub(0.11, 900, 5200), 0.35), (0.12, tick((620, 1130), 0.012), 0.3)), 0.6)
write("pistol_in", sequence(0.24, (0, rub(0.07, 800, 4800), 0.3), (0.065, tick((540, 980, 1900, 3300), 0.014), 1.0), (0.085, tick((2300, 3900), 0.006), 0.5)), 0.7)
write("pistol_slide", sequence(0.26, (0, rub(0.05, 1200, 6500), 0.35), (0.045, tick((760, 1420, 2650, 4300), 0.016), 1.0), (0.060, tick((1900, 3500), 0.008), 0.45)), 0.75)
write("uzi_out", sequence(0.20, (0, tick((2300, 3600, 5400), 0.005), 0.8), (0.012, rub(0.09, 1300, 6500), 0.35)), 0.55)
write("uzi_in", sequence(0.20, (0, rub(0.05, 1000, 5600), 0.3), (0.045, tick((720, 1350, 2600, 4400), 0.011), 1.0)), 0.65)
write("uzi_bolt", sequence(0.24, (0, tick((1500, 2700, 4100), 0.007), 0.6), (0.02, rub(0.06, 1500, 7000), 0.3), (0.085, tick((930, 1780, 3100, 5200), 0.012), 1.0)), 0.65)
t = time(0.5)
write("cell_out", sequence(0.5, (0, tick((1250, 2100, 3400), 0.010), 0.7), (0.02, even(band(noise(t), 1800, 8000) * fall(t, 0.07, 0.01)), 0.32), (0.06, rub(0.16, 500, 3000), 0.3)), 0.6, 0.08)
t = time(0.3)
write("cell_in", sequence(0.42, (0, rub(0.06, 500, 3200), 0.3), (0.055, tick((380, 720, 1300, 2500), 0.022, 0.6, 0.2), 1.0),
                          (0.085, even(np.sin(gliding(120 + 260 * t)) * fall(t, 0.08, 0.01)), 0.35)), 0.75, 0.08)
write("cell_lever", sequence(0.28, (0, rub(0.08, 900, 4200), 0.35), (0.075, tick((610, 1180, 2200, 3700), 0.018), 1.0)), 0.7)
t = time(0.5)
write("golden_open", sequence(0.5, (0, tick((1750, 2850, 4700), 0.008), 0.8), (0.05, tick((880, 1640, 2980), 0.020), 0.5), (0.05, even(ring(t, (2637, 3951), 0.05, 0)), 0.18)), 0.55, 0.1)
write("golden_load", sequence(0.5, (0, rub(0.06, 1800, 7500), 0.25), (0.055, tick((2150, 3900, 6100), 0.012), 0.8), (0.055, even(ring(t, (2637, 5274), 0.06, 0)), 0.30)), 0.5, 0.1)
write("golden_close", sequence(0.5, (0, tick((690, 1290, 2450, 4200), 0.018), 1.0), (0.004, even(ring(t, (1318, 2637), 0.07, 0)), 0.22)), 0.7, 0.1)

# How loud a burst gets when 15 of them lie over each other every second.
burst = np.zeros(RATE)
for i in range(13):
    burst += late(even(uzi) * 0.66, i / 15, RATE)
print("one shot 0.66, a burst", round(float(np.abs(burst).max()), 3))
