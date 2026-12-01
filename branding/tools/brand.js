// Erzeugt Banner, Symbole und Spiel-Texturen fuer RestedUI.
//
//     node branding/tools/brand.js [Ausgabe-Wurzel]
//
// Ohne Argument schreibt es in das Repo, in dem es liegt:
//   assets/banner-1696.png            1696x424, CurseForge-Banner
//   assets/icon-512.png               512x512, CurseForge-Avatar (K3)
//   assets/icon-64.png                64x64, Lesbarkeitsprobe (K3)
//   RestedUI/Media/Textures/logo.tga        64x64 (K3)
//   RestedUI/Media/Textures/logo-small.tga  32x32 (S1)
//
// Das Zeichen selbst steht in emblem.js; hier wird es nur gesetzt.
const fs = require('fs'), path = require('path');
const R = require('./raster.js');
const TTF = require('./ttf.js');
const { k3, s1, shadeAt, COLORS } = require('./emblem.js');

const REPO = path.resolve(__dirname, '../..');
const FONTS = path.join(REPO, 'RestedUI/Media/Fonts');

const BW = 1696, BH = 424;
const WORD = 'RestedUI', WORD_GOLD_FROM = 'Rested'.length;
const SUB = 'MODERN UI FOR RESTEDXP';
const WORD_SIZE = 148, WORD_TRACKING = -2 / 148;   // wie im Mockup: 148 px, letter-spacing -2
const SUB_SIZE = 27, SUB_MAX_SIZE = 36, SUB_MAX_TRACKING = 0.2;
const EMBLEM = 280, EMBLEM_GAP = 50;
const RULE_GAP = 30, RULE_H = 4, SUB_GAP = 26;

let fonts = null;
function loadFonts() {
  if (!fonts) {
    fonts = {
      bold: TTF.readFont(path.join(FONTS, 'Inter-Bold.ttf')),
      semibold: TTF.readFont(path.join(FONTS, 'Inter-SemiBold.ttf')),
    };
  }
  return fonts;
}

// Sperrung so suchen, dass die Zeile genau `target` breit wird.
function fitTracking(font, text, size, target) {
  let low = -0.05, high = 1.4;
  for (let i = 0; i < 30; i++) {
    const mid = (low + high) / 2;
    if (TTF.renderLine(font, text, size, mid, 0).width < target) low = mid; else high = mid;
  }
  return (low + high) / 2;
}

let layoutCache = null;
function bannerLayout() {
  if (layoutCache) return layoutCache;
  const f = loadFonts();
  const word = TTF.renderLine(f.bold, WORD, WORD_SIZE, WORD_TRACKING, 0);
  // "Rested" allein gesetzt: wo seine Tinte endet, beginnt in der ganzen
  // Zeile das goldene "UI" (gleicher Ursprung, kein Ueberlapp bei -2 px).
  const rested = TTF.renderLine(f.bold, WORD.slice(0, WORD_GOLD_FROM), WORD_SIZE, WORD_TRACKING, 0);

  // Zu lang wird kleiner, zu kurz wird gesperrt - nie ueber den Schriftzug hinaus.
  // Und weit gesperrte Versalien zerfallen in Einzelbuchstaben: liegt die
  // Sperrung ueber SUB_MAX_TRACKING (wie im Mockup, ~0.19 em), waechst die
  // Schrift, bis SUB_MAX_SIZE.
  let subSize = SUB_SIZE;
  while (subSize > 12 && TTF.renderLine(f.semibold, SUB, subSize, 0, 0).width > word.width) subSize--;
  let tracking = fitTracking(f.semibold, SUB, subSize, word.width);
  while (tracking > SUB_MAX_TRACKING && subSize < SUB_MAX_SIZE) {
    subSize++;
    tracking = fitTracking(f.semibold, SUB, subSize, word.width);
  }
  const sub = TTF.renderLine(f.semibold, SUB, subSize, tracking, 0);

  const totalW = EMBLEM + EMBLEM_GAP + word.width;
  const startX = Math.round((BW - totalW) / 2);
  const blockH = word.height + RULE_GAP + RULE_H + SUB_GAP + sub.height;
  const wordY = Math.round((BH - blockH) / 2);
  const ruleY = wordY + word.height + RULE_GAP;
  const subY = ruleY + RULE_H + SUB_GAP;
  const wordX = startX + EMBLEM + EMBLEM_GAP;

  layoutCache = {
    word: { x: wordX, y: wordY, width: word.width, height: word.height, mask: word, goldFrom: rested.width + 1 },
    rule: { x: wordX, y: ruleY, width: word.width, height: RULE_H },
    sub: { x: wordX, y: subY, width: sub.width, height: sub.height, size: subSize, tracking, mask: sub },
    emblem: { x: startX, y: Math.round((BH - EMBLEM) / 2), size: EMBLEM },
  };
  return layoutCache;
}

