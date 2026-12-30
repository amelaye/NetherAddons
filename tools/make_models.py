#!/usr/bin/env python3
"""Fabrique les créatures : models/*.b3d (blocs articulés, animés) et leurs peaux textures/*.png.

  python3 -I tools/make_models.py            écrit tout
  python3 -I tools/make_models.py --check    code 1 si un fichier n'est pas à jour

Unité : le pixel, 1/16 de bloc. Repère : +x à droite, +y en haut, +z devant. Chaque face a sa zone dans la peau, un
pixel de peau par pixel de modèle, avec les mêmes matières que les blocs : quatre teintes proches, pas de contour.
"""
import math, os, struct, sys
sys.dont_write_bytecode = True

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import make_textures as mt

SCALE = 10 / 16  # le moteur compte dix unités par bloc
ATLAS = 128  # la peau d'un boss en demande plus : voir Model(atlas=...)
FACES = {  # normale, puis coins (a, b, c, d) en partant du haut à gauche vu de face : 0 ou 1 sur chaque axe
    "right": ((1, 0, 0), ((1, 1, 1), (1, 1, 0), (1, 0, 0), (1, 0, 1))),
    "left": ((-1, 0, 0), ((0, 1, 0), (0, 1, 1), (0, 0, 1), (0, 0, 0))),
    "top": ((0, 1, 0), ((0, 1, 0), (1, 1, 0), (1, 1, 1), (0, 1, 1))),
    "bottom": ((0, -1, 0), ((0, 0, 1), (1, 0, 1), (1, 0, 0), (0, 0, 0))),
    "front": ((0, 0, 1), ((0, 1, 1), (1, 1, 1), (1, 0, 1), (0, 0, 1))),
    "back": ((0, 0, -1), ((1, 1, 0), (0, 1, 0), (0, 0, 0), (1, 0, 0))),
}


def quat(rx, ry, rz):
    """Degrés, dans l'ordre roulis, tangage, lacet. Le moteur applique le conjugué de ce qui est écrit."""
    def mul(a, b):
        return (a[0] * b[0] - a[1] * b[1] - a[2] * b[2] - a[3] * b[3], a[0] * b[1] + a[1] * b[0] + a[2] * b[3] - a[3] * b[2],
                a[0] * b[2] - a[1] * b[3] + a[2] * b[0] + a[3] * b[1], a[0] * b[3] + a[1] * b[2] - a[2] * b[1] + a[3] * b[0])
    x, y, z = (math.radians(v) / 2 for v in (rx, ry, rz))
    w, a, b, c = mul(mul((math.cos(y), 0, math.sin(y), 0), (math.cos(x), math.sin(x), 0, 0)), (math.cos(z), 0, 0, math.sin(z)))
    return w, -a, -b, -c


