# Retro HD V0 — offline XI art review

This is a native, frozen-match comparison tool, not a gameplay feature or production asset rollout. The candidate contains idle poses only. Never blend it with the live animation bank.

From `games/chess-football-godot`, with Godot 4 and the two extracted V0 WebP files in an absolute directory:

```sh
godot --headless --path . --script res://tools/retro_hd_art_lab.gd -- /absolute/retro_hd_xi_preview --validate-only
godot --path . --script res://tools/retro_hd_art_lab.gd -- /absolute/retro_hd_xi_preview /absolute/captures
```

The second command requires a graphical renderer and the same complete verified Dense runtime bundle as the Web delivery pipeline (`assets/players/runtime_atlases/*.bin`). No fallback is silently accepted as the Dense baseline. The lab pins both candidate SHA-256 values, verifies dimensions and footline, instantiates the actual XI scene, freezes processing, and captures the existing raster bank then swaps only the 20 outfield raster materials and compensates foot anchors. Both shots share the same camera, geometry, positions and game state. Keepers remain unchanged; candidate does not include numbers or animated actions. Review `01-dense-baseline.png` and `02-retro-hd-v0-concept.png` at the same 1280x720 size. This proof is deliberately limited to static idle poses, not an animation or performance acceptance gate.

If any source file, pose, expected idle state or complete Dense baseline is missing, the lab rejects rather than pretending to compare. Do not copy concept art into production runtime assets. Author the next coherent locomotion/action generation only after visual review. See #487.

## Next locomotion candidate (offline)

From the repository root, run `python3 scripts/football_retro_hd_run_gate.py --candidate-dir /absolute/candidate --output-dir /absolute/review` with Pillow installed. Supply both `fc_matthias_retro_hd_run_24_candidate.webp` and `real_enroque_retro_hd_run_24_candidate.webp` as lossless 3072×720 WebPs. Each row contains 24 authored 128×144 poses in order: front, front diagonal, side, back diagonal, back. The structural report rejects empty, clipped or repeated silhouettes and repeated direction rows; it records per-frame and wraparound motion differences plus both input hashes and full-resolution contact sheets. The seam metrics are diagnostic only. Passing does not establish anatomy, gait, timing, style parity or actual match performance. This does not install the candidate, replace the idle proof, or approve any animation; review both clubs in motion at gameplay scale before proceeding to the other action families.

### Motion review

For structurally valid paired packs, the tool additionally exports five lossless animated PNGs (one per facing, both clubs side by side, native 128×144 cells, 24 original samples, 25 FPS for inspection only). Open them in a browser with APNG support. No interpolation or runtime speed change. A rejected or incomplete pack clears old motion previews from the same output directory. The report flags near-static transitions (delta ≤0.015) and jumps (delta ≥0.10 and greater than twice the median non-wrap delta), including transition index 23 (last to first). These heuristics are review prompts, not new rejection thresholds or proof of good gait. Compare foot contacts, support alternation and body timing manually at actual match zoom; a 25 FPS lab preview is not a real Godot performance test.

## Recover the original V0 run references

The six original lossless run strips are preserved in the saved offline review lab `football_retro_hd_v0_animation_lab_v2.html` (external art archive/user library, not the expiring CI V3 artifact). The verified copy has HTML SHA-256 `0e2b75405fa653b23b1e4e20b4cdbdc0421c29c2d10fa8e3e59607f6547ab2f4`. Recover the exact source bytes without executing the HTML:

```sh
python3 scripts/recover_football_retro_hd_v0.py --source /absolute/football_retro_hd_v0_animation_lab_v2.html --output-dir /absolute/v0-recovered
```

The output directory must not exist. All six embedded WebPs must match the pinned original hashes before output is created. `recovery.json` records provenance and missing diagonal views. This is the 8-frame, three-view V0 reference, **not** the separate five-view idle pack, historical V3, a complete 24-frame candidate, or approved runtime art. Preserve the source HTML in the external archive; do not commit its embedded blobs, install or publish these references automatically. See #487.
