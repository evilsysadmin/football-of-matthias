"""Fail-closed recovery of the original offline V0 review pack."""
import base64
import hashlib
import json
import tempfile
import unittest
from io import BytesIO
from pathlib import Path

from PIL import Image

import recover_football_retro_hd_v0 as recovery


class RetroHDV0RecoveryTests(unittest.TestCase):
    def setUp(self):
        stream = BytesIO()
        Image.new("RGBA", (1024, 144), "blue").save(stream, "WEBP", lossless=True)
        self.data = stream.getvalue()
        self.expected = {key: hashlib.sha256(self.data).hexdigest()
                         for key in recovery.EXPECTED}
        self.assets = {key: recovery.PREFIX + base64.b64encode(self.data).decode("ascii")
                       for key in self.expected}

    def html(self, assets):
        return ("<script>const assets=" + json.dumps(assets)
                + ";throw new Error('never execute');</script>").encode("utf-8")

    def test_extract_exact_bytes_without_execution(self):
        actual = recovery.extract(self.html(self.assets), self.expected)
        self.assertEqual(actual, {key: self.data for key in self.expected})

    def test_incomplete_duplicate_and_multiple_objects_rejected(self):
        missing = dict(self.assets)
        missing.pop("side-blue")
        duplicate = self.html(self.assets).replace(
            b'{"side-blue":', b'{"side-blue":"duplicate","side-blue":', 1)
        for raw in (self.html(missing), duplicate,
                    self.html(self.assets) * 2):
            with self.subTest(raw_length=len(raw)), self.assertRaises(ValueError):
                recovery.extract(raw, self.expected)

    def test_tampering_creates_no_output(self):
        bad = dict(self.assets)
        bad["side-red"] = recovery.PREFIX + base64.b64encode(self.data + b"x").decode("ascii")
        with tempfile.TemporaryDirectory() as root:
            source = Path(root) / "lab.html"
            source.write_bytes(self.html(bad))
            output = Path(root) / "review"
            with self.assertRaisesRegex(ValueError, "V0_SHA_MISMATCH"):
                recovery.recover(source, output, self.expected)
            self.assertFalse(output.exists())

    def test_complete_recovery_never_overwrites_or_approves(self):
        with tempfile.TemporaryDirectory() as root:
            source = Path(root) / "lab.html"
            source.write_bytes(self.html(self.assets))
            output = Path(root) / "review"
            report = recovery.recover(source, output, self.expected)
            self.assertEqual(report["status"], "V0_REFERENCE_ONLY")
            self.assertFalse(report["runtime_activation"])
            self.assertFalse(report["human_review_approved"])
            self.assertEqual(len(list(output.glob("*.webp"))), 6)
            self.assertEqual(json.loads((output / "recovery.json").read_text()), report)
            for entry in report["files"].values():
                self.assertEqual((output / entry["file"]).read_bytes(), self.data)
            with self.assertRaises(FileExistsError):
                recovery.recover(source, output, self.expected)


if __name__ == "__main__":
    unittest.main()
