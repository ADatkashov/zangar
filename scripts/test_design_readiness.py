import json
import pathlib
import tempfile
import unittest

import design_readiness as readiness

SCREEN = {"id": "CL-HS-001", "app": "client", "direction": "home-services"}


def block(**changes):
    return {"app": "client", "direction": "home-services", "figma": "FIGMA_QA_IN_PROGRESS", "acceptanceRecord": None,
            "ownerPermission": None, **changes}


class ReadinessTest(unittest.TestCase):
    def check(self, blocks, screens=(SCREEN,), extra=None):
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            (root / "record.md").write_text("accepted", encoding="utf-8")
            return readiness.validate({"blocks": blocks, "screens": extra or {}}, list(screens), root)

    def test_valid_block(self):
        self.assertEqual(self.check([block()]), [])

    def test_every_block_with_screens_is_listed(self):
        self.assertIn("not listed", self.check([])[0])

    def test_acceptance_needs_a_record(self):
        self.assertTrue(self.check([block(figma="FIGMA_ACCEPTED")]))
        self.assertTrue(self.check([block(figma="FIGMA_ACCEPTED", acceptanceRecord="missing.md")]))
        self.assertEqual(self.check([block(figma="FIGMA_ACCEPTED", acceptanceRecord="record.md")]), [])

    def test_permission_before_acceptance_needs_the_owners_words(self):
        self.assertTrue(self.check([block(ownerPermission="2027-01-01")]))
        permitted = block(ownerPermission="2027-01-01", permissionNote="start porting")
        self.assertEqual(self.check([permitted]), [])
        self.assertEqual(readiness.state(SCREEN, permitted, {}), "PORT_ALLOWED_UNACCEPTED")
        stopped = {**permitted, "figma": "BLOCKED"}
        self.assertEqual(readiness.state(SCREEN, stopped, {}), "BLOCKED")

    def test_unknown_screen(self):
        self.assertTrue(self.check([block()], extra={"CL-HS-999": {}}))

    def test_ready_only_with_acceptance_permission_and_node(self):
        accepted = block(figma="FIGMA_ACCEPTED")
        permitted = block(figma="FIGMA_ACCEPTED", ownerPermission="2027-01-01")
        self.assertEqual(readiness.state(SCREEN, block(), {"v31NodeId": "1:2"}), "FIGMA_QA_IN_PROGRESS")
        self.assertEqual(readiness.state(SCREEN, accepted, {"v31NodeId": "1:2"}), "FIGMA_ACCEPTED")
        self.assertEqual(readiness.state(SCREEN, permitted, {}), "BLOCKED")
        self.assertEqual(readiness.state(SCREEN, permitted, {"v31NodeId": "1:2"}), "READY_FOR_IMPLEMENTATION")

    def test_node_map_supplies_nodes_and_is_checked(self):
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            path = root / readiness.NODE_MAP
            path.parent.mkdir(parents=True)
            entry = {"app": "client", "v31NodeId": "127:1"}
            path.write_text(json.dumps({"screens": {"CL-HS-001": entry}, "unmapped": {}}), encoding="utf-8")
            self.assertEqual(readiness.with_nodes({}, root)["CL-HS-001"]["v31NodeId"], "127:1")
            override = {"screens": {"CL-HS-001": {"v31NodeId": "127:2"}}}
            self.assertEqual(readiness.with_nodes(override, root)["CL-HS-001"]["v31NodeId"], "127:2")
            self.assertEqual(readiness.map_errors([SCREEN], root), [])
            path.write_text(json.dumps({"screens": {"CL-HS-999": entry}, "unmapped": {}}), encoding="utf-8")
            self.assertIn("not in screens.json", readiness.map_errors([SCREEN], root)[0])


if __name__ == "__main__":
    unittest.main()
