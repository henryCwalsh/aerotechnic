"""Makes the sounds of the grimoire, the shuriken and the bola, and of somebody
who burns.
Run from the project folder: python3 art/magic_sounds.py"""
import wave
import numpy as np

RATE = 44100
random = np.random.default_rng(31)


def band(sound, low, high):
    spectrum = np.fft.rfft(sound)
    pitch = np.fft.rfftfreq(len(sound), 1 / RATE)
    keep = 1 / (1 + (pitch / high) ** 4) * (1 - 1 / (1 + (pitch / low) ** 4))
    return np.fft.irfft(spectrum * keep, len(sound))


def write(name, sound, peak, loops=False):
    sound = sound / np.abs(sound).max() * peak
    if not loops:
        fade = min(500, len(sound) // 4)
        sound[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(f"audio/{name}.wav", "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())


def time(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(t):
    return random.normal(size=len(t))


def even(sound):
    return sound / np.abs(sound).max()


def hump(t, middle, wide):
    return np.exp(-((t - middle) / wide) ** 2)


def ring(t, start, pitches, fade, loud):
    """Something hard and small that is struck."""
    since = np.maximum(t - start, 0)
    out = sum(np.sin(2 * np.pi * p * since) * np.exp(-since * fade * (1 + i * 0.4)) / (1 + i * 0.5) for i, p in enumerate(pitches))
    return np.where(t >= start, out + 0.8 * noise(t) * np.exp(-since * 900), 0) * loud


def knock(t, start, low, fade, loud):
    """A dull blow: a pitch that falls, and a little noise."""
    since = np.maximum(t - start, 0)
    tone = np.sin(2 * np.pi * (low * since + low * 0.02 * (1 - np.exp(-since * 50))))
    return np.where(t >= start, (tone + 0.5 * band(noise(t), 200, 1400)) * np.exp(-since * fade), 0) * loud


def crackle(t, count, low=600, high=3200):
    out = np.zeros(len(t))
    for at in random.uniform(0, t[-1], count):
        i = int(at * RATE)
        pop = time(0.010)
        pop = np.sin(2 * np.pi * random.uniform(low, high) * pop) * np.exp(-pop * 520) * random.uniform(0.15, 1.0) ** 2
        end = min(len(pop), len(out) - i)
        out[i:i + end] += pop[:end]
    return out


# Old paper: a slide, a bend with many small ticks, and it falls flat.
t = time(0.40)
paper = even(band(noise(t), 1800, 7500)) * (0.5 * hump(t, 0.09, 0.06) + 0.9 * hump(t, 0.22, 0.05) * (0.6 + 0.4 * np.sin(2 * np.pi * 47 * t)))
ticks = crackle(t, 70, 1800, 5200) * (hump(t, 0.20, 0.09))
flat = even(band(noise(t), 300, 1800)) * np.where(t > 0.30, np.exp(-(t - 0.30) * 70), 0)
write("page_turn", paper + 0.8 * ticks + 0.6 * flat, 0.45)

# The covers meet, with the air between the pages.
t = time(0.34)
write("book_shut", 0.5 * even(band(noise(t), 500, 2600)) * hump(t, 0.07, 0.035) + knock(t, 0.085, 120, 26, 1.0) + ring(t, 0.10, [2600, 3900], 90, 0.14), 0.6)

# It catches, and rushes away.
t = time(0.85)
rush = even(band(noise(t), 140, 1500)) * np.minimum(t / 0.018, 1) * np.exp(-np.maximum(t - 0.05, 0) * 6.0)
high = even(band(noise(t), 1500, 6000)) * np.minimum(t / 0.008, 1) * np.exp(-t * 13)
flutter = 0.72 + 0.28 * np.sin(2 * np.pi * (31 * t - 9 * t ** 2))
body = np.sin(2 * np.pi * (62 * t + 3.2 * (1 - np.exp(-t * 16)))) * np.exp(-t * 11)
write("fire_cast", rush * flutter + 0.50 * high + 0.75 * body + 0.35 * crackle(t, 60) * np.exp(-t * 3), 0.85)

# The same fire bursting on something.
t = time(0.7)
burst = even(band(noise(t), 90, 1100)) * np.minimum(t / 0.006, 1) * np.exp(-t * 8.5)
write("fire_land", burst + 0.35 * even(band(noise(t), 1200, 5000)) * np.exp(-t * 16) + 0.5 * crackle(t, 110) * np.exp(-t * 5) + 0.6 * np.sin(2 * np.pi * 54 * t) * np.exp(-t * 13), 0.8)

# Burns on and on: made in a circle, so it has no end.
t = time(2.4)
around = 2 * np.pi * t / 2.4
roar = even(band(noise(t), 110, 800)) * (0.72 + 0.16 * np.sin(around * 19 + 1) + 0.12 * np.sin(around * 31))
hiss = even(band(noise(t), 1500, 5200)) * (0.5 + 0.3 * np.sin(around * 13))
pops = crackle(t, 130)
pops[-600:] *= np.linspace(1, 0, 600)
write("burning", roar + 0.16 * hiss + 0.55 * pops, 0.6, loops=True)

# Thin steel cutting the air: short, high, with its turns in it.
t = time(0.30)
air = even(band(noise(t), 1400, 6500)) * hump(t, 0.055, 0.045)
turns = 0.55 + 0.45 * np.sin(2 * np.pi * 46 * t)
write("star_throw", air * turns + 0.13 * np.sin(2 * np.pi * (3900 * t - 2400 * t ** 2)) * hump(t, 0.06, 0.05) + 0.4 * even(band(noise(t), 400, 1400)) * hump(t, 0.03, 0.025), 0.6)

# A tip goes in and the rest of it sings for a moment.
t = time(0.55)
shiver = 1 + 0.35 * np.sin(2 * np.pi * 38 * t) * np.exp(-t * 9)
write("star_stick", ring(t, 0.0, [3150, 4720, 6890], 13, 0.42) * shiver + knock(t, 0.0, 210, 60, 1.0), 0.7)

# Into cloth and what is under it: dull, with only a hint of steel.
t = time(0.26)
write("star_hit", knock(t, 0.0, 130, 34, 1.0) + 0.5 * even(band(noise(t), 700, 3000)) * np.exp(-t * 55) + ring(t, 0.0, [3150], 70, 0.12), 0.7)

# Three balls around a hand: each passes the ear twice in a turn.
t = time(0.72)
whirl = np.zeros(len(t))
for i, at in enumerate(np.arange(0.08, 0.68, 0.105)):
    whirl += even(band(noise(t), 220 + 22 * i, 850 + 130 * i)) * hump(t, at, 0.034) * (0.5 + 0.10 * i)
write("bola_whirl", whirl * np.minimum((0.72 - t) / 0.12, 1), 0.5)

# Let go: one wide breath of air and the cords humming away.
t = time(0.55)
swoosh = even(band(noise(t), 200, 1300)) * hump(t, 0.07, 0.055)
hum = sum(even(band(noise(t), 260, 1000)) * hump(t, 0.17 + 0.085 * i, 0.028) * 0.5 * 0.68 ** i for i in range(4))
write("bola_throw", swoosh + hum + 0.3 * np.sin(2 * np.pi * (95 * t - 40 * t ** 2)) * hump(t, 0.06, 0.05), 0.7)

# Around and around the legs, each time tighter, and the balls knock together.
t = time(0.62)
laps = np.zeros(len(t))
for i, at in enumerate([0.02, 0.13, 0.215, 0.28]):
    laps += even(band(noise(t), 600, 2600)) * hump(t, at, 0.022) * (0.45 + 0.1 * i)
wood = knock(t, 0.30, 330, 55, 0.8) + knock(t, 0.345, 410, 60, 0.6) + knock(t, 0.40, 300, 50, 0.5)
creak = np.sin(2 * np.pi * (170 * t + 0.6 * np.sin(2 * np.pi * 21 * t))) * hump(t, 0.33, 0.06) * 0.35
write("bola_wrap", laps + wood + creak, 0.8)

# The cords slip off and the balls drop.
t = time(0.55)
slip = even(band(noise(t), 500, 3000)) * hump(t, 0.07, 0.05) * (0.7 + 0.3 * np.sin(2 * np.pi * 34 * t))
write("bola_free", 0.7 * slip + knock(t, 0.20, 190, 42, 0.8) + knock(t, 0.27, 230, 46, 0.5) + knock(t, 0.37, 170, 46, 0.3), 0.6)
