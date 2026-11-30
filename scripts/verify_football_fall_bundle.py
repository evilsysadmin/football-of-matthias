#!/usr/bin/env python3
"""Verify the two same-kit fall sheets before Web packaging and review."""

from pathlib import Path
import hashlib

from PIL import Image
from football_fall_art_gate import inspect

ROOT = Path("games/chess-football-godot/assets/players/fall_recover_v2")
EXPECTED = {
    "fc_matthias_fall_recover_16_v2.webp": (
        "1be622773177c5396c6dce11046a1729cdd6a5bac982788e792a3ce93020f442", 116802),
    "real_enroque_fall_recover_16_v2.webp": (
        "a05677013495edf6a3e8033a187360ae62eb56df43ab5faf79136de5ccfe66ff", 121900),
}


def verify() -> None:
    for filename, (digest, size) in EXPECTED.items():
        path = ROOT / filename
        data = path.read_bytes()
        if len(data) != size or hashlib.sha256(data).hexdigest() != digest:
            raise ValueError(f"fall bundle bytes changed: {filename}")
        with Image.open(path) as sheet:
            result = inspect(sheet.convert("RGBA"))
        if not result["accepted_for_human_review"]:
            raise ValueError(f"fall bundle geometry failed: {filename}: {result['problems']}")
        print("FOOTBALL_FALL_BUNDLE_VERIFIED", filename, digest, size)


if __name__ == "__main__":
    verify()
