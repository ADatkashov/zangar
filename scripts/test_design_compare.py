import tempfile
import unittest
from pathlib import Path

from PIL import Image

from design_compare import compare, inventory


class ComparisonTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.ref, self.shot, self.out = (
            Path(directory.name) / f"{name}.png" for name in ("ref", "shot", "out")
        )
        Image.new("RGB", (800, 1600), "red").save(self.ref)

    def test_panels_at_matching_density_ratio(self):
        Image.new("RGB", (400, 800), "blue").save(self.shot)
        compare(self.ref, self.shot, self.out)
        with Image.open(self.out) as image:
            self.assertEqual(image.size, (2400, 1600))
            self.assertEqual(image.getpixel((0, 0)), (255, 0, 0))
            self.assertEqual(image.getpixel((800, 0)), (0, 0, 255))
            self.assertEqual(image.getpixel((1600, 0)), (127, 0, 127))

    def test_reject_stretched_capture(self):
        Image.new("RGB", (1024, 1536)).save(self.shot)
        with self.assertRaisesRegex(ValueError, "Aspect mismatch"):
            compare(self.ref, self.shot, self.out)
        self.assertFalse(self.out.exists())

    def test_protect_inputs(self):
        Image.new("RGB", (400, 800)).save(self.shot)
        for path in (self.ref, self.shot):
            with self.assertRaisesRegex(ValueError, "separate"):
                compare(self.ref, self.shot, path)

    def test_inventory(self):
        records = list(inventory())
        self.assertEqual(len(records), len({r["file"] for r in records}))
        # Client: 51 originals, two since replaced by PNG references (design/home-services/client/README.md).
        for role, minimum in (("client", 49), ("business", 68), ("pro", 95)):
            self.assertGreaterEqual(sum(f"/{role}/" in r["file"] for r in records), minimum)
        client = Path(__file__).resolve().parents[1] / "design/home-services/client"
        for name in ("profile-2026-12-24.png", "settings-2026-12-24.png"):
            self.assertTrue((client / name).is_file(), name)
