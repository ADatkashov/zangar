import unittest
from xml.dom import minidom

import design_android_brand as brand


class AndroidBrandTest(unittest.TestCase):
    def test_committed_resources_are_generated_and_well_formed(self):
        for app, spec in brand.APPS.items():
            for path, text in brand.files(app, spec).items():
                minidom.parseString(text)
                self.assertEqual(path.read_text(), text, str(path))

    def test_icons_stay_inside_the_adaptive_safe_circle(self):
        radius = 192 * 33 / 108
        for app, spec in brand.APPS.items():
            left, top, width, height, stroke = spec["mark"]
            for x, y in brand.OUTLINE:
                dx, dy = left + x * width - 96, top + y * height - 96
                self.assertLessEqual((dx * dx + dy * dy) ** 0.5 + stroke / 2, radius, app)

    def test_outline_matches_the_dart_painter(self):
        dart = (brand.ROOT / "packages/zangar_design/lib/src/home/zangar_logo.dart").read_text()
        for x, y in brand.OUTLINE:
            self.assertRegex(dart, rf"Offset\({x:g}0*, {y:g}0*\)" if y % 1 else rf"Offset\({x:g}0*, {y:g}\)")


if __name__ == "__main__":
    unittest.main()
