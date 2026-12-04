#!/usr/bin/env python3
"""Generate PNG textures for Chain Brothers 3D using only the Python stdlib.

Creates procedurally-generated textures (stone, grass, lava, ice, metal,
wood, sky gradients, character body textures) as valid PNG files. These are
real image assets that give the game visual identity instead of flat colors.
"""
import zlib
import struct
import math
import os
import random


def write_png(path, width, height, pixels):
    """Write a PNG file from a list of RGBA byte tuples.

    pixels: list of (r, g, b, a) tuples, row-major, length = width*height.
    """
    raw = bytearray()
    for y in range(height):
        raw.append(0)  # filter type: none
        for x in range(width):
            idx = y * width + x
            r, g, b, a = pixels[idx]
            raw.append(int(r) & 0xFF)
            raw.append(int(g) & 0xFF)
            raw.append(int(b) & 0xFF)
            raw.append(int(a) & 0xFF)

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return c + struct.pack(">I", crc)

    sig = b"\x89PNG\r\n\x1a\n"
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), 9)
    png = sig + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)
    print(f"  wrote {path} ({width}x{height})")


def noise(px, py, seed=0):
    """Simple deterministic value noise for texture variation."""
    s = (px * 374761393 + py * 668265263 + seed * 1442695) & 0xFFFFFFFF
    s = (s ^ (s >> 13)) * 1274126177 & 0xFFFFFFFF
    s = (s ^ (s >> 16)) & 0xFFFFFFFF
    return s / 0xFFFFFFFF


def make_stone(size=128, base=(90, 85, 80), variation=40, seed=1):
    """Stone/rock texture with cracks and grain."""
    px = []
    for y in range(size):
        for x in range(size):
            n = noise(x, y, seed)
            n2 = noise(x * 2, y * 2, seed + 100) * 0.5
            v = n + n2
            r = max(0, min(255, int(base[0] + (v - 0.5) * variation * 2)))
            g = max(0, min(255, int(base[1] + (v - 0.5) * variation * 2)))
            b = max(0, min(255, int(base[2] + (v - 0.5) * variation * 2)))
            # Add crack lines
            if (x * 7 + y * 13) % 53 < 3:
                r, g, b = r * 0.6, g * 0.6, b * 0.6
            px.append((r, g, b, 255))
    return px


def make_grass(size=128, base=(70, 110, 50), variation=50, seed=2):
    """Grass/earth texture."""
    px = []
    for y in range(size):
        for x in range(size):
            n = noise(x, y, seed)
            n2 = noise(x * 3, y * 3, seed + 50) * 0.4
            v = n + n2
            r = max(0, min(255, int(base[0] + (v - 0.5) * variation)))
            g = max(0, min(255, int(base[1] + (v - 0.5) * variation)))
            b = max(0, min(255, int(base[2] + (v - 0.5) * variation)))
            # Grass blades
            if (x + y * 3) % 7 == 0 and v > 0.5:
                g = min(255, g + 30)
            px.append((r, g, b, 255))
    return px


def make_lava(size=128, seed=3):
    """Lava texture: dark rock with glowing orange cracks."""
    px = []
    for y in range(size):
        for x in range(size):
            n = noise(x, y, seed)
            n2 = noise(x * 2, y * 2, seed + 200) * 0.5
            v = n + n2
            # Base dark rock
            r = int(40 + v * 30)
            g = int(20 + v * 20)
            b = int(15 + v * 15)
            # Glowing cracks
            crack = (x * 5 + y * 11) % 41
            if crack < 4:
                glow = (1.0 - crack / 4.0) * (0.5 + n2)
                r = int(r + 200 * glow)
                g = int(g + 80 * glow)
                b = int(b + 10 * glow)
            elif crack < 8:
                r = int(r + 100)
                g = int(g + 40)
            px.append((min(255, r), min(255, g), min(255, b), 255))
    return px


def make_ice(size=128, seed=4):
    """Ice texture: pale blue with crystalline shards."""
    px = []
    for y in range(size):
        for x in range(size):
            n = noise(x, y, seed)
            n2 = noise(x * 2, y * 2, seed + 300) * 0.5
            v = n + n2
            r = int(180 + v * 40)
            g = int(210 + v * 30)
            b = int(235 + v * 20)
            # Crystal highlights
            if (x * 9 + y * 7) % 37 < 3:
                r = min(255, r + 30)
                g = min(255, g + 30)
                b = min(255, b + 20)
            px.append((r, g, b, 255))
    return px


