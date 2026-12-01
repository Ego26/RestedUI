# Das Branding erzeugen

    node branding/tools/brand.js              # schreibt ins Repo
    node branding/tools/brand.js <Ordner>     # schreibt woanders hin
    node --test "branding/tools/test/*.test.js"

Kein `npm install` nötig: Die Werkzeuge nutzen nur `fs`, `path` und `zlib`.

| Datei | Größe | Inhalt | Wo |
|---|---|---|---|
| `assets/banner-1696.png` | 1696×424 | Banner | CurseForge-Beschreibung |
| `assets/icon-512.png` | 512×512 | K3 | CurseForge-Avatar |
| `assets/icon-64.png` | 64×64 | K3 | Lesbarkeitsprobe |
| `RestedUI/Media/Textures/logo.tga` | 64×64 | K3 | Kopf des Einstellungsfensters (36 px) |
| `RestedUI/Media/Textures/logo-small.tga` | 32×32 | S1 | Addon-Liste, Minimap-Knopf, Fensterköpfe |

Die Dateien sind eingecheckt; das Addon lädt nur die TGAs.

## Die Dateien

- `raster.js` – Formen als Abstandsfunktionen, SVG-Pfade (`M`, `C`, `S`) als
  Punktlisten, Überabtastung, PNG- und TGA-Ausgabe.
- `emblem.js` – das Zeichen: `k3(x, y)` und `s1(x, y)` im Raster 0..100.
- `brand.js` – setzt das Banner und schreibt alle Dateien.
- `ttf.js` – minimaler TrueType-Leser, aus MetaCodex übernommen. Einzige
  Änderung: Er nimmt nur eine Zeichentabelle im Format 4, weil Inter daneben
  eine im Format 12 führt.

Die Geometrie stammt aus dem abgestimmten Mockup
`branding/mockup/brand-k3-banner-mockup.html`. Wer das Zeichen ändert,
ändert es dort und hier gemeinsam.

## Das Symbol K3

Hinten eine alte Landkarte mit gepunkteter Route zu einem X, davor eine
moderne UI-Karte mit Goldrand. Das ist die Geschichte des Addons in einem
Bild: **die Routen von RestedXP, die Bedienung von RestedUI.**

Wie es dazu kam, und was dabei verworfen wurde:

- **Nur Navigation reicht nicht.** Die ersten Entwürfe (Wegpfeil, Kartennadel,
  ein R mit Pfeilbein) sagten alle „Navigation“. Das ist aber nur eine
  Funktion. Das Addon ist eine modernisierte Oberfläche für RestedXP.
- **Zweimal UI ist einmal zu viel.** Eine Fassung „altes Addon-Fenster gegen
  neues UI“ zeigte zweimal eine Oberfläche. Die alte Landkarte steht für das,
  was RestedXP mitbringt, und ist etwas anderes als UI.
- **Keine Trennlinie.** Eine diagonal geteilte Kachel wirkte wie ein
  Vorher-nachher-Bild. Die Karte liegt jetzt im Hintergrund, die UI-Karte
  davor, mit Schatten.
- **Kein Gesicht.** Häkchen, Strich und Balken nebeneinander lasen sich bei
  32–64 px als zwei Augen und ein Mund. Deshalb steht das Häkchen links und
  die beiden Zeilen stehen rechts untereinander.
- **Hell zwischen Dunklen.** Die Pergament-Kachel fällt zwischen den meist
  dunklen Addon-Symbolen auf CurseForge auf.

Kein RestedXP-Logo, keine RestedXP-Farben, keine nachgemalte
RestedXP-Oberfläche: Das Zeichen darf nicht wie ein offizielles
RestedXP-Produkt aussehen.

## Die kleine Fassung S1

Unter 32 px werden Route und X zu Krümeln. S1 lässt sie weg und zeigt nur die
UI-Karte, groß und auf rundem Pergament. Der Goldrand und der Pergamentgrund
machen S1 als dasselbe Zeichen erkennbar.

## Das Banner

K3 mit 280 px, daneben **Rested**UI in Inter-Bold („UI“ in Gold), eine
goldene Linie genau so breit wie der Schriftzug und darunter
`MODERN UI FOR RESTEDXP` in Inter-SemiBold, auf dieselbe Breite gesperrt.
Wäre die Sperrung weiter als 0,2 em, zerfiele der Spruch in einzelne
Buchstaben. In dem Fall wächst die Schrift (27 bis 36 px), statt weiter zu
sperren.

Es gibt ein Banner für beide Sprachen. „UI“ ist auch im deutschen WoW-Umfeld
geläufig, und „Moderne Oberfläche“ klang zu steif.
