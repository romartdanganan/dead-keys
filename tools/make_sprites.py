"""Draws the web edition's pixel art: enemies, base, gun, ability icons and maps.

Run from the project root:  python3 tools/make_sprites.py
Needs Pillow. Every shape is plain drawing code, so there are no borrowed images.
"""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "assets/art")
INK = (12, 9, 12, 255)
CLEAR = (0, 0, 0, 0)


def shade(c, f):
    """Lighter above 1.0, darker below. Coloured shadows go a little warm, like the hand drawn screens."""
    r, g, b = c[:3]
    if f < 1:
        warm = 1.0 if max(r, g, b) - min(r, g, b) < 24 else 0.92
        return (int(r * f), int(g * f), int(b * f * warm), 255)
    f -= 1
    return tuple(int(v + (255 - v) * f) for v in (r, g, b)) + (255,)


class Pad:
    """A small canvas with an outline pass, so every sprite gets the same black edge."""

    def __init__(self, w, h):
        self.im = Image.new("RGBA", (w, h), CLEAR)
        self.d = ImageDraw.Draw(self.im)

    def oval(self, cx, cy, rx, ry, c):
        self.d.ellipse([round(cx - rx), round(cy - ry), round(cx + rx), round(cy + ry)], fill=c)

    def ball(self, cx, cy, rx, ry, c):
        """An oval with a dark underside and a lit top left."""
        part = Pad(*self.im.size)
        part.oval(cx, cy, rx, ry, shade(c, 0.68))
        mask = part.im.copy()
        part.oval(cx - 0.6, cy - ry * 0.2, rx * 0.96, ry * 0.86, c)
        part.oval(cx - rx * 0.28, cy - ry * 0.45, rx * 0.5, ry * 0.36, shade(c, 1.16))
        self.im.paste(part.im, (0, 0), mask)

    def box(self, x, y, w, h, c):
        self.d.rectangle([round(x), round(y), round(x + w - 1), round(y + h - 1)], fill=c)

    def poly(self, pts, c):
        self.d.polygon([(round(x), round(y)) for x, y in pts], fill=c)

    def line(self, pts, c, w=1):
        self.d.line([(round(x), round(y)) for x, y in pts], fill=c, width=w)

    def dot(self, x, y, c):
        if 0 <= x < self.im.width and 0 <= y < self.im.height:
            self.im.putpixel((round(x), round(y)), c)

    def outline(self, c=INK):
        w, h = self.im.size
        a = self.im.getchannel("A").load()
        edge = []
        for y in range(h):
            for x in range(w):
                if a[x, y]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if 0 <= x + dx < w and 0 <= y + dy < h and a[x + dx, y + dy]:
                        edge.append((x, y))
                        break
        for p in edge:
            self.im.putpixel(p, c)
        return self


# ---------------------------------------------------------------- enemies
EYE = (252, 244, 196, 255)
PUPIL = (176, 28, 44, 255)
TOOTH = (250, 246, 226, 255)
MOUTH = (74, 20, 34, 255)


def eyes(p, x, y, gap, size, dead=False, angry=False):
    for i, ex in enumerate((x, x + gap)):
        s = size if i else size - 0.6
        if dead:
            for k in range(-2, 3):
                p.dot(ex + k, y + k, INK)
                p.dot(ex + k, y - k, INK)
            continue
        p.oval(ex, y, s + 1, s + 1, INK)
        p.oval(ex, y, s, s, EYE)
        p.box(ex + (1 if i else 0), y + (0 if i else -1), 2, 2, PUPIL)
        if angry:
            p.line([(ex - s - 1, y - s - (0 if i else -1)), (ex + s + 1, y - s - (-1 if i else 0))], INK, 2)


def stitches(p, x, y, n, c=INK):
    p.line([(x, y), (x + n * 2, y)], c)
    for i in range(n):
        p.dot(x + 1 + i * 2, y - 1, c)
        p.dot(x + 1 + i * 2, y + 1, c)


def cat(t, skin, cloth, dead=False, look="walker"):
    """Upright zombie cat facing right. t is the walk phase, 0 to 1."""
    p = Pad(48, 48)
    s, co = math.sin(t * math.tau), math.cos(t * math.tau)
    # lowest when both feet are down, highest as one passes the other
    bob = abs(s) * 2
    sway = s * 1.2
    dark = shade(skin, 0.7)
    by = 32 - bob
    # tail
    p.line([(15, by + 5), (9, by + 3 + s * 2), (6, by - 3 + s * 3), (8, by - 8 + s * 2)], dark, 3)
    # legs and feet
    for sign, c in ((-1, dark), (1, skin)):
        lx = 21 + sign + co * sign * 5
        lift = max(0, -s * sign) * 3.5
        p.box(lx - 2, by + 5, 5, 8 - lift + bob, c)
        if look == "walker":
            p.box(lx - 2, by + 5, 5, 4, shade(cloth, 0.8 if sign > 0 else 0.62))
        p.box(lx - 2, 43 - lift, 7, 3, shade(c, 0.9))
    # far arm, body, near arm
    p.box(27, by - 4 + s, 14, 4, dark)
    p.ball(22, by, 8, 8, cloth)
    if look == "walker":
        p.poly([(15, by + 4), (28, by + 4), (27, by + 8), (16, by + 8)], shade(cloth, 0.8))
        p.box(23, by - 5, 1, 9, shade(cloth, 1.35))
        # torn shirt with ribs behind it
        p.box(15, by - 1, 6, 6, MOUTH)
        p.box(16, by, 4, 1, TOOTH)
        p.box(16, by + 3, 4, 1, TOOTH)
    if look == "medic":
        p.box(16, by, 6, 2, (46, 158, 104, 255))
        p.box(18, by - 2, 2, 6, (46, 158, 104, 255))
    if look == "commander":
        for i in range(3):
            p.box(26, by - 4 + i * 4, 2, 2, (246, 204, 84, 255))
        p.box(16, by + 4, 13, 2, shade(cloth, 0.55))
    # the head's shadow on the chest
    p.box(17, by - 7, 11, 3, shade(cloth, 0.68))
    # head
    hx, hy = 24 + sway * 0.5, 17 - bob * 0.8
    p.poly([(hx - 11, hy - 3), (hx - 11, hy - 14), (hx - 3, hy - 8)], dark)
    p.poly([(hx + 2, hy - 8), (hx + 9, hy - 14), (hx + 11, hy - 3)], skin)
    p.poly([(hx + 5, hy - 8), (hx + 8, hy - 11), (hx + 9, hy - 5)], (206, 122, 128, 255))
    p.box(hx - 12, hy - 10, 4, 2, CLEAR)
    p.ball(hx, hy, 13, 10, skin)
    for i in range(3):
        p.box(hx - 4 + i * 4, hy - 9, 2, 4 - (i % 2), dark)
    p.box(hx - 12, hy + 1, 4, 1, dark)
    p.box(hx - 12, hy + 4, 3, 1, dark)
    p.oval(hx + 6, hy + 5, 5.5, 3.6, shade(skin, 1.3))
    gape = 2 + (1 if s > 0 else 0)
    p.box(hx + 3, hy + 6, 8, gape, MOUTH)
    p.box(hx + 4, hy + 6, 1, 2, TOOTH)
    p.box(hx + 9, hy + 6, 1, 2, TOOTH)
    eyes(p, hx - 1, hy - 2, 9, 3.2, dead)
    p.box(hx + 6, hy + 3, 3, 2, (206, 96, 112, 255))
    stitches(p, hx - 10, hy - 5, 2)
    if look == "walker":
        # rot, in the same olive as the hands on the home screen
        for rx, ry, rw, rh in ((-9, 4, 3, 2), (-2, 6, 2, 2), (-6, -8, 2, 2)):
            p.box(hx + rx, hy + ry, rw, rh, shade(skin, 0.72))
    if look == "medic":
        p.box(hx - 8, hy - 12, 16, 5, (244, 248, 246, 255))
        p.box(hx - 9, hy - 8, 18, 2, (206, 220, 216, 255))
        p.box(hx - 1, hy - 12, 2, 5, (46, 158, 104, 255))
        p.box(hx - 3, hy - 10, 6, 1, (46, 158, 104, 255))
    if look == "commander":
        p.poly([(hx - 12, hy - 8), (hx - 14, hy - 13), (hx + 13, hy - 13), (hx + 11, hy - 8)], shade(cloth, 0.85))
        p.box(hx - 11, hy - 10, 23, 3, shade(cloth, 0.5))
        p.box(hx - 1, hy - 12, 4, 4, (246, 204, 84, 255))
        p.box(hx + 2, hy - 7, 13, 2, INK)
    # near arm reaches forward, the shamble
    ay = by + 1 - s
    p.box(25, ay - 1, 12, 7, INK)
    p.box(24, ay, 13, 5, shade(cloth, 1.05))
    p.box(35, ay - 1, 5, 6, shade(skin, 1.1))
    p.dot(40, ay, TOOTH)
    p.dot(40, ay + 2, TOOTH)
    p.dot(40, ay + 4, TOOTH)
    if look == "commander":
        p.poly([(39, ay + 1), (46, ay - 4), (46, ay + 8)], (236, 232, 220, 255))
        p.box(37, ay, 3, 4, (188, 48, 60, 255))
    return p.outline().im


