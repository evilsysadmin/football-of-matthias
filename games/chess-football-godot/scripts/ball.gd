class_name FootballBall
extends CharacterBody2D

var carrier: Footballer = null
# Physical possession age in match time (not wall-clock or CPU decision time).
# It resets on EVERY new first touch, including successive touches by the
# same footballer. The CPU uses it to avoid instant passing chains in XI.
var possession_seconds: float = 0.0
var last_touch_team_id: int = -1
# Presentation provenance only: explicit committed XI keeper distribution.
# Never infer a hand throw from lift or treat a tackle/loose-ball release
# as a keeper action. Cleared by every subsequent release or possession.
var keeper_distribution_kind: String = ""
var keeper_distribution_actor_id: int = 0
var keeper_distribution_action_serial: int = -1
# Transient provenance for stadium reactions only. Gameplay ignores these.
# Any possession or non-shot release clears it, so passes and rebounds cannot
# masquerade as a close shot at the other goal line.
var last_release_was_shot: bool = false
var shot_flight_seconds: float = 0.0
# Match-local counting, separate from the transient audio provenance above.
# Only an actual controlled shot release earns an attempt; no loose-ball poke.
var shot_attempts_by_team: Array[int] = [0, 0]
var keeper_shot_stops_by_team: Array[int] = [0, 0]
var last_counted_shot_team: int = -1
var friction: float = 0.965
var fast_ball_friction: float = 0.982
var max_speed: float = 1260.0
var flight_height: float = 0.0
var vertical_velocity: float = 0.0
const FAST_BALL_THRESHOLD := 650.0
const BALL_GRAVITY := 1120.0
const AIR_FRICTION := 0.992
const GROUND_BOUNCE := 0.24
const MIN_BOUNCE_SPEED := 82.0
# Signed horizontal angular velocity, separate from visual roll.
const XI_MAX_SHOT_CURVE := 0.85
const XI_SHOT_CURVE_DECAY := 1.1
var shot_curve_rate: float = 0.0
var spin_direction: float = 1.0
var reclaim_block_player: Footballer = null
var reclaim_block_seconds: float = 0.0
const RECLAIM_BLOCK_SECONDS := 0.22
# XI possession stays authoritative, but the ball rolls between successive
# touches instead of being teleported to an identical boot offset every frame.
const XI_TOUCH_STRIDE_DISTANCE := 88.0
const XI_TOUCH_BASE_LEAD := 11.0
const XI_TOUCH_PUSH_LEAD := 20.0
const XI_TOUCH_FOLLOW_PER_SECOND := 22.0
var xi_carry_distance: float = 0.0
# On a glancing (non-clean) tackle, the tackler must not magnetically
# reclaim the deflection in the same frame. Other nearby players stay eligible.
var contact_reclaim_block_player: Footballer = null
var contact_reclaim_block_seconds: float = 0.0

func attach_to(player: Footballer, preserve_contact: bool = false) -> void:
	keeper_distribution_kind = ""
	keeper_distribution_actor_id = 0
	keeper_distribution_action_serial = -1
	shot_curve_rate = 0.0
	last_counted_shot_team = -1
	last_release_was_shot = false
	shot_flight_seconds = 0.0
	reclaim_block_player = null
	reclaim_block_seconds = 0.0
	contact_reclaim_block_player = null
	contact_reclaim_block_seconds = 0.0
	if carrier != null:
		carrier.has_ball = false
		carrier.queue_redraw()
	carrier = player
	possession_seconds = 0.0
	xi_carry_distance = 0.0
	last_touch_team_id = player.team_id
	velocity = Vector2.ZERO
	flight_height = 0.0
	vertical_velocity = 0.0
	rotation = 0.0
	player.has_ball = true
	player.queue_redraw()
	# A legal loose-ball claim already occurred at the authoritative world
	# position. Let XI outfield control converge through the existing carry
	# follow instead of teleporting across the receiving player's body.
	if not (preserve_contact and player.match_pitch == FootballMatchFormation.ELEVEN_PITCH_RECT
		and player.role != "keeper"):
		global_position = player.global_position + player.ball_anchor()

