#!/usr/bin/env python3
"""Fabrique les sons (sounds/*.ogg), entièrement par synthèse : aucun enregistrement tiers.

Il faut numpy et soundfile :  make sons   les installe dans .run/venv, à l'écart du système.
Mono, 22 kHz, pas de pic : chaque son est ramené au niveau donné dans sa recette.
"""
import os, sys, zlib
import numpy as np
import soundfile as sf

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RATE = 22050


class Synth:
    def __init__(self, name):
        self.r = np.random.default_rng(zlib.crc32(name.encode()))

    def t(self, seconds):
        return np.arange(int(seconds * RATE)) / RATE

    def noise(self, seconds, low, high):
        """Bruit filtré entre deux fréquences, bords doux."""
        n = int(seconds * RATE)
        spec = np.fft.rfft(self.r.standard_normal(n))
        f = np.fft.rfftfreq(n, 1 / RATE)
        spec *= 1 / (1 + (low / np.maximum(f, 1)) ** 6) / (1 + (f / high) ** 6)
        out = np.fft.irfft(spec, n)
        return out / (np.abs(out).max() + 1e-9)

    def tone(self, seconds, freq, harmonics=(1,)):
        """freq : nombre ou courbe"""
        f = np.broadcast_to(np.asarray(freq, float), (int(seconds * RATE),))
        phase = 2 * np.pi * np.cumsum(f) / RATE
        return sum(a * np.sin((k + 1) * phase) for k, a in enumerate(harmonics))

    def env(self, seconds, attack, release, hold=1.0):
        t = self.t(seconds)
        return np.minimum(1, t / attack) * np.minimum(1, np.maximum(0, (seconds - t) / release)) ** hold

    def blob(self, freq, seconds=0.09):
        """Une bulle : note brève qui monte."""
        t = self.t(seconds)
        return self.tone(seconds, freq * (1 + 1.6 * t / seconds)) * np.exp(-t * 34) * np.minimum(1, t / 0.004)

    def scatter(self, seconds, make, count, bias=1.0):
        """Répand de petits sons dans la durée ; bias > 1 : de plus en plus serrés."""
        out = np.zeros(int(seconds * RATE))
        for _ in range(count):
            s = make()
            at = int(self.r.random() ** (1 / bias) * max(1, len(out) - len(s)))
            out[at:at + len(s)] += s[:len(out) - at]
        return out


def geyser_boil(s):
    b = s.scatter(3, lambda: s.blob(s.r.uniform(110, 420), s.r.uniform(0.05, 0.13)) * s.r.uniform(0.3, 1), 110, 1.8)
    return b + 0.25 * s.noise(3, 60, 300) * np.linspace(0.2, 1, 3 * RATE), 0.7


def geyser_jet(s):
    d = 2.8
    body = s.noise(d, 300, 5200) * s.env(d, 0.05, 1.4, 1.4) + 0.8 * s.noise(d, 40, 260) * s.env(d, 0.02, 1.2, 1.2)
    thump = s.tone(d, 62 * np.exp(-6 * s.t(d)) + 34) * np.exp(-7 * s.t(d))
    return body + 1.3 * thump, 0.85


def hiss(s):
    return s.noise(1.6, 2400, 7600) * s.env(1.6, 0.12, 1.2, 1.6), 0.5


def reed(s):
    d = 2.2
    f = 392 * (1 + 0.012 * np.sin(2 * np.pi * 4.5 * s.t(d)) + 0.04 * np.sin(2 * np.pi * 0.4 * s.t(d)))
    return (0.6 * s.tone(d, f, (1, 0.15)) + 0.5 * s.noise(d, 700, 2600)) * s.env(d, 0.7, 1.1), 0.45


def flute(s):
    """La 440 à hauteur 1 : la Gueule de travertin et l'Orgue jouent en changeant la hauteur."""
    d = 1.5
    t = s.t(d)
    vibrato = 1 + 0.006 * np.sin(2 * np.pi * 5 * t) * np.minimum(1, t / 0.5)
    chiff = s.noise(d, 900, 4200) * (0.5 * np.exp(-t * 22) + 0.05)
    return (s.tone(d, 440 * vibrato, (1, 0.34, 0.1, 0.05)) + chiff) * s.env(d, 0.05, 0.9, 1.5), 0.7


