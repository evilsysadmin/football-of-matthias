extends SceneTree

# 11v11 goal-line slice: a full-size pitch must use its own nets, posts
# and crossbar, not score or rebound at the former 5v5 boundaries.
# This is a headless real-match regression, not a public mode switch.
const Formation = preload("res://scripts/football_match_formation.gd")

func _initialize() -> void:
	var five: Rect2 = ChessFootballMath.PITCH_RECT
	var eleven: Rect2 = Formation.ELEVEN_PITCH_RECT
	var center_y: float = eleven.get_center().y
	var old_x: float = five.end.x
	var right_x: float = eleven.end.x
	var left_x: float = eleven.position.x
	assert(eleven.get_center() == five.get_center())
	assert(ChessFootballMath.goal_center(0) == Vector2(old_x, center_y))
	assert(ChessFootballMath.goal_center(1) == Vector2(five.position.x, center_y))
	assert(ChessFootballMath.goal_center(0, eleven) == Vector2(right_x, center_y))
	assert(ChessFootballMath.goal_center(1, eleven) == Vector2(left_x, center_y))
	assert(ChessFootballMath.in_goal_mouth(Vector2(right_x, center_y), eleven))
	assert(not ChessFootballMath.in_goal_mouth(
		Vector2(right_x, center_y + ChessFootballMath.goal_half_width(eleven) + 1.0), eleven))
	# The old goal-plane crossing must not register as XI woodwork.
	var old_post_y: float = center_y + ChessFootballMath.GOAL_HALF_HEIGHT
	var xi_post_y: float = center_y + ChessFootballMath.goal_post_center_half_width(eleven)
	var units_per_metre := eleven.size.x / 105.0
	assert(is_equal_approx(ChessFootballMath.goal_half_width(eleven) * 2.0 / units_per_metre, 7.32))
	var bar_lower_face := ChessFootballMath.goal_bar_world_height(eleven) - ChessFootballMath.goal_post_thickness(eleven) * 0.5
	assert(is_equal_approx(bar_lower_face / ChessFootballMath.PITCH_WORLD_SCALE / units_per_metre, 2.44))
	assert(ChessFootballMath.goal_half_width(five) == ChessFootballMath.GOAL_HALF_HEIGHT)
	assert(ChessFootballMath.goal_max_flight_height(five) == ChessFootballMath.GOAL_MAX_FLIGHT_HEIGHT)
	var radius := ChessFootballMath.XI_BALL_WORLD_RADIUS
	assert(is_equal_approx(radius * 2.0 / ChessFootballMath.PITCH_WORLD_SCALE / units_per_metre, 0.375))
	var highest_ball_top := radius * 2.0 + ChessFootballMath.BALL_GROUND_CLEARANCE + ChessFootballMath.goal_max_flight_height(eleven) * ChessFootballMath.PITCH_WORLD_SCALE
	assert(is_equal_approx(highest_ball_top, bar_lower_face))
	assert(ChessFootballMath.goal_frame_collision(
		Vector2(old_x - 22.0, old_post_y),
		Vector2(old_x + 22.0, old_post_y),
		20.0, 20.0, eleven).is_empty())
	assert(String(ChessFootballMath.goal_frame_collision(
		Vector2(old_x - 22.0, old_post_y),
		Vector2(old_x + 22.0, old_post_y),
		20.0, 20.0)["kind"]) == "post")
	# Real 3D-mapped XI actor match, with the match physics paused only
	# while we place the ball at controlled test positions.
	var packed := load("res://main.tscn") as PackedScene
	assert(packed != null)
	var game = packed.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	assert(game.match_pitch == eleven)
	assert(game.debug_team_counts() == [11, 11])
	game.kickoff_active = false
	game.set_piece_active = false
	game.goal_restart_active = false
	game.ball.release(Vector2.RIGHT, 0.0)
	game.ball.flight_height = 0.0
	game.ball.global_position = Vector2(old_x + 22.0, center_y)
	game._check_goal()
	assert(game.score == [0, 0])
	assert(not game.goal_restart_active)
	# A ball over the expanded crossbar or outside the posts cannot score.
	game.ball.global_position = Vector2(right_x + 22.0, center_y)
	game.ball.flight_height = ChessFootballMath.goal_max_flight_height(eleven) + 5.0
	game._check_goal()
	assert(game.score == [0, 0])
	game.ball.flight_height = 0.0
	game.ball.global_position.y = center_y + ChessFootballMath.goal_half_width(eleven) + 30.0
	game._check_goal()
	assert(game.score == [0, 0])
	# Opt-in replay capture is bounded, consumes real rendered positions,
	# and freezes exactly once at the real goal transition.
	game.retro_hd_camera = true
	var replay: ChessFootball3DPresenter = game.presentation_3d
	assert(replay != null)
	game._update_3d_presentation(1.0 / 60.0)
	for tick in range(360):
		replay._capture_xi_replay_positions(1.0 / 60.0)
	assert(replay.debug_xi_replay_last_goal().is_empty())
	game.ball.global_position.y = center_y
	game._check_goal()
	assert(game.score == [1, 0] and game.goal_restart_active)
	assert(game.pending_restart_team_id == 1)
	game._update_3d_presentation(1.0 / 60.0)
	var clip: Array[Dictionary] = replay.debug_xi_replay_last_goal()
	assert(clip.size() >= 50 and clip.size() <= 61)
	assert(float(clip[-1]["time"]) - float(clip[0]["time"]) <= 4.0)
	var last_positions: PackedVector3Array = clip[-1]["positions"]
	assert(last_positions.size() == 23 and last_positions[22] == replay.ball_node.position)
	var pose: Dictionary = clip[-1]
	assert(pose["body_transforms"].size() == 22)
	assert(pose["body_sizes"].size() == 22)
	assert(pose["body_colors"].size() == 22)
	assert(pose["body_flags"].size() == 22)
	assert(pose["body_texture_ids"].size() == 22)
	assert(not pose.has("body_textures") and not pose.has("number_textures"))
	assert(pose["number_texture_ids"].size() == 22 and pose["number_offsets"].size() == 22)
	assert(pose["ball_transform"] == replay.ball_node.global_transform)
	var first_body: MeshInstance3D = replay.xi_raster_meshes[game.teams[0][0].get_instance_id()]
	var first_panel := first_body.mesh as QuadMesh
	var first_material := first_body.material_override as StandardMaterial3D
	assert(pose["body_transforms"][0] == first_body.global_transform)
	assert(pose["body_sizes"][0] == first_panel.size)
	assert(pose["body_colors"][0] == first_material.albedo_color)
	assert(pose["body_texture_ids"][0] == first_material.albedo_texture.get_instance_id())
	assert((int(pose["body_flags"][0]) >> 3) == int(first_material.billboard_mode))
	var original_transform: Transform3D = pose["body_transforms"][0]
	pose["body_transforms"][0] = Transform3D.IDENTITY
	assert(replay.debug_xi_replay_last_goal()[-1]["body_transforms"][0] == original_transform)
	print("FOOTBALL_XI_REPLAY_RASTER_OK actual_pose=true texture_ids=true isolation=true")
	for tick in range(12):
		replay._capture_xi_replay_positions(1.0 / 60.0)
	assert(replay.debug_xi_replay_last_goal().size() == clip.size())
	clip[0]["time"] = -100.0
	assert(float(replay.debug_xi_replay_last_goal()[0]["time"]) >= 0.0)
	assert(game.score == [1, 0] and game.pending_restart_team_id == 1)
	game.retro_hd_camera = false
	replay._capture_xi_replay_positions(0.0)
	assert(replay.debug_xi_replay_last_goal().is_empty())
	print("FOOTBALL_XI_REPLAY_CAPTURE_OK bounded=true goal_latched=true read_only=true opt_in=true")
	# Same exact full-size geometry on the left side.
	game.goal_restart_active = false
	game.ball.global_position = Vector2(left_x - 22.0, center_y)
	game.ball.flight_height = 0.0
	game._check_goal()
	assert(game.score == [1, 1] and game.pending_restart_team_id == 0)
	# A true right post hit must rebound *before* the full-size goal line.
	game.goal_restart_active = false
	game.ball.attach_to(game.teams[0][10])
	game.ball.release(Vector2.RIGHT, 930.0)
	var previous := Vector2(right_x - 22.0, xi_post_y)
	game.ball.global_position = Vector2(right_x + 15.0, xi_post_y)
	game.ball.flight_height = 20.0
	assert(game._resolve_goal_frame_collision(previous, 20.0) == "post")
	assert(game.ball.global_position.x < right_x)
	assert(game.ball.velocity.x < 0.0)
	# The other goal's crossbar uses the same selected pitch as the posts.
	var left_bar: Dictionary = ChessFootballMath.goal_frame_collision(
		Vector2(left_x + 25.0, center_y), Vector2(left_x - 25.0, center_y),
		ChessFootballMath.goal_crossbar_flight_height(eleven),
		ChessFootballMath.goal_crossbar_flight_height(eleven), eleven)
	assert(String(left_bar.get("kind", "")) == "crossbar")
	assert(is_equal_approx(float(left_bar["goal_x"]), left_x))
	# Real action modifiers choose technique at charge start. Releasing
	# the modifier before Enter cannot change a committed shot.
	var shooter: Footballer = game.teams[0][10]
	game._select_player(shooter)
	shooter.global_position = Vector2(right_x - 550.0, center_y)
	shooter.velocity = Vector2.RIGHT * 100.0
	var ground_speed: float = 0.0
	for sample in [["ground", "shot_ground_modifier", "RASO"], ["chip", "shot_chip_modifier", "VASELINA"], ["power", "sprint", "PEPINAZO DIRECTO"]]:
		var style: String = sample[0]
		var modifier: String = sample[1]
		assert(InputMap.has_action(modifier))
		game.ball.attach_to(shooter)
		Input.action_press(modifier)
		game._begin_desktop_shot_charge(0.4)
		Input.action_release(modifier)
		assert(game.xi_shot_style == style)
		var ratio := 0.75 if style != "power" else 0.05
		game.shot_charge_seconds = ratio * game.SHOT_CHARGE_SECONDS
		assert(game._xi_shot_style_label(ratio) == sample[2])
		game.debug_release_charged_shot()
		assert(game.ball.carrier == null and game.ball.last_release_was_shot)
		assert(game.xi_shot_style == "auto")
		assert(shooter.xi_active_shot_art_style() == style)
		assert(shooter.visual.animation == &"shoot")
		assert(is_equal_approx(shooter.action_lock_seconds, lerpf(0.58, 0.82, ratio)))
		if style == "ground":
			ground_speed = game.ball.velocity.length()
			assert(game.ball.vertical_velocity == 0.0)
			game.ball.tick_ball(0.10)
			assert(game.ball.flight_height == 0.0)
		elif style == "chip":
			assert(game.ball.velocity.length() < ground_speed)
			assert(game.ball.vertical_velocity > 200.0)
			game.ball.tick_ball(0.10)
			assert(game.ball.flight_height > 20.0)
		else:
			assert(game.ball.velocity.length() > ground_speed)
			assert(game.ball.vertical_velocity <= 140.0)
	# A carrying player can have the ball ahead and to the side after a
	# turn. Every straight XI shot must start at that exact world position,
	# and its initial ray must aim at the selected goal point, not at a
	# parallel ray offset by the carrier's body-to-ball distance.
	for sample in [["auto", ""], ["ground", "shot_ground_modifier"], ["chip", "shot_chip_modifier"], ["power", "sprint"]]:
		var modifier: String = sample[1]
		for side in [-1.0, 1.0]:
			game.ball.attach_to(shooter)
			game.ball.global_position = shooter.global_position + Vector2(32.0, side * 48.0)
			var kick_origin: Vector2 = game.ball.global_position
			var target: Vector2 = game.debug_assisted_shot_target(shooter, side * 0.6)
			if not modifier.is_empty():
				Input.action_press(modifier)
			game._begin_desktop_shot_charge(side * 0.6)
			if not modifier.is_empty():
				Input.action_release(modifier)
			assert(game.xi_shot_style == sample[0])
			game.shot_charge_seconds = 0.75 * game.SHOT_CHARGE_SECONDS
			game.debug_release_charged_shot()
			assert(game.ball.global_position == kick_origin)
			assert(game.ball.velocity.normalized().is_equal_approx((target - kick_origin).normalized()))
			assert(game.ball.shot_curve_rate == 0.0)
			var parameters: Vector2 = game._xi_shot_parameters(sample[0], 0.75)
			var expected_lift: float = game._safe_shot_lift_from_origin(kick_origin, target, game.ball.velocity.length(), parameters.y)
			assert(is_equal_approx(game.ball.vertical_velocity, expected_lift))
	print("FOOTBALL_XI_PHYSICAL_KICK_ORIGIN_OK straight_styles=4 both_sides=true no_teleport=true")
	# X+Enter latches a real signed curve, with no mid-flight homing.
	# Each side uses the actual shot release and advances physical ticks.
	assert(InputMap.has_action("shot_finesse_modifier"))
	for aim in [-0.6, 0.6]:
		game.ball.attach_to(shooter)
		Input.action_press("shot_finesse_modifier")
		Input.action_press("sprint")
		game._begin_desktop_shot_charge(aim)
		Input.action_release("shot_finesse_modifier")
		Input.action_release("sprint")
		assert(game.xi_shot_style == "finesse")
		assert(game._xi_shot_style_label(0.8) == "TIRO COLOCADO")
		game.shot_charge_seconds = 0.8 * game.SHOT_CHARGE_SECONDS
		game.debug_release_charged_shot()
		assert(game.ball.carrier == null and game.ball.last_release_was_shot)
		assert(signf(game.ball.shot_curve_rate) == signf(aim))
		assert(shooter.xi_active_shot_art_style() == "finesse")
		assert(game.xi_shot_style == "auto")
		shooter.advance_action_clock(0.15)
		assert(shooter.xi_active_shot_art_style() == "finesse")
		var initial_direction: Vector2 = game.ball.velocity.normalized()
		for step in range(12):
			game.ball.tick_ball(1.0 / 60.0)
		assert(signf(initial_direction.angle_to(game.ball.velocity.normalized())) == signf(aim))
		var crossed := false
		for step in range(180):
			game.ball.tick_ball(1.0 / 60.0)
			if game.ball.global_position.x >= right_x:
				crossed = true
				break
		assert(crossed and ChessFootballMath.in_goal_mouth(game.ball.global_position, eleven))
		assert(game.ball.flight_height <= ChessFootballMath.goal_max_flight_height(eleven))
	# Rebounding from woodwork must consume the shot's original spin.
	game.ball.attach_to(shooter)
	game.ball.release(Vector2.RIGHT, 930.0, 400.0, true, 0.5)
	assert(game.ball.shot_curve_rate > 0.0)
	game.ball.global_position = Vector2(right_x + 15.0, xi_post_y)
	game.ball.flight_height = 20.0
	assert(game._resolve_goal_frame_collision(previous, 20.0) == "post")
	assert(game.ball.shot_curve_rate == 0.0)
	print("FOOTBALL_XI_FINESSE_OK both_bends=true chord_latched=true physical_flight=true post_reset=true")
	game.ball.attach_to(shooter)
	game._begin_desktop_shot_charge(0.0)
	assert(game.xi_shot_style == "auto")
	game._cancel_shot_charge()
	game.match_team_size = 5
	Input.action_press("sprint")
	game._begin_desktop_shot_charge(0.0)
	Input.action_release("sprint")
	assert(game.xi_shot_style == "auto")
	game._cancel_shot_charge()
	game.match_team_size = 11
	# A subsequent ordinary real shot must not inherit the previous
	# finesse identity, even if it is released before the old lock expires.
	game.ball.attach_to(shooter)
	game._begin_desktop_shot_charge(0.0)
	game.shot_charge_seconds = 0.4 * game.SHOT_CHARGE_SECONDS
	game.debug_release_charged_shot()
	assert(shooter.xi_active_shot_art_style() == "auto")
	assert(shooter.visual.animation == &"shoot")
	assert(game.ball.shot_curve_rate == 0.0)
	shooter.advance_action_clock(1.0)
	assert(shooter.xi_active_shot_art_style() == "auto")
	print("FOOTBALL_XI_SHOT_ART_LIVE_OK committed=true fallback=true no_stale_style=true")
	print("FOOTBALL_XI_SHOT_STYLES_OK ground=true chip=true power=true modifier_latched=true legacy=true")
	print("FOOTBALL_XI_GOAL_LINE_OK full_pitch=1 no_old_goal=1 woodwork=1 both_sides=1 legacy=unchanged")
	quit(0)
