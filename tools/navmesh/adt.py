"""ADT/WDT lesen: Gelaende (Hoehen, Loecher, Gebiete), Wasser (MH2O), Modell-Platzierungen.

Koordinaten: Ausgabe in HereBeDragons-Weltkoordinaten (wx = Welt-Y, wy = Welt-X, z = Hoehe), so wie
RestedUI sie im Spiel bekommt. Kalibriert an der Anlegestelle Auberdine (siehe README).
"""
import math
import struct

TILE = 1600.0 / 3.0            # 533,33 yd je ADT-Kachel
UNIT = TILE / 128.0            # Abstand der Hoehenpunkte (~4,17 yd)
ORIGIN = 32 * TILE


def chunks(b, start=0, end=None, reverse=True):
    """Chunks (Kennung, Datenanfang, Groesse); ADT/WMO-Kennungen stehen umgedreht in der Datei."""
    end = len(b) if end is None else end
    pos = start
    while pos + 8 <= end:
        magic = b[pos:pos + 4]
        if reverse:
            magic = magic[::-1]
        size = struct.unpack_from("<I", b, pos + 4)[0]
        yield magic, pos + 8, size
        pos += 8 + size


def maid(wdt):
    """Kacheln der Karte: {(spalte, zeile): (root, obj0, obj1, tex0, lod, map, mapN, minimap)}."""
    for m, p, s in chunks(wdt):
        if m == b"MAID":
            out = {}
            for i in range(4096):
                vals = struct.unpack_from("<8I", wdt, p + i * 32)
                if vals[0]:
                    out[(i % 64, i // 64)] = vals
            return out
    return {}


def to_hbd(p0, p2):
    """Platzierungs-/ADT-Raum (p0 = ORIGIN - Welt-Y, p2 = ORIGIN - Welt-X) -> HBD (wx, wy)."""
    return (ORIGIN - p0, ORIGIN - p2)


def _rx(a):
    c, s = math.cos(a), math.sin(a)
    return ((1, 0, 0), (0, c, -s), (0, s, c))


def _ry(a):
    c, s = math.cos(a), math.sin(a)
    return ((c, 0, s), (0, 1, 0), (-s, 0, c))


def _rz(a):
    c, s = math.cos(a), math.sin(a)
    return ((c, -s, 0), (s, c, 0), (0, 0, 1))


def _mm(a, b):
    return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)) for i in range(3))


def placement(pos, rot, scale):
    """Modellraum (z oben) -> HBD-Welt. Rueckgabe (m 3x3, t 3): welt = m * v + t.

    Drehung wie der Client: RotY(rot.y - 90) * RotZ(-rot.x) * RotX(rot.z - 90) im ADT-Raum (y oben);
    an MODF-Grenzen geprueft (Abweichung 0,02 yd).
    """
    r = math.radians
    m = _mm(_mm(_ry(r(rot[1] - 90)), _rz(r(-rot[0]))), _rx(r(rot[2] - 90)))
    rows = (tuple(-x * scale for x in m[0]), tuple(-x * scale for x in m[2]), tuple(x * scale for x in m[1]))
    wx, wy = to_hbd(pos[0], pos[2])
    return rows, (wx, wy, pos[1])


