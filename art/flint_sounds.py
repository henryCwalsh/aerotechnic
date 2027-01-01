"""Makes the sound of the shotgun's Flint-Knock: a spark, then a deeper and longer
blast than the usual shot. Run from the project folder: python3 art/flint_sounds.py"""
import wave
import numpy as np

RATE = 44100
random = np.random.default_rng(71)


def band(sound, low, high):
    spectrum = np.fft.rfft(sound)
    pitch = np.fft.rfftfreq(len(sound), 1 / RATE)
    keep = 1 / (1 + (pitch / high) ** 4) * (1 - 1 / (1 + (np.maximum(pitch, 1e-3) / low) ** 4))
    return np.fft.irfft(spectrum * keep, len(sound))


def even(sound):
    return sound / np.abs(sound).max()


def noise(t, low, high):
    return even(band(random.normal(size=len(t)), low, high))


def fall(t, half, start=0.0, attack=0.0006):
    """Starts at this second and halves every half seconds."""
    since = np.maximum(t - start, 0)
    return np.minimum(since / attack, 1) * 0.5 ** (since / half)


def write(name, sound, peak):
    sound = even(sound - sound.mean()) * peak
    sound[:8] *= np.linspace(0, 1, 8)
    sound[-2000:] *= np.linspace(1, 0, 2000) ** 2
    with wave.open(f"audio/{name}.wav", "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())


for take in range(1, 4):
    t = np.arange(int(RATE * 1.15)) / RATE
    # Flint on steel, right before the powder goes.
    spark = noise(t, 3200, 12000) * fall(t, 0.005)
    bang = 0.011
    since = np.maximum(t - bang, 0)
    # Falls from 135 to 34 Hz, so it is felt more than heard.
    low = np.sin(2 * np.pi * (34 * since + 101 * (1 - np.exp(-since * 22)) / 22)) * fall(t, 0.105, bang, 0.002)
    crack = noise(t, 170, 3000) * fall(t, 0.050, bang)
    front = np.tanh((1.1 * crack + 0.75 * low + 0.35 * spark) * 3.0)
    out = front + 0.9 * low
    for wait, share in [(0.045, 0.42), (0.083, 0.34), (0.139, 0.26), (0.22, 0.18), (0.33, 0.11)]:
        shift = int(RATE * wait * random.uniform(0.92, 1.08))
        out[shift:] += band(front, 80, 1500)[:-shift] * share
    out += 0.28 * noise(t, 60, 1100) * fall(t, 0.19, 0.02, 0.03)
    write(f"flint_{take}", out, 0.93)
# From across the map: no spark, all boom and echo.
t = np.arange(int(RATE * 1.3)) / RATE
base = band(np.pad(out, (0, len(t) - len(out))), 60, 1100)
far = base.copy()
for wait, share in [(0.08, 0.55), (0.17, 0.42), (0.29, 0.3), (0.45, 0.2)]:
    shift = int(RATE * wait)
    far[shift:] += band(base, 50, 750)[:-shift] * share
write("flint_far", far, 0.85)