func release(direction: Vector2, power: float, lift_velocity: float = 0.0, is_shot: bool = false, curve_rate: float = 0.0, keeper_distribution: bool = false) -> void:
	keeper_distribution_kind = ""
	keeper_distribution_actor_id = 0
	keeper_distribution_action_serial = -1
	# Tracking is sound-only and resets on every release, not just touches.
	last_release_was_shot = is_shot
	shot_flight_seconds = 0.0
	# The new kick/deflection supersedes any old glancing-contact restriction.
	contact_reclaim_block_player = null
	contact_reclaim_block_seconds = 0.0
	var previous_carrier: Footballer = carrier
	# Only explicitly requested airborne XI outfield shots can curve.
	# Ordinary releases, passes, rebounds and the historical fixture reset it.
	shot_curve_rate = 0.0
	if is_shot and power > 0.0 and lift_velocity > 0.0 and is_finite(curve_rate) and previous_carrier != null and previous_carrier.role != "keeper" and previous_carrier.match_pitch == FootballMatchFormation.ELEVEN_PITCH_RECT:
		shot_curve_rate = clampf(curve_rate, -XI_MAX_SHOT_CURVE, XI_MAX_SHOT_CURVE)
	last_counted_shot_team = -1
	if is_shot and power > 0.0 and previous_carrier != null:
		var shooter_team: int = previous_carrier.team_id
		if shooter_team in [0, 1]:
			shot_attempts_by_team[shooter_team] += 1
			last_counted_shot_team = shooter_team
	if previous_carrier != null:
		last_touch_team_id = previous_carrier.team_id
		previous_carrier.has_ball = false
		previous_carrier.queue_redraw()
	reclaim_block_player = previous_carrier
	reclaim_block_seconds = RECLAIM_BLOCK_SECONDS if previous_carrier != null else 0.0
	carrier = null
	possession_seconds = 0.0
	var dir := direction.normalized() if direction.length_squared() > 0.001 else Vector2.RIGHT
	spin_direction = -1.0 if dir.x < 0.0 else 1.0
	velocity = dir * minf(power, max_speed)
	flight_height = 0.0
	vertical_velocity = maxf(0.0, lift_velocity)
	if (
		keeper_distribution and previous_carrier != null
		and previous_carrier.role == "keeper"
		and previous_carrier.match_pitch == FootballMatchFormation.ELEVEN_PITCH_RECT
		and velocity.is_finite() and velocity.length_squared() > 0.0
		and is_finite(vertical_velocity)
	):
		keeper_distribution_actor_id = int(previous_carrier.get_instance_id())
		keeper_distribution_action_serial = previous_carrier.action_visual_serial
		keeper_distribution_kind = "lifted" if vertical_velocity > 0.0 else "ground"

# Read-only query for presentation. The action clock, rather than an
# independent provenance timer, bounds any future release animation.
func keeper_distribution_for(player: Footballer) -> String:
	if player == null or carrier != null or keeper_distribution_actor_id != int(player.get_instance_id()):
		return ""
	if player.action_lock_seconds <= 0.0 or player.sent_off or player.action_visual_serial != keeper_distribution_action_serial:
		return ""
	return keeper_distribution_kind

# Called only by the match after a legal keeper-save geometry check.
# A caught cross/pass or teammate's ball is not an opposition shot stop.
# Consume the provenance so the same shot can never be counted twice.
func record_keeper_shot_stop(keeper: Footballer) -> void:
	if carrier != null or not last_release_was_shot or keeper.role != "keeper":
		return
	if keeper.team_id not in [0, 1] or last_counted_shot_team != 1 - keeper.team_id:
		return
	keeper_shot_stops_by_team[keeper.team_id] += 1
	last_counted_shot_team = -1


func reset_shot_statistics() -> void:
	shot_attempts_by_team = [0, 0]
	keeper_shot_stops_by_team = [0, 0]
	last_counted_shot_team = -1