class Model:
    def __init__(self, name, materials, atlas=ATLAS):
        self.atlas = atlas
        self.name, self.bones, self.order, self.anims, self.length = name, {}, [], [], 1
        self.skin = {m: self.material(name + m, make) for m, make in materials.items()}
        self.faces, self.marks, self.drawn = [], {}, set()

    @staticmethod
    def material(name, make):
        return make(name).rows()

    def bone(self, name, pivot, parent=None):
        """pivot : position absolue, en pixels"""
        self.bones[name] = {"pivot": pivot, "parent": parent, "boxes": []}
        self.order.append(name)
        return self

    def box(self, bone, x, y, z, w, h, d, material, **faces):
        """Coin bas-arrière-gauche absolu et taille. faces : matière d'une face en particulier."""
        self.bones[bone]["boxes"].append((x, y, z, w, h, d, material, faces))
        return self

    def mark(self, bone, index, face, *spots):
        """Taches peintes sur une face : (x, y, largeur, hauteur, couleur)"""
        self.marks[(bone, index, face)] = spots
        return self

    def anim(self, frames, pose):
        """pose(t) avec t de 0 à 1 -> { os: (dx, dy, dz, rx, ry, rz[, échelle x, y, z]) }. Renvoie (début, fin)."""
        start = self.length
        self.anims.append((start, frames, pose))
        self.length += frames + 1
        return start, start + frames

    def layout(self):
        """Range les faces dans la peau, par étagères, de la plus haute à la plus basse."""
        items = []
        for b in self.order:
            for i, (x, y, z, w, h, d, material, faces) in enumerate(self.bones[b]["boxes"]):
                for f in FACES:
                    fw, fh = {"right": (d, h), "left": (d, h), "top": (w, d), "bottom": (w, d)}.get(f, (w, h))
                    items.append((max(1, round(fh)), max(1, round(fw)), b, i, f, faces.get(f, material)))
        items.sort(key=lambda t: (-t[0], -t[1]))
        x = y = shelf = 0
        for fh, fw, b, i, f, material in items:
            if x + fw > self.atlas:
                x, y, shelf = 0, y + shelf, 0
            shelf = max(shelf, fh)
            if y + fh > self.atlas:
                raise SystemExit("peau trop petite : " + self.name)
            self.faces.append((b, i, f, x, y, fw, fh, material))
            x += fw

    def paint(self, swap=None):
        """La peau ; swap : { matière: autre matière } pour les variantes."""
        rows = [[(0, 0, 0, 0)] * self.atlas for _ in range(self.atlas)]
        for n, (b, i, f, x, y, w, h, material) in enumerate(self.faces):
            tile = self.skin[(swap or {}).get(material, material)]
            for v in range(h):
                for u in range(w):
                    # une matière dessinée (« drawn ») est centrée sur sa face ; les autres glissent, pour varier
                    p = tile[(v - (h - 16) // 2) % 16][(u - (w - 16) // 2) % 16] if material in self.drawn else tile[(v + n * 5) % 16][(u + n * 3) % 16]
                    rows[y + v][x + u] = p if len(p) == 4 else p + (255,)
            for sx, sy, sw, sh, color in self.marks.get((b, i, f), ()):
                for v in range(sy, min(h, sy + sh)):
                    for u in range(sx, min(w, sx + sw)):
                        c = mt.rgb(color)
                        rows[y + v][x + u] = c if len(c) == 4 else c + (255,)
        return rows

    def b3d(self):
        def chunk(tag, body):
            return tag + struct.pack("<i", len(body)) + body
        verts, tris, weights = [], [], {b: [] for b in self.order}
        for b, i, f, u0, v0, w, h, _ in self.faces:
            x, y, z, bw, bh, bd, _, _ = self.bones[b]["boxes"][i]
            normal, corners = FACES[f]
            first = len(verts)
            for (cx, cy, cz), (u, v) in zip(corners, ((0, 0), (1, 0), (1, 1), (0, 1))):
                # la vue « de face » d'un côté se lit de gauche à droite : le miroir évite les yeux inversés
                verts.append(struct.pack("<8f", (x + cx * bw) * SCALE, (y + cy * bh) * SCALE, (z + cz * bd) * SCALE, *normal,
                                         (u0 + u * w) / self.atlas, (v0 + v * h) / self.atlas))
                weights[b].append(struct.pack("<if", len(verts) - 1, 1.0))
            a, c, d = (self.corner(f, k, x, y, z, bw, bh, bd) for k in (0, 1, 2))
            e1, e2 = [c[k] - a[k] for k in range(3)], [d[k] - a[k] for k in range(3)]
            cross = (e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0])
            out = sum(cross[k] * normal[k] for k in range(3)) > 0
            for t in ((0, 1, 2), (0, 2, 3)):
                t = t if out else t[::-1]
                tris.append(struct.pack("<3i", *(first + k for k in t)))

        poses = {b: {} for b in self.order}
        for start, frames, pose in self.anims:
            for k in range(frames + 1):
                now = pose(k / frames)
                for b in self.order:
                    poses[b][start + k] = tuple(now.get(b, ())) + (0,) * (6 - len(now.get(b, ()))) if len(
                        now.get(b, ())) < 6 else tuple(now[b])

        def node(b):
            bone = self.bones[b]
            base = self.bones[bone["parent"]]["pivot"] if bone["parent"] else (0, 0, 0)
            rest = [bone["pivot"][k] - base[k] for k in range(3)]
            keys = b""
            for frame, p in sorted(poses[b].items()):
                s = p[6:9] if len(p) >= 9 else (1, 1, 1)
                keys += struct.pack("<i10f", frame, *((rest[k] + p[k]) * SCALE for k in range(3)), *s, *quat(*p[3:6]))
            body = b.encode() + b"\0" + struct.pack("<10f", *(v * SCALE for v in rest), 1, 1, 1, 1, 0, 0, 0)
            body += chunk(b"BONE", b"".join(weights[b])) + chunk(b"KEYS", struct.pack("<i", 7) + keys)
            for child in self.order:
                if self.bones[child]["parent"] == b:
                    body += node(child)
            return chunk(b"NODE", body)

        skin = ("netheraddons_%s.png" % self.name).encode() + b"\0"
        texs = chunk(b"TEXS", skin + struct.pack("<2i5f", 1, 2, 0, 0, 1, 1, 0))
        brus = chunk(b"BRUS", struct.pack("<i", 1) + b"skin\0" + struct.pack("<5f2ii", 1, 1, 1, 1, 0, 1, 0, 0))
        mesh = chunk(b"MESH", struct.pack("<i", -1) + chunk(b"VRTS", struct.pack("<3i", 1, 1, 2) + b"".join(verts))
                     + chunk(b"TRIS", struct.pack("<i", 0) + b"".join(tris)))
        root = b"root\0" + struct.pack("<10f", 0, 0, 0, 1, 1, 1, 1, 0, 0, 0) + mesh
        root += chunk(b"ANIM", struct.pack("<2if", 0, self.length, 30))
        for b in self.order:
            if not self.bones[b]["parent"]:
                root += node(b)
        return chunk(b"BB3D", struct.pack("<i", 1) + texs + brus + chunk(b"NODE", root))

    @staticmethod
    def corner(f, k, x, y, z, w, h, d):
        c = FACES[f][1][k]
        return x + c[0] * w, y + c[1] * h, z + c[2] * d


def wave(t, phase=0.0, turns=1):
    return math.sin(2 * math.pi * (turns * t + phase))


def stain(*pal):
    return lambda n: mt.Tex(n, list(pal)).blotch([2, 4, 4, 1.5], 5, 5, 0.25)


# Bavombre : une ombre molle au ventre de verre. Le bloc avalé se voit dans son dos. --------------------------------
def shade_slug():
    m = Model("shade_slug", {
        "skin": stain("3A3350", "463E5E", "524A6C", "64597E"), "sole": stain("7FA590", "95BBA5", "ABCDB8", "C8E2D0"),
        "core": stain("6A5E88", "786C96", "867AA4", "9A8EB6"), "eye": stain("E8D26A", "F0DE84", "F6E89C", "FCF2BC"),
        "light": lambda n: mt.glowing(n, ["D08A2C", "E2A83A", "F2BE50", "FAD470", "FFE48E", "FFF4C8"], 0.5, 5),
        "ice": lambda n: mt.Tex(n, ["8EC4E4", "A8D6EE", "C2E6F6", "E2F6FF"]).shards(10, [1, 2, 0, 3]),
        "obsidian": stain("100C18", "1A1426", "261C36", "3E2E5A"), "coal": lambda n: mt.cracks(
            n, ["1E1C1E", "2A2628", "363032", "C8521C", "FFA03C"], 0.24),
    })
    m.bone("tail", (0, 0, -5)).box("tail", -5, 0, -16, 10, 5, 11, "skin", bottom="sole").box("tail", -3, 0, -20, 6, 3, 4, "skin")
    m.box("tail", -6, 0, -15, 12, 1.5, 10, "sole")
    m.bone("body", (0, 0, 0)).box("body", -6, 1, -6, 12, 7, 12, "skin").box("body", -7, 0, -6, 14, 1.5, 12, "sole")
    m.bone("core", (0, 8, -1), "body").box("core", -4, 7, -5, 8, 5, 8, "core")
    m.bone("head", (0, 1, 5)).box("head", -5, 0, 5, 10, 8, 7, "skin", bottom="sole").box("head", -6, 0, 5, 12, 1.5, 6, "sole")
    m.mark("head", 0, "front", (3, 6, 4, 1, "2A2438"))
    for side, x in (("l", -4), ("r", 2)):
        m.bone("stalk_" + side, (x + 1, 8, 10), "head").box("stalk_" + side, x, 7, 9, 2, 5, 2, "skin")
        m.box("stalk_" + side, x - 0.5, 12, 8.5, 3, 3, 3, "eye")
        m.mark("stalk_" + side, 1, "front", (1, 1, 1, 2, "2A2438"))

    def stand(t):
        b = 1 + 0.04 * wave(t)
        return {"body": (0, 0, 0, 0, 0, 0, 1, b, 1), "head": (0, 0, 0, 3 * wave(t, 0.2), 0, 0),
                "stalk_l": (0, 0, 0, 6 * wave(t), 0, 8 + 5 * wave(t, 0.3)), "stalk_r": (0, 0, 0, 6 * wave(t, 0.4), 0, -8 + 5 * wave(t)),
                "core": (0, 0, 0, 0, 0, 0, b, b, b)}

    def walk(t):
        s = wave(t)
        return {"tail": (0, 0, 1.5 * s, 0, 5 * wave(t, 0.25), 0, 1, 1 - 0.1 * s, 1 + 0.12 * s),
                "body": (0, 0, 0, 0, 0, 0, 1, 1 + 0.12 * s, 1 - 0.1 * s), "core": (0, 0.6 * s, 0, 4 * s, 0, 0),
                "head": (0, 0, 1.6 * wave(t, 0.3), 4 * wave(t, 0.1), -4 * s, 0),
                "stalk_l": (0, 0, 0, 10 * wave(t, 0.2), 0, 8), "stalk_r": (0, 0, 0, 10 * wave(t, 0.5), 0, -8)}

    def eat(t):
        g = math.sin(math.pi * t)
        return {"head": (0, 2 * g, 1, -28 * g, 0, 0), "body": (0, 0, 0, 0, 0, 0, 1 + 0.1 * g, 1 + 0.15 * g, 1),
                "core": (0, 0, 0, 0, 0, 0, 1 + 0.35 * g, 1 + 0.35 * g, 1 + 0.35 * g),
                "stalk_l": (0, 0, 0, -20 * g, 0, 14), "stalk_r": (0, 0, 0, -20 * g, 0, -14)}
    m.anim(40, stand), m.anim(24, walk), m.anim(24, eat)
    return m, {"shade_slug": None, "shade_slug_light": {"core": "light"}, "shade_slug_ice": {"core": "ice"},
               "shade_slug_obsidian": {"core": "obsidian"}, "shade_slug_coal": {"core": "coal"}}


# Crapeyser : un crapaud qui porte un geyser sur le dos. ------------------------------------------------------------
def steam_toad():
    m = Model("steam_toad", {
        "skin": stain("8A5A26", "9C6A30", "AE7A3A", "C49450"), "belly": stain("D8C48C", "E2D09C", "ECDCAE", "F4E8C4"),
        "crust": lambda n: mt.beds(n, ["C2B086", "D0C098", "DCCEAA", "E8DEC0"]), "eye": stain("E0B030", "ECC24A", "F4D266", "FCE48A"),
    })
    m.bone("body", (0, 4, 0)).box("body", -9, 3, -9, 18, 9, 17, "skin", bottom="belly", front="skin")
    m.box("body", -7, 11.5, -7, 14, 2, 12, "skin")
    m.mark("body", 0, "back", (4, 3, 2, 2, "6E4620"), (11, 5, 2, 2, "6E4620"))
    m.mark("body", 0, "left", (3, 2, 2, 2, "6E4620"), (9, 4, 3, 2, "6E4620"), (13, 1, 2, 2, "6E4620"))
    m.mark("body", 0, "right", (2, 3, 2, 2, "6E4620"), (8, 1, 3, 2, "6E4620"), (12, 5, 2, 2, "6E4620"))
    m.bone("vent", (0, 13, -2), "body").box("vent", -4, 13, -6, 8, 3, 8, "crust").box("vent", -3, 16, -5, 6, 2, 6, "crust")
    m.mark("vent", 1, "top", (1, 1, 4, 4, "3C3222"), (2, 2, 2, 2, "F09A30"))
    m.bone("sac", (0, 5, 8), "body").box("sac", -7, 3, 7, 14, 5, 3, "belly")
    m.bone("jaw", (0, 8, 7), "body").box("jaw", -8, 8, 6, 16, 4, 5, "skin")
    m.mark("jaw", 0, "front", (0, 3, 16, 1, "5A3818"), (3, 1, 1, 1, "5A3818"), (12, 1, 1, 1, "5A3818"))
    for x in (-8, 4):
        m.box("jaw", x, 11, 5, 4, 4, 4, "skin", front="eye")
        m.mark("jaw", 1 if x < 0 else 2, "front", (1, 1, 2, 1, "3A2410"))
    for side, x in (("l", -12), ("r", 8)):
        m.bone("arm_" + side, (x + 2, 6, 6)).box("arm_" + side, x, 0, 4, 4, 7, 4, "skin").box("arm_" + side, x - 0.5, 0, 4, 5, 1.5, 7, "belly")
        m.bone("leg_" + side, (x + 2, 6, -6)).box("leg_" + side, x - 0.5, 2, -11, 5, 8, 9, "skin")
        m.box("leg_" + side, x - 0.5, 0, -8, 5, 2, 10, "belly")

    def stand(t):
        g = max(0, wave(t, 0, 2))
        return {"sac": (0, 0, 0.6 * g, 0, 0, 0, 1 + 0.06 * g, 1 + 0.25 * g, 1 + 0.4 * g), "body": (0, 0.3 * wave(t), 0)}

    def hop(t):
        j = math.sin(math.pi * t)
        return {"body": (0, 5 * j, 0, -12 * wave(t), 0, 0), "arm_l": (0, 4 * j, 0, -50 * j, 0, 0), "arm_r": (0, 4 * j, 0, -50 * j, 0, 0),
                "leg_l": (0, 4 * j, -2 * j, 55 * j, 0, 0), "leg_r": (0, 4 * j, -2 * j, 55 * j, 0, 0)}

    def swell(t):
        # il gonfle, tremble, puis se vide d'un coup
        g = min(1, t / 0.8) if t < 0.85 else max(0, 1 - (t - 0.85) / 0.08)
        shake = 0.5 * wave(t, 0, 12) * g
        return {"body": (shake, 1.5 * g, 0, 0, 0, 0, 1 + 0.32 * g, 1 + 0.38 * g, 1 + 0.25 * g),
                "sac": (0, 0, g, 0, 0, 0, 1 + 0.2 * g, 1 + 0.7 * g, 1 + 1.4 * g), "vent": (0, 0.6 * g, 0, 0, 0, 0, 1, 1 + 0.4 * g, 1)}
    m.anim(40, stand), m.anim(16, hop), m.anim(42, swell)
    return m, {"steam_toad": None}


# Échassier borgne : quatre blocs de haut, deux roseaux pour pattes, un seul œil. -----------------------------------
def one_eyed_wader():
    m = Model("one_eyed_wader", {
        "reed": lambda n: mt.strands(n, ["7E742C", "94883A", "A89C48", "BCB05C"]), "feather": stain("8E8776", "9E9786", "AEA796", "C2BCAC"),
        "wing": stain("7A3A28", "8A4632", "9A543E", "AC644C"), "beak": stain("3E3830", "4A443A", "565044", "686052"),
        "eye": stain("F0A028", "F6B23C", "FCC456", "FFD87C"),
    })
    m.bone("body", (0, 36, 0)).box("body", -5, 34, -9, 10, 9, 16, "feather").box("body", -3, 36, -16, 6, 5, 7, "wing")
    m.box("body", -4, 33, -6, 8, 1.5, 10, "feather")
    for side, x, wx in (("l", -3.5, -7), ("r", 1.5, 5)):
        m.bone("wing_" + side, (wx + 1, 42, 4), "body").box("wing_" + side, wx, 35, -10, 2, 8, 15, "wing")
        m.bone("thigh_" + side, (x + 1, 35, 0)).box("thigh_" + side, x, 18, -1, 2, 17, 2, "reed")
        m.bone("shin_" + side, (x + 1, 18, 0), "thigh_" + side).box("shin_" + side, x, 0, -1, 2, 18, 2, "reed")
        m.box("shin_" + side, x - 0.5, 16.5, -1.5, 3, 3, 3, "reed").box("shin_" + side, x - 1.5, 0, -2, 5, 1, 7, "reed")
    m.bone("neck", (0, 42, 6), "body").box("neck", -2, 40, 5, 4, 12, 4, "feather")
    m.bone("neck2", (0, 51, 7), "neck").box("neck2", -1.5, 51, 5.5, 3, 8, 3, "feather")
    m.bone("head", (0, 59, 7), "neck2").box("head", -3.5, 57, 4, 7, 7, 8, "feather").box("head", -1, 58, 12, 2, 2, 15, "beak")
    m.box("head", -2.5, 60, 11, 5, 4, 1.8, "eye").box("head", -1, 63, -2, 2, 2, 7, "wing").box("head", -1, 56.6, 12, 2, 1.4, 11, "beak")
    m.mark("head", 2, "front", (2, 1, 1, 2, "2A1A08"))

    def rest(t, up=0.0):
        s = wave(t)
        return {"neck": (0, 0, 0, 24 - 24 * up + 2 * s, 0, 0), "neck2": (0, 0, 0, -44 + 40 * up + 2 * wave(t, 0.2), 0, 0),
                "head": (0, 0, 0, 24 - 20 * up, 10 * wave(t, 0.1) * (1 - up), 0), "body": (0, 0.4 * s, 0)}

    def stride(t, angle, lean):
        p = rest(t, 0.3)
        for side, phase in (("l", 0), ("r", 0.5)):
            swing = wave(t, phase)
            p["thigh_" + side] = (0, 0, 0, -angle * swing, 0, 0)
            p["shin_" + side] = (0, 0, 0, angle * 1.3 * max(0, wave(t, phase + 0.25)), 0, 0)
        p["body"] = (0, 0.8 * abs(wave(t)), 0, lean, 0, 0)
        return p

    def run(t):
        p = stride(t, 38, 10)
        p["wing_l"], p["wing_r"] = (0, 0, 0, 0, 0, -25 - 12 * wave(t, 0, 2)), (0, 0, 0, 0, 0, 25 + 12 * wave(t, 0, 2))
        return p

    def strike(t):
        # le cou se dresse, puis le bec tombe
        k = min(1, t / 0.6) if t < 0.6 else 1 - 2.4 * min(1, (t - 0.6) / 0.15) if t < 0.75 else -1.4 * (1 - (t - 0.75) / 0.25)
        return {"neck": (0, 0, 0, 24 - 40 * k, 0, 0), "neck2": (0, 0, 0, -44 + 30 * k if k > 0 else -44 - 50 * k, 0, 0),
                "head": (0, 0, 0, 24 + 12 * k, 0, 0), "body": (0, 0, 0, -10 * k, 0, 0),
                "wing_l": (0, 0, 0, 0, 0, -50 * abs(k)), "wing_r": (0, 0, 0, 0, 0, 50 * abs(k))}
    m.anim(50, rest), m.anim(30, lambda t: stride(t, 22, 0)), m.anim(18, run), m.anim(28, strike), m.anim(30, lambda t: rest(t, 1.0))
    return m, {"one_eyed_wader": None}


# Fielleux : une nuée qui a presque forme humaine, avant de prendre la vôtre. ---------------------------------------
def gall_wraith():
    m = Model("gall_wraith", {
        "mist": lambda n: mt.gas(n, ["B8AC3490", "C8BC40A0", "D8CC54B0"]), "deep": lambda n: mt.gas(n, ["8A8028B0", "9A9030C0", "AAA03CD0"]),
    })
    m.bone("body", (0, 14, 0)).box("body", -4, 12, -2, 8, 12, 4, "mist").box("body", -2.5, 14, -1, 5, 8, 2, "deep")
    m.bone("head", (0, 24, 0), "body").box("head", -4, 24, -4, 8, 8, 8, "mist")
    m.mark("head", 0, "front", (1, 3, 2, 2, "4A4410E0"), (5, 3, 2, 2, "4A4410E0"), (3, 6, 2, 1, "4A4410C0"))
    for side, x in (("l", -8), ("r", 4)):
        m.bone("arm_" + side, (x + 2, 23, 0), "body").box("arm_" + side, x, 12, -2, 4, 12, 4, "mist")
    m.bone("trail", (0, 13, 0), "body").box("trail", -4, 6, -2, 8, 7, 4, "mist").box("trail", -3, 1, -3, 5, 6, 3, "mist")
    m.bone("wisp", (0, 6, -1), "trail").box("wisp", -1, -4, -4, 3, 6, 3, "mist")

    def drift(t, reach):
        s = wave(t)
        return {"body": (0, 1.2 * s, 0, 4 + 3 * reach, 0, 2 * wave(t, 0.3)), "head": (0, 0, 0, -4 * s, 6 * wave(t, 0.2), 0),
                "arm_l": (0, 0, 0, -10 - 65 * reach + 6 * s, 0, -8), "arm_r": (0, 0, 0, -10 - 65 * reach - 6 * s, 0, 8),
                "trail": (0, 0, 0, 14 * wave(t, 0.4), 0, 0), "wisp": (0, 0, 0, 24 * wave(t, 0.6), 0, 10 * s)}
    m.anim(50, lambda t: drift(t, 0)), m.anim(30, lambda t: drift(t, 1))
    return m, {"gall_wraith": None}


# Dame Vitriol : une limace de nacre, une collerette de cuivre, un alambic sur le dos. ------------------------------
def lady_vitriol():
    def brew(*pal):
        return lambda n: mt.gas(n, list(pal))
    clear = lambda n: mt.Tex(n, [None])
    m = Model("lady_vitriol", {
        "pearl": stain("CDBFC8", "DACDD4", "E6DBDE", "F4ECEC"), "shade": stain("A88CA0", "B89CAE", "C8AEBE", "D8C2CE"),
        "sole": stain("8E6A86", "9E7A94", "AE8CA2", "C2A4B6"),
        "copper": lambda n: mt.stone(n, ["8A5230", "A0623A", "B47446", "CC8C58"], 4),
        "patina": lambda n: mt.stone(n, ["4E8270", "62967F", "78AA92", "9CC0AC"], 4),
        "glass": lambda n: mt.Tex(n, ["DCE8E44C", "E8F2EE58", "FFFFFF90"]).blotch([4, 4, 0.6], 4, 4, 0.3),
        "eye": stain("9CC656", "AED468", "C2E284", "DAF2A8"), "green": brew("6E9A2AF0", "82B038F4", "A4CE60F8"),
        "yellow": brew("D8A820F0", "E6BA38F4", "F6D666F8"), "red": brew("B0301EF0", "C8432CF4", "E26A48F8"), "none": clear,
    }, 256)
    m.bone("body", (0, 0, 0)).box("body", -16, 0, -20, 32, 5, 40, "sole").box("body", -14, 4, -18, 28, 16, 36, "pearl")
    m.box("body", -15, 9, -14, 30, 4, 28, "shade")
    m.bone("tail", (0, 0, -18)).box("tail", -13, 0, -34, 26, 4, 18, "sole").box("tail", -11, 3, -32, 22, 11, 16, "pearl")
    m.box("tail", -7, 0, -44, 14, 3, 11, "sole").box("tail", -5, 2, -42, 10, 5, 10, "pearl")
    m.bone("neck", (0, 8, 16)).box("neck", -11, 2, 15, 22, 18, 12, "pearl").box("neck", -13, 0, 16, 26, 4, 14, "sole")
    m.box("neck", -13, 17, 14, 26, 4, 14, "copper").box("neck", -15, 18.5, 12, 30, 1.5, 18, "patina")
    m.bone("head", (0, 20, 22), "neck").box("head", -8, 20, 16, 16, 13, 14, "pearl").box("head", -5, 20, 29, 10, 5, 5, "shade")
    m.mark("head", 1, "front", (2, 2, 6, 1, "5E3A52"))
    m.box("head", -6, 33, 18, 12, 2, 10, "copper").box("head", -2, 35, 21, 4, 4, 4, "patina")
    for side, x in (("l", -7), ("r", 4)):
        m.bone("stalk_" + side, (x + 1.5, 32, 27), "head").box("stalk_" + side, x, 31, 26, 3, 9, 3, "shade")
        m.box("stalk_" + side, x - 1, 40, 25, 5, 5, 5, "eye")
        m.mark("stalk_" + side, 1, "front", (2, 1, 1, 3, "3A2436"))
    m.bone("still", (0, 19, -2), "body").box("still", -9, 19, -11, 18, 3, 18, "copper")
    m.box("still", -10, 24, -12, 20, 14, 20, "green").box("still", -12, 22, -14, 24, 22, 24, "glass")
    m.box("still", -8, 44, -10, 16, 3, 16, "copper").box("still", -5, 47, -7, 10, 7, 10, "copper")
    m.box("still", -3, 54, -5, 6, 3, 6, "patina").box("still", -2, 50, 3, 4, 4, 14, "copper").box("still", -2, 42, 15, 4, 12, 4, "copper")

    def base(t, k=1.0):
        s = wave(t)
        return {"body": (0, 0, 0, 0, 0, 0, 1, 1 + 0.03 * k * s, 1), "still": (0, 0.6 * k * s, 0, 0, 0, 2.5 * k * wave(t, 0.2)),
                "neck": (0, 0, 0, 4 * k * wave(t, 0.3), 0, 0), "head": (0, 0, 0, -4 * k * s, 6 * k * wave(t, 0.1), 0),
                "stalk_l": (0, 0, 0, 6 * k * s, 0, 10 + 5 * k * wave(t, 0.4)), "stalk_r": (0, 0, 0, 6 * k * wave(t, 0.5), 0, -10 + 5 * k * s)}

    def sleep(t):
        p = base(t, 0.8)
        p.update({"neck": (0, -3, 2, 34, 0, 0), "head": (0, 0, 0, 18 + 2 * wave(t), 0, 0), "stalk_l": (0, 0, 0, 70, 0, 20),
                  "stalk_r": (0, 0, 0, 70, 0, -20)})
        return p

    def crawl(t):
        p, s = base(t, 1.6), wave(t)
        p["body"] = (0, 0, 0, 0, 0, 0, 1, 1 + 0.08 * s, 1 - 0.07 * s)
        p["tail"] = (0, 0, 3 * s, 0, 5 * wave(t, 0.25), 0, 1, 1 - 0.07 * s, 1 + 0.08 * s)
        p["neck"] = (0, 0, 2.5 * wave(t, 0.3), 5 * s, 0, 0)
        return p

    def rear(t):
        k = min(1, t / 0.7)
        shake = wave(t, 0, 8) * (1.2 if t > 0.6 else 0.3)
        return {"body": (0, 0, 0, -9 * k, 0, 0), "neck": (0, 2 * k, -2 * k, -34 * k, 0, shake), "head": (0, 0, 0, 12 * k, 0, 0),
                "still": (shake * 0.5, 1.5 * k, 0, 0, 0, 2 * shake), "stalk_l": (0, 0, 0, -24 * k, 0, 24 * k),
                "stalk_r": (0, 0, 0, -24 * k, 0, -24 * k), "tail": (0, 0, 0, 9 * k, 0, 0)}

    def strike(t):
        k = 1 - min(1, t / 0.3) * 1.5 if t < 0.3 else -0.5 * (1 - (t - 0.3) / 0.7)
        return {"neck": (0, 0, 4 * (1 - abs(k)), -34 * k, 0, 0), "head": (0, 0, 0, 12 * k, 0, 0), "body": (0, 0, 0, -9 * max(0, k), 0, 0),
                "stalk_l": (0, 0, 0, 20 * (1 - k), 0, 14), "stalk_r": (0, 0, 0, 20 * (1 - k), 0, -14)}

    def stun(t):
        a = 360 * t
        return {"neck": (0, -2, 0, 14, 0, 9 * wave(t)), "head": (0, 0, 0, 10, 14 * wave(t, 0.25), 10 * wave(t)),
                "still": (0, 0, 0, 5 * wave(t, 0.3), 0, 8 * wave(t)), "stalk_l": (0, 0, 0, 25 * math.sin(math.radians(a)), 0, 25 * math.cos(math.radians(a))),
                "stalk_r": (0, 0, 0, 25 * math.cos(math.radians(a)), 0, -25 * math.sin(math.radians(a)))}
    m.anim(60, sleep), m.anim(40, base), m.anim(24, crawl), m.anim(24, rear), m.anim(12, strike), m.anim(40, stun)
    return m, {"lady_vitriol_green": None, "lady_vitriol_yellow": {"green": "yellow"}, "lady_vitriol_red": {"green": "red"},
               "lady_vitriol_bare": {"green": "none", "glass": "none"}}


# Cimetière des Titans ----------------------------------------------------------------------------------------------
BONE = ("C8BE9F", "D8CFB4", "E6DEC8", "F2ECDC")
OLD = ("9C937E", "ACA38E", "BCB49E", "CCC4B0")


def skull_bearer():
    """Porte-crâne : un bernard-l'ermite d'ardoise logé dans un crâne."""
    m = Model("skull_bearer", {"bone": stain(*BONE), "old": stain(*OLD), "crab": stain("3E4C5E", "4A5A6E", "586A80", "6A7E96"),
                               "glow": stain("5AA4E8", "7FC4FF", "A4D6FF", "D0EAFF"), "dark": stain("1E222A", "262B34", "2E343E", "383F4A")})
    m.bone("shell", (0, 8, -2)).box("shell", -9, 6, -12, 18, 14, 18, "bone").box("shell", -7, 20, -10, 14, 2, 14, "bone")
    m.box("shell", -7, 3, 0, 14, 4, 7, "old")
    m.mark("shell", 0, "front", (3, 4, 4, 5, "262B34"), (11, 4, 4, 5, "262B34"), (8, 9, 2, 3, "262B34"), (4, 6, 2, 1, "7FC4FF"), (12, 6, 2, 1, "7FC4FF"))
    m.mark("shell", 2, "front", (1, 1, 1, 3, "9C937E"), (4, 1, 1, 3, "9C937E"), (7, 1, 1, 3, "9C937E"), (10, 1, 1, 3, "9C937E"), (13, 1, 1, 3, "9C937E"))
    m.bone("body", (0, 4, 4)).box("body", -5, 2, -4, 10, 4, 13, "crab")
    for side, x in (("l", -3), ("r", 2)):
        m.bone("eye_" + side, (x, 5, 9), "body").box("eye_" + side, x, 5, 9, 1, 4, 1, "crab").box("eye_" + side, x - 0.5, 9, 8.5, 2, 2, 2, "glow")
    for side, k in (("l", -1), ("r", 1)):
        m.bone("claw_" + side, (k * 6, 3, 8)).box("claw_" + side, k * 6 - 2, 1, 7, 4, 4, 8, "crab").box("claw_" + side, k * 6 - 2.5, 0.5, 14, 5, 5, 5, "bone")
        for i in range(3):
            m.bone("leg_%s%d" % (side, i), (k * 6, 4, 4 - 4 * i)).box("leg_%s%d" % (side, i), min(k * 6, k * 13), 3, 3 - 4 * i, 7, 2, 2, "crab")
            m.box("leg_%s%d" % (side, i), k * 12.5 - 1, 0, 3 - 4 * i, 2, 4, 2, "crab")

    def legs(t, a):
        return {"leg_%s%d" % (s, i): (0, 0, 0, 0, a * wave(t, i / 3 + (0.5 if s == "r" else 0)), (8 if s == "l" else -8) * max(0, wave(t, i / 3 + 0.25)))
                for s in "lr" for i in range(3)}

    def stand(t):
        return {"shell": (0, 0.4 * wave(t), 0), "eye_l": (0, 0, 0, 8 * wave(t), 0, 8), "eye_r": (0, 0, 0, 8 * wave(t, 0.4), 0, -8),
                "claw_l": (0, 0, 0, 4 * wave(t), 0, 0), "claw_r": (0, 0, 0, 4 * wave(t, 0.5), 0, 0)}

    def walk(t):
        return dict(stand(t), shell=(0, 0.6 * abs(wave(t)), 0, 0, 0, 4 * wave(t)), **legs(t, 22))

    def snap(t):
        k = math.sin(math.pi * min(1, t * 1.6)) if t < 0.62 else 0
        return dict(legs(t, 6), claw_l=(0, 3 * k, 3 * k, -30 * k, 25 * k, 0), claw_r=(0, 3 * k, 3 * k, -30 * k, -25 * k, 0))

    def hide(t):
        return {"shell": (0, -4, 0), "body": (0, -1, -6), "claw_l": (3, 0, -5), "claw_r": (-3, 0, -5)}
    m.anim(40, stand), m.anim(24, walk), m.anim(18, snap), m.anim(10, hide)
    return m, {"skull_bearer": None}


def marrow_cruncher():
    """Croque-moelle : un chien bas à carapace de scarabée, tout en mandibules."""
    m = Model("marrow_cruncher", {"shell": stain("2F3440", "3A4150", "465060", "566274"), "bone": stain(*BONE), "leg": stain(*OLD),
                                  "glow": stain("5AA4E8", "7FC4FF", "A4D6FF", "D0EAFF")})
    m.bone("body", (0, 7, 0)).box("body", -4, 5, -8, 8, 6, 14, "shell").box("body", -5, 8, -7, 10, 4, 6, "shell").box("body", -4.5, 9, -1, 9, 3, 6, "shell")
    m.mark("body", 1, "top", (4, 0, 2, 6, "7FC4FF"))
    m.bone("head", (0, 8, 6), "body").box("head", -3, 5, 6, 6, 5, 5, "bone").mark("head", 0, "front", (0, 1, 2, 1, "7FC4FF"), (4, 1, 2, 1, "7FC4FF"))
    for side, k in (("l", -1), ("r", 1)):
        m.bone("jaw_" + side, (k * 2, 6, 10), "head").box("jaw_" + side, k * 2.5 - 1, 5, 10, 2, 2, 6, "bone")
    for n, (x, z) in {"fl": (-4, 4), "fr": (3, 4), "bl": (-4, -6), "br": (3, -6)}.items():
        m.bone("leg_" + n, (x + 0.5, 6, z + 1)).box("leg_" + n, x - (1 if "l" == n[1] else 0), 0, z, 2, 6, 2, "leg")
    m.bone("tail", (0, 9, -8), "body").box("tail", -1, 8, -14, 2, 2, 6, "leg")

    def stand(t):
        return {"head": (0, 0, 0, 4 * wave(t), 12 * wave(t, 0.1), 0), "jaw_l": (0, 0, 0, 0, 10 + 8 * wave(t, 0, 3), 0), "jaw_r": (0, 0, 0, 0, -10 - 8 * wave(t, 0, 3), 0),
                "tail": (0, 0, 0, 0, 20 * wave(t, 0, 2), 0)}

    def run(t):
        p = stand(t)
        for n, ph in (("fl", 0), ("br", 0), ("fr", 0.5), ("bl", 0.5)):
            p["leg_" + n] = (0, 0, 0, 42 * wave(t, ph), 0, 0)
        p["body"] = (0, 1.2 * abs(wave(t)), 0, 4 * wave(t), 0, 0)
        return p

    def bite(t):
        k = math.sin(math.pi * t)
        return {"body": (0, 2 * k, 4 * k, -8 * k, 0, 0), "jaw_l": (0, 0, 0, 0, 45 * wave(t, 0.25), 0), "jaw_r": (0, 0, 0, 0, -45 * wave(t, 0.25), 0)}
    m.anim(30, stand), m.anim(14, run), m.anim(14, bite)
    return m, {"marrow_cruncher": None}


def bell_spine():
    """Carillonneur : une colonne de vertèbres qui flotte, une cloche d'os au bout."""
    m = Model("bell_spine", {"bone": stain(*BONE), "old": stain(*OLD), "bell": stain("8FA8B4", "A4BAC4", "B8CCD4", "D0E0E4"),
                             "glow": stain("5AA4E8", "7FC4FF", "A4D6FF", "D0EAFF")})
    prev = None
    for i in range(6):
        y, w = 26 - 4 * i, 6 - 0.6 * i
        m.bone("v%d" % i, (0, y, 0), prev).box("v%d" % i, -w / 2, y - 3, -w / 2, w, 3, w, "bone" if i % 2 else "old")
        m.box("v%d" % i, -w / 2 - 3, y - 2, -0.5, w + 6, 1, 1, "bone").box("v%d" % i, -0.5, y - 2, -w / 2 - 3, 1, 1.5, 3, "bone")
        prev = "v%d" % i
    m.bone("head", (0, 26, 0), "v0").box("head", -4, 26, -4, 8, 7, 8, "bone").mark("head", 0, "front", (1, 2, 2, 2, "7FC4FF"), (5, 2, 2, 2, "7FC4FF"))
    m.bone("bell", (0, 3, 0), "v5").box("bell", -3, -2, -3, 6, 4, 6, "bell").box("bell", -4, -4, -4, 8, 2, 8, "bell").box("bell", -1, -6, -1, 2, 2, 2, "glow")

    def sway(t, a, b):
        p = {"v%d" % i: (0, 0, 0, a * wave(t, i * 0.13), 0, a * wave(t, 0.25 + i * 0.13)) for i in range(6)}
        p["v0"] = (0, 1.5 * wave(t), 0, a * wave(t), 0, 0)
        p["bell"] = (0, 0, 0, b * wave(t, 0, 3 if b > 20 else 1), 0, 0)
        return p
    m.anim(48, lambda t: sway(t, 5, 8)), m.anim(36, lambda t: sway(t, 11, 48))
    return m, {"bell_spine": None}


def gravedigger():
    """Fossoyeur doux : très grand, très voûté, une pelle d'os et un manteau de mousse."""
    m = Model("gravedigger", {"cloth": lambda n: mt.leafy(n, ["47564F", "53645C", "607268", "7E9286"]), "bone": stain(*BONE), "old": stain(*OLD),
                              "glow": stain("5AA4E8", "7FC4FF", "A4D6FF", "D0EAFF"), "dark": stain("2F3440", "3A4150", "465060", "566274")})
    m.bone("hips", (0, 22, 0)).box("hips", -5, 20, -4, 10, 5, 8, "dark")
    m.bone("torso", (0, 24, 0), "hips").box("torso", -7, 24, -5, 14, 16, 10, "cloth").box("torso", -9, 36, -6, 18, 6, 12, "cloth")
    m.box("torso", -6, 14, -5.5, 12, 10, 11, "cloth")
    m.bone("head", (0, 41, 3), "torso").box("head", -4, 39, 2, 8, 8, 8, "bone").box("head", -6, 46, 0, 12, 2, 12, "dark").box("head", -4, 48, 2, 8, 4, 8, "dark")
    m.mark("head", 0, "front", (1, 3, 2, 3, "2F3440"), (5, 3, 2, 3, "2F3440"), (1, 4, 1, 1, "7FC4FF"), (5, 4, 1, 1, "7FC4FF"))
    for side, x in (("l", -4), ("r", 1)):
        m.bone("leg_" + side, (x + 1.5, 22, 0)).box("leg_" + side, x, 0, -1.5, 3, 22, 3, "old").box("leg_" + side, x - 0.5, 0, -2, 4, 2, 7, "dark")
    for side, x in (("l", -12), ("r", 9)):
        m.bone("arm_" + side, (x + 1.5, 40, 0), "torso").box("arm_" + side, x, 20, -1.5, 3, 21, 3, "bone").box("arm_" + side, x - 0.5, 29, -2, 4, 12, 4, "cloth")
    m.bone("spade", (10.5, 21, 0), "arm_r").box("spade", 9.7, 8, -0.7, 1.6, 30, 1.6, "old").box("spade", 7, 0, -0.5, 7, 9, 1.2, "bone")

    def rest(t):
        s = wave(t)
        return {"torso": (0, 0, 0, 16 + 1.5 * s, 0, 0), "head": (0, 0, 0, -6 + 2 * s, 9 * wave(t, 0.1), 0), "arm_l": (0, 0, 0, -16, 0, -3),
                "arm_r": (0, 0, 0, -22, 0, 3)}

    def walk(t):
        p, s = rest(t), wave(t)
        p.update(leg_l=(0, 0, 0, 24 * s, 0, 0), leg_r=(0, 0, 0, -24 * s, 0, 0), arm_l=(0, 0, 0, -16 - 14 * s, 0, -3), hips=(0, 0.7 * abs(s), 0))
        return p

    def dig(t):
        k = 0.5 - 0.5 * math.cos(2 * math.pi * t)
        p = rest(t)
        p.update(torso=(0, 0, 0, 16 + 26 * k, 14 * wave(t), 0), arm_r=(0, 0, 0, -40 - 30 * k, -12, 0), arm_l=(0, 0, 0, -50 - 20 * k, 22, 0),
                 spade=(0, 0, 0, 25 * k, 0, 0))
        return p

    def swing(t):
        k = min(1, t / 0.45) if t < 0.45 else 1 - 2.2 * min(1, (t - 0.45) / 0.2) if t < 0.65 else -1.2 * (1 - (t - 0.65) / 0.35)
        p = rest(t)
        p.update(torso=(0, 0, 0, 10, 45 * k, 0), arm_r=(0, 0, 0, -70, 20 * k, 30 * k))
        return p
    m.anim(50, rest), m.anim(32, walk), m.anim(40, dig), m.anim(30, swing)
    return m, {"gravedigger": None}


# L'Inachevé : un buste de titan refait avec les os des autres. Les bras sont des créatures à part. -------------------
def unfinished():
    m = Model("unfinished", {"bone": stain(*BONE), "old": stain(*OLD), "slate": stain("3C444E", "47505B", "525C68", "616C78"),
                             "marrow": lambda n: mt.glowing(n, ["5A86AC", "6FA0CC", "7FC4FF", "9CD0FC", "C0E2FF", "E8F6FF"], 0.6, 5),
                             "moss": lambda n: mt.leafy(n, ["47564F", "53645C", "607268", "7E9286"])}, 256)
    m.bone("base", (0, 0, 0)).box("base", -26, -4, -16, 52, 14, 30, "slate").box("base", -20, 8, -12, 40, 8, 24, "old")
    m.bone("spine", (0, 14, 0), "base").box("spine", -7, 14, -8, 14, 26, 14, "old").box("spine", -4, 18, -4, 8, 22, 11, "marrow")
    m.bone("chest", (0, 36, 0), "spine").box("chest", -24, 38, -12, 48, 28, 26, "bone").box("chest", -9, 42, 12, 18, 18, 3, "marrow")
    for k in range(4):
        m.box("chest", -23, 40 + 6.5 * k, 13, 17, 3, 3, "old").box("chest", 6, 40 + 6.5 * k, 13, 17, 3, 3, "old")
    m.box("chest", -30, 60, -10, 60, 10, 20, "bone").box("chest", -26, 68, -8, 14, 4, 14, "moss").box("chest", 16, 56, -13, 10, 14, 4, "slate")
    m.bone("head", (0, 70, 4), "chest").box("head", -13, 70, -8, 26, 24, 24, "bone").box("head", -10, 66, 2, 20, 6, 15, "old")
    m.box("head", 4, 88, -10, 11, 9, 14, "slate")  # la moitié du front n'est pas de lui
    m.mark("head", 0, "front", (4, 9, 7, 7, "2F3440"), (15, 9, 7, 7, "2F3440"), (6, 11, 3, 3, "7FC4FF"), (17, 11, 3, 3, "7FC4FF"), (11, 17, 4, 4, "2F3440"))
    m.mark("head", 1, "front", *((2 + 4 * i, 1, 2, 4, "F2ECDC") for i in range(5)))
    # l'avant-bras tendu de la fin : replié et invisible sous le socle avant cela
    m.bone("gift", (0, 30, 12), "spine").box("gift", -5, 26, 12, 10, 9, 34, "bone").box("gift", -9, 25, 44, 18, 5, 16, "bone")
    for i in range(4):
        m.box("gift", -9 + 5 * i, 26, 59, 3.5, 4, 11, "old")

    def idle(t, slump=0.0):
        s = wave(t)
        return {"chest": (0, 0.8 * s, 0, 3 + 18 * slump, 2 * wave(t, 0.2), 0), "head": (0, 0, 0, 4 + 16 * slump + 2 * s, 7 * wave(t, 0.1) * (1 - slump), 2 * s),
                "gift": (0, -34, -40, 0, 0, 0, 0.05, 0.05, 0.05)}

    def sleep(t):
        p = idle(t, 1.2)
        p["chest"] = (0, -8, 0, 34, 0, 0)
        return p

    def heave(t):
        k = min(1, t / 0.6) if t < 0.6 else 1 - 1.8 * min(1, (t - 0.6) / 0.15) if t < 0.75 else -0.8 * (1 - (t - 0.75) / 0.25)
        p = idle(t)
        p.update(chest=(0, 2 * k, 0, 3 - 22 * k, 0, 0), head=(0, 0, 0, 4 - 16 * k, 0, 0))
        return p

    def twist(t):
        k = min(1, t / 0.5) if t < 0.5 else 1 - 2 * min(1, (t - 0.5) / 0.25) if t < 0.75 else -1 + (t - 0.75) / 0.25
        p = idle(t)
        p.update(chest=(0, 0, 0, 8, 38 * k, 0), head=(0, 0, 0, 4, 16 * k, 0))
        return p

    def give(t):
        p, k = idle(t, 0.7), min(1, t * 1.6)
        p["gift"] = (0, -18 * k, 0, 10 * k + 1.2 * wave(t), 0, 0, 1, 1, 1) if t > 0.02 else p["gift"]
        return p
    m.anim(60, sleep), m.anim(50, idle), m.anim(36, heave), m.anim(32, twist), m.anim(60, give)
    return m, {"unfinished": None}


def unfinished_arm():
    m = Model("unfinished_arm", {"bone": stain(*BONE), "old": stain(*OLD), "slate": stain("3C444E", "47505B", "525C68", "616C78"),
                                 "marrow": stain("5AA4E8", "7FC4FF", "A4D6FF", "D0EAFF")}, 256)
    # l'épaule est en haut, à l'origine de l'os ; la main touche le sol devant
    m.bone("upper", (0, 62, 0)).box("upper", -6, 32, -6, 12, 32, 12, "bone").box("upper", -8, 58, -8, 16, 12, 16, "old")
    m.bone("fore", (0, 34, 0), "upper").box("fore", -5, 30, 0, 10, 10, 34, "old").box("fore", -7, 27, -5, 14, 14, 10, "slate").box("fore", -2.5, 32, 2, 5, 5, 34, "marrow")
    m.bone("fist", (0, 34, 34), "fore").box("fist", -10, 24, 32, 20, 16, 18, "bone")
    for i in range(4):
        m.box("fist", -10 + 5.3 * i, 22, 46, 4, 9, 8, "old")
    m.box("fist", 8, 26, 34, 6, 7, 10, "old")

    def rest(t):
        s = wave(t)
        return {"upper": (0, 0, 0, -18 + 2 * s, 0, 3 * wave(t, 0.2)), "fore": (0, 0, 0, 48 + 3 * s, 0, 0), "fist": (0, 0, 0, -18, 0, 0)}

    def slam(t):
        k = min(1, t / 0.6) if t < 0.6 else 1 - 1.7 * min(1, (t - 0.6) / 0.12) if t < 0.72 else -0.7 * (1 - (t - 0.72) / 0.28)
        return {"upper": (0, 0, 0, -18 - 100 * max(0, k) + 20 * min(0, k), 0, 0), "fore": (0, 0, 0, 48 - 30 * k, 0, 0), "fist": (0, 0, 0, -18, 0, 0)}

    def sweep(t):
        k = min(1, t / 0.5) if t < 0.5 else 1 - 2 * min(1, (t - 0.5) / 0.25) if t < 0.75 else -1 + (t - 0.75) / 0.25
        return {"upper": (0, 0, 0, -38, 70 * k, 0), "fore": (0, 0, 0, 40, 0, 0), "fist": (0, 0, 0, -10, 0, 0)}
    m.anim(40, rest), m.anim(36, slam), m.anim(32, sweep)
    return m, {"unfinished_arm": None}


# Désert ------------------------------------------------------------------------------------------------------------
# Le Souffleur : 3,6 blocs de haut, à peine un d'épaisseur. Un miroir à la place du visage, une canne à verre en main.
def glassblower():
    m = Model("glassblower", {
        "robe": lambda n: mt.strands(n, ["A498CC", "B6ABDA", "C8BEE8", "DCD4F6"]), "shade": stain("6A5C94", "786AA4", "8779B4", "988CC2"),
        "apron": stain("5C2E1C", "703A22", "844729", "9A5632"), "mirror": lambda n: mt.Tex(n, ["C4D8F0", "DCEAFA", "F2F8FF", "FFFFFF"]).blotch(
            [2, 4, 4, 2], 3, 3, 0.05), "hood": stain("2A2140", "342A4E", "40345E", "4E4170"),
        "pipe": stain("8A6A3A", "A68248", "C09A58", "D8B670"), "glow": lambda n: mt.glowing(n, ["F0842C", "FF9A40", "FFAE48", "FFC870", "FFE0A0", "FFF6DC"], 0.7, 4),
    }, 128)
    for side, x in (("l", -4.5), ("r", 1.5)):
        m.bone("leg_" + side, (x + 1.5, 23, 0)).box("leg_" + side, x, 1, -1.5, 3, 22, 3, "shade").box("leg_" + side, x - 0.5, 0, -2, 4, 2, 7, "hood")
    m.bone("hips", (0, 23, 0)).box("hips", -5, 20, -3, 10, 5, 6, "robe").box("hips", -4.5, 8, 2.6, 9, 15, 1, "apron")
    m.box("hips", -5.5, 11, -3.5, 11, 10, 2, "robe").box("hips", -6, 12, -3, 2, 9, 6, "robe").box("hips", 4, 12, -3, 2, 9, 6, "robe")
    m.bone("chest", (0, 25, 0), "hips").box("chest", -4.5, 25, -2.5, 9, 16, 5, "robe").box("chest", -3.5, 25, 2.2, 7, 12, 1, "apron")
    m.box("chest", -7, 38, -3, 14, 4, 6, "hood").box("chest", -1.5, 41, -1.5, 3, 5, 3, "shade")
    m.bone("head", (0, 45, 0), "chest").box("head", -4, 45, -4, 8, 13, 6, "hood").box("head", -5, 46, -3, 10, 10, 4, "hood")
    m.box("head", -3.5, 45.5, 2, 7, 11, 1.5, "mirror")
    m.mark("head", 2, "front", (0, 0, 1, 1, "40345E"), (6, 0, 1, 1, "40345E"), (0, 10, 1, 1, "40345E"), (6, 10, 1, 1, "40345E"), (1, 2, 1, 3, "FFFFFF"),
           (2, 1, 2, 1, "FFFFFF"))
    for side, k in (("l", -1), ("r", 1)):
        x = -8.5 if k < 0 else 6
        m.bone("arm_" + side, (k * 7.2, 40, 0), "chest").box("arm_" + side, x, 26, -1.5, 2.5, 14, 3, "robe")
        m.bone("fore_" + side, (k * 7.2, 27, 0), "arm_" + side).box("fore_" + side, x, 13, -1.5, 2.5, 14, 3, "robe")
        m.box("fore_" + side, x - 0.5, 9, -2, 3.5, 5, 4, "shade")
    m.bone("pipe", (7.2, 11, 0), "fore_r").box("pipe", 6.6, 10.4, -12, 1.4, 1.4, 38, "pipe")
    m.bone("bulb", (7.3, 11, 27), "pipe").box("bulb", 4.3, 8, 25, 6, 6, 6, "glow").box("bulb", 5.3, 7, 26, 4, 8, 4, "glow")

    def pose(t, **more):
        s = wave(t)
        p = {"chest": (0, 0.3 * s, 0, 3 + 1.5 * s, 0, 0), "head": (0, 0, 0, 4 * wave(t, 0.2), 8 * wave(t, 0.1), 0),
             "arm_l": (0, 0, 0, -6 + 4 * s, 0, -5), "fore_l": (0, 0, 0, -18 + 4 * wave(t, 0.3), 0, 0),
             "arm_r": (0, 0, 0, -14 + 3 * wave(t, 0.4), 0, 5), "fore_r": (0, 0, 0, -30, 0, 0), "pipe": (0, 0, 0, 34, 0, 0),
             "bulb": (0, 0, 0, 0, 0, 0, 1 + 0.08 * s, 1 + 0.08 * s, 1 + 0.08 * s)}
        p.update(more)
        return p

    def sleep(t):
        s = wave(t)
        return pose(t, hips=(0, -1.5, 0, 0, 0, 0), chest=(0, 0, 0, 16 + 1.5 * s, 0, 0), head=(0, 0, 0, 34 + 2 * s, 0, 0),
                    arm_l=(0, 0, 0, -44, 16, 0), fore_l=(0, 0, 0, -40, 0, 0), arm_r=(0, 0, 0, -44, -16, 0), fore_r=(0, 0, 0, -40, 0, 0),
                    pipe=(0, 0, 0, 74, 0, 0), leg_l=(0, 0, 0, 4, 0, 0), leg_r=(0, 0, 0, -4, 0, 0))

    def walk(t):
        s = wave(t)
        return pose(t, leg_l=(0, 0, 0, 30 * s, 0, 0), leg_r=(0, 0, 0, -30 * s, 0, 0), hips=(0, 0.8 * abs(s) - 0.8, 0, 0, 4 * s, 0),
                    chest=(0, 0, 0, 9, -6 * s, 0), arm_l=(0, 0, 0, -24 * s, 0, -5), head=(0, 0, 0, -6, 4 * s, 0))

    def blow(t):
        k = min(1, t / 0.35) if t < 0.85 else (1 - t) / 0.15
        puffed = 1 + 0.9 * max(0, min(1, (t - 0.3) / 0.4)) * (1 if t < 0.8 else max(0, (1 - t) / 0.2))
        return pose(t, chest=(0, 0, 0, -10 * k, 0, 0), head=(0, 0, 0, 6 * k, 0, 0), arm_r=(0, 0, 0, -14 - 74 * k, -22 * k, 5), fore_r=(0, 0, 0, -30 - 40 * k, 0, 0),
                    arm_l=(0, 0, 0, -6 - 80 * k, 24 * k, -5), fore_l=(0, 0, 0, -18 - 14 * k, 0, 0), pipe=(0, 0, 0, 34 + 130 * k, 0, 0),
                    bulb=(0, 0, 0, 0, 0, 0, puffed, puffed, puffed))

    def sweep(t):
        k = min(1, t / 0.55) if t < 0.55 else 1 - 2 * min(1, (t - 0.55) / 0.18) if t < 0.73 else -1 + (t - 0.73) / 0.27
        return pose(t, chest=(0, 0, 0, 8, -50 * k, 0), arm_r=(0, 0, 0, -70, -30 * k, 30), fore_r=(0, 0, 0, -10, 0, 0), pipe=(0, 0, 0, 70, 0, 0),
                    arm_l=(0, 0, 0, -30, 0, -20), leg_l=(0, 0, 0, 16 * k, 0, 0), leg_r=(0, 0, 0, -16 * k, 0, 0))

    def reel(t):
        s = wave(t)
        return pose(t, hips=(1.2 * s, -4, 0, 0, 0, 6 * s), chest=(0, 0, 0, 26, 0, 10 * s), head=(0, 0, 0, 24, 14 * wave(t, 0.25), 12 * s),
                    arm_l=(0, 0, 0, -30, 0, -34 + 8 * s), arm_r=(0, 0, 0, -30, 0, 34 + 8 * s), leg_l=(0, 0, 0, 14, 0, -6), leg_r=(0, 0, 0, -14, 0, 6))
    m.anim(60, sleep), m.anim(50, pose), m.anim(30, walk), m.anim(36, blow), m.anim(28, sweep), m.anim(40, reel)
    return m, {"glassblower": None}


# Scorpiverre : tout en verre. Seul le dard se voit. La variante cendrée sert pendant les tempêtes. ------------------
def glass_scorpion():
    def pane(*pal):
        return lambda n: mt.Tex(n, list(pal)).blotch([5, 4, 1.4], 4, 4, 0.25)
    m = Model("glass_scorpion", {"shell": pane("B8A4F41E", "CCBEF82C", "F0EAFF60"), "sting": lambda n: mt.glowing(
        n, ["F0842C", "FF9A40", "FFAE48", "FFC870", "FFE0A0", "FFF6DC"], 0.7, 4), "eye": stain("FF9A40", "FFB85C", "FFD890", "FFF0C8"),
        "ash": stain("7A7680", "8C8892", "A09CA6", "BAB6C0")})
    m.bone("body", (0, 5, 0)).box("body", -6, 4, -9, 12, 5, 17, "shell").box("body", -5, 8, -7, 10, 2, 12, "shell")
    m.box("body", -4, 7, 7.5, 1.5, 1.5, 1.5, "eye").box("body", 2.5, 7, 7.5, 1.5, 1.5, 1.5, "eye")
    for side, k in (("l", -1), ("r", 1)):
        m.bone("claw_" + side, (k * 5, 6, 7), "body").box("claw_" + side, min(k * 5, k * 9), 5, 7, 4, 2.5, 7, "shell")
        m.box("claw_" + side, min(k * 5.5, k * 11), 4.5, 13, 5.5, 4, 6, "shell").box("claw_" + side, min(k * 5.5, k * 7), 5, 18, 1.5, 2.5, 5, "shell")
        m.box("claw_" + side, min(k * 9.5, k * 11), 5, 18, 1.5, 2.5, 5, "shell")
        for i in range(3):
            m.bone("leg_%s%d" % (side, i), (k * 6, 5, 4 - 5 * i), "body").box("leg_%s%d" % (side, i), min(k * 6, k * 13), 4.5, 3.3 - 5 * i, 7, 1.5, 1.5, "shell")
            m.box("leg_%s%d" % (side, i), min(k * 12, k * 13.5), 0, 3.3 - 5 * i, 1.5, 5, 1.5, "shell")
    parent, y, z = "body", 7, -9
    for i in range(4):
        m.bone("tail%d" % i, (0, y, z), parent)
        w = 5 - 0.6 * i
        m.box("tail%d" % i, -w / 2, y - w / 2, z - 6, w, w, 6.5, "shell")
        parent, z = "tail%d" % i, z - 6
    m.bone("dart", (0, y, z), parent).box("dart", -2, y - 2, z - 4, 4, 4, 4, "sting").box("dart", -0.8, y - 0.8, z - 9, 1.6, 1.6, 5, "sting")

    def base(t, legs=0.0, tail=0.0):
        p = {"body": (0, 0.3 * wave(t), 0, 0, 0, 0)}
        for i in range(4):
            p["tail%d" % i] = (0, 0, 0, 38 + 5 * wave(t, 0.1 * i) + tail * (14 if i else -30), 4 * wave(t, 0.2), 0)
        p["dart"] = (0, 0, 0, 24 + tail * 20, 0, 0)
        for side, k in (("l", -1), ("r", 1)):
            p["claw_" + side] = (0, 0, 0, 0, k * (12 + 8 * wave(t, 0.3 * (k > 0))), 0)
            for i in range(3):
                w = wave(t, i / 3 + (0.5 if k > 0 else 0))
                p["leg_%s%d" % (side, i)] = (0, 0, 0, 0, k * legs * w, k * (4 + legs * 0.4 * max(0, wave(t, i / 3 + 0.25 + (0.5 if k > 0 else 0)))))
        return p

    def strike(t):
        k = math.sin(math.pi * min(1, t * 1.6)) if t < 0.625 else 0
        p = base(t, 0, k)
        p["body"] = (0, 0, 2 * k, -8 * k, 0, 0)
        return p
    m.anim(40, base), m.anim(16, lambda t: base(t, 26)), m.anim(18, strike)
    return m, {"glass_scorpion": None, "glass_scorpion_ashen": {"shell": "ash"}}


# Derviche de cendre : une robe qui tourne, presque rien dedans. ----------------------------------------------------
def ash_dervish():
    m = Model("ash_dervish", {"ash": lambda n: mt.strands(n, ["86828C", "9A96A0", "AEAAB4", "C6C2CC"]), "deep": stain("3A363E", "464250", "565160", "686272"),
                              "ember": lambda n: mt.glowing(n, ["D8621C", "F0842C", "FF9A40", "FFB85C", "FFD890", "FFF6DC"], 0.6, 4)})
    m.bone("skirt", (0, 16, 0))
    for i, (w, y, h) in enumerate(((20, 1, 4), (17, 5, 4), (13, 9, 4), (9, 13, 4))):
        m.box("skirt", -w / 2, y, -w / 2, w, h, w, "ash", bottom="ember")
    for i in range(4):
        m.bone("flap%d" % i, (0, 3, 0), "skirt")
        x, z = ((9, 0), (0, 9), (-9, 0), (0, -9))[i]
        m.box("flap%d" % i, x - 3, 0, z - 3, 6, 3, 6, "ash")
    m.bone("chest", (0, 17, 0)).box("chest", -4, 16, -2.5, 8, 10, 5, "deep").box("chest", -5, 23, -3, 10, 4, 6, "ash").box("chest", -1.5, 18, 2.2, 3, 5, 1, "ember")
    m.bone("head", (0, 27, 0), "chest").box("head", -3, 27, -3, 6, 6, 6, "deep").box("head", -3.5, 32, -3.5, 7, 7, 7, "ash")
    m.mark("head", 0, "front", (1, 2, 1, 2, "FFAE48"), (4, 2, 1, 2, "FFAE48"))
    for side, k in (("l", -1), ("r", 1)):
        m.bone("arm_" + side, (k * 5, 25, 0), "chest").box("arm_" + side, min(k * 5, k * 18), 23.5, -1.5, 13, 3, 3, "ash").box("arm_" + side, min(k * 17, k * 20), 23.5, -1.5, 3, 3, 3, "ember")

    def still(t):
        s = wave(t)
        return {"skirt": (0, 0, 0, 4 * s, 0, 5 * wave(t, 0.25), 0.82, 1, 0.82), "chest": (0, 0, 0, 14 + 4 * s, 0, 8 * wave(t, 0.25)),
                "head": (0, 0, 0, 20, 0, 14 * s), "arm_l": (0, 0, 0, 20, 0, 58 + 6 * s), "arm_r": (0, 0, 0, 20, 0, -58 - 6 * s)}

    def spin(t):
        p = {"skirt": (0, 0.6 * wave(t, 0, 2), 0, 0, -360 * t, 0, 1.12, 0.95, 1.12), "chest": (0, 0, 0, 0, -360 * t, 0), "head": (0, 0, 0, -10, 0, 8),
             "arm_l": (0, 0, 0, 0, 0, -16), "arm_r": (0, 0, 0, 0, 0, 28)}
        for i in range(4):
            p["flap%d" % i] = (0, 2 + 1.2 * wave(t, i / 4), 0, 0, 0, 0)
        return p
    m.anim(40, still), m.anim(24, spin)
    return m, {"ash_dervish": None}


# Ver-foudre : neuf blocs, dont la moitié reste sous le sable quand il surgit. --------------------------------------
def thunder_worm():
    m = Model("thunder_worm", {"plate": lambda n: mt.beds(n, ["5A4A8C", "6C5CA2", "8070B8", "A090D6"], 5), "belly": stain("C8BCEC", "D8CEF6", "E8E2FF", "F6F2FF"),
                               "bolt": lambda n: mt.glowing(n, ["7FA8F8", "98BCFF", "B0D0FF", "CCE2FF", "E6F2FF", "FFFFFF"], 0.6, 4), "maw": stain("2A1A2E", "361F38", "442844", "553252"),
                               "tooth": stain("D8CEFF", "E8E2FF", "F4F0FF", "FFFFFF")}, 256)
    parent, y = None, -72
    for i in range(9):
        name, w = "seg%d" % i, (11, 14, 16, 17, 18, 18, 17, 16, 14)[i]
        m.bone(name, (0, y, 0), parent).box(name, -w / 2, y, -w / 2, w, 12, w, "plate", front="belly")
        m.box(name, -w / 2 + 1.5, y + 12, -w / 2 + 1.5, w - 3, 4, w - 3, "bolt")
        if i >= 3:
            m.box(name, -1.5, y + 2, -w / 2 - 4, 3, 7, 5, "plate")
        parent, y = name, y + 16
    m.bone("head", (0, y, 0), parent).box("head", -8, y, -8, 16, 5, 16, "plate").box("head", -6, y + 5, -6, 12, 0.5, 12, "maw")
    for i, (dx, dz) in enumerate(((0, 1), (1, 0), (0, -1), (-1, 0))):
        m.bone("jaw%d" % i, (dx * 7, y + 4, dz * 7), "head")
        w, d = (12, 4) if dx == 0 else (4, 12)
        m.box("jaw%d" % i, dx * 6.5 - w / 2, y + 4, dz * 6.5 - d / 2, w, 14, d, "plate")
        m.box("jaw%d" % i, dx * 5 - 1, y + 14, dz * 5 - 1, 2, 7, 2, "tooth")

    def body(t, rise=1.0, lean=0.0, gape=20.0, sway=1.0):
        p = {"seg0": (0, -150 * (1 - rise), 0, 0, 0, 0)}
        for i in range(1, 9):
            p["seg%d" % i] = (0, 0, 0, lean * (i > 3) + sway * 4 * wave(t, i * 0.12), 0, sway * 4 * wave(t, 0.25 + i * 0.12))
        for i, (dx, dz) in enumerate(((0, 1), (1, 0), (0, -1), (-1, 0))):
            p["jaw%d" % i] = (0, 0, 0, dz * gape, 0, -dx * gape)
        return p

    def rise(t):
        k = min(1, t / 0.45)
        return body(t, 1 - (1 - k) ** 3, 0, 50 * math.sin(math.pi * min(1, t * 1.3)), 0.4)

    def bite(t):
        k = math.sin(math.pi * t)
        return body(t, 1, 13 * k, 10 + 45 * math.sin(math.pi * min(1, t * 1.8)) if t < 0.55 else 8, 0.6)

    def dive(t):
        return body(t, 1 - t ** 1.6, 6 * t, 6, 1 - t)
    m.anim(30, rise), m.anim(50, body), m.anim(24, bite), m.anim(24, dive)
    return m, {"thunder_worm": None}


# Marchand sans visage : une cape debout, avec rien dedans que deux braises et une lanterne. ------------------------
def faceless_merchant():
    m = Model("faceless_merchant", {"cloak": lambda n: mt.strands(n, ["4C3A68", "5C4A7C", "6E5A90", "8470A8"]), "hem": stain("C08A3A", "D09C48", "E0AE58", "F0C470"),
                                    "void": stain("06050A", "08070E", "0A0912", "0E0C18"), "glow": lambda n: mt.glowing(
                                        n, ["D8621C", "F0842C", "FF9A40", "FFB85C", "FFD890", "FFF6DC"], 0.7, 4), "pack": stain("6E4A2A", "80582F", "926838", "A67C46")})
    m.bone("cloak", (0, 0, 0)).box("cloak", -7, 1, -5, 14, 16, 10, "cloak", bottom="void").box("cloak", -7.5, 0, -5.5, 15, 1.5, 11, "hem", bottom="void")
    m.bone("chest", (0, 16, 0), "cloak").box("chest", -6, 16, -4, 12, 12, 8, "cloak").box("chest", -2, 16, 3.6, 4, 12, 1, "hem")
    m.box("chest", -5, 17, -11, 10, 12, 7, "pack").box("chest", -6, 28, -10, 12, 3, 5, "hem").box("chest", 5, 20, -10, 2, 5, 4, "glow")
    m.bone("hood", (0, 28, 0), "chest").box("hood", -5, 28, -5, 10, 10, 10, "cloak", front="void").box("hood", -5, 37, -5, 10, 1.5, 11, "hem")
    m.box("hood", -5, 28, 4.8, 1.5, 10, 1.5, "cloak").box("hood", 3.5, 28, 4.8, 1.5, 10, 1.5, "cloak")
    m.mark("hood", 0, "front", (3, 4, 1, 1, "FFAE48"), (6, 4, 1, 1, "FFAE48"))
    m.bone("arm", (6.5, 26, 0), "chest").box("arm", 5.5, 24, -2, 4, 4, 12, "cloak", front="void").box("arm", 7, 12, 9, 1, 13, 1, "hem").box("arm", 5.5, 7, 7.5, 4, 5, 4, "glow")

    def idle(t):
        s = wave(t)
        return {"cloak": (0, 1.5 + 1.2 * s, 0, 0, 0, 2 * wave(t, 0.2)), "hood": (0, 0, 0, 5 + 4 * s, 12 * wave(t, 0.15), 0), "arm": (0, 0, 0, 5 * wave(t, 0.4), 0, 0)}

    def bow(t):
        k = math.sin(math.pi * t)
        return {"cloak": (0, 1.5, 0, 0, 0, 0), "chest": (0, 0, 0, 32 * k, 0, 0), "hood": (0, 0, 0, 20 * k, 0, 0), "arm": (0, 0, 0, -40 * k, -20 * k, 0)}
    m.anim(60, idle), m.anim(36, bow)
    return m, {"faceless_merchant": None}


# Terres mécaniques -------------------------------------------------------------------------------------------------
IRON = ("1E1A18", "2A2622", "38332E", "4A443E")
BRASS = ("9A7236", "B8863A", "CFA252", "EBCB82")
COPPER = ("3C7464", "4A8674", "5E9C88", "86C0AE")
AMBER = ("F0A030", "FFB84A", "FFD078", "FFEEC0")


def riveter():
    """Riveteur : une tourelle à trois pattes. Six tirs, puis le dos s'ouvre et la vapeur sort."""
    m = Model("riveter", {"iron": stain(*IRON), "brass": stain(*BRASS), "copper": stain(*COPPER), "eye": stain(*AMBER),
                          "hot": lambda n: mt.glowing(n, ["D8621C", "F0842C", "FF9A40", "FFB85C", "FFD890", "FFF6DC"], 0.7, 4)})
    m.bone("body", (0, 14, 0)).box("body", -7, 13, -8, 14, 11, 14, "copper").box("body", -8, 12, -9, 16, 2, 16, "brass")
    m.box("body", -8, 23, -9, 16, 2, 16, "brass").box("body", -3, 25, -4, 6, 4, 6, "iron").box("body", -4, 28, -5, 8, 1.5, 8, "brass")
    m.box("body", -5, 14.5, -9, 10, 8, 1.5, "hot")
    m.bone("head", (0, 18, 6), "body").box("head", -5, 14, 5, 10, 8, 4, "iron").box("head", 2, 19.5, 8.6, 3, 3, 1.2, "eye")
    m.bone("drum", (0, 17, 9), "head").box("drum", -3, 14, 9, 6, 6, 4, "brass")
    for x, y in ((-2.2, 14.8), (0.6, 14.8), (-2.2, 17.4), (0.6, 17.4)):
        m.box("drum", x, y, 12, 1.7, 1.7, 7, "iron")
    for side, x in (("l", -5), ("r", 0)):
        m.bone("hatch_" + side, (x * 2 + (5 if side == "l" else 5), 18, -9.5), "body").box("hatch_" + side, x, 14, -10.5, 5, 9, 1, "copper")
    for i, (x, z) in enumerate(((0, 9), (-8, -6), (8, -6))):
        k = math.hypot(x, z)
        m.bone("leg%d" % i, (x * 0.5, 13, z * 0.5)).box("leg%d" % i, x * 0.75 - 1.5, 6, z * 0.75 - 1.5, 3, 8, 3, "brass")
        m.box("leg%d" % i, x * 12 / k - 1.5, 0, z * 12 / k - 1.5, 3, 8, 3, "iron").box("leg%d" % i, x * 12 / k - 2.5, 0, z * 12 / k - 2.5, 5, 1.5, 5, "brass")

    def stand(t):
        return {"body": (0, 0.4 * wave(t), 0), "head": (0, 0, 0, 3 * wave(t), 14 * wave(t, 0.2), 0)}

    def walk(t):
        p = {"body": (0, 0.8 * abs(wave(t)), 0, 0, 0, 4 * wave(t)), "head": (0, 0, 0, 0, 0, 0)}
        for i in range(3):
            p["leg%d" % i] = (0, 2.4 * max(0, wave(t, i / 3)), 2 * wave(t, i / 3 + 0.25), 12 * wave(t, i / 3 + 0.25), 0, 0)
        return p

    def fire(t):
        k = max(0, 1 - t * 2.5)
        return {"body": (0, 0, -1.2 * k, -4 * k, 0, 0), "drum": (0, 0, -2 * k, 0, 0, 90 * min(1, t * 2))}

    def vent(t):
        k = min(1, t / 0.15) if t < 0.85 else (1 - t) / 0.15
        shake = 0.4 * wave(t, 0, 16) * k
        return {"body": (shake, -3 * k, 0, 12 * k, 0, 0), "head": (0, 0, 0, 22 * k, 0, 0), "hatch_l": (0, 0, 0, 0, 115 * k, 0),
                "hatch_r": (0, 0, 0, 0, -115 * k, 0)}
    m.anim(40, stand), m.anim(24, walk), m.anim(10, fire), m.anim(60, vent)
    return m, {"riveter": None}


def filings_rat():
    """Rouillard : un rat fait de limaille, hérissé, qui suit le métal."""
    m = Model("filings_rat", {"dust": lambda n: mt.pebbles(n, ["2A2624", "3E3834", "544C46", "6E645C"]), "rust": stain("6A3A22", "82492A", "9A5B34", "B87848"),
                              "eye": stain(*AMBER)})
    m.bone("body", (0, 3, 0)).box("body", -3, 1, -5, 6, 5, 9, "dust").box("body", -2, 6, -4, 1, 2, 1, "rust").box("body", 1, 6, -2, 1, 2.5, 1, "rust")
    m.box("body", -1, 6, 1, 1, 2, 1, "dust").box("body", 2.5, 4, -3, 2, 1, 1, "rust").box("body", -4.5, 4, 0, 2, 1, 1, "rust").box("body", 0, 6, -5, 1, 1.5, 1, "dust")
    m.bone("head", (0, 4, 4), "body").box("head", -2, 2, 4, 4, 4, 4, "dust").box("head", -1, 2, 8, 2, 2, 2, "rust")
    m.box("head", -3, 5.5, 4.5, 2, 2, 1, "rust").box("head", 1, 5.5, 4.5, 2, 2, 1, "rust")
    m.box("head", -2.1, 4, 7.3, 1, 1, 1, "eye").box("head", 1.1, 4, 7.3, 1, 1, 1, "eye")
    m.bone("tail", (0, 3, -5), "body").box("tail", -0.5, 2.5, -13, 1, 1, 8, "rust")
    for i, (x, z) in enumerate(((-3, 3), (2, 3), (-3, -4), (2, -4))):
        m.bone("leg%d" % i, (x + 0.5, 2, z + 0.5)).box("leg%d" % i, x, 0, z, 1, 2, 1, "rust")

    def run(t, a):
        p = {"body": (0, 0.6 * abs(wave(t)) * a / 40, 0, 4 * wave(t, 0.25) * a / 40, 0, 0), "tail": (0, 0, 0, -14, 22 * wave(t, 0.3), 0),
             "head": (0, 0, 0, -6 * wave(t), 0, 0)}
        for i in range(4):
            p["leg%d" % i] = (0, 0, 0, a * wave(t, 0.5 if i in (0, 3) else 0), 0, 0)
        return p
    m.anim(40, lambda t: run(t, 3)), m.anim(12, lambda t: run(t, 45))
    return m, {"filings_rat": None}


def automaton(name, gardener):
    """Numéro 7, l'ouvrier en boucle ; et le jardinier, qui arrose depuis mille ans."""
    m = Model(name, {"iron": stain(*IRON), "brass": stain(*BRASS), "copper": stain(*COPPER), "eye": stain(*AMBER), "steel": stain("5C6468", "747E82", "8E999C", "B8C4C4"),
                     "straw": lambda n: mt.canvas(n, ["C8A85C", "D8BA70", "B8964A", "E6CC88"]), "cloth": stain("2C4A7A", "375A90", "446AA4", "5E84BC")})
    m.bone("body", (0, 12, 0)).box("body", -5, 12, -3.5, 10, 12, 7, "copper").box("body", -5.5, 22, -4, 11, 3, 8, "brass").box("body", -4, 10, -3, 8, 3, 6, "iron")
    if gardener:
        m.box("body", -4, 11, 3.2, 8, 11, 1, "cloth")
    else:
        m.box("body", -4, 14, 3.1, 8, 8, 1, "brass")
        m.mark("body", 3, "front", (1, 1, 6, 1, "2A2320"), (5, 2, 2, 1, "2A2320"), (4, 3, 2, 1, "2A2320"), (3, 4, 2, 2, "2A2320"), (2, 6, 2, 1, "2A2320"))
    m.box("body", -2, 14, -5.5, 4, 7, 2.5, "iron").box("body", -1, 20, -6, 2, 7, 2, "brass")
    m.bone("head", (0, 25, 0), "body").box("head", -1.5, 24, -1.5, 3, 2, 3, "iron").box("head", -4, 26, -4, 8, 7, 8, "copper").box("head", -4.5, 25.5, -4.5, 9, 1.5, 9, "brass")
    m.box("head", -2, 28, 3.4, 4, 4, 1.5, "eye")
    if gardener:
        m.box("head", -7, 32.5, -7, 14, 1.2, 14, "straw").box("head", -4, 33.5, -4, 8, 3, 8, "straw")
    else:
        m.box("head", -1, 33, -1, 2, 3, 2, "brass").box("head", -1.5, 35.5, -1.5, 3, 2, 3, "eye")
    for side, k in (("l", -1), ("r", 1)):
        m.bone("arm_" + side, (k * 6.5, 23, 0), "body").box("arm_" + side, k * 6.5 - 1.5, 15, -1.5, 3, 9, 3, "iron").box("arm_" + side, k * 6.5 - 2, 21.5, -2, 4, 4, 4, "brass")
        m.bone("fore_" + side, (k * 6.5, 15, 0), "arm_" + side).box("fore_" + side, k * 6.5 - 2, 8, -2, 4, 7, 4, "copper").box("fore_" + side, k * 6.5 - 1.5, 6, -1.5, 3, 2, 3, "iron")
        m.bone("leg_" + side, (k * 2.8, 11, 0)).box("leg_" + side, k * 2.8 - 1.5, 2, -1.5, 3, 9, 3, "iron").box("leg_" + side, k * 2.8 - 2.2, 0, -2.5, 4.4, 2.5, 6.5, "brass")
    if gardener:
        m.box("fore_r", 4, 1, -3, 5, 5, 6, "steel").box("fore_r", 6, 3, 3, 1.2, 1.2, 6, "steel").box("fore_r", 5, 4, 8, 3, 3, 1.2, "steel")
    else:
        m.box("fore_r", 6, 5.5, -1, 1.2, 1.5, 11, "iron").box("fore_r", 4.5, 4, 8, 4.5, 4.5, 4, "steel")

    def loop(t):
        # il lève, il frappe, il attend ; toujours
        k = math.sin(math.pi * min(1, t / 0.45)) if t < 0.45 else 0
        hit = math.exp(-abs(t - 0.5) * 30)
        if gardener:
            s = wave(t)
            return {"body": (0, 0, 0, 8 + 2 * s, 6 * s, 0), "head": (0, 0, 0, 14, -8 * s, 0), "arm_r": (0, 0, 0, -52, 10 * s, 0), "fore_r": (0, 0, 0, -8 + 16 * wave(t, 0.2), 0, 0),
                    "arm_l": (0, 0, 0, 10, 0, -6)}
        return {"body": (0, -0.5 * hit, 0, 4 + 6 * hit - 6 * k, 0, 0), "head": (0, 0, 0, 12 - 10 * k, 0, 0), "arm_r": (0, 0, 0, -30 - 85 * k + 14 * hit, 0, 0),
                "fore_r": (0, 0, 0, -20 - 30 * k, 0, 0), "arm_l": (0, 0, 0, -26, 0, 4), "fore_l": (0, 0, 0, -40, 0, 0)}

    def walk(t):
        s = wave(t)
        return {"body": (0, 0.6 * abs(s), 0, 3, 0, 3 * s), "leg_l": (0, 0, 0, 28 * s, 0, 0), "leg_r": (0, 0, 0, -28 * s, 0, 0), "arm_l": (0, 0, 0, -20 * s, 0, -4),
                "arm_r": (0, 0, 0, 20 * s - 12, 0, 4), "fore_r": (0, 0, 0, -16, 0, 0), "head": (0, 0, 0, 0, 0, -4 * s)}

    def salute(t):
        k = min(1, t / 0.25)
        return {"arm_l": (0, 0, 0, -20 * k, 0, -100 * k), "fore_l": (0, 0, 0, 0, 0, -118 * k), "head": (0, 0, 0, -6 * k + 1.5 * wave(t), 0, 0), "arm_r": (0, 0, 0, 0, 0, 4)}

    def strike(t):
        k = 1 - 2 * abs(min(1, t * 1.4) - 0.5) if t < 0.72 else 0
        return {"arm_r": (0, 0, 0, -130 * k, 0, 0), "fore_r": (0, 0, 0, -24, 0, 0), "body": (0, 0, 0, -8 * k, 14 * k, 0)}

    def broken(t):
        flick = 3 * wave(t) if t > 0.8 else 0
        return {"body": (0, -9, 0, -16 + flick, 0, 5), "head": (0, 0, 0, 34, 10, 12 + flick), "arm_l": (0, 0, 0, 22, 0, -10), "arm_r": (0, 0, 0, 14 + flick, 0, 14),
                "leg_l": (0, -9, 2, -86, 8, 0), "leg_r": (0, -9, 2, -84, -10, 0)}
    m.anim(60, loop), m.anim(24, walk), m.anim(50, salute), m.anim(20, strike), m.anim(70, broken)
    return m, {name: None}


def number_seven():
    return automaton("number_seven", False)


def gardener():
    return automaton("gardener", True)


def magnetar():
    """Magnétare : un aimant qui flotte, avec un œil entre les deux pôles. Le frapper retourne sa polarité."""
    m = Model("magnetar", {"red": stain("8E2A20", "A83828", "C04C38", "DC7058"), "tip": stain("B4BCBC", "C8D0D0", "DCE4E2", "F6FAF8"), "iron": stain(*IRON),
                           "eye": stain(*AMBER), "blue": stain("1E4A8E", "2A60B0", "3C7CD0", "6CACF0"), "dust": lambda n: mt.pebbles(n, ["2A2624", "3E3834", "544C46", "6E645C"])})
    m.bone("body", (0, 14, 0)).box("body", -9, 6, -3, 18, 6, 6, "red").box("body", -9, 12, -3, 6, 8, 6, "red").box("body", 3, 12, -3, 6, 8, 6, "red")
    m.box("body", -9, 20, -3, 6, 5, 6, "tip").box("body", 3, 20, -3, 6, 5, 6, "tip").box("body", -7, 4.5, -2.5, 14, 2, 5, "iron")
    m.bone("eye", (0, 16, 0), "body").box("eye", -2.5, 13.5, -2.5, 5, 5, 5, "eye")
    m.mark("eye", 0, "front", (2, 1, 1, 3, "3A2410"))
    m.bone("ring", (0, 15, 0))
    for i in range(6):
        a = math.radians(60 * i)
        x, z = 13 * math.sin(a), 13 * math.cos(a)
        m.box("ring", x - 1, 14 + (i % 2) * 2, z - 1, 2, 2, 2, "dust").box("ring", x * 0.86 - 0.5, 11 + (i % 3) * 3, z * 0.86 - 0.5, 1, 1, 1, "dust")

    def drift(t):
        s = wave(t)
        return {"body": (0, 1.5 * s, 0, 5 * wave(t, 0.3), 0, 7 * s), "eye": (0, 0.5 * wave(t, 0.2), 0, 0, 14 * wave(t, 0.1), 0), "ring": (0, 1.2 * wave(t, 0.3), 0, 8, 360 * t, 6)}

    def flip(t):
        k = t * t * (3 - 2 * t)
        return {"body": (0, 3 * math.sin(math.pi * t), 0, 0, 0, 360 * k), "ring": (0, 0, 0, 0, 720 * t, 0, 1 + 0.5 * math.sin(math.pi * t), 1, 1 + 0.5 * math.sin(math.pi * t))}
    m.anim(60, drift), m.anim(24, flip)
    return m, {"magnetar": None, "magnetar_blue": {"red": "blue"}}


def foreman():
    """Contremaître Zéro : six blocs, une casquette, un sifflet, un cadran dans la poitrine et un porte-bloc."""
    def dial(n):
        return mt.panel(n, ["F2E4BE", "F8EED2", "FDF8E8", "2A2320", "C8953E"], lambda x, y: 3 if (x in (7, 8) and 2 < y < 8) or (y == 8 and 7 <= x < 12) else
                        4 if math.hypot(x - 7.5, y - 7.5) > 7.2 else 3 if (x in (7, 8) and y in (1, 14)) or (y in (7, 8) and x in (1, 14)) else None)
    m = Model("foreman", {"iron": stain(*IRON), "brass": stain(*BRASS), "copper": stain(*COPPER), "eye": stain(*AMBER), "dial": dial, "navy": stain("121A34", "1A2546", "24325C", "34467C"),
                          "steel": stain("5C6468", "747E82", "8E999C", "B8C4C4"), "paper": lambda n: mt.Tex(n, ["DCCEA4", "ECE2C2", "F6F0DA", "8A7E62"]).blotch([2, 5, 3], 5, 5, 0.3).draw(
                              lambda x, y, c: 3 if y % 3 == 1 and 1 < x < 13 else None),
                          "hot": lambda n: mt.glowing(n, ["D8621C", "F0842C", "FF9A40", "FFB85C", "FFD890", "FFF6DC"], 0.7, 4), "white": stain("D8D4C8", "E6E2D8", "F2F0E8", "FFFFFF")}, 256)
    m.drawn.add("dial")
    m.bone("hips", (0, 34, 0)).box("hips", -11, 30, -8, 22, 8, 16, "iron").box("hips", -12, 36, -9, 24, 3, 18, "brass")
    m.bone("chest", (0, 38, 0), "hips").box("chest", -15, 39, -10, 30, 30, 20, "navy").box("chest", -16, 66, -11, 32, 5, 22, "brass").box("chest", -9, 43, 6, 18, 22, 4.5, "hot")
    m.box("chest", -1, 39, 10, 2, 5, 0.8, "brass").box("chest", -7, 45, -16, 14, 20, 6, "iron").box("chest", -5, 62, -15, 3, 12, 3, "brass").box("chest", 2, 62, -15, 3, 15, 3, "brass")
    for side, k in (("l", -1), ("r", 1)):
        m.bone("door_" + side, (k * 9.5, 54, 10.5), "chest").box("door_" + side, -9.5 if k < 0 else 0, 43, 10.2, 9.5, 22, 1.6, "copper")
        m.box("door_" + side, min(k * 1, k * 2.2), 53, 11.6, 1.2, 4, 1, "brass")
        for y in (45, 49, 60):
            m.box("chest", k * 12.4 - 1, y, 9.8, 2, 2, 1, "brass")
    m.bone("head", (0, 71, 0), "chest").box("head", -4, 70, -4, 8, 4, 8, "iron").box("head", -9, 74, -8, 18, 14, 16, "copper", front="dial").box("head", -9.6, 73, -8.6, 19.2, 2, 17.2, "brass")
    m.box("head", -10, 86, -9, 20, 7, 18, "navy").box("head", -10.6, 85, -9.6, 21.2, 2, 19.2, "brass").box("head", -8, 84.6, 8, 16, 1.4, 7, "navy").box("head", -2.5, 88, 8.8, 5, 4, 1, "brass")
    m.bone("cap", (0, 90, 0), "head").box("cap", -11, 92, -10, 22, 3, 21, "navy")
    m.bone("lash", (0, 77, 8), "head").box("lash", -6, 76.5, 7.8, 12, 1.6, 1.4, "white")
    for side, k in (("l", -1), ("r", 1)):
        m.bone("arm_" + side, (k * 19, 66, 0), "chest").box("arm_" + side, k * 19 - 4.5, 60, -5, 9, 11, 10, "brass").box("arm_" + side, k * 19 - 3, 46, -3, 6, 15, 6, "steel")
        m.bone("fore_" + side, (k * 19, 46, 0), "arm_" + side).box("fore_" + side, k * 19 - 4, 30, -4, 8, 17, 8, "navy").box("fore_" + side, k * 19 - 4.5, 29, -4.5, 9, 3, 9, "brass")
        m.box("fore_" + side, k * 19 - 3.5, 22, -3.5, 7, 7, 7, "white").box("fore_" + side, k * 19 - 1.2, 16, -1.2, 2.4, 6, 2.4, "white").box("fore_" + side, k * 15.5 - 1.2, 21, -1.2, 2.4, 6, 2.4, "white")
        m.bone("leg_" + side, (k * 7, 31, 0)).box("leg_" + side, k * 7 - 3, 14, -3, 6, 17, 6, "steel").box("leg_" + side, k * 7 - 5, 4, -5, 10, 14, 10, "navy").box("leg_" + side, k * 7 - 6, 0, -6, 12, 5, 17, "iron")
        m.box("leg_" + side, k * 7 - 6.2, 0, 8, 12.4, 3, 3.4, "brass")
    m.box("fore_l", -25, 14, 3, 13, 18, 1.5, "brass", front="paper").box("fore_l", -20, 31, 2.6, 4, 2, 2.6, "steel")
    m.bone("whistle", (19, 18, 3), "fore_r").box("whistle", 17.5, 14, 2, 3, 3, 6, "brass").box("whistle", 18, 16.5, 2.5, 2, 1.5, 3, "steel")

    def idle(t):
        s = wave(t)
        return {"chest": (0, 0.5 * s, 0, 2, 3 * wave(t, 0.3), 0), "head": (0, 0, 0, 6, 12 * wave(t, 0.1), 0), "arm_l": (0, 0, 0, -38, 0, -4), "fore_l": (0, 0, 0, -48, 0, 0),
                "arm_r": (0, 0, 0, 5 * s, 0, 5), "fore_r": (0, 0, 0, -10, 0, 0)}

    def sleep(t):
        return {"hips": (0, -14, 0, 0, 0, 0), "chest": (0, 0, 0, 22 + 1.2 * wave(t), 0, 0), "head": (0, 0, 0, 32, 0, 6), "arm_l": (0, 0, 0, 0, 0, -8), "arm_r": (0, 0, 0, -4, 0, 8),
                "leg_l": (0, -8, 10, -68, 0, 0), "leg_r": (0, -8, 10, -64, 0, 0)}

    def walk(t):
        s = wave(t)
        p = idle(t)
        p.update({"hips": (0, 1.6 * abs(s), 0, 0, 5 * s, 3 * s), "leg_l": (0, 0, 0, 24 * s, 0, 0), "leg_r": (0, 0, 0, -24 * s, 0, 0), "arm_r": (0, 0, 0, 22 * s, 0, 5)})
        return p

    def whistle(t):
        k = min(1, t / 0.2) if t < 0.85 else (1 - t) / 0.15
        shake = 1.2 * wave(t, 0, 14) * (k if t > 0.2 else 0)
        p = idle(0)
        p.update({"arm_r": (0, 0, 0, -108 * k, -24 * k, 5), "fore_r": (0, 0, 0, -10 - 74 * k, 0, 0), "head": (0, 0, 0, -10 * k, shake, shake), "chest": (0, 0, 0, -7 * k, 0, 0)})
        return p

    def point(t):
        k = math.sin(math.pi * min(1, t * 1.25)) if t < 0.8 else 0
        k = min(1, 1.5 * k)
        p = idle(0)
        p.update({"arm_r": (0, 0, 0, -92 * k, 0, 5), "fore_r": (0, 0, 0, -10 + 6 * k, 0, 0), "chest": (0, 0, 0, 10 * k, -16 * k, 0), "head": (0, 0, 0, 0, 14 * k, 0)})
        return p

    def stamp(t):
        k = math.sin(math.pi * min(1, t / 0.5)) if t < 0.5 else 0
        hit = math.exp(-abs(t - 0.52) * 18)
        p = idle(0)
        p.update({"leg_r": (0, 9 * k, 0, -34 * k, 0, 0), "hips": (0, 2 * k - 2.4 * hit, 0, 0, 0, 5 * k), "arm_r": (0, 0, 0, -30 * k, 0, 24 * k)})
        return p

    def scandal(t):
        # désobéi ! la vapeur lui sort des oreilles, la poitrine s'ouvre
        k = min(1, t / 0.12) if t < 0.9 else (1 - t) / 0.1
        shake = 2 * wave(t, 0, 18) * k
        return {"chest": (shake * 0.4, 0, 0, -12 * k, 0, 0), "head": (0, 2 * k, 0, -22 * k, 2 * shake, 2 * shake), "cap": (0, 7 * k + shake, 0, 0, 0, 5 * shake), "door_l": (0, 0, 0, 0, 128 * k, 0),
                "door_r": (0, 0, 0, 0, -128 * k, 0), "arm_l": (0, 0, 0, -30 * k, 0, -58 * k), "arm_r": (0, 0, 0, -30 * k, 0, 58 * k), "fore_l": (0, 0, 0, -60, 0, 0), "fore_r": (0, 0, 0, -50 * k, 0, 0)}

    def retire(t):
        # il ôte sa casquette, et salue
        k = min(1, t / 0.35)
        bow = math.sin(math.pi * min(1, max(0, t - 0.4) / 0.5))
        return {"chest": (0, 0, 0, 24 * bow, 0, 0), "head": (0, 0, 0, 16 * bow, 0, 0), "arm_r": (0, 0, 0, -150 * k + 70 * bow, 0, 10), "fore_r": (0, 0, 0, -50 * k, 0, 0), "cap": (6 * k, 3 * k, 6 * k, 0, 0, -20 * k),
                "arm_l": (0, 0, 0, 0, 0, -6), "door_l": (0, 0, 0, 0, 0, 0)}
    m.anim(60, sleep), m.anim(60, idle), m.anim(30, walk), m.anim(40, whistle), m.anim(36, point), m.anim(26, stamp), m.anim(50, scandal), m.anim(90, retire)
    return m, {"foreman": None}


def ball(m, bone, x, y, z, r, material, band=None):
    """Une sphère de pixels : quatre pavés croisés."""
    a, b = r, r * 0.62
    for w, h, d in ((a, b, b), (b, a, b), (b, b, a), (r * 0.84, r * 0.84, r * 0.5), (r * 0.5, r * 0.84, r * 0.84), (r * 0.84, r * 0.5, r * 0.84)):
        m.box(bone, x - w, y - h, z - d, 2 * w, 2 * h, 2 * d, material)
    if band:
        m.box(bone, x - r - 0.4, y - 1, z - b, 2 * r + 0.8, 2, 2 * b, band).box(bone, x - b, y - 1, z - r - 0.4, 2 * b, 2, 2 * r + 0.8, band)


# Les planètes : { rayon de l'orbite, rayon du globe (blocs), matière, liseré, anneau, lune }. Affichées deux fois plus
# grandes : 8 pixels par bloc. Le bras part du centre ; le moteur fait tourner l'ensemble (automatic_rotate).
PLANETS = ((4.4, 0.55, "copper", None, 0, 0), (6.2, 0.8, "opal", None, 0, 0), (8, 0.95, "blue", None, 0, 1), (9.6, 0.7, "red", None, 0, 0),
           (11.6, 1.6, "brass", "red", 0, 1), (13.4, 1.1, "sand", None, 1, 0))


def planet(i):
    orbit, size, stuff, band, ring, moon = PLANETS[i]

    def make():
        def bright(*pal):
            return stain(*pal)
        m = Model("planet_%d" % (i + 1), {
            "arm": stain(*BRASS), "copper": bright("A8643A", "C07C4C", "D89866", "F0BC90"), "opal": bright("E8C880", "F6DC9C", "FFECC0", "FFFAE8"), "blue": bright("2666B8", "3C84D4", "5CA4EC", "A4D4FF"),
            "red": bright("A03828", "BC4C36", "D86850", "F49A80"), "brass": lambda n: mt.beds(n, ["B8863A", "CFA252", "E2BC6E", "F8E0A0"]), "sand": bright("4A8674", "5E9C88", "78B8A4", "A8DCCB"),
            "dim": stain("4A3A26", "58452C", "665036", "7A6244"), "dimarm": stain("4E3A1E", "5E4826", "6E5630", "82683C")}, 256)
        R, r = orbit * 8, size * 8
        m.bone("arm", (0, 0, 0)).box("arm", 0, -0.6, -0.6, R - r, 1.2, 1.2, "arm").box("arm", -1.6, -1.6, -1.6, 3.2, 3.2, 3.2, "arm")
        m.bone("globe", (R, 0, 0), "arm")
        ball(m, "globe", R, 0, 0, r, stuff, band)
        if ring:
            for k in range(4):
                a, b = ((1, 0), (0, 1), (-1, 0), (0, -1))[k]
                w = r * 1.9
                m.box("globe", R + (a * w - 1.6 if a else -w * 0.75), -0.5, b * w - 1.6 if b else -w * 0.75, 3.2 if a else w * 1.5, 1, 3.2 if b else w * 1.5, "arm")
        if moon:
            m.bone("moon", (R, 0, 0), "globe").box("moon", R + r + 3, 1, -1.2, 2.4, 2.4, 2.4, "opal").box("moon", R + r - 1, 1.9, -0.3, 4.4, 0.6, 0.6, "arm")
        m.anim(240, lambda t: {"globe": (0, 0, 0, 0, 360 * t, 14 if ring else 0), "moon": (0, 0, 0, 0, 720 * t, 0)} if moon else {"globe": (0, 0, 0, 0, 360 * t, 14 if ring else 0)})
        dim = {k: "dim" for k in ("copper", "opal", "blue", "red", "brass", "sand")}
        dim["arm"] = "dimarm"
        return m, {"planet_%d" % (i + 1): None, "planet_%d_dim" % (i + 1): dim}
    return make


def clock_hand(name, length, width):
    """Aiguille : axe à l'origine, pointe vers +y, face vers +z. Huit pixels par bloc."""
    def make():
        m = Model(name, {"iron": stain(*IRON), "brass": stain(*BRASS), "eye": stain(*AMBER)}, 256)
        L, w = length * 8, width * 8
        m.bone("hand", (0, 0, 0)).box("hand", -w / 2, -L * 0.18, -1, w, L * 0.8, 2, "iron").box("hand", -w * 0.28, -L * 0.16, 1, w * 0.56, L * 0.76, 0.8, "brass")
        for k in range(5):  # la pique : un losange, puis la pointe
            y, s = L * (0.62 + 0.05 * k), (1.6, 2.6, 3.0, 2.2, 1.2)[k]
            m.box("hand", -w * s / 2, y, -1, w * s, L * 0.05, 2, "iron")
            if 0 < k < 4:
                m.box("hand", -w * s * 0.3, y, 1, w * s * 0.6, L * 0.05, 0.8, "eye")
        m.box("hand", -w * 0.35, L * 0.87, -1, w * 0.7, L * 0.13, 2, "iron")
        m.box("hand", -w * 1.1, -w * 1.1, -1.4, w * 2.2, w * 2.2, 2.8, "iron").box("hand", -w * 0.7, -w * 0.7, 1.4, w * 1.4, w * 1.4, 1, "brass").box("hand", -w * 0.9, -L * 0.24, -1, w * 1.8, L * 0.07, 2, "iron")
        m.anim(1, lambda t: {})
        return m, {name: None}
    return make


def clock_gear():
    """Roue dentée de six blocs de rayon, qui tourne dans son plan (x, y). Huit pixels par bloc ; douze secteurs, six rayons : un sixième
    de tour suffit à boucler."""
    m = Model("clock_gear", {"iron": stain(*IRON), "brass": stain(*BRASS), "copper": stain(*COPPER), "eye": stain(*AMBER)}, 256)
    m.bone("hub", (0, 0, 0)).box("hub", -8, -8, -5, 16, 16, 10, "brass").box("hub", -4, -4, -7, 8, 8, 14, "eye")
    for i in range(12):
        n = "s%d" % i
        m.bone(n, (0, 0, 0), "hub").box(n, -12, 36, -3, 24, 7, 6, "copper").box(n, -11.5, 33, -4, 23, 3.5, 8, "brass").box(n, -4.5, 42, -3, 9, 7, 6, "brass")
        if i % 2 == 0:
            m.box(n, -2.5, 6, -2, 5, 28, 4, "copper")
    m.anim(120, lambda t: dict({"hub": (0, 0, 0, 0, 0, 60 * t)}, **{"s%d" % i: (0, 0, 0, 0, 0, 30 * i) for i in range(12)}))
    return m, {"clock_gear": None}


def fair_pole():
    """Mât de manège : une barre torsadée, et un siège (os « seat ») qui monte et descend. Deux animations, en opposition."""
    m = Model("fair_pole", {"brass": lambda n: mt.beds(n, ["9A7236", "B8863A", "CFA252", "EBCB82"], 4), "red": stain("8E2A20", "A83828", "C04C38", "DC7058")})
    m.bone("pole", (0, 0, 0)).box("pole", -0.8, 0, -0.8, 1.6, 112, 1.6, "brass").box("pole", -2, 0, -2, 4, 2, 4, "red")
    m.bone("seat", (0, 0, 0)).box("seat", -1.6, 14, -1.6, 3.2, 3, 3.2, "red")
    for phase in (0, 0.5):
        m.anim(60, lambda t, phase=phase: {"seat": (0, 5 * wave(t, phase), 0)})
    return m, {"fair_pole": None}


def cloak():
    """Cape portée (3d_armor) : le tronc de la peau de Minecraft, dos et flancs surtout."""
    ash = Model.material("cloak", lambda n: mt.strands(n, ["2C2832", "413C48", "58535E", "716C78"]))
    clear, ember = (0, 0, 0, 0), (255, 174, 72, 255)

    def worn(x, y):
        if 16 <= x < 40 and 16 <= y < 32:  # tronc
            if y < 20:
                return ash[y % 16][x % 16] + (255,) if 20 <= x < 28 else clear
            front = 20 <= x < 28
            if front and 22 <= x < 26:
                return ember if y == 20 and x in (23, 24) else clear
            return clear if y == 31 and x % 3 == 0 else ash[y % 16][x % 16] + (255,)
        if 40 <= x < 56 and 20 <= y < 26 or 44 <= x < 48 and 16 <= y < 20:  # épaules
            return ash[y % 16][x % 16] + (255,)
        return clear
    shown = [[worn(32 + x - 4, 20 + y - 8) if 4 <= x < 12 and 8 <= y < 20 else clear for x in range(16)] for y in range(32)]
    return {"ash_cloak_worn": [[worn(x, y) for x in range(64)] for y in range(32)], "ash_cloak_worn_preview": shown}


def boots():
    """Bottes portées (3d_armor) : la peau de jambe de Minecraft, 64 x 32, et l'image d'aperçu."""
    leather, wax = Model.material("boots", stain("5C4428", "6C5232", "7A5E3A", "8A6C44")), Model.material(
        "wax", stain("7FA590", "9CC4AC", "BFE0CB", "D6EEDC"))
    clear = (0, 0, 0, 0)

    def rows(w, h, inside):
        return [[(leather if inside(x, y) == 1 else wax)[y % 16][x % 16] + (255,) if inside(x, y) else clear for x in range(w)]
                for y in range(h)]
    worn = rows(64, 32, lambda x, y: (2 if y >= 30 or (y == 29 and x % 3 == 0) else 1 if y >= 25 else 0) if x < 16 and y >= 20
                else 2 if 8 <= x < 12 and 16 <= y < 20 else 0)
    preview = rows(16, 32, lambda x, y: (2 if y >= 30 else 1 if y >= 26 else 0) if 4 <= x < 12 else 0)
    # casque-crâne : la tête de Minecraft occupe (0, 0) à (32, 16), la face est en (8, 8)
    bone = Model.material("helmet", stain("C6BB9C", "D2C8AB", "DED5BC", "EAE3CF"))
    dark = (47, 52, 64, 255)

    def helm(x, y):
        if not (y < 16 and x < 32 and (y >= 8 or 8 <= x < 24)) or 16 <= x < 24 and y < 8:
            return clear
        if 8 <= x < 16 and y >= 11 and (x in (9, 10, 13, 14) and y < 14 or y == 15 and x % 2):
            return clear if y == 15 else dark
        return bone[y % 16][x % 16] + (255,)
    helmet = [[helm(x, y) for x in range(64)] for y in range(32)]
    shown = [[helm(x - 4 + 8, y + 8) if 4 <= x < 12 and y < 8 else clear for x in range(16)] for y in range(32)]
    return {"boots_waxed_worn": worn, "boots_waxed_worn_preview": preview, "helmet_skull_worn": helmet,
            "helmet_skull_worn_preview": shown}


def main():
    check, stale = "--check" in sys.argv, 0
    os.makedirs(os.path.join(ROOT, "models"), exist_ok=True)
    skins = dict(boots(), **cloak())
    for make in (shade_slug, steam_toad, one_eyed_wader, gall_wraith, lady_vitriol, skull_bearer, marrow_cruncher, bell_spine,
                 gravedigger, unfinished, unfinished_arm, glassblower, glass_scorpion, ash_dervish, thunder_worm, faceless_merchant,
                 riveter, filings_rat, number_seven, gardener, magnetar, foreman, clock_gear, fair_pole, clock_hand("hand_hour", 11.5, 0.9),
                 clock_hand("hand_minute", 17.5, 0.7), *(planet(i) for i in range(len(PLANETS)))):
        m, variants = make()
        m.layout()
        data, path = m.b3d(), os.path.join(ROOT, "models", "netheraddons_%s.b3d" % m.name)
        if check:
            if not os.path.exists(path) or open(path, "rb").read() != data:
                print("à refaire : " + os.path.relpath(path, ROOT))
                stale = 1
        else:
            open(path, "wb").write(data)
            print("%s : %d images, animations %s" % (m.name, m.length, " ".join("%d-%d" % (s, s + n) for s, n, _ in m.anims)))
        for name, swap in variants.items():
            skins[name] = m.paint(swap)
    for name, rows in skins.items():
        path = os.path.join(ROOT, "textures", "netheraddons_%s.png" % name)
        if not check:
            mt.png(path, rows)
        elif not os.path.exists(path) or mt.pixels(path) != b"".join(b"\0" + bytes(v for p in r for v in p) for r in mt.full(rows)):
            print("à refaire : " + os.path.relpath(path, ROOT))
            stale = 1
    sys.exit(stale)


if __name__ == "__main__":
    main()
