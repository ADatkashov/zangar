"""Compare one capture without stretching it, or inventory original JPEGs."""

import argparse
import hashlib
import json
import re
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def inventory():
    for role in ("client", "business", "pro"):
        directory = ROOT / "design/home-services" / role
        files = [p for p in directory.iterdir() if p.suffix.lower() in {".jpg", ".jpeg"}]
        for path in sorted(files, key=lambda p: list(map(int, re.findall(r"\d+", p.name)))):
            with Image.open(path) as image:
                image.load()
                yield {
                    "file": path.relative_to(ROOT).as_posix(),
                    "width": image.width, "height": image.height,
                    "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
                }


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
    parser.add_argument("--inventory", action="store_true")
    parser.add_argument("paths", nargs="*", type=Path, metavar="PATH")
    args = parser.parse_args()
    if args.inventory and not args.paths:
        print(json.dumps(list(inventory()), ensure_ascii=False, indent=2))
    elif not args.inventory and len(args.paths) == 3:
        try:
            compare(*args.paths)
        except ValueError as error:
            parser.error(str(error))
    else:
        parser.error("Provide REFERENCE.jpeg CAPTURE.png OUT.png or --inventory")


if __name__ == "__main__":
    main()
