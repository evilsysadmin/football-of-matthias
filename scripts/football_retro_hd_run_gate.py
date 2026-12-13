#!/usr/bin/env python3
"""Offline structural intake for original Retro HD XI locomotion (issue #487).

No asset installation, publication or approval. A complete run bank is still
only one part of the future character generation.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from statistics import median
from pathlib import Path

from PIL import Image, ImageDraw

from football_directional_art_gate import (
    ArtworkRejected, verified_image, mask, silhouette_distance,
)

W, H, FRAMES = 128, 144, 24
TEAMS = ("fc_matthias", "real_enroque")
VIEWS = ("front", "front_diagonal", "side", "back_diagonal", "back")


def motion_diagnostics(steps: list[float]) -> dict:
    """Review prompts, not evidence of physical contact or anatomical quality."""
    if len(steps) != FRAMES:
        raise ValueError("Expected one transition per frame, including wraparound")
    internal_median = median(steps[:-1])
    # Zero-based source index: 23 means frame 24 -> frame 1.
    near_static = [i for i, delta in enumerate(steps) if delta <= 0.015]
    jumps = [i for i, delta in enumerate(steps)
             if delta >= 0.10 and delta > 2 * internal_median]
    return {
        "median_internal_delta": round(internal_median, 4),
        "near_static_transition_indices": near_static,
        "abrupt_transition_indices": jumps,
        "loop_seam_outlier": FRAMES - 1 in jumps,
    }


def inspect(sheet: Image.Image) -> dict:
    if sheet.size != (W * FRAMES, H * len(VIEWS)):
        raise ArtworkRejected("RETRO_HD_RUN_GEOMETRY")
    problems = []
    metrics = {}
    seen_rows = {}
    for row, view in enumerate(VIEWS):
        poses = [sheet.crop((i * W, row * H, (i + 1) * W, (row + 1) * H))
                 for i in range(FRAMES)]
        masks = [mask(pose) for pose in poses]
        signatures = [m.tobytes() for m in masks]
        unique = len(set(signatures))
        if unique != FRAMES:
            problems.append(f"{view}:REPEATED_SILHOUETTES:{unique}/{FRAMES}")
        # A reordered copy of another direction is still not a new direction.
        row_key = frozenset(signatures)
        if row_key in seen_rows:
            problems.append(f"{view}:COPIED_DIRECTION:{seen_rows[row_key]}")
        seen_rows[row_key] = view
        for i, (pose, silhouette) in enumerate(zip(poses, masks)):
            bounds = silhouette.getbbox()
            if bounds is None:
                problems.append(f"{view}:{i}:EMPTY")
                continue
            left, top, right, bottom = bounds
            if not (4 <= left < right <= 124 and right - left >= 30
                    and 4 <= top <= 42 and 129 <= bottom <= 139
                    and bottom - top >= 90):
                problems.append(f"{view}:{i}:BODY_OR_FOOTLINE:{bounds}")
            alpha = pose.getchannel("A")
            if any(edge.getextrema()[1] > 12 for edge in (
                alpha.crop((0, 0, W, 1)), alpha.crop((0, H - 1, W, H)),
                alpha.crop((0, 0, 1, H)), alpha.crop((W - 1, 0, W, H)),
            )):
                problems.append(f"{view}:{i}:DIRTY_BORDER")
        steps = [round(silhouette_distance(poses[i], poses[(i + 1) % FRAMES]), 4)
                 for i in range(FRAMES)]
        metrics[view] = {
            "unique_silhouettes": unique,
            "adjacent_silhouette_deltas": steps,
            "loop_seam_delta": steps[-1],
            "max_step_delta": max(steps),
            **motion_diagnostics(steps),
        }
    return {"accepted_for_human_review": not problems,
            "problems": problems, "metrics": metrics}


def review_board(sheet: Image.Image, output: Path, team: str) -> None:
    board = Image.new("RGBA", (W * 8, len(VIEWS) * 3 * (H + 24)), "#173126")
    draw = ImageDraw.Draw(board)
    for row, view in enumerate(VIEWS):
        for strip in range(3):
            y = (row * 3 + strip) * (H + 24)
            draw.text((8, y + 4), f"{team} / {view} / {strip * 8 + 1}-{strip * 8 + 8}",
                      fill="white")
            board.alpha_composite(sheet.crop((strip * 8 * W, row * H,
                                              (strip + 1) * 8 * W, (row + 1) * H)),
                                  (0, y + 24))
    board.convert("RGB").save(output, "PNG")


def review_motion(sheets: dict[str, Image.Image], output_dir: Path) -> None:
    """Exact source cells, native scale and common phase; no generated poses."""
    for row, view in enumerate(VIEWS):
        frames = []
        for i in range(FRAMES):
            board = Image.new("RGBA", (W * 2, H + 24), "#173126")
            draw = ImageDraw.Draw(board)
            draw.text((4, 4), "FC Matthias", fill="white")
            draw.text((W + 4, 4), "Real Enroque", fill="white")
            for club, team in enumerate(TEAMS):
                cell = sheets[team].crop((i * W, row * H, (i + 1) * W, (row + 1) * H))
                board.alpha_composite(cell, (club * W, 24))
            frames.append(board)
        frames[0].save(output_dir / f"retro-hd-run-{view}.png",
                       save_all=True, append_images=frames[1:],
                       duration=40, loop=0, disposal=0, blend=0)


def run(candidate_dir: Path, output_dir: Path) -> dict:
    output_dir.mkdir(parents=True, exist_ok=True)
    results = {}
    sheets = {}
    # Reusing an output directory must never leave a previous motion proof
    # looking like an accepted result for a rejected or incomplete pack.
    for view in VIEWS:
        (output_dir / f"retro-hd-run-{view}.png").unlink(missing_ok=True)
    for team in TEAMS:
        path = candidate_dir / f"{team}_retro_hd_run_24_candidate.webp"
        try:
            sheet = verified_image(path, None, (W * FRAMES, H * len(VIEWS)))
            result = inspect(sheet)
            result["sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
            review_board(sheet, output_dir / f"{team}_run_review.png", team)
            sheets[team] = sheet
        except (ArtworkRejected, OSError) as exc:
            result = {"accepted_for_human_review": False, "problems": [str(exc)]}
        results[team] = result
    accepted = all(result["accepted_for_human_review"] for result in results.values())
    if accepted:
        review_motion(sheets, output_dir)
    report = {"status": "HUMAN_REVIEW_REQUIRED" if accepted else "REJECTED",
              "motion_review_fps": 25 if accepted else None,
              "motion_review_files": [f"retro-hd-run-{view}.png" for view in VIEWS] if accepted else [],
              "runtime_activation": False, "human_review_approved": False,
              "teams": results}
    (output_dir / "retro-hd-run-report.json").write_text(
        json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidate-dir", required=True, type=Path)
    parser.add_argument("--output-dir", required=True, type=Path)
    args = parser.parse_args()
    report = run(args.candidate_dir, args.output_dir)
    print(json.dumps(report, sort_keys=True))
    return 0 if report["status"] == "HUMAN_REVIEW_REQUIRED" else 1


if __name__ == "__main__":
    raise SystemExit(main())
