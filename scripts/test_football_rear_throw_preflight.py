import hashlib
import tempfile
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

from football_rear_throw_preflight import inspect_bundle, inspect_candidate, TEAMS, ROWS


class RearThrowPreflightTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.directory = Path(self.temp.name)
        self.path = self.directory / "candidate.webp"

    def sheet(self, *, repeated=False):
        image = Image.new("RGBA", (1024, 144))
        draw = ImageDraw.Draw(image)
        for i in range(8):
            x = i * 128
            draw.rectangle((x + 42, 33, x + 85, 131), fill=(40, 100, 220, 255))
            offset = 0 if repeated else i * 2
            draw.rectangle((x + 30, 50 + offset, x + 41, 60 + offset),
                           fill=(230, 160, 110, 255))
        return image

    def save(self, image):
        image.save(self.path, format="WEBP", lossless=True)

    def test_candidate_exact_hash_and_bounds(self):
        self.save(self.sheet())
        result = inspect_candidate(self.path)
        self.assertEqual(result["sha256"], hashlib.sha256(self.path.read_bytes()).hexdigest())
        self.assertEqual(result["distinct_frames"], 8)
        self.assertTrue(all(b[3] == 132 for b in result["bounds"]))

    def test_empty_clipped_and_unstable_frames(self):
        for defect in ("empty", "top", "side", "foot"):
            with self.subTest(defect=defect):
                image = self.sheet()
                if defect == "empty":
                    image.paste((0, 0, 0, 0), (0, 0, 128, 144))
                else:
                    point = {"top": (60, 0), "side": (0, 60), "foot": (60, 140)}[defect]
                    image.putpixel(point, (255, 255, 255, 255))
                self.save(image)
                with self.assertRaises(ValueError):
                    inspect_candidate(self.path)

    def test_repeated_and_wrong_geometry(self):
        self.save(self.sheet(repeated=True))
        with self.assertRaisesRegex(ValueError, "distinct"):
            inspect_candidate(self.path)
        self.save(self.sheet().crop((0, 0, 128, 144)))
        with self.assertRaisesRegex(ValueError, "1024x144"):
            inspect_candidate(self.path)

    def test_bundle_requires_all_four_and_cannot_enable(self):
        self.save(self.sheet())
        with self.assertRaises(FileNotFoundError):
            inspect_bundle(self.directory)
        for team in TEAMS:
            for row in ROWS:
                (self.directory / f"{team}_{row}_v1.webp").write_bytes(self.path.read_bytes())
        report = inspect_bundle(self.directory)
        self.assertFalse(report["enabled"])
        self.assertEqual(report["status"], "candidate_only")
        self.assertEqual(len(report["entries"]), 4)


if __name__ == "__main__":
    unittest.main()
