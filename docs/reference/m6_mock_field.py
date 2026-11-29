"""Mock of milestone 6's space field, drawn from the draft spec's rules (docs/tech-spec-m6.md).
NOT the game's generator: a picture to judge the layout and the spread by."""
import math, random
from PIL import Image, ImageDraw, ImageFont

random.seed(6)
Z = 768                      # tiles a zone
S = 0.56                     # px a tile
M = 96                       # margin px
PANEL = 430                  # legend panel width
F = int(3 * Z * S)
W, H = M * 2 + F + PANEL - 40, M * 2 + F + 10
PURPLE_DIM, PURPLE_TXT = (86, 62, 120), (160, 130, 200)
BG, DIM, LINE, WHITE = (15, 20, 36), (44, 74, 107), (111, 183, 232), (242, 246, 250)
FILL, FAINT, GREY, YELLOW = (22, 34, 58), (30, 46, 74), (167, 175, 184), (255, 216, 74)
MOVER = (120, 150, 190)

img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)
def font(n, bold=False):
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf" % ("-Bold" if bold else ""), n)
f_s, f_m, f_b, f_t = font(13), font(15), font(17, True), font(24, True)

def P(x, y):                 # tiles (0,0 top-left of the field) -> px
    return (M + x * S, M + y * S)

LOOKS = [["SPIRAL GALAXY", "THE BELT", "MANY MOONS"],
         ["SHIP GRAVEYARD", "HOME ORBIT", "BINARY STAR"],
         ["THE BELT", "SPIRAL GALAXY", "SHIP GRAVEYARD"]]
DISCS = ((1.5 * Z, 1.5 * Z, 110), (2.5 * Z, 0.5 * Z, 70))    # tiles: each planet as it is drawn in the field
#            small rock giant junk derelict piece canister loose
COUNTS = {"HOME ORBIT":     (30, 4, 0, 14, 0, 1, 8, 40),
          "THE BELT":       (90, 22, 1, 4, 0, 1, 3, 70),
          "SHIP GRAVEYARD": (25, 6, 0, 20, 3, 3, 4, 50),
          "SPIRAL GALAXY":  (15, 5, 2, 2, 1, 1, 2, 15),
          "BINARY STAR":    (30, 10, 1, 2, 1, 2, 2, 25),
          "MANY MOONS":     (20, 8, 2, 2, 0, 1, 2, 20)}
NOTE = {"HOME ORBIT": "junk, canisters, small rocks. safe",
        "THE BELT": "a wall of rock to thread. ore, ice",
        "SHIP GRAVEYARD": "derelicts, ship pieces, modules",
        "SPIRAL GALAXY": "few bodies, giants with caves",
        "BINARY STAR": "ice, crystal, the best loot",
        "MANY MOONS": "the moon. giants round it"}

# ---- faint emblem of each look's background, behind everything
def emblem(look, cx, cy):
    c = FAINT
    if look == "SPIRAL GALAXY":
        for arm in range(2):
            pts = []
            for i in range(90):
                t = i / 12.0
                r = 6 + 17 * t
                a = t + arm * math.pi
                pts.append((cx + r * math.cos(a), cy + r * 0.62 * math.sin(a)))
            d.line(pts, fill=c, width=7)
    elif look == "BINARY STAR":
        d.ellipse((cx - 95, cy - 70, cx + 5, cy + 30), outline=c, width=7)
        d.ellipse((cx + 20, cy + 0, cx + 90, cy + 70), outline=c, width=7)
    elif look == "MANY MOONS":
        for (ox, oy, r) in ((-110, 90, 34), (-40, 130, 20), (-150, 20, 14)):
            d.ellipse((cx + ox - r, cy + oy - r, cx + ox + r, cy + oy + r), outline=c, width=6)
    elif look == "THE BELT":
        d.ellipse((cx - 70, cy - 70, cx + 70, cy + 70), outline=c, width=7)
        d.ellipse((cx - 135, cy - 26, cx + 135, cy + 26), outline=c, width=6)
    elif look == "SHIP GRAVEYARD":
        for (ox, oy, r) in ((-60, -20, 70), (30, 10, 85), (90, -40, 55), (-10, 60, 60)):
            d.ellipse((cx + ox - r, cy + oy - r * 0.6, cx + ox + r, cy + oy + r * 0.6), outline=c, width=5)
    elif look == "HOME ORBIT":
        pass                                  # the planet's rim is drawn for real, below

