# RestedUI – Markenblatt

## Name und Spruch

| | |
|---|---|
| Name | **RestedUI**: ein Wort, großes R, großes UI. Nie „Rested UI“ oder „RestedUi“. |
| Spruch | `MODERN UI FOR RESTEDXP`, eine Fassung für alle Sprachen |
| Deutsch im Fließtext | „Modernes UI für RestedXP“. Nicht „Moderne Oberfläche“, das klingt zu steif. |
| Befehl | `/rui`, lang `/restedui` |
| Lizenz | GPLv3 |

## Das Zeichen

| Fassung | Was | Wo |
|---|---|---|
| **K3** | Alte Landkarte mit gepunkteter Route zum X, davor eine moderne UI-Karte mit Goldrand | CurseForge-Avatar (`assets/icon-512.png`), Banner, Einstellungsfenster im Spiel (`logo.tga`) |
| **S1** | Nur die UI-Karte, groß, auf runder Pergamentscheibe | alles ab 32 px abwärts: Addon-Liste, Minimap-Knopf, Kopf des Guide-Fensters (`logo-small.tga`) |

Die Aussage: **Die Routen von RestedXP, die Bedienung von RestedUI.**
Die Begründung jeder Einzelheit steht in `tools/README.md`.

Erzeugt wird alles mit `node branding/tools/brand.js`. Niemand malt das
Zeichen von Hand nach.

## Farben

Dieselben Farben wie im Spiel (`RestedUI/Theme.lua`), dazu die Landkarte.

| Rolle | Hex |
|---|---|
| Grund | `#0b0b0f` |
| Karte | `#121218` |
| Rand / Balkenspur | `#26262e` |
| Text | `#fafafa` |
| Gedämpft | `#8b8b98` |
| **Gold (Hausfarbe)** | `#e6b24c`; Verlauf `#f3cd7a` → `#d49a32` |
| Grün (erledigt) | `#34d399` |
| Pergament | `#e2cea3` → `#a08a60` |
| Höhenlinien | `#8a7550` |
| Route und X | `#7a2e1c` |

## Schrift

**Inter** (SIL Open Font License, liegt in `RestedUI/Media/Fonts`).

- Schriftzug: Inter Bold, „Rested“ in Weiß, „UI“ in Gold
- Spruch: Inter SemiBold in Versalien, gesperrt auf die Breite des Schriftzugs, gedämpftes Grau

## Was man nicht tut

- Kein RestedXP-Logo, keine RestedXP-Farben und keine nachgemalte RestedXP-Oberfläche verwenden. RestedUI ist ein eigenständiges Addon, kein offizielles RestedXP-Produkt.
- K3 nicht unter 32 px zeigen, dort steht S1.
- „UI“ nicht in einer anderen Farbe als Gold setzen.
- Nichts bewerben, was nicht fertig ist (siehe `curseforge-project.md`), und keine anderen Guide-Addons nennen.
