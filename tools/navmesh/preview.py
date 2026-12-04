"""Vorschau: Minimap des Clients + feines Raster (+ optional Netz/Wege) als PNG.

Aufruf:  py -I tools/navmesh/preview.py <inst> <wx0> <wy0> <wx1> <wy1> <bild.png> [--scale N] [--wow PFAD]
Ausrichtung wie die Weltkarte (Norden oben). Farben: rot = gesperrt, blau = schwimmen,
dunkelblau = offenes Meer (gesperrt), gelb = Stadt, grün = Modellfläche (Brücke, Steg, Boden).
"""
import json
import os
import struct
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import adt      # noqa: E402
import casc     # noqa: E402
import extract  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
WALK, SWIM, SEA, CITY, DATA, MODEL = 1, 2, 4, 8, 16, 32


def blp_rgb(b):
    """BLP2 mit DXT1/3/5 -> Zeilen von (r, g, b); sonst None."""
    if not b or b[:4] != b"BLP2" or b[8] != 2:
        return None
    atype = b[10]
    w, h = struct.unpack_from("<II", b, 12)
    off = struct.unpack_from("<I", b, 20)[0]
    out = [[(0, 0, 0)] * w for _ in range(h)]
    bsz = 8 if atype == 0 else 16
    p = off

    def rgb(v):
        return ((v >> 11 & 31) * 255 // 31, (v >> 5 & 63) * 255 // 63, (v & 31) * 255 // 31)
    for by in range(0, h, 4):
        for bx in range(0, w, 4):
            c0, c1, bits = struct.unpack_from("<HHI", b, p + bsz - 8)
            a0, a1 = rgb(c0), rgb(c1)
            if c0 > c1 or bsz == 16:
                cols = [a0, a1, tuple((2 * a0[k] + a1[k]) // 3 for k in range(3)),
                        tuple((a0[k] + 2 * a1[k]) // 3 for k in range(3))]
            else:
                cols = [a0, a1, tuple((a0[k] + a1[k]) // 2 for k in range(3)), (0, 0, 0)]
            for y in range(4):
                for x in range(4):
                    if by + y < h and bx + x < w:
                        out[by + y][bx + x] = cols[bits >> (2 * (y * 4 + x)) & 3]
            p += bsz
    return out


def png(path, rows):
    h, w = len(rows), len(rows[0])
    raw = b"".join(b"\x00" + bytes(v for px in r for v in px) for r in rows)

    def ch(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                + ch(b"IDAT", zlib.compress(raw, 6)) + ch(b"IEND", b""))


class Grid:
    def __init__(self, inst):
        d = os.path.join(OUT, str(inst))
        with open(os.path.join(d, "grid.json"), encoding="utf-8") as f:
            self.meta = json.load(f)
        self.path = os.path.join(d, "grid.bin")
        self.w, self.h = self.meta["w"], self.meta["h"]
        self.x0, self.y0, self.u = self.meta["x0"], self.meta["y0"], self.meta["unit"]

    def window(self, i0, i1, j0, j1):
        """Kennungen und Gebiete für i in [i0, i1), j in [j0, j1): {j: (flags bytes, areas tuple)}"""
        n = self.w * self.h
        rows = {}
        with open(self.path, "rb") as f:
            for j in range(j0, j1):
                f.seek(32 + j * self.w + i0)
                fl = f.read(i1 - i0)
                f.seek(32 + n + 2 * (j * self.w + i0))
                ar = struct.unpack("<%dH" % (i1 - i0), f.read(2 * (i1 - i0)))
                rows[j] = (fl, ar)
        return rows


def tint(c, t, a=0.45):
    return tuple(int(c[k] * (1 - a) + t[k] * a) for k in range(3))


def render(inst, wx0, wy0, wx1, wy1, wow="C:/Spiele/World of Warcraft", lines=()):
    """Bild als Zeilen; lines: [((wx, wy), (wx, wy), (r, g, b))] in Weltkoordinaten."""
    g = Grid(inst)
    u = g.u
    i0 = max(0, int((min(wx0, wx1) - g.x0) // u))
    i1 = min(g.w, int((max(wx0, wx1) - g.x0) // u) + 1)
    j0 = max(0, int((min(wy0, wy1) - g.y0) // u))
    j1 = min(g.h, int((max(wy0, wy1) - g.y0) // u) + 1)
    W, H = i1 - i0, j1 - j0
    rows = g.window(i0, i1, j0, j1)

    c = casc.Casc(wow)
    tiles = adt.maid(c.read_fdid(extract.WDT[inst]))
    mini = {}

    def minimap(col, row):
        if (col, row) not in mini:
            v = tiles.get((col, row))
            mini[(col, row)] = blp_rgb(c.read_fdid(v[7])) if v and v[7] else None
        return mini[(col, row)]

    img = [[(20, 20, 24)] * W for _ in range(H)]
    for y in range(H):
        j = j1 - 1 - y                                 # Norden (großes wy) oben
        fl, ar = rows[j]
        wy = g.y0 + (j + 0.5) * u
        trow = (adt.ORIGIN - wy) / adt.TILE
        row, fy = int(trow), trow - int(trow)
        for x in range(W):
            i = i1 - 1 - x                             # Westen (großes wx) links
            wx = g.x0 + (i + 0.5) * u
            tcol = (adt.ORIGIN - wx) / adt.TILE
            col, fx = int(tcol), tcol - int(tcol)
            m = minimap(col, row)
            px = m[int(fy * len(m))][int(fx * len(m[0]))] if m else (20, 20, 24)
            f = fl[i - i0]
            if f & DATA:
                if f & SEA:
                    px = tint(px, (10, 20, 90), 0.6)
                elif f & SWIM:
                    px = tint(px, (40, 120, 255))
                elif not f & WALK:
                    px = tint(px, (230, 30, 30), 0.55)
                elif f & MODEL:
                    px = tint(px, (40, 230, 80))
                if f & CITY and (x + y) % 4 == 0:
                    px = (255, 220, 40)
            img[y][x] = px

    def to_px(p):
        return (i1 - 1 - (p[0] - g.x0) / u, j1 - 1 - (p[1] - g.y0) / u)
    for a, b, col in lines:
        (xa, ya), (xb, yb) = to_px(a), to_px(b)
        n = int(max(abs(xb - xa), abs(yb - ya))) + 1
        for k in range(n + 1):
            x, y = round(xa + (xb - xa) * k / n), round(ya + (yb - ya) * k / n)
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    if 0 <= x + dx < W and 0 <= y + dy < H:
                        img[y + dy][x + dx] = col
    return img


def main(argv):
    args = [a for a in argv if not a.startswith("--")]
    wow = argv[argv.index("--wow") + 1] if "--wow" in argv else "C:/Spiele/World of Warcraft"
    for opt in ("--wow", "--scale"):
        if opt in argv:
            args.remove(argv[argv.index(opt) + 1])
    inst = int(args[0])
    wx0, wy0, wx1, wy1 = (float(a) for a in args[1:5])
    img = render(inst, wx0, wy0, wx1, wy1, wow)
    k = int(argv[argv.index("--scale") + 1]) if "--scale" in argv else 1
    if k > 1:
        img = [[px for px in row for _ in range(k)] for row in img for _ in range(k)]
    png(args[5], img)
    print("Bild", args[5], len(img[0]), "x", len(img), "Pixel")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