for r in range(3):
    for c in range(3):
        x, y = P((c + 0.5) * Z, (r + 0.5) * Z)
        emblem(LOOKS[r][c], x, y)

# ---- lanes: kept clear of every body
lanes_v, lanes_h = {}, {}
for c in range(3):
    lanes_v[c] = [c * Z + random.randint(120, 300), c * Z + random.randint(460, 650)]
for r in range(3):
    lanes_h[r] = [r * Z + random.randint(120, 300), r * Z + random.randint(460, 650)]
LANE = 14
def in_lane(x, y, rad):
    c, r = min(2, int(x // Z)), min(2, int(y // Z))
    return any(abs(x - lx) < LANE / 2 + rad for lx in lanes_v[c]) or any(abs(y - ly) < LANE / 2 + rad for ly in lanes_h[r])

MOON = (2.5 * Z, 0.5 * Z, 10)                # tiles: centre and radius of the moon's disc
ARRIVE = (-9999, -9999)               # where a ship comes up from home
placed = []                                    # (x, y, rad)
def free(x, y, rad, zx, zy, gap=4):
    if x - rad < zx + 6 or y - rad < zy + 6 or x + rad > zx + Z - 6 or y + rad > zy + Z - 6:
        return False
    if in_lane(x, y, rad):
        return False
    for (qx, qy, qr) in DISCS:                     # clear round a planet: its air, and where ships come out
        if math.hypot(x - qx, y - qy) < qr * 1.3 + 45 + rad:
            return False
    if math.hypot(x - MOON[0], y - MOON[1]) < MOON[2] + rad + 20:
        return False
    if math.hypot(x - ARRIVE[0], y - ARRIVE[1]) < 40 + rad:
        return False
    return all(math.hypot(x - px, y - py) > rad + pr + gap for (px, py, pr) in placed)

def spot(look, zx, zy, rad, band=False):
    for _ in range(400):
        x = zx + random.uniform(0, Z)
        if band or look == "THE BELT":         # the belt: thick along the middle of its row
            y = zy + Z / 2 + random.gauss(0, Z * 0.2)
        else:
            y = zy + random.uniform(0, Z)
        if free(x, y, rad, zx, zy):
            placed.append((x, y, rad))
            return (x, y)
    return None

def blob(x, y, rad, lumps, outline, fill, width=1):
    ph = [random.uniform(0, 6.28) for _ in range(3)]
    pts = []
    for i in range(lumps):
        a = 6.283 * i / lumps
        r = rad * (0.78 + 0.16 * math.sin(3 * a + ph[0]) + 0.1 * math.sin(5 * a + ph[1]) + 0.07 * math.sin(9 * a + ph[2]))
        pts.append(P(x + r * math.cos(a), y + r * math.sin(a)))
    d.polygon(pts, fill=fill, outline=outline)
    if width > 1:
        d.line(pts + [pts[0]], fill=outline, width=width)

totals = dict(small=0, rock=0, giant=0, junk=0, derelict=0, piece=0, canister=0, loose=0)
draw_later = []
for r in range(3):
    for c in range(3):
        look = LOOKS[r][c]
        zx, zy = c * Z, r * Z
        n_small, n_rock, n_giant, n_junk, n_der, n_piece, n_can, n_loose = COUNTS[look]
        for _ in range(n_giant):
            rad = random.uniform(45, 100)
            at = spot(look, zx, zy, rad)
            if at:
                blob(at[0], at[1], rad, 48, LINE, FILL, 2)
                for _k in range(int(rad / 6)):                 # caves inside
                    a, rr = random.uniform(0, 6.28), random.uniform(0, rad * 0.55)
                    cx, cy = P(at[0] + rr * math.cos(a), at[1] + rr * math.sin(a))
                    w = random.uniform(2, 6)
                    d.ellipse((cx - w, cy - w * 0.6, cx + w, cy + w * 0.6), fill=BG)
                totals["giant"] += 1
        for _ in range(n_der):
            at = spot(look, zx, zy, 16)
            if at:
                draw_later.append(("derelict", at)); totals["derelict"] += 1
        for _ in range(n_piece):
            at = spot(look, zx, zy, 8)
            if at:
                draw_later.append(("piece", at)); totals["piece"] += 1
        for _ in range(n_rock):
            rad = random.uniform(5, 15)
            at = spot(look, zx, zy, rad)
            if at:
                blob(at[0], at[1], rad, 14, LINE, FILL); totals["rock"] += 1
        left = n_small
        while left > 0:                                        # small rocks in clusters
            k = min(left, random.randint(3, 7)); left -= k
            centre = spot(look, zx, zy, 3)
            if not centre:
                continue
            totals["small"] += 1
            x, y = P(*centre); d.ellipse((x - 1.5, y - 1.5, x + 1.5, y + 1.5), fill=LINE)
            for _k in range(k - 1):
                ox, oy = centre[0] + random.gauss(0, 14), centre[1] + random.gauss(0, 14)
                rad = random.uniform(1.5, 4)
                if free(ox, oy, rad, zx, zy, 1):
                    placed.append((ox, oy, rad)); totals["small"] += 1
                    x, y = P(ox, oy); q = max(1.0, rad * S)
                    d.ellipse((x - q, y - q, x + q, y + q), fill=LINE)
        for _ in range(n_junk):
            at = spot(look, zx, zy, 4)
            if at:
                x, y = P(*at); d.rectangle((x - 2, y - 2, x + 2, y + 2), outline=GREY); totals["junk"] += 1
        for _ in range(n_can):
            at = spot(look, zx, zy, 3)
            if at:
                draw_later.append(("canister", at)); totals["canister"] += 1
        for _ in range(n_loose):                               # loose things: they move, so lanes do not bind them
            x = zx + random.uniform(10, Z - 10)
            y = zy + (Z / 2 + random.gauss(0, Z * 0.22) if look == "THE BELT" else random.uniform(10, Z - 10))
            if not (zy + 8 < y < zy + Z - 8) or any(math.hypot(x - qx, y - qy) < qr * 1.3 + 6 for (qx, qy, qr) in DISCS):
                continue
            a = random.uniform(0, 6.28); px, py = P(x, y)
            d.line((px, py, px - 6 * math.cos(a), py - 6 * math.sin(a)), fill=DIM)
            d.point((px, py), fill=MOVER); d.point((px + 1, py), fill=MOVER)
            totals["loose"] += 1

for kind, at in draw_later:
    x, y = P(*at)
    if kind == "derelict":                                     # a hull: a white wedge with a tail
        a = random.uniform(0, 6.28)
        def R(px, py):
            return (x + px * math.cos(a) - py * math.sin(a), y + px * math.sin(a) + py * math.cos(a))
        d.polygon([R(11, 0), R(-7, 6), R(-4, 0), R(-7, -6)], fill=BG, outline=WHITE)
        d.line([R(11, 0), R(-7, 6), R(-4, 0), R(-7, -6), R(11, 0)], fill=WHITE, width=2)
    elif kind == "piece":
        d.polygon([(x, y - 6), (x + 6, y), (x, y + 6), (x - 6, y)], fill=BG, outline=WHITE)
    elif kind == "canister":
        d.line((x - 3, y, x + 3, y), fill=WHITE); d.line((x, y - 3, x, y + 3), fill=WHITE)

# ---- lanes, zone borders, the field's edge
for c in range(3):
    for lx in lanes_v[c]:
        for y in range(0, 3 * Z, 26):
            d.line((P(lx, y), P(lx, y + 9)), fill=DIM)
for r in range(3):
    for ly in lanes_h[r]:
        for x in range(0, 3 * Z, 26):
            d.line((P(x, ly), P(x + 9, ly)), fill=DIM)
for i in range(1, 3):
    d.line((P(i * Z, 0), P(i * Z, 3 * Z)), fill=DIM, width=2)
    d.line((P(0, i * Z), P(3 * Z, i * Z)), fill=DIM, width=2)
d.rectangle((P(0, 0), P(3 * Z, 3 * Z)), outline=LINE, width=2)

# ---- the two planets: discs in the field, each the way into its own round flight view
def disc(q, name, sub):
    cx, cy = P(q[0], q[1]); rad = q[2] * S
    air = rad * 1.3
    d.ellipse((cx - air, cy - air, cx + air, cy + air), fill=(11, 15, 28), outline=DIM, width=2)   # the top of its air
    d.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), fill=FILL, outline=WHITE, width=3)
    d.text((cx, cy - 8), name, font=f_b, fill=WHITE, anchor="mm")
    d.text((cx, cy + 11), sub, font=f_s, fill=LINE, anchor="mm")
    return cx, cy, rad, air
