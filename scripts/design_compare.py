"""Compare one capture with a reference (a PNG export of a Figma V3.1 frame) without stretching it."""

import argparse
from pathlib import Path

from PIL import Image


def compare(reference, capture, out):
    if out.exists() and any(out.samefile(p) for p in (reference, capture)):
        raise ValueError("Output must be separate from both inputs")
    with Image.open(reference) as source, Image.open(capture) as shot:
        # Allow rounding to the nearest pixel at either density.
        if abs(shot.width * source.height - shot.height * source.width) > max(
                *source.size, *shot.size):
            raise ValueError(
                f"Aspect mismatch: reference {source.size}, capture {shot.size}. "
                "Recapture at the reference aspect ratio."
            )
        ref = source.convert("RGB")
        actual = shot.convert("RGB").resize(ref.size, Image.Resampling.LANCZOS)
    sheet = Image.new("RGB", (ref.width * 3, ref.height))
    for i, panel in enumerate((ref, actual, Image.blend(ref, actual, 0.5))):
        sheet.paste(panel, (i * ref.width, 0))
    sheet.save(out)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path, metavar="REFERENCE.png")
    parser.add_argument("capture", type=Path, metavar="CAPTURE.png")
    parser.add_argument("out", type=Path, metavar="OUT.png")
    args = parser.parse_args()
    try:
        compare(args.reference, args.capture, args.out)
    except ValueError as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
