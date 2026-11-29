"""Mock of what milestone 6's space looks like on the screen, from the draft spec.
Two screens: flying (the 20% view) and out of the ship (the digging view). NOT the game."""
import math, random
from PIL import Image, ImageDraw, ImageFont

K = 3                                   # image px a canvas px
VW, VH = 480, 270
CAP = 64
BG, DIM, LINE, WHITE = (15, 20, 36), (44, 74, 107), (111, 183, 232), (242, 246, 250)
FILL, FAINT, GREY, YELLOW = (22, 34, 58), (27, 40, 66), (167, 175, 184), (255, 216, 74)
ORANGE, PURPLE, GREEN = (255, 157, 58), (192, 112, 255), (110, 224, 106)
img = Image.new("RGB", (VW * K, (VH * K + CAP) * 2), (8, 11, 20))
d = ImageDraw.Draw(img)
def font(n, bold=False):
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf" % ("-Bold" if bold else ""), n)
f_h, f_s, f_c, f_cb = font(8 * K), font(7 * K), font(17), font(19, True)


class Screen:
    def __init__(self, top, tile):
        global d
        self.at, self.top, self.tile = top, 0, tile      # tile: canvas px a tile. Drawn on its own picture, so nothing spills
        self.img = Image.new("RGB", (VW * K, VH * K), BG)
        d = ImageDraw.Draw(self.img)
    def p(self, x, y):
        return (x * K, self.top + y * K)
    def rect(self, x, y, w, h, **kw):
        d.rectangle((x * K, self.top + y * K, (x + w) * K - 1, self.top + (y + h) * K - 1), **kw)
    def line(self, pts, fill, width=1):
        d.line([self.p(*q) for q in pts], fill=fill, width=width * K)
    def poly(self, pts, **kw):
        d.polygon([self.p(*q) for q in pts], **kw)
    def circle(self, x, y, r, **kw):
        d.ellipse((x * K - r * K, self.top + y * K - r * K, x * K + r * K, self.top + y * K + r * K), **kw)
    def text(self, x, y, s, f=None, fill=LINE, anchor="la"):
        d.text(self.p(x, y), s, font=f or f_h, fill=fill, anchor=anchor)

    def stars(self, n, seed):
        rnd = random.Random(seed)
        for _ in range(n):
            x, y = rnd.uniform(0, VW), rnd.uniform(0, VH)
            c = rnd.choice((DIM, DIM, DIM, (80, 110, 150), (150, 170, 200)))
            d.point(self.p(x, y), fill=c)
            if rnd.random() < 0.15:
                d.rectangle((x * K, self.top + y * K, x * K + 1, self.top + y * K + 1), fill=c)

    def rock(self, cx, cy, rad, seed, caves=0, ore=0.05, ice=0.0, glow=0.0):
        """A body of tiles: cx, cy in canvas px, rad in tiles. Blocky, outlined where it meets space."""
        rnd = random.Random(seed)
        ph = [rnd.uniform(0, 6.28) for _ in range(3)]
        t = self.tile
        n = int(rad * 1.25) + 2
        holes = [(rnd.uniform(-rad * 0.5, rad * 0.5), rnd.uniform(-rad * 0.5, rad * 0.5), rnd.uniform(2.0, 4.5)) for _ in range(caves)]
        def solid(i, j):
            a = math.atan2(j, i)
            r = rad * (0.8 + 0.14 * math.sin(3 * a + ph[0]) + 0.09 * math.sin(5 * a + ph[1]) + 0.06 * math.sin(8 * a + ph[2]))
            if i * i + j * j > r * r:
                return False
            return not any((i - hx) ** 2 + ((j - hy) * 1.7) ** 2 < hr * hr for hx, hy, hr in holes)
        cells = {(i, j) for i in range(-n, n + 1) for j in range(-n, n + 1) if solid(i, j)}
        for (i, j) in cells:
            x, y = cx + i * t, cy + j * t
            if x < -t or y < -t or x > VW or y > VH:
                continue
            self.rect(x, y, t, t, fill=FILL)
            q = rnd.random()
            if t >= 8:                                           # close up: the ground's marks
                if q < ore:
                    self.circle(x + t / 2, y + t / 2, t * 0.22, outline=LINE, width=K)
                elif q < ore + ice:
                    self.line([(x + 3, y + t - 4), (x + t / 2, y + 3), (x + t - 3, y + t - 4)], WHITE)
                elif q < ore + ice + glow:
                    self.poly([(x + t / 2, y + 2), (x + t - 3, y + t / 2), (x + t / 2, y + t - 2), (x + 3, y + t / 2)], fill=WHITE)
                elif q < 0.5:
                    self.line([(x + 3 + q * 8, y + 5 + q * 10), (x + 6 + q * 8, y + 5 + q * 10)], DIM)
            elif q < ore + ice:
                d.point(self.p(x + t / 2, y + t / 2), fill=LINE if q < ore else WHITE)
        w = K if t < 8 else K + 1
        for (i, j) in cells:                                     # the bright edge
            x, y = cx + i * t, cy + j * t
            for (di, dj, a, b) in ((0, -1, (x, y), (x + t, y)), (1, 0, (x + t, y), (x + t, y + t)), (0, 1, (x, y + t), (x + t, y + t)), (-1, 0, (x, y), (x, y + t))):
                if (i + di, j + dj) not in cells:
                    d.line([self.p(*a), self.p(*b)], fill=LINE, width=w)
        return cells

    def ship(self, x, y, ang, s, flame=True, puffs=True):
        """A small rocket, nose along ang; s: canvas px a unit (the hull is 6 x 14 units)."""
        def R(px, py):
            return (x + (px * math.cos(ang) - py * math.sin(ang)) * s, y + (px * math.sin(ang) + py * math.cos(ang)) * s)
        if flame:
            self.poly([R(-7, -1.6), R(-12.5, 0), R(-7, 1.6)], fill=WHITE)
            self.poly([R(-7, -2.4), R(-10.5, 0), R(-7, 2.4)], outline=LINE)
        hull = [R(7, 0), R(4, -2.6), R(-5, -3), R(-7, -5.5), R(-7, 5.5), R(-5, 3), R(4, 2.6)]
        self.poly(hull, fill=BG)
        self.line(hull + [hull[0]], WHITE, 1)
        self.line([R(2.5, -2.7), R(2.5, 2.7)], LINE)
        self.line([R(-3, -2.9), R(-3, 2.9)], LINE)
        self.circle(*R(4.2, 0), max(1.0, 0.9 * s), outline=LINE, width=K)
        if puffs:                                                # the small space boosters, pushing the tail round
            for side in (-1, 1):
                a, b = R(5, 2.9 * side), R(5.6, 5.2 * side)
                self.line([a, b], LINE)
        return R

    def loose(self, x, y, r, ang, tail):
        self.line([(x, y), (x - tail * math.cos(ang), y - tail * math.sin(ang))], DIM)
        pts = [(x + r * (0.8 + 0.25 * math.sin(k * 2.1)) * math.cos(k * 1.047), y + r * (0.8 + 0.25 * math.sin(k * 2.1)) * math.sin(k * 1.047)) for k in range(6)]
        self.poly(pts, fill=FILL, outline=GREY)

    def button(self, x, y, w, h, s, on=True):
        self.rect(x, y, w, h, fill=BG, outline=LINE if on else DIM, width=K)
        self.text(x + w / 2, y + h / 2, s, f_h, WHITE if on else DIM, "mm")

    def stick(self, x, y):
        self.circle(x, y, 26, outline=DIM, width=K)
        self.circle(x, y, 9, outline=DIM, width=K)


