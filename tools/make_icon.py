#!/usr/bin/env python3
"""生成 1024x1024 App 图标（无 alpha），仅依赖标准库。"""

import os
import struct
import sys
import zlib

W = H = 1024
buf = bytearray(W * H * 3)


def lerp(a, b, t):
    return int(round(a + (b - a) * t))


for y in range(H):
    t = y / (H - 1)
    r = lerp(13, 9, t)
    g = lerp(21, 60, t)
    b = lerp(26, 57, t)
    buf[y * W * 3:(y + 1) * W * 3] = bytes((r, g, b)) * W


def blend(x, y, color, alpha=1.0):
    if x < 0 or y < 0 or x >= W or y >= H:
        return
    i = (y * W + x) * 3
    buf[i] = int(buf[i] * (1 - alpha) + color[0] * alpha)
    buf[i + 1] = int(buf[i + 1] * (1 - alpha) + color[1] * alpha)
    buf[i + 2] = int(buf[i + 2] * (1 - alpha) + color[2] * alpha)


def rounded_rect(x0, y0, x1, y1, radius, color, alpha=1.0):
    for y in range(max(0, int(y0)), min(H, int(y1) + 1)):
        for x in range(max(0, int(x0)), min(W, int(x1) + 1)):
            dx = 0.0
            dy = 0.0
            if x < x0 + radius:
                dx = (x0 + radius) - x
            elif x > x1 - radius:
                dx = x - (x1 - radius)
            if y < y0 + radius:
                dy = (y0 + radius) - y
            elif y > y1 - radius:
                dy = y - (y1 - radius)
            if dx * dx + dy * dy <= radius * radius:
                blend(x, y, color, alpha)


def fill_poly(points, color, alpha=1.0):
    ys = [p[1] for p in points]
    for y in range(max(0, int(min(ys))), min(H, int(max(ys)) + 1)):
        xs = []
        n = len(points)
        for i in range(n):
            ax, ay = points[i]
            bx, by = points[(i + 1) % n]
            if ay == by:
                continue
            lo, hi = min(ay, by), max(ay, by)
            if lo <= y < hi:
                xs.append(ax + (y - ay) * (bx - ax) / (by - ay))
        xs.sort()
        for xa, xb in zip(xs[0::2], xs[1::2]):
            for x in range(max(0, int(xa)), min(W, int(xb) + 1)):
                blend(x, y, color, alpha)


for x in (150, 186, 838, 874):
    rounded_rect(x, 300, x + 7, 700, 3.5, (255, 255, 255), 0.10)
for x in (168, 856):
    rounded_rect(x, 402, x + 5, 598, 2.5, (255, 255, 255), 0.16)

rounded_rect(262, 150, 762, 470, 62, (26, 104, 100))
rounded_rect(262, 700, 762, 900, 62, (22, 92, 90))
rounded_rect(196, 296, 828, 782, 72, (46, 172, 158))

fill_poly([(452, 432), (452, 646), (632, 539)], (250, 250, 250))

out = sys.argv[1] if len(sys.argv) > 1 else "AppIcon-1024.png"
os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)

raw = b"".join(b"\x00" + bytes(buf[y * W * 3:(y + 1) * W * 3]) for y in range(H))
compressed = zlib.compress(raw, 9)


def chunk(tag, data):
    return (
        struct.pack(">I", len(data))
        + tag
        + data
        + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    )


ihdr = struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0)
png = (
    b"\x89PNG\r\n\x1a\n"
    + chunk(b"IHDR", ihdr)
    + chunk(b"IDAT", compressed)
    + chunk(b"IEND", b"")
)
with open(out, "wb") as f:
    f.write(png)

print("icon written:", out, len(png), "bytes")