cx, cy, rad, air = disc(DISCS[0], "HOME", "the planet")
for k in range(6):                                                                    # its six zones, round the rim
    a0 = 6.283 * k / 6 + 0.52
    d.line((cx + (rad - 7) * math.cos(a0), cy + (rad - 7) * math.sin(a0), cx + (rad + 6) * math.cos(a0), cy + (rad + 6) * math.sin(a0)), fill=WHITE, width=2)
for k in range(8):                                                                    # out, on any side
    a0 = 6.283 * k / 8 + 0.39
    ux, uy = math.cos(a0), math.sin(a0)
    a1 = (cx + ux * (air + 8), cy + uy * (air + 8)); a2 = (cx + ux * (air + 40), cy + uy * (air + 40))
    d.line((a1, a2), fill=YELLOW, width=2)
    qx_, qy_ = -uy, ux
    d.polygon([a2, (a2[0] - ux * 9 + qx_ * 5, a2[1] - uy * 9 + qy_ * 5), (a2[0] - ux * 9 - qx_ * 5, a2[1] - uy * 9 - qy_ * 5)], fill=YELLOW)
for n, line in enumerate(("up from any side of the planet: you are", "in space on that side of it. Fly into it:", "you come down over the side you came from.")):
    d.text((cx, cy + air + 62 + n * 16), line, font=f_s, fill=YELLOW, anchor="mm")
