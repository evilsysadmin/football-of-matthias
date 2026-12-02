#!/usr/bin/env python3
"""Offline geometric preflight for candidate rear throw-in / hand-carry art.

Requires Pillow. No upload or activation; a hash is an identity, not approval.
Use ball-free rear body poses. Human review must confirm the pose semantics,
hand contact anchors, kit identity and absence of a painted ball.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path

from PIL import Image

CELL_W, CELL_H, FRAMES, FOOTLINE = 128, 144, 8, 132
MAX_BYTES = 4_194_304
TEAMS = ("fc_matthias", "real_enroque")
ROWS = ("throw_in_back", "throw_carry_back")


def inspect_candidate(path):
    with path.open("rb") as source:
        raw = source.read(MAX_BYTES + 1)
    if not raw or len(raw) > MAX_BYTES:
        raise ValueError(f"{path.name}: empty or oversized file")
    with Image.open(io.BytesIO(raw)) as image:
        if image.format != "WEBP" or image.size != (CELL_W * FRAMES, CELL_H):
            raise ValueError(f"{path.name}: expected static 1024x144 WebP")
        if getattr(image, "n_frames", 1) != 1 or "A" not in image.getbands():
            raise ValueError(f"{path.name}: expected one sheet with alpha")
        rgba = image.convert("RGBA")
    bounds = []
    distinct = set()
    for frame in range(FRAMES):
        crop = rgba.crop((frame * CELL_W, 0, (frame + 1) * CELL_W, CELL_H))
        alpha = crop.getchannel("A")
        bbox = alpha.getbbox()
        if bbox is None:
            raise ValueError(f"{path.name}: empty frame {frame}")
        left, top, right, bottom = bbox
        if left < 4 or right > CELL_W - 4 or top < 2:
            raise ValueError(f"{path.name}: clipped silhouette in frame {frame}")
        if right - left < 24 or bottom - top < 65:
            raise ValueError(f"{path.name}: undersized silhouette in frame {frame}")
        if abs(bottom - FOOTLINE) > 3:
            raise ValueError(f"{path.name}: unstable footline in frame {frame}: {bottom}")
        # Ignore invisible RGB; a transparent pixel is not a new pose.
        visible = Image.new("RGBA", crop.size)
        visible.alpha_composite(crop)
        distinct.add(hashlib.sha256(visible.tobytes()).hexdigest())
        bounds.append(list(bbox))
    if len(distinct) < 4:
        raise ValueError(f"{path.name}: fewer than four distinct visible poses")
    return {"file": path.name, "sha256": hashlib.sha256(raw).hexdigest(),
            "bytes": len(raw), "bounds": bounds, "distinct_frames": len(distinct)}


def inspect_bundle(directory):
    entries = []
    for team in TEAMS:
        for row in ROWS:
            entry = inspect_candidate(directory / f"{team}_{row}_v1.webp")
            entries.append({"team": team, "animation": row, **entry})
    return {"status": "candidate_only", "enabled": False,
            "cell": {"width": CELL_W, "height": CELL_H},
            "columns": FRAMES, "rows": 1, "footline": FOOTLINE,
            "entries": entries}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, help="Four local candidate WebPs")
    args = parser.parse_args()
    try:
        report = inspect_bundle(args.directory)
    except (OSError, ValueError) as exc:
        parser.exit(1, f"Rear throw preflight failed: {exc}\n")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
