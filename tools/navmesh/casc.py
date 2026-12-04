"""Minimaler, rein lesender CASC-Leser fuer die lokale WoW-Forever-Installation (nur Standardbibliothek)."""
import os, struct, zlib, bisect

class Casc:
    def __init__(self, base, product="wowf"):
        self.base = base
        self.data = os.path.join(base, "Data", "data")
        self.build = self._build_config(product)
        self._load_idx()
        enc_ckey, enc_ekey = self.build["encoding"].split()[:2]
        self._load_encoding(self.read_ekey(bytes.fromhex(enc_ekey)))
        self._root = None

    # ---- build config ----
    def _build_config(self, product):
        lines = open(os.path.join(self.base, ".build.info"), encoding="utf-8").read().splitlines()
        head = [h.split("!")[0] for h in lines[0].split("|")]
        for line in lines[1:]:
            row = dict(zip(head, line.split("|")))
            if row.get("Product") == product:
                key = row["Build Key"]
                self.version = row.get("Version")
                path = os.path.join(self.base, "Data", "config", key[:2], key[2:4], key)
                cfg = {}
                for l in open(path, encoding="utf-8"):
                    if " = " in l:
                        k, v = l.strip().split(" = ", 1)
                        cfg[k] = v
                return cfg
        raise KeyError(product)

    # ---- local index ----
    def _load_idx(self):
        best = {}
        for f in os.listdir(self.data):
            if f.endswith(".idx") and len(f) == 14:
                b = int(f[:2], 16)
                if b not in best or f > best[b]:
                    best[b] = f
        self.idx = {}
        for f in best.values():
            buf = open(os.path.join(self.data, f), "rb").read()
            hsize = struct.unpack_from("<I", buf, 0)[0]
            _ver, _bucket, _extra, sizeB, offB, keyB, offBits = struct.unpack_from("<HBBBBBB", buf, 8)
            pos = (8 + hsize + 15) & ~15
            esize = struct.unpack_from("<I", buf, pos)[0]
            pos += 8
            rec = keyB + offB + sizeB
            mask = (1 << offBits) - 1
            for p in range(pos, pos + esize - rec + 1, rec):
                k = buf[p:p + keyB]
                v = int.from_bytes(buf[p + keyB:p + keyB + offB], "big")
                s = int.from_bytes(buf[p + keyB + offB:p + rec], "little")
                if k not in self.idx:
                    self.idx[k] = (v >> offBits, v & mask, s)
        self.keyB = keyB

    def read_ekey(self, ekey):
        arc, off, size = self.idx[ekey[:self.keyB]]
        with open(os.path.join(self.data, "data.%03d" % arc), "rb") as fh:
            fh.seek(off)
            raw = fh.read(size)
        return blte(raw[0x1E:])

    # ---- encoding ----
    def _load_encoding(self, buf):
        assert buf[:2] == b"EN"
        ckeyS, ekeyS = buf[3], buf[4]
        cePage = struct.unpack_from(">H", buf, 5)[0] * 1024
        ceCount = struct.unpack_from(">I", buf, 9)[0]
        especSize = struct.unpack_from(">I", buf, 18)[0]
        pos = 22 + especSize
        self.ce_first = []
        for i in range(ceCount):
            self.ce_first.append(buf[pos:pos + ckeyS]); pos += ckeyS + 16
        self.ce_pages_at = pos
        self.ce_page = cePage
        self.enc = buf
        self.ckeyS, self.ekeyS = ckeyS, ekeyS

    def ekey_of(self, ckey):
        i = bisect.bisect_right(self.ce_first, ckey) - 1
        if i < 0: return None
        p = self.ce_pages_at + i * self.ce_page
        end = p + self.ce_page
        b = self.enc
        while p < end:
            n = b[p]
            if n == 0: break
            ck = b[p + 6:p + 6 + self.ckeyS]
            if ck == ckey:
                q = p + 6 + self.ckeyS
                return b[q:q + self.ekeyS]
            p += 6 + self.ckeyS + n * self.ekeyS
        return None

    # ---- root ----
    def root(self):
        if self._root is None:
            ck = bytes.fromhex(self.build["root"].split()[0])
            self._root = parse_root(self.read_ekey(self.ekey_of(ck)))
        return self._root

    def read_fdid(self, fdid):
        ck = self.root().get(fdid)
        if ck is None: return None
        ek = self.ekey_of(ck)
        if ek is None or ek[:self.keyB] not in self.idx: return None
        return self.read_ekey(ek)


def blte(b):
    assert b[:4] == b"BLTE", b[:4]
    hsize = struct.unpack_from(">I", b, 4)[0]
    if hsize == 0:
        return _chunk(b[8:])
    count = int.from_bytes(b[9:12], "big")
    pos = 12
    chunks = []
    for _ in range(count):
        cs, ds = struct.unpack_from(">II", b, pos); pos += 24
        chunks.append(cs)
    out = []
    pos = hsize
    for cs in chunks:
        out.append(_chunk(b[pos:pos + cs])); pos += cs
    return b"".join(out)

def _chunk(c):
    m = c[:1]
    if m == b"N": return c[1:]
    if m == b"Z": return zlib.decompress(c[1:])
    if m == b"E": raise ValueError("encrypted")
    raise ValueError("BLTE mode %r" % m)


def parse_root(b):
    res = {}
    pos = 0
    newfmt = b[:4] == b"TSFM"
    version = 0
    if newfmt:
        hsize, version = struct.unpack_from("<II", b, 4)
        if hsize == 0x18 or hsize == 0x14:  # neuer Header mit Groesse/Version
            pos = hsize
        else:  # alter MFST-Header: magic, total, named
            version = 0
            pos = 12
    n = len(b)
    while pos < n:
        if version == 2:
            cnt, locale, cf1, cf2 = struct.unpack_from("<IIII", b, pos)
            cf3 = b[pos + 16]
            pos += 17
            content = cf1 | cf2 | (cf3 << 17)
        else:
            cnt, content, locale = struct.unpack_from("<III", b, pos)
            pos += 12
        ids = struct.unpack_from("<%di" % cnt, b, pos); pos += 4 * cnt
        ckeys_at = pos; pos += 16 * cnt
        noname = newfmt and (content & 0x10000000)
        if not noname:
            pos += 8 * cnt
        # Sprachen: alle, enUS (0x2) oder deDE (0x10)
        if locale & (0x2 | 0x10) or locale == 0xFFFFFFFF:
            fid = -1
            for i in range(cnt):
                fid += 1 + ids[i]
                if fid not in res:
                    res[fid] = b[ckeys_at + 16 * i:ckeys_at + 16 * i + 16]
        # FileDataID-Zaehler laeuft auch fuer uebersprungene Bloecke nicht weiter
    return res
