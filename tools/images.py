#!/usr/bin/env python3
"""Conversions d'images pour les aperçus.
  images.py raw <sortie> <dossier de textures>...   toutes les images en RVBA, pour tools/apercu.lua
  images.py png <entrée.ppm> <sortie.png>"""
import glob, os, struct, sys, zlib


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


def read_png(path):
    """(largeur, hauteur, octets RVBA) : lit les PNG courants 1 à 8 bits, palette et filtres compris."""
    data, pos, idat, plte, trns = open(path, "rb").read(), 8, b"", b"", b""
    w, h, depth, kind, _, _, lace = struct.unpack(">IIBBBBB", data[16:29])
    if lace or depth == 16:
        return None
    while pos < len(data):
        size, name = struct.unpack(">I", data[pos:pos + 4])[0], data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + size]
        if name == b"IDAT": idat += body
        elif name == b"PLTE": plte = body
        elif name == b"tRNS": trns = body
        pos += size + 12
    n = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[kind]
    raw, line, bpp = zlib.decompress(idat), (w * n * depth + 7) // 8, max(1, n * depth // 8)
    prev, out = bytearray(line), bytearray()
    for y in range(h):
        f, row = raw[y * (line + 1)], bytearray(raw[y * (line + 1) + 1:(y + 1) * (line + 1)])
        for i in range(line if f else 0):
            a, b, c = row[i - bpp] if i >= bpp else 0, prev[i], prev[i - bpp] if i >= bpp else 0
            if f == 1: p = a
            elif f == 2: p = b
            elif f == 3: p = (a + b) // 2
            else:
                q = a + b - c
                pa, pb, pc = abs(q - a), abs(q - b), abs(q - c)
                p = a if pa <= pb and pa <= pc else b if pb <= pc else c
            row[i] = (row[i] + p) & 255
        prev = row
        px = row if depth == 8 else [row[x * depth // 8] >> (8 - depth - x * depth % 8) & ((1 << depth) - 1)
                                     for x in range(w)]
        for x in range(w):
            if kind == 3:
                k = px[x]
                out += plte[3 * k:3 * k + 3] + bytes([trns[k] if k < len(trns) else 255])
            elif kind == 0:
                v = px[x] * 255 // ((1 << depth) - 1)
                out += bytes([v, v, v, 0 if trns and struct.unpack(">H", trns)[0] == px[x] else 255])
            elif kind == 2: out += px[3 * x:3 * x + 3] + b"\xff"
            elif kind == 4: out += bytes([px[2 * x]] * 3 + [px[2 * x + 1]])
            else: out += px[4 * x:4 * x + 4]
    return w, h, bytes(out)


if sys.argv[1] == "raw":
    with open(sys.argv[2], "wb") as out:
        for folder in sys.argv[3:]:
            for path in sorted(glob.glob(os.path.join(folder, "*.png"))):
                image = read_png(path)
                if image:
                    out.write(("%s %d %d\n" % (os.path.basename(path), image[0], image[1])).encode() + image[2])
else:
    data = open(sys.argv[2], "rb").read()
    _, size, _, pixels = data.split(b"\n", 3)
    w, h = map(int, size.split())
    raw = b"".join(b"\0" + pixels[y * w * 3:(y + 1) * w * 3] for y in range(h))
    open(sys.argv[3], "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                                  + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))
