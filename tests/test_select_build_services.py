import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from scripts.select_build_services import select

class BuildSelectionTest(unittest.TestCase):
    def test_dynamic_selection(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            for name in ("taxi", "food"):
                folder = root / name
                folder.mkdir()
                for file in ("build.sh", "Dockerfile"):
                    (folder / file).touch()
            services = {n: {"implementation": "pilot"} for n in ("taxi", "food")}
            self.assertEqual(["taxi"], select({"taxi"}, services, root))
            self.assertEqual([], select(set(), services, root))

    def test_missing_build_fails(self):
        with TemporaryDirectory() as tmp:
            with self.assertRaises(ValueError):
                select(set(), {"taxi": {"implementation": "implemented"}}, Path(tmp))

    def test_planned_is_not_built(self):
        with TemporaryDirectory() as tmp:
            self.assertEqual([], select({"taxi"}, {"taxi": {}}, Path(tmp)))

    def test_own_pipeline_service_is_not_in_the_fixture_matrix(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            folder = root / "home-services"
            folder.mkdir()
            (folder / "Dockerfile").touch()
            services = {"home-services": {"implementation": "own-pipeline"}}
            self.assertEqual([], select({"home-services"}, services, root))
            (folder / "build.sh").touch()
            with self.assertRaises(ValueError):
                select({"home-services"}, services, root)
            (folder / "build.sh").unlink()
            (folder / "Dockerfile").unlink()
            with self.assertRaises(ValueError):
                select(set(), services, root)
