#!/usr/bin/env python3
"""Verify the two same-kit fall sheets before Web packaging and review."""

from pathlib import Path
import hashlib
import argparse

from check_football_pass_shoot_r2 import webp_dimensions

ROOT = Path("games/chess-football-godot/assets/players/fall_recover_v2")
EXPECTED = {
    "fc_matthias_fall_recover_16_v2.webp": (
        "1be622773177c5396c6dce11046a1729cdd6a5bac982788e792a3ce93020f442", 116802),
    "real_enroque_fall_recover_16_v2.webp": (
        "a05677013495edf6a3e8033a187360ae62eb56df43ab5faf79136de5ccfe66ff", 121900),
}


def verify(geometry: bool = False) -> None:
    for filename, (digest, size) in EXPECTED.items():
        path = ROOT / filename
        data = path.read_bytes()
        if len(data) != size or hashlib.sha256(data).hexdigest() != digest:
            raise ValueError(f"fall bundle bytes changed: {filename}")
        if webp_dimensions(data) != (2048, 144) or int.from_bytes(data[4:8], "little") + 8 != size:
            raise ValueError(f"fall bundle RIFF/dimensions failed: {filename}")
        if geometry:
            from PIL import Image
            from football_fall_art_gate import inspect

            with Image.open(path) as sheet:
                result = inspect(sheet.convert("RGBA"))
            if not result["accepted_for_human_review"]:
                raise ValueError(f"fall bundle geometry failed: {filename}: {result['problems']}")
        print("FOOTBALL_FALL_BUNDLE_VERIFIED", filename, digest, size)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--geometry", action="store_true")
    verify(parser.parse_args().geometry)