def croak(s):
    d = 0.7
    t = s.t(d)
    pulse = np.maximum(0, np.sin(2 * np.pi * 27 * t)) ** 3
    return (s.tone(d, 118 - 22 * t, (1, 0.7, 0.5, 0.35, 0.2)) * pulse + 0.15 * s.noise(d, 200, 1200) * pulse) * s.env(d, 0.05, 0.25), 0.7


def inflate(s):
    d = 1.25
    t = s.t(d)
    return (s.tone(d, 90 + 230 * (t / d) ** 2, (1, 0.5, 0.25)) * (0.6 + 0.4 * np.sin(2 * np.pi * (9 + 14 * t) * t))
            + 0.6 * s.noise(d, 500, 2500) * (t / d)) * s.env(d, 0.15, 0.05), 0.7


def wader(s):
    d = 0.9
    t = s.t(d)
    f = 620 - 260 * np.minimum(1, t / 0.5) + 30 * np.sin(2 * np.pi * 21 * t)
    return (s.tone(d, f, (1, 0.6, 0.45, 0.3, 0.2)) + 0.3 * s.noise(d, 900, 3800)) * s.env(d, 0.03, 0.5), 0.6


def whisper(s):
    d = 1.8
    t = s.t(d)
    syllables = 0.35 + 0.65 * np.maximum(0, np.sin(2 * np.pi * 3.1 * t + 1.3 * np.sin(5 * t))) ** 2
    return (s.noise(d, 900, 2300) + 0.6 * s.noise(d, 2800, 5200)) * syllables * s.env(d, 0.3, 0.8), 0.45


def squish(s):
    d = 0.45
    t = s.t(d)
    return s.noise(d, 180, 1100) * np.exp(-t * 11) + s.scatter(d, lambda: s.blob(s.r.uniform(160, 420), 0.06), 9), 0.55


def plop(s):
    d = 0.35
    return np.pad(s.blob(170, 0.22), (0, int(d * RATE) - int(0.22 * RATE))) + 0.3 * s.noise(d, 300, 1800) * np.exp(-s.t(d) * 26), 0.65


def sparks(s):
    return s.scatter(1.4, lambda: s.noise(0.02, 1500, 8000) * np.exp(-s.t(0.02) * 260) * s.r.uniform(0.3, 1), 60, 1.6), 0.55


def valve(s):
    d = 0.9
    t = s.t(d)
    squeak = s.tone(d, 720 + 180 * np.sin(2 * np.pi * 2.3 * t), (1, 0.5, 0.3)) * (0.5 + 0.5 * np.sin(2 * np.pi * 38 * t)) * s.env(d, 0.1, 0.5)
    return 0.6 * squeak + 0.6 * s.noise(d, 300, 1500) * s.env(d, 0.05, 0.4), 0.5


def drain(s):
    d = 3.2
    t = s.t(d)
    gurgle = s.scatter(d, lambda: s.blob(s.r.uniform(80, 260), 0.14), 70)
    return s.noise(d, 120, 900) * (0.5 + 0.5 * np.sin(2 * np.pi * (3 + 2 * t) * t)) * s.env(d, 0.4, 1) + 0.8 * gurgle, 0.7


def seal(s):
    """Une dalle qui cède : pierre qui racle, puis un coup sourd."""
    d = 1.8
    t = s.t(d)
    grind = s.noise(d, 90, 900) * (0.6 + 0.4 * np.sin(2 * np.pi * 17 * t)) * np.where(t < 1.25, np.minimum(1, t / 0.2), np.exp(-(t - 1.25) * 14))
    hit = np.where(t > 1.25, np.sin(2 * np.pi * 52 * (t - 1.25)) * np.exp(-(t - 1.25) * 9), 0)
    return 0.7 * grind + 1.2 * hit, 0.8


