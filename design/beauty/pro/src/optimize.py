"""Palette-quantise the rendered PNGs in place (no external tools)."""
import glob, sys
from PIL import Image

total = 0
for f in glob.glob(sys.argv[1] + '/*.png'):
    im = Image.open(f).convert('RGB')
    im.quantize(colors=128, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).save(f, optimize=True)
    total += len(open(f, 'rb').read())
print(f'png total {total / 1e6:.1f} MB')
