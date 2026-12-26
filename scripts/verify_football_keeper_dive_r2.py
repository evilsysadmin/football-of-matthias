#!/usr/bin/env python3
"""Read-only admission of the eight operator-uploaded revised goalkeeper strips."""
import argparse
import hashlib
import io
import json
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.request import Request, urlopen

from PIL import Image

MANIFEST = Path(__file__).resolve().parents[1] / "games/chess-football-godot/optional_keeper_dive_v1.json"
BASE = "https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v1"
ORIGIN = "https://staging.football.shadowops.dpdns.org"
TEAMS = ("fc_matthias", "real_enroque")
ACTIONS = ("dive", "land_belly", "land_side", "land_roll")


def config():
    meta = json.loads(MANIFEST.read_text())
    assert isinstance(meta["enabled"], bool), "Explicit runtime activation flag required"
    assert (meta["bucket"], meta["prefix"], meta["review_cdn_base"]) == ("football", "atlases/v1/", BASE)
    assert (meta["cell"], meta["columns"], meta["rows"], meta["footline"]) == ({"width": 160, "height": 144}, 8, 1, 130)
    assert len(meta["entries"]) == 8
    assert {(e["team"], e["action"]) for e in meta["entries"]} == {(t, a) for t in TEAMS for a in ACTIONS}
    for entry in meta["entries"]:
        assert entry["file"] == f'{entry["team"]}_keeper_{entry["action"]}_v1.webp'
        assert len(entry["lift_px"]) == 8
    return meta


def verify(entry, raw):
    name = entry["file"]
    assert len(raw) == entry["bytes"] and hashlib.sha256(raw).hexdigest() == entry["sha256"], f"{name}: byte/SHA mismatch"
    assert raw[:4] == b"RIFF" and raw[8:12] == b"WEBP" and int.from_bytes(raw[4:8], "little") + 8 == len(raw), f"{name}: RIFF"
    # Lossless chunk, not a lossy image silently re-encoded by a CDN.
    pos, lossless = 12, False
    while pos + 8 <= len(raw):
        chunk, length = raw[pos:pos+4], int.from_bytes(raw[pos+4:pos+8], "little")
        assert pos + 8 + length <= len(raw), f"{name}: truncated chunk"
        assert chunk != b"VP8 ", f"{name}: lossy"
        lossless |= chunk == b"VP8L"
        pos += 8 + length + (length % 2)
    assert lossless and pos == len(raw), f"{name}: missing lossless chunk"
    with Image.open(io.BytesIO(raw)) as im:
        assert im.format == "WEBP" and im.size == (1280, 144) and im.mode == "RGBA" and not getattr(im, "is_animated", False), name
        for i, lift in enumerate(entry["lift_px"]):
            bounds = im.crop((i*160, 0, (i+1)*160, 144)).getchannel("A").getbbox()
            assert bounds, f"{name} frame {i}: empty"
            x, y, right, bottom = bounds
            assert x >= 5 and right <= 155 and y >= 4 and right-x >= 40 and bottom-y >= 25, f"{name} frame {i}: geometry {bounds}"
            assert bottom == 130-lift, f"{name} frame {i}: ground/lift mismatch {bounds}"
    return name, raw


def fetch(entry):
    url = BASE + "/" + entry["file"]
    request = Request(url, headers={"Origin": ORIGIN, "User-Agent": "Football-keeper-dive-review/1"})
    with urlopen(request, timeout=20) as response:
        assert response.status == 200 and response.geturl() == url, f"{url}: HTTP/redirect"
        assert response.headers.get_content_type() == "image/webp", f"{url}: MIME"
        assert response.headers.get("Access-Control-Allow-Origin") in ("*", ORIGIN), f"{url}: CORS"
        raw = response.read(entry["bytes"]+1)
    return verify(entry, raw)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--local", type=Path, help="Verify original WebPs offline, no network")
    args = parser.parse_args()
    entries = config()["entries"]
    with ThreadPoolExecutor(max_workers=4) as pool:
        results = list(pool.map(lambda e: verify(e, (args.local / e["file"]).read_bytes()) if args.local else fetch(e), entries))
    args.output.mkdir(parents=True, exist_ok=False)
    for name, raw in results:
        (args.output / name).write_bytes(raw)
        print("FOOTBALL_KEEPER_DIVE_VERIFIED", name, hashlib.sha256(raw).hexdigest(), len(raw), flush=True)
    print("FOOTBALL_KEEPER_DIVE_PACK_OK sheets=8 frames=64 review_only=true")


if __name__ == "__main__":
    main()
