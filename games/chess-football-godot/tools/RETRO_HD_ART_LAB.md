# Retro HD V0 — offline XI art review

This is a native, frozen-match comparison tool, not a gameplay feature or production asset rollout. The candidate contains idle poses only. Never blend it with the live animation bank.

From `games/chess-football-godot`, with Godot 4 and the two extracted V0 WebP files in an absolute directory:

```sh
godot --headless --path . --script res://tools/retro_hd_art_lab.gd -- /absolute/retro_hd_xi_preview --validate-only
godot --path . --script res://tools/retro_hd_art_lab.gd -- /absolute/retro_hd_xi_preview /absolute/captures
```

The second command requires a graphical renderer and the same complete verified Dense runtime bundle as the Web delivery pipeline (`assets/players/runtime_atlases/*.bin`). No fallback is silently accepted as the Dense baseline. The lab pins both candidate SHA-256 values, verifies dimensions and footline, instantiates the actual XI scene, freezes processing, and captures the existing raster bank then swaps only the 20 outfield raster materials and compensates foot anchors. Both shots share the same camera, geometry, positions and game state. Keepers remain unchanged; candidate does not include numbers or animated actions. Review `01-dense-baseline.png` and `02-retro-hd-v0-concept.png` at the same 1280x720 size. This proof is deliberately limited to static idle poses, not an animation or performance acceptance gate.

If any source file, pose, expected idle state or complete Dense baseline is missing, the lab rejects rather than pretending to compare. Do not copy concept art into production runtime assets. Author the next coherent locomotion/action generation only after visual review. See #487.