mx, my, mrad, mair = disc(DISCS[1], "MOON", "2nd planet")

# ---- the barrier round the field
x0, y0 = P(0, 0); x1, y1 = P(3 * Z, 3 * Z)
for k in range(0, int((x1 - x0) * 2 + (y1 - y0) * 2), 9):
    t = k
    side = x1 - x0
    if t < side: a_, b_ = (x0 + t, y0 - 4), (x0 + t + 5, y0 - 13)
    elif t < 2 * side: a_, b_ = (x1 + 4, y0 + t - side), (x1 + 13, y0 + t - side + 5)
    elif t < 3 * side: a_, b_ = (x0 + t - 2 * side, y1 + 4), (x0 + t - 2 * side + 5, y1 + 13)
    else: a_, b_ = (x0 - 4, y0 + t - 3 * side), (x0 - 13, y0 + t - 3 * side + 5)
    d.line((a_, b_), fill=PURPLE_DIM, width=2)
d.rectangle((x0 - 15, y0 - 15, x1 + 15, y1 + 15), outline=PURPLE_DIM, width=2)
d.text(((x0 + x1) / 2, y1 + 32), "THE BARRIER: an anomaly no ship can fly through. One day a found thing opens a gap, and a new planet's cells lie beyond.", font=f_s, fill=PURPLE_TXT, anchor="mm")

# ---- zone names and what each favours
for r in range(3):
    for c in range(3):
        look = LOOKS[r][c]
        x, y = P(c * Z + 14, r * Z + 12)
        tw = max(d.textlength(look, font=f_b), d.textlength(NOTE[look], font=f_s))
        d.rectangle((x - 4, y - 3, x + tw + 6, y + 40), fill=BG)
        d.text((x, y), look, font=f_b, fill=WHITE)
        d.text((x, y + 21), NOTE[look], font=f_s, fill=LINE)
for r, name in enumerate(()):
    x, y = P(0, (r + 0.5) * Z)
    d.text((x - 12, y), name, font=f_m, fill=DIM, anchor="rm")


# ---- scale: what one screen covers
sx, sy = P(0.5 * Z - 75, 1 * Z + 560)
d.rectangle((sx, sy, sx + 150 * S, sy + 84 * S), outline=YELLOW, width=2)
d.text((sx + 150 * S + 6, sy + 6), "one screen while flying", font=f_s, fill=YELLOW)
d.text((sx + 150 * S + 6, sy + 22), "(150 x 84 tiles)", font=f_s, fill=YELLOW)
ex, ey = sx + 40, sy + 84 * S + 14
d.rectangle((ex, ey, ex + 30 * S, ey + 17 * S), outline=YELLOW, width=1)
d.text((ex + 30 * S + 6, ey - 3), "one screen out of the ship", font=f_s, fill=YELLOW)