# ======================= 1. flying: THE BELT, the 20% view (a tile is 3.2 canvas px)
a = Screen(CAP, 3.2)
a.stars(420, 1)
a.circle(388, 70, 58, outline=FAINT, width=2 * K)                 # the look's background: a ringed giant, far off
d.ellipse((276 * K, 49 * K, 500 * K, 91 * K), outline=FAINT, width=2 * K)
a.rock(-70, 150, 62, 11, caves=9, ore=0.06)                       # a giant, mostly off the left edge
a.rock(300, 205, 14, 5, ore=0.1)
a.rock(118, 52, 9, 7, ore=0.02, ice=0.12)
a.rock(420, 150, 11, 9, ore=0.08)
a.rock(200, 235, 6, 12)
a.rock(346, 30, 5, 14, ice=0.2)
for (x, y, r, sd) in ((150, 150, 1.6, 20), (162, 143, 1.2, 21), (171, 156, 2.0, 22), (156, 163, 1.3, 23), (262, 92, 1.8, 24), (274, 100, 1.2, 25), (452, 232, 1.9, 26), (440, 244, 1.3, 27), (236, 28, 1.5, 28)):
    a.rock(x, y, r, sd)
# a derelict lying part sunk in a rock
dx, dy, da = 302, 190, -0.5
def DR(px, py):
    return (dx + (px * math.cos(da) - py * math.sin(da)) * 3.2, dy + (px * math.sin(da) + py * math.cos(da)) * 3.2)
