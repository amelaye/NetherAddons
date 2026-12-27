#!/usr/bin/env python3
"""Fabrique les textures de terrain (textures/*.png). Tout est calculé ici : aucune image tierce.

  python3 -I tools/make_textures.py             écrit textures/
  python3 -I tools/make_textures.py --sheet     écrit aussi une planche dans .run/textures.png (3 x 3 blocs par matière)
  python3 -I tools/make_textures.py --check     code 1 si une texture n'est pas à jour

Style : celui des blocs Minecraft par défaut. 16 x 16 pixels par bloc, quatre à six teintes proches, des paquets de
quelques pixels. Pas de contour, pas de relief éclairé, pas de dégradé, pas de détail fin.
"""
import math, os, random, struct, sys, zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N, FRAMES = 16, 8


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


class Tex:
    """Une image de N x N numéros de teinte, raccordable sur ses bords."""

    def __init__(self, name, palette):
        self.r, self.pal, self.px = random.Random(name), [rgb(c) for c in palette], [0] * (N * N)

    def noise(self, cx, cy):
        """Bruit doux à cx x cy mailles."""
        g = [[self.r.random() for _ in range(cx)] for _ in range(cy)]
        out = []
        for y in range(N):
            for x in range(N):
                u, v = (x + 0.5) * cx / N, (y + 0.5) * cy / N
                i, j, fx, fy = int(u), int(v), u % 1, v % 1
                a, b = g[j % cy][i % cx], g[j % cy][(i + 1) % cx]
                c, d = g[(j + 1) % cy][i % cx], g[(j + 1) % cy][(i + 1) % cx]
                out.append((a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy)
        return out

    def even(self, field, reach=3, force=0.85):
        """Retire les grandes zones claires ou sombres : ce sont elles qui trahissent la répétition du bloc."""
        span = range(-reach, reach + 1)
        out = []
        for y in range(N):
            for x in range(N):
                near = sum(field[(y + j) % N * N + (x + i) % N] for i in span for j in span) / len(span) ** 2
                out.append(field[y * N + x] - force * near)
        return out

    def spread(self, field, shares, tones=None):
        """Répartit les teintes selon le rang de chaque pixel : les proportions sont exactes, quel que soit le hasard."""
        order, total, start = sorted(range(N * N), key=lambda k: field[k]), sum(shares), 0.0
        for t, share in enumerate(shares):
            end = start + share / total * N * N
            for k in order[round(start):round(end)]:
                self.px[k] = tones[t] if tones else t
            start = end
        return self

    def blotch(self, shares, cx=6, cy=6, grain=0.35):
        """La base de presque tout : des taches, plus ou moins étirées et plus ou moins granuleuses."""
        soft = self.even(self.noise(cx, cy))
        return self.spread([a * (1 - grain) + self.r.random() * grain for a in soft], shares)

    def strokes(self, tone, count, low=2, high=4, down=False, over=None):
        """Petits traits droits de quelques pixels."""
        for _ in range(count):
            x, y = self.r.randrange(N), self.r.randrange(N)
            for i in range(self.r.randint(low, high)):
                k = (y + i) % N * N + x if down else y * N + (x + i) % N
                if over is None or self.px[k] in over:
                    self.px[k] = tone
        return self

    def dots(self, tone, count, size=1):
        for _ in range(count):
            x, y = self.r.randrange(N), self.r.randrange(N)
            for i in range(size):
                for j in range(size):
                    self.px[(y + j) % N * N + (x + i) % N] = tone
        return self

    def patches(self, tones, share, cells=4, grain=0.0):
        """Taches d'une autre matière sur `share` de la surface ; la première teinte borde, la dernière est au centre."""
        f = [a + grain * self.r.random() for a in self.even(self.noise(cells, cells), 4)]
        order = sorted(range(N * N), key=lambda k: -f[k])[:round(share * N * N)]
        for rank, k in enumerate(order):
            self.px[k] = tones[len(tones) - 1 - rank * len(tones) // len(order)]
        return self

    def shards(self, count, tones):
        """Cristaux : aplats anguleux, une teinte par éclat."""
        pts = [(self.r.randrange(N), self.r.randrange(N), tones[i % len(tones)]) for i in range(count)]
        for y in range(N):
            for x in range(N):
                def far(p):
                    dx, dy = (x - p[0] + N // 2) % N - N // 2, (y - p[1] + N // 2) % N - N // 2
                    return abs(dx + dy) + 0.6 * abs(dx - dy)
                self.px[y * N + x] = min(pts, key=far)[2]
        return self

    def draw(self, fn):
        """fn(x, y, teinte actuelle) -> teinte, ou None pour ne rien changer"""
        for y in range(N):
            for x in range(N):
                t = fn(x, y, self.px[y * N + x])
                if t is not None:
                    self.px[y * N + x] = t
        return self

    def rows(self):
        return [[self.pal[t] for t in self.px[y * N:(y + 1) * N]] for y in range(N)]


def stone(n, pal, dashes=9):
    """Pierre : fond uni, taches un peu allongées, quelques traits horizontaux."""
    t = Tex(n, pal).blotch([2, 5, 4, 1.4], 4, 7, 0.25)
    return t.strokes(0, dashes, 2, 4, over=(1, 2)).strokes(3, dashes // 2, 2, 3, over=(1, 2))


def soil(n, pal, shares=(1, 4, 5, 2)):
    return Tex(n, pal).blotch(shares, 8, 8, 0.6)


def beds(n, pal, rows=6):
    """Roche en lits horizontaux."""
    return Tex(n, pal).blotch([2, 4, 4, 2], 2, rows, 0.16).strokes(0, 4, 3, 6).strokes(3, 3, 2, 5)


def strands(n, pal):
    """Os, tendons, racines : bandes verticales."""
    return Tex(n, pal).blotch([2, 4, 4, 2], 8, 2, 0.14).strokes(0, 4, 3, 7, True).strokes(3, 3, 3, 6, True)


def pebbles(n, pal):
    """Gravier : grosses taches de teintes mélangées."""
    t = Tex(n, pal)
    f = t.noise(9, 9)
    order = list(range(len(pal)))
    t.r.shuffle(order)
    return t.spread(f, [1.4 if i == 0 else 1 for i in order], order).dots(0, 14)


def leafy(n, pal):
    """Mousse, lichen, villosités : grain moyen, brins clairs isolés."""
    return Tex(n, pal).blotch([3, 5, 4], 8, 8, 0.45).strokes(3, 9, 1, 2, True)


def glowing(n, pal, share=0.5, cells=6):
    """Bloc lumineux : deux teintes de roche (0, 1), puis des taches de plus en plus claires (2 à 5)."""
    return Tex(n, pal).blotch([1, 1], 5, 5, 0.4).patches([2, 3, 4, 5], share, cells, 0.45)


def cracks(n, pal, share=0.2, cells=4):
    """Roche (0 à 2) parcourue d'un réseau de fissures (3 bord, 4 cœur), comme un bloc de magma."""
    t = Tex(n, pal).blotch([3, 4, 3], 6, 6, 0.3)
    f = t.even(t.noise(cells, cells), 4)
    middle = sorted(f)[N * N // 2]
    order = sorted(range(N * N), key=lambda k: abs(f[k] - middle))[:round(share * N * N)]
    for rank, k in enumerate(order):
        t.px[k] = 4 if rank < 0.45 * len(order) else 3
    return t


def plate(n, pal, rot):
    """Tôle : bord clair en haut à gauche, sombre en bas à droite, quatre rivets, plaques de corrosion (4, 5, 6)."""
    t = Tex(n, pal).blotch([4, 5], 4, 4, 0.3).draw(lambda x, y, c: c + 1).patches([4, 5, 6], rot, 3)

    def edge(x, y, c):
        if x == 15 or y == 15:
            return 0
        if x == 0 or y == 0:
            return 3
        if x in (2, 13) and y in (2, 13):
            return 3
        if x in (3, 14) and y in (3, 14):
            return 0
    return t.draw(edge)


def pipes(n, pal):
    t = Tex(n, pal)
    rust = t.noise(4, 4)
    limit = sorted(rust)[round(0.75 * N * N)]

    def fn(x, y, c):
        if y in (4, 12):
            return (0, 2, 3, 1)[x % 4]
        v = (0, 2, 3, 1)[x % 4]
        return 4 if rust[y * N + x] > limit and v in (1, 2) else v
    return t.draw(fn)


def grate(n, pal):
    t = Tex(n, pal).blotch([1, 1], 4, 4, 0.5)
    return t.draw(lambda x, y, c: (4 if (x % 4 == 0 and y % 4 == 0) else 2 + c) if x % 4 == 0 or y % 4 == 0 else c)


def lamp(n, pal):
    """Lampe : cadre sombre, verre en grosses taches."""
    t = Tex(n, pal).blotch([3, 4, 3], 4, 4, 0.25).draw(lambda x, y, c: c + 2)
    return t.draw(lambda x, y, c: (0 if (x + y) % 3 else 1) if x in (0, 15) or y in (0, 15)
                  else 1 if x in (7, 8) and y in (7, 8) else None)


def concrete(n, pal):
    """Béton (0 à 2), de courtes fissures (3), quelques points de mousse (4)."""
    t = Tex(n, pal).blotch([2, 6, 2], 4, 4, 0.5).dots(4, 6)
    return t.strokes(3, 3, 2, 4).strokes(3, 3, 2, 4, True)


def fossil(n, pal):
    """Marne, avec une petite coquille à peine plus claire."""
    t = stone(n, pal, 5)
    for ox, oy in ((6, 9),):
        for j, row in enumerate((" ## ", "#..#", "#.# ", " ## ")):
            for i, c in enumerate(row):
                if c != " ":
                    t.px[(oy + j) * N + ox + i] = 4 if c == "#" else 0
    return t


def liquid(n, pal):
    """Bande de FRAMES images qui bouclent : de larges taches qui glissent, comme l'eau et la lave."""
    t = Tex(n, pal)
    a, b, c = t.noise(3, 3), t.noise(3, 4), t.noise(5, 5)
    rows = []
    for f in range(FRAMES):
        w = 2 * math.pi * f / FRAMES
        field = [math.sin(2 * math.pi * a[k] + w) + math.sin(2 * math.pi * b[k] - w) + 0.5 * c[k] for k in range(N * N)]
        rows += t.spread(t.even(field), [2, 6, 6, 0.8]).rows()
    return rows


T = {
    # Marais
    "sulfur_rock": lambda n: stone(n, ["9A7F2E", "AE923A", "BDA246", "CDB45A"]),
    "sulfur_mud": lambda n: soil(n, ["5C4F22", "6A5C2A", "766832", "85763C"]),
    "vermilion_rock": lambda n: beds(n, ["7E3626", "91432F", "A05038", "B06246"]),
    "bile_lantern": lambda n: glowing(n, ["7A5A1E", "8E6A26", "C08426", "E2A83A", "F6CC62", "FFE9A2"]),
    "travertine": lambda n: beds(n, ["C2B086", "D0C098", "DCCEAA", "E8DEC0"]),
    "pumice": lambda n: Tex(n, ["7E7762", "9C947C", "A8A088", "B6AE98"]).blotch([1, 5, 5, 2], 7, 7, 0.4).dots(0, 12),
    "sulfur_crust": lambda n: soil(n, ["C6A82E", "D8BC3E", "E4CC52", "F0DE7A"], (2, 4, 4, 2)),
    "sulfur_geode": lambda n: Tex(n, ["B8921A", "D4AE26", "E8C63C", "F8E078", "FFF2B4"]).shards(16, [1, 2, 1, 3, 2, 0]).dots(4, 5),
    # Titans
    "ossuary_rock": lambda n: stone(n, ["948A74", "A79D86", "B4AA93", "C4BBA4"]),
    "bone_dust": lambda n: soil(n, ["C6BCA2", "D2C8AE", "DCD3BB", "E8E0CC"], (1.5, 5, 5, 2)),
    "fossil_marl": lambda n: fossil(n, ["58554D", "66635A", "716D64", "7E7A70", "8E887A"]),
    "marrow_glow": lambda n: glowing(n, ["B0A68E", "C2B8A0", "6FA8D8", "8FC4EE", "B4DCFA", "E2F4FF"], 0.4),
    "petrified_bone": lambda n: strands(n, ["C0B698", "D2C9AC", "DED6BC", "ECE6D2"]),
    "grave_slate": lambda n: beds(n, ["3C444E", "47505B", "525C68", "616C78"], 8),
    "funeral_moss": lambda n: leafy(n, ["47564F", "53645C", "607268", "7E9286"]),
    # Désert
    "black_sandstone": lambda n: beds(n, ["28242E", "312C38", "3A3442", "464050"]),
    "black_sand": lambda n: soil(n, ["1C1A20", "24212A", "2C2832", "38333F"]),
    "volcanic_glass": lambda n: Tex(n, ["100C18", "181222", "221A30", "3A2C52"]).blotch([3, 5, 3], 4, 4, 0.2).strokes(3, 5, 2, 3),
    "ember_vein": lambda n: cracks(n, ["241A1C", "2E2224", "3A2B2A", "D8621C", "FFAE48"], 0.34),
    "cooling_basalt": lambda n: cracks(n, ["332C2E", "3E3638", "494042", "6A2E22", "8C3C28"], 0.13),
    "grey_ash": lambda n: soil(n, ["625F66", "6E6B72", "79767D", "88858B"], (1, 5, 5, 1.5)),
    "night_quartz": lambda n: Tex(n, ["4A3E80", "5E5098", "7466B2", "9488CE", "BCB2E8"]).shards(16, [1, 2, 1, 3, 2, 0]).dots(4, 5),
    # Mécanique
    "slag_rock": lambda n: stone(n, ["3C3733", "48423D", "534C46", "625A52"]),
    "cog_gravel": lambda n: pebbles(n, ["3E3833", "554E47", "675F56", "7A7166", "8A5C3A", "A8843E"]),
    "rusted_plate": lambda n: plate(n, ["4E3426", "7E5A42", "8C664A", "A68062", "75401F", "8E5228", "A66634"], 0.42),
    "amber_lamp": lambda n: lamp(n, ["4A3220", "6E4C2E", "D8902C", "F2B244", "FFD67C"]),
    "verdigris_plate": lambda n: plate(n, ["2E4C42", "7C5E3C", "8E6E48", "8CB4A0", "4A7868", "5C8E7C", "70A48F"], 0.66),
    "pipe_bundle": lambda n: pipes(n, ["3E2E22", "6E5238", "8E6C48", "B48E60", "7E4A2A"]),
    "scrap_block": lambda n: pebbles(n, ["3A3632", "5C544C", "746A60", "7C4E32", "9A6A42", "5A7A6C", "A09A90"]),
    "oil_gravel": lambda n: pebbles(n, ["1E1C1F", "2A272B", "343036", "403B42", "3E3A56"]),
    "iron_grate": lambda n: grate(n, ["1C1A19", "262321", "5C5650", "6E675F", "8A8278"]),
    # Entrailles
    "living_flesh": lambda n: Tex(n, ["742A38", "863544", "944250", "A8545F"]).blotch([2, 4, 4, 1.5], 5, 5, 0.22),
    "sinew_wall": lambda n: strands(n, ["A8686A", "BC7E7C", "CC9490", "DEB0A8"]),
    "biolume_node": lambda n: glowing(n, ["863544", "944250", "D06A88", "EC90A6", "FFB8C6", "FFE4E8"], 0.45),
    "dark_flesh": lambda n: Tex(n, ["361C38", "432546", "502F52", "604062"]).blotch([2, 4, 4, 1.5], 5, 5, 0.22),
    "pale_flesh": lambda n: Tex(n, ["C08A84", "CE9A92", "DAAAA0", "E6BEB4"]).blotch([2, 4, 4, 1.5], 5, 5, 0.22),
    "villi": lambda n: leafy(n, ["6E2836", "803242", "923E4E", "BC6A74"]),
    "nacre": lambda n: Tex(n, ["D2C6D0", "DED4DA", "E8E0E2", "F4EEEC", "D4E0E6"]).blotch([2, 4, 5, 3], 4, 4, 0.15).patches([4], 0.12, 4),
    # Abysses
    "abyss_rock": lambda n: stone(n, ["141A14", "1B231B", "232C22", "2E392C"]),
    "abyss_rock_veined": lambda n: cracks(n, ["141A14", "1B231B", "232C22", "66B01A", "B8F03C"], 0.2),
    "abyss_moss": lambda n: leafy(n, ["18301A", "203E22", "2A4C2A", "4A7A34"]),
    "cracked_concrete": lambda n: concrete(n, ["6C6D67", "777872", "82837D", "4C4D49", "5E7A38"]),
    "blood_lichen": lambda n: leafy(n, ["521414", "661B1A", "7A2422", "A83A32"]),
    "mutant_rock": lambda n: stone(n, ["22302F", "2B3C3A", "354846", "46505A"]),
    "radioactive_crust": lambda n: Tex(n, ["4C5E1C", "5E7424", "718A2C", "A4C83A"]).blotch([3, 4, 3, 1], 6, 6, 0.4).dots(3, 6),
    "root_mat": lambda n: strands(n, ["22331C", "2E4426", "3A5430", "4E6C3C"]),
    "neon_root": lambda n: glowing(n, ["2E5A14", "3E741A", "84C41E", "A8E42E", "CCF85A", "ECFFA6"], 0.6),
    # Liquides
    "radioactive_sludge": lambda n: liquid(n, ["86C41E", "90CE24", "9AD82C", "AEE640"]),
    "toxic_pool": lambda n: liquid(n, ["114F3E", "145844", "17614B", "227458"]),
    "acid": lambda n: liquid(n, ["C8A224", "D0AA2A", "D8B232", "E6C44C"]),
    "ichor": lambda n: liquid(n, ["822440", "8A2A46", "92304C", "A6425C"]),
}


def png(path, rows):
    raw = b"".join(b"\0" + bytes(v for p in row for v in p) for row in rows)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", len(rows[0]), len(rows), 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def pixels(path):
    """Pixels d'une image écrite par png() : on compare les pixels, la compression varie d'une version à l'autre."""
    data, pos, idat = open(path, "rb").read(), 8, b""
    while pos < len(data):
        size = struct.unpack(">I", data[pos:pos + 4])[0]
        idat += data[pos + 8:pos + 8 + size] if data[pos + 4:pos + 8] == b"IDAT" else b""
        pos += size + 12
    return zlib.decompress(idat)


def main():
    stale, images = 0, []
    for name, make in T.items():
        rows = make(name)
        rows = rows if isinstance(rows, list) else rows.rows()
        images.append(rows[:N])
        path = os.path.join(ROOT, "textures", "netheraddons_%s.png" % name)
        if "--check" not in sys.argv:
            png(path, rows)
        elif not os.path.exists(path) or pixels(path) != b"".join(b"\0" + bytes(v for p in r for v in p) for r in rows):
            print("à refaire : " + os.path.relpath(path, ROOT))
            stale = 1
    if "--sheet" in sys.argv:
        cols, zoom, box = 8, 3, 3 * N * 3
        canvas = [[(20, 20, 20)] * (cols * (box + 8)) for _ in range((len(images) + cols - 1) // cols * (box + 8))]
        for k, img in enumerate(images):
            for y in range(box):
                for x in range(box):
                    canvas[k // cols * (box + 8) + y][k % cols * (box + 8) + x] = img[y // zoom % N][x // zoom % N]
        png(os.path.join(ROOT, ".run", "textures.png"), canvas)
        print(os.path.join(ROOT, ".run", "textures.png"))
    sys.exit(stale)


main()
