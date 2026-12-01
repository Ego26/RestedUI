// Das Zeichen von RestedUI: K3 (das Symbol) und S1 (die kleine Fassung).
//
// K3 erzaehlt in einem Bild, was das Addon ist: hinten eine alte Landkarte
// mit gepunkteter Route zum X - die Routen von RestedXP -, davor eine
// moderne UI-Karte mit Haekchen, zwei Textzeilen und Fortschrittsbalken -
// die Oberflaeche, die RestedUI daraus macht.
//
// S1 ist dasselbe Zeichen fuer 16 bis 32 Pixel: Route und X werden dort zu
// Kruemeln, also bleibt nur die UI-Karte, gross, auf rundem Pergament.
//
// Beide Funktionen rechnen im Raster 0..100 (x nach rechts, y nach unten),
// genau wie die SVG-Defs im abgestimmten Mockup
// (branding/mockup/brand-k3-banner-mockup.html: #map, #card, #mark, #small-1).
const R = require('./raster.js');

const COLORS = {
  bg: R.hex('#0b0b0f'),
  card: R.hex('#121218'),
  border: R.hex('#26262e'),
  text: R.hex('#fafafa'),
  muted: R.hex('#8b8b98'),
  gold: R.hex('#e6b24c'),
  goldLit: R.hex('#f3cd7a'),
  goldDeep: R.hex('#d49a32'),
  green: R.hex('#34d399'),
  ink: R.hex('#0b0b0f'),
  paperLit: R.hex('#e2cea3'),
  paperDeep: R.hex('#a08a60'),
  contour: R.hex('#8a7550'),
  route: R.hex('#7a2e1c'),
};

// Goldverlauf von oben nach unten ueber die Hoehe des Elements, wie die
// SVG-Verlaeufe mit objectBoundingBox.
const goldAt = (y, top, bottom) => R.lerpColor(COLORS.goldLit, COLORS.goldDeep, (y - top) / (bottom - top));
const paperAt = (x, y) => R.lerpColor(COLORS.paperLit, COLORS.paperDeep, (x + y) / 200);

// ------------------------------------------------------------- Landkarte

const CONTOURS = [
  'M0 30 C 12 26, 18 36, 30 32 S 46 18, 60 22 S 84 12, 100 16',
  'M0 74 C 10 70, 20 78, 30 72 S 40 60, 44 56',
  'M70 34 C 78 38, 88 34, 100 40',
].map((d) => R.svgPath(d));
const ROUTE_DOTS = R.dotsAlong(R.svgPath('M12 86 C 14 70, 26 66, 28 54 S 40 36, 54 34 S 64 24, 68 20'), 7.1);

function mapAt(x, y) {
  let c = [...paperAt(x, y), 255];
  for (const line of CONTOURS) {
    c = R.over(c, R.fill(R.sdPolyline(x, y, line, 0.7), COLORS.contour, 0.55 * 255));
  }
  for (const [dx, dy] of ROUTE_DOTS) {
    if (R.sdCircle(x, y, dx, dy, 1.75) <= 0) { c = R.over(c, [...COLORS.route, 255]); break; }
  }
  const xd = Math.min(R.sdSegment(x, y, 68, 11, 78, 21, 2), R.sdSegment(x, y, 78, 11, 68, 21, 2));
  return R.over(c, R.fill(xd, COLORS.route));
}

// -------------------------------------------------------------- UI-Karte

// Eine UI-Karte mit Goldrand, Haekchen, zwei Zeilen und Balken. `g` haelt die
// Masse, damit K3 und S1 dieselbe Zeichnung in zwei Groessen nutzen.
function cardAt(x, y, g) {
  const [x0, y0, x1, y1] = g.box;
  const d = R.sdRoundRect(x, y, x0, y0, x1, y1, g.radius);
  const hs = g.stroke / 2;
  if (d > hs) return null;
  if (d >= -hs) return [...goldAt(y, y0, y1), 255];

  let c = [...COLORS.card, 255];
  // Haekchen links: gruener Kreis, dunkler Haken
  c = R.over(c, R.fill(R.sdCircle(x, y, g.check.cx, g.check.cy, g.check.r), COLORS.green));
  c = R.over(c, R.fill(R.sdPolyline(x, y, g.check.tick, g.check.tickWidth / 2), COLORS.ink));
  // zwei Textzeilen rechts untereinander - nebeneinander wirkte es wie ein Gesicht
  for (const line of g.lines) {
    const [lx0, ly0, lx1, ly1] = line.box;
    c = R.over(c, R.fill(R.sdRoundRect(x, y, lx0, ly0, lx1, ly1, (ly1 - ly0) / 2), line.color));
  }
  // Fortschrittsbalken unten
  const [bx0, by0, bx1, by1] = g.bar.box;
  const br = (by1 - by0) / 2;
  c = R.over(c, R.fill(R.sdRoundRect(x, y, bx0, by0, bx1, by1, br), COLORS.border));
  c = R.over(c, R.fill(R.sdRoundRect(x, y, bx0, by0, g.bar.filledTo, by1, br), goldAt(y, by0, by1)));
  return c;
}

const K3_CARD = {
  box: [36, 42, 90, 88], radius: 11, stroke: 3,
  check: { cx: 50, cy: 58, r: 7.5, tick: [[46.5, 58], [49.2, 60.8], [54, 55]], tickWidth: 2.6 },
  lines: [
    { box: [62, 52, 83, 57], color: COLORS.text },
    { box: [62, 61, 76, 65.5], color: COLORS.muted },
  ],
  bar: { box: [44, 75, 82, 81], filledTo: 69 },
};

const S1_CARD = {
  box: [16, 24, 84, 78], radius: 12, stroke: 5,
  check: { cx: 35, cy: 44, r: 10, tick: [[30.5, 44], [34, 47.5], [40, 40]], tickWidth: 3.6 },
  lines: [
    { box: [51, 38, 75, 45], color: COLORS.text },
    { box: [51, 50, 66, 56], color: COLORS.muted },
  ],
  bar: { box: [26, 63, 74, 70], filledTo: 74 },
};

// ------------------------------------------------------------------ K3

function k3(x, y) {
  const tile = R.sdRoundRect(x, y, 3, 3, 97, 97, 22);
  let c = null;
  if (tile <= 0) {
    c = mapAt(x, y);
    // weicher Schatten unter der UI-Karte, nach unten versetzt
    const [x0, y0, x1, y1] = K3_CARD.box;
    const sd = R.sdRoundRect(x, y, x0, y0 + 3, x1, y1 + 3, K3_CARD.radius);
    if (sd > -2) {
      const k = 0.55 * Math.min(1, Math.max(0, 1 - sd / 7));
      if (k > 0) c = R.over(c, [0, 0, 0, k * 255]);
    }
  }
  // Rand der Kachel, mittig auf der Kante
  if (Math.abs(tile) <= 1) c = R.over(c, [...COLORS.border, 255]);
  return R.over(c, cardAt(x, y, K3_CARD));
}

// ------------------------------------------------------------------ S1

function s1(x, y) {
  if (R.sdCircle(x, y, 50, 50, 47) > 0) return null;
  const c = [...paperAt(x, y), 255];
  return R.over(c, cardAt(x, y, S1_CARD));
}

// Pixelkoordinaten eines Bildes der Kantenlaenge `size` auf 0..100 abbilden.
function shadeAt(fn, size) {
  const k = 100 / size;
  return (x, y) => fn(x * k, y * k);
}

module.exports = { k3, s1, shadeAt, COLORS };