def dog(t, skin, dead=False):
    """Low zombie dog at a gallop, facing right."""
    p = Pad(48, 48)
    a = t * math.tau
    lift = max(0, math.sin(a)) * 4
    dark = shade(skin, 0.68)
    y = 32 - lift
    # legs swing in pairs
    for x, ph, c in ((13, 0.4, dark), (31, 2.2, dark), (16, 0, skin), (34, 1.8, skin)):
        k = math.sin(a + ph) * 6
        p.line([(x, y + 3), (x + k * 0.5, y + 8), (x + k, min(44, y + 13))], c, 4)
        p.box(x + k - 1, min(43, y + 12), 5, 2, shade(c, 0.8))
    p.line([(9, y - 2), (4, y - 7 + math.cos(a) * 2), (2, y - 12 + math.cos(a) * 3)], dark, 3)
    p.ball(21, y, 14, 7.5, skin)
    # rotten patches, and ribs in an open side
    p.box(11, y - 3, 4, 3, (128, 142, 84, 255))
    p.box(12, y - 4, 2, 1, (128, 142, 84, 255))
    p.box(25, y - 6, 4, 2, (128, 142, 84, 255))
    p.oval(21.5, y + 1, 7.5, 4.5, MOUTH)
    p.oval(21.5, y + 1, 6.5, 3.5, (150, 44, 52, 255))
    for i, tall in enumerate((4, 6, 6, 4)):
        p.box(16 + i * 3, y + 1 - tall // 2, 2, tall, (238, 226, 200, 255))
    # collar and head
    hx, hy = 32, y - 8 + math.cos(a) * 1.2
    p.box(28, y - 7, 5, 8, (196, 48, 56, 255))
    p.box(30, y + 0, 3, 3, (246, 204, 84, 255))
    p.ball(hx, hy, 8.5, 7.5, skin)
    p.box(hx + 5, hy, 8, 5, shade(skin, 1.18))
    p.box(hx + 11, hy - 1, 3, 3, INK)
    p.box(hx + 4, hy + 5, 8, 3, MOUTH)
    p.box(hx + 6, hy + 5, 1, 2, TOOTH)
    p.box(hx + 10, hy + 5, 1, 2, TOOTH)
    p.box(hx + 3, hy + 7, 3, 4, (222, 98, 120, 255))
    p.poly([(hx - 7, hy - 6), (hx - 2, hy - 7), (hx - 4, hy + 5 - lift * 0.4), (hx - 10, hy + 4 - lift * 0.5)], dark)
    eyes(p, hx + 1, hy - 2, 6, 2.4, dead)
    return p.outline().im


def brute(t, skin, dead=False):
    """Wide zombie bulldog with a spiked collar and a tyre on one shoulder."""
    p = Pad(60, 60)
    s, co = math.sin(t * math.tau), math.cos(t * math.tau)
    bob = abs(s) * 2
    dark = shade(skin, 0.68)
    y = 38 - bob
    for sign, c in ((-1, dark), (1, skin)):
        x = 27 + sign * 2 + co * sign * 7
        up = max(0, -s * sign) * 4
        p.box(x - 4, y + 9, 9, 10 - up + bob, c)
        p.box(x - 4, 55 - up, 12, 3, shade(c, 0.85))
    p.box(37, y - 3 - s * 2, 13, 8, dark)
    p.ball(28, y, 18, 15, skin)
    p.oval(32, y + 4, 11, 9, shade(skin, 1.28))
    stitches(p, 25, y + 6, 7)
    p.box(12, y + 9, 33, 5, (92, 98, 120, 255))
    p.box(26, y + 9, 6, 5, (246, 204, 84, 255))
    hx, hy = 33, 20 - bob * 1.2
    p.poly([(hx - 14, hy - 5), (hx - 16, hy - 13), (hx - 6, hy - 9)], dark)
    p.poly([(hx + 6, hy - 9), (hx + 14, hy - 13), (hx + 13, hy - 3)], dark)
    p.ball(hx, hy, 15, 11, skin)
    p.ball(hx + 5, hy + 5, 11, 6.5, shade(skin, 1.22))
    p.box(hx + 3, hy, 6, 4, INK)
    p.box(hx - 2, hy + 7, 15, 3, MOUTH)
    p.poly([(hx - 1, hy + 9), (hx + 1, hy + 2), (hx + 3, hy + 9)], TOOTH)
    p.poly([(hx + 9, hy + 9), (hx + 11, hy + 2), (hx + 13, hy + 9)], TOOTH)
    eyes(p, hx - 5, hy - 4, 13, 3, dead, True)
    p.box(hx - 13, hy + 11, 27, 4, (52, 50, 66, 255))
    for i in range(5):
        p.poly([(hx - 12 + i * 6, hy + 14), (hx - 10 + i * 6, hy + 18), (hx - 8 + i * 6, hy + 14)], (214, 220, 230, 255))
    p.ball(15, y - 7, 8, 8, (56, 54, 66, 255))
    p.oval(15, y - 7, 3.5, 3.5, (126, 130, 146, 255))
    p.oval(43, y + 1 + s * 2, 8, 7, INK)
    p.ball(43, y + 1 + s * 2, 7, 6, shade(skin, 1.12))
    for i in range(3):
        p.box(46 + i, y - 3 + s * 2 + i * 3, 3, 2, TOOTH)
    return p.outline().im


def tank_plates(p, y, steel, rust):
    """Chest plates bolted over each other."""
    p.poly([(24, y - 12), (56, y - 14), (60, y + 8), (42, y + 18), (24, y + 10)], steel)
    p.poly([(24, y + 1), (60, y - 1), (60, y + 8), (42, y + 18), (24, y + 10)], shade(steel, 0.78))
    p.line([(25, y - 11), (55, y - 13)], shade(steel, 1.5), 2)
    p.poly([(41, y - 9), (51, y + 1), (41, y + 11), (31, y + 1)], (246, 196, 62, 255))
    p.poly([(41, y - 6), (48, y + 1), (41, y + 8), (34, y + 1)], INK)
    p.poly([(41, y - 4), (46, y + 1), (41, y + 6), (36, y + 1)], (246, 196, 62, 255))
    p.box(40, y - 2, 2, 4, INK)
    p.box(40, y + 3, 2, 1, INK)
    for bx, by in ((27, y - 9), (54, y - 10), (57, y + 5), (27, y + 8)):
        p.box(bx, by, 2, 2, shade(steel, 0.5))
    p.box(29, y + 4, 4, 7, rust)
    p.box(31, y + 9, 2, 5, rust)


def tank(t, skin, dead=False, cracked=False):
    """The boss: a zombie bear plated in scrap metal, road signs and a pot helmet.
    cracked is the last phase: the helmet and half the plates are gone."""
    p = Pad(84, 84)
    s, co = math.sin(t * math.tau), math.cos(t * math.tau)
    bob = abs(s) * 2
    dark = shade(skin, 0.66)
    steel, rust = (142, 152, 172, 255), (176, 92, 52, 255)
    y = 52 - bob
    for sign, c in ((-1, dark), (1, skin)):
        x = 38 + sign * 3 + co * sign * 10
        up = max(0, -s * sign) * 5
        p.box(x - 7, y + 14, 14, 15 - up + bob, c)
        p.box(x - 7, 77 - up, 18, 5, shade(c, 0.85))
        p.box(x - 8, y + 17, 16, 5, steel)
        p.box(x - 8, y + 21, 16, 1, shade(steel, 0.6))
    p.box(53, y - 8 - s * 3, 17, 12, dark)
    p.ball(39, y, 26, 21, skin)
    if cracked:
        # bare ribs where the plates fell off, one bent plate still hanging on
        p.poly([(26, y - 10), (54, y - 12), (57, y + 7), (42, y + 15), (27, y + 9)], shade(skin, 0.5))
        for i in range(4):
            p.box(33 + i // 3, y - 8 + i * 5, 21 - i * 2, 2, TOOTH)
        p.box(43, y - 9, 2, 20, TOOTH)
        p.poly([(24, y - 12), (36, y - 13), (33, y - 3), (37, y + 4), (30, y + 9), (24, y + 6)], shade(steel, 0.85))
        p.line([(25, y - 11), (35, y - 12)], shade(steel, 1.5), 2)
        p.box(27, y - 8, 2, 2, shade(steel, 0.5))
        p.box(28, y, 3, 6, rust)
    else:
        tank_plates(p, y, steel, rust)
    # head
    hx, hy = 47, 24 - bob * 1.3
    p.ball(hx - 14, hy - 9, 6, 6, dark)
    p.ball(hx + 12, hy - 9, 5, 5, dark)
    p.ball(hx, hy, 18, 14, skin)
    p.ball(hx + 8, hy + 6, 11, 7, shade(skin, 1.25))
    p.box(hx + 11, hy + 1, 7, 4, INK)
    p.box(hx + 1, hy + 9, 17, 4, MOUTH)
    for i in range(5):
        p.box(hx + 2 + i * 3, hy + 9, 2, 2 + (i % 2), TOOTH)
    eyes(p, hx - 4, hy - 1, 14, 3.8, dead, True)
    if cracked:
        # a torn ear and a bump where the helmet was
        p.ball(hx + 2, hy - 13, 5, 4, (214, 112, 104, 255))
        p.line([(hx - 9, hy - 9), (hx - 3, hy - 6), (hx - 7, hy - 3)], shade(skin, 0.5), 2)
    else:
        p.poly([(hx - 18, hy - 4), (hx - 15, hy - 14), (hx + 13, hy - 15), (hx + 18, hy - 5)], steel)
        p.box(hx - 20, hy - 6, 40, 3, shade(steel, 0.62))
        p.line([(hx - 13, hy - 12), (hx + 8, hy - 13)], shade(steel, 1.5), 2)
        p.box(hx - 3, hy - 19, 5, 5, shade(steel, 0.8))
    # shoulder made from a stop sign, plain red so it needs no lettering
    p.poly([(9, y - 14), (15, y - 20), (24, y - 20), (30, y - 14), (30, y - 5), (24, y + 1), (15, y + 1), (9, y - 5)], (244, 236, 226, 255))
    p.poly([(11, y - 13), (16, y - 18), (23, y - 18), (28, y - 13), (28, y - 6), (23, y - 1), (16, y - 1), (11, y - 6)], (202, 46, 54, 255))
    p.box(14, y - 11, 11, 3, (244, 236, 226, 255))
    ay = y + 1 + s * 3
    p.oval(60, ay, 11, 9, INK)
    p.ball(60, ay, 10, 8, shade(skin, 1.1))
    p.box(51, ay - 5, 6, 11, steel)
    for i in range(4):
        p.box(67 + (i % 2), ay - 6 + i * 4, 5, 2, TOOTH)
    return p.outline().im


def sheet(name, draw, frames=6):
    cells = [draw(i / frames, False) for i in range(frames)] + [draw(0.12, True)]
    w, h = cells[0].size
    im = Image.new("RGBA", (w * len(cells), h), CLEAR)
    for i, c in enumerate(cells):
        im.paste(c, (i * w, 0))
    im.save(OUT / "enemies" / f"{name}.png")


def enemies():
    (OUT / "enemies").mkdir(parents=True, exist_ok=True)
    green = (138, 162, 92, 255)
    sheet("walker", lambda t, d: cat(t, green, (92, 128, 176, 255), d))
    sheet("medic", lambda t, d: cat(t, (124, 190, 164, 255), (238, 242, 240, 255), d, "medic"))
    sheet("commander", lambda t, d: cat(t, (164, 130, 186, 255), (136, 48, 94, 255), d, "commander"))
    sheet("runner", lambda t, d: dog(t, (196, 146, 82, 255), d))
    sheet("brute", lambda t, d: brute(t, (206, 122, 84, 255), d))
    sheet("tank", lambda t, d: tank(t, (119, 136, 84, 255), d))
    sheet("tank_cracked", lambda t, d: tank(t, (119, 136, 84, 255), d, True))


# ---------------------------------------------------------------- base and gun
def sandbag_ring(state, rng):
    """The wall. state 0 is whole, 1 is battered, 2 is nearly gone."""
    p = Pad(136, 136)
    c = 68
    tan = [(190, 162, 122, 255), (174, 147, 112, 255), (202, 174, 134, 255)]
    for row, (r, n) in enumerate(((52, 26), (46, 23))):
        for i in range(n):
            ang = math.tau * (i + row * 0.5) / n
            miss = rng.random()
            if state == 1 and miss < 0.16 + row * 0.1:
                continue
            if state == 2 and miss < 0.42 + row * 0.14:
                continue
            x, y = c + math.cos(ang) * r, c + math.sin(ang) * r - row * 2
            bag = Pad(18, 14)
            col = tan[rng.randrange(3)]
            bag.ball(9, 7, 7, 4.4, col)
            bag.box(3, 6, 1, 3, shade(col, 0.6))
            bag.box(14, 6, 1, 3, shade(col, 0.6))
            bag.outline((40, 28, 22, 255))
            turned = bag.im.rotate(-math.degrees(ang) + 90, resample=Image.NEAREST, expand=True)
            p.im.alpha_composite(turned, (round(x - turned.width / 2), round(y - turned.height / 2)))
    if state:
        for _ in range(16 * state):
            ang, r = rng.random() * math.tau, rng.uniform(44, 60)
            x, y = c + math.cos(ang) * r, c + math.sin(ang) * r
            p.box(x, y, rng.randint(1, 3), rng.randint(1, 2), rng.choice([(150, 122, 82, 255), (98, 76, 54, 255), (60, 48, 44, 255)]))
    return p.im


def yard():
    """Floor inside the wall: boards, crates, a radio and a lamp."""
    p = Pad(100, 100)
    c = 50
    p.oval(c, c, 45, 45, (122, 96, 70, 255))
    p.oval(c, c, 43, 43, (146, 116, 84, 255))
    rng = random.Random(4)
    for _ in range(120):
        a, r = rng.random() * math.tau, rng.random() * 41
        p.box(c + math.cos(a) * r, c + math.sin(a) * r, 2, 1, rng.choice([(130, 102, 74, 255), (160, 130, 96, 255)]))
    # round wooden deck under the gun
    p.oval(c, c, 25, 25, INK)
    p.oval(c, c, 24, 24, (112, 72, 47, 255))
    for i in range(-3, 4):
        half = math.sqrt(max(0, 24 * 24 - (i * 7) ** 2))
        p.box(c - half, c + i * 7, half * 2, 1, (76, 45, 27, 255))
        p.box(c - half + 4, c + i * 7 + 2, max(1, half - 6), 1, (134, 90, 58, 255))
    # crates and jerry cans around the deck
    for x, y, w, h, col in ((14, 30, 12, 11, (74, 104, 66, 255)), (17, 60, 11, 11, (150, 98, 54, 255)), (72, 26, 11, 12, (150, 98, 54, 255)), (76, 58, 9, 13, (140, 46, 46, 255)), (44, 80, 13, 9, (74, 104, 66, 255))):
        p.box(x - 1, y - 1, w + 2, h + 2, INK)
        p.box(x, y, w, h, col)
        p.box(x, y, w, 2, shade(col, 1.3))
        p.box(x, y + h - 2, w, 2, shade(col, 0.7))
        p.box(x + w // 2 - 1, y + 2, 2, h - 4, shade(col, 0.75))
    return p.im


def gun():
    """Mounted gun seen from above, pointing right. Its shield is a keyboard key."""
    p = Pad(56, 32)
    steel, light, dark, grip = (112, 114, 120, 255), (196, 198, 204, 255), (60, 60, 68, 255), (52, 44, 44, 255)
    olive = (97, 136, 76, 255)
    # grips at the back, ammo belts feeding in from the sides
    p.box(3, 9, 7, 3, grip)
    p.box(3, 20, 7, 3, grip)
    for y in (3, 25):
        p.box(14, y, 13, 4, olive)
        p.box(14, y, 13, 1, shade(olive, 1.3))
        for x in range(16, 26, 3):
            p.box(x, y + 1, 2, 2, (246, 196, 84, 255))
    # twin barrels with open muzzles
    for y in (10, 18):
        p.box(28, y, 22, 4, steel)
        p.box(28, y, 22, 1, light)
        p.box(28, y + 3, 22, 1, dark)
        p.box(47, y - 1, 7, 6, dark)
        p.box(47, y - 1, 7, 1, steel)
        p.box(52, y + 1, 2, 2, INK)
    # slotted cooling jacket and the body
    p.box(29, 9, 10, 14, dark)
    p.box(29, 9, 10, 1, light)
    for x in (31, 34, 37):
        p.box(x, 11, 1, 10, INK)
    p.box(9, 6, 20, 20, steel)
    p.box(9, 6, 20, 2, light)
    p.box(9, 23, 20, 3, dark)
    # the key, straight off the logo
    p.box(10, 8, 16, 16, INK)
    p.box(11, 9, 14, 14, (150, 150, 152, 255))
    p.box(11, 9, 13, 12, (222, 222, 222, 255))
    p.box(11, 9, 13, 1, (250, 250, 250, 255))
    for box in ((15, 11, 2, 8), (15, 11, 6, 2), (15, 14, 5, 2), (15, 17, 6, 2)):
        p.box(*box, (35, 35, 35, 255))
    return p.outline().im


def base():
    d = OUT / "base"
    d.mkdir(parents=True, exist_ok=True)
    for state in range(3):
        sandbag_ring(state, random.Random(20)).save(d / f"wall_{state}.png")
    yard().save(d / "yard.png")
    gun().save(d / "gun.png")
    # bullet, casing and flash
    p = Pad(14, 6)
    p.box(1, 1, 8, 4, (255, 190, 60, 255))
    p.box(5, 1, 7, 4, (255, 246, 190, 255))
    p.im.save(d / "bullet.png")
    p = Pad(26, 22)
    p.poly([(0, 11), (8, 5), (12, 0), (14, 7), (25, 11), (14, 15), (12, 21), (8, 17)], (255, 176, 48, 255))
    p.poly([(2, 11), (9, 8), (12, 5), (13, 9), (20, 11), (13, 13), (12, 17), (9, 14)], (255, 248, 206, 255))
    p.im.save(d / "flash.png")
    p = Pad(34, 12)
    p.oval(16.5, 5.5, 16, 5, (0, 0, 0, 90))
    p.im.save(d / "shadow.png")


# ---------------------------------------------------------------- icons
def icons():
    d = OUT / "icons"
    d.mkdir(parents=True, exist_ok=True)
    gold, hot, ice, pink, steel = (250, 200, 72, 255), (240, 96, 48, 255), (120, 206, 240, 255), (230, 96, 160, 255), (190, 200, 214, 255)

    def slug(p, x, y, dx, dy, c):
        p.line([(x, y), (x + dx, y + dy)], c, 3)
        p.box(x + dx - 1, y + dy - 1, 3, 3, (255, 250, 220, 255))

    def save(name, paint):
        p = Pad(28, 28)
        paint(p)
        p.outline().im.save(d / f"{name}.png")

    def spread(p):
        for dy in (-9, 0, 9):
            slug(p, 5, 14 + dy * 0.2, 16, dy, gold)

    def ricochet(p):
        p.line([(3, 6), (12, 20), (19, 7), (25, 18)], gold, 3)
        p.poly([(25, 23), (19, 18), (26, 14)], gold)
        p.box(8, 21, 9, 3, steel)

    def freeze(p):
        for i in range(3):
            a = math.pi * i / 3 + math.pi / 2
            p.line([(14 - math.cos(a) * 11, 14 - math.sin(a) * 11), (14 + math.cos(a) * 11, 14 + math.sin(a) * 11)], ice, 3)
        for i in range(6):
            a = math.pi * i / 3 + math.pi / 2
            x, y = 14 + math.cos(a) * 7, 14 + math.sin(a) * 7
            p.oval(x, y, 1.6, 1.6, (232, 250, 255, 255))
        p.oval(14, 14, 3, 3, (232, 250, 255, 255))

    def pierce(p):
        p.box(2, 12, 19, 4, gold)
        p.poly([(20, 8), (27, 14), (20, 20)], (255, 250, 220, 255))
        p.box(8, 5, 3, 6, steel)
        p.box(8, 17, 3, 6, steel)
        p.box(14, 5, 3, 6, steel)
        p.box(14, 17, 3, 6, steel)

    def explode(p):
        pts = []
        for i in range(16):
            r = 13 if i % 2 == 0 else 7
            pts.append((14 + math.cos(i * math.pi / 8) * r, 14 + math.sin(i * math.pi / 8) * r))
        p.poly(pts, hot)
        p.oval(14, 14, 6, 6, gold)
        p.oval(14, 14, 3, 3, (255, 250, 220, 255))

    def heavy(p):
        p.box(4, 8, 13, 13, (206, 140, 52, 255))
        p.box(4, 8, 13, 3, gold)
        p.poly([(17, 8), (26, 14), (17, 20)], steel)
        p.box(2, 7, 3, 15, (150, 96, 40, 255))

    def homing(p):
        p.oval(18, 10, 8, 8, pink)
        p.oval(18, 10, 5, 5, CLEAR)
        p.box(17, 1, 2, 18, pink)
        p.box(9, 9, 18, 2, pink)
        p.line([(3, 26), (4, 17), (12, 13)], gold, 3)

    def shock(p):
        for r, c in ((12, (80, 150, 220, 255)), (8, ice), (4, (232, 250, 255, 255))):
            p.d.arc([10 - r, 14 - r, 10 + r, 14 + r], -60, 60, fill=c, width=3)
        p.oval(6, 14, 3, 3, gold)

    for name, fn in (("spread_shot", spread), ("ricochet", ricochet), ("freeze_round", freeze), ("piercing_shot", pierce), ("explosive_round", explode), ("heavy_round", heavy), ("homing_shot", homing), ("shockwave_round", shock)):
        save(name, fn)

    def up_rate(p):
        for i in range(3):
            slug(p, 3 + i * 3, 6 + i * 8, 12, 0, gold)

    def up_mag(p):
        p.box(8, 3, 12, 22, (92, 116, 70, 255))
        for i in range(4):
            p.box(10, 6 + i * 5, 8, 3, gold)

    def up_wall(p):
        for r in range(3):
            for i in range(3):
                p.oval(6 + i * 8 + (r % 2) * 2 - 1, 7 + r * 7, 4, 3, (190, 162, 122, 255))
                p.box(3 + i * 8 + (r % 2) * 2, 9 + r * 7, 5, 1, (140, 110, 74, 255))

    def up_life(p):
        p.oval(9, 10, 6, 6, (222, 52, 62, 255))
        p.oval(18, 10, 6, 6, (222, 52, 62, 255))
        p.poly([(3, 12), (24, 12), (14, 25)], (222, 52, 62, 255))
        p.box(7, 7, 3, 3, (255, 180, 180, 255))

    def up_jam(p):
        p.line([(7, 21), (20, 8)], steel, 5)
        p.oval(20, 8, 6, 6, steel)
        p.box(20, 2, 4, 6, CLEAR)
        p.oval(7, 21, 4, 4, shade(steel, 0.8))

    def up_len(p):
        p.box(4, 5, 20, 18, (150, 150, 158, 255))
        p.box(5, 5, 17, 15, (240, 240, 242, 255))
        p.line([(9, 12), (12, 16), (18, 8)], (70, 160, 80, 255), 3)

    for name, fn in (("fire_rate", up_rate), ("bullet_damage", heavy), ("magazine_capacity", up_mag), ("fortified_wall", up_wall), ("extra_life", up_life), ("jam_duration", up_jam), ("mistake_leniency", up_len)):
        save(name, fn)


# ---------------------------------------------------------------- maps
W, H = 860, 700
CX, CY = W // 2, H // 2


class Map(Pad):
    def __init__(self, ground, seed):
        super().__init__(W, H)
        self.rng = random.Random(seed)
        self.box(0, 0, W, H, ground)

    def specks(self, box, cols, n, big=2):
        x0, y0, x1, y1 = box
        for _ in range(n):
            x, y = self.rng.randrange(x0, x1), self.rng.randrange(y0, y1)
            self.box(x, y, self.rng.randint(1, big), 1, self.rng.choice(cols))

    def shadowed(self, x, y, w, h, c, drop=5):
        """A block with a soft drop shadow, a lit top edge and an ink outline."""
        sh = Image.new("RGBA", (w + drop + 2, h + drop + 2), (0, 0, 0, 70))
        self.im.alpha_composite(sh, (max(0, x), max(0, y)))
        self.box(x - 1, y - 1, w + 2, h + 2, INK)
        self.box(x, y, w, h, c)

    def ground_shadow(self):
        """Sits the sandbags on the ground."""
        sh = Image.new("RGBA", (W, H), CLEAR)
        ImageDraw.Draw(sh).ellipse((CX - 60, CY - 57, CX + 72, CY + 74), fill=(0, 0, 0, 58))
        self.im.alpha_composite(sh)

    def goo(self, spots):
        """Zombie slime, flat and quiet so it is never mistaken for a zombie."""
        for x, y, r in spots:
            # one flat puddle with ragged edges and a few drips
            drips = [(self.rng.uniform(0.5, 1.0) * r, math.tau * k / 9 + self.rng.random() * 0.5) for k in range(9)]
            for c, k in (((66, 82, 50, 255), 1.0), ((84, 104, 58, 255), 0.7)):
                self.oval(x, y, r * 0.95 * k, r * 0.6 * k, c)
                for far, a in drips:
                    self.oval(x + math.cos(a) * far * 1.1 * k, y + math.sin(a) * far * 0.7 * k, 2.6 * k, 1.8 * k, c)
            for far, a in drips[::4]:
                self.box(x + math.cos(a) * (far + 7), y + math.sin(a) * (far + 3), 2, 2, (66, 82, 50, 255))

    def skid(self, x, y, w, deg):
        p = Pad(w, 18)
        p.box(0, 1, w, 3, (62, 62, 64, 255))
        p.box(0, 13, w, 3, (62, 62, 64, 255))
        im = p.im.rotate(deg, expand=True)
        self.im.alpha_composite(im, (x, y))

    def barrier(self, x, y, w=36):
        """A striped roadblock."""
        self.shadowed(x, y, w, 7, (226, 222, 210, 255), 3)
        for k in range(0, w - 3, 10):
            self.poly([(x + k, y + 6), (x + k + 4, y), (x + k + 8, y), (x + k + 4, y + 6)], (206, 120, 48, 255))
        for k in (3, w - 6):
            self.box(x + k, y + 8, 3, 4, INK)

    def case(self, x, y, c=(128, 84, 58, 255)):
        """A dropped suitcase."""
        self.box(x + 3, y - 3, 6, 3, INK)
        self.shadowed(x, y, 13, 9, c, 2)
        self.box(x, y + 4, 13, 1, shade(c, 0.6))

    def cone(self, x, y):
        self.box(x - 1, y + 5, 8, 2, INK)
        self.poly([(x, y + 5), (x + 2, y - 2), (x + 4, y - 2), (x + 6, y + 5)], (220, 120, 50, 255))
        self.box(x + 1, y + 1, 4, 2, (240, 234, 220, 255))

    def tree(self, x, y, r, c=(58, 116, 54, 255)):
        blob = Pad(r * 2 + 12, r * 2 + 12)
        m = r + 6
        for i in range(7):
            a = math.tau * i / 7 + self.rng.random()
            blob.oval(m + math.cos(a) * r * 0.55, m + math.sin(a) * r * 0.55, r * 0.52, r * 0.5, shade(c, 0.72))
        for i in range(6):
            a = math.tau * i / 6 + self.rng.random()
            blob.oval(m - 1 + math.cos(a) * r * 0.42, m - 2 + math.sin(a) * r * 0.42, r * 0.42, r * 0.4, c)
        blob.oval(m - r * 0.25, m - r * 0.35, r * 0.4, r * 0.32, shade(c, 1.1))
        blob.outline((20, 32, 18, 255))
        sh = Image.new("RGBA", blob.im.size, CLEAR)
        ImageDraw.Draw(sh).ellipse([6, 8, r * 2 + 10, r * 2 + 11], fill=(0, 0, 0, 80))
        self.im.alpha_composite(sh, (max(0, round(x - r)), max(0, round(y - r))))
        self.im.alpha_composite(blob.im, (max(0, round(x - m)), max(0, round(y - m))))

    def car(self, x, y, c, across=False, roof=None, turn=0):
        p = Pad(52, 30)
        for wx in (12, 39):
            p.oval(wx, 5, 5, 2, INK)
            p.oval(wx, 24, 5, 2, INK)
        p.box(3, 5, 46, 20, c)
        p.box(3, 5, 46, 3, shade(c, 1.25))
        p.box(3, 22, 46, 3, shade(c, 0.7))
        p.box(12, 7, 7, 16, (60, 78, 100, 255))
        p.box(33, 7, 8, 16, (86, 112, 140, 255))
        p.box(19, 7, 14, 16, roof or shade(c, 1.12))
        p.box(47, 7, 2, 4, (255, 240, 180, 255)); p.box(47, 19, 2, 4, (255, 240, 180, 255))
        p.box(3, 7, 2, 4, (200, 40, 40, 255)); p.box(3, 19, 2, 4, (200, 40, 40, 255))
        im = p.outline().im
        if across:
            im = im.rotate(90, expand=True)
        if turn:
            im = im.rotate(turn, expand=True)
        sh = Image.new("RGBA", im.size, CLEAR)
        sh.paste((0, 0, 0, 70), (0, 0), im.getchannel("A").point(lambda a: 255 if a else 0))
        self.im.alpha_composite(sh, (x + 3, y + 4))
        self.im.alpha_composite(im, (x, y))

    def vignette(self):
        """Quiet ground near the base, darker towards the edges, so words stay readable."""
        v = Image.new("L", (W // 10, H // 10))
        for y in range(v.height):
            for x in range(v.width):
                d = math.hypot((x * 10 - CX) / 470, (y * 10 - CY) / 400)
                v.putpixel((x, y), min(80, int(max(0, d - 0.5) * 80)))
        v = v.resize((W, H), Image.NEAREST)
        dark = Image.new("RGBA", (W, H), (8, 8, 12, 255))
        dark.putalpha(v)
        self.im.alpha_composite(dark)


def suburb():
    grass = (86, 124, 70, 255)
    m = Map(grass, 7)
    m.specks((0, 0, W, H), [(78, 114, 63, 255), (96, 134, 78, 255)], 2200, 3)
    road, kerb = (100, 100, 102, 255), (178, 177, 172, 255)
    # crossroads with the base in the middle
    for r in ((0, CY - 50, W, 100), (CX - 50, 0, 100, H)):
        m.box(r[0] - (0 if r[2] == W else 8), r[1] - (8 if r[2] == W else 0), r[2] + (0 if r[2] == W else 16), r[3] + (16 if r[2] == W else 0), kerb)
    m.box(0, CY - 50, W, 100, road)
    m.box(CX - 50, 0, 100, H, road)
    m.specks((0, CY - 50, W, CY + 50), [(94, 94, 96, 255), (107, 107, 109, 255)], 450, 3)
    m.specks((CX - 50, 0, CX + 50, H), [(94, 94, 96, 255), (107, 107, 109, 255)], 350, 3)
    for x in range(6, W, 34):
        if abs(x - CX) > 96:
            m.box(x, CY - 1, 18, 3, (230, 206, 120, 255))
    for y in range(6, H, 34):
        if abs(y - CY) > 96:
            m.box(CX - 1, y, 3, 18, (230, 206, 120, 255))
    for i in range(7):
        for s in (-1, 1):
            m.box(CX + s * 80 - 9, CY - 45 + i * 13, 18, 7, (206, 204, 200, 255))
            m.box(CX - 45 + i * 13, CY + s * 80 - 9, 7, 18, (206, 204, 200, 255))
    # houses from above, two on each side
    roofs = [(146, 80, 68, 255), (88, 104, 126, 255), (130, 104, 78, 255), (112, 96, 104, 255)]
    order = [0, 1, 2, 3, 2, 3, 1, 0, 1, 2, 3, 0, 3, 0, 1, 2]
    spots = [(112, 186), (252, 176), (500, 180), (650, 190), (108, 424), (250, 432), (500, 428), (648, 420),
             (30, 30), (220, 20), (520, 24), (720, 34), (40, 590), (230, 596), (520, 590), (716, 584)]
    # the far row first, only tall phone screens and ultra wide ones see it
    for i, (x, y) in reversed(list(enumerate(spots))):
        w, h = 112, 84
        c = roofs[order[i]]
        top = y < CY
        dx = x + 70
        m.box(dx, y + h if top else CY + 58, 26, (CY - 58) - (y + h) if top else y - (CY + 58), (168, 162, 152, 255))
        m.shadowed(x, y, w, h, c, 9)
        # lit from the top left, so all four slopes differ
        m.box(x, y, w, h // 2, shade(c, 1.1))
        m.box(x, y + h // 2, w, h - h // 2, shade(c, 0.84))
        for r in range(8, h, 10):
            m.box(x, y + r, w, 1, shade(c, 1.0 if r < h // 2 else 0.75))
        m.poly([(x, y), (x + 26, y + h // 2), (x, y + h - 1)], shade(c, 0.95))
        m.poly([(x + w - 1, y), (x + w - 27, y + h // 2), (x + w - 1, y + h - 1)], shade(c, 0.68))
        m.line([(x + 26, y + h // 2), (x + w - 27, y + h // 2)], shade(c, 1.35), 2)
        chimney = x + (74 if i % 2 else 28)
        m.box(chimney, y + 10, 12, 12, INK)
        m.box(chimney + 1, y + 11, 10, 10, (138, 86, 70, 255))
        m.box(chimney + 3, y + 13, 6, 6, (40, 32, 34, 255))
        if i in (1, 6):
            # someone patched the roof in a hurry
            m.box(x + 44, y + 52, 26, 16, INK)
            for k in range(3):
                m.box(x + 45, y + 53 + k * 5, 24, 4, (166, 122, 78, 255))
    # hedges, trees, cars and a paddling pool
    for x, y, w in ((30, 292, 96), (560, 292, 150), (30, 400, 120), (600, 400, 170), (190, 292, 40)):
        # clipped box hedges
        m.shadowed(x, y - 7, w, 14, (54, 98, 50, 255), 4)
        m.box(x, y - 7, w, 4, (74, 122, 64, 255))
        for k in range(4, w - 3, 9):
            m.box(x + k, y - 5 + (k // 9 % 3) * 4, 3, 1, (92, 142, 78, 255))
    for x, y, r in ((44, 150, 26), (240, 200, 15), (632, 214, 18), (800, 250, 26), (40, 500, 26), (236, 500, 17), (630, 500, 19), (800, 540, 26), (180, 60, 22), (470, 130, 14), (386 - 30, 150, 15), (672, 90, 20), (190, 560, 20), (680, 560, 18), (372, 560, 14), (490, 560, 15)):
        m.tree(x, y, r)
    m.goo(((330, 262, 8), (522, 280, 7), (300, 388, 9), (566, 396, 7), (456, 512, 8), (700, 330, 9)))
    m.skid(226, 330, 46, 20)
    m.skid(588, 362, 46, -15)
    m.car(172, 302, (172, 72, 62, 255), turn=20)
    m.car(634, 340, (86, 116, 156, 255), turn=-15)
    m.barrier(284, 312)
    m.barrier(548, 382)
    m.case(272, 372)
    m.case(590, 318, (84, 100, 116, 255))
    m.car(436, 186, (204, 172, 84, 255), True)
    m.car(396, 470, (112, 134, 104, 255), True)
    for x, y in ((236, 276), (628, 424)):
        m.oval(x, y, 15, 10, INK); m.oval(x, y, 14, 9, (228, 96, 110, 255)); m.oval(x, y, 11, 6, (112, 176, 200, 255))
    m.ground_shadow()
    m.vignette()
    return m.im


def hospital():
    tar = (112, 118, 126, 255)
    m = Map(tar, 11)
    m.specks((0, 0, W, H), [(105, 111, 119, 255), (119, 125, 133, 255)], 1800, 3)
    white = (222, 226, 226, 255)
    # helipad under the base
    pad = (88, 90, 95, 255)
    m.oval(CX, CY, 118, 118, pad)
    for i in range(0, 32, 2):
        m.d.arc((CX - 112, CY - 112, CX + 112, CY + 112), i * 11.25, i * 11.25 + 13, fill=(190, 166, 96, 255), width=5)
    # crosses painted on the ground, where every screen can see them
    for x in (230, 630):
        m.oval(x, CY, 32, 32, pad)
        m.box(x - 20, CY - 6, 40, 12, (186, 192, 190, 255))
        m.box(x - 6, CY - 20, 12, 40, (186, 192, 190, 255))
    # parking bays, top and bottom
    for y in (226, 420):
        for x in range(20, W - 20, 42):
            if abs(x - CX) < 130:
                continue
            m.box(x, y, 3, 60, white)
        for a, b in ((20, CX - 130), (CX + 130, W - 20)):
            m.box(a, y if y > CY else y, b - a, 3, white)
    # the building along the top with a glass front, wings at the bottom corners
    def block(x, y, w, h, c):
        m.shadowed(x, y, w, h, c, 12)
        m.box(x + 5, y + 5, w - 10, h - 10, shade(c, 0.9))
        m.box(x + 5, y + 5, w - 10, 2, shade(c, 0.74))
        # the wall under the roof edge
        m.box(x, y + h - 7, w, 7, shade(c, 0.62))
        for _ in range(max(1, w // 90)):
            ax, ay = m.rng.randrange(x + 12, x + w - 40), m.rng.randrange(y + 12, max(y + 13, y + h - 32))
            # keep clear of the roof signs
            if y < CY and (215 < ax < 290 or 365 < ax < 495 or 545 < ax < 620):
                continue
            m.shadowed(ax, ay, 26, 18, (170, 178, 186, 255), 3)
            for k in range(4):
                m.box(ax + 3, ay + 3 + k * 4, 20, 2, (120, 128, 140, 255))
    block(40, 92, 300, 116, (190, 194, 190, 255))
    block(520, 92, 300, 116, (190, 194, 190, 255))
    block(330, 60, 200, 128, (176, 186, 186, 255))
    m.box(CX - 34, 126, 68, 56, (72, 164, 118, 255))
    m.box(CX - 8, 132, 16, 44, white)
    m.box(CX - 22, 146, 44, 16, white)
    for x in (247, 577):
        m.shadowed(x, 152, 36, 36, (72, 148, 110, 255), 4)
        m.box(x + 6, 166, 24, 8, white)
        m.box(x + 14, 158, 8, 24, white)
    # the canopy over the emergency doors
    m.shadowed(CX - 62, 187, 124, 9, (162, 56, 52, 255), 4)
    block(20, 500, 240, 130, (184, 188, 186, 255))
    block(600, 500, 240, 130, (184, 188, 186, 255))
    # ambulances, cars, garden strips
    for x, y in ((112, 226), (576, 420)):
        m.car(x - 4, y + 8, (240, 240, 236, 255), True, (240, 240, 236, 255))
        m.box(x + 6, y + 30, 8, 3, (46, 158, 104, 255))
        m.box(x + 8, y + 28, 3, 8, (46, 158, 104, 255))
    for x, y, c in ((238, 232, (88, 112, 144, 255)), (658, 230, (190, 88, 72, 255)), (742, 230, (196, 176, 108, 255)), (70, 424, (126, 146, 112, 255)), (196, 424, (150, 112, 160, 255)), (702, 424, (88, 112, 144, 255))):
        m.car(x, y, c, True)
    for x in (20, W - 140):
        m.box(x - 2, CY - 24, 124, 48, (178, 178, 172, 255))
        m.box(x, CY - 22, 120, 44, (98, 142, 82, 255))
        for k in range(4):
            m.tree(x + 16 + k * 29, CY, 13)
    for i in range(6):
        m.box(CX - 40 + i * 15, 196, 9, 26, white)
    m.goo(((300, 262, 8), (548, 250, 7), (318, 436, 9), (520, 470, 8), (690, 316, 7), (176, 392, 8)))
    # a field tent, stretchers and cones from when it all went wrong
    for x, y in ((288, 212), (626, 446)):
        m.shadowed(x, y, 46, 34, (196, 194, 178, 255), 5)
        m.box(x, y + 17, 46, 17, (170, 168, 152, 255))
        m.box(x, y + 16, 46, 1, (226, 224, 210, 255))
        m.box(x + 17, y + 14, 12, 4, (72, 148, 110, 255))
        m.box(x + 21, y + 10, 4, 12, (72, 148, 110, 255))
        m.cone(x - 12, y + 26)
        m.cone(x + 52, y + 26)
    for x, y in ((276, 300), (556, 398)):
        m.shadowed(x, y, 26, 11, (206, 212, 214, 255), 3)
        m.box(x + 1, y + 1, 6, 9, (244, 244, 240, 255))
        m.box(x + 12, y, 2, 11, (112, 146, 158, 255))
    m.ground_shadow()
    m.vignette()
    return m.im


def mall():
    pave = (172, 157, 138, 255)
    m = Map(pave, 13)
    for y in range(0, H, 20):
        for x in range(0, W, 20):
            k = m.rng.random()
            c = shade(pave, 0.95) if (x // 20 + y // 20) % 2 else pave
            if k < 0.08:
                c = shade(pave, 0.92)
            m.box(x, y, 20, 20, c)
            m.box(x, y, 20, 1, shade(pave, 0.9))
            m.box(x, y, 1, 20, shade(pave, 0.9))
    # tiled star round the base
    for r, c in ((140, (134, 78, 68, 255)), (132, (192, 178, 156, 255)), (124, (86, 98, 112, 255)), (112, (158, 146, 130, 255))):
        m.oval(CX, CY, r, r, c)
    for i in range(16):
        a = math.tau * i / 16
        m.poly([(CX + math.cos(a) * 112, CY + math.sin(a) * 112), (CX + math.cos(a + 0.1) * 60, CY + math.sin(a + 0.1) * 60), (CX + math.cos(a - 0.1) * 60, CY + math.sin(a - 0.1) * 60)], (134, 78, 68, 255))
    # shops with striped awnings
    stripe = [((176, 62, 60, 255), 0), ((72, 116, 148, 255), 1), ((206, 150, 64, 255), 2), ((88, 130, 84, 255), 3)]
    def sign(kind, x, y):
        """What the shop sells, on a board big enough to read."""
        m.shadowed(x, y, 34, 26, (236, 230, 214, 255), 3)
        if kind == 0:  # burger
            m.oval(x + 17, y + 10, 10, 5, (206, 146, 74, 255))
            m.box(x + 7, y + 11, 21, 3, (104, 148, 76, 255))
            m.box(x + 7, y + 14, 21, 3, (110, 62, 44, 255))
            m.box(x + 8, y + 17, 19, 3, (206, 146, 74, 255))
        elif kind == 1:  # shoe
            m.poly([(x + 7, y + 6), (x + 14, y + 6), (x + 18, y + 12), (x + 28, y + 15), (x + 28, y + 19), (x + 7, y + 19)], (72, 116, 148, 255))
            m.box(x + 7, y + 19, 22, 2, INK)
        elif kind == 2:  # cup
            m.box(x + 9, y + 7, 13, 13, (150, 86, 58, 255))
            m.box(x + 22, y + 9, 5, 2, (150, 86, 58, 255)); m.box(x + 25, y + 9, 2, 7, (150, 86, 58, 255)); m.box(x + 22, y + 14, 5, 2, (150, 86, 58, 255))
            m.box(x + 12, y + 3, 1, 3, INK); m.box(x + 17, y + 3, 1, 3, INK)
        else:  # shirt
            m.poly([(x + 11, y + 5), (x + 23, y + 5), (x + 29, y + 10), (x + 25, y + 14), (x + 23, y + 12), (x + 23, y + 21), (x + 11, y + 21), (x + 11, y + 12), (x + 9, y + 14), (x + 5, y + 10)], (88, 130, 84, 255))

    def shop(x, y, w, down, c, kind):
        h = 78
        roof = shade(tuple((v + 110) // 2 for v in c[:3]), 0.72)
        m.shadowed(x, y, w, h, roof, 10)
        m.box(x + 4, y + 4, w - 8, h - 8, shade(roof, 1.12))
        m.shadowed(x + 14, y + 12, 26, 18, (150, 154, 158, 255), 3)
        for k in range(4):
            m.box(x + 17, y + 15 + k * 4, 20, 2, (108, 112, 118, 255))
        sign(kind, x + w // 2 - 4, y + 38 if down else y + 14)
        ay = y + h if down else y - 18
        m.shadowed(x + 6, ay, w - 12, 18, (222, 216, 204, 255), 5)
        for k in range(x + 6, x + w - 14, 16):
            m.box(k, ay, 8, 18, c)
        m.box(x + 6, ay + (15 if down else 0), w - 12, 3, shade(c, 0.6))
    for i, x in enumerate((16, 158, 300, 442, 584, 726)):
        if i in (2, 3):
            continue
        shop(x, 122, 122, True, stripe[i % 4][0], i % 4)
        shop(x, H - 200, 122, False, stripe[(i + 2) % 4][0], (i + 2) % 4)
        shop(x, 6, 122, True, stripe[(i + 1) % 4][0], (i + 1) % 4)
        shop(x, H - 84, 122, False, stripe[(i + 3) % 4][0], (i + 3) % 4)
    # the big entrance, top and bottom
    for y in (118, H - 194):
        m.shadowed(CX - 120, y, 240, 66, (58, 78, 94, 255), 8)
        for k in range(CX - 120, CX + 120, 24):
            m.box(k, y, 2, 66, (212, 222, 226, 255))
            m.box(k + 5, y + 6, 3, 52, (96, 124, 140, 255))
        # two panes are smashed in
        for k in (3, 7):
            m.box(CX - 118 + k * 24, y + 1, 22, 64, (28, 30, 36, 255))
            m.poly([(CX - 118 + k * 24, y + 1), (CX - 106 + k * 24, y + 1), (CX - 118 + k * 24, y + 22)], (96, 124, 140, 255))
    # planters, benches, a dry fountain, trolleys
    for x, y in ((180, 290), (180, 410), (680, 290), (680, 410), (60, 350), (800, 350)):
        m.oval(x + 3, y + 5, 30, 30, shade(pave, 0.7))
        m.oval(x, y, 29, 29, INK)
        m.oval(x, y, 28, 28, (126, 122, 122, 255))
        m.oval(x, y, 23, 23, (96, 72, 56, 255))
        m.tree(x, y - 2, 20)
    for x, y in ((236, 256), (576, 256), (236, 432), (576, 432)):
        m.shadowed(x, y, 48, 12, (156, 104, 62, 255), 4)
        m.box(x, y + 4, 48, 1, (110, 68, 40, 255)); m.box(x, y + 8, 48, 1, (110, 68, 40, 255))
    m.goo(((330, 262, 8), (548, 268, 7), (318, 452, 9), (566, 398, 7), (250, 350, 8), (690, 470, 8)))
    # abandoned trolleys and what fell out of them
    for x, y, turn in ((118, 252, 25), (140, 282, -40), (716, 424, 65), (296, 462, 30), (544, 232, -28)):
        t = Pad(28, 18)
        t.box(1, 1, 22, 14, (176, 182, 188, 255))
        for k in range(3, 22, 4):
            t.box(1 + k, 2, 1, 12, (110, 118, 128, 255))
        t.box(1, 7, 22, 1, (110, 118, 128, 255))
        t.box(23, 3, 3, 10, (176, 62, 60, 255))
        im = t.outline().im.rotate(turn, expand=True)
        sh = Image.new("RGBA", im.size, CLEAR)
        sh.paste((0, 0, 0, 70), (0, 0), im.getchannel("A").point(lambda v: 255 if v else 0))
        m.im.alpha_composite(sh, (x + 3, y + 4))
        m.im.alpha_composite(im, (x, y))
        for dx, dy, c in ((-10, 6, (206, 150, 64, 255)), (-6, 18, (176, 62, 60, 255)), (32, 22, (72, 116, 148, 255))):
            m.box(x + dx - 1, y + dy - 1, 9, 8, INK)
            m.box(x + dx, y + dy, 7, 6, c)
            m.box(x + dx, y + dy, 7, 1, shade(c, 1.35))
    # broken glass outside the doors
    for _ in range(46):
        x = m.rng.randrange(CX - 110, CX + 110)
        y = m.rng.choice((m.rng.randrange(188, 204), m.rng.randrange(486, 504)))
        m.box(x, y, m.rng.randint(2, 4), m.rng.randint(1, 2), m.rng.choice(((186, 208, 216, 255), (150, 176, 188, 255))))
    m.ground_shadow()
    m.vignette()
    return m.im


def maps():
    d = OUT / "maps"
    d.mkdir(parents=True, exist_ok=True)
    for name, fn in (("suburb", suburb), ("hospital", hospital), ("mall", mall)):
        im = fn().convert("RGB")
        im.save(d / f"{name}.png")
        im.crop((CX - 240, CY - 190, CX + 80, CY - 10)).save(d / f"{name}_thumb.png")


def crosshair():
    """The same ring, cross and red dot as before, with a pale edge so it shows on dark ground."""
    im = Image.new("RGBA", (25, 25), CLEAR)
    d = ImageDraw.Draw(im)
    pale = (255, 244, 220, 255)
    d.ellipse((1, 1, 23, 23), outline=INK, width=3)
    d.ellipse((2, 2, 22, 22), outline=pale, width=1)
    for box in ((11, 0, 13, 8), (11, 16, 13, 24), (0, 11, 8, 13), (16, 11, 24, 13)):
        d.rectangle(box, fill=INK)
    for box in ((12, 1, 12, 7), (12, 17, 12, 23), (1, 12, 7, 12), (17, 12, 23, 12)):
        d.rectangle(box, fill=pale)
    d.rectangle((11, 11, 13, 13), fill=INK)
    d.rectangle((12, 12, 12, 12), fill=(255, 60, 50, 255))
    im.resize((50, 50), Image.NEAREST).save(OUT.parent / "ui" / "crosshair.png")


if __name__ == "__main__":
    for part in (enemies, base, icons, maps, crosshair):
        part()