// ------------------------------------------------------------ Banner

const BANNER_CONTOURS = [
  'M0 120 C 200 80, 320 180, 520 130 S 860 40, 1100 90 S 1500 160, 1696 100',
  'M0 330 C 240 300, 360 380, 600 340 S 980 260, 1240 300 S 1560 380, 1696 340',
  'M0 220 C 180 200, 300 250, 470 230',
  'M1180 210 C 1320 190, 1480 240, 1696 215',
];
const BANNER_ROUTE = 'M60 400 C 160 330, 220 300, 330 280 S 420 250, 455 235';

function blendPixel(px, x, y, color, a) {
  if (x < 0 || y < 0 || x >= BW || y >= BH || a <= 0) return;
  const at = (y * BW + x) * 4, k = Math.min(1, a);
  for (let i = 0; i < 3; i++) px[at + i] = Math.round(px[at + i] * (1 - k) + color[i] * k);
}

// Deckung einer Form ueber ihren Begrenzungsrahmen stempeln (3x3 Abtastung)
// und die hoechste Deckung je Pixel merken - schnell genug fuer lange Linien.
function stamp(cov, x0, y0, x1, y1, sd) {
  for (let y = Math.max(0, Math.floor(y0)); y <= Math.min(BH - 1, Math.ceil(y1)); y++) {
    for (let x = Math.max(0, Math.floor(x0)); x <= Math.min(BW - 1, Math.ceil(x1)); x++) {
      let hits = 0;
      for (let sy = 0; sy < 3; sy++) for (let sx = 0; sx < 3; sx++) {
        if (sd(x + (sx + 0.5) / 3, y + (sy + 0.5) / 3) <= 0) hits++;
      }
      const c = hits / 9, i = y * BW + x;
      if (c > cov[i]) cov[i] = c;
    }
  }
}

function blendMask(px, mask, atX, atY, color, colorAt) {
  for (let y = 0; y < mask.height; y++) {
    for (let x = 0; x < mask.width; x++) {
      const a = mask.cov[y * mask.width + x];
      if (a > 0.002) blendPixel(px, atX + x, atY + y, colorAt ? colorAt(x) : color, a);
    }
  }
}

