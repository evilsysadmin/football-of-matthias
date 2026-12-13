"""Structural fixtures only; not approved footballer artwork."""
import tempfile
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

import football_retro_hd_run_gate as gate


def sheet():
    result = Image.new("RGBA", (gate.W * gate.FRAMES, gate.H * len(gate.VIEWS)))
    for row in range(len(gate.VIEWS)):
        for col in range(gate.FRAMES):
            cell = Image.new("RGBA", (gate.W, gate.H))
            d = ImageDraw.Draw(cell)
            d.rectangle((42, 15, 85, 100), fill="blue")
            d.rectangle((32 + col, 94, 49 + col, 134), fill="blue")
            d.rectangle((74, 94, 91 + row, 134), fill="blue")
            result.alpha_composite(cell, (col * gate.W, row * gate.H))
    return result


class RetroHDRunGateTests(unittest.TestCase):
    def test_complete_geometry_reports_all_seams_without_approval(self):
        result = gate.inspect(sheet())
        self.assertTrue(result["accepted_for_human_review"], result["problems"])
        self.assertEqual(list(result["metrics"]), list(gate.VIEWS))
        for view in gate.VIEWS:
            metrics = result["metrics"][view]
            self.assertEqual(metrics["unique_silhouettes"], 24)
            self.assertEqual(len(metrics["adjacent_silhouette_deltas"]), 24)
            self.assertEqual(metrics["loop_seam_delta"], metrics["adjacent_silhouette_deltas"][-1])

    def test_motion_diagnostics_include_wrap_and_do_not_approve_gait(self):
        steps = [0.05] * 24
        steps[3] = 0.01
        steps[9] = 0.3
        steps[-1] = 0.25
        result = gate.motion_diagnostics(steps)
        self.assertEqual(result["near_static_transition_indices"], [3])
        self.assertEqual(result["abrupt_transition_indices"], [9, 23])
        self.assertTrue(result["loop_seam_outlier"])
        self.assertFalse(gate.motion_diagnostics([0.05] * 24)["loop_seam_outlier"])

    def test_motion_review_preserves_all_original_frames_and_clubs(self):
        art = sheet()
        away = art.copy()
        # RGB-only recolour of the visible fixture to distinguish the clubs.
        red = Image.new("RGBA", away.size, "red")
        red.putalpha(away.getchannel("A"))
        with tempfile.TemporaryDirectory() as root:
            directory = Path(root)
            gate.review_motion(dict(zip(gate.TEAMS, (art, red))), directory)
            for view in gate.VIEWS:
                with Image.open(directory / f"retro-hd-run-{view}.png") as preview:
                    self.assertEqual(preview.n_frames, 24)
                    self.assertEqual(preview.size, (256, 168))
                    self.assertEqual(preview.info["loop"], 0)
                    for index in (0, 23):
                        preview.seek(index)
                        self.assertEqual(preview.info["duration"], 40)
                        self.assertEqual(preview.convert("RGBA").getpixel((50, 50)), (0, 0, 255, 255))
                        self.assertEqual(preview.convert("RGBA").getpixel((178, 50)), (255, 0, 0, 255))
                    preview.seek(0)
                    first = preview.convert("RGBA").tobytes()
                    preview.seek(23)
                    self.assertNotEqual(first, preview.convert("RGBA").tobytes())

    def test_repeat_and_reordered_direction_fail(self):
        art = sheet()
        row = art.crop((0, 0, art.width, gate.H))
        art.paste(row, (0, gate.H))
        art.paste(row.crop((0, 0, gate.W, gate.H)), (gate.W, gate.H * 2))
        art.paste(art.crop((0, gate.H * 2, gate.W, gate.H * 3)),
                  (gate.W * 2, gate.H * 2))
        result = gate.inspect(art)
        self.assertFalse(result["accepted_for_human_review"])
        self.assertTrue(any("COPIED_DIRECTION" in p for p in result["problems"]))
        self.assertTrue(any("REPEATED_SILHOUETTES" in p for p in result["problems"]))

    def test_empty_dirty_and_bad_geometry(self):
        art = sheet()
        art.paste((0, 0, 0, 0), (0, 0, gate.W, gate.H))
        art.putpixel((gate.W, 50), (255, 255, 255, 255))
        result = gate.inspect(art)
        self.assertTrue(any(":EMPTY" in p for p in result["problems"]))
        self.assertTrue(any(":DIRTY_BORDER" in p for p in result["problems"]))
        with self.assertRaises(gate.ArtworkRejected):
            gate.inspect(Image.new("RGBA", (128, 144)))

    def test_missing_club_never_passes_or_activates(self):
        with tempfile.TemporaryDirectory() as root:
            directory = Path(root)
            path = directory / f"{gate.TEAMS[0]}_retro_hd_run_24_candidate.webp"
            sheet().save(path, lossless=True)
            output = directory / "review"
            output.mkdir()
            stale = output / "retro-hd-run-front.png"
            stale.write_bytes(b"old review")
            result = gate.run(directory, output)
            self.assertFalse(stale.exists())
            self.assertEqual(result["motion_review_files"], [])
            self.assertEqual(result["status"], "REJECTED")
            self.assertFalse(result["runtime_activation"])
            self.assertFalse(result["human_review_approved"])
            self.assertTrue(result["teams"][gate.TEAMS[0]]["accepted_for_human_review"])
            self.assertFalse(result["teams"][gate.TEAMS[1]]["accepted_for_human_review"])
            self.assertTrue((directory / "review/retro-hd-run-report.json").is_file())


if __name__ == "__main__":
    unittest.main()
