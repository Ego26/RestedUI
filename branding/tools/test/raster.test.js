const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs'), os = require('os'), path = require('path');
const R = require('../raster.js');

const near = (a, b, eps = 1e-9) => Math.abs(a - b) <= eps;

test('sdRoundRect: innen negativ, Ecke außerhalb der Rundung positiv, Kante null', () => {
  assert.ok(R.sdRoundRect(50, 50, 0, 0, 100, 100, 22) < 0);
  assert.ok(R.sdRoundRect(1, 1, 0, 0, 100, 100, 22) > 0);
  assert.ok(near(R.sdRoundRect(50, 0, 0, 0, 100, 100, 22), 0));
});

test('sdCircle und sdSegment', () => {
  assert.equal(R.sdCircle(0, 0, 0, 0, 5), -5);
  assert.ok(near(R.sdSegment(5, 1, 0, 0, 10, 0, 1), 0));
  assert.ok(R.sdSegment(5, 3, 0, 0, 10, 0, 1) > 0);
});

test('sdPolyline nimmt das nächste Teilstück', () => {
  const pts = [[0, 0], [10, 0], [10, 10]];
  assert.ok(near(R.sdPolyline(10, 5, pts, 1), -1));
  assert.ok(near(R.sdPolyline(5, 2, pts, 1), 1));
});

test('svgPath: M und C, Anfang und Ende stimmen', () => {
  const pts = R.svgPath('M0 0 C 0 10, 10 10, 10 0');
  assert.deepEqual(pts[0], [0, 0]);
  const last = pts[pts.length - 1];
  assert.ok(near(last[0], 10) && near(last[1], 0));
});

test('svgPath: S spiegelt den letzten Kontrollpunkt', () => {
  const pts = R.svgPath('M0 0 C 0 10, 10 10, 10 0 S 20 -10, 20 0', 24);
  const last = pts[pts.length - 1];
  assert.ok(near(last[0], 20) && near(last[1], 0));
  // zweites Teilstück: (10,0) (10,-10) (20,-10) (20,0) → Mitte bei (15,-7.5)
  assert.ok(pts.some((p) => near(p[0], 15, 1e-6) && near(p[1], -7.5, 1e-6)));
});

test('dotsAlong verteilt Punkte im gleichen Abstand', () => {
  const dots = R.dotsAlong([[0, 0], [21, 0]], 7, 1);
  assert.equal(dots.length, 4);
  assert.deepEqual(dots.map((d) => d[0]), [0, 7, 14, 21]);
});

test('hex und lerpColor', () => {
  assert.deepEqual(R.hex('#e6b24c'), [230, 178, 76]);
  assert.deepEqual(R.lerpColor([0, 0, 0], [200, 100, 50], 0.5), [100, 50, 25]);
});

test('over: halbdeckendes Weiß auf Schwarz', () => {
  const c = R.over([0, 0, 0, 255], [255, 255, 255, 128]);
  assert.ok(Math.abs(c[0] - 128) <= 1);
  assert.equal(c[3], 255);
  assert.deepEqual(R.over(null, [1, 2, 3, 40]), [1, 2, 3, 40]);
});

test('fill: innen Farbe, außen null', () => {
  assert.deepEqual(R.fill(-1, [1, 2, 3]), [1, 2, 3, 255]);
  assert.deepEqual(R.fill(-1, [1, 2, 3], 100), [1, 2, 3, 100]);
  assert.equal(R.fill(0.5, [1, 2, 3]), null);
});

test('supersample: deckend und leer', () => {
  const px = R.supersample(2, 1, (x) => (x < 1 ? [255, 0, 0, 255] : null), 4);
  assert.deepEqual([...px.subarray(0, 4)], [255, 0, 0, 255]);
  assert.equal(px[7], 0);
});

test('writeTGA: Kopf Typ 2, 32 Bit, Ursprung unten links wie alle Addon-Texturen', () => {
  const f = path.join(os.tmpdir(), 'rui-raster-test.tga');
  R.writeTGA(f, 4, Buffer.alloc(4 * 4 * 4, 255));
  assert.deepEqual(R.readTGAHeader(f), { type: 2, w: 4, h: 4, bpp: 32, desc: 0x08 });
  assert.equal(fs.statSync(f).size, 18 + 4 * 4 * 4);
});

test('writePNG: Signatur und Größe', () => {
  const f = path.join(os.tmpdir(), 'rui-raster-test.png');
  R.writePNG(f, 3, 2, Buffer.alloc(3 * 2 * 4, 128));
  assert.deepEqual([...fs.readFileSync(f).subarray(0, 8)], [137, 80, 78, 71, 13, 10, 26, 10]);
  assert.deepEqual(R.readPNGSize(f), { w: 3, h: 2 });
});

test('writeTGA: Zeilen von unten nach oben gespeichert (erste Dateizeile = unterste Bildzeile)', () => {
  const f = path.join(os.tmpdir(), 'rui-raster-rows.tga');
  const px = Buffer.alloc(2 * 2 * 4);
  px.set([255, 0, 0, 255], 0);            // oben links rot (RGBA)
  px.set([0, 0, 255, 255], 2 * 4);        // unten links blau
  R.writeTGA(f, 2, px);
  const b = fs.readFileSync(f);
  assert.deepEqual([...b.subarray(18, 22)], [255, 0, 0, 255], 'erste Dateizeile: unten links blau (BGRA)');
  assert.deepEqual([...b.subarray(26, 30)], [0, 0, 255, 255], 'zweite Dateizeile: oben links rot (BGRA)');
});

test('bleedTransparent: durchsichtige Pixel tragen die Farbe des Nachbarn, Alpha bleibt 0', () => {
  const px = Buffer.alloc(3 * 1 * 4);
  px.set([200, 150, 100, 255], 0);
  R.bleedTransparent(px, 3, 1);
  assert.deepEqual([...px.subarray(4, 8)], [200, 150, 100, 0]);
  assert.deepEqual([...px.subarray(8, 12)], [200, 150, 100, 0]);
});
