"""Makes the sounds of Core Run: the core, its goals and the kickoff.
Run from the project folder with any Python that has numpy, such as the one
inside Blender: python art/core_sounds.py"""
import wave
import numpy as np

RATE = 44100
random = np.random.default_rng(23)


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


def tone(pitch, *parts):
    """A tone whose pitch may change over time, with overtones as (times, loudness)."""
    turn = 2 * np.pi * np.cumsum(pitch) / RATE
    return sum(loud * np.sin(turn * times) for times, loud in parts or [(1, 1)])


def hit(t, at, decay, attack=0.001):
    """Loud at once, then fading."""
    after = np.clip(t - at, 0, None)
    return np.minimum(after / attack, 1) * np.exp(-after / decay) * (t >= at)


def metal(t, at, base, decay, *ratios):
    """Ringing metal: overtones that do not fit together. High ones fade first."""
    return sum(np.sin(2 * np.pi * base * r * (t - at) + i) * hit(t, at, decay / (1 + 0.6 * i)) / (1 + 0.35 * i) for i, r in enumerate(ratios))


def time(seconds):
    return np.arange(round(RATE * seconds)) / RATE


def write(name, sound, peak, fade_out=0.012, low=45):
    sound = band(sound, low, 15000)
    count = np.arange(len(sound))
    fade = np.minimum(count / (RATE * 0.0015), 1) * np.minimum(count[::-1] / (RATE * fade_out), 1)
    sound = sound * fade
    # Takes out what is left below hearing without moving the ends from 0.
    sound -= sound.sum() / fade.sum() * fade
    sound = np.tanh(1.3 * sound / np.abs(sound).max())
    sound *= fade
    sound *= peak / np.abs(sound).max()
    with wave.open(f"audio/{name}.wav", "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(np.round(sound * 32767).astype("<i2").tobytes())


t = time(0.25)  # The magnets grab it in two quick steps, and it hums in the hand.
clack = metal(t, 0.004, 620, 0.022, 1, 2.31, 3.87, 5.4) + 0.75 * metal(t, 0.026, 840, 0.030, 1, 2.17, 3.4, 5.1)
snap = noise(t, 1800, 9000) * (hit(t, 0.004, 0.004) + 0.7 * hit(t, 0.026, 0.005))
thump = tone(95 + 120 * np.exp(-t / 0.012)) * hit(t, 0.004, 0.035, 0.002)
hum = tone(np.full(len(t), 110.0), (1, 1), (2, 0.6), (3.01, 0.45), (4.02, 0.2)) * curve(t, (0, 0), (0.03, 0.2), (0.07, 1), (0.14, 0.7), (0.25, 0))
write("core_catch", 0.75 * clack + 0.45 * snap + 0.6 * thump + 0.32 * hum, 0.75)

t = time(0.3)  # A kick, and air that is torn away with a zip.
punch = tone(70 + 190 * np.exp(-t / 0.018)) * hit(t, 0, 0.050, 0.002)
air = moving(t, t / 0.2, (900, 3200), (1600, 6000), (700, 2600), (300, 1200)) * curve(t, (0, 0), (0.015, 0.9), (0.05, 1), (0.13, 0.45), (0.3, 0))
zip_ = tone(320 + 1500 * np.exp(-t / 0.055), (1, 1), (2, 0.3)) * curve(t, (0, 0), (0.01, 0.8), (0.05, 1), (0.16, 0.25), (0.26, 0))
write("core_throw", 1.0 * punch + 0.27 * air + 0.24 * zip_, 0.75)

t = time(0.2)  # Heavy, with the cage ringing a little.
body = tone(78 + 110 * np.exp(-t / 0.010)) * hit(t, 0, 0.048, 0.0015)
ring = metal(t, 0, 410, 0.040, 1, 1.83, 2.74, 4.19)
grit = noise(t, 900, 5000) * hit(t, 0, 0.006)
write("core_bounce", 0.9 * body + 0.55 * ring + 0.35 * grit, 0.75)

t = time(0.35)  # The hold breaks, the hum slides down and sparks fly.
crack = noise(t, 1500, 10000) * hit(t, 0.002, 0.009) + 0.8 * metal(t, 0.002, 900, 0.03, 1, 1.71, 2.9)
wobble = 1 + 0.35 * np.sign(np.sin(2 * np.pi * (34 * t + 60 * t * t)))
fall = tone(130 + 620 * np.exp(-t / 0.09), (1, 1), (1.503, 0.5), (3, 0.25)) * wobble * curve(t, (0, 0), (0.012, 1), (0.12, 0.6), (0.33, 0))
snaps = (random.random(len(t)) < 260 * np.exp(-t / 0.1) / RATE) * random.uniform(-1, 1, len(t))
grain = np.exp(-np.arange(400) / 45) * random.normal(size=400)
sparks = np.convolve(snaps, grain)[:len(t)]
hiss = moving(t, t / 0.3, (3000, 9000), (900, 3500), (300, 1500)) * curve(t, (0, 0), (0.02, 1), (0.1, 0.4), (0.33, 0))
write("core_lost", 0.45 * crack + 0.40 * fall + 0.35 * sparks + 0.14 * hiss, 0.7)

t = time(1.6)  # A deep blow, and a chord that climbs step by step and rings out.
boom = tone(42 + 95 * np.exp(-t / 0.055)) * hit(t, 0, 0.30, 0.003)
blast = moving(t, t / 0.6, (200, 3500), (120, 1400), (80, 500)) * hit(t, 0, 0.16, 0.002)
chord = np.zeros(len(t))
for i, pitch in enumerate((261.63, 329.63, 392.00, 523.25, 659.26, 783.99)):
    at = 0.05 + 0.062 * i
    ring = np.clip(t - at, 0, None)
    # Slides up into its note.
    bend = pitch * (1 - 0.06 * np.exp(-ring / 0.025))
    voice = tone(bend, (1, 1), (2, 0.42), (3, 0.22), (4, 0.14), (6, 0.07)) + 0.6 * tone(bend * 1.004, (1, 1), (2, 0.5), (3, 0.2))
    chord += voice * hit(t, at, 0.42 + 0.05 * i, 0.010) * (1 - 0.05 * i)
shine = noise(t, 5000, 12000) * curve(t, (0, 0), (0.05, 0.3), (0.42, 1), (0.8, 0.35), (1.5, 0))
write("core_goal", 1.4 * boom + 0.42 * blast + 0.40 * chord + 0.10 * shine, 0.8, 0.25, 30)

t = time(0.12)
beep = tone(np.full(len(t), 660.0), (1, 1), (2, 0.25), (3, 0.12)) * curve(t, (0, 0), (0.004, 1), (0.07, 0.8), (0.12, 0))
write("core_countdown", beep, 0.55)

t = time(0.5)  # An octave higher, with a fifth: go.
horn = sum(tone(np.full(len(t), pitch), (1, 1), (2, 0.45), (3, 0.3), (4, 0.15)) for pitch in (1320.0, 1325.0, 990.0, 660.0))
write("core_go", horn * curve(t, (0, 0), (0.008, 1), (0.10, 0.85), (0.24, 0.6), (0.5, 0)), 0.6, 0.05)
