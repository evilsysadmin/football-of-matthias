#!/usr/bin/env python3
"""Compare staged native captures at fixed review timing; not gameplay playback."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

TEAMS = ("fc_matthias", "real_enroque")
VIEWS = ("broadcast", "tactical")
TILE = 160
# 5 late roll cells occupy 5/8 of the established 0.66 s roll.
ROLL_MS = 412.5
RECOVERY_MS = 180.0  # Proposed review duration, not a runtime contract.
STEP_MS = 30
HOLD_MS = 330
SAMPLES = range(0, 900, STEP_MS)

def pose_at(ms, skip_first):
    if ms < ROLL_MS:
        return "roll", min(4, int(ms / (ROLL_MS / 5)))
    recovery = max(0, ms - ROLL_MS)
    count = 4 if skip_first else 5
    return "recovery", min(4, int(skip_first) + int(recovery / (RECOVERY_MS / count)))

def compose(directory, team, view):
    sheets = {}
    for kind, prefix in (("roll", "keeper-roll-seam"), ("recovery", "keeper-recovery")):
        with Image.open(directory / f"{prefix}-{team}-{view}.png") as im:
            assert im.size == (800, 320)
            sheets[kind] = im.convert("RGB")
    assert pose_at(0, False) == pose_at(0, True) == ("roll", 0)
    assert pose_at(ROLL_MS, False) == ("recovery", 0)
    assert pose_at(ROLL_MS, True) == ("recovery", 1)
    assert pose_at(ROLL_MS + RECOVERY_MS, False) == pose_at(ROLL_MS + RECOVERY_MS, True) == ("recovery", 4)
    frames = []
    for ms in SAMPLES:
        frame = Image.new("RGB", (TILE * 4, TILE * 4 + 30), (18, 22, 27))
        draw = ImageDraw.Draw(frame)
        draw.text((10, 8), "A: all recovery poses", fill="white")
        draw.text((TILE * 2 + 10, 8), "B: skip recovery 0", fill="white")
        for column, skip in enumerate((False, True)):
            kind, index = pose_at(ms, skip)
            cell = sheets[kind].crop((index * TILE, 0, (index + 1) * TILE, TILE * 2))
            frame.paste(cell.resize((TILE * 2, TILE * 4), Image.Resampling.NEAREST), (column * TILE * 2, 30))
        frames.append(frame)
    output = directory / f"keeper-seam-ab-{team}-{view}.gif"
    frames[0].save(output, save_all=True, append_images=frames[1:], duration=STEP_MS, loop=0, disposal=2, optimize=True)
    with Image.open(output) as check:
        assert check.n_frames > 5
    print("FOOTBALL_KEEPER_SEAM_GIF_OK", output.name)

def bridge_pose_at(ms):
    if ms < 165.0:
        i = min(4, int(ms / 33.0))
        return ("roll", 0) if i == 0 else ("roll", 1) if i == 4 else ("bridge", i - 1)
    return pose_at(ms, True)

def compose_bridge(directory, team, view):
    sheets = {}
    for kind, prefix, width in (("roll", "keeper-roll-seam", 800), ("bridge", "keeper-bridge", 480), ("recovery", "keeper-recovery", 800)):
        with Image.open(directory / f"{prefix}-{team}-{view}.png") as im:
            assert im.size == (width, 320)
            sheets[kind] = im.convert("RGB")
    assert [bridge_pose_at(ms) for ms in (0, 33, 66, 99, 132, 165)] == [("roll", 0), ("bridge", 0), ("bridge", 1), ("bridge", 2), ("roll", 1), ("roll", 2)]
    frames = []
    for ms in range(0, 900, 20):
        frame = Image.new("RGB", (TILE * 2, TILE * 2 + 20), (18, 22, 27))
        draw = ImageDraw.Draw(frame)
        draw.text((5, 4), "B: original roll", fill="white")
        draw.text((TILE + 5, 4), "C: bridge v2", fill="white")
        for column, (kind, index) in enumerate((pose_at(ms, True), bridge_pose_at(ms))):
            cell = sheets[kind].crop((index * TILE, 0, (index + 1) * TILE, TILE * 2))
            frame.paste(cell, (column * TILE, 20))
        frames.append(frame)
    output = directory / f"keeper-bridge-bc-{team}-{view}.gif"
    frames[0].save(output, save_all=True, append_images=frames[1:], duration=20, loop=0, disposal=2, optimize=True)
    with Image.open(output) as check:
        assert check.n_frames > 8
    print("FOOTBALL_KEEPER_BRIDGE_GIF_OK", output.name)

def main():
    directory = Path(sys.argv[1])
    for team in TEAMS:
        for view in VIEWS:
            compose(directory, team, view)
            compose_bridge(directory, team, view)

if __name__ == "__main__":
    main()
