// Kleiner Raster-Baukasten fuer das Branding: Formen als Abstandsfunktionen,
// SVG-Pfade als Punktlisten, Ueberabtastung und die Ausgabe als PNG und TGA.
//
// Alles ohne npm-Pakete. Die Formen liefern einen vorzeichenbehafteten
// Abstand (negativ innen); gefuellt wird hart, die Kantenglaettung kommt
// aus der Ueberabtastung in supersample().
const fs = require('fs'), zlib = require('zlib');

// ---------------------------------------------------------------- Farben

function hex(s) {
  const h = s.replace('#', '');
  return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16)];
}

function lerpColor(a, b, t) {
  const k = Math.min(1, Math.max(0, t));
  return [0, 1, 2].map((i) => Math.round(a[i] + (b[i] - a[i]) * k));
}

// Porter-Duff "over", nicht vormultipliziert, Kanaele 0..255.
function over(dst, src) {
  if (!src) return dst;
  if (!dst || dst[3] === 0) return src;
  const sa = src[3] / 255, da = dst[3] / 255;
  const oa = sa + da * (1 - sa);
  if (oa <= 0) return null;
  const ch = (i) => (src[i] * sa + dst[i] * da * (1 - sa)) / oa;
  return [ch(0), ch(1), ch(2), oa * 255];
}

function fill(d, color, alpha = 255) {
  if (d > 0) return null;
  return [color[0], color[1], color[2], alpha];
}

// ------------------------------------------------------ Abstandsfunktionen

function sdRoundRect(px, py, x0, y0, x1, y1, r) {
  const cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
  const hw = (x1 - x0) / 2, hh = (y1 - y0) / 2;
  const qx = Math.abs(px - cx) - hw + r, qy = Math.abs(py - cy) - hh + r;
  const outside = Math.hypot(Math.max(qx, 0), Math.max(qy, 0));
  return outside + Math.min(Math.max(qx, qy), 0) - r;
}

function sdCircle(px, py, cx, cy, r) {
  return Math.hypot(px - cx, py - cy) - r;
}

function segDist(px, py, x1, y1, x2, y2) {
  const dx = x2 - x1, dy = y2 - y1;
  const len2 = dx * dx + dy * dy;
  const t = len2 ? Math.max(0, Math.min(1, ((px - x1) * dx + (py - y1) * dy) / len2)) : 0;
  return Math.hypot(px - (x1 + t * dx), py - (y1 + t * dy));
}

function sdSegment(px, py, x1, y1, x2, y2, halfWidth) {
  return segDist(px, py, x1, y1, x2, y2) - halfWidth;
}

function sdPolyline(px, py, points, halfWidth) {
  let best = Infinity;
  for (let i = 1; i < points.length; i++) {
    const a = points[i - 1], b = points[i];
    const d = segDist(px, py, a[0], a[1], b[0], b[1]);
    if (d < best) best = d;
  }
  return best - halfWidth;
}

// ------------------------------------------------------------- Pfade

function cubic(p0, p1, p2, p3, steps) {
  const out = [];
  for (let i = 0; i <= steps; i++) {
    const t = i / steps, u = 1 - t;
    const a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t;
    out.push([a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0],
      a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]]);
  }
  return out;
}

// Nur M, C und S mit absoluten Koordinaten - mehr nutzt das Mockup nicht.
function svgPath(d, steps = 24) {
  const tokens = d.match(/[MCS]|-?\d*\.?\d+/g);
  const pts = [];
  let i = 0, cmd = null, cur = [0, 0], lastCtrl = null;
  const num = () => parseFloat(tokens[i++]);
  while (i < tokens.length) {
    if (/[MCS]/.test(tokens[i])) cmd = tokens[i++];
    if (cmd === 'M') {
      cur = [num(), num()];
      pts.push(cur.slice());
      lastCtrl = null;
    } else if (cmd === 'C' || cmd === 'S') {
      let c1;
      if (cmd === 'C') c1 = [num(), num()];
      else c1 = lastCtrl ? [2 * cur[0] - lastCtrl[0], 2 * cur[1] - lastCtrl[1]] : cur.slice();
      const c2 = [num(), num()], end = [num(), num()];
      pts.push(...cubic(cur, c1, c2, end, steps).slice(1));
      lastCtrl = c2; cur = end;
    } else {
      throw new Error('svgPath: unbekannter Befehl ' + tokens[i]);
    }
  }
  return pts;
}

// Mittelpunkte einer gepunkteten Linie: der erste Punkt am Anfang, dann je
// `spacing` entlang der Strecke (wie stroke-dasharray "0.1 spacing").
function dotsAlong(points, spacing) {
  const dots = [points[0].slice()];
  let carry = 0;
  for (let i = 1; i < points.length; i++) {
    const a = points[i - 1], b = points[i];
    const len = Math.hypot(b[0] - a[0], b[1] - a[1]);
    let s = spacing - carry;
    while (s <= len + 1e-9) {
      const t = s / len;
      dots.push([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]);
      s += spacing;
    }
    carry = len - (s - spacing);
  }
  return dots;
}

