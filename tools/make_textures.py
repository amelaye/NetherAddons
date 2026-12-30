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
    """« RRVVBB » ou « RRVVBBAA » ; un vide (None) est transparent."""
    return (0, 0, 0, 0) if h is None else tuple(int(h[i:i + 2], 16) for i in range(0, len(h), 2))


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


def brick(n, pal, high=4, wide=8):
    """Briques (0 joint, 1 à 4 matière) : chaque brique a sa teinte, comme un mur Minecraft."""
    t = Tex(n, pal).blotch([2, 5, 4], 6, 6, 0.4)
    tones = {}

    def fn(x, y, c):
        row = y // high
        col = ((x + (wide // 2 if row % 2 else 0)) % N) // wide
        if y % high == high - 1 or (x + (wide // 2 if row % 2 else 0)) % wide == wide - 1:
            return 0
        lift = tones.setdefault((row, col), t.r.choice([0, 0, 1]))
        return 1 + min(3, c + lift)
    return t.draw(fn)


def polished(n, pal):
    """Bloc poli : matière calme, un liseré un ton plus clair en haut et à gauche, plus sombre en bas et à droite."""
    t = Tex(n, pal).blotch([2, 6, 2], 4, 4, 0.3).draw(lambda x, y, c: c + 1)
    return t.draw(lambda x, y, c: 0 if x == 15 or y == 15 else 4 if x == 0 or y == 0 else None)


def planks(n, pal):
    t = Tex(n, pal).blotch([3, 5, 3], 3, 14, 0.15).draw(lambda x, y, c: c + 1)
    return t.draw(lambda x, y, c: 0 if y % 4 == 3 or (x == (3 if y // 4 % 2 else 11)) else None)


def fire(n, pal, still=False):
    """Flammes : des langues plus claires au cœur, huit images."""
    rows = []
    for f in range(1 if still else FRAMES):
        t = Tex(n + str(f), [None] + pal)
        tops = [4 + abs(x - 7.5) * 0.9 + 3 * t.r.random() for x in range(N)]
        for x in range(1, 15):
            for y in range(N):
                if y >= tops[x]:
                    depth = (y - tops[x]) / (N - tops[x])
                    t.px[y * N + x] = 1 + min(3, int(4 * depth * (1 - abs(x - 7.5) / 11)))
        rows += t.rows()
    return rows


def mosaic(n, pal):
    """Tesselles de trois pixels, chacune d'une teinte, sur un joint (0)."""
    t = Tex(n, pal)
    tones = [t.r.choice([1, 2, 2, 3]) for _ in range(16)]
    return t.draw(lambda x, y, c: 0 if x % 4 == 3 or y % 4 == 3 else tones[y // 4 * 4 + x // 4])


def seal(n, pal):
    """Dalle scellée : un soleil à huit rayons gravé dans le travertin."""
    t = polished(n, pal)

    def fn(x, y, c):
        dx, dy = abs(x - 7.5), abs(y - 7.5)
        r = math.hypot(dx, dy)
        return 5 if r < 2.2 or 3.4 < r < 6.4 and (dx < 1 or dy < 1 or abs(dx - dy) < 0.9) else None
    return t.draw(fn)


def scales(n, pal):
    """Tuiles de cuivre : rangs d'écailles décalées, chacune arrondie en bas."""
    t = Tex(n, pal).blotch([2, 5, 3], 5, 5, 0.3)

    def fn(x, y, c):
        row = y // 5 if y < 15 else 0
        u, v = (x + (4 if row % 2 else 0)) % 8, y % 5 if y < 15 else 0
        if v == 4 and u in (2, 3, 4, 5) or v == 3 and u in (0, 1, 6, 7):
            return 0
        return 4 if v == 0 and u in (3, 4) else 1 + c
    return t.draw(fn)


def starry(n, pal, big):
    """Émail de nuit ; big : une étoile à quatre branches."""
    t = Tex(n, pal).blotch([4, 5, 2], 4, 4, 0.2)

    def fn(x, y, c):
        dx, dy = abs(x - 7.5), abs(y - 7.5)
        if dx + dy < 2.1:
            return 5
        if min(dx, dy) < 1 and max(dx, dy) < (6 if big else 4):
            return 4
        return 3 if dx + dy < 4 else None
    return t.draw(fn)


def panel(n, pal, fn):
    """Matière calme (0 a 2) sur laquelle fn(x, y) pose un dessin simple."""
    return Tex(n, pal).blotch([2, 6, 2], 4, 4, 0.3).draw(lambda x, y, c: fn(x, y))


def spiral(x, y, turns=2.4):
    r, a = math.hypot(x - 7.5, y - 7.5), math.atan2(y - 7.5, x - 7.5) / (2 * math.pi)
    return r < 6.6 and (r / 6.6 * turns - a) % 1 < 0.5


def canvas(n, pal):
    """Toile à rayures délavées."""
    t = Tex(n, pal).blotch([1, 1], 7, 7, 0.6)
    return t.draw(lambda x, y, c: c + (2 if x // 4 % 2 else 0))


def rings(n, pal):
    """Bois de bout : cernes carrés."""
    t = Tex(n, pal).blotch([1, 1], 5, 5, 0.5)
    return t.draw(lambda x, y, c: 0 if max(abs(x - 7.5), abs(y - 7.5)) > 7
                  else 1 + (int(max(abs(x - 7.5), abs(y - 7.5))) // 2 + c // 2 * 0) % 2 * 2 + (c and 0))


def art(pal, *rows):
    """Dessin pixel par pixel : un chiffre par teinte, un point pour le vide."""
    t = Tex("art", [None] + pal)
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            t.px[y * N + x] = 0 if c in ". " else int(c, 16) + 1
    return t


def blades(n, pal, count, low, high, lean=0.25):
    """Touffe d'herbe : des brins d'un pixel, plus clairs vers la pointe."""
    t = Tex(n, [None] + pal)
    for b in range(count):
        x, h = 1.5 + 13 * (b + t.r.random()) / count, t.r.randint(low, high)
        slope = (t.r.random() - 0.5) * 2 * lean
        for i in range(h):
            px = int(x + slope * i)
            if 0 <= px < N:
                t.px[(N - 1 - i) * N + px] = 1 + min(len(pal) - 1, int(len(pal) * i / h))
    return t


def reed(n, pal, tip):
    """Trois tiges creuses ; la pointe porte un épi sombre."""
    t = Tex(n, [None] + pal)
    for x, top in ((3, 5), (7, 1), (12, 7)):
        for y in range(top if tip else 0, N):
            t.px[y * N + x], t.px[y * N + x + 1] = 3, 2
            if (y + x) % 7 == 0:
                t.px[y * N + x] = t.px[y * N + x + 1] = 1
        if tip:
            for y in range(top, top + 5):
                t.px[y * N + x], t.px[y * N + x + 1] = 4, 5
    return t


def beard(n, pal, tip):
    t = Tex(n, [None] + pal)
    for x in range(2, 14):
        if t.r.random() < 0.72:
            end = t.r.randint(5, 14) if tip else N
            tone = t.r.randint(1, len(pal))
            for y in range(end):
                if t.r.random() < 0.9:
                    t.px[y * N + x] = tone if y < end - 2 or not tip else len(pal)
    return t


def lily(n, pal, sunk):
    """Feuille ronde fendue, nervures claires."""
    t = Tex(n, [None] + pal).blotch([1, 1], 5, 5, 0.4)

    def fn(x, y, c):
        dx, dy = x - 7.5, y - 7.5
        r = math.hypot(dx, dy)
        if r > 7.6 or (abs(dy) < 0.9 and dx > 1.5):
            return 0
        if r > 6.4:
            return 1
        return 4 if abs(abs(dx) - abs(dy)) < 0.6 and r > 2 else 2 + c
    return t.draw(fn)


def gas(n, pal):
    """Volutes translucides : trois opacités voisines, sans bord net."""
    t = Tex(n, pal)
    return t.spread(t.even(t.noise(4, 4), 4), [3, 4, 3])


def vent(n, pal, hot):
    """Bouche de geyser : couronne claire, gorge sombre ou brûlante."""
    t = beds(n, pal[:4], 6)
    t.pal = [rgb(c) for c in pal]

    def fn(x, y, c):
        r = max(abs(x - 7.5), abs(y - 7.5)) + 0.45 * min(abs(x - 7.5), abs(y - 7.5))
        return 5 if r < 3.4 else 4 if r < 5 else 3 if r < 6.2 else None
    return t.draw(fn)


def puff(n, pal, size=6.4):
    """Bouffée ronde et irrégulière, pour les particules."""
    t = Tex(n, [None] + pal)
    f = t.noise(5, 5)

    def fn(x, y, c):
        r = math.hypot(x - 7.5, y - 7.5) + 3.2 * (f[y * N + x] - 0.5)
        return 0 if r > size else 1 + min(len(pal) - 1, int(len(pal) * (1 - r / size)))
    return t.draw(fn)


def torch(n, pal, still=False):
    """Même plan que la torche de minetest_game (manche en 7 à 8, flamme au-dessus), flamme bleue animée."""
    rows = []
    for f in range(1 if still else FRAMES * 2):
        t = Tex(n + str(f), [None] + pal)
        for y in range(6, N):
            t.px[y * N + 7], t.px[y * N + 8] = 1 + (y % 3 == 0), 2
        for y in range(6, 8):
            t.px[y * N + 7] = t.px[y * N + 8] = 6
        for y in range(2 + t.r.randint(0, 1), 6):
            for x in range(6, 10):
                if (x in (7, 8) or t.r.random() < 0.55) and (y > 2 or x in (7, 8)):
                    t.px[y * N + x] = 5 if x in (7, 8) and y > 3 else t.r.choice([3, 4])
        rows += t.rows()
    return rows


T = {
    # Marais : blocs taillés, flore, geysers, gaz
    "mineral_water": lambda n: liquid(n, ["7CC4B8", "88CEC2", "94D8CC", "B2E6DC"]),
    "sulfur_rock_polished": lambda n: polished(n, ["927728", "AA8F38", "B4993F", "BEA348", "CDB45A"]),
    "sulfur_brick": lambda n: brick(n, ["86702A", "A88E3A", "B49A40", "C0A64A", "CDB45A"]),
    "travertine_polished": lambda n: polished(n, ["B8A67C", "D0C098", "D8C9A3", "E0D3B0", "ECE3C8"]),
    "travertine_brick": lambda n: brick(n, ["B09E74", "CCBC94", "D6C7A0", "E0D3B0", "E8DEC0"]),
    "vermilion_brick": lambda n: brick(n, ["6A2C20", "8A3E2C", "984A34", "A6563E", "B46848"]),
    "petrified_log": lambda n: strands(n, ["5A5040", "6C6150", "7C705C", "8E816A"]),
    "petrified_log_top": lambda n: rings(n, ["5A5040", "7C705C", "85785F", "9A8C70", "A89A7C"]),
    "petrified_planks": lambda n: planks(n, ["5E5340", "80725A", "8C7E64", "988A6E"]),
    "lampion_stem": lambda n: strands(n, ["B89A5E", "C8AC70", "D6BC82", "E4CE9A"]),
    "lampion_cap": lambda n: glowing(n, ["C4702A", "D07E30", "DE9238", "EEAE4C", "FACC6C", "FFE8A8"], 0.42, 5),
    "sulfur_shard": lambda n: Tex(n, ["D4AE26", "E8C63C", "F4D860", "FFF0A0"]).blotch([2, 4, 4, 2], 8, 3, 0.2),
    "cured_acid": lambda n: Tex(n, ["C8B450", "D6C466", "E2D27C", "F0E6A8"]).shards(12, [1, 2, 0, 3]),
    "limescale": lambda n: Tex(n, ["CFC9B4", "DAD5C2", "E4E0D0", "EEEBDF"]).blotch([2, 4, 4, 2], 4, 4, 0.4),
    "amber_grass": lambda n: blades(n, ["7A6424", "9C8230", "C0A03C", "DCBE58"], 11, 5, 12),
    "lampion_mushroom": lambda n: art(["C8AC70", "E4CE9A", "D07E30", "EEAE4C", "FFE8A8"],
                                      *["................"] * 6, "......222.......", ".....23332......", "....2343332.....",
                                      "....3332343.222.", "....2.1.2..23332", "......01...34332", "......01...2.1.2",
                                      "......01.....01.", "......01.....01.", "......01.....01."),
    "hollow_reed": lambda n: reed(n, ["6E6426", "8E8234", "AEA048"], False),
    "hollow_reed_tip": lambda n: reed(n, ["6E6426", "8E8234", "AEA048", "7E3E26", "96502E"], True),
    "sulfur_beard": lambda n: beard(n, ["A88C2C", "C2A438", "DABE50"], False),
    "sulfur_beard_tip": lambda n: beard(n, ["A88C2C", "C2A438", "DABE50"], True),
    "sulfur_lily": lambda n: lily(n, ["6E7A2A", "8A9634", "98A43E", "C2C45E"], False),
    "sulfur_lily_sunk": lambda n: lily(n, ["6E7A2A70", "8A963470", "98A43E70", "C2C45E70"], True),
    "sulfur_gas": lambda n: gas(n, ["C8B83C48", "D4C44A58", "DED05A68"]),
    "gas_vent": lambda n: soil(n, ["A8902A", "C6AC36", "D8C04A", "E8D26A"]).dots(0, 9, 2),
    "geyser_vent": lambda n: vent(n, ["C2B086", "D0C098", "DCCEAA", "E8DEC0", "8A7444", "3C3222"], False),
    "geyser_vent_boiling": lambda n: vent(n, ["C2B086", "D0C098", "DCCEAA", "E8DEC0", "C89A3C", "F4E6B0"], True),
    # Petites structures
    "mosaic_azure": lambda n: mosaic(n, ["C8BC98", "3F8FA0", "56A8B4", "7CC4C8"]),
    "mosaic_ochre": lambda n: mosaic(n, ["C8BC98", "B0702A", "C88838", "DCA450"]),
    "mosaic_rose": lambda n: mosaic(n, ["C8BC98", "B05A66", "C6727A", "DA9094"]),
    "mosaic_violet": lambda n: mosaic(n, ["C8BC98", "5E4A8C", "74609E", "9480B8"]),
    "mosaic_white": lambda n: mosaic(n, ["B8AC88", "DCD4BC", "E8E2CE", "F2EEE0"]),
    "bath_ochre": lambda n: liquid(n, ["C07E34", "C88A3E", "D0964A", "DEB06C"]),
    "bath_rose": lambda n: liquid(n, ["CC7E86", "D48A90", "DC989C", "EAB4B4"]),
    "bath_violet": lambda n: liquid(n, ["7E62A8", "8A6EB2", "967CBC", "B09ACE"]),
    "bath_murky": lambda n: liquid(n, ["5E5444", "685E4C", "726854", "847A64"]),
    "valve": lambda n: Tex(n, ["6E5224", "8A6A30", "A6823E", "C09C52"]).blotch([2, 4, 4, 1.5], 5, 5, 0.3),
    "travertine_seal": lambda n: seal(n, ["A8966C", "C2B086", "CCBC94", "D4C6A0", "E8DEC0", "8A6A30"]),
    "singing_stalactite": lambda n: strands(n, ["D8C48C", "E6D49C", "F2E4B4", "FCF4D2"]),
    "canvas": lambda n: canvas(n, ["8E3A2A", "9A4632", "C8A862", "D4B672"]),
    "notebook": lambda n: Tex(n, ["DCCFA8", "E8DDBC", "6A5A40", "8A5A34"]).blotch([1, 1], 5, 5, 0.6).draw(
        lambda x, y, c: 3 if x in (7, 8) or x in (0, 15) or y < 4 or y > 11 else 2 if y % 2 and x % 7 and y < 11 else None),
    "notebook_side": lambda n: Tex(n, ["7A4E2C", "8A5A34"]).blotch([1, 1], 5, 5, 0.6),
    # L'Alambic Noyé
    "copper_plate": lambda n: plate(n, ["6E3E20", "9A5C32", "AC6A3C", "CC8C58", "8A5230", "94603C", "A8764E"], 0.12),
    "copper_patina": lambda n: plate(n, ["3E5A4C", "8A5C38", "9A6A42", "9CC0AC", "4E8270", "62967F", "78AA92"], 0.6),
    "copper_grate": lambda n: Tex(n, [None, "8A5230", "AC6A3C", "CC8C58"]).draw(
        lambda x, y, c: 3 if x % 4 == 0 and y % 4 == 0 else 2 if y % 4 == 0 else 1 if x % 4 == 0 else 0),
    "copper_chain": lambda n: art(["7A4826", "A8683A", "D09460"], *([".......00.......", "......1221......", "......1..2......",
                                  "......1..2......", "......1..2......", "......0110......", ".......22.......", ".......12......."] * 2)),
    "copper_vat": lambda n: Tex(n, ["7A4826", "9A5C32", "AC6A3C", "C08050", "4E8270"]).blotch([2, 5, 3], 8, 3, 0.2).draw(
        lambda x, y, c: 4 if y in (2, 13) else 0 if y in (3, 14) or x == 15 else c + 1),
    "copper_vat_top": lambda n: vent(n, ["8A5230", "9A5C32", "AC6A3C", "C08050", "6E3E20", "D8B232"], False),
    "amber_glass": lambda n: Tex(n, ["E2A83A60", "EAB84C68", "F6D47890"]).blotch([4, 4], 4, 4, 0.3).draw(
        lambda x, y, c: 2 if x in (0, 15) or y in (0, 15) or (x + y == 9 and 2 < x < 7) else None),
    "smoked_glass": lambda n: Tex(n, ["3A3020E8", "443824E8", "5C4C30F0"]).blotch([4, 4], 4, 4, 0.3).draw(
        lambda x, y, c: 2 if x in (0, 15) or y in (0, 15) else None),
    "white_glass": lambda n: Tex(n, ["E8F4F070", "F4FAF678", "FFFFFFB0"]).blotch([4, 4], 4, 4, 0.3).draw(
        lambda x, y, c: 2 if x in (0, 15) or y in (0, 15) or (x + y == 9 and 2 < x < 7) else None),
    "syrup_red": lambda n: gas(n, ["B83A2AC0", "C84A34C8", "DC6A4CD0"]),
    "syrup_yellow": lambda n: gas(n, ["D8A820C0", "E4B834C8", "F2CE5CD0"]),
    "syrup_green": lambda n: gas(n, ["6E9A2AC0", "80AE36C8", "9CC656D0"]),
    "valve_red": lambda n: Tex(n, ["7E2A1E", "A03A2A", "BC5240", "D0705A"]).blotch([2, 4, 4, 1.5], 5, 5, 0.3),
    "valve_yellow": lambda n: Tex(n, ["9A7418", "BC9226", "D6AE3C", "ECCB66"]).blotch([2, 4, 4, 1.5], 5, 5, 0.3),
    "valve_green": lambda n: Tex(n, ["48681E", "5E822A", "769C3A", "94B858"]).blotch([2, 4, 4, 1.5], 5, 5, 0.3),
    "brass_hatch": lambda n: vent(n, ["8A6A30", "A6823E", "B8944C", "D0AE66", "6E5224", "F2D47C"], False),
    "tasting_cup": lambda n: Tex(n, ["A6823E", "C09C52", "D8B86C", "F0D890"]).blotch([2, 4, 4, 2], 5, 5, 0.3),
    "marsh_nest": lambda n: cracks(n, ["4A3E22", "5C4E2A", "6E5E34", "A86A24", "F0A83C"], 0.3, 5),
    "marsh_nest_spent": lambda n: cracks(n, ["4A4232", "585040", "665E4C", "3A3428", "2C2820"], 0.3, 5),
    "boss_chest": lambda n: Tex(n, ["8A6A30", "A6823E", "E8E2CE", "F4F0E2", "5E4720", "9CC656"]).blotch([1, 1], 5, 5, 0.5).draw(
        lambda x, y, c: 5 if 6 < x < 9 and 5 < y < 9 else 4 if y == 6 or x in (0, 15) or y in (0, 15) else 2 + c if x in (3, 12) else c),
    "boss_chest_top": lambda n: Tex(n, ["8A6A30", "A6823E", "E8E2CE", "F4F0E2", "5E4720"]).blotch([1, 1], 5, 5, 0.5).draw(
        lambda x, y, c: 4 if x in (0, 15) or y in (0, 15) else 2 + c if x in (3, 12) else c),
    "bar_back": lambda n: Tex(n, ["2A2418C0", "4A3E24E0"]).draw(lambda x, y, c: 1 if y in (0, 15) else 0),
    "bar_fill": lambda n: Tex(n, ["8AB23A", "9CC656", "B4DA74"]).draw(lambda x, y, c: 2 if y < 4 else 0 if y > 11 else 1),
    "vitriol_drop": lambda n: puff(n, ["6E9A2AE0", "9CC656F0", "D4F09CFF"], 5.5),
    "vitriol_vial": lambda n: art(["6E7C80", "A9BCC0", "DCE9EA", "6E9A2A", "9CC656", "D4F09C", "AC6A3C"],
                                  "................", "......6666......", "......0660......", ".......11.......",
                                  "......1..1......", ".....1....1.....", "....1..45..1....", "...1.345543.1...",
                                  "..1.34555443.1..", "..1.34455443.1..", "..12344544321...", "...1.334433.1...",
                                  "....11333311....", "...66.1111.66...", "....66666666....", "................"),
    # Cimetière des Titans
    "bone_lichen": lambda n: blades(n, ["6F8A9A", "8FA8B4", "B4C8D0"], 9, 2, 5, 0.5),
    "grave_grass": lambda n: blades(n, ["3E5058", "52666E", "6C828A"], 10, 4, 9),
    "ossicle_flower": lambda n: art(["52666E", "D8CDB2", "EFE8D4", "7FC4FF"], *["................"] * 4, "....11..........", "...1221..11.....",
                                    "...2332.1221....", "...1221.2332....", "....11..1221....", "....0....11.....", "....0....0......",
                                    ".....0...0......", ".....0..0.......", "......0.0.......", "......00........", "......0........."),
    "bone_polished": lambda n: polished(n, ["A89C80", "C9BE9F", "D3C9AC", "DDD4BA", "EEE8D6"]),
    "bone_brick": lambda n: brick(n, ["A4987C", "C6BB9C", "D2C8AB", "DED5BC", "EAE3CF"]),
    "slate_brick": lambda n: brick(n, ["181E26", "2A3440", "34404E", "3E4C5C", "4C5C6E"]),
    "marrow_lamp": lambda n: lamp(n, ["B5A888", "D2C8AB", "6FB4F0", "9CD0FC", "D4EEFF"]),
    "singing_bone": lambda n: strands(n, ["B4C0C4", "C8D2D2", "DAE2DE", "ECF2EC"]),
    "bone_seal": lambda n: seal(n, ["A4987C", "C6BB9C", "D2C8AB", "DED5BC", "EAE3CF", "5A7C98"]),
    "burial_mound": lambda n: soil(n, ["8E8264", "A69A7A", "B8AC8C", "CABF9F"]).dots(0, 8),
    "bone_nest": lambda n: cracks(n, ["8E8264", "A69A7A", "C2B798", "3F6E9A", "7FC4FF"], 0.3, 5),
    "bone_nest_spent": lambda n: cracks(n, ["8E8264", "A69A7A", "C2B798", "5C5442", "443E30"], 0.3, 5),
    "cosy_fire": lambda n: fire(n, ["C8521C", "F08A2C", "FCC04C", "FFF0B0"]),
    "cosy_fire_item": lambda n: fire(n, ["C8521C", "F08A2C", "FCC04C", "FFF0B0"], True),
    "bone_rug": lambda n: Tex(n, ["47564F", "607268", "D8CDB2", "7E9286"]).blotch([1, 1], 8, 8, 0.7).draw(
        lambda x, y, c: 2 if x in (1, 14) or y in (1, 14) else 3 if (x + y) % 5 == 0 else None),
    "knuckle_face_0": lambda n: Tex(n, ["DED5BC", "EAE3CF", "5AA4E8", "7FC4FF", "C0E2FF"]).blotch([1, 1], 5, 5, 0.4).draw(
        lambda x, y, c: (4 if math.hypot(x - 7.5, y - 7.5) < 2.5 else 3 if math.hypot(x - 7.5, y - 7.5) < 4.2 else 2) if math.hypot(x - 7.5, y - 7.5) < 5.6 else None),
    "knuckle_face_1": lambda n: Tex(n, ["DED5BC", "EAE3CF", "6F6A62"]).blotch([1, 1], 5, 5, 0.4).draw(
        lambda x, y, c: 2 if 4 < x < 11 and y in (5, 6, 9, 10) else None),
    "knuckle_face_2": lambda n: Tex(n, ["DED5BC", "EAE3CF", "2F3440"]).blotch([1, 1], 5, 5, 0.4).draw(
        lambda x, y, c: 2 if abs(math.hypot(x - 7.5, y - 7.5) - 4) < 0.9 else None),
    "skull_shell": lambda n: art(["A4987C", "C6BB9C", "DED5BC", "F0E9D6", "2F3440"], "................", "....111111......", "...12222221.....",
                                 "..1233333321....", "..12333333321...", ".123333333321...", ".123333333321...", ".124433344321...", ".124433344321...",
                                 "..12333333321...", "..1233443321....", "...12222221.....", "...1.1.1.1......", "................", "................", "................"),
    "mandible": lambda n: art(["2F3440", "465060", "667280", "D2C8AB", "F0E9D6"], "................", "...00......00...", "..0110....0110..",
                              "..0121....1210..", "..0122....2210..", "..0122....2210..", "...0123..3210...", "...0123..3210...", "....013..310....",
                              "....0134431.....", ".....034430.....", "......0440......", "......0330......", ".......00.......", "................", "................"),
    "ringing_vertebra": lambda n: art(["A4987C", "C6BB9C", "DED5BC", "F0E9D6", "7FC4FF", "C0E2FF"], "................", ".......11.......", ".......22.......",
                                      "......1221......", ".11...1331...11.", ".1222233332222..", "..122334433221..", "...1234554321...", "...1234554321...",
                                      "....12344321....", ".....133331.....", "......1221......", ".......11.......", "................", "................", "................"),
    "bone_meal": lambda n: art(["A4987C", "C6BB9C", "DED5BC", "F0E9D6"], *["................"] * 6, ".......3........", "......323.......", ".....32233......",
                               "....3223223.....", "...322322233....", "..12232232231...", ".1122322322211..", ".0111211211110..", "..00000000000...", "................"),
    "bone_pick": lambda n: art(["7E7664", "C6BB9C", "DED5BC", "F0E9D6", "465060", "6A5C44"], "................", "....123321......", "...12333332.....",
                               "..122....1332...", ".........5.332..", "........55..32..", ".......55....3..", "......55.....2..", ".....55......1..",
                               "....55..........", "...55...........", "..55............", ".55.............", ".5..............", "................", "................"),
    "bone_shovel": lambda n: art(["7E7664", "C6BB9C", "DED5BC", "F0E9D6"], "................", "...........122..", "..........12332.", ".........123332.",
                                 "..........1332..", "..........11....", ".........00.....", "........00......", ".......00.......", "......00........",
                                 ".....00.........", "....00..........", "...00...........", "..00............", "..0.............", "................"),
    "helmet_skull": lambda n: art(["A4987C", "C6BB9C", "DED5BC", "F0E9D6", "2F3440"], "................", "................", "....122221......", "...12333321.....",
                                  "..1233333321....", "..1233333321....", ".123333333321...", ".124433344321...", ".124433344321...", ".122222222221...",
                                  ".12........21...", ".1..........1...", "................", "................", "................", "................"),
    "blue_glass": lambda n: Tex(n, ["5AA4E868", "7FC4FF70", "B4DCFA98"]).blotch([4, 4], 4, 4, 0.3).draw(
        lambda x, y, c: 2 if x in (0, 15) or y in (0, 15) or (x + y == 9 and 2 < x < 7) else None),
    "bell_bone": lambda n: Tex(n, ["8FA8B4", "A4BAC4", "B8CCD4", "D0E0E4"]).blotch([2, 4, 4, 1.5], 5, 5, 0.25),
    "clapper_socket": lambda n: vent(n, ["C9BE9F", "D3C9AC", "DDD4BA", "EEE8D6", "7E7664", "2F3440"], False),
    "clapper_socket_full": lambda n: vent(n, ["C9BE9F", "D3C9AC", "DDD4BA", "EEE8D6", "5AA4E8", "C0E2FF"], True),
    "bone_clapper": lambda n: strands(n, ["9CB4C0", "B4C8D2", "CCDCE2", "E8F2F4"]),
    "unfinished_fist": lambda n: art(["A4987C", "C6BB9C", "DED5BC", "F0E9D6", "5AA4E8"], "................", "................", "...1221221221...",
                                     "..123323323321..", "..123323323321..", "..122322322321..", "..111211211211..", "..133333333331..", "..122222222221..",
                                     "...1222222221...", "....11111111....", ".....042240.....", ".....024420.....", ".....022220.....", "......0000......", "................"),
    "open_hand": lambda n: art(["A4987C", "C6BB9C", "DED5BC", "F0E9D6", "7FC4FF"], "................", "......1..1......", "...1..2..2..1...", "...2..2..2..2...",
                               "...2..3..3..2...", "...3..3..3..3...", ".1.3..3..3..3...", ".2.33333333333..", ".32.3334433333..", "..333344443332..",
                               "...33344443332..", "....333443332...", ".....2222221....", "......12221.....", "......01110.....", "................"),
    # Désert d'obsidienne : le palais
    "mirror_obsidian": lambda n: Tex(n, ["120E1C", "1A1428", "221A34", "2E2446", "4A3A70"]).blotch([4, 5, 3], 4, 4, 0.15).draw(
        lambda x, y, c: 4 if (x + y) % 16 in (5, 6) and 2 < x < 12 else 3 if x == 0 or y == 0 else 0 if x == 15 or y == 15 else None),
    "pure_obsidian": lambda n: Tex(n, ["08060E", "0E0A18", "161024", "241A3C", "5E4A92"]).shards(12, [0, 1, 2, 1, 0, 3]).dots(4, 4),
    "quartz_rib": lambda n: strands(n, ["8C78CC", "A494E0", "C0B2F2", "E4DCFF"]),
    "ember_rib": lambda n: strands(n, ["D8621C", "F0842C", "FFAE48", "FFE0A0"]),
    "cold_flame": lambda n: strands(n, ["2E6AD0", "4A90F0", "80BCFF", "D0EAFF"]),
    "spire_tip": lambda n: Tex(n, ["C0B2F2", "D8CEFF", "F0EAFF", "FFFFFF"]).blotch([2, 4, 4, 2], 5, 5, 0.3),
    "fulgurite": lambda n: beds(n, ["2A2036", "382C48", "483A5C", "6A5888"], 5),
    "ember_crack": lambda n: cracks(n, ["120E1C", "1A1428", "221A34", "F0742C", "FFC060"], 0.34, 4),
    "night_glass": lambda n: Tex(n, ["1C143078", "241A3C80", "5A46906C"]).blotch([5, 4], 4, 4, 0.2).draw(
        lambda x, y, c: 2 if x == 0 or y == 0 else None),
    "violet_glass": lambda n: Tex(n, ["7A5CC87A", "8C70D884", "B8A4F4A0"]).blotch([4, 4], 4, 4, 0.3).draw(
        lambda x, y, c: 2 if x in (0, 15) or y in (0, 15) else None),
    "ember_glass": lambda n: Tex(n, ["F07A2CC0", "FF9A40CC", "FFC878E0", "5A2A20F0"]).blotch([4, 5, 2], 4, 4, 0.3).draw(
        lambda x, y, c: 3 if x in (0, 15) or y in (0, 15) else None),
    "dark_window": lambda n: Tex(n, ["1A1428D0", "241A38D0", "4A3A70E0"]).blotch([4, 4], 4, 4, 0.3).draw(
        lambda x, y, c: 2 if x in (0, 15) or y in (0, 15) else None),
    "glass_chain": lambda n: art(["6A5888", "A494E0", "E4DCFF"], *([".......00.......", "......1221......", "......1..2......",
                                 "......1..2......", "......1..2......", "......0110......", ".......22.......", ".......12......."] * 2)),
    "rosette": lambda n: Tex(n, ["3A2C6490", "8C78CCB0", "E4DCFFD8", "FFAE48D0"]).draw(
        lambda x, y, c: 3 if math.hypot(x - 7.5, y - 7.5) < 2 else 2 if abs(math.hypot(x - 7.5, y - 7.5) - 6.5) < 0.8 or abs(abs(x - 7.5) - abs(y - 7.5)) < 0.6
        else 1 if min(abs(x - 7.5), abs(y - 7.5)) < 1 else 0),
    "furnace_door": lambda n: seal(n, ["120E1C", "1A1428", "221A34", "2E2446", "4A3A70", "F0742C"]),
    "turning_mirror": lambda n: Tex(n, ["B8CCE8", "D0E0F4", "E8F2FC", "FFFFFF"]).blotch([3, 5, 4], 3, 3, 0.1).draw(
        lambda x, y, c: 3 if (x + y) % 16 in (3, 4, 9) else None),
    # Désert : flore, objets, phare, caravane
    "glass_rose": lambda n: art(["5A46906C", "7A5CC8D0", "A494E0E0", "D8CEFFF0", "FFAE48FF"],
                                "................", "................", "......3..3......", ".....3223223....", "....322112223...",
                                "....321441123...", "....321441123...", ".....3211123....", "......33333.....", "........1.......",
                                "...2....1.......", "...12...1..2....", "....12..1.12....", ".....12.112.....", "......1111......",
                                "........1......."),
    "ash_bush": lambda n: Tex(n, [None, "4A464E", "625F66", "7E7A84", "9A969E"]).draw(
        lambda x, y, c: 0 if math.hypot(x - 7.5, (y - 8.5) * 1.05) > 7.2 else
        (1 + (x * 7 + y * 13 + x * y) % 4) if (x + 2 * y) % 5 in (0, 2) or (3 * x - y) % 7 in (0, 1) or abs(math.hypot(x - 7.5, y - 8.5) - 5.8) < 0.7 else 0),
    "glass_thorn": lambda n: art(["3A2C64", "6A5888", "A494E0", "E4DCFF"], "................", "..........3.....", "..........3.....",
                                 ".........32.....", "...3.....32.....", "...3.....321....", "...32....321....", "...32...3221....",
                                 "..322...3221..3.", "..321...3221..3.", "..321..32210.32.", "..3210.32210.32.", ".32210.32210321.",
                                 ".32210322110321.", ".32110322110321.", "3221103221103210"),
    "glass_sting": lambda n: art(["7A5CC8", "A494E0", "D8CEFF", "FFFFFF", "FFAE48"], "................", ".............4..", "............43..",
                                 "...........332..", "..........332...", ".........3321...", "........3321....", "......33221.....",
                                 ".....33221......", "....3221........", "...3221.........", "...321..........", "..3221..........",
                                 "..3221..........", "...11...........", "................"),
    "live_ash": lambda n: art(["3A363E", "625F66", "88858B", "D8621C", "FFAE48", "FFE0A0"], "................", "................",
                              "................", ".......1........", "......121.......", ".....12321......", "....1234321.....",
                              "....1345431.....", "...123454321....", "..12234543221...", "..11233432211...", ".0112223222110..",
                              ".00111222111100.", "..000111110000..", "....000000......", "................"),
    "glass_blade": lambda n: art(["241A3C", "3E2E62", "6A5888", "B8A4F4", "6E4A2A", "FFAE48"], ".............33.", "............323.",
                                 "...........3213.", "..........3213..", ".........3213...", "........3213....", ".......3213.....",
                                 "......3213......", ".....3213.......", ".5..3213........", ".55.213.........", "..5512..........",
                                 "...455..........", "..44.55.........", ".44.............", "................"),
    "ash_cloak": lambda n: art(["2C2832", "413C48", "58535E", "716C78", "FFAE48"], "................", ".....11111......", "....1222221.....",
                               "....1200021.....", "...122444221....", "..12222222221...", "..12233223221...", ".1223322332221..",
                               ".1223322332221..", ".1223322332221..", ".1223322332221..", ".1233223322321..", ".1.23.2332.21.1.",
                               "...1..1.32..1...", "........1.......", "................"),
    "glassmaker_cane": lambda n: art(["4A3A5C", "8C78CC", "C0B2F2", "D8621C", "FFAE48", "FFE8B8"], "...........444..", "..........45554.",
                                     "..........45554.", "..........34543.", ".........2.333..", "........21......", ".......21.......",
                                     "......21........", ".....21.........", "....21..........", "...21...........", "..21............",
                                     ".20.............", "00..............", "................", "................"),
    "beacon_cold": lambda n: Tex(n, ["28203A", "362C4E", "4A3E68", "6A5888"]).blotch([3, 4, 3], 4, 4, 0.2).draw(
        lambda x, y, c: 3 if x in (0, 15) or y in (0, 15) or abs(x - 7.5) + abs(y - 7.5) < 2.5 else None),
    "beacon_lit": lambda n: glowing(n, ["D8621C", "F0842C", "FF9A40", "FFB85C", "FFD890", "FFF6DC"], 0.75, 4),
    "glass_beast": lambda n: strands(n, ["6A5AA0", "8474BC", "A494DA", "CCBEF4"]),
    "vitrified_plank": lambda n: planks(n, ["2A2036", "44365C", "54456E", "685886", "8270A4"]),
    # Terres mécaniques : l'Horloge Zéro
    "brass_plate": lambda n: plate(n, ["7A5420", "B8863A", "C89B4B", "EBCB82", "9A7236", "8A8A56", "7A9A7C"], 0.12),
    "brass_trim": lambda n: Tex(n, ["A87430", "C8953E", "E0B25A", "F6DA96"]).blotch([2, 4, 4, 1.5], 4, 4, 0.25),
    "iron_frame": lambda n: plate(n, ["141210", "27231F", "302B27", "544C44", "40281C", "523422", "66402A"], 0.2),
    "copper_scales": lambda n: scales(n, ["28564A", "3C7464", "488472", "569482", "7CBCA8"]),
    "opal_glass": lambda n: Tex(n, ["FFD07CD8", "FFE0A0E0", "FFF2CCEC", "C8953EF0"]).blotch([3, 5, 3], 4, 4, 0.2).draw(
        lambda x, y, c: 3 if x == 0 or y == 0 else None),
    "opal_dead": lambda n: Tex(n, ["3E362AC8", "4C4234C8", "5E5240D0", "2A241CE0"]).blotch([3, 5, 3], 4, 4, 0.2).draw(
        lambda x, y, c: 3 if x == 0 or y == 0 or x - y in (3, 4) and x > 5 else None),
    "night_enamel": lambda n: Tex(n, ["0C142C", "101A38", "162246"]).blotch([4, 5, 2], 4, 4, 0.2),
    "star_dim": lambda n: starry(n, ["0C142C", "101A38", "162246", "1C2A54", "3A4C80", "6478AC"], False),
    "star_lit": lambda n: starry(n, ["0C142C", "101A38", "162246", "3A5490", "A8C8FF", "FFFFFF"], True),
    "tube_glass": lambda n: Tex(n, ["9CDCC818", "B8ECDC24", "E4FFF650"]).blotch([4, 4], 4, 4, 0.3).draw(
        lambda x, y, c: 2 if x in (0, 15) or y in (0, 15) or (x + y == 10 and 2 < x < 8) else None),
    "clock_floor": lambda n: polished(n, ["141210", "221E1C", "2A2522", "332D29", "463E38"]),
    "hour_plate": lambda n: polished(n, ["8A5E24", "C08E3C", "D2A24E", "E4B862", "F8DE9C"]),
    "blue_plate": lambda n: polished(n, ["143A6E", "1E56A0", "2666B8", "3278CC", "6CACF0"]),
    "red_plate": lambda n: polished(n, ["6E1E16", "9A2E22", "B03A2C", "C64A38", "EE8A72"]),
    "iris_leaf": lambda n: Tex(n, ["5E4018", "8A6428", "A87C36", "C89B4B", "EBCB82"]).blotch([1, 1], 4, 4, 0.3).draw(
        lambda x, y, c: 0 if (x + y) % 8 == 0 else 4 if (x + y) % 8 == 1 else 2 + c),
    "service_door": lambda n: panel(n, ["2A2622", "342F2A", "3E3832", "E0B25A", "171412", "A87430"], lambda x, y:
                                    (3 if (x + y) // 3 % 2 else 4) if y < 5 or y > 10 else 5 if x in (3, 12) else 4 if x == 8 else None),
    "molten_brass": lambda n: glowing(n, ["E0701C", "F08A2C", "FFAE3C", "FFCC68", "FFE8A4", "FFFBE0"], 0.75, 4),
    "sun_core": lambda n: glowing(n, ["6E4420", "8A5628", "B87430", "D8923C", "F2B244", "FFD67C"], 0.6, 4),
    "sun_noon": lambda n: glowing(n, ["FFB43C", "FFC658", "FFD67C", "FFE6A6", "FFF4D0", "FFFFFF"], 0.75, 4),
    "furnace_eye": lambda n: vent(n, ["1C1917", "2A2622", "38322D", "6E4A2C", "E0701C", "FFC860"], True),
    "card_drawer": lambda n: Tex(n, ["1E3A32", "35584C", "406858", "4C7A68", "E0B25A", "F0E2B8"]).blotch([2, 5, 3], 5, 5, 0.3).draw(
        lambda x, y, c: 0 if x % 8 == 7 or y % 8 == 7 else 5 if y % 8 == 2 and 1 < x % 8 < 5 else 4 if y % 8 == 4 and x % 8 == 3 else 1 + min(c, 2)),
    "locker": lambda n: Tex(n, ["1E3A32", "35584C", "406858", "4C7A68", "E0B25A"]).blotch([2, 5, 3], 5, 5, 0.3).draw(
        lambda x, y, c: 0 if x in (0, 15) or y in (3, 5, 7) and 4 < x < 11 else 4 if x == 12 and y in (9, 10) else 1 + min(c, 2)),
    "punch_clock": lambda n: panel(n, ["8A6428", "A87C36", "B88A40", "F6EBCB", "2A2320", "D8923C"], lambda x, y:
                                   4 if (x in (7, 8) and 3 < y < 8 or y == 7 and 7 <= x < 11) else 3 if math.hypot(x - 7.5, y - 7) < 5 else
                                   4 if y == 14 and 3 < x < 12 else 5 if math.hypot(x - 7.5, y - 7) < 6 else None),
    "mainspring": lambda n: panel(n, ["2A2622", "342F2A", "3E3832", "8A6428", "544C44"], lambda x, y: 3 if spiral(x, y) else 4 if x in (0, 15) or y in (0, 15) else None),
    "mainspring_wound": lambda n: panel(n, ["2A2622", "342F2A", "3E3832", "FFC24A", "A87430", "FFF0B8"], lambda x, y:
                                        5 if math.hypot(x - 7.5, y - 7.5) < 1.6 else 3 if spiral(x, y, 3.4) else 4 if x in (0, 15) or y in (0, 15) else None),
    "gauge": lambda n: panel(n, ["8A6428", "A87C36", "B88A40", "F6EBCB", "2A2320", "C64A38"], lambda x, y:
                             5 if x - 7 == 8 - y and 7 <= x < 11 else 4 if math.hypot(x - 7.5, y - 7.5) < 4.6 and y > 8 and x in (4, 11) else
                             3 if math.hypot(x - 7.5, y - 7.5) < 5 else None),
    "punch_cards": lambda n: Tex(n, ["C8B88C", "DCCEA4", "ECE0BC", "8A7850"]).blotch([2, 5, 3], 6, 6, 0.4).draw(lambda x, y, c: 3 if y % 3 == 2 else None),
    "desk_leather": lambda n: Tex(n, ["3A1E16", "4A281E", "5A3226", "6E4232"]).blotch([2, 5, 4, 1], 5, 5, 0.3),
    "old_wood": lambda n: planks(n, ["2E1E14", "4A3220", "583C28", "664832", "7A583E"]),
    "catwalk": lambda n: Tex(n, [None, "5C5650", "8A8278"]).draw(lambda x, y, c: 2 if x in (0, 15) or y in (0, 15) else 1 if x % 4 == 0 or y % 4 == 0 else 0),
    "brass_ladder": lambda n: Tex(n, [None, "8A6428", "C89B4B", "EBCB82"]).draw(
        lambda x, y, c: 2 if x in (2, 13) else 1 if x in (3, 14) else 3 if y % 5 == 1 and 2 < x < 13 else 1 if y % 5 == 2 and 2 < x < 13 else 0),
    # Terres mécaniques : flore, petits lieux, fête foraine
    "steam_grille": lambda n: vent(n, ["2A2724", "443E38", "564E47", "7C766C", "1A1816", "0E0C0B"], False),
    "alloy_vein": lambda n: Tex(n, ["2A2624", "332F2B", "3C3733", "B8863A", "E0B25A", "FFE8AC"]).blotch([3, 4, 3], 4, 4, 0.3).patches([3, 4, 5], 0.3, 4, 0.5),
    "spring_steel": lambda n: strands(n, ["5C6468", "747E82", "8E999C", "B8C4C4"]),
    "copper_mushroom": lambda n: art(["6E4A2C", "A8683A", "C8864C", "E8B47C", "6CAA96"], *["................"] * 4, "......1221......", "....12333321....",
                                     "...1233433321...", "..122334332221..", "..404.0110.404..", "......0110......", "......0110..12..", "..12..0110.1332.",
                                     ".1332.0110..00..", "..00..0110..00..", "..00..0110..00..", "..00..0000..00.."),
    "oil_moss": lambda n: blades(n, ["2E2A44", "44407A", "5E8A9A", "A070B0"], 11, 2, 6, 0.4),
    "cable_vine": lambda n: Tex(n, [None, "1E1A18", "38322D", "8A5628", "C8864C"]).draw(
        lambda x, y, c: 2 if x == 4 + round(1.5 * math.sin(y * 0.39)) else 1 if x == 5 + round(1.5 * math.sin(y * 0.39)) else
        4 if x == 10 - round(1.5 * math.sin(y * 0.39 + 1)) else 3 if x == 11 - round(1.5 * math.sin(y * 0.39 + 1)) else 0),
    "cable_bulb": lambda n: art(["1E1A18", "38322D", "8A5628", "C8864C", "FFC24A", "FFF0B8"], "....10....32....", "....10....32....", "....10....32....", ".....10..32.....",
                                ".....10..32.....", "......1032......", "......1132......", "......2332......", "......2222......", ".....444444.....",
                                "....44555544....", "....45555554....", "....45555554....", "....44555544....", ".....444444.....", "................"),
    "iron_flower": lambda n: art(["3A3530", "5C6468", "8E999C", "D0DADA", "C8864C"], *["................"] * 3, "......2..2......", ".....2332332....", "....233244332...",
                                 "....23244423....", "....332444233...", "....2332332.....", ".....2..2.......", ".......1........", "...22..1..22....", "....21.1.12.....",
                                 ".....1111.......", ".......1........", ".......1........"),
    "last_flower": lambda n: art(["2E6A2A", "4A9A3A", "7CC85A", "FFFFFF", "F4DCE8", "FFC83C"], *["................"] * 2, "......33.33.....", ".....33433433...", "....334455433...",
                                 "...3344555443...", "....334555433...", "....334444433...", ".....33.3.33....", "........1.......", "...22...1.......", "...122..1..22...",
                                 "....112.1.221...", "......1111......", "........1.......", "........1......."),
    "flower_pot": lambda n: Tex(n, ["7E3A24", "96482E", "AC5A3A", "C47250"]).blotch([2, 5, 4, 1], 5, 5, 0.3),
    "garden_soil": lambda n: soil(n, ["2A1E14", "36281A", "423222", "54422E"]),
    "fair_canvas_red": lambda n: canvas(n, ["8E2A20", "A03428", "A03428", "8E2A20"]),
    "fair_canvas_cream": lambda n: Tex(n, ["C8B88C", "D8CAA2", "E6DAB8"]).blotch([2, 5, 3], 6, 6, 0.4),
    "bulb_off": lambda n: Tex(n, ["3A3028", "4A3E32", "5E5040", "8A6428"]).blotch([3, 4, 2], 4, 4, 0.2).draw(lambda x, y, c: 3 if x in (0, 15) or y in (0, 15) else None),
    "bulb_on": lambda n: Tex(n, ["FFC24A", "FFD880", "FFF2C8", "C8953E"]).blotch([3, 4, 4], 4, 4, 0.2).draw(lambda x, y, c: 3 if x in (0, 15) or y in (0, 15) else None),
    "fair_mirror": lambda n: Tex(n, ["A8C4C8", "C4DCDC", "E0F0EE", "C89B4B"]).blotch([3, 5, 3], 3, 3, 0.1).draw(lambda x, y, c: 3 if x in (0, 15) or y in (0, 15) else None),
    # Terres mécaniques : objets
    "ancient_alloy": lambda n: art(["7A5420", "A87C36", "C89B4B", "EBCB82", "7CBCA8"], *["................"] * 5, "......3333333...", ".....32222221...", "....322222211...",
                                   "...3333333211...", "...2222222111...", "...2242222110...", "...222224210....", "...11111110.....", *["................"] * 3),
    "ancient_component": lambda n: art(["5E4018", "8A6428", "C89B4B", "EBCB82", "FFC24A"], "................", "......22........", "...2..22..2.....", "..222332222.....",
                                       "...23333321.....", "...2311332......", ".22331.4332220..", ".22331441332211.", "...2331132......", "...23333321.0...", "..222332221000..",
                                       "...2..22.0..1.0.", "......22..0100..", ".........01.10..", "..........010...", "................"),
    "iron_filings": lambda n: art(["2E2A28", "4E4844", "76706A", "A8A29A"], *["................"] * 7, "........2.......", "......1.32......", ".....2310.2.....", "....1203213.....",
                                  "...210231201....", "..12031201321...", ".0110201102110..", "................", "................"),
    "rivets": lambda n: art(["4E4844", "76706A", "A8A29A", "D8D4CC"], "................", "................", "...1221.........", "..123321........", "..012210..1221..", "....11...123321.",
                            "....11...012210.", "....11.....11...", "....00.....11...", ".....1221..11...", "....123321.00...", "....012210......", "......11........", "......11........",
                            "......00........", "................"),
    "magnet_core": lambda n: art(["3A3530", "B03A2C", "E06A54", "D8D4CC", "FFFFFF", "6CACF0"], "................", "....5......5....", "...3433..3343...", "...3333..3333...", "...1121..1121...",
                                 "...1121..1121...", "...1121..1121...", "...1121..1121...", "...1122..1121...", "...01122221110..", "....011222110...", ".....0111110....",
                                 "......00000.....", *["................"] * 3),
    "spring_shears": lambda n: art(["3A3530", "76706A", "A8B4B4", "E4F0EE", "A87C36", "EBCB82"], "................", "..3..........3..", "..32........23..", "...32......23...",
                                   "...321....123...", "....321..123....", "....0321123.....", ".....03323......", "......4554......", ".....45..54.....", "....45....54....",
                                   "....54....45....", "....45....54....", "....454..454....", ".....4555454....", "................"),
    "foreman_whistle": lambda n: art(["7A5420", "A87C36", "C89B4B", "EBCB82", "2A2320", "C64A38"], *["................"] * 3, "..5.............", ".5.5............", ".5..5.3333333...",
                                     "..5..322222221..", "...53224422222..", "....3224422211..", "....322222211...", "....32222211....", "....1222211.....", ".....11110......",
                                     *["................"] * 3),
    "sunday_watch": lambda n: art(["7A5420", "A87C36", "C89B4B", "EBCB82", "F6EBCB", "2A2320"], ".......33.......", "......3..3......", "......2222......", ".......22.......",
                                  ".....333333.....", "....34454442....", "...3444544442...", "...3444544442...", "...3444555442...", "...3444444442...", "...3444444441...",
                                  "....24444421....", ".....222211.....", *["................"] * 3),
    "card_zero": lambda n: art(["A8946A", "DCCEA4", "F0E6C8", "2A2320", "C64A38"], "................", "................", ".1111111111111..", ".122222222222220", ".123332222222220", ".123232333233320",
                               ".123232232232320", ".123332222222220", ".122222222222220", ".12232232223222.", ".122222322322220", ".124442222222220", ".122222222222220", "..0000000000000.",
                               *["................"] * 2),
    "stop_order": lambda n: art(["A8946A", "DCCEA4", "F6EED6", "4A3E30", "C64A38"], "...11111111.....", "...122222211....", "...1233332211...", "...1222222221...", "...1233333321...",
                                "...1222222221...", "...1233333221...", "...1222222221...", "...1233332221...", "...1222222221...", "...1222244221...", "...1222444421...", "...1332444421...",
                                "...1222244221...", "...1111111111...", "................"),
    "fair_token": lambda n: art(["7A5420", "A87C36", "C89B4B", "EBCB82", "FFF6DC"], *["................"] * 2, ".....333333.....", "....32222221....", "...3224222221...", "..322244222221..",
                                "..322244444221..", "..322244444221..", "..322242224221..", "..322242224221..", "...3222222221...", "....32222221....", ".....111111.....",
                                *["................"] * 3),
    "foreman_cap": lambda n: art(["141C34", "1E2A4C", "2C3C68", "C89B4B", "EBCB82"], *["................"] * 4, "....11222211....", "...1222222221...", "..122224422221..", "..122243342221..",
                                 "..112224422211..", "..333333333333..", "..000000000000..", "...0000000000...", "....00000000....", *["................"] * 3),
    "copper_petal": lambda n: art(["A8683A", "E8B47C"], *["................"] * 6, ".......00.......", "......0110......", "......0110......", ".......00.......", *["................"] * 6),
    # Particules et voile du gaz
    "ash": lambda n: puff(n, ["8A868E90", "B0ACB4C8", "D4D0D8E0"], 4.4),
    "shard": lambda n: art(["8C78CC", "C0B2F2", "F0EAFF"], *(["................"] * 4 + ["........2.......", ".......221......", "......2211......",
                                                              ".....22110......", ".....2110.......", "......110.......", ".......0........"]
                                                             + ["................"] * 5)),
    "glob": lambda n: puff(n, ["D8621CC0", "FF9A40F0", "FFD078FF", "FFF6DCFF"], 6),
    "steam": lambda n: puff(n, ["FFFFFF50", "FFFFFF88", "FFFFFFB0"]),
    "smoke": lambda n: puff(n, ["B8AE7C50", "C8BE8C80", "D6CEA0A0"], 7.4),
    "fire_puff": lambda n: puff(n, ["E0702890", "F09A30D0", "FCC850F0", "FFF0B0FF"]),
    "bubble": lambda n: puff(n, ["B0942CB0", "D8BC46E0", "FFF4C0FF"], 4),
    "spark": lambda n: puff(n, ["F09A30FF", "FFF0B0FF"], 2.6),
    "gas_overlay": lambda n: Tex(n, ["B4A82C58", "BCB03470", "A89C2888"]).blotch([3, 4, 3], 3, 3, 0.1),
    # Objets
    "sulfur_crystal": lambda n: art(["B8921A", "D4AE26", "E8C63C", "F8E078", "FFF2B4"],
                                    "................", "................", ".......33.......", "......3432......",
                                    "......3421......", ".....34321......", ".....34321.33...", "..33.343213421..",
                                    ".342.343213421..", ".343.34321342110", ".3432343213421..", ".0321333213421..",
                                    "..032133213210..", "...0221122110...", ".....000000.....", "................"),
    "antiacid_mucus": lambda n: art(["5E7F6E", "7FA590", "9CC4AC", "BFE0CB", "E6F6EA"],
                                    "................", "................", "................", "......2222......",
                                    "....22333322....", "...2333333332...", "..233443333332..", "..234443333332..",
                                    ".2333443333333..", ".2333333333332..", ".1233333333321..", "..12233333221.1.",
                                    "..112222222110..", "....11.111..1...", "....1...1.......", "................"),
    "steam_bladder": lambda n: art(["7A5030", "9A6A40", "B88450", "D4A46C", "ECCB98"],
                                   "................", ".......00.......", ".......01.......", "......0110......",
                                   ".......12.......", ".....112211.....", "....12333321....", "...1234433321...",
                                   "...1344333321...", "..123443333321..", "..123333333221..", "..122333332221..",
                                   "...1222222211...", "....11222110....", "......0000......", "................"),
    "gas_vial": lambda n: art(["6E7C80", "A9BCC0", "DCE9EA", "A89C28", "CABE3C", "E8DE78"],
                              "................", "......0000......", "......0110......", ".......11.......",
                              "......1..1......", "......1..1......", ".....1....1.....", "....1..34..1....",
                              "....1.3454.1....", "...1.344543.1...", "...1.3444431.1..", "...12344544321..",
                              "...1.33443331...", "....11333311....", "......1111......", "................"),
    "smoke_charge": lambda n: art(["4A443A", "645C4E", "7E7462", "C2A438", "E8D26A", "F09A30"],
                                  "................", "...........5....", "..........4.....", ".........1......",
                                  "........1.......", "......0110......", ".....122221.....", "....12222221....",
                                  "...1333333331...", "...1222222221...", "...1222222211...", "...1333333331...",
                                  "....11222110....", ".....011110.....", "......0000......", "................"),
    "boots_waxed": lambda n: art(["4E3A24", "6C5232", "8A6C44", "9CC4AC", "D6EEDC"],
                                 "................", "................", "..1221....1221..", "..1221....1221..",
                                 "..1221....1221..", "..1221....1221..", "..1222....2221..", "..1222....2221..",
                                 ".11222....22211.", "112222....222211", "122222....222221", "333333....333333",
                                 "343443....344343", "3.33.3....33.3.3", "..3........3....", "................"),
    "blue_torch": lambda n: torch(n, ["5A4A30", "7A6644", "3A6AD8", "5C9CF4", "BFE4FF", "E8C63C"]),
    "blue_torch_item": lambda n: torch(n, ["5A4A30", "7A6644", "3A6AD8", "5C9CF4", "BFE4FF", "E8C63C"], True),
    # Marais : terrain
    "sulfur_rock": lambda n: stone(n, ["9A7F2E", "AE923A", "BDA246", "CDB45A"]),
    "sulfur_mud": lambda n: soil(n, ["5C4F22", "6A5C2A", "766832", "85763C"]),
    "vermilion_rock": lambda n: beds(n, ["7E3626", "91432F", "A05038", "B06246"]),
    "bile_lantern": lambda n: glowing(n, ["7A5A1E", "8E6A26", "C08426", "E2A83A", "F6CC62", "FFE9A2"]),
    "travertine": lambda n: beds(n, ["C2B086", "D0C098", "DCCEAA", "E8DEC0"]),
    "pumice": lambda n: Tex(n, ["7E7762", "9C947C", "A8A088", "B6AE98"]).blotch([1, 5, 5, 2], 7, 7, 0.4).dots(0, 12),
    "sulfur_crust": lambda n: soil(n, ["C6A82E", "D8BC3E", "E4CC52", "F0DE7A"], (2, 4, 4, 2)),
    "sulfur_geode": lambda n: Tex(n, ["B8921A", "D4AE26", "E8C63C", "F8E078", "FFF2B4"]).shards(16, [1, 2, 1, 3, 2, 0]).dots(4, 5),
    # Titans
    "ossuary_rock": lambda n: stone(n, ["2C2A2D", "383539", "444145", "544F51"]),
    "bone_dust": lambda n: soil(n, ["544D42", "625A4D", "6F6658", "837866"], (1.5, 5, 5, 1.5)),
    "fossil_marl": lambda n: fossil(n, ["4A3C32", "58483C", "655446", "766454", "C9B98E"]),
    "marrow_glow": lambda n: glowing(n, ["383539", "444145", "2F7FD0", "4FA0F0", "8CCBFF", "DDF2FF"], 0.42),
    "petrified_bone": lambda n: strands(n, ["C6B68A", "DCCFA6", "EADFBE", "F8F0D8"]),
    "grave_slate": lambda n: beds(n, ["1C242E", "26303C", "303C4A", "3E4E5E"], 8),
    "funeral_moss": lambda n: leafy(n, ["1C3836", "264844", "305852", "4C7A6E"]),
    # Désert
    "black_sandstone": lambda n: beds(n, ["28242E", "312C38", "3A3442", "464050"]),
    "black_sand": lambda n: soil(n, ["1C1A20", "24212A", "2C2832", "38333F"]),
    "volcanic_glass": lambda n: Tex(n, ["100C18", "181222", "221A30", "3A2C52"]).blotch([3, 5, 3], 4, 4, 0.2).strokes(3, 5, 2, 3),
    "ember_vein": lambda n: cracks(n, ["241A1C", "2E2224", "3A2B2A", "D8621C", "FFAE48"], 0.34),
    "cooling_basalt": lambda n: cracks(n, ["332C2E", "3E3638", "494042", "6A2E22", "8C3C28"], 0.13),
    "grey_ash": lambda n: soil(n, ["625F66", "6E6B72", "79767D", "88858B"], (1, 5, 5, 1.5)),
    "night_quartz": lambda n: Tex(n, ["4A3E80", "5E5098", "7466B2", "9488CE", "BCB2E8"]).shards(16, [1, 2, 1, 3, 2, 0]).dots(4, 5),
    # Mécanique
    "slag_rock": lambda n: stone(n, ["2A2624", "332F2B", "3C3733", "48423D"]),
    "cog_gravel": lambda n: pebbles(n, ["2C2825", "3A3530", "443E38", "4E4740", "5E4230", "74592E"]),
    "rusted_plate": lambda n: plate(n, ["3A261C", "644632", "70503A", "8A6A50", "66381C", "7E4824", "945A2E"], 0.42),
    "amber_lamp": lambda n: lamp(n, ["4A3220", "6E4C2E", "D8902C", "F2B244", "FFD67C"]),
    "verdigris_plate": lambda n: plate(n, ["2E4C42", "7C5E3C", "8E6E48", "8CB4A0", "4A7868", "5C8E7C", "70A48F"], 0.66),
    "pipe_bundle": lambda n: pipes(n, ["3E2E22", "6E5238", "8E6C48", "B48E60", "7E4A2A"]),
    "scrap_block": lambda n: pebbles(n, ["2A2724", "443E38", "564E47", "6A4430", "80583A", "46645A", "7C766C"]),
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


def full(rows):
    """Une image est RVB, ou RVBA dès qu'un pixel est translucide."""
    if any(len(p) == 4 for row in rows for p in row):
        return [[p if len(p) == 4 else p + (255,) for p in row] for row in rows]
    return rows


def png(path, rows):
    rows = full(rows)
    kind_of = 6 if len(rows[0][0]) == 4 else 2
    raw = b"".join(b"\0" + bytes(v for p in row for v in p) for row in rows)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", len(rows[0]), len(rows), 8, kind_of, 0, 0, 0))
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
        elif not os.path.exists(path) or pixels(path) != b"".join(b"\0" + bytes(v for p in r for v in p) for r in full(rows)):
            print("à refaire : " + os.path.relpath(path, ROOT))
            stale = 1
    if "--sheet" in sys.argv:
        cols, zoom, box = 8, 3, 3 * N * 3
        canvas = [[(20, 20, 20)] * (cols * (box + 8)) for _ in range((len(images) + cols - 1) // cols * (box + 8))]
        for k, img in enumerate(images):
            for y in range(box):
                for x in range(box):
                    p, back = img[y // zoom % N][x // zoom % N], (52, 48, 38)
                    a = p[3] / 255 if len(p) == 4 else 1
                    canvas[k // cols * (box + 8) + y][k % cols * (box + 8) + x] = tuple(
                        round(v * a + b * (1 - a)) for v, b in zip(p, back))
        png(os.path.join(ROOT, ".run", "textures.png"), canvas)
        print(os.path.join(ROOT, ".run", "textures.png"))
    sys.exit(stale)


if __name__ == "__main__":
    main()