def lady(s):
    """Sa voix : un gargouillis très grave qui monte, avec le tintement de son verre."""
    d = 2.4
    t = s.t(d)
    f = 70 + 46 * np.sin(np.pi * t / d) ** 2 + 5 * np.sin(2 * np.pi * 6.5 * t)
    throat = s.tone(d, f, (1, 0.8, 0.6, 0.45, 0.3, 0.2)) * (0.55 + 0.45 * np.sin(2 * np.pi * 11 * t) ** 2)
    glass = (s.tone(d, 1240) + 0.6 * s.tone(d, 1873)) * np.exp(-t * 2.2) * 0.16
    return (throat + 0.8 * s.scatter(d, lambda: s.blob(s.r.uniform(90, 300), 0.12), 40)) * s.env(d, 0.25, 0.9) + glass, 0.85


def bone_clack(s):
    d = 0.3
    t = s.t(d)
    return (s.tone(d, 840, (1, 0.4)) + 0.7 * s.tone(d, 1310)) * np.exp(-t * 42) + 0.5 * s.noise(d, 700, 4200) * np.exp(-t * 90), 0.6


def bone_wind(s):
    """Le vent dans les os : trois souffles accordés, très lents."""
    d = 6
    t = s.t(d)
    out = 0.3 * s.noise(d, 120, 700)
    for f, ph in ((147, 0), (220, 1.7), (294, 3.1)):
        out = out + 0.3 * s.tone(d, f * (1 + 0.006 * np.sin(2 * np.pi * 0.7 * t + ph)), (1, 0.2)) * np.maximum(0, np.sin(2 * np.pi * t / d * 1.5 + ph)) ** 2
    return out * s.env(d, 1.8, 2.4), 0.5


def bone_note(s):
    """La 440 à hauteur 1 : une côte frappée, comme un grand marimba."""
    d = 1.6
    t = s.t(d)
    return s.tone(d, 440) * np.exp(-t * 4) + 0.35 * s.tone(d, 1754) * np.exp(-t * 13) + 0.3 * s.noise(d, 900, 4000) * np.exp(-t * 120), 0.75


def great_bell(s):
    d = 5
    t = s.t(d)
    out = sum(a * s.tone(d, f) * np.exp(-t * k) for f, a, k in ((82, 1, 0.5), (164, 0.8, 0.8), (196, 0.6, 1), (246, 0.5, 1.3), (330, 0.4, 1.8), (492, 0.25, 2.6)))
    return out * np.minimum(1, t / 0.004) * s.env(d, 0.004, 1), 0.85


def small_bell(s):
    d = 1.4
    t = s.t(d)
    hits = sum(np.where(t > at, np.exp(-(t - at) * 7) * (np.sin(2 * np.pi * 620 * (t - at)) + 0.5 * np.sin(2 * np.pi * 1505 * (t - at))), 0) for at in (0, 0.22, 0.44))
    return hits, 0.65


def growl(s):
    d = 1.1
    t = s.t(d)
    return (s.tone(d, 74 + 12 * np.sin(2 * np.pi * 1.3 * t), (1, 0.8, 0.6, 0.5, 0.3)) * (0.6 + 0.4 * np.sin(2 * np.pi * 24 * t)) + 0.4 * s.noise(d, 150, 900)) * s.env(d, 0.12, 0.5), 0.6


def chitter(s):
    return s.scatter(0.8, lambda: s.noise(0.025, 1800, 6000) * np.exp(-s.t(0.025) * 160), 22), 0.5


def shovel(s):
    d = 0.8
    t = s.t(d)
    return s.noise(d, 300, 2600) * np.exp(-t * 6) * np.minimum(1, t / 0.08) + 0.6 * s.noise(d, 90, 400) * np.exp(-t * 14), 0.55


def titan(s):
    """La voix de L'Inachevé : un souffle de caverne, des os qui grincent."""
    d = 3
    t = s.t(d)
    f = 48 + 16 * np.sin(np.pi * t / d)
    voice = s.tone(d, f, (1, 0.9, 0.7, 0.5, 0.4, 0.3)) * (0.7 + 0.3 * np.sin(2 * np.pi * 8 * t))
    return (voice + 0.7 * s.noise(d, 60, 420) + 0.35 * s.scatter(d, lambda: s.noise(0.05, 500, 2200) * np.exp(-s.t(0.05) * 70), 26)) * s.env(d, 0.4, 1.2), 0.85


