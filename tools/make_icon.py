# Fern & Fiction app icon: trail-map valley, flat silkscreen inks. Authored geometry, no source images.
import sys, math
from PIL import Image, ImageDraw
out = sys.argv[1]
S = 1024
SS = 4  # supersample for clean edges
W = S * SS
img = Image.new("RGB", (W, W), (0x7F, 0xA6, 0xB5))  # lake sky
d = ImageDraw.Draw(img)
def P(pts): return [(x * SS, y * SS) for x, y in pts]
# sun
cx, cy, r = 720, 300, 120
d.ellipse(P([(cx - r, cy - r), (cx + r, cy + r)]), fill=(0xE7, 0xA2, 0x3B))
# far ridge
d.polygon(P([(0, 520), (150, 400), (300, 480), (470, 330), (640, 450), (820, 370), (1024, 470), (1024, 1024), (0, 1024)]), fill=(0x5E, 0x87, 0x98))
# mid ridge (pine)
d.polygon(P([(0, 620), (200, 520), (380, 600), (560, 530), (760, 620), (900, 560), (1024, 600), (1024, 1024), (0, 1024)]), fill=(0x2F, 0x4A, 0x3A))
# meadow
d.polygon(P([(0, 730), (260, 700), (520, 740), (780, 695), (1024, 725), (1024, 1024), (0, 1024)]), fill=(0xDC, 0xE4, 0xCF))
# dashed rust trail: bezier from the ridge gap down to the cottage door
def bez(t, p0, p1, p2, p3):
    u = 1 - t
    return (u**3*p0[0] + 3*u*u*t*p1[0] + 3*u*t*t*p2[0] + t**3*p3[0],
            u**3*p0[1] + 3*u*u*t*p1[1] + 3*u*t*t*p2[1] + t**3*p3[1])
pts = [bez(i / 600, (560, 712), (610, 800), (650, 900), (480, 905)) for i in range(601)]
on, acc = True, 0.0
for a, b in zip(pts, pts[1:]):
    acc += math.dist(a, b)
    if on:
        x, y = b; rr = 12
        d.ellipse(P([(x - rr, y - rr), (x + rr, y + rr)]), fill=(0xC6, 0x55, 0x3A))
    if acc > (30 if on else 24): on, acc = not on, 0.0
# cottage
d.polygon(P([(250, 800), (370, 700), (490, 800)]), fill=(0xC6, 0x55, 0x3A))
d.rectangle(P([(272, 798), (468, 935)]), fill=(0xF2, 0xE6, 0xC9))
d.rectangle(P([(300, 830), (350, 880)]), fill=(0x2F, 0x4A, 0x3A))
d.rectangle(P([(400, 855), (445, 935)]), fill=(0x1B, 0x1F, 0x1D))
img.resize((S, S), Image.LANCZOS).save(out, "PNG")
