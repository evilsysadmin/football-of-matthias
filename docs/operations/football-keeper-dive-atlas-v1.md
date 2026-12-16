# Keeper dive / palomita — authored atlas contract v1

The approved goalkeeper identity is in `assets/players/keeper_canon_v1/README.md`.
Keep the cap, gloves, long sleeves, body proportions and painterly raster look.
FC Matthias yellow/dark; Real Enroque muted cyan/teal jersey remap only.
The existing run and eight-frame reception sheets remain untouched.

## New source sheet

- Eight distinct full-body frames: ready, weight transfer, planted push,
  takeoff, horizontal extension with both gloves, landing on side, recovery
  to knee, return to standing. Both directions use the same validated
  animation with horizontal mirroring when appropriate.
- 160×144 normalized transparent cells, 1280×144 strip per team. Use the
  canonical 130px standing footline; horizontal poses must stay inside the
  cell without shrinking the body. Align ground-contact anchors separately
  for airborne and grounded poses. No painted ball or painted shadow.
- Generate from the approved keeper image, not the outfield player.
  Preserve the source and verify each cell individually before publishing.
- R2 bucket football, separate immutable objects:
  `atlases/v1/fc_matthias_keeper_dive_v1.webp` and
  `atlases/v1/real_enroque_keeper_dive_v1.webp`.
  Only enable a future manifest after exact SHA-256, decode, CORS and
  actual Godot captures have passed. Do not invent hashes or upload URLs.

## Runtime and mechanics

The current branch records normalized lateral reach from the actual successful
save contact. The existing skill-sensitive save radius is still authoritative;
central catches and lateral saves have distinct presentation intensity.
The procedural tilt is a fallback, not an authored dive animation.

A later authored loader should bind frames to the existing save timer,
align the independent 3D ball and shadow with the painted gloves and contact
pose, and transition to the already-existing reception animation without
snapping. Capture both directions, both kits, broadcast and tactical views.
No teleporting the physical keeper or expanding the legal save region
to compensate for visual motion. A failed unreachable attempt must not
become a save. Physical diving movement and failed-dive recovery are separate
gameplay work, not supplied by an atlas.

## Landing variants (KeeperOps II)

Keep the common ready/push/takeoff/extension poses, then author three distinct
landing/recovery sequences for both kits: belly (prone, elbows/gloves protect
ball, push up), side (hip/shoulder contact, knee recovery), roll (controlled
shoulder roll, ball protected, feet under body). No somersault on a routine
central catch. Each variant should have a dedicated normalized row/strip,
not a rotated standing sprite; use eight distinct frames per sequence and
validate the real ground contact and independent ball alignment.

Current deterministic prototype for demanding lateral saves (extension >=
0.65): keeping below 60 -> belly, 60–84 -> side, 85+ -> roll. Total action
and movement lock at default 0.58s base: 0.98 / 0.78 / 0.66 seconds. Ordinary
central catches and legacy fixtures retain their previous timing. These are
initial tuning thresholds, not a finished animation system. Revised artwork has been uploaded to R2; the renderer still uses the existing fallback until the verified pack and visual integration are admitted.

Art revision 2: eight operator-uploaded strips (both clubs, dive and three
landing sequences) use the wider cell to retain full horizontal extension.
The reviewed bytes and separate decoder are tracked in KeeperOps III; the
existing 128×144 reception atlas remains unchanged.

## Current hold after the timed roll review (#509)

The review-only roll clock now follows the five annotated grip points over the actual save timer. The four Godot sequences pass the motion budget, but the verified reception v1 art changes character rendering and kit at the standing handoff (particularly Real Enroque's muted gray-blue roll versus bright cyan catch). This is an artistic rejection for activation, not a byte-integrity or timer failure. Keep the entire dive/landing manifest disabled. Require original same-character crouch-to-standing, standing hold and release frames for both clubs; preserve cap, face, gloves, sleeve length, shorts, boot proportions, palette and footline. Compare actual match scale in both cameras and check continuity from recovery through hold and release, not just isolated poses. Do not recolor the full sprite or reuse the incompatible reception sheet as proof of a coherent bank. Both source families retain their existing immutable hashes; replacements require separate reviewed objects and a complete-bank admission contract.
