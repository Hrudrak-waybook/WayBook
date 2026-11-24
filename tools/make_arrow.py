"""Generate WayBook-Arrow.tga (128x128, 32-bit uncompressed BGRA, top-left origin)
and tools/arrow-preview.png. Run: python tools/make_arrow.py
"""
import os
import struct
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
TGA_PATH = os.path.join(ROOT, "WayBook-Arrow.tga")
PREVIEW_PATH = os.path.join(HERE, "arrow-preview.png")

SIZE = 128
SS = 8                      # supersample factor
BIG = SIZE * SS
SCALE = 104 / 84.0          # px per viewBox unit; shape is 84 wide -> 104 px
CX, CY = 50.0, 47.0         # centre of shape bounding box (x 8..92, y 8..86)

LEFT = [(50, 8), (50, 62), (8, 86)]
RIGHT = [(50, 8), (92, 86), (50, 62)]
OUTLINE = [(50, 8), (92, 86), (50, 62), (8, 86)]
C_LEFT = (0xF3, 0xC4, 0x4E)
C_RIGHT = (0xBE, 0x8E, 0x2A)
C_LINE = (0x57, 0x40, 0x0F)
STROKE = 3


def pts(poly):
    return [((x - CX) * SCALE * SS + BIG / 2, (y - CY) * SCALE * SS + BIG / 2)
            for x, y in poly]


def stroke(draw, poly, fill):
    p = pts(poly)
    w = round(STROKE * SCALE * SS)
    draw.line(p + [p[0], p[1]], fill=fill, width=w, joint="curve")


# Colour layer on a solid outline-colour canvas, so edge pixels blend toward
# the outline colour instead of black (no dark fringe).
color = Image.new("RGB", (BIG, BIG), C_LINE)
d = ImageDraw.Draw(color)
d.polygon(pts(LEFT), fill=C_LEFT)
d.polygon(pts(RIGHT), fill=C_RIGHT)
stroke(d, OUTLINE, C_LINE)

# Alpha mask from the same shapes (filled shape plus the stroke).
mask = Image.new("L", (BIG, BIG), 0)
m = ImageDraw.Draw(mask)
m.polygon(pts(OUTLINE), fill=255)
stroke(m, OUTLINE, 255)

color = color.resize((SIZE, SIZE), Image.LANCZOS)
mask = mask.resize((SIZE, SIZE), Image.LANCZOS)
img = color.convert("RGBA")
img.putalpha(mask)

# Fully transparent pixels get the outline colour (never black).
px = img.load()
for y in range(SIZE):
    for x in range(SIZE):
        if px[x, y][3] == 0:
            px[x, y] = C_LINE + (0,)

# Hand-written TGA: type 2, 32 bpp, descriptor 0x28 (8 alpha bits, top-left origin).
header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
body = bytearray()
for y in range(SIZE):
    for x in range(SIZE):
        r, g, b, a = px[x, y]
        body += bytes((b, g, r, a))
with open(TGA_PATH, "wb") as f:
    f.write(header + bytes(body))

img.save(PREVIEW_PATH)

# Verify by reading back.
with open(TGA_PATH, "rb") as f:
    data = f.read()
idlen, cmap, itype = data[0], data[1], data[2]
w, h = struct.unpack("<HH", data[12:16])
bpp, desc = data[16], data[17]
assert (idlen, cmap, itype) == (0, 0, 2)
assert (w, h, bpp, desc) == (128, 128, 32, 0x28)
assert len(data) == 18 + 128 * 128 * 4
print("wrote", TGA_PATH, len(data), "bytes;", w, "x", h, bpp, "bpp, descriptor", hex(desc))
