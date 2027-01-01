"""Makes the sounds of Bomb defusal. Run from the project folder with any Python
that has numpy: python art/bomb_sounds.py"""
from sound_tools import *

# The bomb beeps: two close tones in a small box.
t = time(0.16)
write("bomb_beep", tone(np.full(len(t), 2350.0), (1, 1), (1.5, 0.25), (3, 0.12)) * curve(t, (0, 0), (0.003, 1), (0.07, 0.9), (0.11, 0), (0.16, 0)), 0.5)
# A key of its pad.
t = time(0.14)
write("bomb_key", tone(np.full(len(t), 1480.0), (1, 1), (2, 0.3)) * curve(t, (0, 0), (0.004, 0.7), (0.05, 0.6), (0.07, 0), (0.14, 0)) + noise(t, 1500, 7000) * hit(t, 0, 0.006) * 0.5, 0.4)
# Cutting and pulling a wire.
t = time(0.2)
write("bomb_wire", metal(t, 0.0, 2100, 0.03, 1, 1.47, 2.09) * 0.5 + noise(t, 2000, 9000) * (hit(t, 0, 0.01) + 0.5 * hit(t, 0.07, 0.02)), 0.4)
t = time(0.4)
write("bomb_drop", metal(t, 0.0, 420, 0.06, 1, 1.83, 2.71) * 0.6 + noise(t, 90, 900) * hit(t, 0, 0.05) + 0.4 * noise(t, 200, 1500) * hit(t, 0.11, 0.04), 0.5)
t = time(0.45)
write("bomb_taken", tone(np.where(t < 0.1, 660.0, 990.0), (1, 1), (2, 0.25)) * curve(t, (0, 0), (0.006, 0.8), (0.09, 0.5), (0.1, 0.9), (0.28, 0.25), (0.45, 0)) , 0.4)
# It is down: two low strokes and a tense tone above.
t = time(1.9)
write("bomb_planted", sum(tone(np.full(len(t), 98.0), (1, 1), (2, 0.5), (3, 0.25)) * hit(t, a, 0.32, 0.004) for a in (0.0, 0.34)) + 0.35 * tone(587.0 + 4 * np.sin(2 * np.pi * 5 * t), (1, 1), (1.5, 0.4)) * curve(t, (0, 0), (0.34, 0), (0.5, 0.8), (1.1, 0.5), (1.9, 0)), 0.6)
t = time(1.2)
write("bomb_defused", sum(tone(np.full(len(t), p), (1, 1), (2, 0.25), (3, 0.08)) * hit(t, a, 0.35, 0.004) for p, a in ((1046.5, 0.0), (784.0, 0.16), (1318.5, 0.32))), 0.5)
t = time(0.9)
write("round_start", tone(np.full(len(t), 523.0), (1, 1), (2, 0.3), (3, 0.12)) * hit(t, 0, 0.12, 0.004) + tone(np.full(len(t), 784.0), (1, 1), (2, 0.3)) * hit(t, 0.14, 0.28, 0.004), 0.45)
t = time(2.2)
write("round_won", sum(tone(np.full(len(t), p), (1, 1), (2, 0.3), (3, 0.14)) * hit(t, a, 0.7, 0.012) for p, a in ((392.0, 0.0), (523.25, 0.12), (659.25, 0.24), (1046.5, 0.40))), 0.5)
t = time(2.0)
write("round_lost", sum(tone(np.full(len(t), p), (1, 1), (2, 0.35), (3, 0.1)) * hit(t, a, 0.6, 0.015) for p, a in ((392.0, 0.0), (311.1, 0.22), (233.1, 0.48))), 0.45)
# The blast: a crack, a low wave that sinks, and rubble that keeps falling.
t = time(4.2)
low_wave = tone(curve(t, (0, 92), (0.25, 48), (1.2, 30), (4.2, 24)), (1, 1), (2, 0.35)) * curve(t, (0, 0), (0.008, 1), (0.5, 0.75), (2.0, 0.25), (4.2, 0))
crack = noise(t, 700, 9000) * hit(t, 0, 0.06, 0.0008) * 0.9
roar = noise(t, 60, 900) * curve(t, (0, 0), (0.01, 1), (0.35, 0.6), (1.4, 0.2), (4.2, 0))
rubble = sum(noise(t, 500, 4200) * hit(t, a, 0.05) * s for a, s in zip(0.5 + 2.6 * random.random(24) ** 1.4, 0.05 + 0.13 * random.random(24)))
write("bomb_blast", np.tanh(1.5 * (low_wave + crack + 0.6 * roar)) + rubble, 0.92, 0.4, 20)
