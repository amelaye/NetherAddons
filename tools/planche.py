#!/usr/bin/env python3
"""Assemble des .ppm 640x360 sur deux colonnes : planche.py <sortie.png> <a.ppm> <b.ppm> ..."""
import struct, sys, zlib
W, H = 640, 360
ims = [open(p, "rb").read().split(b"\n", 3)[3] for p in sys.argv[2:]]
if len(ims) % 2:
    ims.append(bytes(W * H * 3))
raw = b"".join(b"\0" + ims[i][y * W * 3:(y + 1) * W * 3] + ims[i + 1][y * W * 3:(y + 1) * W * 3]
               for i in range(0, len(ims), 2) for y in range(H))


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


open(sys.argv[1], "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(
    ">IIBBBBB", 2 * W, H * len(ims) // 2, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))