func tick_ball(delta: float) -> void:
	if last_release_was_shot and carrier == null:
		shot_flight_seconds += maxf(0.0, delta)
	reclaim_block_seconds = maxf(0.0, reclaim_block_seconds - delta)
	if reclaim_block_seconds <= 0.0:
		reclaim_block_player = null
	contact_reclaim_block_seconds = maxf(0.0, contact_reclaim_block_seconds - delta)
	if contact_reclaim_block_seconds <= 0.0:
		contact_reclaim_block_player = null
	if carrier != null:
		possession_seconds += maxf(delta, 0.0)
		var destination: Vector2 = carrier.global_position + carrier.ball_anchor()
		if (
			carrier.match_pitch == FootballMatchFormation.ELEVEN_PITCH_RECT
			and carrier.role != "keeper"
		):
			var run_speed := carrier.velocity.length()
			if run_speed > 36.0:
				xi_carry_distance += run_speed * maxf(delta, 0.0)
				var stride_phase := fposmod(
					xi_carry_distance / XI_TOUCH_STRIDE_DISTANCE, 1.0
				)
				var forward: Vector2 = carrier.xi_ball_touch_direction()
				var lead := XI_TOUCH_BASE_LEAD + XI_TOUCH_PUSH_LEAD * sin(PI * stride_phase)
				# Ordinary close control should not jump to a full running touch
				# just above the movement threshold. Preserve authored dribbles.
				if carrier.dribble_burst_seconds <= 0.0:
					var full_touch_speed := maxf(37.0, carrier.base_speed * 0.6)
					lead *= smoothstep(36.0, full_touch_speed, run_speed)
				destination += forward * lead
			# A short follow-through gives the ball its own pace on turns.
			# Zero-delta debug/restart positioning must remain deterministic.
			var follow := clampf(delta * XI_TOUCH_FOLLOW_PER_SECOND, 0.0, 1.0)
			if delta <= 0.0:
				follow = 1.0
			var previous: Vector2 = global_position
			global_position = global_position.lerp(destination, follow)
			# The carrier never loses possession to interpolation: cap the
			# offset so sharp turns cannot strand a protected ball behind.
			var offset: Vector2 = global_position - carrier.global_position
			global_position = carrier.global_position + offset.limit_length(84.0)
			if run_speed > 36.0 and delta > 0.0:
				var travelled := global_position.distance_to(previous)
				rotation += travelled * 0.012 * (-1.0 if carrier.velocity.x < 0.0 else 1.0)
		else:
			# Goalkeeper and historical five-a-side physics are unchanged.
			global_position = destination
			rotation = 0.0
		flight_height = 0.0
		vertical_velocity = 0.0
		return

	if flight_height > 0.0 or vertical_velocity > 0.0:
		vertical_velocity -= BALL_GRAVITY * delta
		flight_height += vertical_velocity * delta
		if flight_height <= 0.0:
			flight_height = 0.0
			if absf(vertical_velocity) >= MIN_BOUNCE_SPEED:
				vertical_velocity = -vertical_velocity * GROUND_BOUNCE
			else:
				vertical_velocity = 0.0

	# Ball collision/restarts are resolved explicitly by match.gd. Move with the
	# delta passed into this simulation step instead of CharacterBody2D's hidden
	# physics delta so runtime and deterministic smoke use identical kinematics.
	# Airborne spin rotates the actual horizontal velocity; no homing,
	# target correction or energy gain. Integrate the decaying angular
	# rate analytically and use its midpoint heading for displacement.
	var turn := 0.0
	if shot_curve_rate != 0.0:
		if flight_height <= 0.0 or velocity.length_squared() < 16.0:
			shot_curve_rate = 0.0
		elif delta > 0.0:
			var decay := exp(-XI_SHOT_CURVE_DECAY * delta)
			turn = shot_curve_rate * (1.0 - decay) / XI_SHOT_CURVE_DECAY
			shot_curve_rate *= decay
	if turn != 0.0:
		global_position += velocity.rotated(turn * 0.5) * delta
		velocity = velocity.rotated(turn)
	else:
		global_position += velocity * delta
	rotation += velocity.length() * delta * 0.012 * spin_direction
	var active_friction := AIR_FRICTION if flight_height > 0.0 else (fast_ball_friction if velocity.length() >= FAST_BALL_THRESHOLD else friction)
	velocity *= pow(active_friction, delta * 60.0)
	if velocity.length() < 4.0:
		velocity = Vector2.ZERO

func block_glancing_reclaim(player: Footballer, seconds: float) -> void:
	contact_reclaim_block_player = player
	contact_reclaim_block_seconds = maxf(0.0, seconds)


func reclaim_blocked_for(player: Footballer) -> bool:
	return (
		(reclaim_block_seconds > 0.0 and reclaim_block_player == player)
		or (
			contact_reclaim_block_seconds > 0.0
			and contact_reclaim_block_player == player
		)
	)

func airborne() -> bool:
	return flight_height > 1.0 or vertical_velocity > 1.0

func _draw() -> void:
	draw_circle(Vector2.ZERO, 9.0, Color(0.96, 0.96, 0.92))
	draw_circle(Vector2.ZERO, 9.0, Color(0.08, 0.09, 0.10), false, 1.5)
	var center_patch := PackedVector2Array()
	for i in range(5):
		var angle := -PI * 0.5 + TAU * float(i) / 5.0
		center_patch.append(Vector2(cos(angle), sin(angle)) * 3.4)
	draw_colored_polygon(center_patch, Color(0.11, 0.12, 0.13))
	draw_circle(Vector2(-5.5, 2.5), 1.8, Color(0.16, 0.17, 0.18))
	draw_circle(Vector2(5.5, 2.3), 1.7, Color(0.16, 0.17, 0.18))
