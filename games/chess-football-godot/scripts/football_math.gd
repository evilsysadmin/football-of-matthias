class_name ChessFootballMath
extends RefCounted

# Expand touchline-to-touchline by 16.7% while preserving the original
# centre and goal Y (790). The 3D stadium derives its geometry from this rect.
const PITCH_RECT := Rect2(80.0, -50.0, 2480.0, 1680.0)
# 5v5 arcade mouth: 360 pitch units. The 290-unit first enlargement still
# looked undersized against the widened pitch and left too little real target.
const GOAL_HALF_HEIGHT := 180.0
const PENALTY_AREA_DEPTH := 265.0
const PENALTY_AREA_HALF_WIDTH := 215.0
const PENALTY_SPOT_DEPTH := 175.0

# XI uses metres mapped to pitch units; preserve the historical arcade
# layout for the exact five-a-side pitch. Both referee and paint use these.
static func regulation_units(metres: float, pitch: Rect2) -> float:
	return metres * pitch.size.x / 105.0

static func penalty_area_depth(pitch: Rect2 = PITCH_RECT) -> float:
	return PENALTY_AREA_DEPTH if pitch == PITCH_RECT else regulation_units(16.5, pitch)

static func penalty_area_half_width(pitch: Rect2 = PITCH_RECT) -> float:
	return PENALTY_AREA_HALF_WIDTH if pitch == PITCH_RECT else regulation_units(20.16, pitch)

static func penalty_spot_depth(pitch: Rect2 = PITCH_RECT) -> float:
	return PENALTY_SPOT_DEPTH if pitch == PITCH_RECT else regulation_units(11.0, pitch)

static func goal_area_depth(pitch: Rect2 = PITCH_RECT) -> float:
	return PENALTY_AREA_DEPTH * 0.40 if pitch == PITCH_RECT else regulation_units(5.5, pitch)

static func goal_area_half_width(pitch: Rect2 = PITCH_RECT) -> float:
	return PENALTY_AREA_HALF_WIDTH * 0.79 if pitch == PITCH_RECT else regulation_units(9.16, pitch)

static func penalty_arc_radius(pitch: Rect2 = PITCH_RECT) -> float:
	return PENALTY_AREA_DEPTH * 0.58 if pitch == PITCH_RECT else regulation_units(9.15, pitch)

static func center_circle_radius(pitch: Rect2 = PITCH_RECT) -> float:
	return 105.0 if pitch == PITCH_RECT else regulation_units(9.15, pitch)

# Vertical simulation uses pitch-space units. With the current 3D contract
# (WORLD_SCALE 0.014, ground ball centre 0.18, radius 0.16, 1.50 crossbar
# centre and 0.075 bar thickness), about 80 units is the highest ball centre
# trajectory that still fits entirely below the bar.
const GOAL_MAX_FLIGHT_HEIGHT := 80.0
const GOAL_FRAME_POST_RADIUS := 16.0
const GOAL_FRAME_CROSSBAR_HEIGHT := 94.0
const GOAL_FRAME_CROSSBAR_RADIUS := 10.0
# Only narrowly missed posts or shots just over the bar merit the crowd gasp.
# Leave a safe gap beyond the physical frame hitboxes, which already have SFX.
const NEAR_MISS_SIDE_MARGIN := 64.0
const NEAR_MISS_ABOVE_MARGIN := 52.0

# The optional pitch is used only by 11v11-ready actors. All existing
# ball, match and restart callers keep the legacy 5v5 bounds by default.
static func clamp_to_pitch(position: Vector2, pitch: Rect2 = PITCH_RECT) -> Vector2:
	return Vector2(
		clampf(position.x, pitch.position.x + 20.0, pitch.end.x - 20.0),
		clampf(position.y, pitch.position.y + 20.0, pitch.end.y - 20.0)
	)

# Both pitch sizes share one authoritative geometry helper. Keep the
# historical default for every 5v5 caller and existing saved game.
static func goal_center(attacking_team: int, pitch: Rect2 = PITCH_RECT) -> Vector2:
	var x := pitch.end.x if attacking_team == 0 else pitch.position.x
	return Vector2(x, pitch.get_center().y)

# Full-pitch frame geometry. The legacy five-a-side contract is unchanged.
const PITCH_WORLD_SCALE := 0.014
## Readability compromise: 37.5 cm nominal diameter on the 105 m XI pitch.
## Smaller than the previous 45 cm display; keep woodwork clearance in sync.
const XI_BALL_WORLD_RADIUS := 0.10
const BALL_GROUND_CLEARANCE := 0.02

static func goal_half_width(pitch: Rect2 = PITCH_RECT) -> float:
	return GOAL_HALF_HEIGHT if pitch == PITCH_RECT else regulation_units(3.66, pitch)

static func goal_post_thickness(pitch: Rect2 = PITCH_RECT) -> float:
	return 0.075 if pitch == PITCH_RECT else regulation_units(0.12, pitch) * PITCH_WORLD_SCALE

