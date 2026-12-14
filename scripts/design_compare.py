#!/usr/bin/env python3
"""Side-by-side + overlay of a design reference JPEG and a captured PNG.

usage: design_compare.py REFERENCE.jpeg CAPTURE.png OUT.png
Both are scaled to the reference size; output = [reference | capture | 50% overlay].
"""
import sys
from PIL import Image

ref, cap, out = sys.argv[1:4]
r = Image.open(ref).convert("RGB")
c = Image.open(cap).convert("RGB").resize(r.size)
ov = Image.blend(r, c, 0.5)
sheet = Image.new("RGB", (r.width * 3, r.height), "white")
for i, im in enumerate((r, c, ov)):
    sheet.paste(im, (i * r.width, 0))
sheet.save(out)
