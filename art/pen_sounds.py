"""Makes the sounds of the pen and the butterfly knife: breathing in through the
cartridge, breathing out, the knife's handles and the pen being caught.
Run from the project folder: python3 art/pen_sounds.py"""
import wave
import numpy as np

RATE = 44100
random = np.random.default_rng(23)


def band(sound, low, high):
    spectrum = np.fft.rfft(sound)
    pitch = np.fft.rfftfreq(len(sound), 1 / RATE)
    keep = 1 / (1 + (pitch / high) ** 4) * (1 - 1 / (1 + (pitch / low) ** 4))
    return np.fft.irfft(spectrum * keep, len(sound))


def write(name, sound, peak):
    sound = sound / np.abs(sound).max() * peak
    fade = min(500, len(sound) // 4)
    sound[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(f"audio/{name}.wav", "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())


def time(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def ring(t, start, pitches, fade, loud):
    """Something hard and small that is struck."""
    since = np.maximum(t - start, 0)
    out = sum(np.sin(2 * np.pi * p * since) * np.exp(-since * fade * (1 + i * 0.4)) / (1 + i * 0.5) for i, p in enumerate(pitches))
    tick = random.normal(size=len(t)) * np.exp(-since * 900)
    return np.where(t >= start, out + 0.8 * tick, 0) * loud


# A click of the button, then air and boiling oil.
t = time(0.98)
air = band(random.normal(size=len(t)), 900, 4200) * np.minimum(t / 0.16, 1) * (0.75 + 0.25 * np.sin(2 * np.pi * 5.3 * t))
crackle = np.zeros(len(t))
for at in np.sort(random.uniform(0.10, 0.94, 150)):
    i = int(at * RATE)
    pop = time(0.012)
    pop = np.sin(2 * np.pi * random.uniform(700, 2600) * pop) * np.exp(-pop * 480) * random.uniform(0.2, 1.0)
    crackle[i:i + len(pop)] += pop[:len(crackle) - i]
air *= 1 - np.clip((t - 0.86) / 0.12, 0, 1)
write("pen_inhale", air / np.abs(air).max() + 0.55 * crackle + ring(t, 0.0, [2100, 3300], 260, 0.7), 0.5)

# A long soft breath.
t = time(1.15)
breath = band(random.normal(size=len(t)), 260, 1500) + 0.35 * band(random.normal(size=len(t)), 1500, 5000)
write("pen_exhale", breath * np.minimum(t / 0.09, 1) * np.exp(-np.maximum(t - 0.25, 0) * 3.4), 0.5)

# The pen lands in the hand.
t = time(0.9)
whirl = band(random.normal(size=len(t)), 400, 1500) * np.sin(np.pi * np.clip((t - 0.15) / 0.62, 0, 1)) ** 2
pat = band(random.normal(size=len(t)), 150, 900) * np.where(t > 0.77, np.exp(-np.maximum(t - 0.77, 0) * 60), 0)
write("pen_toss", 0.25 * whirl / np.abs(whirl).max() + pat / np.abs(pat).max(), 0.4)

# Steel handles meeting, at the moments of player/view/knife_motion.gd: [seconds,
# how loud]. Between them the air rushes past the handles.
STEEL = [2350, 3710, 5230, 7400]


def knife(name, seconds, clacks, swings, peak):
    t = time(seconds)
    air = band(random.normal(size=len(t)), 700, 2600)
    air /= np.abs(air).max()
    rush = sum(np.sin(np.pi * np.clip((t - a) / (b - a), 0, 1)) ** 2 for a, b in swings)
    write(name, sum(ring(t, at, STEEL, 75, loud) for at, loud in clacks) + 0.16 * air * rush, peak)


knife("knife_flip", 2.2, [(0.03, 0.25), (0.27, 0.45), (0.45, 0.9), (0.66, 0.4), (0.83, 0.5), (0.90, 1.0), (1.30, 0.45), (1.43, 0.25), (2.03, 1.0)],
      [(0.08, 0.44), (0.52, 0.90), (0.94, 1.32), (1.80, 2.04)], 0.55)
knife("knife_open", 0.62, [(0.07, 0.35), (0.21, 0.45), (0.38, 0.5), (0.45, 1.0)], [(0.06, 0.46)], 0.5)
