#!/usr/bin/env python3
"""Read-only preflight for the two disabled recovery review strips."""
import json
import shutil
import sys
import io
from pathlib import Path
from PIL import Image
from verify_football_keeper_dive_r2 import config, fetch, TEAMS

def main():
    source = Path(__file__).resolve().parents[1] / "games/chess-football-godot/tests/keeper_recovery_candidate.json"
    meta = json.loads(source.read_text())
    assert meta["enabled"] is False and meta["status"] == "candidate_only"
    assert meta["grip_review"]["release_frame"] is None
    assert (meta["cell"], meta["columns"], meta["rows"], meta["footline"]) == ({"width": 160, "height": 144}, 8, 1, 130)
    entries = meta["entries"]
    assert len(entries) == 2 and {e["team"] for e in entries} == set(TEAMS)
    verified = []
    alpha = None
    for entry in entries:
        assert entry["file"] == entry["team"] + "_keeper_recovery_candidate_v1.webp"
        assert entry["lift_px"] == [0] * 8
        assert len(entry["grip_px"]) == 8 and entry["grip_px"][5:] == [None] * 3
        name, raw = fetch(entry)
        with Image.open(io.BytesIO(raw)) as im:
            current_alpha = im.getchannel("A").tobytes()
            assert alpha is None or alpha == current_alpha, "Club silhouettes differ"
            alpha = current_alpha
            for i, bounds in enumerate(entry["frame_bounds"]):
                cell = im.crop((i * 160, 0, (i + 1) * 160, 144))
                assert list(cell.getchannel("A").getbbox()) == bounds
                if i < 5:
                    x, y = entry["grip_px"][i]
                    assert cell.getpixel((int(x), int(y)))[3] > 199
        verified.append((name, raw))
        print("FOOTBALL_KEEPER_RECOVERY_R2_VERIFIED", name, entry["sha256"], flush=True)
    # Reuse the original pinned roll entries, never write back grip proposals.
    roll_entries = [e for e in config()["entries"] if e["action"] == "land_roll"]
    assert len(roll_entries) == 2 and {e["team"] for e in roll_entries} == set(TEAMS)
    for entry in roll_entries:
        name, raw = fetch(entry)
        verified.append((name, raw))
        print("FOOTBALL_KEEPER_ROLL_SEAM_R2_VERIFIED", name, entry["sha256"], flush=True)
    output = Path(sys.argv[1])
    output.mkdir(parents=True, exist_ok=False)
    shutil.copyfile(source, output / "candidate-review.json")
    for name, raw in verified:
        (output / name).write_bytes(raw)
    print("FOOTBALL_KEEPER_RECOVERY_R2_OK sheets=2 held_anchors=10 disabled=true")

if __name__ == "__main__":
    main()
