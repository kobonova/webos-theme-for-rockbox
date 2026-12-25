# SPDX-License-Identifier: LicenseRef-MITNC-1.0
# Copyright 2026 kobonova
from math import hypot
from struct import pack_into


def progress_images():
    """Rockbox draws the rail, fill and thumb in that order on every update."""
    keyed = (255, 0, 255)
    plate = (52, 75, 81)
    rail = [(18, 34, 34), (28, 44, 45), (33, 49, 50), (38, 54, 56),
            (44, 60, 61), (37, 52, 53)]
    fill = [(231, 250, 202), (211, 241, 178), (190, 230, 153), (171, 222, 129)]

    def mix(bg, fg, alpha):
        alpha = max(0, min(1, alpha))
        return tuple(round(b + (f - b) * alpha) for b, f in zip(bg, fg))

    def bar(x, y, filled):
        if not 2 <= y <= 7:
            return keyed
        radius = hypot(max(0, 2.5 - x, x - 190.5), y - 4.5)
        base = mix(plate, rail[y - 2], 3.5 - radius)
        if filled and 3 <= y <= 6:
            return mix(base, fill[y - 3], 2.5 - radius)
        return base

    def knob(x, y):
        d = hypot(x - 4.5, y - 4.5)
        if d >= 5.5:
            return keyed
        base = bar(90, y, x < 5) if 2 <= y <= 7 else plate
        face = mix((255, 255, 255), (180, 209, 158), y / 9)
        rim = mix(face, (252, 255, 250), d - 3.8)
        return mix(base, rim, 5.5 - d)

    def bmp(width, pixel):
        stride = (width * 3 + 3) & ~3
        data = bytearray(54 + stride * 10)
        pack_into("<2sI4xIIiiHHII", data, 0, b"BM", len(data), 54, 40,
                  width, 10, 1, 24, 0, stride * 10)
        for y in range(10):
            for x in range(width):
                p = 54 + (9 - y) * stride + x * 3
                data[p:p + 3] = bytes(reversed(pixel(x, y)))
        return data

    return {
        "progress-track.bmp": bmp(194, lambda x, y: bar(x, y, False)),
        "progress.bmp": bmp(194, lambda x, y: bar(x, y, True)),
        "progress-end.bmp": bmp(10, knob),
    }
