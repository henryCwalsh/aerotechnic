"""Makes the Avatar's sounds: slide, ground pound, wall step and full charge.
Short and quiet on purpose. Run from the project folder: python3 art/move_sounds.py"""
import wave
import numpy as np

RATE = 44100
random = np.random.default_rng(7)


def low_pass(sound, cutoff):
    spectrum = np.fft.rfft(sound)
    pitch = np.fft.rfftfreq(len(sound), 1 / RATE)
    return np.fft.irfft(spectrum / (1 + (pitch / cutoff) ** 4), len(sound))


def write(name, sound, peak):
    sound = sound / np.abs(sound).max() * peak
    fade = min(300, len(sound) // 4)
    sound[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(f"audio/{name}.wav", "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())


def time(seconds):
    return np.arange(int(RATE * seconds)) / RATE


t = time(0.32)  # Cloth and boots scraping over concrete.
grit = random.normal(size=len(t))
scrape = low_pass(grit, 1500) - low_pass(grit, 350)
write("slide", scrape * np.minimum(t / 0.012, 1) * np.exp(-t * 9) * (1 + 0.4 * np.sin(t * 190)), 0.5)

t = time(0.5)  # A deep thud with a little rubble.
thud = np.sin(2 * np.pi * (42 * t + 60 * (1 - np.exp(-t * 28)) / 28)) * np.exp(-t * 9)
rubble = low_pass(random.normal(size=len(t)), 900) * np.exp(-t * 20)
write("pound", thud + 1.6 * rubble, 0.8)

t = time(0.09)  # A sole against a wall.
write("step", low_pass(random.normal(size=len(t)), 700) * np.exp(-t * 55) + 0.5 * np.sin(2 * np.pi * 110 * t) * np.exp(-t * 50), 0.6)

t = time(0.14)  # A soft tick.
write("charged", np.sin(2 * np.pi * 620 * t) * np.minimum(t / 0.004, 1) * np.exp(-t * 32), 0.4)