def glass_note(s):
    """Un verre que l'on frotte : partiels inharmoniques, longue traîne."""
    d = 2
    t = s.t(d)
    out = sum(a * s.tone(d, f * (1 + 0.0015 * np.sin(2 * np.pi * 5 * t))) * np.exp(-t * k) for f, a, k in (
        (784, 1, 1.8), (1571, 0.4, 2.6), (2113, 0.35, 3.4), (3390, 0.18, 5)))
    return out * np.minimum(1, t / 0.012), 0.6


def glass_open(s):
    """Le verre qui s'ouvre : une montée de tintements, puis une pluie d'éclats."""
    d = 2.2
    t = s.t(d)
    rise = sum(np.where(t > k * 0.09, np.exp(-(t - k * 0.09) * 4) * np.sin(2 * np.pi * f * (t - k * 0.09)), 0)
               for k, f in enumerate((523, 659, 784, 988, 1175, 1568)))
    return rise + 0.5 * s.scatter(d, lambda: s.tone(0.08, s.r.uniform(1800, 4600)) * np.exp(-s.t(0.08) * 50), 46, 0.8), 0.7


def blower(s):
    """La voix du Souffleur : un souffle dans un long tube de verre."""
    d = 2.6
    t = s.t(d)
    f = 146 + 30 * np.sin(np.pi * t / d) + 3 * np.sin(2 * np.pi * 5.5 * t)
    tube = s.tone(d, f, (1, 0.2, 0.6, 0.12, 0.35, 0.08, 0.2)) * (0.75 + 0.25 * np.sin(2 * np.pi * 5.5 * t))
    return (tube + 0.5 * s.noise(d, 250, 2400)) * s.env(d, 0.35, 1) + 0.14 * s.tone(d, 1568) * np.exp(-t * 1.4), 0.8


def storm(s):
    """Rafales de cendre : trois souffles qui se croisent, du sable qui crépite."""
    d = 6
    t = s.t(d)
    low = s.noise(d, 70, 420) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.5 * t))
    high = s.noise(d, 600, 2600) * (0.35 + 0.35 * np.sin(2 * np.pi * 0.33 * t + 2) ** 2)
    return (low + 0.7 * high + 0.15 * s.scatter(d, lambda: s.noise(0.01, 3000, 8000), 300)) * s.env(d, 1.2, 1.6), 0.65


def storm_far(s):
    d = 5
    t = s.t(d)
    return (s.noise(d, 30, 160) + 0.6 * s.tone(d, 41 + 6 * np.sin(2 * np.pi * 0.4 * t), (1, 0.6, 0.4))) * s.env(d, 2, 2), 0.8


def quake(s):
    """Le ver sous le sable : un roulement court, avec le crissement du verre."""
    d = 1.6
    t = s.t(d)
    roll = s.noise(d, 28, 190) * (0.6 + 0.4 * np.sin(2 * np.pi * 9 * t))
    return (roll + 0.25 * s.noise(d, 900, 3200) * (0.5 + 0.5 * np.sin(2 * np.pi * 21 * t))) * s.env(d, 0.3, 0.6), 0.8


def whirl(s):
    d = 1.6
    t = s.t(d)
    return s.noise(d, 350, 2200) * (0.45 + 0.55 * np.sin(2 * np.pi * 4.5 * t) ** 2) * s.env(d, 0.2, 0.5), 0.5


def machine(s):
    """La grande machine, au loin : un battement lourd à quatre temps, un souffle qui le suit."""
    d = 5
    t = s.t(d)
    out = 0.25 * s.noise(d, 40, 240) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.8 * t))
    for k in range(6):
        at = 0.3 + k * 0.75
        hit = np.where(t > at, t - at, 0)
        out = out + np.where(t > at, (1 if k % 2 == 0 else 0.55) * np.sin(2 * np.pi * (58 if k % 2 == 0 else 74) * hit) * np.exp(-hit * 7), 0)
    return (out + 0.12 * s.noise(d, 700, 2200) * np.maximum(0, np.sin(2 * np.pi * t / 1.5)) ** 6) * s.env(d, 0.8, 1.4), 0.75


