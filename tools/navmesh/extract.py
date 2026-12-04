"""Spieldaten eines Kontinents in Zwischendateien schreiben (tools/navmesh/out/<inst>/).

Aufruf:  py -I tools/navmesh/extract.py <inst> [--check] [--wow "C:/Spiele/World of Warcraft"]
  inst 0 = Oestliche Koenigreiche, 1 = Kalimdor.  --check: nur Kalibrierung pruefen.
Formate: siehe README.md.
"""
import os
import struct
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import adt      # noqa: E402
import casc     # noqa: E402
import models   # noqa: E402

WDT = {0: 775971, 1: 782779}    # Azeroth.wdt, Kalimdor.wdt (FileDataIDs)
CALIB = {1: ((926.4, 6542.9), {148, 442, 452})}   # Anlegestelle Auberdine (Transports.lua) -> Dunkelkueste
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")


def area_at(c, tiles, wx, wy):
    """Gebiets-ID am HBD-Punkt (oder None ohne Gelaende)."""
    col, row = int((adt.ORIGIN - wx) // adt.TILE), int((adt.ORIGIN - wy) // adt.TILE)
    v = tiles.get((col, row))
    if not v:
        return None
    ch = adt.TILE / 16
    for m in adt.parse_mcnks(c.read_fdid(v[0])):
        if m["px"] >= wy > m["px"] - ch and m["py"] >= wx > m["py"] - ch:
            return m["area"]
    return None


def check(c, inst, tiles):
    if inst not in CALIB:
        print("keine Kalibrierung fuer", inst)
        return True
    (wx, wy), ok = CALIB[inst]
    a = area_at(c, tiles, wx, wy)
    print("Kalibrierpunkt", (wx, wy), "Gebiet", a, "erwartet", sorted(ok))
    return a in ok


def write_terrain(c, tiles, path):
    n = 0
    with open(path, "wb") as f:
        f.write(b"NTR1" + struct.pack("<I", 0))
        for (col, row), v in sorted(tiles.items()):
            root = c.read_fdid(v[0])
            if root is None:
                continue
            water = {}
            for m, p, s in adt.chunks(root):
                if m == b"MH2O":
                    water = adt.parse_mh2o(root, p, s)
            for ch in adt.parse_mcnks(root):
                w = water.get(ch["iy"] * 16 + ch["ix"])
                f.write(struct.pack("<hhBBIQff145fB", col, row, ch["ix"], ch["iy"], ch["area"], ch["holes"],
                                    ch["px"], ch["py"], *ch["heights"], 1 if w else 0))
                if w:
                    f.write(struct.pack("<QQH81f", w["mask"], w["deep"], w["type"], *w["levels"]))
                n += 1
        f.seek(4)
        f.write(struct.pack("<I", n))
    return n


def write_mesh(path, verts, tris, flags):
    with open(path, "wb") as f:
        f.write(b"NMS1" + struct.pack("<I", len(verts)))
        for v in verts:
            f.write(struct.pack("<3f", *v))
        f.write(struct.pack("<I", len(tris)))
        for t in tris:
            f.write(struct.pack("<3I", *t))
        f.write(bytes(flags))


def write_models(c, tiles, outdir):
    seen, places = set(), []
    for (col, row), v in sorted(tiles.items()):
        obj = c.read_fdid(v[1]) if v[1] else None
        if obj is None:
            continue
        for p in adt.parse_placements(obj):
            key = (p["kind"], p["uid"])
            if key in seen:
                continue
            seen.add(key)
            places.append(p)
    meshdir = os.path.join(outdir, "mesh")
    os.makedirs(meshdir, exist_ok=True)
    done, kept = {}, 0
    with open(os.path.join(outdir, "models.bin"), "wb") as f:
        f.write(b"NMD1" + struct.pack("<I", 0))
        for p in places:
            fd = p["fdid"]
            if fd not in done:
                b = c.read_fdid(fd)
                ok = False
                if b:
                    try:
                        if p["kind"] == "m2":
                            vs, ts = models.m2_collision(b)
                            fl = [models.FLAG_COLLIDE] * len(ts)
                        else:
                            vs, ts, fl = models.wmo_groups(b, c.read_fdid)
                        if ts:
                            write_mesh(os.path.join(meshdir, "%d.bin" % fd), vs, ts, fl)
                            ok = True
                    except (struct.error, ValueError) as e:
                        print("  Modell", fd, "uebersprungen:", e)
                done[fd] = ok
            if not done[fd]:
                continue
            m, t = adt.placement(p["pos"], p["rot"], p["scale"])
            f.write(struct.pack("<BII9f3f", 0 if p["kind"] == "m2" else 1, fd, p["uid"],
                                *(x for row in m for x in row), *t))
            kept += 1
        f.seek(4)
        f.write(struct.pack("<I", kept))
    return len(places), kept, sum(1 for ok in done.values() if ok)


def main(argv):
    args = [a for a in argv if not a.startswith("--")]
    inst = int(args[0]) if args else 1
    wow = "C:/Spiele/World of Warcraft"
    if "--wow" in argv:
        wow = argv[argv.index("--wow") + 1]
    t0 = time.time()
    c = casc.Casc(wow)
    tiles = adt.maid(c.read_fdid(WDT[inst]))
    print("Client", c.version, "Instanz", inst, "Kacheln", len(tiles))
    if not check(c, inst, tiles):
        print("FEHLER: Kalibrierung stimmt nicht")
        return 1
    if "--check" in argv:
        return 0
    outdir = os.path.join(OUT, str(inst))
    os.makedirs(outdir, exist_ok=True)
    with open(os.path.join(outdir, "build.txt"), "w", encoding="utf-8") as f:
        f.write(c.version or "?")
    n = write_terrain(c, tiles, os.path.join(outdir, "terrain.bin"))
    print("Gelaende:", n, "Chunks", round(time.time() - t0), "s")
    places, kept, meshes = write_models(c, tiles, outdir)
    print("Modelle:", places, "Platzierungen,", kept, "mit Kollision,", meshes, "Netze", round(time.time() - t0), "s")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
