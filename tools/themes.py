#!/usr/bin/env python3
"""Cuts xivbar's art into the pieces img/themes/ holds, so a frame can be drawn at any width.

xivbar's background (bar_bg.png, 472 x 24) is three frames side by side, each for a fill 132 wide. This takes the
first, the HP one, with its label, and cuts it in three: the left end (cap_l.png), one column of the middle
(body.png, which the mod stretches) and the right end (cap_r.png). The fill (hp_fg.png) is turned grey (fill.png), so
each bar's Colour setting tints it and the theme's shading stays.

    tools/themes.py [xivbar's themes folder]      (default: ../vana-client-xivbar/themes)

The columns below must agree with THEMES in lib/layout.lua.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import png  # noqa: E402

# In the background's own pixels: the left end's columns, the column the middle repeats, the right end's columns
# (ends are one past the last). `fade` is for a label whose flourish runs on under the bar: from that column to the
# left end's last, the rows under the frame fade out, so the cut does not show.
FRAME_ROWS = 11
THEMES = {
# The first frame is columns 11 to 151, and its fill columns 15 to 146.
    "ffxiv": {"cap_l": (11, 40), "body": 80, "cap_r": (141, 152)},
    "ffxi": {"cap_l": (11, 40), "body": 80, "cap_r": (141, 152)},
    "ffxiv-legacy": {"cap_l": (0, 48), "body": 60, "cap_r": (141, 153), "fade": 36},
}


def cut(rows, start, end):
    return [list(row[start:end]) for row in rows]


def frame(rows, spec):
    cap_l = cut(rows, *spec["cap_l"])
    body = cut(rows, spec["body"], spec["body"] + 1)
    if "fade" in spec:
        first = spec["fade"] - spec["cap_l"][0]
        span = len(cap_l[0]) - first
        for y in range(FRAME_ROWS, len(cap_l)):
            for x in range(first, len(cap_l[y])):
                r, g, b, a = cap_l[y][x]
                cap_l[y][x] = (r, g, b, a * (len(cap_l[y]) - 1 - x) // span)
            body[y][0] = (0, 0, 0, 0)
    return cap_l, body, cut(rows, *spec["cap_r"])


def grey(rows):
    top = max(max(px[:3]) for row in rows for px in row)
    out = []
    for row in rows:
        out.append([(v, v, v, px[3]) for px in row for v in [round(max(px[:3]) * 255 / top)]])
    return out


def main():
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    source = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "vana-client-xivbar", "themes")
    for name, spec in THEMES.items():
        out = os.path.join(here, "img", "themes", name)
        os.makedirs(out, exist_ok=True)
        _, _, rows = png.read(os.path.join(source, name, "bar_bg.png"))
        cap_l, body, cap_r = frame(rows, spec)
        png.write(os.path.join(out, "cap_l.png"), cap_l)
        png.write(os.path.join(out, "body.png"), body)
        png.write(os.path.join(out, "cap_r.png"), cap_r)
        _, _, fill = png.read(os.path.join(source, name, "hp_fg.png"))
        png.write(os.path.join(out, "fill.png"), grey(fill))
        print(f"{name}: cap_l {len(cap_l[0])}, cap_r {len(cap_r[0])}, fill {len(fill[0])} x {len(fill)}")


if __name__ == "__main__":
    main()
