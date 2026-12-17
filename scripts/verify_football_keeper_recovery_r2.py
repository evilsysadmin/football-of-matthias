#!/usr/bin/env python3
"""Read-only preflight for the two disabled recovery review strips."""
import json
import shutil
import sys
import io
import hashlib
from urllib.request import Request, urlopen
from pathlib import Path
from PIL import Image
from verify_football_keeper_dive_r2 import config, fetch, TEAMS, BASE, ORIGIN

def verify_bridge(source):
    meta = json.loads(source.read_text())
    assert meta["enabled"] is False and meta["status"] == "candidate_only"
    assert (meta["cell"], meta["columns"], meta["rows"], meta["footline"]) == ({"width": 160, "height": 144}, 3, 1, 130)
    assert meta["insert_between_roll_cells"] == [3, 4]
    entries = meta["entries"]
    assert len(entries) == 2 and {e["team"] for e in entries} == set(TEAMS)
    verified = []
    alpha = None
    for e in entries:
        name = e["file"]
        assert name == e["team"] + "_keeper_roll_bridge_candidate_v2.webp"
        assert 0 < e["bytes"] < 100000 and len(e["sha256"]) == 64
        url = BASE + "/" + name
        request = Request(url, headers={"Origin": ORIGIN, "User-Agent": "Football-keeper-bridge-review/2"})
        with urlopen(request, timeout=20) as response:
            assert response.status == 200 and response.geturl() == url
            assert response.headers.get_content_type() == "image/webp"
            assert response.headers.get("Access-Control-Allow-Origin") in ("*", ORIGIN)
            raw = response.read(e["bytes"] + 1)
        assert len(raw) == e["bytes"] and hashlib.sha256(raw).hexdigest() == e["sha256"]
        assert raw[:4] == b"RIFF" and raw[8:12] == b"WEBP" and int.from_bytes(raw[4:8], "little") + 8 == len(raw)
        pos, lossless = 12, False
        while pos + 8 <= len(raw):
            chunk, length = raw[pos:pos+4], int.from_bytes(raw[pos+4:pos+8], "little")
            assert pos + 8 + length <= len(raw) and chunk != b"VP8 "
            lossless |= chunk == b"VP8L"
            pos += 8 + length + (length % 2)
        assert lossless and pos == len(raw)
        with Image.open(io.BytesIO(raw)) as im:
            assert im.format == "WEBP" and im.size == (480, 144) and im.mode == "RGBA" and not getattr(im, "is_animated", False)
            current = im.getchannel("A").tobytes()
            assert alpha is None or alpha == current
            alpha = current
            assert len(e["grip_px"]) == len(e["lift_px"]) == len(e["frame_bounds"]) == 3
            distinct = set()
            for i in range(3):
                cell = im.crop((i*160, 0, (i+1)*160, 144))
                bounds = cell.getchannel("A").getbbox()
                assert bounds and list(bounds) == e["frame_bounds"][i]
                assert bounds[3] == 130 - e["lift_px"][i]
                x, y = e["grip_px"][i]
                assert 0 <= x < 160 and 0 <= y < 144
                distinct.add(hashlib.sha256(cell.tobytes()).hexdigest())
            assert len(distinct) == 3
        verified.append((name, raw))
        print("FOOTBALL_KEEPER_BRIDGE_R2_VERIFIED", name, e["sha256"], flush=True)
    return verified

def verify_foot_distribution(source):
    meta = json.loads(source.read_text())
    assert meta["enabled"] is False and meta["status"] == "candidate_only"
    assert (meta["cell"], meta["columns"], meta["rows"], meta["footline"]) == ({"width": 160, "height": 144}, 4, 1, 130)
    assert meta["ball_baked"] is False and meta["shadow_baked"] is False
    assert meta["sequences"] == {"ground": [0, 2, 3], "lifted": [0, 1, 2, 3]}
    entries = meta["entries"]
    assert len(entries) == 2 and {e["team"] for e in entries} == set(TEAMS)
    verified = []
    for e in entries:
        name = e["file"]
        assert name == e["team"] + "_keeper_foot_distribution_candidate_v1.webp"
        assert 0 < e["bytes"] < 100000 and len(e["sha256"]) == 64
        url = BASE + "/" + name
        request = Request(url, headers={"Origin": ORIGIN, "User-Agent": "Football-keeper-foot-review/1"})
        with urlopen(request, timeout=20) as response:
            assert response.status == 200 and response.geturl() == url
            assert response.headers.get_content_type() == "image/webp"
            assert response.headers.get("Access-Control-Allow-Origin") in ("*", ORIGIN)
            raw = response.read(e["bytes"] + 1)
        assert len(raw) == e["bytes"] and hashlib.sha256(raw).hexdigest() == e["sha256"]
        assert raw[:4] == b"RIFF" and raw[8:12] == b"WEBP" and int.from_bytes(raw[4:8], "little") + 8 == len(raw)
        pos, lossless = 12, False
        while pos + 8 <= len(raw):
            chunk, length = raw[pos:pos+4], int.from_bytes(raw[pos+4:pos+8], "little")
            assert pos + 8 + length <= len(raw) and chunk != b"VP8 "
            lossless |= chunk == b"VP8L"
            pos += 8 + length + (length % 2)
        assert lossless and pos == len(raw)
        with Image.open(io.BytesIO(raw)) as im:
            assert im.format == "WEBP" and im.size == (640, 144) and im.mode == "RGBA" and not getattr(im, "is_animated", False)
            assert len(e["frame_bounds"]) == 4
            hashes = set()
            for i, bounds in enumerate(e["frame_bounds"]):
                cell = im.crop((i * 160, 0, (i + 1) * 160, 144))
                assert list(cell.getchannel("A").getbbox()) == bounds
                assert bounds[3] == 130 and bounds[0] >= 5 and bounds[2] <= 155 and bounds[1] >= 4
                hashes.add(hashlib.sha256(cell.tobytes()).hexdigest())
            assert len(hashes) == 4
        verified.append((name, raw))
        print("FOOTBALL_KEEPER_FOOT_R2_VERIFIED", name, e["sha256"], flush=True)
    return verified

