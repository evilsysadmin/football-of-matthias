#!/usr/bin/env python3
"""Package only active, exact SHA-pinned keeper sheets from R2 into the Web PCK inputs."""
import hashlib
import json
from pathlib import Path
from urllib.request import Request, urlopen

from check_football_pass_shoot_r2 import BASE, ORIGIN, webp_dimensions

ROOT = Path(__file__).resolve().parents[1] / "games/chess-football-godot"
TEAMS = ("fc_matthias", "real_enroque")
ACTIONS = ("dive", "land_belly", "land_side", "land_roll")
DEST = ROOT / "assets/players/runtime_atlases"


def active_entries():
    result = {}
    for family, columns in (("foot", 4), ("dive", 8), ("recovery", 8), ("bridge", 3), ("transition", 2)):
        meta = json.loads((ROOT / f"optional_keeper_{family}_v1.json").read_text())
        if meta["enabled"] is False:
            continue
        if meta["enabled"] is not True:
            raise ValueError("Invalid activation flag")
        suffixes = {"foot": "_keeper_foot_distribution_candidate_v1.webp",
                    "recovery": "_keeper_recovery_candidate_v1.webp",
                    "bridge": "_keeper_roll_bridge_candidate_v2.webp",
                    "transition": "_keeper_foot_transition_candidate_v1.webp"}
        expected = ({f"{team}{suffixes[family]}" for team in TEAMS}
                    if family in suffixes else
                    {f"{team}_keeper_{action}_v1.webp" for team in TEAMS for action in ACTIONS})
        entries = meta["entries"]
        if len(entries) != len(expected) or {e["file"] for e in entries} != expected:
            raise ValueError("Incomplete or duplicate keeper pack")
        if (meta["cell"], meta["columns"], meta["rows"], meta["footline"]) != ({"width": 160, "height": 144}, columns, 1, 130):
            raise ValueError("Unexpected keeper geometry")
        for entry in entries:
            name, size, digest = entry["file"], entry["bytes"], entry["sha256"]
            if not isinstance(size, int) or not 0 < size <= 4_194_304 or len(digest) != 64 or any(c not in "0123456789abcdef" for c in digest):
                raise ValueError("Invalid keeper pin")
            result[name] = (size, digest, (columns * 160, 144))
    return result


def verify(raw, size, digest, dimensions):
    if len(raw) != size or hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError("Keeper bytes do not match pin")
    if webp_dimensions(raw) != dimensions or int.from_bytes(raw[4:8], "little") + 8 != size:
        raise ValueError("Keeper dimensions/RIFF mismatch")


def package():
    entries = active_entries()
    verified = {}
    for name, (size, digest, dimensions) in entries.items():
        url = f"{BASE}/{name}"
        req = Request(url, headers={"Origin": ORIGIN, "User-Agent": "Football-keeper-runtime/1"})
        with urlopen(req, timeout=20) as response:
            if response.status != 200 or response.geturl() != url or response.headers.get_content_type() != "image/webp":
                raise ValueError("Invalid keeper response: " + name)
            raw = response.read(size + 1)
        verify(raw, size, digest, dimensions)
        verified[name] = raw
    # Do not publish a half-verified set.
    DEST.mkdir(parents=True, exist_ok=True)
    for name, raw in verified.items():
        (DEST / (name + ".bin")).write_bytes(raw)
        print("FOOTBALL_KEEPER_RUNTIME_PACKAGED", name, len(raw))
    print("FOOTBALL_KEEPER_RUNTIME_COMPLETE", len(verified))


if __name__ == "__main__":
    package()
