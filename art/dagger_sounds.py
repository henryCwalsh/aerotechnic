"""Makes the sounds of the dagger: drawn out of its sheath, and the stab.
Run from the project folder: python3 art/dagger_sounds.py"""
import wave
import numpy as np

RATE = 44100
random = np.random.default_rng(57)


def band(sound, low, high):
    spectrum = np.fft.rfft(sound)
    pitch = np.fft.rfftfreq(len(sound), 1 / RATE)
    keep = 1 / (1 + (pitch / high) ** 4) * (1 - 1 / (1 + (pitch / low) ** 4))
    return np.fft.irfft(spectrum * keep, len(sound))


def write(name, sound, peak):
    sound = sound / np.abs(sound).max() * peak
    sound[-500:] *= np.linspace(1, 0, 500)
    with wave.open(f"audio/{name}.wav", "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())


t = np.arange(int(RATE * 0.42)) / RATE
# Steel along leather, higher and higher, then the blade rings for a moment.
slide = np.clip((t - 0.015) / 0.12, 0, 1)
scrape = band(random.normal(size=len(t)), 1800, 5200) * (1 - slide) + band(random.normal(size=len(t)), 4200, 9500) * slide
scrape *= np.minimum(t / 0.02, 1) * np.where(t < 0.13, 0.5 + slide * 0.5, np.exp(-np.maximum(t - 0.13, 0) * 55))
since = np.maximum(t - 0.115, 0)
ring = sum(np.sin(2 * np.pi * p * since) * np.exp(-since * f) * a for p, f, a in [(3180, 17, 0.5), (5240, 22, 0.4), (7910, 30, 0.25)])
# The air, as the arm goes out.
push = band(random.normal(size=len(t)), 350, 1700) * np.exp(-((t - 0.215) / 0.035) ** 2)
write("dagger", scrape / np.abs(scrape).max() * 0.7 + np.where(t >= 0.115, ring, 0) * 0.28 + push / np.abs(push).max() * 0.75, 0.6)