# ---- the panel
px = M + F + 34
y = M
d.text((px, y), "SPACE: home in the middle", font=f_t, fill=WHITE); y += 34
for line in ("Mock-up from the draft spec's rules.", "Not the game's generator: counts and", "places are first guesses to react to."):
    d.text((px, y), line, font=f_s, fill=LINE); y += 17
y += 14
d.text((px, y), "STAYS PUT (the dig world's tiles)", font=f_b, fill=WHITE); y += 28
def row(draw, label, n, note):
    global y
    draw(px + 12, y + 9)
    d.text((px + 34, y), "%s   %s" % (label, n), font=f_m, fill=WHITE)
    d.text((px + 34, y + 18), note, font=f_s, fill=LINE)
    y += 44
def g_giant(x, yy):
    d.ellipse((x - 11, yy - 9, x + 11, yy + 9), fill=FILL, outline=LINE, width=2); d.ellipse((x - 4, yy - 2, x + 2, yy + 2), fill=BG)
def g_rock(x, yy): d.ellipse((x - 6, yy - 5, x + 6, yy + 5), fill=FILL, outline=LINE)
def g_small(x, yy):
    for o in ((-5, 2), (0, -3), (4, 3), (6, -2)): d.ellipse((x + o[0] - 1.5, yy + o[1] - 1.5, x + o[0] + 1.5, yy + o[1] + 1.5), fill=LINE)
def g_junk(x, yy): d.rectangle((x - 3, yy - 3, x + 3, yy + 3), outline=GREY)
def g_der(x, yy): d.line([(x + 11, yy), (x - 7, yy + 6), (x - 4, yy), (x - 7, yy - 6), (x + 11, yy)], fill=WHITE, width=2)
def g_piece(x, yy): d.polygon([(x, yy - 6), (x + 6, yy), (x, yy + 6), (x - 6, yy)], fill=BG, outline=WHITE)
def g_can(x, yy): d.line((x - 4, yy, x + 4, yy), fill=WHITE); d.line((x, yy - 4, x, yy + 4), fill=WHITE)
def g_loose(x, yy):
    for o in ((-6, 3), (2, -2), (7, 4)):
        d.line((x + o[0], yy + o[1], x + o[0] - 6, yy + o[1] - 3), fill=DIM); d.ellipse((x + o[0] - 1, yy + o[1] - 1, x + o[0] + 1, yy + o[1] + 1), fill=MOVER)
def g_lane(x, yy):
    for k in range(3): d.line((x - 11 + k * 9, yy, x - 6 + k * 9, yy), fill=DIM, width=2)
row(g_giant, "Giant asteroid", totals["giant"], "80 to 200 tiles. caves, crystals, a hard core")
row(g_rock, "Rock", totals["rock"], "10 to 30 tiles. parts buried in it")
row(g_small, "Small rock", totals["small"], "3 to 8 tiles, in clusters")
row(g_junk, "Junk", totals["junk"], "scrap: soft, often a module")
row(g_der, "Derelict ship", totals["derelict"], "a hull with a hold of loot")
row(g_piece, "Ship piece", totals["piece"], "a part for the fabricator")
y += 6
d.text((px, y), "MOVES (has inertia, can be bumped)", font=f_b, fill=WHITE); y += 28
row(g_loose, "Loose rock and debris", "about %d" % totals["loose"], "drifts. the ship knocks it flying")
row(g_can, "Fuel canister", totals["canister"], "fly through it: fuel")
d.text((px + 34, y), "and later: creatures (fights)", font=f_s, fill=LINE); y += 30
d.text((px, y), "OTHER MARKS", font=f_b, fill=WHITE); y += 28
row(g_lane, "Clear lane", "", "nothing fixed lies on it: a way through")
d.rectangle((px + 2, y + 2, px + 22, y + 14), outline=YELLOW, width=2)
d.text((px + 34, y), "What one screen shows", font=f_m, fill=WHITE); y += 34
y += 8
d.text((px, y), "FOR SIZE", font=f_b, fill=WHITE); y += 26
for line in ("A zone is 768 tiles a side; all nine", "are one field. In it a planet is a disc", "about a fifth of its real size: flying", "into it opens the round flight view you", "have today, and the change is made while", "the view is pulled far back, where the", "planet is that small anyway.", "Edge to edge: about a minute."):
    d.text((px, y), line, font=f_s, fill=LINE); y += 17

img.save("/mnt/user-data/outputs/m6_field_mock.png")
print(totals, img.size)
