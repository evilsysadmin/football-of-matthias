#!/usr/bin/env python3
"""Recover the six original V0 review strips from a saved offline HTML lab.

Read data only: never execute HTML/JS, modify art, publish to R2 or install
runtime assets. The source lab is retained outside Git; pin the actual WebPs.
"""
from __future__ import annotations

import argparse
import base64
import binascii
import hashlib
import json
import re
from pathlib import Path

EXPECTED = {
    "side-blue": "68c5ddc41d8d13a9fd7429b6e54b186b5da19097e93c8214ddc11d229c629e47",
    "side-red": "20def7a152831fc2e9cc256fd762df44ab06f9daea1c1a4c874b124d75b74a57",
    "front-blue": "b8e6081c52f0c0483e7a79b946a0b19066834ee3b5744496701b3891a683e90e",
    "front-red": "0dd04ed0b23575d173e1098cbbba6c4d0dbbd8048a386da028079af498221147",
    "back-blue": "f38af564b7ea5ac043e0768bcca3b0a6edf80ec180d4f7937a2a41e969154e87",
    "back-red": "09e20659fabce3742cfada393b10029b56363755f6dd5f6ad55edfc2c5d33dbd",
}
MAX_HTML_BYTES = 2 * 1024 * 1024
PREFIX = "data:image/webp;base64,"


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"DUPLICATE_ASSET {key}")
        result[key] = value
    return result


def extract(raw: bytes, expected: dict[str, str] = EXPECTED) -> dict[str, bytes]:
    if len(raw) > MAX_HTML_BYTES:
        raise ValueError("LAB_TOO_LARGE")
    text = raw.decode("utf-8")
    anchors = list(re.finditer(r"\bconst\s+assets\s*=\s*", text))
    if len(anchors) != 1:
        raise ValueError("EXPECTED_ONE_ASSET_OBJECT")
    assets, _ = json.JSONDecoder(object_pairs_hook=unique_object).raw_decode(
        text[anchors[0].end():])
    if not isinstance(assets, dict) or set(assets) != set(expected):
        raise ValueError("INCOMPLETE_OR_UNEXPECTED_V0_PACK")
    verified = {}
    for key, digest in expected.items():
        value = assets[key]
        if not isinstance(value, str) or not value.startswith(PREFIX):
            raise ValueError(f"INVALID_WEBP_DATA_URI {key}")
        try:
            data = base64.b64decode(value[len(PREFIX):], validate=True)
        except binascii.Error as exc:
            raise ValueError(f"INVALID_BASE64 {key}") from exc
        if data[:4] != b"RIFF" or data[8:16] != b"WEBPVP8L":
            raise ValueError(f"EXPECTED_LOSSLESS_WEBP {key}")
        if hashlib.sha256(data).hexdigest() != digest:
            raise ValueError(f"V0_SHA_MISMATCH {key}")
        verified[key] = data
    return verified


def recover(source: Path, output: Path, expected: dict[str, str] = EXPECTED) -> dict:
    with source.open("rb") as stream:
        raw = stream.read(MAX_HTML_BYTES + 1)
    verified = extract(raw, expected)
    # Verify the whole pack before creating any files. Never overwrite an
    # existing review, accept untrusted filenames or write into runtime.
    output.mkdir(parents=True, exist_ok=False)
    files = {}
    for key, data in verified.items():
        direction, colour = key.split("-")
        team = {"blue": "fc_matthias", "red": "real_enroque"}[colour]
        name = f"{team}_retro_hd_run_{direction}_v0.webp"
        (output / name).write_bytes(data)
        files[key] = {"file": name, "bytes": len(data), "sha256": expected[key]}
    report = {
        "status": "V0_REFERENCE_ONLY",
        "source_html_sha256": hashlib.sha256(raw).hexdigest(),
        "frames_per_view": 8,
        "cell": [128, 144],
        "available_views": ["front", "side", "back"],
        "missing_views": ["front_diagonal", "back_diagonal"],
        "runtime_activation": False,
        "human_review_approved": False,
        "files": files,
    }
    (output / "recovery.json").write_text(json.dumps(report, indent=2) + "\n",
                                          encoding="utf-8")
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    args = parser.parse_args()
    try:
        report = recover(args.source, args.output_dir)
    except (OSError, ValueError) as exc:
        print(f"RETRO_HD_V0_RECOVERY_REJECTED {exc}")
        return 1
    print(json.dumps(report, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
