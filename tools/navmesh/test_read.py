"""Tests fuer das Lesen der Spieldaten (synthetische Bytes, ohne Spielinstallation)."""
import math
import struct
import unittest

import adt
import models


def chunk(magic, payload, reverse=True):
    m = magic[::-1] if reverse else magic
    return m + struct.pack("<I", len(payload)) + payload


class ChunkTests(unittest.TestCase):
    def test_chunks_reversed_magic_and_size(self):
        b = chunk(b"MVER", struct.pack("<I", 18)) + chunk(b"MAID", b"\x00" * 8)
        got = [(m, s) for m, p, s in adt.chunks(b)]
        self.assertEqual(got, [(b"MVER", 4), (b"MAID", 8)])


class WaterTests(unittest.TestCase):
    def mh2o(self, lvf, heights=None, depth=None, exists=None, attrs=(0, 0xFF)):
        # ein Chunk (Index 0) mit einer Fläche 8x8, Rest leer
        header = 256 * 12
        inst_at = header
        attr_at = inst_at + 24
        exist_at = attr_at + 16
        vert_at = exist_at + (8 if exists is not None else 0)
        verts = b""
        if heights is not None:
            verts += struct.pack("<81f", *heights)
        if depth is not None:
            verts += bytes(depth)
        body = bytearray(vert_at + len(verts))
        struct.pack_into("<3I", body, 0, inst_at, 1, attr_at)
        struct.pack_into("<HHffBBBBII", body, inst_at, 2, lvf, 5.0, 7.0, 0, 0, 8, 8,
                         exist_at if exists is not None else 0, vert_at if verts else 0)
        struct.pack_into("<QQ", body, attr_at, *attrs)
        if exists is not None:
            struct.pack_into("<Q", body, exist_at, exists)
        body[vert_at:] = verts
        return bytes(body)

    def test_height_and_depth(self):
        hs = [float(i) for i in range(81)]
        w = adt.parse_mh2o(self.mh2o(0, hs, [0] * 81), 0, None)
        self.assertIn(0, w)
        self.assertEqual(w[0]["mask"], (1 << 64) - 1)
        self.assertEqual(w[0]["deep"], 0xFF)
        self.assertEqual(w[0]["levels"][80], 80.0)
        self.assertEqual(w[0]["type"], 2)
        self.assertNotIn(1, w)

    def test_no_vertex_data_uses_max_height(self):
        w = adt.parse_mh2o(self.mh2o(2), 0, None)
        self.assertEqual(w[0]["levels"][0], 7.0)

    def test_exists_bitmap(self):
        w = adt.parse_mh2o(self.mh2o(2, exists=0b101), 0, None)
        self.assertEqual(w[0]["mask"], 0b101)


class PlacementTests(unittest.TestCase):
    def test_mddf_and_modf(self):
        mddf = struct.pack("<II3f3fHH", 4242, 7, 100.0, 5.0, 200.0, 0.0, 90.0, 0.0, 2048, 0x40)
        modf = struct.pack("<II3f3f6fHHHH", 99, 8, 10.0, 1.0, 20.0, 0.0, 90.0, 0.0, *([0.0] * 6), 0x8, 0, 0, 1024)
        b = chunk(b"MDDF", mddf) + chunk(b"MODF", modf)
        p = adt.parse_placements(b)
        self.assertEqual([(x["kind"], x["fdid"], x["uid"]) for x in p], [("m2", 4242, 7), ("wmo", 99, 8)])
        self.assertAlmostEqual(p[0]["scale"], 2.0)
        self.assertAlmostEqual(p[1]["scale"], 1.0)
        self.assertEqual(p[0]["pos"], (100.0, 5.0, 200.0))

    def test_placement_without_fdid_flag_is_skipped(self):
        mddf = struct.pack("<II3f3fHH", 1, 7, 0, 0, 0, 0, 0, 0, 1024, 0)
        self.assertEqual(adt.parse_placements(chunk(b"MDDF", mddf)), [])


class CoordinateTests(unittest.TestCase):
    def test_to_hbd(self):
        o = 32 * adt.TILE
        wx, wy = adt.to_hbd(o - 926.4, o - 6542.9)
        self.assertAlmostEqual(wx, 926.4, places=6)
        self.assertAlmostEqual(wy, 6542.9, places=6)

    def test_model_to_hbd_yaw_90(self):
        # rot (0, 90, 0): Modell-Oben bleibt oben, Modell-x zeigt nach -wx, Modell-y nach +wy
        m, t = adt.placement(pos=(32 * adt.TILE, 0.0, 32 * adt.TILE), rot=(0.0, 90.0, 0.0), scale=1.0)
        def apply(v):
            return tuple(round(sum(m[i][k] * v[k] for k in range(3)) + t[i], 6) for i in range(3))
        self.assertEqual(apply((0, 0, 1)), (0, 0, 1))
        self.assertEqual(apply((1, 0, 0)), (-1, 0, 0))
        self.assertEqual(apply((0, 1, 0)), (0, 1, 0))

    def test_scale(self):
        m, t = adt.placement(pos=(32 * adt.TILE, 3.0, 32 * adt.TILE), rot=(0.0, 90.0, 0.0), scale=2.0)
        self.assertAlmostEqual(m[2][2], 2.0)
        self.assertAlmostEqual(t[2], 3.0)


class TerrainTests(unittest.TestCase):
    def test_mcnk(self):
        head = bytearray(0x80)
        struct.pack_into("<I", head, 0, 0x10000)            # hochaufgelöste Löcher
        head[0x14:0x1C] = bytes([0b1, 0, 0, 0, 0, 0, 0, 0x80])
        struct.pack_into("<I", head, 0x34, 148)
        struct.pack_into("<3f", head, 0x68, 1000.0, 2000.0, 50.0)
        sub = chunk(b"MCVT", struct.pack("<145f", *([1.0] * 145)))
        b = chunk(b"MCNK", bytes(head) + sub)
        c = adt.parse_mcnks(b)
        self.assertEqual(len(c), 1)
        self.assertEqual(c[0]["area"], 148)
        self.assertEqual(c[0]["heights"][0], 51.0)
        self.assertEqual(c[0]["holes"], 1 | (1 << 63))
        self.assertEqual((c[0]["px"], c[0]["py"]), (1000.0, 2000.0))


class ModelTests(unittest.TestCase):
    def test_m2_collision(self):
        h = bytearray(0x100)
        h[0:4] = b"MD20"
        struct.pack_into("<I", h, 4, 272)
        verts = struct.pack("<12f", 0, 0, 0, 1, 0, 0, 1, 1, 0, 0, 1, 0)
        idx = struct.pack("<6H", 0, 1, 2, 0, 2, 3)
        vat = len(h)
        iat = vat + len(verts)
        struct.pack_into("<II", h, 0xD8, 6, iat)
        struct.pack_into("<II", h, 0xE0, 4, vat)
        md20 = bytes(h) + verts + idx
        b = chunk(b"MD21", md20, reverse=False)
        vs, ts = models.m2_collision(b)
        self.assertEqual(len(vs), 4)
        self.assertEqual(ts, [(0, 1, 2), (0, 2, 3)])
        self.assertEqual(vs[2], (1.0, 1.0, 0.0))

    def test_wmo_collision_rule(self):
        self.assertTrue(models.collides(0x08, 0xFF))       # nur Kollision
        self.assertTrue(models.collides(0x20, 3))          # gerendert
        self.assertFalse(models.collides(0x24, 3))         # Detail (Gras, Deko)
        self.assertFalse(models.collides(0x00, 3))


if __name__ == "__main__":
    unittest.main()
