"""What the sounds of the game modes are made with. See core_sounds.py and bomb_sounds.py."""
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
