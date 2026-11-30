# XI scale audit (ScaleOps)

Reference: 105 m x 68 m pitch, 4000 x 2600 pitch units, 0.014 stage units per pitch unit. Longitudinal conversion is 38.095 pitch units/m and 0.5333 stage units/m.

| Item | Nominal XI value | Equivalent physical scale |
| --- | ---: | ---: |
| Standing canonical billboard | 120 px x 0.0124 stage units/px | 2.79 m before perspective/pose compensation |
| Ball visual radius | 0.12 stage units | 0.225 m radius (0.45 m diameter) |
| Outfield base pace (before scouting modifiers) | 250 units/s | 23.625 km/h |
| Outfield sprint (before scouting modifiers) | 250 x 1.34 units/s | 31.6575 km/h |
| First-touch slow capture radius | 31 units | 0.814 m |
| XI dribble body contact radius | 48 units | 1.26 m |

The canonical player and ball display sizes are intentionally larger than literal regulation scale, and perspective correction changes the apparent body size. Do not equate render size with collision geometry. Movement speed at neutral stats is already broadly plausible; do not globally rescale speed merely because the pitch marks were wrong.

Next: compare current and physically sized body/ball at the same camera and viewport, including mobile and tactical mode; pick a readable scale from evidence. Preserve foot and ball contact anchoring, R2 art, keeper hand contact, input and gameplay balance. Revisit collision/target margins separately with live XI endurance metrics. No asset edits or visual scaling in this slice.

Goal kick XI now uses the front edge of the six-yard box (5.5 m); both goal lines are covered by the existing restart smoke. Legacy 5v5 keeps the historical 120-unit placement.