def parse_mcnks(root):
    """Gelaende je Chunk: Index, Gebiet, Loecher (64 Bit, Bit y*8+x), 145 absolute Hoehen, Position."""
    out = []
    for m, p, s in chunks(root):
        if m != b"MCNK":
            continue
        flags, ix, iy = struct.unpack_from("<3I", root, p)
        area, = struct.unpack_from("<I", root, p + 0x34)
        holes_lo, = struct.unpack_from("<H", root, p + 0x3C)
        hi = root[p + 0x14:p + 0x1C]
        px, py, pz = struct.unpack_from("<3f", root, p + 0x68)
        mcvt = None
        for m2, q, s2 in chunks(root, p + 0x80, p + s):
            if m2 == b"MCVT":
                mcvt = struct.unpack_from("<145f", root, q)
        if mcvt is None:
            continue
        holes = 0
        if flags & 0x10000:
            for y in range(8):
                for x in range(8):
                    if hi[y] >> x & 1:
                        holes |= 1 << (y * 8 + x)
        elif holes_lo:
            for y in range(8):
                for x in range(8):
                    if holes_lo >> ((y // 2) * 4 + (x // 2)) & 1:
                        holes |= 1 << (y * 8 + x)
        out.append({"ix": ix, "iy": iy, "area": area, "holes": holes,
                    "heights": [pz + h for h in mcvt], "px": px, "py": py})
    return out


# Groesse je Scheitelpunkt der Wasserformate (LVF): 0 Hoehe+Tiefe, 1 Hoehe+UV, 2 Tiefe, 3 Hoehe+UV+Tiefe
_LVF_SIZE = {0: 5, 1: 8, 2: 1, 3: 9}


def parse_mh2o(b, pos, size):
    """Wasser je Chunk-Index (iy*16+ix): {mask, deep, levels[81], type}. mask/deep: 8x8-Bits (y*8+x)."""
    end = len(b) if size is None else pos + size
    heads = [struct.unpack_from("<3I", b, pos + i * 12) for i in range(256)]
    insts = []
    offsets = {end - pos}
    for i, (oi, lc, oa) in enumerate(heads):
        if oa:
            offsets.add(oa)
        for l in range(lc):
            q = pos + oi + l * 24
            t, lvf, mn, mx, x, y, w, h, oe, ov = struct.unpack_from("<HHffBBBBII", b, q)
            insts.append((i, t, lvf, mn, mx, x, y, w, h, oe, ov, oa))
            offsets.update(o for o in (oi, oe, ov) if o)
    offsets = sorted(offsets)
    out = {}
    for i, t, lvf, mn, mx, x, y, w, h, oe, ov, oa in insts:
        rec = out.get(i)
        if rec is None:
            deep = struct.unpack_from("<Q", b, pos + oa + 8)[0] if oa else 0
            rec = out[i] = {"mask": 0, "deep": deep, "levels": [-1e9] * 81, "type": t, "area": 0}
        exists = struct.unpack_from("<Q", b, pos + oe)[0] if oe else (1 << (w * h)) - 1
        n = (w + 1) * (h + 1)
        heights = None
        if ov:
            fmt = lvf if lvf < 42 else None
            if fmt is None:
                gap = min(o for o in offsets if o > ov) - ov
                for cand in (0, 1, 3, 2):
                    if gap == n * _LVF_SIZE[cand]:
                        fmt = cand
                        break
                if fmt is None:
                    fmt = max((c for c in _LVF_SIZE if n * _LVF_SIZE[c] <= gap), key=lambda c: _LVF_SIZE[c], default=2)
            if fmt in (0, 1, 3):
                heights = struct.unpack_from("<%df" % n, b, pos + ov)
        for j in range(h + 1):
            for k in range(w + 1):
                lv = heights[j * (w + 1) + k] if heights else mx
                vi = (y + j) * 9 + (x + k)
                if lv > rec["levels"][vi]:
                    rec["levels"][vi] = lv
        bit = 0
        for j in range(h):
            for k in range(w):
                if exists >> bit & 1:
                    rec["mask"] |= 1 << ((y + j) * 8 + (x + k))
                bit += 1
        if w * h > rec["area"]:
            rec["type"], rec["area"] = t, w * h
    for rec in out.values():
        top = max(rec["levels"])
        rec["levels"] = [lv if lv > -1e8 else top for lv in rec["levels"]]
        del rec["area"]
    return out


def parse_placements(obj):
    """Modelle aus einer _obj0-Datei; nur Eintraege mit FileDataID (Flag MDDF 0x40 / MODF 0x8)."""
    out = []
    for m, p, s in chunks(obj):
        if m == b"MDDF":
            for q in range(p, p + s - 35, 36):
                fdid, uid, x, y, z, rx, ry, rz, scale, flags = struct.unpack_from("<II3f3fHH", obj, q)
                if flags & 0x40:
                    out.append({"kind": "m2", "fdid": fdid, "uid": uid, "pos": (x, y, z), "rot": (rx, ry, rz),
                                "scale": scale / 1024.0})
        elif m == b"MODF":
            for q in range(p, p + s - 63, 64):
                v = struct.unpack_from("<II3f3f6fHHHH", obj, q)
                fdid, uid, flags, scale = v[0], v[1], v[14], v[17]
                if flags & 0x8:
                    out.append({"kind": "wmo", "fdid": fdid, "uid": uid, "pos": tuple(v[2:5]),
                                "rot": tuple(v[5:8]), "scale": (scale / 1024.0) if scale else 1.0})
    return out