function renderBanner() {
  const L = bannerLayout();
  const px = Buffer.alloc(BW * BH * 4);
  const dark = R.hex('#0b0b0f'), lift = R.hex('#17171f');
  for (let y = 0; y < BH; y++) {
    for (let x = 0; x < BW; x++) {
      const c = R.lerpColor(dark, lift, (x / BW + y / BH) / 2), at = (y * BW + x) * 4;
      px[at] = c[0]; px[at + 1] = c[1]; px[at + 2] = c[2]; px[at + 3] = 255;
    }
  }

  // Hoehenlinien, kaum sichtbar
  const lines = new Float32Array(BW * BH);
  for (const d of BANNER_CONTOURS) {
    const pts = R.svgPath(d, 48);
    for (let i = 1; i < pts.length; i++) {
      const [ax, ay] = pts[i - 1], [bx, by] = pts[i];
      stamp(lines, Math.min(ax, bx) - 2, Math.min(ay, by) - 2, Math.max(ax, bx) + 2, Math.max(ay, by) + 2,
        (x, y) => R.sdSegment(x, y, ax, ay, bx, by, 1));
    }
  }
  for (let i = 0; i < lines.length; i++) {
    if (lines[i]) blendPixel(px, i % BW, Math.floor(i / BW), COLORS.gold, 0.06 * lines[i]);
  }

  // gepunktete Route zum Symbol
  const dots = new Float32Array(BW * BH);
  for (const [dx, dy] of R.dotsAlong(R.svgPath(BANNER_ROUTE, 48), 18.1)) {
    stamp(dots, dx - 4, dy - 4, dx + 4, dy + 4, (x, y) => R.sdCircle(x, y, dx, dy, 2.5));
  }
  for (let i = 0; i < dots.length; i++) {
    if (dots[i]) blendPixel(px, i % BW, Math.floor(i / BW), COLORS.gold, 0.28 * dots[i]);
  }

  // grosser weicher Schatten unter dem Symbol
  const e = L.emblem, s = e.size / 100;
  for (let y = e.y - 20; y < e.y + e.size + 50; y++) {
    for (let x = e.x - 40; x < e.x + e.size + 40; x++) {
      const sd = R.sdRoundRect(x + 0.5, y + 0.5, e.x + 3 * s, e.y + 3 * s + 10, e.x + 97 * s, e.y + 97 * s + 10, 22 * s);
      blendPixel(px, x, y, [0, 0, 0], 0.6 * Math.min(1, Math.max(0, 1 - (sd + 6) / 34)));
    }
  }

  // das Symbol
  const icon = R.supersample(e.size, e.size, shadeAt(k3, e.size), 4);
  for (let y = 0; y < e.size; y++) {
    for (let x = 0; x < e.size; x++) {
      const at = (y * e.size + x) * 4;
      blendPixel(px, e.x + x, e.y + y, [icon[at], icon[at + 1], icon[at + 2]], icon[at + 3] / 255);
    }
  }

  // Schriftzug, Linie, Spruch
  blendMask(px, L.word.mask, L.word.x, L.word.y, null, (x) => (x >= L.word.goldFrom ? COLORS.gold : COLORS.text));
  for (let y = L.rule.y; y < L.rule.y + L.rule.height; y++) {
    for (let x = L.rule.x; x < L.rule.x + L.rule.width; x++) blendPixel(px, x, y, COLORS.gold, 1);
  }
  blendMask(px, L.sub.mask, L.sub.x, L.sub.y, COLORS.muted);
  return px;
}

// ------------------------------------------------------------- Ausgabe

function build(outRoot) {
  const assets = path.join(outRoot, 'assets');
  const tex = path.join(outRoot, 'RestedUI/Media/Textures');
  fs.mkdirSync(assets, { recursive: true });
  fs.mkdirSync(tex, { recursive: true });

  const out = {
    banner: path.join(assets, 'banner-1696.png'),
    icon512: path.join(assets, 'icon-512.png'),
    icon64: path.join(assets, 'icon-64.png'),
    logo: path.join(tex, 'logo.tga'),
    logoSmall: path.join(tex, 'logo-small.tga'),
  };
  const icon64 = R.bleedTransparent(R.supersample(64, 64, shadeAt(k3, 64), 4), 64, 64);
  R.writePNG(out.banner, BW, BH, renderBanner());
  R.writePNG(out.icon512, 512, 512, R.bleedTransparent(R.supersample(512, 512, shadeAt(k3, 512), 4), 512, 512));
  R.writePNG(out.icon64, 64, 64, icon64);
  R.writeTGA(out.logo, 64, icon64);
  R.writeTGA(out.logoSmall, 32, R.bleedTransparent(R.supersample(32, 32, shadeAt(s1, 32), 4), 32, 32));
  return Object.values(out);
}

if (require.main === module) {
  for (const f of build(path.resolve(process.argv[2] || REPO))) console.log(f);
}

module.exports = { bannerLayout, build };