def clank(s):
    d = 0.8
    t = s.t(d)
    ring = sum(a * s.tone(d, f) * np.exp(-t * k) for f, a, k in ((412, 1, 9), (1093, 0.7, 13), (1741, 0.5, 18), (2688, 0.3, 26)))
    return ring + 0.6 * s.noise(d, 600, 5000) * np.exp(-t * 70), 0.65


def tock(s):
    """Un seul battement ; la hauteur alterne tic et tac."""
    d = 0.32
    t = s.t(d)
    return s.noise(d, 900, 4200) * np.exp(-t * 95) + 0.8 * s.tone(d, 640) * np.exp(-t * 38) + 0.6 * s.tone(d, 188) * np.exp(-t * 22), 0.6


def winding(s):
    """Un ressort que l'on remonte : des cliquets de plus en plus serrés, et le métal qui se tend."""
    d = 1.9
    t = s.t(d)
    out = np.zeros(len(t))
    at, gap = 0.02, 0.16
    while at < 1.65:
        hit = np.where(t > at, t - at, 1)
        out += np.where(t > at, np.exp(-hit * 90) * np.sin(2 * np.pi * (900 + 260 * at) * hit), 0)
        at, gap = at + gap, max(0.05, gap * 0.9)
    return out + 0.3 * s.noise(d, 900, 3800) * np.abs(out) + 0.22 * s.tone(d, 120 + 160 * t / d, (1, 0.6, 0.4)) * s.env(d, 0.4, 0.3), 0.65


def gate_open(s):
    """Une porte de service qui file dans le mur : rail, puis butée."""
    d = 1.1
    t = s.t(d)
    slide = s.noise(d, 260, 1700) * np.where(t < 0.75, np.minimum(1, t / 0.08), 0) * (0.7 + 0.3 * np.sin(2 * np.pi * 34 * t))
    hit = np.where(t > 0.75, np.exp(-(t - 0.75) * 16) * (np.sin(2 * np.pi * 92 * (t - 0.75)) + 0.5 * np.sin(2 * np.pi * 610 * (t - 0.75))), 0)
    return 0.6 * slide + hit, 0.65


def gate_shut(s):
    d = 1
    t = s.t(d)
    hit = np.where(t > 0.5, np.exp(-(t - 0.5) * 11) * (1.2 * np.sin(2 * np.pi * 66 * (t - 0.5)) + 0.6 * np.sin(2 * np.pi * 430 * (t - 0.5))), 0)
    return 0.5 * s.noise(d, 200, 1300) * np.where(t < 0.5, t / 0.5, 0) + hit, 0.7


def drawer(s):
    d = 0.5
    t = s.t(d)
    return s.noise(d, 400, 2600) * np.where(t < 0.28, np.minimum(1, t / 0.05), np.exp(-(t - 0.28) * 40)) + np.where(t > 0.28, np.sin(2 * np.pi * 210 * (t - 0.28)) * np.exp(-(t - 0.28) * 30), 0), 0.5


def punch(s):
    """La pointeuse : une dent qui perce le carton, une petite sonnerie."""
    d = 0.7
    t = s.t(d)
    return 1.1 * s.noise(d, 300, 3600) * np.exp(-t * 60) + s.tone(d, 130) * np.exp(-t * 30) + 0.3 * np.where(t > 0.09, s.tone(d, 2350) * np.exp(-(t - 0.09) * 9), 0), 0.7


def scrap(s):
    """Un automate qui tombe en morceaux."""
    d = 1.6
    return s.scatter(d, lambda: (lambda f: s.tone(0.18, f, (1, 0.5)) * np.exp(-s.t(0.18) * 28))(s.r.uniform(300, 2100)) * s.r.uniform(0.3, 1), 26, 0.6) \
        + 0.5 * s.noise(d, 200, 2400) * np.exp(-s.t(d) * 5), 0.65


def magnet(s):
    d = 0.9
    t = s.t(d)
    return s.tone(d, 64 + 40 * np.sin(np.pi * t / d), (1, 0.7, 0.5, 0.3)) * (0.6 + 0.4 * np.sin(2 * np.pi * 50 * t)) * s.env(d, 0.08, 0.5), 0.6


