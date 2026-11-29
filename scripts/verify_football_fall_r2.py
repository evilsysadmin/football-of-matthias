#!/usr/bin/env python3
"""Admit both immutable operator-uploaded fall sheets, without cloud writes."""
import argparse
import hashlib
from pathlib import Path
from urllib.request import Request, urlopen

from check_football_dense_v1_r2 import BASE, ORIGIN
from check_football_pass_shoot_r2 import webp_dimensions

EXPECTED = {
    "fc_matthias_fall_recover_16_v3.webp": ("7e99fa23413ca11e4513b6c932072487e44e0e8b2e8053dc1e0e4e3372d9f279", 125548),
    "real_enroque_fall_recover_16_v3.webp": ("665032ceed0c4fb2be028ddcf30144dad94311287c425d2633de92f268485c39", 130944),
}


def verify(name, raw):
    digest, size = EXPECTED[name]
    if len(raw) != size or hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError("Fall byte/SHA mismatch: " + name)
    if webp_dimensions(raw) != (2048, 144) or int.from_bytes(raw[4:8], "little") + 8 != size:
        raise ValueError("Fall WebP geometry/RIFF mismatch: " + name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    verified = {}
    for name, (_, size) in EXPECTED.items():
        url = BASE + "/" + name
        req = Request(url, headers={"Origin": ORIGIN, "User-Agent": "Football-fall-review/1"})
        with urlopen(req, timeout=20) as response:
            if response.status != 200 or response.geturl() != url:
                raise ValueError("Fall HTTP/redirect mismatch: " + name)
            if "image/webp" not in response.headers.get("Content-Type", ""):
                raise ValueError("Fall MIME mismatch: " + name)
            if response.headers.get("Access-Control-Allow-Origin", "") not in ("*", ORIGIN):
                raise ValueError("Fall CORS mismatch: " + name)
            raw = response.read(size + 1)
        verify(name, raw)
        verified[name] = raw
        print("FOOTBALL_FALL_R2_VERIFIED", name, EXPECTED[name][0], len(raw), flush=True)
    args.output.mkdir(parents=True, exist_ok=False)
    for name, raw in verified.items():
        (args.output / name).write_bytes(raw)


if __name__ == "__main__":
    main()
