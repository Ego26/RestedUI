const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs'), os = require('os'), path = require('path');
const R = require('../raster.js');
const TTF = require('../ttf.js');
const B = require('../brand.js');

const FONTS = path.resolve(__dirname, '../../../RestedUI/Media/Fonts');

test('bannerLayout: Goldlinie genau so breit wie der Schriftzug, bündig', () => {
  const L = B.bannerLayout();
  assert.equal(L.rule.width, L.word.width);
  assert.equal(L.rule.x, L.word.x);
});

test('bannerLayout: Spruch auf Breite des Schriftzugs gesperrt (±2 px)', () => {
  const L = B.bannerLayout();
  assert.ok(Math.abs(L.sub.width - L.word.width) <= 2, `${L.sub.width} vs ${L.word.width}`);
  assert.equal(L.sub.x, L.word.x);
});

test('bannerLayout: Spruch nicht weiter gesperrt als im Mockup (≤ 0.2 em)', () => {
  const L = B.bannerLayout();
  assert.ok(L.sub.tracking <= 0.2, `Sperrung ${L.sub.tracking}`);
});

test('bannerLayout: Symbol links vom Schriftzug, Block waagerecht zentriert, alles im Bild', () => {
  const L = B.bannerLayout();
  assert.ok(L.emblem.x + L.emblem.size < L.word.x);
  const left = L.emblem.x, right = 1696 - (L.word.x + L.word.width);
  assert.ok(Math.abs(left - right) <= 2, `links ${left}, rechts ${right}`);
  for (const r of [L.word, L.rule, L.sub]) {
    assert.ok(r.x >= 0 && r.y >= 0 && r.x + r.width <= 1696 && r.y + r.height <= 424);
  }
  assert.ok(L.emblem.y >= 0 && L.emblem.y + L.emblem.size <= 424);
  assert.ok(L.word.y < L.rule.y && L.rule.y < L.sub.y, 'Schriftzug, Linie, Spruch untereinander');
});

test('Schriften enthalten jedes Zeichen von Schriftzug und Spruch', () => {
  const cases = [['Inter-Bold.ttf', 'RestedUI'], ['Inter-SemiBold.ttf', 'MODERN UI FOR RESTEDXP']];
  for (const [file, text] of cases) {
    const font = TTF.readFont(path.join(FONTS, file));
    for (const ch of text.replace(/ /g, '')) {
      assert.notEqual(font.glyphFor(ch.codePointAt(0)), 0, `${file}: Zeichen ${ch} fehlt`);
    }
  }
});

test('renderLine verweigert Zeichen, die die Schrift nicht hat (kein Tofu-Kasten)', () => {
  const font = TTF.readFont(path.join(FONTS, 'Inter-Bold.ttf'));
  assert.throws(() => TTF.renderLine(font, 'A中', 40, 0, 0), /fehlt/);
});

test('build: schreibt alle fünf Dateien in den richtigen Größen und Formaten', () => {
  const out = fs.mkdtempSync(path.join(os.tmpdir(), 'rui-brand-'));
  const files = B.build(out);
  assert.equal(files.length, 5);
  assert.deepEqual(R.readPNGSize(path.join(out, 'assets/banner-1696.png')), { w: 1696, h: 424 });
  assert.deepEqual(R.readPNGSize(path.join(out, 'assets/icon-512.png')), { w: 512, h: 512 });
  assert.deepEqual(R.readPNGSize(path.join(out, 'assets/icon-64.png')), { w: 64, h: 64 });
  const tex = path.join(out, 'RestedUI/Media/Textures');
  assert.deepEqual(R.readTGAHeader(path.join(tex, 'logo.tga')), { type: 2, w: 64, h: 64, bpp: 32, desc: 0x08 });
  for (const name of ['logo.tga', 'logo-small.tga']) {
    const b = fs.readFileSync(path.join(tex, name));
    for (let i = 18; i < b.length; i += 4) {
      if (b[i + 3] !== 0) continue;
      // nur Randpixel pruefen: ein Nachbar ist sichtbar
      const k = (i - 18) / 4, size = name === 'logo.tga' ? 64 : 32, x = k % size, y = Math.floor(k / size);
      const vis = [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => {
        const nx = x + dx, ny = y + dy;
        return nx >= 0 && ny >= 0 && nx < size && ny < size && b[18 + (ny * size + nx) * 4 + 3] > 0;
      });
      // Nachbarfarbe statt Schwarz; der dunkelste Rand ist #26262e (Summe 122)
      if (vis) assert.ok(b[i] + b[i + 1] + b[i + 2] >= 100, name + ': schwarzer durchsichtiger Randpixel ' + x + ',' + y);
    }
  }
  assert.deepEqual(R.readTGAHeader(path.join(tex, 'logo-small.tga')), { type: 2, w: 32, h: 32, bpp: 32, desc: 0x08 });
  fs.rmSync(out, { recursive: true, force: true });
});
