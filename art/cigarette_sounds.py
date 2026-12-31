"""Makes the sounds of the heal, a cigarette smoked whole in one puff.
Run from the project folder: python3 art/cigarette_sounds.py"""
import wave
import numpy as np

RATE = 44100
random = np.random.default_rng(11)


def band(sound, low, high):
    spectrum = np.fft.rfft(sound)
    pitch = np.fft.rfftfreq(len(sound), 1 / RATE)
    keep = 1 / (1 + (pitch / high) ** 4) * (1 - 1 / (1 + (pitch / low) ** 4))
    return np.fft.irfft(spectrum * keep, len(sound))


def noise(t, low, high):
    """Always equally loud, whatever the band."""
    sound = band(random.normal(size=len(t)), low, high)
    return sound / sound.std()


def curve(t, *points):
    """Loudness over time, as (second, value) points."""
    return np.interp(t, *zip(*points))


def moving(t, share, *bands):
    """Noise that glides through the bands as share goes from 0 to 1."""
    place = np.clip(share, 0, 1) * (len(bands) - 1)
    return sum(noise(t, *limits) * np.sqrt(np.clip(1 - np.abs(place - i), 0, 1)) for i, limits in enumerate(bands))


def crackle(t, chance, low, high, decay):
    """Little snaps. Chance is how many a second, over time."""
    snaps = (random.random(len(t)) < chance / RATE) * random.uniform(0.3, 1, len(t)) * random.choice([-1, 1], len(t))
    ring = np.arange(int(RATE * 0.012)) / RATE
    grain = random.normal(size=len(ring)) * np.exp(-ring / decay)
    sound = band(np.convolve(snaps, grain)[:len(t)], low, high)
    return sound / np.abs(sound).max()


def pop(t, at, start, end, decay):
    """A round pop whose pitch glides from start to end."""
    after = np.clip(t - at, 0, None)
    turns = end * after + (start - end) * (1 - np.exp(-after / 0.008)) * 0.008
    return np.sin(2 * np.pi * turns) * np.exp(-after / decay) * (t >= at)


def time(seconds):
    return np.arange(round(RATE * seconds)) / RATE


def write(name, sound, peak):
    sound = band(sound, 40, 16000)
    fade = np.minimum(np.arange(len(sound)) / (RATE * 0.003), 1)
    sound = sound * fade * fade[::-1]
    # Takes out what is left below hearing without moving the ends from 0.
    sound -= sound.sum() / (fade * fade[::-1]).sum() * fade * fade[::-1]
    sound *= peak / np.abs(sound).max()
    with wave.open(f"audio/{name}.wav", "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(np.round(sound * 32767).astype("<i2").tobytes())


t = time(1.2)  # Up to the lips, all of it in one breath, and a stop.
rustle = noise(t, 900, 4500) * curve(t, (0, 0), (0.03, 1), (0.07, 0.35), (0.1, 0.9), (0.15, 0.2), (0.18, 0))
lips = pop(t, 0.165, 380, 900, 0.009)
burned = (t - 0.2) / 0.92
breath = curve(t, (0.195, 0), (0.25, 0.4), (0.75, 0.75), (1.1, 1), (1.122, 0))
air = moving(t, burned, (250, 900), (500, 1700), (900, 3000), (1500, 5000)) * breath
burning = curve(t, (0.2, 0), (0.24, 0.3), (1.1, 1), (1.122, 0))
sizzle = noise(t, 5000, 12000) * burning ** 2
snaps = crackle(t, 40 + 500 * np.clip(burned, 0, 1) ** 2, 1500, 9000, 0.0015) * burning
cork = pop(t, 1.128, 900, 320, 0.013)
write("cigarette_puff", 0.035 * rustle + 0.3 * lips + 0.2 * air + 0.06 * sizzle + 0.55 * snaps + 0.75 * cork, 0.75)

t = time(0.7)  # Aaah. Two soft vowel bands in the breath make it a mouth.
breath = curve(t, (0, 0), (0.06, 0.8), (0.14, 1), (0.35, 0.55), (0.55, 0.18), (0.7, 0))
air = moving(t, t / 0.6, (700, 2600), (450, 1700), (250, 1000), (150, 600))
mouth = moving(t, t / 0.6, (750, 1000), (600, 850), (450, 650))
write("cigarette_exhale", (air + 0.45 * mouth) * breath, 0.5)

t = time(0.25)  # A soft pat, then crumbs.
pat = noise(t, 120, 900) * np.minimum(t / 0.004, 1) * np.exp(-t / 0.022)
dust = noise(t, 1200, 5000) * np.minimum(t / 0.008, 1) * np.exp(-t / 0.05)
crumbs = crackle(t, 260 * np.exp(-t / 0.08), 1200, 6000, 0.001) * np.exp(-t / 0.09)
write("ash_fall", pat + 0.22 * dust + 0.9 * crumbs, 0.45)

t = time(0.7)  # Healed: two warm notes going up, with a little breath in them.
notes = sum(np.sin(2 * np.pi * pitch * np.clip(t - at, 0, None)) * np.exp(-np.clip(t - at, 0, None) / 0.16)
            * np.clip((t - at) / 0.012, 0, 1) * loud
            for pitch, at, loud in [(392, 0, 0.8), (784, 0, 0.15), (587.3, 0.1, 1), (1174.7, 0.1, 0.18)])
write("healed", notes + 0.03 * noise(t, 1500, 6000) * np.exp(-t / 0.12), 0.45)