hull = [DR(9, 0), DR(5, -3), DR(-6, -3.4), DR(-8, -6), DR(-8, 6), DR(-6, 3.4), DR(5, 3)]
a.poly(hull, fill=BG); a.line(hull + [hull[0]], GREY, 1); a.line([DR(2, -3), DR(2, 3)], DIM); a.line([DR(-3, -3.3), DR(-3, 3.3)], DIM)
for (x, y) in ((92, 218), (99, 224), (88, 229), (104, 214), (110, 226)):      # junk
    a.rect(x, y, 4, 4, outline=GREY, width=K)
for (x, y) in ((226, 172), (384, 232), (60, 30)):                          # fuel canisters
    a.rect(x - 2.5, y - 4, 5, 8, outline=WHITE, width=K); a.line([(x - 1.5, y), (x + 1.5, y)], WHITE); a.line([(x, y - 1.5), (x, y + 1.5)], WHITE)
for (x, y, r, an, tl) in ((212, 118, 4, 0.4, 16), (330, 118, 3, 2.6, 12), (250, 200, 2.5, 1.2, 9), (140, 104, 3, -1.0, 12), (404, 196, 2.5, 3.6, 10), (182, 196, 2, 0.2, 8), (300, 62, 2, 2.0, 7)):
    a.loose(x, y, r, an, tl)
# the ship has just knocked a loose rock away
R = a.ship(262, 142, -0.62, 3.2)
a.loose(292, 124, 4.5, -0.45, 26)
for k in range(5):
    bx, by = 281 + k * 1.5, 131 - k * 2.2
    d.point(a.p(bx + (k % 2) * 3, by), fill=WHITE)
a.line([(278, 127), (283, 131)], WHITE); a.line([(284, 124), (286, 129)], WHITE)
# HUD
a.text(6, 5, "FUEL", f_h, LINE); a.rect(34, 6, 64, 8, outline=LINE, width=K); a.rect(35, 7, 44, 6, fill=LINE)
a.text(104, 5, "17 / 24", f_h, WHITE)
a.text(6, 18, "SPEED 410", f_h, LINE)
a.text(VW / 2, 16, "THE BELT", font(13 * K, True), WHITE, "mm")
mx, my, mc = VW - 62, 6, 17                                               # the small map
for r in range(3):
    for c in range(3):
        a.rect(mx + c * mc, my + r * mc, mc, mc, outline=LINE if (r, c) == (0, 1) else DIM, width=K)
a.circle(mx + 1.6 * mc, my + 0.6 * mc, 1.6, fill=WHITE)                   # the ship
a.circle(mx + 1.5 * mc, my + 1.5 * mc, 4, outline=WHITE, width=K)          # home, in the middle
a.circle(mx + 2.5 * mc, my + 0.5 * mc, 2.5, outline=WHITE, width=K)        # the moon
a.text(mx + 1.5 * mc, my + 3 * mc + 2, "HOME: MIDDLE", f_s, LINE, "ma")
a.stick(52, VH - 46); a.text(52, VH - 13, "POINT", f_s, DIM, "mm")
a.stick(VW - 52, VH - 46); a.text(VW - 52, VH - 13, "THRUST", f_s, DIM, "mm")
a.button(VW / 2 - 62, VH - 24, 58, 18, "DOCK")
a.button(VW / 2 + 4, VH - 24, 58, 18, "EXIT", False)

