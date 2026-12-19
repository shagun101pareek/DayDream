#!/usr/bin/env python3
"""Generate a 1024×1024 DayDream app icon PNG (no third-party deps)."""

from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path

SIZE = 1024


def png_chunk(tag: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)


def write_png(path: Path, rgba: bytes, width: int, height: int) -> None:
    raw = b"".join(b"\x00" + rgba[y * width * 4 : (y + 1) * width * 4] for y in range(height))
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    path.write_bytes(
        b"\x89PNG\r\n\x1a\n"
        + png_chunk(b"IHDR", ihdr)
        + png_chunk(b"IDAT", zlib.compress(raw, 9))
        + png_chunk(b"IEND", b"")
    )


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def mix(c0: tuple[int, int, int], c1: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(lerp(c0[0], c1[0], t)),
        int(lerp(c0[1], c1[1], t)),
        int(lerp(c0[2], c1[2], t)),
    )


def sd_round_box(px: float, py: float, cx: float, cy: float, half_w: float, half_h: float, r: float) -> float:
    dx = abs(px - cx) - half_w + r
    dy = abs(py - cy) - half_h + r
    outside = math.hypot(max(dx, 0.0), max(dy, 0.0))
    inside = min(max(dx, dy), 0.0)
    return outside + inside - r


def cover(dist: float, soft: float = 1.25) -> float:
    return max(0.0, min(1.0, 0.5 - dist / soft))


def overlay(base: tuple[int, int, int], color: tuple[int, int, int], a: float) -> tuple[int, int, int]:
    if a <= 0:
        return base
    return mix(base, color, a)


def main() -> None:
    wash = (236, 226, 248)
    lilac = (188, 160, 232)
    plum = (118, 88, 164)
    cream = (252, 249, 255)
    ink = (96, 76, 128)
    bubble = (230, 214, 246)

    pixels = bytearray(SIZE * SIZE * 4)
    for y in range(SIZE):
        for x in range(SIZE):
            nx = (x - SIZE / 2) / (SIZE / 2)
            ny = (y - SIZE / 2) / (SIZE / 2)
            rad = min(1.0, math.hypot(nx, ny))
            rgb = mix(wash, lilac, rad * 0.5)

            notebook = cover(sd_round_box(x, y, 512, 520, 302, 370, 88))
            spine = cover(sd_round_box(x, y, 250, 520, 40, 370, 36))
            page = cover(sd_round_box(x, y, 540, 520, 230, 320, 52))
            b1 = cover(math.hypot(x - 720, y - 280) - 68)
            b2 = cover(math.hypot(x - 640, y - 345) - 34)

            rgb = overlay(rgb, mix(lilac, plum, 0.28), notebook)
            rgb = overlay(rgb, plum, spine * 0.95)
            rgb = overlay(rgb, cream, page)

            if page > 0.4 and 300 <= y <= 740 and (y - 300) % 56 < 3 and 340 <= x <= 740:
                rgb = overlay(rgb, ink, 0.22 * page)

            rgb = overlay(rgb, bubble, b1 * 0.9)
            rgb = overlay(rgb, cream, b2 * 0.85)

            i = (y * SIZE + x) * 4
            pixels[i : i + 4] = bytes((rgb[0], rgb[1], rgb[2], 255))

    out = (
        Path(__file__).resolve().parents[1]
        / "DayDream/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
    )
    write_png(out, bytes(pixels), SIZE, SIZE)
    print(f"Wrote {out}")


if __name__ == "__main__":
    main()
