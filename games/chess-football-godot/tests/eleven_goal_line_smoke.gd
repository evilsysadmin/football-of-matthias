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
	game.ball.global_position.y = center_y
	game._check_goal()
	assert(game.score == [1, 0] and game.goal_restart_active)
	assert(game.pending_restart_team_id == 1)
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
	# Explicit shooting techniques release the actual ball and use its
	# real gravity/ground friction. Same charge, different trajectories.
	assert(InputMap.has_action("cycle_shot_style"))
	var shooter: Footballer = game.teams[0][10]
	game._select_player(shooter)
	shooter.global_position = Vector2(right_x - 550.0, center_y)
	shooter.velocity = Vector2.RIGHT * 100.0
	var ground_speed: float = 0.0
	for style in ["ground", "chip"]:
		game.ball.attach_to(shooter)
		assert(game._cycle_xi_shot_style())
		if style == "chip":
			assert(game._cycle_xi_shot_style())
		assert(game.xi_shot_style == style)
		game.debug_force_shot_charge(0.75, 0.4)
		assert(game._xi_shot_style_label(0.75) == ("RASO" if style == "ground" else "VASELINA"))
		game.debug_release_charged_shot()
		assert(game.ball.carrier == null and game.ball.last_release_was_shot)
		assert(game.xi_shot_style == "auto")
		if style == "ground":
			ground_speed = game.ball.velocity.length()
			assert(game.ball.vertical_velocity == 0.0)
			game.ball.tick_ball(0.10)
			assert(game.ball.flight_height == 0.0)
		else:
			assert(game.ball.velocity.length() < ground_speed)
			assert(game.ball.vertical_velocity > 200.0)
			game.ball.tick_ball(0.10)
			assert(game.ball.flight_height > 20.0)
	game.ball.attach_to(shooter)
	assert(game._cycle_xi_shot_style())
	game._cancel_shot_charge()
	assert(game.xi_shot_style == "auto")
	game.match_team_size = 5
	assert(not game._cycle_xi_shot_style())
	game.match_team_size = 11
	print("FOOTBALL_XI_SHOT_STYLES_OK ground=true chip=true actual_ball=true legacy=true")
	print("FOOTBALL_XI_GOAL_LINE_OK full_pitch=1 no_old_goal=1 woodwork=1 both_sides=1 legacy=unchanged")
	quit(0)
