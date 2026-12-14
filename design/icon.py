"""Fern & Fiction app icon: one trailhead cottage, door open onto a lit doorway, the dashed trail leading in.
Six flat inks from Theme.swift. Drawn 4x and scaled down for clean edges. Usage: icon.py <out.png> [preview.png]"""
import sys
from PIL import Image, ImageDraw

PINE, MARIGOLD, RUST, LAKE, OAT, CHARCOAL = "#2F4A3A", "#E7A23B", "#C6553A", "#7FA6B5", "#F2E6C9", "#1B1F1D"
MEADOW = "#DCE3CC"  # the day meadow (Valley.day.meadow)
S = 4
W = 1024 * S


def p(*pts):
    return [(x * S, y * S) for x, y in pts]


img = Image.new("RGB", (W, W), LAKE)
d = ImageDraw.Draw(img)

# Sun, low behind the ridge.
d.ellipse([(700 * S, 150 * S), (900 * S, 350 * S)], fill=MARIGOLD)
# Far ridge (lake darkened) and the pine ridge.
d.polygon(p((0, 470), (170, 330), (330, 430), (520, 250), (720, 420), (880, 320), (1024, 400), (1024, 1024), (0, 1024)),
          fill="#5E8696")
d.polygon(p((0, 560), (210, 430), (420, 540), (620, 410), (840, 530), (1024, 460), (1024, 1024), (0, 1024)), fill=PINE)
# Meadow.
d.polygon(p((0, 690), (300, 650), (560, 680), (820, 640), (1024, 670), (1024, 1024), (0, 1024)), fill=MEADOW)

# The cottage, big and central.
cx = 512
wall_l, wall_r, wall_t, wall_b = cx - 190, cx + 190, 560, 860
d.polygon(p((cx - 250, wall_t + 8), (cx, 330), (cx + 250, wall_t + 8)), fill=RUST)          # roof
d.rectangle([(wall_l * S, wall_t * S), (wall_r * S, wall_b * S)], fill=OAT)                  # walls
d.rectangle([(wall_l * S, wall_t * S), (wall_r * S, (wall_t + 14) * S)], fill="#D9C9A4")     # eave shadow
# Window.
d.rectangle([((cx + 60) * S, 620 * S), ((cx + 150) * S, 710 * S)], fill=PINE)
d.rectangle([((cx + 101) * S, 620 * S), ((cx + 109) * S, 710 * S)], fill=OAT)
d.rectangle([((cx + 60) * S, 661 * S), ((cx + 150) * S, 669 * S)], fill=OAT)
# Doorway lit marigold, the door folded open toward its hinge (as in the app's door animation).
door_l, door_r, door_t = cx - 130, cx - 20, 650
d.rectangle([(door_l * S, door_t * S), (door_r * S, wall_b * S)], fill=MARIGOLD)
d.polygon(p((door_l, door_t), (door_l + 26, door_t + 14), (door_l + 26, wall_b - 6), (door_l, wall_b)), fill=CHARCOAL)
# Blaze on the gable: the trail's mark.
d.polygon(p((cx, 430), (cx + 34, 464), (cx, 498), (cx - 34, 464)), fill=MARIGOLD)

# Dashed trail from the bottom edge to the doorstep: rounded dashes with meadow between, like the village trail.
import math
trail = [(250, 1080), (300, 1010), (370, 960), (437, 880)]
pts = []
for (x0, y0), (x1, y1) in zip(trail, trail[1:]):
    n = int(math.dist((x0, y0), (x1, y1)))
    pts += [(x0 + (x1 - x0) * t / n, y0 + (y1 - y0) * t / n) for t in range(n)]
dash, gap, width = 30, 56, 34
i = 0
while i < len(pts):
    seg = pts[i:i + dash]
    if len(seg) > 1:
        (ax, ay), (bx, by) = seg[0], seg[-1]
        d.line([(ax * S, ay * S), (bx * S, by * S)], fill=RUST, width=width * S)
        r = width * S // 2
        for x, y in (seg[0], seg[-1]):
            d.ellipse([(x * S - r, y * S - r), (x * S + r, y * S + r)], fill=RUST)
    i += dash + gap
# Doorstep.
d.rectangle([((door_l - 10) * S, wall_b * S), ((door_r + 10) * S, (wall_b + 14) * S)], fill="#B9AE92")

out = img.resize((1024, 1024), Image.LANCZOS)
out.save(sys.argv[1])
if len(sys.argv) > 2:
    sheet = Image.new("RGB", (1024 + 40 + 180 + 40 + 120 + 40 + 60 + 40, 1024 + 80), "#F4F4F4")
    x = 40
    for size in (1024, 180, 120, 60):
        sheet.paste(out.resize((size, size), Image.LANCZOS), (x, 40))
        x += size + 40
    sheet.save(sys.argv[2])
