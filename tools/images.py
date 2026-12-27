#!/usr/bin/env python3
"""Conversions d'images pour tools/apercu.sh : raw <dossier> <sortie> | png <entrée.ppm> <sortie.png>"""
import glob, os, struct, sys, zlib


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


if sys.argv[1] == "raw":  # textures de make_textures.py : RVB, sans filtre ; première image des animations
    with open(sys.argv[3], "wb") as out:
        for path in sorted(glob.glob(os.path.join(sys.argv[2], "netheraddons_*.png"))):
            data, pos, idat = open(path, "rb").read(), 8, b""
            n = struct.unpack(">I", data[16:20])[0]
            while pos < len(data):
                size = struct.unpack(">I", data[pos:pos + 4])[0]
                if data[pos + 4:pos + 8] == b"IDAT":
                    idat += data[pos + 8:pos + 8 + size]
                pos += size + 12
            raw = zlib.decompress(idat)
            w = n * 3 + 1
            out.write(("%s %d\n" % (os.path.basename(path)[13:-4], n)).encode())
            out.write(b"".join(raw[y * w + 1:(y + 1) * w] for y in range(n)))
else:
    data = open(sys.argv[2], "rb").read()
    _, size, _, pixels = data.split(b"\n", 3)
    w, h = map(int, size.split())
    raw = b"".join(b"\0" + pixels[y * w * 3:(y + 1) * w * 3] for y in range(h))
    open(sys.argv[3], "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                                  + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))
