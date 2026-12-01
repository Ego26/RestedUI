const test = require('node:test');
const assert = require('node:assert/strict');
const R = require('../raster.js');
const E = require('../emblem.js');

const close = (c, hexColor, tol = 3) => {
  const want = R.hex(hexColor);
  return c && c[3] >= 250 && [0, 1, 2].every((i) => Math.abs(c[i] - want[i]) <= tol);
};
const transparent = (c) => !c || c[3] === 0;

test('K3: Ecke außerhalb der Rundung ist transparent', () => {
  assert.ok(transparent(E.k3(1, 1)));
});

test('K3: oben links Pergament', () => {
  const c = E.k3(20, 20);
  assert.equal(Math.round(c[3]), 255);
  assert.ok(c[0] >= 160 && c[0] <= 226, 'R im Pergamentbereich: ' + c[0]);
  assert.ok(c[0] > c[2], 'warm');
});

test('K3: Grund der UI-Karte ist Graphit', () => {
  assert.ok(close(E.k3(86, 70), '#121218'), String(E.k3(86, 70)));
});

test('K3: Häkchenkreis grün', () => {
  assert.ok(close(E.k3(50, 54), '#34d399'), String(E.k3(50, 54)));
});

test('K3: Goldbalken und Balkenspur', () => {
  const g = E.k3(50, 78);
  assert.ok(g[0] > 200 && g[1] > 140 && g[2] < 90, String(g));
  assert.ok(close(E.k3(78, 78), '#26262e'), String(E.k3(78, 78)));
});

test('S1: Ecke transparent, oben Pergament, Häkchenkreis grün', () => {
  assert.ok(transparent(E.s1(3, 3)));
  const p = E.s1(50, 8);
  assert.equal(Math.round(p[3]), 255);
  assert.ok(p[0] > p[2]);
  assert.ok(close(E.s1(35, 40), '#34d399'), String(E.s1(35, 40)));
});

test('S1 bei 32 px: halbtransparente Randpixel ohne Schwarzsaum', () => {
  const px = R.supersample(32, 32, E.shadeAt(E.s1, 32), 4);
  let edges = 0;
  for (let i = 0; i < 32 * 32; i++) {
    const a = px[i * 4 + 3];
    if (a > 0 && a < 255) {
      edges++;
      assert.ok(px[i * 4] + px[i * 4 + 1] + px[i * 4 + 2] > 150, 'Pixel ' + i + ' zu dunkel');
    }
  }
  assert.ok(edges > 0, 'es gibt Randpixel');
});
