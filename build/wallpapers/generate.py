#!/usr/bin/env python3

import math
import os
import sys


WIDTH = 640
HEIGHT = 360
PALETTES = (
    ("dawn", (17, 26, 55), (205, 103, 111), (70, 65, 111), (31, 37, 71)),
    ("fjord", (7, 42, 69), (77, 158, 171), (30, 94, 119), (14, 54, 75)),
    ("dusk", (39, 24, 70), (225, 119, 111), (96, 59, 115), (43, 35, 83)),
    ("forest", (13, 51, 49), (137, 171, 120), (48, 101, 81), (24, 63, 56)),
    ("desert", (69, 43, 57), (238, 176, 112), (151, 92, 83), (82, 55, 59)),
)


def blend(start, end, amount):
    amount = max(0.0, min(1.0, amount))
    return tuple(round(a + (b - a) * amount) for a, b in zip(start, end))


def ridge(x, phase, scale, baseline):
    return int(
        baseline
        + math.sin(x * 0.010 + phase) * scale
        + math.sin(x * 0.023 + phase * 1.7) * scale * 0.34
    )


def render(path, top, horizon, distant, foreground, index):
    sun = (250, 220, 174)
    ridges = [
        [ridge(x, index * 0.7 + 1.1, 23, 205) for x in range(WIDTH)],
        [ridge(x, index * 0.9 + 3.2, 34, 250) for x in range(WIDTH)],
        [ridge(x, index * 1.1 + 5.3, 42, 298) for x in range(WIDTH)],
    ]
    with open(path, "wb") as wallpaper:
        wallpaper.write(f"P6\n{WIDTH} {HEIGHT}\n255\n".encode("ascii"))
        for y in range(HEIGHT):
            sky = blend(top, horizon, y / (HEIGHT * 0.72))
            row = bytearray()
            for x in range(WIDTH):
                color = sky
                if (x - 485) ** 2 + (y - 100) ** 2 < 27**2:
                    color = sun
                if y >= ridges[0][x]:
                    color = distant
                if y >= ridges[1][x]:
                    color = blend(distant, foreground, 0.52)
                if y >= ridges[2][x]:
                    color = foreground
                row.extend(color)
            wallpaper.write(row)


def main():
    if len(sys.argv) != 2:
        raise SystemExit("usage: generate.py OUTPUT_DIRECTORY")
    destination = sys.argv[1]
    os.makedirs(destination, exist_ok=True)
    for index, (name, top, horizon, distant, foreground) in enumerate(PALETTES):
        render(
            os.path.join(destination, name + ".ppm"),
            top,
            horizon,
            distant,
            foreground,
            index,
        )


if __name__ == "__main__":
    main()