def whistle(s):
    """Le sifflet du contremaître : deux notes, la bille qui roule."""
    d = 1.15
    t = s.t(d)
    f = np.where(t < 0.28, 2150, 2480) * (1 + 0.035 * np.sign(np.sin(2 * np.pi * 34 * t)))
    gate = np.where((t > 0.25) & (t < 0.3), 0.15, 1)
    return (s.tone(d, f, (1, 0.3)) + 0.35 * s.noise(d, 1800, 6500)) * gate * s.env(d, 0.02, 0.2), 0.55


def foreman(s):
    """Sa voix : un haut-parleur au bout d'un long tuyau."""
    d = 1.8
    t = s.t(d)
    f = 104 + 22 * np.sign(np.sin(2 * np.pi * 3.2 * t)) + 8 * np.sin(2 * np.pi * 1.1 * t)
    syll = 0.35 + 0.65 * np.maximum(0, np.sin(2 * np.pi * 4.4 * t + np.sin(7 * t))) ** 0.7
    voice = np.clip(1.6 * s.tone(d, f, (1, 0.9, 0.8, 0.6, 0.5, 0.35, 0.3)) / 3, -0.6, 0.6)
    return (voice + 0.12 * s.noise(d, 500, 2600)) * syll * s.env(d, 0.04, 0.3), 0.7


def press(s):
    """Une presse : la chute, le choc, le métal qui sonne."""
    d = 1.3
    t = s.t(d)
    return 1.4 * np.sin(2 * np.pi * (48 + 40 * np.exp(-t * 18)) * t) * np.exp(-t * 7) + 0.8 * s.noise(d, 120, 2600) * np.exp(-t * 22) \
        + 0.3 * s.tone(d, 733, (1, 0.6)) * np.exp(-t * 6), 0.85


def barrel_organ(s):
    """Trois notes d'orgue de barbarie, toujours les mêmes ; la hauteur joue la suite de l'air."""
    d = 1.5
    t = s.t(d)
    out = np.zeros(len(t))
    for k, f in enumerate((523, 659, 784)):
        at = k * 0.36
        on = np.where((t > at) & (t < at + 0.52), np.minimum(1, (t - at) / 0.02) * np.minimum(1, np.maximum(0, at + 0.52 - t) / 0.12), 0)
        out += on * (s.tone(d, f * (1 + 0.004 * np.sin(2 * np.pi * 6 * t)), (1, 0.5, 0.35, 0.2, 0.12)) + 0.4 * s.tone(d, f / 2, (1, 0.4)))
    return out + 0.06 * s.noise(d, 700, 3000) * (np.abs(out) > 0.05), 0.6


SOUNDS = [machine, clank, tock, winding, gate_open, gate_shut, drawer, punch, scrap, magnet, whistle, foreman, press, barrel_organ, glass_note, glass_open, blower, storm, storm_far, quake, whirl, geyser_boil, geyser_jet, hiss, reed, flute, croak, inflate, wader, whisper, squish, plop, sparks, valve, drain, seal, lady,
          bone_clack, bone_wind, bone_note, great_bell, small_bell, growl, chitter, shovel, titan]


def main():
    os.makedirs(os.path.join(ROOT, "sounds"), exist_ok=True)
    only = sys.argv[1:]  # quelques noms : seulement ceux-là, les autres fichiers restent intacts
    for make in SOUNDS:
        name = make.__name__
        if only and name not in only:
            continue
        data, level = make(Synth(name))
        fade = min(len(data) // 2, int(0.01 * RATE))
        data[-fade:] *= np.linspace(1, 0, fade)
        data = data / np.abs(data).max() * level
        path = os.path.join(ROOT, "sounds", "netheraddons_%s.ogg" % name)
        sf.write(path, data, RATE, format="OGG", subtype="VORBIS")
        back, rate = sf.read(path)
        print("%-12s %.1f s  %5d octets  crête %.2f  moyenne %.3f" % (name, len(back) / rate, os.path.getsize(path),
                                                                 np.abs(back).max(), np.sqrt((back ** 2).mean())))


if __name__ == "__main__":
    sys.exit(main())