def verify_foot_transition(source):
    meta = json.loads(source.read_text())
    assert meta["enabled"] is False and meta["status"] == "candidate_only"
    assert (meta["cell"], meta["columns"], meta["rows"], meta["footline"]) == ({"width": 160, "height": 144}, 2, 1, 130)
    assert meta["ball_baked"] is False and meta["shadow_baked"] is False
    assert meta["grip_px"] == [[109.5, 118.5], None]
    entries = meta["entries"]
    assert len(entries) == 2 and {e["team"] for e in entries} == set(TEAMS)
    verified = []
    alpha = None
    for e in entries:
        name = e["file"]
        assert name == e["team"] + "_keeper_foot_transition_candidate_v1.webp"
        url = BASE + "/" + name
        request = Request(url, headers={"Origin": ORIGIN, "User-Agent": "Football-keeper-transition-review/1"})
        with urlopen(request, timeout=20) as response:
            assert response.status == 200 and response.geturl() == url
            assert response.headers.get_content_type() == "image/webp"
            assert response.headers.get("Access-Control-Allow-Origin") in ("*", ORIGIN)
            raw = response.read(e["bytes"] + 1)
        assert len(raw) == e["bytes"] and hashlib.sha256(raw).hexdigest() == e["sha256"]
        assert raw[:4] == b"RIFF" and raw[8:12] == b"WEBP" and int.from_bytes(raw[4:8], "little") + 8 == len(raw)
        pos, lossless = 12, False
        while pos + 8 <= len(raw):
            chunk, length = raw[pos:pos+4], int.from_bytes(raw[pos+4:pos+8], "little")
            assert pos + 8 + length <= len(raw) and chunk != b"VP8 "
            lossless |= chunk == b"VP8L"
            pos += 8 + length + (length % 2)
        assert lossless and pos == len(raw)
        with Image.open(io.BytesIO(raw)) as im:
            assert im.format == "WEBP" and im.size == (320, 144) and im.mode == "RGBA" and not getattr(im, "is_animated", False)
            current = im.getchannel("A").tobytes()
            assert alpha is None or alpha == current
            alpha = current
            assert len(e["frame_bounds"]) == 2
            hashes = set()
            for i, bounds in enumerate(e["frame_bounds"]):
                cell = im.crop((i * 160, 0, (i + 1) * 160, 144))
                assert list(cell.getchannel("A").getbbox()) == bounds
                assert bounds[3] == 130 and bounds[0] >= 5 and bounds[2] <= 155 and bounds[1] >= 4
                hashes.add(hashlib.sha256(cell.tobytes()).hexdigest())
            assert len(hashes) == 2
        verified.append((name, raw))
        print("FOOTBALL_KEEPER_TRANSITION_R2_VERIFIED", name, e["sha256"], flush=True)
    return verified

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
    bridge_source = source.with_name("keeper_recovery_candidate_bridge_v2.json")
    verified.extend(verify_bridge(bridge_source))
    foot_source = source.with_name("keeper_recovery_candidate_foot_distribution.json")
    verified.extend(verify_foot_distribution(foot_source))
    transition_source = source.with_name("keeper_recovery_candidate_foot_transition.json")
    verified.extend(verify_foot_transition(transition_source))
    output = Path(sys.argv[1])
    output.mkdir(parents=True, exist_ok=False)
    shutil.copyfile(source, output / "candidate-review.json")
    shutil.copyfile(bridge_source, output / "bridge-review.json")
    shutil.copyfile(foot_source, output / "foot-review.json")
    shutil.copyfile(transition_source, output / "foot-transition-review.json")
    for name, raw in verified:
        (output / name).write_bytes(raw)
    print("FOOTBALL_KEEPER_RECOVERY_R2_OK sheets=2 held_anchors=10 disabled=true")

if __name__ == "__main__":
    main()