img.paste(a.img, (0, a.at))
# ======================= 2. out of the ship: the digging view (a tile is 16 canvas px)
top2 = CAP * 2 + VH * K
b = Screen(top2, 16)
b.stars(160, 2)
b.circle(400, 20, 150, outline=FAINT, width=2 * K)
cells = b.rock(388, 150, 11.5, 31, caves=2, ore=0.07, ice=0.05, glow=0.012)
# the ship at rest, big, at the left
Rb = b.ship(64, 150, -math.pi / 2, 9.5, flame=False, puffs=False)
b.circle(64, 150, 74, outline=FAINT, width=K)                               # its recharge ring
# the astronaut, floating, thrusting down-left to drift up-right; the beam cutting the rock
ax, ay = 196, 138
b.rect(ax - 5, ay - 10, 10, 20, fill=BG, outline=WHITE, width=K)
b.rect(ax - 3, ay - 8, 7, 5, outline=LINE, width=K)                        # visor
b.rect(ax - 8, ay - 6, 3, 11, outline=WHITE, width=K)                      # the pack
b.line([(ax - 7, ay + 6), (ax - 13, ay + 13)], WHITE); b.line([(ax - 9, ay + 6), (ax - 17, ay + 11)], LINE)
for k, (px, py) in enumerate(((-18, 15), (-22, 18), (-25, 14), (-28, 20))):
    b.circle(ax + px, ay + py, 1.2 + k * 0.4, outline=DIM, width=K)
hit = (263, 147)
b.line([(ax + 5, ay - 2), hit], WHITE)
b.rect(hit[0] - 1.5, hit[1] - 1.5, 3, 3, fill=WHITE)
for (ox, oy) in ((-6, -7), (-9, 3), (-4, 8), (-11, -2)):
    b.line([(hit[0] + ox, hit[1] + oy), (hit[0] + ox * 1.5, hit[1] + oy * 1.5)], LINE)
b.line([(266, 140), (272, 147), (268, 154)], LINE)                          # cracks on the tile
# a buried part's glint, lit by the scanner
gx, gy = 340, 118
for r_, c_ in ((9, (70, 40, 20)), (6, (150, 90, 30))):
    b.circle(gx, gy, r_, outline=c_, width=K)
b.poly([(gx, gy - 3.5), (gx + 3.5, gy), (gx, gy + 3.5), (gx - 3.5, gy)], fill=ORANGE)
# pickups floating free, slowing to rest
for (x, y, c) in ((238, 120, LINE), (228, 166, WHITE), (246, 178, LINE)):
    b.rect(x - 3, y - 3, 6, 6, fill=BG, outline=c, width=K); b.line([(x - 6, y - 5), (x - 9, y - 8)], DIM)
b.loose(150, 48, 9, 0.5, 30); b.loose(250, 232, 6, 3.4, 20)
# HUD
b.text(6, 5, "ENERGY", f_h, LINE); b.rect(44, 6, 64, 8, outline=LINE, width=K); b.rect(45, 7, 50, 6, fill=LINE)
b.text(114, 5, "468", f_h, WHITE)
b.text(6, 18, "ORE 12   ICE 4   CRYSTAL 1", f_h, LINE)
b.button(VW - 86, 4, 40, 18, "MAP"); b.button(VW - 44, 4, 40, 18, "PACK")
b.stick(52, VH - 46); b.text(52, VH - 13, "FLY: ANY WAY", f_s, DIM, "mm")
b.stick(VW - 52, VH - 46); b.text(VW - 52, VH - 13, "AIM AND CUT", f_s, DIM, "mm")
b.button(VW / 2 - 62, VH - 24, 58, 18, "BOARD")
b.button(VW / 2 + 4, VH - 24, 58, 18, "SCAN")
b.text(64, 236, "YOUR SHIP", f_s, LINE, "mm")

img.paste(b.img, (0, b.at))
d = ImageDraw.Draw(img)
# captions
def cap(y, head, body):
    d.text((14, y + 9), head, font=f_cb, fill=WHITE)
    d.text((14, y + 35), body, font=f_c, fill=LINE)
cap(0, "1. FLYING, in THE BELT (mock-up, not the game)",
    "The zoomed-out view. Blue-edged rocks are tiles and stay put. Grey ones with tails drift and get knocked about. Far behind: the zone's own background.")
cap(top2 - CAP, "2. OUT OF THE SHIP, same place, no loading (mock-up)",
    "The ship stops, the view closes in, and it is the digging game: same laser, ore, glints and pack. The jetpack pushes any way the stick points.")
img.save("/mnt/user-data/outputs/m6_view_mock.png")
print(img.size)
