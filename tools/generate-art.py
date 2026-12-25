"""Generate Arcanum's circular UI textures without external dependencies."""
import math
from pathlib import Path
import struct
import zlib

ROOT = Path(__file__).resolve().parents[1]
SIZE = 128
MANA_SIZE = 256
MANA_SEGMENTS = 16  # Matches manaSegments in UI/Circle.lua.


def pixels(kind):
    result = bytearray()
    for y in range(SIZE):
        for x in range(SIZE):
            u, v = (x + 0.5 - SIZE / 2) / (SIZE / 2), (y + 0.5 - SIZE / 2) / (SIZE / 2)
            radius = math.hypot(u, v)
            alpha = max(0, min(1, (0.99 - radius) * SIZE / 2))
            if kind == "CircleMask":
                color = (255, 255, 255)
            elif kind == "Ring":
                ring = math.exp(-((radius - 0.925) / 0.024) ** 2)
                inner = math.exp(-((radius - 0.86) / 0.01) ** 2) * 0.5
                alpha *= max(ring, inner)
                color = (90, 185, 245)
            elif kind == "ProcReady":
                core = math.exp(-((radius - 0.81) / 0.045) ** 2)
                halo = math.exp(-((radius - 0.81) / 0.13) ** 2) * 0.65
                alpha *= max(core, halo)
                color = (255, 215, 90)
            else:
                depth = math.sqrt(max(0, 1 - radius * radius))
                light = max(0, (-u * 0.35 - v * 0.5 + depth * 0.6))
                glint = math.exp(-((u + 0.32) ** 2 + (v + 0.38) ** 2) / 0.018)
                swirl = (0.5 + 0.5 * math.sin(math.atan2(v, u) * 3 + radius * 20)) * depth
                ring = math.exp(-((radius - 0.925) / 0.022) ** 2)
                color = (
                    min(255, int(8 + 32 * light + 95 * glint + 55 * ring)),
                    min(255, int(24 + 85 * light + 25 * swirl + 110 * glint + 110 * ring)),
                    min(255, int(60 + 125 * light + 35 * swirl + 90 * glint + 85 * ring)),
                )
            result.extend((*color, int(alpha * 255)))
    return bytes(result)


def mana_pixels(kind):
    """Sixteen-block mana ring: the empty bezel, or one lit block at 12 o'clock."""
    result = bytearray()
    step = 2 * math.pi / MANA_SEGMENTS
    for y in range(MANA_SIZE):
        for x in range(MANA_SIZE):
            # Work in texture pixels so edges stay about one pixel soft.
            u, v = x + 0.5 - MANA_SIZE / 2, y + 0.5 - MANA_SIZE / 2
            radius = math.hypot(u, v)
            angle = math.atan2(u, -v)
            if kind == "ManaRing":
                angle = (angle % step) - step / 2
            along, across = radius * math.cos(angle), radius * math.sin(angle)
            edge = along * math.tan(step / 2) - abs(across)
            block = max(0, min(1, radius - 103)) * max(0, min(1, 120 - radius))
            block *= max(0, min(1, edge - 1.5)) if abs(angle) < step / 2 else 0
            depth = max(0, min(1, (radius - 103) / 17))
            if kind == "ManaSegment":
                shade = 0.78 + 0.22 * math.sin(math.pi * depth)
                color, alpha = (int(255 * shade),) * 3, block
            else:
                bezel = max(0, min(1, radius - 92)) * max(0, min(1, 125 - radius))
                shade = 10 + block * (48 + 26 * depth)
                color, alpha = (int(shade * 0.92), int(shade), int(shade * 1.14)), bezel * 0.94
            result.extend((*color, int(alpha * 255)))
    return bytes(result)


def png(rgba, size):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
    raw = b"".join(b"\0" + rgba[y * size * 4:(y + 1) * size * 4] for y in range(size))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b"")


media = ROOT / "Arcanum" / "Media"
preview = ROOT / "work" / "art-preview"
media.mkdir(parents=True, exist_ok=True)
preview.mkdir(parents=True, exist_ok=True)
for name in ("Orb", "CircleMask", "Ring", "ProcReady", "ManaRing", "ManaSegment"):
    mana = name.startswith("Mana")
    size = MANA_SIZE if mana else SIZE
    rgba = mana_pixels(name) if mana else pixels(name)
    bgra = bytearray(rgba)
    for index in range(0, len(bgra), 4):
        bgra[index], bgra[index + 2] = bgra[index + 2], bgra[index]
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 0x28)
    (media / (name + ".tga")).write_bytes(header + bgra)
    (preview / (name + ".png")).write_bytes(png(rgba, size))
print("Generated six circular textures with transparent corners.")