def make_metal(size=128, seed=5):
    """Metal texture: grey with brushed streaks."""
    px = []
    for y in range(size):
        for x in range(size):
            n = noise(x, y, seed)
            streak = noise(x * 4, 0, seed + 400) * 0.3
            v = n + streak
            r = int(120 + v * 40)
            g = int(125 + v * 40)
            b = int(135 + v * 40)
            px.append((r, g, b, 255))
    return px


def make_wood(size=128, seed=6):
    """Wood texture: brown with grain rings."""
    px = []
    for y in range(size):
        for x in range(size):
            grain = math.sin(x * 0.15 + noise(x, y, seed) * 3) * 0.5 + 0.5
            n = noise(x, y, seed)
            v = grain * 0.7 + n * 0.3
            r = int(90 + v * 60)
            g = int(60 + v * 40)
            b = int(35 + v * 25)
            px.append((r, g, b, 255))
    return px


def make_glow(size=128, base=(100, 180, 255), seed=7):
    """Glowing crystal texture for checkpoints/coins."""
    px = []
    for y in range(size):
        for x in range(size):
            cx, cy = size / 2, size / 2
            dist = math.sqrt((x - cx) ** 2 + (y - cy) ** 2) / (size / 2)
            n = noise(x, y, seed)
            alpha = max(0, int(255 * (1.0 - dist * 0.8) * (0.7 + n * 0.3)))
            r = int(base[0] * (0.7 + n * 0.3))
            g = int(base[1] * (0.7 + n * 0.3))
            b = int(base[2] * (0.7 + n * 0.3))
            px.append((r, g, b, alpha))
    return px


def make_body_texture(size=64, body_color=(80, 150, 240), cloth_color=(50, 85, 150), seed=8):
    """Character body texture: solid color with subtle shading bands."""
    px = []
    for y in range(size):
        for x in range(size):
            n = noise(x, y, seed)
            v = 0.85 + n * 0.3
            r = int(body_color[0] * v)
            g = int(body_color[1] * v)
            b = int(body_color[2] * v)
            px.append((r, g, b, 255))
    return px


def make_sky(size=256, top=(70, 130, 200), bottom=(180, 210, 240), seed=9):
    """Vertical sky gradient."""
    px = []
    for y in range(size):
        t = y / size
        r = int(top[0] * (1 - t) + bottom[0] * t)
        g = int(top[1] * (1 - t) + bottom[1] * t)
        b = int(top[2] * (1 - t) + bottom[2] * t)
        for x in range(size):
            # Add subtle clouds
            n = noise(x, y, seed)
            cloud = max(0, (n - 0.6) * 4) * 30
            px.append((min(255, r + cloud), min(255, g + cloud), min(255, b + cloud), 255))
    return px


def main():
    out_dir = "assets/textures"
    os.makedirs(out_dir, exist_ok=True)

    print("Generating textures...")
    write_png(f"{out_dir}/stone.png", 128, 128, make_stone(seed=1))
    write_png(f"{out_dir}/grass.png", 128, 128, make_grass(seed=2))
    write_png(f"{out_dir}/lava.png", 128, 128, make_lava(seed=3))
    write_png(f"{out_dir}/ice.png", 128, 128, make_ice(seed=4))
    write_png(f"{out_dir}/metal.png", 128, 128, make_metal(seed=5))
    write_png(f"{out_dir}/wood.png", 128, 128, make_wood(seed=6))
    write_png(f"{out_dir}/glow.png", 128, 128, make_glow(seed=7))
    write_png(f"{out_dir}/body_blue.png", 64, 64, make_body_texture(seed=8))
    write_png(f"{out_dir}/sky_blue.png", 256, 128, make_sky(seed=9))
    write_png(f"{out_dir}/sky_dark.png", 256, 128, make_sky(top=(20, 20, 50), bottom=(50, 30, 80), seed=10))
    write_png(f"{out_dir}/sky_red.png", 256, 128, make_sky(top=(30, 10, 5), bottom=(120, 30, 10), seed=11))
    write_png(f"{out_dir}/sky_purple.png", 256, 128, make_sky(top=(20, 10, 40), bottom=(60, 30, 80), seed=12))
    write_png(f"{out_dir}/sky_stars.png", 256, 128, make_sky(top=(5, 5, 20), bottom=(20, 15, 45), seed=13))

    print("Done. Textures generated in", out_dir)


if __name__ == "__main__":
    main()
