"""Bake the gold talent outline, moving highlights and corner glint into one TGA."""
from math import atan2, cos, exp, hypot, tau
from pathlib import Path
import struct

output = Path(__file__).resolve().parents[1] / "Arcanum" / "Media" / "TalentShine.tga"
size = 512
data = bytearray(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 0x28))
for y in range(size):
    for x in range(size):
        phase = tau * (8 * (y // 64) + x // 64) / 64
        u, v = x % 64 - 31.5, y % 64 - 31.5
        # Rounded square, with a transparent center and ten pixels for the halo.
        a, b = abs(u) - 17, abs(v) - 17
        d = hypot(max(a, 0), max(b, 0)) + min(max(a, b), 0) - 5
        rim = exp(-(d / 1.35) ** 2)
        halo = exp(-(d / (5 if d > 0 else 2.6)) ** 2)
        sweep = (.5 + .5 * cos(2 * (atan2(v, u) - phase))) ** 9
        dx, dy = abs(u - 20.5), abs(v + 20.5)
        star = exp(-min(dx, dy) * 1.7 - (max(dx, dy) / 7) ** 2)
        glint = star * max(0, cos(phase + tau / 8)) ** 18
        alpha = min(1, .77 * rim + halo * (.35 + .13 * cos(phase) + .45 * sweep) + glint)
        light = min(1, rim * (.42 + .58 * sweep) + glint)
        data.extend((int(12 + 225 * light), int(136 + 119 * light), 255, round(255 * alpha)))
output.write_bytes(data)