static func goal_post_center_half_width(pitch: Rect2 = PITCH_RECT) -> float:
	return goal_half_width(pitch) if pitch == PITCH_RECT else goal_half_width(pitch) + goal_post_thickness(pitch) / (2.0 * PITCH_WORLD_SCALE)

# World height of the bar centre; the XI lower face is exactly 2.44 m.
static func goal_bar_world_height(pitch: Rect2 = PITCH_RECT) -> float:
	return 1.50 if pitch == PITCH_RECT else regulation_units(2.44, pitch) * PITCH_WORLD_SCALE + goal_post_thickness(pitch) * 0.5

static func goal_post_contact_radius(pitch: Rect2 = PITCH_RECT) -> float:
	return GOAL_FRAME_POST_RADIUS if pitch == PITCH_RECT else (XI_BALL_WORLD_RADIUS + goal_post_thickness(pitch) * 0.5) / PITCH_WORLD_SCALE

static func goal_crossbar_contact_radius(pitch: Rect2 = PITCH_RECT) -> float:
	return GOAL_FRAME_CROSSBAR_RADIUS if pitch == PITCH_RECT else goal_post_contact_radius(pitch)

static func goal_crossbar_flight_height(pitch: Rect2 = PITCH_RECT) -> float:
	return GOAL_FRAME_CROSSBAR_HEIGHT if pitch == PITCH_RECT else (goal_bar_world_height(pitch) - XI_BALL_WORLD_RADIUS - BALL_GROUND_CLEARANCE) / PITCH_WORLD_SCALE

static func goal_max_flight_height(pitch: Rect2 = PITCH_RECT) -> float:
	return GOAL_MAX_FLIGHT_HEIGHT if pitch == PITCH_RECT else goal_crossbar_flight_height(pitch) - goal_crossbar_contact_radius(pitch)

static func in_goal_mouth(position: Vector2, pitch: Rect2 = PITCH_RECT) -> bool:
	return absf(position.y - pitch.get_center().y) <= goal_half_width(pitch)

static func ball_fits_under_crossbar(flight_height: float, pitch: Rect2 = PITCH_RECT) -> bool:
	return flight_height <= goal_max_flight_height(pitch)

static func close_shot_miss_at_goal_line(
	point: Vector2, height: float, attacking_team: int, pitch: Rect2 = PITCH_RECT
) -> bool:
	if attacking_team not in [0, 1]:
		return false
	var crossed: bool = (
		point.x > pitch.end.x + 10.0 if attacking_team == 0
		else point.x < pitch.position.x - 10.0
	)
	if not crossed:
		return false
	var offset_y := absf(point.y - pitch.get_center().y)
	var outside_post := (
		offset_y > goal_half_width(pitch) + goal_post_contact_radius(pitch)
		and offset_y <= goal_half_width(pitch) + goal_post_contact_radius(pitch) + NEAR_MISS_SIDE_MARGIN
		and height <= goal_crossbar_flight_height(pitch) + goal_crossbar_contact_radius(pitch)
	)
	var above_bar := (
		offset_y <= goal_half_width(pitch) - goal_post_contact_radius(pitch)
		and height > goal_crossbar_flight_height(pitch) + goal_crossbar_contact_radius(pitch)
		and height <= goal_crossbar_flight_height(pitch) + goal_crossbar_contact_radius(pitch) + NEAR_MISS_ABOVE_MARGIN
	)
	return outside_post or above_bar

static func goal_frame_collision(
	previous_position: Vector2,
	current_position: Vector2,
	previous_height: float,
	current_height: float,
	pitch: Rect2 = PITCH_RECT,
) -> Dictionary:
	var delta_x: float = current_position.x - previous_position.x
	if absf(delta_x) < 0.001:
		return {}

	var center_y: float = pitch.get_center().y
	var goal_lines: Array[float] = [pitch.position.x, pitch.end.x]
	for goal_x in goal_lines:
		var from_side: float = previous_position.x - goal_x
		var to_side: float = current_position.x - goal_x
		if from_side * to_side > 0.0:
			continue
		var ratio: float = clampf((goal_x - previous_position.x) / delta_x, 0.0, 1.0)
		var contact_y: float = lerpf(previous_position.y, current_position.y, ratio)
		var contact_height: float = lerpf(previous_height, current_height, ratio)
		var post_delta: float = absf(absf(contact_y - center_y) - goal_post_center_half_width(pitch))
		if (
			post_delta <= goal_post_contact_radius(pitch)
			and contact_height <= goal_crossbar_flight_height(pitch) + goal_crossbar_contact_radius(pitch)
		):
			return {
				"kind": "post",
				"goal_x": goal_x,
				"contact_y": contact_y,
				"contact_height": contact_height,
			}

		var inside_posts: bool = (
			absf(contact_y - center_y)
			<= goal_half_width(pitch) - goal_post_contact_radius(pitch) * 0.35
		)
		if (
			inside_posts
			and absf(contact_height - goal_crossbar_flight_height(pitch))
			<= goal_crossbar_contact_radius(pitch)
		):
			return {
				"kind": "crossbar",
				"goal_x": goal_x,
				"contact_y": contact_y,
				"contact_height": contact_height,
			}
	return {}