// ------------------------------------------------------------- Ausgabe

// Farbe nach Alpha gewichtet mitteln: so bekommen halbtransparente
// Randpixel die Farbe der Form und keinen dunklen Saum.
function supersample(width, height, shade, sub) {
  const px = Buffer.alloc(width * height * 4);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      let r = 0, g = 0, b = 0, a = 0;
      for (let sy = 0; sy < sub; sy++) {
        for (let sx = 0; sx < sub; sx++) {
          const c = shade(x + (sx + 0.5) / sub, y + (sy + 0.5) / sub);
          if (c) { const ca = c[3] ?? 255; r += c[0] * ca; g += c[1] * ca; b += c[2] * ca; a += ca; }
        }
      }
      const at = (y * width + x) * 4;
      px[at] = a ? Math.round(r / a) : 0;
      px[at + 1] = a ? Math.round(g / a) : 0;
      px[at + 2] = a ? Math.round(b / a) : 0;
      px[at + 3] = Math.round(a / (sub * sub));
    }
  }
  return px;
}

let CRC_TABLE = null;
function crc32(buf) {
  if (!CRC_TABLE) {
    CRC_TABLE = new Int32Array(256);
    for (let n = 0; n < 256; n++) {
      let c = n;
      for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
      CRC_TABLE[n] = c;
    }
  }
  let c = -1;
  for (let i = 0; i < buf.length; i++) c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return c ^ -1;
}

function writePNG(file, w, h, px) {
  const raw = Buffer.alloc(h * (w * 4 + 1));
  for (let y = 0; y < h; y++) {
    raw[y * (w * 4 + 1)] = 0;
    px.copy(raw, y * (w * 4 + 1) + 1, y * w * 4, (y + 1) * w * 4);
  }
  const chunk = (type, data) => {
    const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
    const td = Buffer.concat([Buffer.from(type, 'ascii'), data]);
    const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td) >>> 0);
    return Buffer.concat([len, td, crc]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 6;
  fs.writeFileSync(file, Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })),
    chunk('IEND', Buffer.alloc(0)),
  ]));
}

// TGA Typ 2, 32 Bit BGRA, 8 Alpha-Bits (0x08), Ursprung unten links - wie
// alle anderen Texturen des Addons (tools/gen_textures.lua). Diese Richtung
// ist im Spiel erprobt; die erste Dateizeile ist die unterste Bildzeile.
function writeTGA(file, size, px) {
  const h = Buffer.alloc(18);
  h[2] = 2; h.writeUInt16LE(size, 12); h.writeUInt16LE(size, 14); h[16] = 32; h[17] = 0x08;
  const body = Buffer.alloc(size * size * 4);
  for (let row = 0; row < size; row++) {
    const y = size - 1 - row;
    for (let x = 0; x < size; x++) {
      const s = (y * size + x) * 4, d = (row * size + x) * 4;
      body[d] = px[s + 2]; body[d + 1] = px[s + 1]; body[d + 2] = px[s]; body[d + 3] = px[s + 3];
    }
  }
  fs.writeFileSync(file, Buffer.concat([h, body]));
}

// Ganz durchsichtige Pixel bekommen die Farbe ihrer sichtbaren Nachbarn
// (Alpha bleibt 0). Sonst mischt WoW beim Verkleinern und Filtern das
// gespeicherte Schwarz in den Rand, und es entsteht doch ein dunkler Saum.
function bleedTransparent(px, w, h) {
  const filled = new Uint8Array(w * h);
  for (let i = 0; i < w * h; i++) filled[i] = px[i * 4 + 3] > 0 ? 1 : 0;
  let changed = true;
  while (changed) {
    changed = false;
    const next = filled.slice();
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) {
        const i = y * w + x;
        if (filled[i]) continue;
        let r = 0, g = 0, b = 0, n = 0;
        for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
          const nx = x + dx, ny = y + dy;
          if (nx < 0 || ny < 0 || nx >= w || ny >= h || !filled[ny * w + nx]) continue;
          const j = (ny * w + nx) * 4;
          r += px[j]; g += px[j + 1]; b += px[j + 2]; n++;
        }
        if (n) {
          px[i * 4] = Math.round(r / n); px[i * 4 + 1] = Math.round(g / n); px[i * 4 + 2] = Math.round(b / n);
          next[i] = 1; changed = true;
        }
      }
    }
    filled.set(next);
  }
  return px;
}

function readPNGSize(file) {
  const b = fs.readFileSync(file);
  return { w: b.readUInt32BE(16), h: b.readUInt32BE(20) };
}

function readTGAHeader(file) {
  const b = fs.readFileSync(file);
  return { type: b[2], w: b.readUInt16LE(12), h: b.readUInt16LE(14), bpp: b[16], desc: b[17] };
}

module.exports = {
  hex, lerpColor, over, fill,
  sdRoundRect, sdCircle, sdSegment, sdPolyline,
  cubic, svgPath, dotsAlong,
  supersample, bleedTransparent, writePNG, writeTGA, readPNGSize, readTGAHeader,
};
