# Wegdaten erzeugen (`RestedUI/Data/NavEK.lua`, `RestedUI/Data/NavKalimdor.lua`)

RestedUI führt Linie und Pfeil über echte Wege: um Berge herum, durch Pässe und Tunnel, bis zu Stadttoren
und Höhleneingängen. Die Wege werden einmal aus den Dateien des installierten WoW-Forever-Clients
berechnet und als kompakte Daten ins Addon gelegt. Nach einem Forever-Patch neu erzeugen.

Benötigt nur, was ohnehin da ist: Python 3 (nur Standardbibliothek) und LuaJIT. Nichts wird
heruntergeladen; der Client wird nur gelesen.

## Ablauf

```
py -I tools/navmesh/extract.py 1          # Kalimdor: Gelände, Wasser, Modelle → tools/navmesh/out/1/
py -I tools/navmesh/extract.py 0          # Östliche Königreiche → out/0/
luajit tools/navmesh/raster.lua 1         # feines Raster (Task 2/3)
luajit tools/navmesh/build.lua 1          # Netz + grobes Raster → RestedUI/Data/NavKalimdor.lua
```

`extract.py <inst> --check` prüft nur die Kalibrierung (siehe unten). Weitere Schritte folgen in diesem
README, sobald sie da sind.

## Koordinaten

Alles in HereBeDragons-Weltkoordinaten, wie RestedUI sie im Spiel bekommt: `wx` = Welt-Y, `wy` = Welt-X,
`z` = Höhe. Umrechnung aus dem ADT-/Platzierungsraum: `wx = 32·533,33 − p0`, `wy = 32·533,33 − p2`,
`z = p1`. Kalibrierpunkt: Anlegestelle Auberdine `wx = 926.4, wy = 6542.9` (aus `Nav/Transports.lua`)
liegt im Gebiet 452 (Dunkelküste, Küstenwasser bei Auberdine).

Modelle werden wie im Client platziert: `RotY(rot.y − 90) · RotZ(−rot.x) · RotX(rot.z − 90)` im ADT-Raum,
dann Maßstab und Verschiebung (an MODF-Grenzen geprüft, Abweichung 0,02 yd).

MCNK: `px` = Welt-X (= `wy` am oberen Rand des Chunks), `py` = Welt-Y (= `wx`). Höhenpunkt außen (Zeile r,
Spalte c, je 0–8) liegt bei `wx = py − c·UNIT`, `wy = px − r·UNIT`, `UNIT = 533,33/128`. Löcher und
Wasser-Masken: Bit `y·8 + x` (Zeile y, Spalte x der 8×8 Zellen).

## Zwischendateien (`tools/navmesh/out/<inst>/`, little-endian, git-ignoriert)

- `build.txt` – Client-Version.
- `terrain.bin` – `"NTR1"`, `u32` Anzahl; je Chunk:
  `i16 spalte, i16 zeile, u8 ix, u8 iy, u32 gebiet, u64 löcher, f32 px, f32 py, f32 höhen[145], u8 wasser`;
  bei `wasser = 1` zusätzlich `u64 maske, u64 tief, u16 art, f32 pegel[81]` (Pegel je Höhenpunkt außen).
  Höhen absolut, Reihenfolge wie MCVT (9 außen, 8 innen, …).
- `models.bin` – `"NMD1"`, `u32` Anzahl; je Platzierung mit Kollisionsnetz:
  `u8 art (0 M2, 1 WMO), u32 FileDataID, u32 uniqueId, f32 m[9] (zeilenweise), f32 t[3]`;
  Welt = `m · v + t` (Maßstab ist in `m` enthalten).
- `mesh/<FileDataID>.bin` – `"NMS1"`, `u32 nv, f32 v[nv·3], u32 nt, u32 dreiecke[nt·3], u8 flags[nt]`;
  Modellraum, z oben. Flags: 1 = kollidiert, 2 = Innenbereich (WMO-Gruppe „indoor“).

## Entscheidungen

- Nur Platzierungen mit FileDataID (heutige Dateien haben sie alle); Modelle ohne Kollisionsnetz fehlen.
- WMO-Dreiecke kollidieren, wenn sie als Kollision markiert sind (MOPY 0x08 / Material 0xFF) oder
  gerendert und kein Detail sind (Gras, Deko).
- Deko innerhalb von WMOs (Doodad-Sets) wird nicht gelesen.
