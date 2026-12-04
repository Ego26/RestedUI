"""Kollisionsgeometrie aus M2- und WMO-Dateien (Modellraum, z oben)."""
import struct

from adt import chunks


def _md20(b):
    """Anfang des MD20-Kopfs: im MD21-Chunk (heutige Dateien) oder am Dateianfang (alte)."""
    if b[:4] == b"MD20":
        return 0
    for m, p, s in chunks(b, reverse=False):
        if m == b"MD21":
            return p
    return None


def m2_collision(b):
    """Kollisionsnetz eines M2: Ecken [(x, y, z)], Dreiecke [(a, b, c)]."""
    h = _md20(b)
    if h is None:
        return [], []
    ni, oi = struct.unpack_from("<II", b, h + 0xD8)
    nv, ov = struct.unpack_from("<II", b, h + 0xE0)
    if not (ni and nv):
        return [], []
    f = struct.unpack_from("<%df" % (nv * 3), b, h + ov)
    verts = [f[i:i + 3] for i in range(0, len(f), 3)]
    idx = struct.unpack_from("<%dH" % ni, b, h + oi)
    tris = [idx[i:i + 3] for i in range(0, ni - ni % 3, 3)]
    return verts, tris


def collides(flags, material):
    """Kollidiert ein WMO-Dreieck (MOPY)? Nur-Kollision (0x08 bzw. Material 0xFF) oder gerendert ohne Detail."""
    if flags & 0x08 or material == 0xFF:
        return True
    return bool(flags & 0x20) and not (flags & 0x04)


FLAG_COLLIDE = 1
FLAG_INDOOR = 2


def wmo_groups(root, read):
    """Alle Gruppen eines WMO: Ecken, Dreiecke, Flags je Dreieck (FLAG_COLLIDE, FLAG_INDOOR).
    read(fdid) -> bytes|None liest Gruppendateien (GFID)."""
    gfid = ()
    for m, p, s in chunks(root):
        if m == b"GFID":
            gfid = struct.unpack_from("<%dI" % (s // 4), root, p)
    verts, tris, flags = [], [], []
    for g in gfid:
        b = read(g) if g else None
        if not b:
            continue
        for m, p, s in chunks(b):
            if m != b"MOGP":
                continue
            gflags, = struct.unpack_from("<I", b, p + 8)
            indoor = FLAG_INDOOR if gflags & 0x2000 else 0
            movt = movi = mopy = None
            for m2, q, s2 in chunks(b, p + 68, p + s):
                if m2 == b"MOVT":
                    movt = struct.unpack_from("<%df" % (s2 // 4), b, q)
                elif m2 == b"MOVI":
                    movi = struct.unpack_from("<%dH" % (s2 // 2), b, q)
                elif m2 == b"MOPY":
                    mopy = b[q:q + s2]
            if not (movt and movi):
                continue
            base = len(verts)
            verts.extend(movt[i:i + 3] for i in range(0, len(movt), 3))
            for t in range(len(movi) // 3):
                fl, mat = (mopy[t * 2], mopy[t * 2 + 1]) if mopy and len(mopy) >= t * 2 + 2 else (0x20, 0)
                tris.append((base + movi[t * 3], base + movi[t * 3 + 1], base + movi[t * 3 + 2]))
                flags.append((FLAG_COLLIDE if collides(fl, mat) else 0) | indoor)
    return verts, tris, flags
