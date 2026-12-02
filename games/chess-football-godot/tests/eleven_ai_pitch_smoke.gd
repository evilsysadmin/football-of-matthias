extends SceneTree

# Full-XI tactics must work OUTSIDE the original 5v5 rect. Verify actual
# match targets with 22 real players; no browser feature flag is enabled.
const Formation = preload("res://scripts/football_match_formation.gd")
const FIVE := ChessFootballMath.PITCH_RECT
const XI := Formation.ELEVEN_PITCH_RECT

func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	assert(packed != null)
	var game = packed.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.kickoff_active = false
	assert(game.match_pitch == XI)
	assert(game.debug_team_counts() == [11, 11])
	# Own lineup displays the exact active actor stats; the rival projection
	# contains names only. Inspecting either tab must not unpause the match.
	var own_rows: Array[Dictionary] = game._pause_lineup_rows(0)
	var rival_rows: Array[Dictionary] = game._pause_lineup_rows(1)
	assert(own_rows.size() == 11 and rival_rows.size() == 11)
	for i in range(11):
		var own: Footballer = game.teams[0][i]
		assert(own_rows[i]["name"] == own.scouting_player_name)
		assert(own_rows[i]["stats"]["VEL"] == own.scouting_pace)
		assert(own_rows[i]["stats"]["PAS"] == own.scouting_passing)
		assert(own_rows[i]["stats"].size() == 8)
		assert(own_rows[i]["stats"]["VIS"] == own.scouting_vision)
		assert(rival_rows[i] == {"name": game.teams[1][i].scouting_player_name})
	game._toggle_pause_menu()
	game._open_pause_lineups()
	assert(game.pause_menu_open and game.pause_lineup_panel.visible)
	game._show_pause_lineup(1)
	assert(game.pause_lineup_list.get_child_count() == 22)
	game._toggle_pause_menu()
	assert(game.pause_menu_open and not game.pause_lineup_panel.visible)
	game._toggle_pause_menu()
	assert(not game.pause_menu_open)
	# The six candidate motion-v4 WebPs are SHA-pinned but MUST remain
	# unavailable until the operator verifies the actual public R2 objects.
	for team_id in range(2):
		for family in ChessFootballMotionV4R2.FAMILIES:
			assert(ChessFootballMotionV4R2.sheet_meta(team_id, family).is_empty(),
				"Unpublished motion v4 must fail closed, preserving existing atlases")
	assert(ChessFootballMotionV4R2.sheet_meta(0, "invalid").is_empty())
	assert(ChessFootballMotionV4R2.frames_from_image(
		Image.create(128, 144, false, Image.FORMAT_RGBA8), "run"
	).is_empty())
	var centre := XI.get_center()
	var right_goal := ChessFootballMath.goal_center(0, XI)
	var left_goal := ChessFootballMath.goal_center(1, XI)
	assert(right_goal.x == XI.end.x and left_goal.x == XI.position.x)
	assert(game._assisted_shot_target(game.teams[0][10], 0.0).x == right_goal.x)
	assert(game._assisted_shot_target(game.teams[1][10], 0.0).x == left_goal.x)
	# The attacking winger does NOT dribble backwards when already past
	# the old 5v5 goal line. No rival nearby should force an evasion.
	for rival in game.teams[1]:
		rival.global_position = Vector2(centre.x - 500.0, XI.end.y - 140.0)
	var winger: Footballer = game.teams[0][8]
	winger.global_position = Vector2(FIVE.end.x + 180.0, XI.position.y + 210.0)
	var advance: Vector2 = game._ai_dribble_target(winger)
	assert(advance.x > winger.global_position.x + 50.0)
	assert(XI.has_point(advance))
	assert(advance.x > FIVE.end.x)
	# A true 4-3-3 retains distant wide lanes when midfield advances.
	var striker: Footballer = game.teams[0][10]
	striker.global_position = Vector2(XI.end.x - 410.0, centre.y)
	game.ball.attach_to(striker)
	var upper: Vector2 = game._ai_support_target(game.teams[0][8])
	var lower: Vector2 = game._ai_support_target(game.teams[0][9])
	var middle: Vector2 = game._ai_support_target(game.teams[0][6])
	assert(XI.has_point(upper) and XI.has_point(lower) and XI.has_point(middle))
	assert(lower.y - upper.y > 950.0)
	assert(middle.y > upper.y + 350.0 and middle.y < lower.y - 350.0)
	assert(upper.x > FIVE.end.x - 800.0)
	# Cover and interception can protect the ACTUAL far-end goal.
	var cover: Vector2 = game._ai_cover_target(game.teams[1][5], Vector2(XI.end.x - 420.0, centre.y))
	assert(XI.has_point(cover) and cover.x > FIVE.end.x + 100.0)
	# Normal XI gives the carrier one challenger and goal-side cover.
	# Hard/Expert still allow the second defender to contest nearby.
	var xi_cover_player: Footballer = game.teams[1][5]
	var original_cover_position: Vector2 = xi_cover_player.global_position
	xi_cover_player.global_position = striker.global_position + Vector2(155.0, 0.0)
	striker.velocity = Vector2.ZERO
	game._set_quick_difficulty("easy")
	var xi_easy_cover: Vector2 = game._ai_cover_target(xi_cover_player, striker.global_position)
	game._set_quick_difficulty("normal")
	var xi_normal_cover: Vector2 = game._ai_cover_target(xi_cover_player, striker.global_position)
	assert(XI.has_point(xi_normal_cover))
	assert(xi_normal_cover.is_equal_approx(xi_easy_cover))
	assert(not game._ai_cpu_second_press_active(xi_cover_player, striker.global_position))
	# Normal XI tackle attempts use discrete read beats of the existing
	# tactical clock instead of perfect per-physics-frame timing. Movement
	# and legal tackle contact remain available at their original speeds.
	var original_age: float = game.ball.possession_seconds
	var read_interval: float = game._ai_adaptive_decision_interval() * 0.80
	game.ball.possession_seconds = 0.40
	assert(not game._ai_xi_normal_tackle_read_due(striker, 1.0 / 60.0))
	game.ball.possession_seconds = read_interval * 2.0 + 0.004
	assert(game._ai_xi_normal_tackle_read_due(striker, 1.0 / 60.0))
	game.ball.possession_seconds = read_interval * 2.0 + 0.06
	assert(not game._ai_xi_normal_tackle_read_due(striker, 1.0 / 60.0))
	# Even when the new read is late, a real clean frontal challenge is
	# never made illegal or given a smaller hitbox.
	var defender_saved_pos: Vector2 = xi_cover_player.global_position
	var defender_saved_velocity: Vector2 = xi_cover_player.velocity
	xi_cover_player.global_position = striker.global_position + Vector2(31.0, -8.0)
	xi_cover_player.velocity = Vector2(-175.0, 0.0)
	assert(bool(game._tackle_hitbox(xi_cover_player, striker.global_position).get("clean", false)))
	assert(game._ai_xi_tackle_commit_ready(xi_cover_player, striker, false))
	xi_cover_player.global_position = defender_saved_pos
	xi_cover_player.velocity = defender_saved_velocity
	game._set_quick_difficulty("hard")
	assert(game._ai_xi_normal_tackle_read_due(striker, 1.0 / 60.0))
	game._set_quick_difficulty("expert")
	assert(game._ai_xi_normal_tackle_read_due(striker, 1.0 / 60.0))
	game._set_quick_difficulty("easy")
	assert(game._ai_xi_normal_tackle_read_due(striker, 1.0 / 60.0))
	game._set_quick_difficulty("normal")
	game.match_team_size = 5
	assert(game._ai_xi_normal_tackle_read_due(striker, 1.0 / 60.0))
	game.match_team_size = 11
	game.ball.possession_seconds = original_age
	# A real XI stationary E feint should briefly wrong-foot *Normal's*
	# primary defender toward the false first boot plant, then recover.
	# No speed boost, collision immunity, lucky tackle miss or AI freeze.
	striker.velocity = Vector2.ZERO
	striker.dribble_burst_seconds = 0.0
	striker.dribble_cooldown_seconds = 0.0
	striker.action_lock_seconds = 0.0
	assert(striker.start_dribble(Vector2(1.0, 0.75), "feint"))
	var false_first: Vector2 = game._ai_xi_normal_feint_read_offset(xi_cover_player, striker)
	assert(false_first.y < -30.0 and false_first.y >= -62.0)
	assert(game._ai_press_target(xi_cover_player, striker).is_equal_approx(
		striker.global_position + false_first
	))
	striker.dribble_burst_seconds = striker.dribble_duration_seconds * 0.76
	var fading_first: Vector2 = game._ai_xi_normal_feint_read_offset(xi_cover_player, striker)
	assert(fading_first.y < 0.0 and absf(fading_first.y) < absf(false_first.y))
	striker.dribble_burst_seconds = striker.dribble_duration_seconds * 0.45
	assert(game._ai_xi_normal_feint_read_offset(xi_cover_player, striker) == Vector2.ZERO)
	# Preserve existing defensive difficulty and legacy 5v5 behavior.
	striker.dribble_burst_seconds = striker.dribble_duration_seconds
	game._set_quick_difficulty("hard")
	assert(game._ai_xi_normal_feint_read_offset(xi_cover_player, striker) == Vector2.ZERO)
	game._set_quick_difficulty("expert")
	assert(game._ai_xi_normal_feint_read_offset(xi_cover_player, striker) == Vector2.ZERO)
	game._set_quick_difficulty("easy")
	assert(game._ai_xi_normal_feint_read_offset(xi_cover_player, striker) == Vector2.ZERO)
	game._set_quick_difficulty("normal")
	game.match_team_size = 5
	assert(game._ai_xi_normal_feint_read_offset(xi_cover_player, striker) == Vector2.ZERO)
	game.match_team_size = 11
	striker.dribble_mode = "cut"
	assert(game._ai_xi_normal_feint_read_offset(xi_cover_player, striker) == Vector2.ZERO)
	# Mirror direction: a fake left-right cue must not be hard-coded to one wing.
	striker.dribble_mode = "feint"
	striker.dribble_direction = Vector2(1.0, -0.75).normalized()
	var mirrored: Vector2 = game._ai_xi_normal_feint_read_offset(xi_cover_player, striker)
	assert(mirrored.y > 30.0 and is_equal_approx(mirrored.y, -false_first.y))
	striker.dribble_burst_seconds = 0.0
	striker.dribble_cooldown_seconds = 0.0
	striker.velocity = Vector2.ZERO
	game._set_quick_difficulty("hard")
	var xi_hard_cover: Vector2 = game._ai_cover_target(xi_cover_player, striker.global_position)
	assert(XI.has_point(xi_hard_cover))
	assert(xi_hard_cover.x > striker.global_position.x)
	assert(xi_normal_cover.x - xi_hard_cover.x > 70.0)
	game._set_quick_difficulty("expert")
	assert(game._ai_cpu_second_press_active(xi_cover_player, striker.global_position))
	game._set_quick_difficulty("hard")
	# The nearby XI second defender shades only toward a REAL goalward
	# diagonal, retaining its ordinary goal-side position and move_ai pace.
	striker.velocity = Vector2(210.0, 185.0)
	var read_upper: Vector2 = game._ai_cover_target(xi_cover_player, striker.global_position)
	assert(XI.has_point(read_upper))
	assert(read_upper.x > xi_hard_cover.x + 20.0)
	assert(read_upper.y > xi_hard_cover.y + 20.0)
	assert(read_upper.distance_to(xi_hard_cover) < 80.0)
	assert(read_upper.x > striker.global_position.x)
	var cover_start: Vector2 = xi_cover_player.global_position
	xi_cover_player.velocity = Vector2.ZERO
	xi_cover_player.move_ai(1.0 / 60.0, read_upper, 0.98)
	assert(xi_cover_player.global_position.distance_to(cover_start) < 15.0)
	assert(xi_cover_player.velocity.length() <= xi_cover_player.base_speed * 1.34 + 1.0)
	xi_cover_player.global_position = cover_start
	xi_cover_player.velocity = Vector2.ZERO
	striker.velocity = Vector2(210.0, -185.0)
	var read_lower: Vector2 = game._ai_cover_target(xi_cover_player, striker.global_position)
	assert(read_lower.y < xi_hard_cover.y - 20.0)
	assert(read_lower.x > striker.global_position.x)

	# Regression: before this change XI CPU predicted an E/F direction on
	# the *same physics frame* as input. Verify real Footballer actions, not
	# a synthetic direction switch: pressing and Hard second-man cover must
	# read only motion actually observed. Contact is never disabled.
	striker.velocity = Vector2(210.0, 185.0)
	assert(game._ai_press_target(xi_cover_player, striker).distance_to(
		striker.global_position
	) > 8.0, "Ordinary observed running still permits bounded pursuit lead")
	for action in ["cut", "burst", "feint"]:
		striker.dribble_burst_seconds = 0.0
		striker.dribble_cooldown_seconds = 0.0
		striker.action_lock_seconds = 0.0
		assert(striker.start_dribble(Vector2(1.0, 1.0), action))
		assert(game._ai_xi_observed_carrier_velocity(striker) == Vector2.ZERO)
		var early_target: Vector2 = game._ai_press_target(xi_cover_player, striker)
		if action == "cut":
			# During E the CPU still sees the OLD running lane, not the
			# newly chosen cut. This is a physical interception target,
			# not clairvoyance or a fake tackle lock.
			var old_running_target: Vector2 = (
				striker.dribble_origin_position + striker.dribble_entry_direction * 38.0
			)
			assert(early_target.distance_to(old_running_target) < 0.1,
				"First E plant must follow pre-cut momentum")
		else:
			assert(early_target.is_equal_approx(striker.global_position),
				"Early XI %s cannot give CPU a psychic pursuit forecast" % action)
		assert(game._ai_xi_diagonal_cover_lead(
			xi_cover_player, striker.global_position
		) == Vector2.ZERO, "Cover must not anticipate the first %s step" % action)
		# Wait on the existing authoritative action clock, never wall time.
		striker.dribble_burst_seconds = striker.dribble_duration_seconds * 0.40
		if action == "feint":
			assert(game._ai_xi_observed_carrier_velocity(striker) == Vector2.ZERO)
		else:
			assert(game._ai_xi_observed_carrier_velocity(striker) == striker.velocity)
			assert(game._ai_press_target(xi_cover_player, striker).distance_to(
				striker.global_position
			) > 8.0)
			assert(game._ai_xi_diagonal_cover_lead(
				xi_cover_player, striker.global_position
			).length() > 20.0)
	# No new immunity: the usual clean physical XI hitbox can still claim
	# the ball after the defender gets within real tackle reach.
	striker.dribble_burst_seconds = striker.dribble_duration_seconds * 0.85
	striker.dribble_mode = "cut"
	var contact_position: Vector2 = xi_cover_player.global_position
	var contact_velocity: Vector2 = xi_cover_player.velocity
	xi_cover_player.global_position = striker.global_position + Vector2(31.0, -8.0)
	xi_cover_player.velocity = Vector2(-175.0, 0.0)
	# A legitimate Hard tackle still exists once the first touch is read.
	# Before that, the CPU must not burn its cooldown on frame 2.
	game.ball.possession_seconds = 0.0
	assert(not game._ai_xi_tackle_commit_ready(xi_cover_player, striker, false))
	game.ball.possession_seconds = game.AI_XI_HARD_FIRST_TOUCH_READ + 0.01
	# BOTH independent reads must have elapsed: fresh ball possession and
	# the first planted E, even when the ball was already under control.
	assert(not game._ai_xi_tackle_commit_ready(xi_cover_player, striker, false))
	striker.dribble_burst_seconds = (
		striker.dribble_duration_seconds - game._ai_xi_cut_read_seconds() - 0.01
	)
	assert(game._ai_xi_tackle_commit_ready(xi_cover_player, striker, false))
	xi_cover_player.global_position = contact_position
	xi_cover_player.velocity = contact_velocity
	# Easy and legacy 5v5 retain the previous instantaneous pursuit read.
	game._set_quick_difficulty("easy")
	assert(game._ai_xi_observed_carrier_velocity(striker) == striker.velocity)
	game._set_quick_difficulty("hard")
	game.match_team_size = 5
	assert(game._ai_xi_observed_carrier_velocity(striker) == striker.velocity)
	game.match_team_size = 11
	# The reading delay never follows a player after possession is lost.
	game.ball.release(Vector2.ZERO, 0.0)
	assert(game._ai_xi_observed_carrier_velocity(striker) == striker.velocity)
	game.ball.attach_to(striker)
	striker.dribble_burst_seconds = 0.0
	striker.dribble_cooldown_seconds = 0.0
	print("FOOTBALL_XI_DRIBBLE_DEFENDER_READ_OK actions=3 read_delay=1 contact=1")
	# Neither straight runs nor backwards retreats trigger a fake diagonal.
	striker.velocity = Vector2(210.0, 0.0)
	assert(game._ai_xi_diagonal_cover_lead(xi_cover_player, striker.global_position) == Vector2.ZERO)
	striker.velocity = Vector2(-210.0, 185.0)
	assert(game._ai_xi_diagonal_cover_lead(xi_cover_player, striker.global_position) == Vector2.ZERO)
	striker.velocity = Vector2(210.0, 185.0)
	xi_cover_player.global_position = striker.global_position + Vector2(290.0, 0.0)
	assert(game._ai_xi_diagonal_cover_lead(xi_cover_player, striker.global_position) == Vector2.ZERO)
	xi_cover_player.global_position = cover_start
	game._set_quick_difficulty("easy")
	assert(game._ai_xi_diagonal_cover_lead(xi_cover_player, striker.global_position) == Vector2.ZERO)
	game._set_quick_difficulty("normal")
	game.match_team_size = 5
	assert(game._ai_xi_diagonal_cover_lead(xi_cover_player, striker.global_position) == Vector2.ZERO)
	game.match_team_size = 11
	game.ball.release(Vector2.ZERO, 0.0)
	assert(game._ai_xi_diagonal_cover_lead(xi_cover_player, striker.global_position) == Vector2.ZERO)
	game.ball.attach_to(striker)
	striker.velocity = Vector2.ZERO
	xi_cover_player.global_position = original_cover_position
	var right_keeper: Footballer = game.teams[1][0]
	var left_keeper: Footballer = game.teams[0][0]
	var guard_right: Vector2 = game._keeper_defensive_target(right_keeper)
	var guard_left: Vector2 = game._keeper_defensive_target(left_keeper)
	assert(guard_right.x > FIVE.end.x + 400.0 and guard_right.x < XI.end.x)
	assert(guard_left.x < FIVE.position.x - 400.0 and guard_left.x > XI.position.x)
	# A rolling loose ball in the new extra turf must be chased there,
	# not clamped back to the smaller 5-a-side field.
	game.ball.release(Vector2.LEFT, 310.0)
	game.ball.global_position = Vector2(XI.position.x + 150.0, XI.position.y + 215.0)
	game.ball.flight_height = 0.0
	game.ball.vertical_velocity = 0.0
	var pursuit: Vector2 = game._ai_loose_ball_pursuit_point()
	assert(XI.has_point(pursuit))
	assert(pursuit.x < FIVE.position.x and pursuit.y < FIVE.position.y)
	# Real 11v11 link-up: a reachable unmarked teammate, not the most
	# distant attacker, receives a ball using normal friction and first touch.
	var passer: Footballer = game.teams[1][10]
	var receiver: Footballer = game.teams[1][8]
	# Real XI CPU pass errors are imperfect but bounded. A defender in
	# the passer's face makes a slightly misplaced ball more likely;
	# the same player's calm passing remains much more reliable.
	var pass_error_chances: Array[float] = []
	var pass_error_extents: Array[float] = []
	for difficulty in ["easy", "normal", "hard", "expert"]:
		game._set_quick_difficulty(difficulty)
		var chance: float = float(game.quick_difficulty_profile["pass_error"])
		var extent: float = float(game.quick_difficulty_profile["pass_error_degrees"])
		assert(chance > 0.0 and chance < 1.0)
		assert(extent > 0.0 and extent <= 13.0)
		pass_error_chances.append(chance)
		pass_error_extents.append(extent)
		var rushed_miss: float = game._ai_xi_pass_aim_error_degrees(
			passer, 90.0, 0.0, 1.0
		)
		var rushed_other_side: float = game._ai_xi_pass_aim_error_degrees(
			passer, 90.0, 0.0, -1.0
		)
		var calm_miss: float = game._ai_xi_pass_aim_error_degrees(
			passer, INF, 0.0, 1.0
		)
		assert(is_equal_approx(rushed_miss, extent))
		assert(is_equal_approx(rushed_other_side, -extent))
		assert(calm_miss > 0.0 and calm_miss < rushed_miss * 0.25)
		assert(game._ai_xi_pass_aim_error_degrees(passer, 90.0, 0.99, 1.0) == 0.0)
		# Expert has rare mistakes, never perfect tactical ball placement.
		assert(rushed_miss > 0.0 and chance > 0.0)
	for index in range(3):
		assert(pass_error_chances[index] > pass_error_chances[index + 1])
		assert(pass_error_extents[index] > pass_error_extents[index + 1])
	game._set_quick_difficulty("normal")
	assert(game._ai_xi_pass_aim_error_degrees(passer, 90.0, 0.30, 1.0) == 0.0)
	assert(game._ai_xi_pass_aim_error_degrees(passer, 90.0, 0.0, 1.0) > 8.0)
	# Same XI geometry for both goals, but only the CPU makes this
	# decision mistake. Human-side assistance and legacy 5v5 stay intact.
	var human_test_passer: Footballer = game.teams[0][10]
	assert(game._ai_xi_pass_aim_error_degrees(human_test_passer, 50.0, 0.0, 1.0) == 0.0)
	game.match_team_size = 5
	assert(game._ai_xi_pass_aim_error_degrees(passer, 50.0, 0.0, 1.0) == 0.0)
	game.match_team_size = 11
	# Distinguish directional errors from kick power: an otherwise correct
	# pass can arrive short or long. Pressure makes both more likely, and
	# difficulty changes the chance and size without ever making Expert perfect.
	var power_chances: Array[float] = []
	var power_extents: Array[float] = []
	for difficulty in ["easy", "normal", "hard", "expert"]:
		game._set_quick_difficulty(difficulty)
		var chance: float = float(game.quick_difficulty_profile["pass_power_error"])
		var extent: float = float(game.quick_difficulty_profile["pass_power_error_ratio"])
		assert(chance > 0.0 and chance < 1.0)
		assert(extent > 0.0 and extent <= 0.24)
		power_chances.append(chance)
		power_extents.append(extent)
		var rushed_short: float = game._ai_xi_pass_power_error_ratio(
			passer, 90.0, 0.0, -1.0
		)
		var rushed_long: float = game._ai_xi_pass_power_error_ratio(
			passer, 90.0, 0.0, 1.0
		)
		var calm_long: float = game._ai_xi_pass_power_error_ratio(
			passer, INF, 0.0, 1.0
		)
		assert(is_equal_approx(rushed_short, -extent))
		assert(is_equal_approx(rushed_long, extent))
		assert(calm_long > 0.0 and calm_long < rushed_long * 0.25)
		assert(game._ai_xi_pass_power_error_ratio(passer, 90.0, 0.99, 1.0) == 0.0)
	for index in range(3):
		assert(power_chances[index] > power_chances[index + 1])
		assert(power_extents[index] > power_extents[index + 1])
	game._set_quick_difficulty("normal")
	assert(game._ai_xi_pass_power_error_ratio(passer, 90.0, 0.25, 1.0) == 0.0)
	assert(game._ai_xi_pass_power_error_ratio(passer, 90.0, 0.0, -1.0) < -0.15)
	assert(game._ai_xi_pass_power_error_ratio(passer, 90.0, 0.0, 1.0) > 0.15)
	assert(game._ai_xi_pass_power_error_ratio(human_test_passer, 50.0, 0.0, 1.0) == 0.0)
	game.match_team_size = 5
	assert(game._ai_xi_pass_power_error_ratio(passer, 50.0, 0.0, 1.0) == 0.0)
	game.match_team_size = 11
	# Both kick directions preserve genuine power: a missed launch stays
	# too weak/strong. The ball itself does not correct an inaccurate pass.
	var short_power: float = 750.0 * (
		1.0 + game._ai_xi_pass_power_error_ratio(passer, 90.0, 0.0, -1.0)
	)
	var long_power: float = 750.0 * (
		1.0 + game._ai_xi_pass_power_error_ratio(passer, 90.0, 0.0, 1.0)
	)
	assert(short_power < 750.0 and long_power > 750.0)
	game.ball.attach_to(passer)
	game.ball.release(Vector2.LEFT, short_power)
	assert(is_equal_approx(game.ball.velocity.length(), short_power))
	game.ball.attach_to(passer)
	game.ball.release(Vector2.RIGHT, long_power)
	assert(is_equal_approx(game.ball.velocity.length(), long_power))
	assert(game.ball.velocity.x > 0.0)
	print("FOOTBALL_XI_PASS_HUMAN_ERROR_OK levels=4 angle_and_power=1")
	passer.global_position = Vector2(XI.end.x - 850.0, centre.y)
	receiver.global_position = passer.global_position + Vector2(-330.0, 90.0)
	for teammate in game.teams[1]:
		if teammate != passer and teammate != receiver and teammate.role != "keeper":
			teammate.global_position = Vector2(XI.end.x - 90.0, XI.end.y - 90.0)
	for rival in game.teams[0]:
		rival.global_position = Vector2(XI.end.x - 120.0, XI.end.y - 130.0)
	game.ball.attach_to(passer)
	assert(game._ai_xi_support_rank(receiver) == 0)
	assert(game._ai_support_target(receiver).distance_to(passer.global_position) < 300.0)
	assert(game._ai_xi_support_rank(game.teams[1][5]) == -1)
	assert(game._best_ai_pass_target(passer) == receiver)
	# Humans do not always pick the absolute highest-scored pass. Give
	# this CPU carrier TWO comparable, physically safe forward options;
	# no keeper, sent-off player, blocked corridor or long pass can qualify.
	var second_outlet: Footballer = game.teams[1][9]
	var second_outlet_home: Vector2 = second_outlet.global_position
	var second_outlet_velocity: Vector2 = second_outlet.velocity
	second_outlet.global_position = passer.global_position + Vector2(-315.0, -94.0)
	second_outlet.velocity = Vector2.ZERO
	receiver.velocity = Vector2.ZERO
	assert(game._ai_xi_pass_lane_clear(passer, second_outlet))
	assert(game._ai_xi_pass_lane_clear(passer, receiver))
	assert(game._best_ai_pass_target(passer) == receiver)
	var option_odds: Array[float] = []
	for difficulty in ["easy", "normal", "hard", "expert"]:
		game._set_quick_difficulty(difficulty)
		var option_chance: float = float(
			game.quick_difficulty_profile["pass_second_choice"]
		)
		assert(option_chance > 0.0 and option_chance < 1.0)
		option_odds.append(option_chance)
		assert(game._best_ai_pass_target(passer, 0.0) == second_outlet)
		assert(game._best_ai_pass_target(passer, 0.99) == receiver)
	for index in range(3):
		assert(option_odds[index] > option_odds[index + 1])
	game._set_quick_difficulty("normal")
	assert(game._best_ai_pass_target(passer, 0.20) == second_outlet)
	game._set_quick_difficulty("hard")
	assert(game._best_ai_pass_target(passer, 0.20) == receiver)
	# Similar-quality alternatives only. No speculative poor forward
	# choices, hopeless backwards balls or fake human/5v5 randomness.
	assert(not game._ai_xi_prefers_second_pass(passer, 180.0, 330.0, 315.0, 0.0))
	assert(not game._ai_xi_prefers_second_pass(passer, 30.0, 330.0, 80.0, 0.0))
	assert(not game._ai_xi_prefers_second_pass(passer, 30.0, 40.0, 15.0, 0.0))
	assert(not game._ai_xi_prefers_second_pass(passer, 30.0, 330.0, 315.0, -1.0))
	game.match_team_size = 5
	assert(not game._ai_xi_prefers_second_pass(passer, 30.0, 330.0, 315.0, 0.0))
	game.match_team_size = 11
	assert(not game._ai_xi_prefers_second_pass(game.teams[0][10], 30.0, 330.0, 315.0, 0.0))
	# A defender physically marking the alternative immediately removes it.
	var alternative_marker: Footballer = game.teams[0][4]
	var marker_original: Vector2 = alternative_marker.global_position
	alternative_marker.global_position = second_outlet.global_position
	assert(not game._ai_xi_pass_lane_clear(passer, second_outlet))
	assert(game._best_ai_pass_target(passer, 0.0) == receiver)
	alternative_marker.global_position = marker_original
	second_outlet.sent_off = true
	assert(game._best_ai_pass_target(passer, 0.0) == receiver)
	second_outlet.sent_off = false
	receiver.xi_collision_down_seconds = 0.5
	assert(game._best_ai_pass_target(passer) == second_outlet)
	receiver.xi_collision_down_seconds = 0.0
	second_outlet.xi_collision_down_seconds = 0.5
	assert(game._best_ai_pass_target(passer, 0.0) == receiver)
	second_outlet.xi_collision_down_seconds = 0.0
	second_outlet.global_position = second_outlet_home
	second_outlet.velocity = second_outlet_velocity
	game._set_quick_difficulty("normal")
	assert(game._best_ai_pass_target(passer) == receiver)
	print("FOOTBALL_XI_PASS_SECOND_CHOICE_OK levels=4 safe_only=1")
	# A clear 330-unit outlet must NOT cause an instantaneous 0.00s pass.
	# This used to happen as soon as the carrier touched the ball.
	assert(game.ball.possession_seconds == 0.0)
	assert(game._ai_xi_pass_setup_seconds(passer, INF, 330.0) >= 1.10)
	for distance: float in [110.0, 220.0, 330.0, 445.0]:
		assert(game._ai_xi_pass_power(distance, 1) < game._ai_xi_pass_power(distance, 0))
	assert(is_equal_approx(game._ai_xi_pass_power(110.0), 374.0))
	assert(is_equal_approx(game._ai_xi_pass_power(330.0), 682.0))
	assert(is_equal_approx(game._ai_xi_pass_power(445.0), 843.0))
	assert(is_equal_approx(game._ai_xi_pass_power(110.0, 0), 443.0))
	assert(game._ai_xi_pass_power(100.0) < game.PASS_MIN_POWER)
	for difficulty in ["easy", "normal", "hard", "expert"]:
		game._set_quick_difficulty(difficulty)
		assert(is_equal_approx(game._ai_xi_pass_setup_seconds(passer, 60.0, 200.0), 0.42))
		assert(is_equal_approx(game._ai_xi_pass_setup_seconds(passer, 135.0, 200.0), 0.65))
		assert(game._ai_xi_pass_setup_seconds(passer, INF, 330.0) >= 1.10)
		assert(game._ai_xi_pass_setup_seconds(passer, INF, 90.0) >= 1.35)
		assert(is_equal_approx(game._ai_xi_pass_setup_seconds(game.teams[0][10], 60.0, 200.0), 0.10))
	game._set_quick_difficulty("normal")
	game._ai_attack(passer)
	assert(game.ball.carrier == passer)
	game.ball.tick_ball(0.65)
	game._ai_attack(passer)
	assert(game.ball.carrier == passer)
	game.ball.tick_ball(0.35)
	game._ai_attack(passer)
	assert(game.ball.carrier == passer)
	game.ball.tick_ball(0.25)
	game._ai_attack(passer)
	assert(game.ball.carrier == null)
	assert(game.ball.possession_seconds == 0.0)
	assert(game.ball.velocity.length() > 540.0)
	assert(game.ai_intended_pass_receiver == receiver)
	game._update_ai(1.0 / 60.0)
	assert(receiver.last_sprinting)
	var completed_link_up := false
	for frame in range(150):
		game.ball.tick_ball(1.0 / 60.0)
		game._try_claim_loose_ball()
		if game.ball.carrier == receiver:
			completed_link_up = true
			break
	assert(completed_link_up)

	# The primary XI CPU triangle makes an open lane BEFORE a pass.
	# One marked outlet sidesteps; both alternatives covered stay unchanged.
	game.ball.attach_to(passer)
	receiver.global_position = passer.global_position + Vector2(-330.0, 90.0)
	receiver.velocity = Vector2.ZERO
	assert(game._ai_xi_support_rank(receiver) == 0)
	# Static marker fixtures must have no leftover movement from the
	# preceding live pass. Forecast tests below set velocity explicitly.
	for defender: Footballer in game.teams[0]:
		defender.velocity = Vector2.ZERO
	var triangle_base: Vector2 = game._ai_support_target(receiver)
	var lane_blocker: Footballer = game.teams[0][4]
	var upper_blocker: Footballer = game.teams[0][3]
	var lower_blocker: Footballer = game.teams[0][2]
	# A still-open receiving space will become marked by observed motion.
	# The same stationary marker moving away must not provoke a detour.
	lane_blocker.global_position = triangle_base + Vector2(0.0, 185.0)
	lane_blocker.velocity = Vector2.DOWN * 300.0
	assert(game._ai_support_target(receiver) == triangle_base)
	lane_blocker.velocity = Vector2.UP * 300.0
	assert(game._ai_xi_support_clearance(triangle_base) < game.AI_XI_SUPPORT_MARKED_RADIUS)
	assert(game._ai_support_target(receiver) != triangle_base)
	assert(game._ai_xi_project_defender(lane_blocker).distance_to(lane_blocker.global_position) <=
		game.AI_XI_HUMAN_LANE_READ_MAX_DISTANCE + 0.01)
	lane_blocker.xi_collision_down_seconds = 0.5
	assert(game._ai_support_target(receiver) == triangle_base)
	lane_blocker.xi_collision_down_seconds = 0.0
	lane_blocker.velocity = Vector2.ZERO
	assert(game._ai_support_target(receiver) == triangle_base)
	print("FOOTBALL_XI_SHARED_SUPPORT_FORECAST_OK incoming=true outgoing=true bounded=true fallen_excluded=true")
	lane_blocker.global_position = triangle_base
	var open_lane: Vector2 = game._ai_support_target(receiver)
	assert(open_lane != triangle_base)
	assert(XI.has_point(open_lane))
	assert(open_lane.x < triangle_base.x - 50.0)
	assert(absf(open_lane.y - triangle_base.y) >= 130.0)
	assert(open_lane.distance_to(lane_blocker.global_position) >=
		game.AI_XI_SUPPORT_SAFE_RADIUS)
	assert(open_lane.distance_to(passer.global_position) <= game.AI_XI_PASS_MAX_DISTANCE)
	var support_key: int = int(receiver.get_instance_id())
	assert(game.ai_xi_support_lane_memory.has(support_key))
	var original_side: float = signf(open_lane.y - triangle_base.y)
	# A marker shifting 12 units must not flip the runner's chosen side.
	lane_blocker.global_position = triangle_base + Vector2(0.0, original_side * 12.0)
	assert(game._ai_support_target(receiver) == open_lane)
	# Truly blocking that run must make the runner switch to the safe side.
	lane_blocker.global_position = open_lane
	var alternate_lane: Vector2 = game._ai_support_target(receiver)
	assert(alternate_lane != triangle_base and alternate_lane != open_lane)
	assert(signf(alternate_lane.y - triangle_base.y) == -original_side)
	# A renewed open triangle releases memory; do not drag the side choice
	# into a new opportunity when the original pass has become safe again.
	lane_blocker.global_position = Vector2(XI.end.x - 120.0, XI.end.y - 130.0)
	assert(game._ai_support_target(receiver) == triangle_base)
	assert(not game.ai_xi_support_lane_memory.has(support_key))
	lane_blocker.global_position = triangle_base
	assert(game._ai_support_target(receiver) != triangle_base)
	upper_blocker.global_position = triangle_base + Vector2(-55.0, -135.0)
	lower_blocker.global_position = triangle_base + Vector2(-55.0, 135.0)
	assert(game._ai_support_target(receiver) == triangle_base)
	upper_blocker.global_position = Vector2(XI.end.x - 120.0, XI.end.y - 130.0)
	lower_blocker.global_position = upper_blocker.global_position
	var receiver_start: Vector2 = receiver.global_position
	var run_target: Vector2 = game._ai_support_target(receiver)
	game._update_ai(1.0 / 60.0)
	assert(receiver.ai_target.distance_to(run_target) < 1.0)
	assert(receiver.global_position.distance_to(receiver_start) < 15.0)
	assert(receiver.velocity.length() <= receiver.base_speed * 1.34 + 1.0)
	assert(game.ai_xi_support_lane_memory.has(support_key))
	# Lost CPU possession ends the old plan, even if the same player later
	# becomes the primary outlet again.
	game.ball.attach_to(game.teams[0][10])
	game._update_ai(0.0)
	assert(game.ai_xi_support_lane_memory.is_empty())
	game.ball.attach_to(passer)
	game.match_team_size = 5
	assert(game._ai_xi_open_lane_support_target(receiver, triangle_base) == triangle_base)
	game.match_team_size = 11
	# An edge-of-pitch option is rejected rather than clipped into a fake run.
	var edge_target := Vector2(XI.position.x + 30.0, centre.y)
	lane_blocker.global_position = edge_target
	assert(game._ai_xi_open_lane_support_target(receiver, edge_target) == edge_target)
	lane_blocker.global_position = Vector2(XI.end.x - 120.0, XI.end.y - 130.0)
	game.ball.attach_to(passer)

	# Nearby CPU teammates must not swap primary and recycling roles every
	# tick as their positions fluctuate by a few units. A genuinely better
	# third runner can still take over; sent-off players never hold a slot.
	var role_primary: Footballer = receiver
	var role_secondary: Footballer = game.teams[1][5]
	var role_challenger: Footballer = game.teams[1][6]
	var role_anchor: Vector2 = passer.global_position
	role_primary.global_position = role_anchor + Vector2(-210.0, 0.0)
	role_secondary.global_position = role_anchor + Vector2(-260.0, 0.0)
	role_challenger.global_position = role_anchor + Vector2(-275.0, 0.0)
	game.ai_xi_support_rank_owner = null
	game.ai_xi_support_rank_slots = [null, null]
	assert(game._ai_xi_support_rank(role_primary) == 0)
	assert(game._ai_xi_support_rank(role_secondary) == 1)
	# Opposite formation homes used to put BOTH CPU outlets on the
	# same flank. Check both signs while preserving actual assignments.
	var saved_primary_home: Vector2 = role_primary.home_position
	var saved_secondary_home: Vector2 = role_secondary.home_position
	for flank: float in [-1.0, 1.0]:
		role_primary.home_position.y = role_anchor.y + flank * 350.0
		role_secondary.home_position.y = role_anchor.y - flank * 350.0
		var lead_triangle: Vector2 = game._ai_support_target(role_primary)
		var recycle_triangle: Vector2 = game._ai_support_target(role_secondary)
		assert(signf(lead_triangle.y - role_anchor.y) == flank)
		assert(signf(recycle_triangle.y - role_anchor.y) == -flank)
		assert(lead_triangle.x < role_anchor.x and recycle_triangle.x > role_anchor.x)
		assert(game._ai_xi_triangle_side(role_primary.home_position.y, role_anchor.y, 0) == flank)
		assert(game._ai_xi_triangle_side(role_primary.home_position.y, role_anchor.y, 1) == -flank)
	role_primary.home_position = saved_primary_home
	role_secondary.home_position = saved_secondary_home
	print("FOOTBALL_XI_SHARED_TRIANGLE_FLANK_OK opposite=true both_directions=true")
	role_challenger.global_position = role_anchor + Vector2(-240.0, 0.0)
	assert(game._ai_xi_support_rank(role_primary) == 0)
	assert(game._ai_xi_support_rank(role_secondary) == 1)
	assert(game._ai_xi_support_rank(role_challenger) == -1)
	# A 86-unit improvement over the second runner eventually earns slot 1,
	# without stealing the leading slot from its established teammate.
	role_challenger.global_position = role_anchor + Vector2(-174.0, 0.0)
	assert(game._ai_xi_support_rank(role_primary) == 0)
	assert(game._ai_xi_support_rank(role_challenger) == 1)
	# Only a clearly superior runner replaces the primary support.
	role_challenger.global_position = role_anchor + Vector2(-90.0, 0.0)
	assert(game._ai_xi_support_rank(role_challenger) == 0)
	role_challenger.sent_off = true
	assert(game._ai_xi_support_rank(role_challenger) == -1)
	assert(game._ai_xi_support_rank(role_primary) == 0)
	role_challenger.sent_off = false
	role_primary.xi_collision_down_seconds = 0.5
	assert(game._ai_xi_support_rank(role_primary) == -1)
	assert(not (role_primary in game.ai_xi_support_rank_slots))
	role_primary.xi_collision_down_seconds = 0.0
	# Releasing the ball or giving it to a rival resets both assignments.
	game.ball.release(Vector2.LEFT, 300.0)
	game.ai_intended_pass_receiver = role_primary
	game.ai_intended_pass_until = game.match_seconds + 1.0
	assert(game._ai_live_pass_receiver() == role_primary)
	role_primary.xi_collision_down_seconds = 0.5
	assert(game._ai_live_pass_receiver() == null)
	assert(game.ai_intended_pass_receiver == null)
	role_primary.xi_collision_down_seconds = 0.0
	assert(game._ai_live_pass_receiver() == null)
	print("FOOTBALL_XI_AI_AVAILABLE_RECEIVER_OK choice=true support=true live_cancel=true")
	game._update_ai(0.0)
	assert(game.ai_xi_support_rank_owner == null)
	assert(game.ai_xi_support_rank_slots == [null, null])
	game.ball.attach_to(passer)
	game.match_team_size = 5
	assert(game._ai_xi_support_rank(role_primary) == -1)
	assert(game.ai_xi_support_rank_slots == [null, null])
	game.match_team_size = 11
	role_primary.global_position = role_anchor + Vector2(-330.0, 90.0)
	role_secondary.global_position = Vector2(XI.end.x - 90.0, XI.end.y - 90.0)
	role_challenger.global_position = role_secondary.global_position
	game.ai_xi_support_rank_owner = null
	game.ai_xi_support_rank_slots = [null, null]
	game.ai_xi_support_lane_memory.clear()
	game.ball.attach_to(passer)

	# Moving CPU teammates receive a short, physically aimed through-ball.
	# The destination changes at the kick, not continuously in flight.
	game.ball.attach_to(passer)
	receiver.global_position = passer.global_position + Vector2(-330.0, 90.0)
	receiver.velocity = Vector2(-220.0, 85.0)
	var stationary_aim: Vector2 = receiver.global_position
	var running_aim: Vector2 = game._ai_xi_pass_aim_point(passer, receiver)
	assert(running_aim.x < stationary_aim.x - 30.0)
	assert(running_aim.y > stationary_aim.y + 10.0)
	assert(running_aim.distance_to(stationary_aim) <=
		game.AI_XI_PASS_RUN_LEAD_MAX_DISTANCE + 0.01)
	assert(game._best_ai_pass_target(passer) == receiver)
	game.ball.tick_ball(1.25)
	game._ai_attack(passer)
	assert(game.ball.carrier == null)
	assert(game.ai_intended_pass_receiver == receiver)
	var expected_direction: Vector2 = (
		running_aim - passer.global_position
	).normalized()
	assert(game.ball.velocity.normalized().dot(expected_direction) > 0.999)
	var launch_direction: Vector2 = game.ball.velocity.normalized()
	receiver.global_position += Vector2(0.0, 135.0)
	game.ball.tick_ball(1.0 / 60.0)
	assert(game.ball.velocity.normalized().dot(launch_direction) > 0.999)
	# Standing and barely moving runners keep the traditional direct pass.
	receiver.global_position = stationary_aim
	receiver.velocity = Vector2(-35.0, 0.0)
	assert(game._ai_xi_pass_aim_point(passer, receiver) == stationary_aim)
	receiver.velocity = Vector2.ZERO
	assert(game._ai_xi_pass_aim_point(passer, receiver) == stationary_aim)
	# Leads cannot aim outside the playable pitch.
	receiver.global_position = Vector2(XI.position.x + 80.0, XI.position.y + 4.0)
	receiver.velocity = Vector2(0.0, -310.0)
	assert(XI.has_point(game._ai_xi_pass_aim_point(passer, receiver)))
	receiver.global_position = stationary_aim
	receiver.velocity = Vector2.ZERO
	game.ball.attach_to(passer)

	# CPU XI decision: carry briefly while a clear primary runner closes
	# on his support lane, then pass by the usual physical ground-ball path.
	game.ball.attach_to(passer)
	receiver.global_position = passer.global_position + Vector2(-330.0, 90.0)
	receiver.velocity = Vector2(220.0, -160.0)
	var support_destination: Vector2 = game._ai_support_target(receiver)
	assert(receiver.global_position.distance_to(support_destination) >
		game.AI_XI_SUPPORT_RUN_WAIT_DISTANCE)
	assert(game._ai_xi_should_wait_for_support(passer, receiver, INF))
	assert(not game._ai_xi_should_wait_for_support(passer, receiver, 155.0))
	game.ball.tick_ball(0.50)
	assert(game._best_ai_pass_target(passer) == receiver)
	game._ai_attack(passer)
	assert(game.ball.carrier == passer)
	game.ball.tick_ball(0.40)
	assert(not game._ai_xi_should_wait_for_support(passer, receiver, INF))
	game._ai_attack(passer)
	assert(game.ball.carrier == passer)
	game.ball.tick_ball(0.35)
	game._ai_attack(passer)
	assert(game.ball.carrier == null)
	assert(game.ai_intended_pass_receiver == receiver)
	# Under moderate pressure, carrying beats an unproductive backward
	# recycle. A truly close defender still triggers the safety pass.
	game.ball.attach_to(passer)
	receiver.velocity = Vector2.ZERO
	receiver.global_position = passer.global_position + Vector2(55.0, 220.0)
	var mild_marker: Footballer = game.teams[0][4]
	mild_marker.global_position = passer.global_position + Vector2(0.0, -205.0)
	game.ball.tick_ball(0.75)
	assert(game._best_ai_pass_target(passer) == receiver)
	game._ai_attack(passer)
	assert(game.ball.carrier == passer)
	mild_marker.global_position = passer.global_position + Vector2(0.0, -145.0)
	game._ai_attack(passer)
	assert(game.ball.carrier == null)
	assert(game.ai_intended_pass_receiver == receiver)
	mild_marker.global_position = Vector2(XI.end.x - 120.0, XI.end.y - 130.0)
	receiver.global_position = stationary_aim
	receiver.velocity = Vector2.ZERO
	game.ball.attach_to(passer)

	# A defender stationed on the passing lane forces a different choice;
	# when no other safe teammate exists, the CPU keeps the ball.
	game.ball.attach_to(passer)
	var blocker: Footballer = game.teams[0][4]
	blocker.global_position = passer.global_position.lerp(receiver.global_position, 0.5)
	assert(game._best_ai_pass_target(passer) == null)
	game._ai_attack(passer)
	assert(game.ball.carrier == passer)

	# When the CPU has NO safe passing outlet, a frontal blocker should
	# make the carrier run into a REAL diagonal gap, not circle backward.
	assert(game.ai_xi_no_safe_pass_owner == passer)
	blocker.global_position = passer.global_position + Vector2(-140.0, 0.0)
	var escape_target: Vector2 = game._ai_dribble_target(passer)
	assert(XI.has_point(escape_target))
	assert(escape_target.x < passer.global_position.x - 140.0)
	assert(absf(escape_target.y - passer.global_position.y) >= 160.0)
	var escape_side: float = signf(escape_target.y - passer.global_position.y)
	assert(game.ai_xi_no_pass_escape_side == escape_side)
	# A small shift of the marker is NOT a reason to change direction.
	blocker.global_position += Vector2(0.0, 9.0)
	var stable_escape: Vector2 = game._ai_dribble_target(passer)
	assert(signf(stable_escape.y - passer.global_position.y) == escape_side)
	# Movement respects normal physical acceleration, never teleporting.
	var escape_start: Vector2 = passer.global_position
	passer.move_ai(1.0 / 60.0, stable_escape, 0.83)
	assert(passer.global_position.distance_to(escape_start) < 15.0)
	assert(passer.velocity.length() <= passer.base_speed * 1.34 + 1.0)
	passer.global_position = escape_start
	passer.velocity = Vector2.ZERO
	# When the corridor clears, prefer ordinary forward play.
	blocker.global_position = Vector2(XI.end.x - 120.0, XI.end.y - 130.0)
	var restored_forward: Vector2 = game._ai_dribble_target(passer)
	assert(absf(restored_forward.y - passer.global_position.y) < 40.0)
	assert(game.ai_xi_no_pass_escape_side == 0.0)
	# A real outlet becomes available again: cease the no-pass plan.
	receiver.global_position = passer.global_position + Vector2(-330.0, 90.0)
	receiver.velocity = Vector2.ZERO
	assert(game._best_ai_pass_target(passer) == receiver)
	game._ai_attack(passer)
	assert(game.ai_xi_no_safe_pass_owner == null)
	# Lost possession clears any stale plan without affecting human or 5v5.
	game.ai_xi_no_safe_pass_owner = passer
	game.ai_xi_no_pass_escape_side = -1.0
	game.ball.attach_to(game.teams[0][10])
	game._update_ai(0.0)
	assert(game.ai_xi_no_safe_pass_owner == null)
	assert(game.ai_xi_no_pass_escape_side == 0.0)
	game.ball.attach_to(passer)
	receiver.global_position = stationary_aim

	# A moving marker can close an otherwise open ground-pass corridor.
	# The current position alone must NOT wrongly reject the outlet.
	var pass_axis: Vector2 = (receiver.global_position - passer.global_position).normalized()
	var lane_normal := Vector2(-pass_axis.y, pass_axis.x)
	blocker.global_position = passer.global_position.lerp(receiver.global_position, 0.5) + lane_normal * 110.0
	blocker.velocity = Vector2.ZERO
	assert(game._ai_xi_pass_lane_clear(passer, receiver))
	blocker.velocity = -lane_normal * 320.0
	assert(not game._ai_xi_pass_lane_clear(passer, receiver))
	assert(game._best_ai_pass_target(passer) == null)
	blocker.velocity = lane_normal * 320.0
	assert(game._ai_xi_pass_lane_clear(passer, receiver))
	# A dismissed defender's old momentum cannot block the lane.
	blocker.global_position = passer.global_position.lerp(receiver.global_position, 0.5)
	blocker.sent_off = true
	assert(game._ai_xi_pass_lane_clear(passer, receiver))
	blocker.sent_off = false
	blocker.velocity = Vector2.ZERO

	# Under pressure, a safe sideways/backward outlet is worth using.
	# Without pressure, don't initiate pointless lateral ping-pong.
	receiver.global_position = passer.global_position + Vector2(55.0, 220.0)
	blocker.global_position = Vector2(XI.end.x - 120.0, XI.end.y - 130.0)
	assert(game._best_ai_pass_target(passer) == receiver)
	game._ai_attack(passer)
	assert(game.ball.carrier == passer)
	blocker.global_position = passer.global_position + Vector2(90.0, -120.0)
	# A pressured sideways recycle has a shorter but still real first-touch
	# phase. Do not force a one-touch pinball volley on every reception.
	game._ai_attack(passer)
	assert(game.ball.carrier == passer)
	game.ball.tick_ball(0.29)
	game._ai_attack(passer)
	assert(game.ball.carrier == passer)
	game.ball.tick_ball(0.40)
	game._ai_attack(passer)
	assert(game.ball.carrier == null)
	assert(game.ball.velocity.x > 0.0 and game.ball.velocity.y > 0.0)
	# A closely marked receiver is no longer a valid outlet.
	game.ball.attach_to(passer)
	blocker.global_position = receiver.global_position + Vector2(32.0, 0.0)
	assert(game._best_ai_pass_target(passer) == null)

	# Reclaiming resets control time, including reattaching the same player.
	game.ball.attach_to(passer)
	assert(game.ball.possession_seconds == 0.0)
	game.ball.tick_ball(0.38)
	assert(is_equal_approx(game.ball.possession_seconds, 0.38))
	game.ball.attach_to(passer)
	assert(game.ball.possession_seconds == 0.0)
	game.ball.release(Vector2.LEFT, 320.0)
	assert(game.ball.possession_seconds == 0.0)
	# Under immediate pressure an emergency outlet may be quicker, but a
	# central defender in open space should settle before recycling.
	assert(is_equal_approx(game._ai_xi_pass_setup_seconds(passer, 60.0, 200.0), 0.42))
	assert(is_equal_approx(game._ai_xi_pass_setup_seconds(passer, 135.0, 200.0), 0.65))
	print("FOOTBALL_XI_CPU_HUMAN_PASS_TEMPO_OK pressure_floor=0.42 close=0.65 calm=1.10 buildup=1.35 human_unchanged=true")
	assert(game._ai_xi_pass_setup_seconds(game.teams[1][2], INF, 90.0) >
		game._ai_xi_pass_setup_seconds(passer, INF, 90.0))
	# An attacker near the XI byline may be inside the nominal shooting
	# radius but see only a sliver of goal. Do NOT blast from there; keep
	# possession for the existing dribble/pass decision instead.
	passer.global_position = Vector2(XI.position.x + 70.0, centre.y + 600.0)
	assert(passer.global_position.distance_to(left_goal) < game.AI_SHOOT_DISTANCE)
	assert(not game._ai_xi_has_shot_angle(passer, left_goal))
	assert(game._best_ai_pass_target(passer) == null)
	game._set_quick_difficulty("normal")
	game.ball.attach_to(passer)
	game._ai_attack(passer)
	assert(game.ball.carrier == passer)
	assert(game.ai_xi_no_safe_pass_owner == passer)
	assert(game._ai_dribble_target(passer).y < passer.global_position.y)
	# Both directions share the same measured goal mouth. A legal central
	# opportunity retains the historic shot and physical ball speed.
	striker.global_position = Vector2(XI.end.x - 70.0, centre.y - 600.0)
	assert(not game._ai_xi_has_shot_angle(striker, right_goal))
	striker.global_position = Vector2(XI.end.x - 430.0, centre.y)
	assert(game._ai_xi_has_shot_angle(striker, right_goal))
	passer.global_position = Vector2(XI.position.x + 430.0, centre.y)
	assert(game._ai_xi_has_shot_angle(passer, left_goal))
	# Shot-lane recognition uses ACTUAL defenders in front of the ball,
	# not the keeper, players behind it or impossible future predictions.
	var xi_shot_keeper: Footballer = game.teams[0][0]
	var xi_shot_target := Vector2(
		left_goal.x,
		left_goal.y + (-70.0 if xi_shot_keeper.global_position.y > left_goal.y else 70.0)
	)
	var xi_shot_blocker: Footballer = game.teams[0][5]
	var xi_shot_blocker_original := xi_shot_blocker.global_position
	assert(not game._ai_xi_shot_lane_blocked(passer, xi_shot_target))
	xi_shot_blocker.global_position = passer.global_position.lerp(xi_shot_target, 0.48)
	assert(game._ai_xi_shot_lane_blocked(passer, xi_shot_target))
	xi_shot_blocker.global_position += Vector2(0.0, 100.0)
	assert(not game._ai_xi_shot_lane_blocked(passer, xi_shot_target))
	xi_shot_blocker.global_position = passer.global_position.lerp(xi_shot_target, 0.48)
	xi_shot_blocker.sent_off = true
	assert(not game._ai_xi_shot_lane_blocked(passer, xi_shot_target))
	xi_shot_blocker.sent_off = false
	xi_shot_blocker.global_position = passer.global_position + Vector2(150.0, 0.0)
	assert(not game._ai_xi_shot_lane_blocked(passer, xi_shot_target))
	xi_shot_blocker.global_position = xi_shot_blocker_original
	# The SAME obstruction may be spotted or overlooked. Easier settings
	# misread it more often. Even Expert MUST NOT be perfect: no FCB cyborg.
	var shot_read_chances: Array[float] = []
	for difficulty in ["easy", "normal", "hard", "expert"]:
		game._set_quick_difficulty(difficulty)
		var chance: float = float(game.quick_difficulty_profile["shot_read"])
		assert(chance > 0.0 and chance < 1.0)
		shot_read_chances.append(chance)
		assert(game._ai_xi_reads_shot_blocker(0.0))
		assert(not game._ai_xi_reads_shot_blocker(0.99))
	for step in range(3):
		assert(shot_read_chances[step] < shot_read_chances[step + 1])
	game._set_quick_difficulty("easy")
	assert(not game._ai_xi_reads_shot_blocker(0.40)) # rash shot
	game._set_quick_difficulty("normal")
	assert(game._ai_xi_reads_shot_blocker(0.40)) # sees a defender
	game._set_quick_difficulty("hard")
	assert(not game._ai_xi_reads_shot_blocker(0.80)) # still human
	game._set_quick_difficulty("expert")
	assert(game._ai_xi_reads_shot_blocker(0.80))
	# Mirrored geometry is equally fallible; never privilege one goal.
	striker.global_position = Vector2(XI.end.x - 430.0, centre.y)
	var mirror_target := Vector2(
		right_goal.x, right_goal.y + (-70.0 if right_keeper.global_position.y > right_goal.y else 70.0)
	)
	var mirror_blocker: Footballer = game.teams[1][5]
	var mirror_original := mirror_blocker.global_position
	mirror_blocker.global_position = striker.global_position.lerp(mirror_target, 0.50)
	assert(game._ai_xi_shot_lane_blocked(striker, mirror_target))
	mirror_blocker.global_position = mirror_original
	game._set_quick_difficulty("normal")
	game.ball.attach_to(passer)
	game._ai_attack(passer)
	assert(game.ball.carrier == null and game.ball.velocity.x < -350.0)
	assert(game.ball.last_release_was_shot)
	print("FOOTBALL_XI_SHOT_ANGLE_OK")
	# Real goalkeeping near the distant right goal. Previously saves were
	# rejected outright because the ball lay outside the old 5v5 rect.
	right_keeper.global_position = Vector2(XI.end.x - game.KEEPER_LINE_OFFSET, centre.y)
	game.ball.attach_to(striker)
	game.ball.release(Vector2.RIGHT, 970.0, 0.0, true)
	game.ball.global_position = right_keeper.global_position + Vector2(-38.0, 18.0)
	game.ball.flight_height = 0.0
	assert(game._keeper_try_save(right_keeper))
	assert(game.ball.carrier == right_keeper)
	# Q is a browser-safe alternative to Tab. Both physical keys map to
	# the same nearest-to-ball action, with no extra player-selection state.
	var q_event := InputEventKey.new()
	q_event.physical_keycode = KEY_Q
	var tab_event := InputEventKey.new()
	tab_event.physical_keycode = KEY_TAB
	assert(InputMap.event_is_action(q_event, "change_player"))
	assert(InputMap.event_is_action(tab_event, "change_player"))
	# The keeper standing closest to a loose ball and a dismissed
	# outfielder must not steal the manual switch from the eligible runner.
	game.ball.release(Vector2.LEFT, 90.0)
	game.ball.global_position = centre
	game.ball.velocity = Vector2.ZERO
	game.ball.flight_height = 0.0
	game.teams[0][0].global_position = centre
	for human in game.teams[0]:
		if human.role != "keeper":
			human.global_position = centre + Vector2(-800.0, 430.0)
	var nearest_human: Footballer = game.teams[0][7]
	nearest_human.global_position = centre + Vector2(70.0, 0.0)
	var dismissed_human: Footballer = game.teams[0][8]
	dismissed_human.global_position = centre + Vector2(15.0, 0.0)
	dismissed_human.sent_off = true
	assert(game._best_switch_candidate() == nearest_human)
	game._select_player(game.teams[0][6])
	game.pending_human_pass_receiver = game.teams[0][9]
	Input.action_press("change_player")
	game._handle_human(1.0 / 60.0)
	Input.action_release("change_player")
	assert(game.controlled == nearest_human)
	assert(game.pending_human_pass_receiver == null)
	# K deliberately selects the XI keeper. A loose ball must not silently
	# return control to an outfielder on the next live frame.
	var k_event := InputEventKey.new()
	k_event.physical_keycode = KEY_K
	assert(InputMap.event_is_action(k_event, "select_keeper"))
	await process_frame
	var human_keeper: Footballer = game.teams[0][0]
	human_keeper.global_position = centre + Vector2(-450.0, 0.0)
	var keeper_start: Vector2 = human_keeper.global_position
	Input.action_press("select_keeper")
	game._handle_human(1.0 / 60.0)
	Input.action_release("select_keeper")
	assert(game.controlled == human_keeper)
	Input.action_press("move_right")
	for step in range(8):
		game._handle_human(1.0 / 60.0)
	Input.action_release("move_right")
	assert(game.controlled == human_keeper)
	assert(human_keeper.global_position.x > keeper_start.x + 1.0,
		"Explicitly selected XI keeper must respond to WASD")
	game.ball.attach_to(human_keeper)
	# Opponent taps must not cancel a keeper's deliberate distribution.
	# Place a rival and a closer teammate at the actual ball to reproduce
	# the otherwise eligible selection transfer in the touch tackle path.
	var tapped_rival: Footballer = game.teams[1][1]
	var tap_rival_before := tapped_rival.global_position
	var tap_runner_before := nearest_human.global_position
	tapped_rival.global_position = human_keeper.global_position + Vector2(280.0, 0.0)
	nearest_human.global_position = game.ball.global_position
	assert(game._begin_directional_pass_charge(Vector2.RIGHT))
	assert(not game.mobile_activate_opponent(tapped_rival))
	assert(game.controlled == human_keeper and game.ball.carrier == human_keeper)
	assert(game.pass_charging, "Invalid opponent tap must not cancel keeper pass")
	game._cancel_pass_charge()
	tapped_rival.global_position = tap_rival_before
	nearest_human.global_position = tap_runner_before
	await process_frame
	Input.action_press("change_player")
	game._handle_human(1.0 / 60.0)
	Input.action_release("change_player")
	assert(game.controlled != human_keeper,
		"Q must return to an outfielder even while the keeper holds the ball")
	game.ball.release(Vector2.RIGHT, 90.0)
	await process_frame # Clear the prior Q edge before the independent touch selection.
	assert(game.mobile_activate_teammate(human_keeper))
	game._handle_human(1.0 / 60.0)
	assert(game.controlled == human_keeper,
		"Touch-selected XI keeper must retain control without possession")
	game._select_player(nearest_human)
	# With actual human possession the switch favors the real ball carrier.
	game.ball.attach_to(game.teams[0][6])
	assert(game._best_switch_candidate() == game.teams[0][6])
	# During a collision/ownership transition the nominal carrier may
	# still be down. Q must offer an actually selectable XI outfielder.
	var switch_saved_down: Dictionary = {}
	for switch_player: Footballer in game.teams[0]:
		if switch_player.role == "keeper":
			continue
		switch_saved_down[switch_player] = switch_player.xi_collision_down_seconds
		switch_player.xi_collision_down_seconds = 0.5
	nearest_human.xi_collision_down_seconds = 0.0
	game._select_player(human_keeper)
	assert(game._best_switch_candidate() == nearest_human)
	await process_frame
	Input.action_press("change_player")
	game._handle_human(1.0 / 60.0)
	Input.action_release("change_player")
	assert(game.controlled == nearest_human,
		"Q handback must skip an unavailable XI ball carrier")
	assert(game._best_switch_candidate() == nearest_human,
		"Only standing outfielder must remain selectable")
	nearest_human.xi_collision_down_seconds = 0.5
	assert(game._best_switch_candidate() == null)
	for switch_player: Footballer in switch_saved_down.keys():
		switch_player.xi_collision_down_seconds = float(switch_saved_down[switch_player])
	await process_frame
	game._select_player(nearest_human)
	game.ball.attach_to(game.teams[0][6])
	print("FOOTBALL_XI_KEEPER_AVAILABLE_HANDBACK_OK")
	# Legacy default math still points at the original nets.
	assert(ChessFootballMath.goal_center(0).x == FIVE.end.x)
	assert(ChessFootballMath.goal_center(1).x == FIVE.position.x)
	# XI Normal+: one carrier owns the first/second defensive pairing.
	# Small lateral feints must NOT exchange the presser and goal-side
	# cover every frame; a genuinely better runner still takes over.
	game._set_quick_difficulty("normal")
	var role_carrier: Footballer = game.teams[0][10]
	var role_first: Footballer = game.teams[1][5]
	var role_second: Footballer = game.teams[1][6]
	var role_far: Footballer = game.teams[1][7]
	var role_origin: Vector2 = centre + Vector2(220.0, 0.0)
	role_carrier.global_position = role_origin
	for defender: Footballer in game.teams[1]:
		if defender.role != "keeper":
			defender.global_position = role_origin + Vector2(-1150.0, 760.0)
	role_first.global_position = role_origin + Vector2(155.0, -90.0)
	role_second.global_position = role_origin + Vector2(170.0, 90.0)
	role_far.global_position = role_origin + Vector2(430.0, 0.0)
	game.ball.attach_to(role_carrier)
	assert(game._ai_primary_presser(1) == role_first)
	assert(game._ai_secondary_presser(1, role_first) == role_second)
	assert(game.ai_xi_defensive_role_owner == role_carrier)
	role_carrier.global_position += Vector2(0.0, 30.0)
	# The nominally closer second defender gets a modest advantage;
	# both roles remain committed to distinct, physically reachable jobs.
	assert(game._ai_primary_presser(1) == role_first)
	assert(game._ai_secondary_presser(1, role_first) == role_second)
	var first_target: Vector2 = game._ai_press_target(role_first, role_carrier)
	var second_target: Vector2 = game._ai_cover_target(role_second, role_carrier.global_position)
	assert(XI.has_point(first_target) and XI.has_point(second_target))
	assert(second_target.x > role_carrier.global_position.x + 35.0)
	assert(second_target.distance_to(first_target) > 30.0)
	# A strong change in lateral lane forces a genuine handover, without
	# sending the first and second defenders to the SAME place.
	role_carrier.global_position = role_origin + Vector2(0.0, 150.0)
	assert(game._ai_primary_presser(1) == role_second)
	assert(game._ai_secondary_presser(1, role_second) == role_first)
	role_carrier.global_position.y -= 9.0
	assert(game._ai_primary_presser(1) == role_second)
	assert(game._ai_secondary_presser(1, role_second) == role_first)
	role_second.sent_off = true
	assert(game._ai_primary_presser(1) == role_first)
	assert(game._ai_secondary_presser(1, role_first) != role_second)
	role_second.sent_off = false
	# A new owner cannot inherit an old presser pair, even during a
	# quick give-and-go. The loose-ball phase clears both role slots.
	var other_carrier: Footballer = game.teams[0][8]
	other_carrier.global_position = role_origin
	game.ball.attach_to(other_carrier)
	assert(game._ai_primary_presser(1) == role_first)
	assert(game.ai_xi_defensive_role_owner == other_carrier)
	game.ball.release(Vector2.ZERO, 0.0)
	game.ball.global_position = role_origin
	assert(game._ai_primary_presser(1) == role_first)
	assert(game.ai_xi_defensive_role_owner == null)
	# Existing loose-ball role hysteresis must survive consecutive frames,
	# not be cleared on each query by the new possession-scoped pair.
	game.ball.global_position.y += 30.0
	assert(game._ai_primary_presser(1) == role_first)
	# Easy and 5v5 keep selecting the nearest defender during possession.
	game.ball.attach_to(role_carrier)
	role_carrier.global_position = role_origin
	game._set_quick_difficulty("easy")
	assert(game._ai_primary_presser(1) == role_first)
	role_carrier.global_position.y += 30.0
	assert(game._ai_primary_presser(1) == role_second)
	game._set_quick_difficulty("normal")
	game.match_team_size = 5
	role_carrier.global_position = role_origin
	assert(game._ai_primary_presser(1) == role_first)
	role_carrier.global_position.y += 30.0
	assert(game._ai_primary_presser(1) == role_second)
	game.match_team_size = 11
	assert(game._ai_primary_presser(1) == role_second)
	assert(game._ai_secondary_presser(1, role_second) != role_second)
	game.ball.release(Vector2.ZERO, 0.0)
	game._ai_primary_presser(1)
	assert(game.ai_xi_defensive_role_owner == null)

	# CPU XI Normal+: the first man presses, second protects goal side,
	# and exactly one REACHABLE third man guards an actual forward pass.
	# The selector must ignore sent-off players and never teleport the
	# back line or accelerate a marker beyond ordinary CPU movement.
	game._set_quick_difficulty("normal")
	var lane_owner: Footballer = game.teams[0][10]
	var lane_receiver: Footballer = game.teams[0][9]
	lane_owner.global_position = centre + Vector2(600.0, 0.0)
	for attacker: Footballer in game.teams[0]:
		if attacker != lane_owner:
			attacker.global_position = lane_owner.global_position + Vector2(-720.0, 640.0)
	lane_receiver.global_position = lane_owner.global_position + Vector2(350.0, -165.0)
	var lane_presser: Footballer = game.teams[1][10]
	var lane_cover: Footballer = game.teams[1][8]
	var expected_marker: Footballer = game.teams[1][6]
	for rival: Footballer in game.teams[1]:
		if rival.role != "keeper":
			rival.global_position = centre + Vector2(1300.0, 800.0)
	lane_presser.global_position = lane_owner.global_position + Vector2(70.0, 0.0)
	lane_cover.global_position = lane_owner.global_position + Vector2(100.0, 220.0)
	expected_marker.global_position = lane_owner.global_position + Vector2(245.0, -260.0)
	expected_marker.velocity = Vector2.ZERO
	expected_marker.stamina = 100.0
	game.ball.attach_to(lane_owner)
	var lane_plan: Dictionary = game._ai_xi_lane_assignment(lane_presser, lane_cover)
	assert(lane_plan.get("marker") == expected_marker)
	assert(lane_plan.get("receiver") == lane_receiver)
	var lane_target: Vector2 = lane_plan["target"]
	var lane_segment: Vector2 = lane_receiver.global_position - lane_owner.global_position
	assert(XI.has_point(lane_target))
	assert(lane_target.x > lane_owner.global_position.x + 150.0)
	assert(lane_target.x < lane_receiver.global_position.x)
	assert(absf(
		(lane_target - lane_owner.global_position).cross(lane_segment)
	) / lane_segment.length() < 25.0)
	assert(lane_target.distance_to(lane_presser.global_position) > 125.0)
	assert(lane_target.distance_to(lane_cover.global_position) > 125.0)
	# Normal decision scheduling owns the AI target. There is no position
	# assignment/teleport and no boosted runner speed.
	var marker_start: Vector2 = expected_marker.global_position
	await physics_frame
	game._update_ai(1.0 / 60.0)
	assert(expected_marker.ai_target.distance_to(lane_target) < 15.0)
	assert(expected_marker.global_position.distance_to(marker_start) < 15.0)
	assert(expected_marker.velocity.length() <= expected_marker.base_speed * 1.34 + 1.0)
	# No artificial defensive crowd: the other idle backs retain their
	# usual weak shift rather than following the same passing corridor.
	assert(game.teams[1][4].ai_target.distance_to(lane_target) > 300.0)
	# Easy, 5v5 and possession/loose-ball states keep the old behaviour.
	game._set_quick_difficulty("easy")
	assert(game._ai_xi_lane_assignment(lane_presser, lane_cover).is_empty())
	game._set_quick_difficulty("normal")
	game.match_team_size = 5
	assert(game._ai_xi_lane_assignment(lane_presser, lane_cover).is_empty())
	game.match_team_size = 11
	lane_receiver.sent_off = true
	assert(game._ai_xi_lane_assignment(lane_presser, lane_cover).is_empty())
	lane_receiver.sent_off = false
	expected_marker.global_position = centre + Vector2(1300.0, 800.0)
	assert(game._ai_xi_lane_assignment(lane_presser, lane_cover).is_empty())
	game.ball.release(Vector2.ZERO, 0.0)
	assert(game._ai_xi_lane_assignment(lane_presser, lane_cover).is_empty())
	# An XI CPU defender near the carrier must contain rather than waste a
	# tackle at 80 units when its real forward hitbox reaches only ~60.
	# Position/orientation come from real Footballer bodies and velocity.
	game.ball.attach_to(lane_owner)
	lane_owner.velocity = Vector2(220.0, 150.0)
	lane_presser.velocity = Vector2(-200.0, 0.0)
	lane_presser.tackle_cooldown_seconds = 0.0
	lane_presser.tackle_recovery_seconds = 0.0
	lane_presser.tackle_active_seconds = 0.0
	lane_presser.action_lock_seconds = 0.0
	lane_presser.global_position = lane_owner.global_position + Vector2(82.0, 0.0)
	assert(game._ai_primary_presser(1) == lane_presser)
	assert(not game._ai_xi_tackle_commit_ready(lane_presser, lane_owner, false))
	game._update_ai(0.0)
	assert(not lane_presser.tackle_active())
	assert(lane_presser.tackle_cooldown_seconds == 0.0)
	# Fast standing tackle cone reaches the ball, but bodies are too far apart.
	lane_presser.global_position = lane_owner.global_position + Vector2(67.0, 0.0)
	lane_presser.velocity = Vector2.LEFT * lane_presser.base_speed * 1.35
	game.ball.possession_seconds = 1.0
	assert(bool(game._tackle_hitbox(lane_presser, lane_owner.global_position)["inside"]))
	assert(not game._standing_tackle_body_reachable(lane_presser, lane_owner))
	assert(not game._ai_xi_tackle_commit_ready(lane_presser, lane_owner, false))
	assert(not game._try_tackle(lane_presser))
	assert(game.ball.carrier == lane_owner and lane_owner.contact_stun_seconds <= 0.0)
	game.debug_update_active_tackle_contacts()
	assert(game.ball.carrier == lane_owner)
	# Isolate the bypass fix from numerical balance changes: the
	# ordinary 64-unit gate remains the same on both sides of the limit.
	lane_presser.global_position = lane_owner.global_position + Vector2(63.0, 0.0)
	assert(game._standing_tackle_body_reachable(lane_presser, lane_owner))
	lane_presser.global_position = lane_owner.global_position + Vector2(65.0, 0.0)
	assert(not game._standing_tackle_body_reachable(lane_presser, lane_owner))
	game.debug_update_active_tackle_contacts()
	assert(game.ball.carrier == lane_owner and lane_owner.contact_stun_seconds <= 0.0)
	# Exercise the displaced-ball gate without changing the existing
	# dribble timeline or the subsequent clean-contact fixture.
	var previous_mode: String = lane_owner.dribble_mode
	var previous_burst: float = lane_owner.dribble_burst_seconds
	var previous_ball: Vector2 = game.ball.global_position
	lane_owner.dribble_mode = "cut"
	lane_owner.dribble_burst_seconds = 0.12
	lane_presser.global_position = lane_owner.global_position + Vector2(85.0, 0.0)
	game.ball.global_position = lane_owner.global_position + Vector2(20.0, 0.0)
	assert(game._tackle_contact_target(lane_owner) == game.ball.global_position)
	assert(not game._standing_tackle_body_reachable(lane_presser, lane_owner))
	game.debug_update_active_tackle_contacts()
	assert(game.ball.carrier == lane_owner)
	# A physically closer exposed ball is still contestable despite the
	# carrier's distance; no artificial immunity for dribbling.
	game.ball.global_position = lane_owner.global_position + Vector2(45.0, 0.0)
	assert(game._standing_tackle_body_reachable(lane_presser, lane_owner))
	lane_owner.dribble_mode = previous_mode
	lane_owner.dribble_burst_seconds = previous_burst
	game.ball.global_position = previous_ball
	# Reset only the deliberately launched miss before existing near-contact tests.
	lane_presser.tackle_active_seconds = 0.0
	lane_presser.tackle_cooldown_seconds = 0.0
	lane_presser.tackle_recovery_seconds = 0.0
	lane_presser.action_lock_seconds = 0.0
	game.ball.possession_seconds = 0.0
	print("FOOTBALL_XI_STANDING_REACH_OK distant_cone_rejected=true live_contact_rechecked=true")
	# A lateral poke inside the legal width is still viable for the first
	# presser; the second defender refuses it and preserves goal-side cover.
	lane_presser.global_position = lane_owner.global_position + Vector2(38.0, -25.0)
	lane_presser.velocity = Vector2(-175.0, 0.0)
	var glancing_tackle: Dictionary = game._tackle_hitbox(lane_presser, lane_owner.global_position)
	assert(bool(glancing_tackle["inside"]))
	assert(not bool(glancing_tackle["clean"]))
	assert(not bool(glancing_tackle["foul"]))
	# In Normal, a just-received human ball gets a finite read time.
	# The CPU can still close, and then the exact existing hitbox applies.
	assert(not game._ai_xi_tackle_commit_ready(lane_presser, lane_owner, false))
	game.ball.tick_ball(game.AI_XI_NORMAL_FIRST_TOUCH_REACTION + 0.02)
	assert(game._ai_xi_tackle_commit_ready(lane_presser, lane_owner, false))
	assert(not game._ai_xi_tackle_commit_ready(lane_presser, lane_owner, true))
	# A late challenge from behind would risk a foul: keep containing.
	lane_presser.global_position = lane_owner.global_position + Vector2(-18.0, 0.0)
	assert(bool(game._tackle_hitbox(lane_presser, lane_owner.global_position)["foul"]))
	assert(not game._ai_xi_tackle_commit_ready(lane_presser, lane_owner, false))
	# At last a front-on contact is possible. The existing authoritative
	# tackle rules execute normally; no enlarged tackle reach is involved.
	lane_presser.global_position = lane_owner.global_position + Vector2(31.0, -8.0)
	lane_presser.velocity = Vector2(-160.0, 0.0)
	assert(bool(game._tackle_hitbox(lane_presser, lane_owner.global_position)["clean"]))
	# Normal's cover contains even at a clean contact opportunity.
	assert(not game._ai_xi_tackle_commit_ready(lane_presser, lane_owner, true))
	assert(game._ai_xi_tackle_commit_ready(lane_presser, lane_owner, false))
	assert(game._try_tackle(lane_presser))
	assert(game.ball.carrier == null)
	# Easy and the legacy five-player fixture are explicitly untouched.
	lane_presser.tackle_cooldown_seconds = 0.0
	lane_presser.action_lock_seconds = 0.0
	lane_presser.tackle_active_seconds = 0.0
	game.ball.attach_to(lane_owner)
	lane_presser.global_position = lane_owner.global_position + Vector2(82.0, 0.0)
	game._set_quick_difficulty("easy")
	assert(game._ai_xi_tackle_commit_ready(lane_presser, lane_owner, false))
	game._set_quick_difficulty("normal")
	game.match_team_size = 5
	assert(game._ai_xi_tackle_commit_ready(lane_presser, lane_owner, false))
	game.match_team_size = 11
	game.ball.release(Vector2.ZERO, 0.0)
	assert(not game._ai_xi_tackle_commit_ready(lane_presser, lane_owner, false))
	# XI human defense: two teammates must close the ACTUAL carrier rather
	# than standing 150 units away; automatic control comes only at genuine
	# challenge distance. A human-selected tackler/Q remains authoritative.
	var human_far: Footballer = game.teams[0][1]
	var human_first: Footballer = game.teams[0][2]
	var human_cover: Footballer = game.teams[0][3]
	var cpu_owner: Footballer = game.teams[1][4]
	var chase_centre: Vector2 = game.match_pitch.get_center()
	# Explicit isolation: the preceding duel/AI fixtures can leave other
	# opponents anywhere on the pitch. Do not let an unrelated body absorb
	# the 11 real momentum-continuity frames during this defensive probe.
	for athlete: Footballer in game.teams[1]:
		if athlete != cpu_owner:
			athlete.global_position = chase_centre + Vector2(1100.0, 750.0)
			athlete.velocity = Vector2.ZERO
	for athlete: Footballer in game.teams[0]:
		if athlete.role != "keeper":
			athlete.global_position = chase_centre + Vector2(-950.0, 750.0)
			athlete.xi_collision_down_seconds = 0.0
	human_far.global_position = chase_centre + Vector2(-360.0, 180.0)
	human_first.global_position = chase_centre + Vector2(-89.0, -8.0)
	human_cover.global_position = chase_centre + Vector2(-160.0, 90.0)
	cpu_owner.global_position = chase_centre
	cpu_owner.velocity = Vector2.ZERO
	# The earlier manual-Q tests intentionally leave a short switch lock.
	# This independent live-defence scenario begins after that grace period.
	game.xi_human_auto_switch_block_until = 0.0
	human_far.tackle_active_seconds = 0.0
	# A prior tackle fixture deliberately leaves stale recovery/cooldown.
	# This scenario represents a live sprinter ready to defend, rather than a
	# stunned athlete whom the real auto-selector must now reject.
	human_first.tackle_cooldown_seconds = 0.0
	human_first.tackle_recovery_seconds = 0.0
	human_first.contact_stun_seconds = 0.0
	human_first.action_lock_seconds = 0.0
	human_first.tackle_active_seconds = 0.0
	human_first.stamina = human_first.STAMINA_MAX
	human_first.sprint_exhausted = false
	game._select_player(human_far)
	game.ball.attach_to(cpu_owner)
	var close_cover_target: Vector2 = game._ai_xi_human_close_cover_target(human_cover, cpu_owner)
	var previous_cover_target: Vector2 = game._ai_cover_target(human_cover, cpu_owner.global_position)
	assert(close_cover_target.distance_to(cpu_owner.global_position) <= 62.01)
	assert(close_cover_target.distance_to(cpu_owner.global_position) <
		previous_cover_target.distance_to(cpu_owner.global_position) - 60.0)
	assert(close_cover_target.x < cpu_owner.global_position.x,
		"Second human defender must guard the goal-side boot, not hover behind the attacker")
	game.ai_next_decision[int(cpu_owner.get_instance_id())] = game.match_seconds + 10.0
	game._update_ai(0.0)
	assert(human_cover.ai_target.distance_to(close_cover_target) < 0.1,
		"The live XI human-team cover must use the close-press target without teammate repulsion")
	assert(human_first.ai_target.distance_to(cpu_owner.global_position) < 0.1,
		"The first off-ball defender must pursue the actual carrier")
	# The AI-positioning assertion above is a separate probe: a prior tackle
	# may still have acted during the zero-delta AI tick. Set up a fresh,
	# physically eligible candidate immediately before the control handoff.
	human_first.tackle_cooldown_seconds = 0.0
	human_first.tackle_recovery_seconds = 0.0
	human_first.contact_stun_seconds = 0.0
	human_first.action_lock_seconds = 0.0
	human_first.tackle_active_seconds = 0.0
	print("FOOTBALL_XI_HANDOFF_ELIGIBILITY ready=%s distance=%.2f has_ball=%s down=%.2f sent_off=%s lock=%.2f" % [
		str(human_first.can_tackle()),
		human_first.global_position.distance_to(cpu_owner.global_position),
		str(human_first.has_ball), human_first.xi_collision_down_seconds,
		str(human_first.sent_off), human_first.action_lock_seconds
	])
	assert(human_first.can_tackle(), "Autoselected defender must be physically tackle-ready")
	assert(game._maybe_auto_select_xi_human_defender())
	assert(game.controlled == human_first and game.ball.carrier == cpu_owner)
	assert(not game._maybe_auto_select_xi_human_defender(), "Auto handoff must not flicker each tick")
	# The earlier Q input test may still have just_pressed=true on this
	# SceneTree frame. Expire that edge before asserting autonomous continuity;
	# otherwise the implementation correctly cancels it as a manual override.
	await process_frame
	# A real runner arrives at 89 units: _handle_human with no WASD used
	# to decelerate it immediately, leaving E's physical contact out of reach.
	# Integrate multiple 60-Hz movement steps after the automated selection.
	var handoff_start: float = human_first.global_position.distance_to(cpu_owner.global_position)
	human_first.velocity = Vector2.RIGHT * 230.0
	human_first.last_sprinting = true
	var approach_ticks := 0
	var minimum_approach_speed := INF
	for step in range(11):
		game.match_seconds += 1.0 / 60.0
		var was_outside_contact: bool = human_first.global_position.distance_to(cpu_owner.global_position) > game.AI_XI_HUMAN_HANDOFF_CHASE_STOP_RADIUS
		game._handle_human(1.0 / 60.0)
		if was_outside_contact:
			approach_ticks += 1
			minimum_approach_speed = minf(minimum_approach_speed, human_first.velocity.length())
	var handoff_end: float = human_first.global_position.distance_to(cpu_owner.global_position)
	print("FOOTBALL_XI_HANDOFF_60HZ_METRICS start=%.2f end=%.2f velocity=%s defender=%s owner=%s still_chasing=%s q_edge=%s" % [
		handoff_start, handoff_end, str(human_first.velocity),
		str(human_first.global_position), str(cpu_owner.global_position),
		str(game.xi_human_handoff_chase_actor == human_first),
		str(Input.is_action_just_pressed("change_player"))
	])
	# A moving defender can legally be blocked by the rival body before
	# covering an arbitrarily fixed 28 units. Check physics-relevant results:
	# still accelerating rather than braking, meaningful actual approach and
	# a real legal E contact hitbox (not merely a nearby target coordinate).
	assert(handoff_start - handoff_end > 12.0,
		"Auto handoff must continue physical approach toward the opponent")
	# The runner is allowed to brake AFTER reaching the chase stop radius.
	# Test the minimum speed on approach ticks, not the final speed after
	# potentially several ticks of legitimate post-arrival deceleration.
	assert(approach_ticks > 0 and minimum_approach_speed > 180.0,
		"Auto handoff must not brake the defender before an E opportunity")
	var handoff_hitbox: Dictionary = game._tackle_hitbox(human_first, cpu_owner.global_position)
	assert(bool(handoff_hitbox.get("contact", false)) and not bool(handoff_hitbox.get("foul", true)),
		"Defender must reach a genuine legal E tackle contact, not an artificial distance cutoff")
	assert(game.controlled == human_first and game.ball.carrier == cpu_owner)
	# The previous Q scenario is in this same SceneTree tick; a fresh frame
	# clears the earlier just_pressed edge before simulating another real Q.
	await process_frame
	# Q chooses a different teammate and holds its priority over automation.
	Input.action_press("change_player")
	game._handle_human(0.0)
	Input.action_release("change_player")
	assert(game.controlled != human_first and game.match_seconds < game.xi_human_auto_switch_block_until)
	assert(game.xi_human_handoff_chase_actor == null,
		"Manual Q cancels automatic approach immediately")
	assert(not game._maybe_auto_select_xi_human_defender(), "Manual Q must not be undone immediately")
	# If the current human is genuinely near, keep control even when another
	# teammate stands closer; only a superior reachable challenger may take over.
	game.match_seconds = game.xi_human_auto_switch_block_until + 0.02
	game._select_player(human_far)
	human_far.global_position = chase_centre + Vector2(-70.0, 0.0)
	assert(not game._maybe_auto_select_xi_human_defender())
	human_far.global_position = chase_centre + Vector2(-360.0, 180.0)
	human_first.xi_collision_down_seconds = 0.7
	assert(not game._maybe_auto_select_xi_human_defender(),
		"An unavailable fallen player must never inherit user control")
	human_first.xi_collision_down_seconds = 0.0
	human_first.tackle_recovery_seconds = 0.30
	assert(not game._maybe_auto_select_xi_human_defender(),
		"Do not auto-select a recovering player just because they are closer")
	human_first.tackle_recovery_seconds = 0.0
	human_first.contact_stun_seconds = 0.25
	assert(not game._maybe_auto_select_xi_human_defender(),
		"Do not auto-select a stunned teammate")
	human_first.contact_stun_seconds = 0.0
	human_first.tackle_cooldown_seconds = 0.55
	assert(not game._maybe_auto_select_xi_human_defender(),
		"Do not auto-select a defender unable to make a real E tackle")
	human_first.tackle_cooldown_seconds = 0.0
	assert(game._maybe_auto_select_xi_human_defender())
	assert(game.controlled == human_first)
	# A human steering input ends the inherited pursuit in this very tick.
	Input.action_press("move_left")
	game._handle_human(1.0 / 60.0)
	Input.action_release("move_left")
	assert(game.xi_human_handoff_chase_actor == null,
		"Manual directional input takes control immediately without AI steering")
	assert(game.xi_human_handoff_chase_owner == null,
		"Manual direction also clears the identity of the old rival")
	# A quick CPU-to-CPU pass during the inherited 0.36 s chase must NOT
	# steer the newly selected human across the field to the receiver.
	# Use ordinary 60-Hz human movement, not a new physics shortcut.
	await process_frame
	game.ball.attach_to(cpu_owner)
	game.match_seconds = game.xi_human_auto_switch_block_until + 0.02
	game._select_player(human_far)
	human_far.global_position = chase_centre + Vector2(-360.0, 180.0)
	human_first.global_position = chase_centre + Vector2(-89.0, -8.0)
	human_first.velocity = Vector2.RIGHT * 230.0
	human_first.last_sprinting = true
	human_first.tackle_cooldown_seconds = 0.0
	human_first.tackle_recovery_seconds = 0.0
	human_first.tackle_active_seconds = 0.0
	human_first.action_lock_seconds = 0.0
	human_first.contact_stun_seconds = 0.0
	assert(human_first.can_tackle())
	assert(game._maybe_auto_select_xi_human_defender())
	assert(game.xi_human_handoff_chase_actor == human_first)
	assert(game.xi_human_handoff_chase_owner == cpu_owner)
	var cpu_receiver: Footballer = game.teams[1][6]
	cpu_receiver.global_position = chase_centre + Vector2(260.0, -190.0)
	game.ball.attach_to(cpu_receiver)
	var transfer_speed_before: float = human_first.velocity.length()
	for handoff_tick in range(3):
		game.match_seconds += 1.0 / 60.0
		game._handle_human(1.0 / 60.0)
		assert(game.controlled == human_first,
			"CPU pass must not unexpectedly change the selected human")
		assert(game.xi_human_handoff_chase_actor == null and game.xi_human_handoff_chase_owner == null,
			"Inherited chase must stop when the exact opponent loses possession")
	assert(human_first.velocity.length() < transfer_speed_before - 25.0,
		"After a CPU pass an idle human must brake, not auto-chase a new receiver")
	print("FOOTBALL_XI_HANDOFF_OWNER_TRANSFER_OK cpu_pass=stop selected=kept 60hz=3")
	game.ball.attach_to(human_far)
	assert(not game._maybe_auto_select_xi_human_defender(), "Never hand off when humans have the ball")
	game.ball.attach_to(cpu_owner)
	game.match_team_size = 5
	assert(not game._maybe_auto_select_xi_human_defender(), "Legacy 5v5 control unchanged")
	game.match_team_size = 11
	# Real XI human teammate intercepts the CURRENT observed diagonal motion
	# from a distance, but targets the physical carrier when close.
	game.ball.attach_to(cpu_owner)
	cpu_owner.global_position = chase_centre
	cpu_owner.velocity = Vector2(-240.0, 130.0)
	human_far.global_position = chase_centre + Vector2(320.0, -175.0)
	game._select_player(game.teams[0][5])
	var observed_target: Vector2 = game._ai_press_target(human_far, cpu_owner)
	var lead: Vector2 = observed_target - cpu_owner.global_position
	assert(lead.length() > 20.0 and lead.length() <= game.AI_XI_HUMAN_PRESS_LEAD_MAX_DISTANCE + 0.01)
	assert(lead.dot(cpu_owner.velocity) > 0.0)
	assert(XI.has_point(observed_target))
	# Verify the actual team-AI movement path uses the same approach target.
	for athlete: Footballer in game.teams[0]:
		if athlete != human_far and athlete.role != "keeper" and athlete != game.controlled:
			athlete.global_position = chase_centre + Vector2(-850.0, 690.0)
	game.ai_next_decision[int(cpu_owner.get_instance_id())] = game.match_seconds + 100.0
	game._update_ai(0.0)
	assert(human_far.ai_target.distance_to(observed_target) < 0.1,
		"Live human presser must aim ahead of an observed diagonal CPU carrier")
	# A real change of carrier direction changes the lead, not the ball physics.
	cpu_owner.velocity = Vector2(-140.0, -210.0)
	var changed_target: Vector2 = game._ai_press_target(human_far, cpu_owner)
	assert(changed_target.y < cpu_owner.global_position.y)
	assert(changed_target.distance_to(observed_target) > 30.0)
	cpu_owner.velocity = Vector2.ZERO
	assert(game._ai_press_target(human_far, cpu_owner) == cpu_owner.global_position)
	cpu_owner.velocity = Vector2(-220.0, 90.0)
	human_far.global_position = chase_centre + Vector2(92.0, -12.0)
	assert(game._ai_press_target(human_far, cpu_owner) == cpu_owner.global_position,
		"At tackle distance the presser aims at the real body, without extrapolation")
	human_far.global_position = chase_centre + Vector2(320.0, -175.0)
	game.ball.release(Vector2.ZERO, 0.0)
	assert(game._ai_press_target(human_far, cpu_owner) == cpu_owner.global_position)
	game.ball.attach_to(cpu_owner)
	game.match_team_size = 5
	assert(game._ai_press_target(human_far, cpu_owner) == cpu_owner.global_position,
		"Legacy 5v5 is unchanged")
	game.match_team_size = 11
	# #187 introduced a discontinuous ~20-30 unit lead at exactly 140
	# units. Sample a true 60 Hz radial approach across that threshold:
	# observed velocity is fixed, while only the defensive distance varies.
	# The intercept offset must converge smoothly to zero (no jitter).
	game.ball.attach_to(cpu_owner)
	cpu_owner.global_position = chase_centre
	cpu_owner.velocity = Vector2(-260.0, 140.0)
	var old_lead_magnitude: float = 999.0
	var max_aim_step: float = 0.0
	for frame in range(45):
		var separation: float = 185.0 - float(frame) * (60.0 / 44.0)
		human_far.global_position = chase_centre + Vector2(separation, 0.0)
		var target: Vector2 = game._ai_press_target(human_far, cpu_owner)
		var offset: Vector2 = target - cpu_owner.global_position
		assert(target.distance_to(cpu_owner.global_position) <= game.AI_XI_HUMAN_PRESS_LEAD_MAX_DISTANCE + 0.001)
		assert(offset.length() <= old_lead_magnitude + 0.001,
			"Approaching the carrier must not INCREASE an anticipatory aim lead")
		if frame > 0:
			max_aim_step = maxf(max_aim_step, old_lead_magnitude - offset.length())
		old_lead_magnitude = offset.length()
	assert(max_aim_step < 4.0,
		"At 60 Hz the intercept aim must not jump abruptly as tackle range approaches")
	assert(old_lead_magnitude < 0.01,
		"At legal tackle distance the defender must aim at the physical carrier")
	# A nearly stopped carrier also fades smoothly into the exact body target.
	human_far.global_position = chase_centre + Vector2(390.0, 0.0)
	cpu_owner.velocity = Vector2(87.0, 0.0)
	assert(game._ai_press_target(human_far, cpu_owner).distance_to(cpu_owner.global_position) < 0.15)
	cpu_owner.velocity = Vector2(350.0, 0.0)
	assert(game._ai_press_target(human_far, cpu_owner).distance_to(cpu_owner.global_position) > 50.0)
	game.match_team_size = 5
	assert(game._ai_press_target(human_far, cpu_owner) == cpu_owner.global_position)
	game.match_team_size = 11

	# A player flattened in a real XI collision is immobile in move_ai().
	# Even when physically nearest, that body must not monopolize the two
	# defensive roles; otherwise all healthy defenders wait off the ball.
	var recovery_center: Vector2 = game.match_pitch.get_center()
	game.ball.attach_to(cpu_owner)
	cpu_owner.global_position = recovery_center
	cpu_owner.velocity = Vector2.ZERO
	for recovery_mate: Footballer in game.teams[0]:
		if recovery_mate.role == "keeper":
			continue
		recovery_mate.global_position = recovery_center + Vector2(-960.0, 680.0)
		recovery_mate.xi_collision_down_seconds = 0.0
	human_far.xi_collision_down_seconds = 0.0
	human_far.global_position = recovery_center + Vector2(-420.0, 0.0)
	human_far.tackle_active_seconds = 0.0
	game._select_player(human_far)
	human_first.global_position = recovery_center + Vector2(-18.0, 0.0)
	human_first.xi_collision_down_seconds = 0.80
	human_cover.global_position = recovery_center + Vector2(-82.0, 0.0)
	human_cover.tackle_cooldown_seconds = 0.0
	human_cover.tackle_recovery_seconds = 0.0
	human_cover.contact_stun_seconds = 0.0
	human_cover.action_lock_seconds = 0.0
	human_cover.tackle_active_seconds = 0.0
	human_cover.xi_collision_down_seconds = 0.0
	assert(human_cover.can_tackle())
	# The two cached roles may still reference the previous (fallen) man.
	game.ai_primary_presser_cache[0] = human_first
	game.ai_secondary_presser_cache[0] = human_first
	assert(game._ai_primary_presser(0) == human_cover,
		"Fallen XI primary must immediately yield to a mobile defender")
	assert(game._ai_secondary_presser(0, human_cover) != human_first,
		"Fallen XI secondary must not occupy the cover slot")
	game.ai_next_decision[int(cpu_owner.get_instance_id())] = game.match_seconds + 100.0
	game._update_ai(0.0)
	assert(human_cover.ai_target.distance_to(cpu_owner.global_position) < 0.1,
		"Healthy replacement must actually aim at the live CPU carrier")
	assert(human_first.velocity == Vector2.ZERO,
		"Grounded XI defender remains physically unable to move")
	# A human-controlled athlete knocked down close to the carrier is NOT
	# a competent current defender: transfer input to a tackle-ready runner,
	# even if the fallen player's distance is smaller than the new owner's.
	human_far.global_position = recovery_center + Vector2(-29.0, 0.0)
	human_far.xi_collision_down_seconds = 0.75
	# The previous positioning tick may have launched a legitimate physical
	# tackle, starting this candidate's normal cooldown. Reset ONLY this
	# independent handoff fixture, not the live selection rules.
	human_cover.tackle_cooldown_seconds = 0.0
	human_cover.tackle_recovery_seconds = 0.0
	human_cover.contact_stun_seconds = 0.0
	human_cover.action_lock_seconds = 0.0
	human_cover.tackle_active_seconds = 0.0
	game.xi_human_auto_switch_block_until = 0.0
	print("FOOTBALL_XI_FALL_HANDOFF_PROBE ready=%s candidate_distance=%.2f controlled_down=%.2f active=%.2f grace=%.2f" % [
		str(human_cover.can_tackle()),
		human_cover.global_position.distance_to(cpu_owner.global_position),
		human_far.xi_collision_down_seconds, human_far.tackle_active_seconds,
		game.xi_human_auto_switch_block_until,
	])
	assert(human_cover.can_tackle(), "Test handoff candidate must be physically eligible")
	assert(game._maybe_auto_select_xi_human_defender(),
		"XI must not trap input on a fallen controlled athlete")
	assert(game.controlled == human_cover and game.ball.carrier == cpu_owner)
	assert(game.xi_human_handoff_chase_owner == cpu_owner)
	# A deliberate Q still owns its full grace period, even if the newly
	# selected player collides with another body after that manual action.
	human_far.xi_collision_down_seconds = 0.0
	game._select_player(human_far)
	human_far.xi_collision_down_seconds = 0.75
	game.xi_human_auto_switch_block_until = game.match_seconds + game.AI_XI_HUMAN_MANUAL_SWITCH_GRACE
	assert(not game._maybe_auto_select_xi_human_defender(),
		"Manual switch protection survives a subsequent fall")
	human_far.xi_collision_down_seconds = 0.0
	# Both teams require physical defender recovery, not only the human XI.
	# The CPU carrier has now lost possession: test CPU role cache as well.
	var recovery_human_owner: Footballer = game.teams[0][10]
	recovery_human_owner.global_position = recovery_center
	recovery_human_owner.velocity = Vector2.ZERO
	game.ball.attach_to(recovery_human_owner)
	for cpu_mate: Footballer in game.teams[1]:
		if cpu_mate.role == "keeper":
			continue
		cpu_mate.global_position = recovery_center + Vector2(900.0, 640.0)
		cpu_mate.xi_collision_down_seconds = 0.0
	var cpu_fallen: Footballer = game.teams[1][1]
	var cpu_mobile: Footballer = game.teams[1][2]
	cpu_fallen.global_position = recovery_center + Vector2(21.0, 0.0)
	cpu_fallen.xi_collision_down_seconds = 0.85
	cpu_mobile.global_position = recovery_center + Vector2(84.0, 0.0)
	game.ai_primary_presser_cache[1] = cpu_fallen
	game.ai_secondary_presser_cache[1] = cpu_fallen
	assert(game._ai_primary_presser(1) == cpu_mobile,
		"CPU XI must also replace the downed nearest presser")
	assert(game._ai_secondary_presser(1, cpu_mobile) != cpu_fallen,
		"CPU XI must never retain a grounded second defender")
	game._update_ai(0.0)
	assert(cpu_mobile.ai_target.distance_to(recovery_human_owner.global_position) < 0.1,
		"CPU replacement must chase the physical human carrier")
	assert(cpu_fallen.velocity == Vector2.ZERO)
	# Keep the previous 5v5 role-selection behavior intact in this XI-only fix.
	game.match_team_size = 5
	assert(game._ai_primary_presser(1) == cpu_fallen)
	game.match_team_size = 11
	print("FOOTBALL_XI_FALLEN_DEFENSE_OK human=1 cpu=1 old_cache=cleared healthy_presser=1 controlled_down=handoff q_grace=kept five=unchanged")


	# Real XI defensive shape: the TWO closest teammates retain pressing
	# roles, while a local third man narrows a dangerous lane without being
	# recruited into an instant tackle or abandoning the whole formation.
	var compact_owner: Footballer = game.teams[1][4]
	var compact_screen: Footballer = game.teams[0][5]
	var compact_primary: Footballer = game.teams[0][2]
	var compact_cover: Footballer = game.teams[0][3]
	var compact_control: Footballer = game.teams[0][10]
	var compact_centre: Vector2 = game.match_pitch.get_center()
	compact_owner.global_position = compact_centre + Vector2(-180.0, 0.0)
	compact_owner.velocity = Vector2.ZERO
	game.ball.attach_to(compact_owner)
	for compact_rival: Footballer in game.teams[1]:
		if compact_rival != compact_owner:
			compact_rival.global_position = compact_centre + Vector2(1150.0, 780.0)
	for compact_teammate: Footballer in game.teams[0]:
		if compact_teammate.role != "keeper":
			compact_teammate.global_position = compact_centre + Vector2(-1100.0, 780.0)
			compact_teammate.xi_collision_down_seconds = 0.0
	compact_primary.global_position = compact_owner.global_position + Vector2(-72.0, 0.0)
	compact_cover.global_position = compact_owner.global_position + Vector2(-125.0, 40.0)
	compact_screen.global_position = compact_owner.global_position + Vector2(-430.0, 160.0)
	compact_screen.home_position = compact_owner.global_position + Vector2(-400.0, 160.0)
	game._select_player(compact_control)
	assert(game._ai_primary_presser(0) == compact_primary)
	assert(game._ai_secondary_presser(0, compact_primary) == compact_cover)
	var compact_legacy: Vector2 = ChessFootballMath.clamp_to_pitch(
		compact_screen.home_position.lerp(
			compact_owner.global_position, game.AI_DEFENSIVE_SHIFT_RATIO
		), XI
	)
	var compact_target: Vector2 = game._ai_xi_human_compact_target(
		compact_screen, compact_owner
	)
	assert(compact_target.distance_to(compact_owner.global_position) <
		compact_legacy.distance_to(compact_owner.global_position) - 45.0,
		"An available XI midfielder must actually tighten a dangerous passing lane")
	assert(compact_target.distance_to(compact_owner.global_position) > 210.0,
		"Local shape support is NOT another instant presser or automatic tackle")
	game.ai_next_decision[int(compact_owner.get_instance_id())] = game.match_seconds + 100.0
	game._update_ai(0.0)
	assert(compact_screen.ai_target.distance_to(
		game._ai_spaced_target(compact_screen, compact_target)) < 0.1,
		"Real XI human-side AI must use its bounded midfield compactness target")
	# A far-half carrier still moves the whole block before entering the
	# midfielder's local lane. Normal AI acceleration and tackle reach apply.
	compact_owner.global_position = compact_centre + Vector2(490.0, 0.0)
	var safe_target: Vector2 = game._ai_xi_human_compact_target(
		compact_screen, compact_owner
	)
	var safe_legacy: Vector2 = ChessFootballMath.clamp_to_pitch(
		compact_screen.home_position.lerp(
			compact_owner.global_position, game.AI_DEFENSIVE_SHIFT_RATIO
		), XI
	)
	assert(safe_target.distance_to(safe_legacy) > 60.0,
		"XI midfield must track a far-half possession before it gets close")
	assert(safe_target.distance_to(compact_owner.global_position) > 300.0,
		"The supporting midfielder must preserve a formation gap")
	# Likewise the legacy 5v5 behavior must be exactly the original shift.
	compact_owner.global_position = compact_centre + Vector2(-180.0, 0.0)
	game.match_team_size = 5
	assert(game._ai_xi_human_compact_target(compact_screen, compact_owner).is_equal_approx(
		compact_legacy
	), "Legacy 5v5 support shape must remain identical")
	game.match_team_size = 11
	# Move the ball across midfield at 60 Hz with a fixed home lane. The
	# danger blend must fade continuously rather than snap at an invisible
	# half-pitch threshold, or create a target teleport.
	var previous_compact_target: Vector2 = Vector2.ZERO
	var max_compact_target_step: float = 0.0
	for compact_frame in range(61):
		compact_owner.global_position = compact_centre + Vector2(
			-150.0 + float(compact_frame) * 7.5, 0.0
		)
		var smooth_target: Vector2 = game._ai_xi_human_compact_target(
			compact_screen, compact_owner
		)
		assert(XI.has_point(smooth_target))
		if compact_frame > 0:
			max_compact_target_step = maxf(
				max_compact_target_step,
				smooth_target.distance_to(previous_compact_target)
			)
		previous_compact_target = smooth_target
	assert(max_compact_target_step < 14.0,
		"XI compactness must be smooth crossing midfield, not a tactical snap")
	print("FOOTBALL_XI_LOCAL_COMPACT_OK real_ai=1 first_two=unchanged threat=closer far_half=active 5v5=unchanged max_target_step=%.2f" % max_compact_target_step)

	print("FOOTBALL_XI_INTERCEPT_CONTINUITY_OK approach_60hz=45 aim_jump_lt_4=1 tackle_body=1 startup_fade=1 far_lead=1 5v5=off")
	print("FOOTBALL_XI_HUMAN_INTERCEPT_OK observed=1 diagonal=1 bounded=1 cut_reactive=1 close_tackle=body loose=off 5v5=off")
	print("FOOTBALL_XI_HUMAN_DEFENSE_OK close_press=1 cover=1 auto_handoff=1 live_chase_60hz=1 e_hitbox_contact=1 tackle_ready_only=1 manual_override=1 owner_transfer=stop no_flicker=1 manual_q=1 fallen=off 5v5=off")
	print("FOOTBALL_XI_TACKLE_CONTAIN_OK no_wasted_animation=1 no_recovery=1 no_foul=1 normal_cover_contains=1 easy_five_unchanged=1")
	print("FOOTBALL_XI_CPU_LANE_GUARD_OK pressure=1 cover=1 marker=1 no_teleport=1 no_speed_boost=1 easy=off five=off")
	print("FOOTBALL_XI_AI_OK goals=2 lanes=3 dribble=1 cover=1 keeper=1 loose=1 q_switch=nearest_valid team_pass=received blocked pressure marked shot=1 old_5v5=unchanged")
	await _human_lane_guard(packed)
	await process_frame
	await _human_defensive_role_stability(packed)
	await process_frame
	await _mirrored_compact_shape(packed)
	await process_frame
	await _vision_tactical_read(packed)
	await process_frame
	await _contact_active_pitch(packed)
	await process_frame
	await _all_actor_motion_probe(packed)
	quit(0)


func _mirrored_compact_shape(packed: PackedScene) -> void:
	var game = packed.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.kickoff_active = false
	game.goal_restart_active = false
	game.set_piece_active = false
	game._set_quick_difficulty("normal")
	var centre: Vector2 = XI.get_center()
	var home_screen: Footballer = game.teams[0][5]
	var away_screen: Footballer = game.teams[1][5]
	var home_owner: Footballer = game.teams[0][10]
	var away_owner: Footballer = game.teams[1][10]
	home_screen.home_position = centre + Vector2(-580.0, 160.0)
	away_screen.home_position = centre + Vector2(580.0, 160.0)
	# Mirror tactical ability too; the canonical club ratings differ.
	away_screen.scouting_vision = home_screen.scouting_vision
	away_owner.global_position = centre + Vector2(490.0, -180.0)
	game.ball.attach_to(away_owner)
	for role_index: int in range(1, 11):
		var teammate: Footballer = game.teams[0][role_index]
		var block_target: Vector2 = game._ai_xi_human_compact_target(teammate, away_owner)
		assert(block_target.distance_to(teammate.home_position) > 24.0,
			"Every XI outfield line must react before the carrier enters its lane")
		assert(block_target.distance_to(away_owner.global_position) > 95.0,
			"Formation support must not become an extra ball chaser")
	var original_vision: int = home_screen.scouting_vision
	home_screen.scouting_vision = 50
	var low_vision_target: Vector2 = game._ai_xi_human_compact_target(home_screen, away_owner)
	home_screen.scouting_vision = 95
	var high_vision_target: Vector2 = game._ai_xi_human_compact_target(home_screen, away_owner)
	assert(high_vision_target.distance_to(away_owner.global_position) <
		low_vision_target.distance_to(away_owner.global_position) - 30.0,
		"Vision must change off-ball anticipation without boosting speed")
	home_screen.scouting_vision = original_vision
	for dx: float in [-180.0, -100.0, 0.0, 130.0, 260.0, 490.0]:
		away_owner.global_position = centre + Vector2(dx, 0.0)
		home_owner.global_position = centre + Vector2(-dx, 0.0)
		game.ball.attach_to(away_owner)
		var home_target: Vector2 = game._ai_xi_human_compact_target(home_screen, away_owner)
		game.ball.attach_to(home_owner)
		var away_target: Vector2 = game._ai_xi_human_compact_target(away_screen, home_owner)
		assert(is_equal_approx(home_target.x + away_target.x, centre.x * 2.0))
		assert(is_equal_approx(home_target.y, away_target.y))
		var legacy: Vector2 = away_screen.home_position.lerp(
			home_owner.global_position, game.AI_DEFENSIVE_SHIFT_RATIO
		)
		if dx == -180.0:
			assert(away_target.distance_to(home_owner.global_position) <
				legacy.distance_to(home_owner.global_position) - 45.0)
		elif dx >= 260.0:
			assert(away_target.distance_to(legacy) > 40.0)
	# The live away midfield screen must use the same mirrored target.
	home_owner.global_position = centre + Vector2(180.0, 0.0)
	game._select_player(home_owner)
	game.ball.attach_to(home_owner)
	for player: Footballer in game.teams[0]:
		if player != home_owner:
			player.global_position = centre + Vector2(-1150.0, 780.0)
			player.velocity = Vector2.ZERO
	for player: Footballer in game.teams[1]:
		if player.role != "keeper":
			player.global_position = centre + Vector2(1100.0, 780.0)
			player.velocity = Vector2.ZERO
	var first: Footballer = game.teams[1][2]
	var second: Footballer = game.teams[1][3]
	first.global_position = home_owner.global_position + Vector2(72.0, 0.0)
	second.global_position = home_owner.global_position + Vector2(125.0, 40.0)
	away_screen.global_position = home_owner.global_position + Vector2(430.0, 160.0)
	assert(game._ai_primary_presser(1) == first)
	assert(game._ai_secondary_presser(1, first) == second)
	var expected: Vector2 = game._ai_xi_human_compact_target(away_screen, home_owner)
	game._update_ai(0.0)
	assert(away_screen.ai_target.distance_to(
		game._ai_spaced_target(away_screen, expected)) < 0.1)
	assert(game.controlled == home_owner)
	game.match_team_size = 5
	assert(game._ai_xi_human_compact_target(away_screen, home_owner).is_equal_approx(
		away_screen.home_position.lerp(home_owner.global_position, game.AI_DEFENSIVE_SHIFT_RATIO)
	))
	print("FOOTBALL_XI_SHARED_COMPACT_OK mirrored=true live_ai=true far_half_active=true legacy=true")
	game.queue_free()


func _human_defensive_role_stability(packed: PackedScene) -> void:
	var game = packed.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.kickoff_active = false
	game._set_quick_difficulty("normal")
	var origin: Vector2 = XI.get_center()
	var carrier: Footballer = game.teams[1][10]
	var first: Footballer = game.teams[0][5]
	var second: Footballer = game.teams[0][6]
	var manual: Footballer = game.teams[0][4]
	for defender: Footballer in game.teams[0]:
		if defender.role != "keeper":
			defender.global_position = origin + Vector2(-1150.0, 760.0)
	first.global_position = origin + Vector2(-155.0, -90.0)
	second.global_position = origin + Vector2(-170.0, 90.0)
	game._select_player(manual)
	carrier.global_position = origin
	game.ball.attach_to(carrier)
	assert(game._ai_primary_presser(0) == first)
	assert(game._ai_secondary_presser(0, first) == second)
	carrier.global_position.y += 30.0
	assert(game._ai_primary_presser(0) == first)
	assert(game._ai_secondary_presser(0, first) == second)
	carrier.global_position.y += 120.0
	assert(game._ai_primary_presser(0) == second)
	assert(game._ai_secondary_presser(0, second) == first)
	game._select_player(second)
	assert(game._ai_primary_presser(0) == first)
	assert(game._ai_secondary_presser(0, first) != second)
	game._select_player(manual)
	var next_owner: Footballer = game.teams[1][9]
	next_owner.global_position = origin
	game.ball.attach_to(next_owner)
	assert(game._ai_primary_presser(0) == first)
	assert(game.ai_xi_human_defensive_role_owner == next_owner)
	game.ball.release(Vector2.ZERO, 0.0)
	game.ball.global_position = origin
	game._ai_primary_presser(0)
	assert(game.ai_xi_human_defensive_role_owner == null)
	game.ball.attach_to(carrier)
	carrier.global_position = origin
	game._set_quick_difficulty("easy")
	assert(game._ai_primary_presser(0) == first)
	carrier.global_position.y += 30.0
	assert(game._ai_primary_presser(0) == second)
	print("FOOTBALL_XI_HUMAN_ROLE_STABILITY_OK mirrored=true no_flicker=true manual_excluded=true owner_reset=true easy_unchanged=true")
	game.queue_free()


func _human_lane_guard(packed: PackedScene) -> void:
	var game = packed.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.kickoff_active = false
	game._set_quick_difficulty("normal")
	var centre: Vector2 = XI.get_center()
	var owner: Footballer = game.teams[1][10]
	var receiver: Footballer = game.teams[1][9]
	var presser: Footballer = game.teams[0][10]
	var cover: Footballer = game.teams[0][8]
	var marker: Footballer = game.teams[0][6]
	var manual: Footballer = game.teams[0][4]
	owner.global_position = centre + Vector2(-600.0, 0.0)
	for attacker: Footballer in game.teams[1]:
		if attacker != owner:
			attacker.global_position = owner.global_position + Vector2(720.0, 640.0)
			attacker.velocity = Vector2.ZERO
	receiver.global_position = owner.global_position + Vector2(-350.0, -165.0)
	for defender: Footballer in game.teams[0]:
		if defender.role != "keeper":
			defender.global_position = centre + Vector2(-1300.0, 800.0)
			defender.velocity = Vector2.ZERO
	presser.global_position = owner.global_position + Vector2(-70.0, 0.0)
	cover.global_position = owner.global_position + Vector2(-100.0, 220.0)
	marker.global_position = owner.global_position + Vector2(-245.0, -260.0)
	marker.home_position = marker.global_position
	game._select_player(manual)
	game.ball.attach_to(owner)
	var plan: Dictionary = game._ai_xi_lane_assignment(presser, cover, 0)
	assert(plan.get("marker") == marker and plan.get("receiver") == receiver)
	var target: Vector2 = plan["target"]
	assert(target.is_equal_approx(owner.global_position.lerp(receiver.global_position, 0.64) + Vector2(-18.0, 0.0)))
	game._select_player(marker)
	assert(game._ai_xi_lane_assignment(presser, cover, 0).get("marker") != marker)
	game._select_player(manual)
	marker.xi_collision_down_seconds = 0.5
	assert(game._ai_xi_lane_assignment(presser, cover, 0).get("marker") != marker)
	marker.xi_collision_down_seconds = 0.0
	assert(game._ai_primary_presser(0) == presser)
	assert(game._ai_secondary_presser(0, presser) == cover)
	var before: Vector2 = marker.global_position
	var manual_before: Vector2 = manual.global_position
	game.ai_next_decision[int(owner.get_instance_id())] = game.match_seconds + 10.0
	await physics_frame
	game._update_ai(1.0 / 60.0)
	assert(marker.ai_target.distance_to(target) < 0.1)
	assert(marker.global_position.distance_to(before) < 15.0)
	assert(manual.global_position.is_equal_approx(manual_before) and game.controlled == manual)
	game._set_quick_difficulty("easy")
	assert(game._ai_xi_lane_assignment(presser, cover, 0).is_empty())
	print("FOOTBALL_XI_HUMAN_LANE_GUARD_OK mirrored=true real_ai=true controlled_excluded=true fallen_excluded=true")
	# A primary teammate must contain instead of wasting the tackle
	# animation and recovery at a distance outside the real hitbox.
	game._set_quick_difficulty("normal")
	presser.global_position = owner.global_position + Vector2(-82.0, 0.0)
	presser.velocity = Vector2.RIGHT * 150.0
	presser.tackle_cooldown_seconds = 0.0
	presser.tackle_recovery_seconds = 0.0
	presser.tackle_active_seconds = 0.0
	presser.action_lock_seconds = 0.0
	presser.contact_stun_seconds = 0.0
	assert(game._ai_primary_presser(0) == presser)
	assert(not game._ai_xi_tackle_commit_ready(presser, owner, false))
	game._update_ai(0.0)
	assert(not presser.tackle_active() and presser.tackle_cooldown_seconds == 0.0)
	assert(game.ball.carrier == owner and game.controlled == manual)
	presser.global_position = owner.global_position + Vector2(-32.0, 0.0)
	presser.velocity = Vector2.RIGHT * 150.0
	assert(game._ai_xi_tackle_commit_ready(presser, owner, false))
	presser.velocity = Vector2.LEFT * 150.0
	assert(not game._ai_xi_tackle_commit_ready(presser, owner, false))
	presser.velocity = Vector2.RIGHT * 150.0
	presser.tackle_cooldown_seconds = 0.5
	assert(not game._ai_xi_tackle_commit_ready(presser, owner, false))
	presser.tackle_cooldown_seconds = 0.0
	game._set_quick_difficulty("easy")
	assert(game._ai_xi_tackle_commit_ready(presser, owner, false))
	print("FOOTBALL_XI_SHARED_PRIMARY_CONTAIN_OK no_wasted_tackle=true legal_contact=true wrong_heading=false cooldown=false manual_unchanged=true")
	# The second defender now uses the same Hard/Expert opportunity
	# gate and clean physical hitbox as the opposing team's backup.
	owner.velocity = Vector2.ZERO
	owner.dribble_burst_seconds = 0.0
	owner.xi_cut_exit_run_seconds = 0.0
	owner.xi_feint_exit_run_seconds = 0.0
	cover.global_position = owner.global_position + Vector2(-32.0, 0.0)
	cover.velocity = Vector2.RIGHT * 150.0
	cover.tackle_cooldown_seconds = 0.0
	cover.tackle_recovery_seconds = 0.0
	cover.tackle_active_seconds = 0.0
	cover.action_lock_seconds = 0.0
	cover.contact_stun_seconds = 0.0
	game.ball.attach_to(owner)
	game._set_quick_difficulty("normal")
	assert(not game._ai_cpu_second_press_active(cover, owner.global_position))
	assert(not game._ai_xi_tackle_commit_ready(cover, owner, true))
	game._set_quick_difficulty("hard")
	assert(game._ai_cpu_second_press_active(cover, owner.global_position))
	assert(game._ai_xi_tackle_commit_ready(cover, owner, true))
	cover.global_position = owner.global_position + Vector2(-82.0, 0.0)
	assert(not game._ai_xi_tackle_commit_ready(cover, owner, true))
	cover.global_position = owner.global_position + Vector2(-32.0, 0.0)
	cover.velocity = Vector2.LEFT * 150.0
	assert(not game._ai_xi_tackle_commit_ready(cover, owner, true))
	cover.velocity = Vector2.RIGHT * 150.0
	cover.tackle_cooldown_seconds = 0.5
	assert(not game._ai_xi_tackle_commit_ready(cover, owner, true))
	cover.tackle_cooldown_seconds = 0.0
	# Keep the first presser closer but in recovery, so the second
	# must make its own decision on a real uncontested clean contact.
	presser.global_position = owner.global_position + Vector2(0.0, 20.0)
	presser.tackle_cooldown_seconds = 0.5
	assert(game._ai_primary_presser(0) == presser)
	assert(game._ai_secondary_presser(0, presser) == cover)
	game.ai_next_decision[int(owner.get_instance_id())] = game.match_seconds + 10.0
	game._update_ai(0.0)
	assert(cover.tackle_active(), "Autonomous teammate cover must commit a legal tackle")
	assert(game.controlled == manual)
	print("FOOTBALL_XI_HUMAN_SECOND_PRESS_OK hard=true normal_contains=true clean_only=true real_ai=true")
	game.queue_free()


# Paired real actor target reads and the actual AI decision scheduler.
# Existing rosters remain neutral until an explicit vision rating is supplied.
func _vision_tactical_read(packed: PackedScene) -> void:
	var game = packed.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	assert(Footballer.validated_vision(1) == 1)
	assert(Footballer.validated_vision(99) == 99)
	assert(Footballer.validated_vision(100) == 75)
	assert(Footballer.validated_vision(32.5) == 75)
	assert(Footballer.validated_vision("90") == 75)
	var scouting = preload("res://scripts/football_match_scouting.gd")
	var roster := JSON.parse_string(FileAccess.get_file_as_string(scouting.ROSTER_PATH)) as Dictionary
	var expected_ids: Dictionary = {}
	for club in roster["clubs"]:
		for profile in roster["clubs"][club] + roster["eleven"][club]["extraPlayers"]:
			var identity := String(profile["id"])
			expected_ids[identity] = true
			assert(scouting.BASE_VISION_BY_PLAYER_ID.has(identity))
			assert(Footballer.validated_vision(scouting.BASE_VISION_BY_PLAYER_ID[identity]) == scouting.BASE_VISION_BY_PLAYER_ID[identity])
	assert(expected_ids.size() == 72 and scouting.BASE_VISION_BY_PLAYER_ID.size() == 72)
	for club in range(2):
		var ratings: Dictionary = {}
		for slot in range(11):
			var profile: Dictionary = scouting.starter(club, slot, 11)
			var actor: Footballer = game.teams[club][slot]
			assert(actor.scouting_vision == scouting.BASE_VISION_BY_PLAYER_ID[actor.scouting_player_id])
			assert(profile["scouting"]["vision"] == actor.scouting_vision)
			ratings[actor.scouting_vision] = true
		assert(ratings.size() >= 6)
		var five: Dictionary = scouting.starter(club, 2, 5)
		assert(five["scouting"]["vision"] == scouting.BASE_VISION_BY_PLAYER_ID[five["id"]])
		five["scouting"]["vision"] = -1
		assert(scouting.starter(club, 2, 5)["scouting"]["vision"] != -1)
	for club in range(2):
		var low: Footballer = game.teams[club][5]
		var high: Footballer = game.teams[club][6]
		assert(low.scouting_vision != high.scouting_vision)
		assert(low.scouting_vision >= 1 and low.scouting_vision <= 99)
		assert(high.scouting_vision >= 1 and high.scouting_vision <= 99)
		low.scouting_vision = 20
		high.scouting_vision = 95
		var centre: Vector2 = game.match_pitch.get_center()
		var next_target: Vector2 = centre + Vector2(220.0, 0.0)
		assert(low.xi_vision_read_target(centre, 0.0, true, 123) == centre)
		assert(high.xi_vision_read_target(centre, 0.0, true, 123) == centre)
		assert(low.xi_vision_read_target(next_target, 1.0 / 60.0, true, 123) == centre)
		assert(high.xi_vision_read_target(next_target, 1.0 / 60.0, true, 123) == next_target)
		for tick in range(16):
			low.xi_vision_read_target(next_target, 1.0 / 60.0, true, 123)
		assert(low.xi_vision_read_target(next_target, 0.0, true, 123) == next_target)
		assert(low.xi_vision_read_target(centre, 0.0, true, 456) == centre)
		assert(low.xi_vision_read_target(next_target, 0.0, false, 456) == next_target)
		# Scheduler is shared by the two autonomous teams; time differences
		# originate from vision, not pace or different ball physics.
		game._select_player(game.teams[0][10])
		game.ai_next_decision.clear()
		assert(game._ai_decision_ready(low))
		assert(game._ai_decision_ready(high))
		var low_due: float = game.ai_next_decision[low.get_instance_id()]
		var high_due: float = game.ai_next_decision[high.get_instance_id()]
		assert(low_due > high_due)
		assert(is_equal_approx(low_due - game.match_seconds, game._ai_adaptive_decision_interval() * low.vision_decision_multiplier()))
		low.scouting_vision = 75
		assert(is_equal_approx(low.vision_decision_multiplier(), 1.0))
		assert(low.xi_vision_read_target(centre, 0.0, true, 789) == centre)
	# Same actor, same observed space, identical pace: vision alone
	# determines whether the leading outlet commits the sprint.
	game.kickoff_active = false
	game.goal_restart_active = false
	game.set_piece_active = false
	for club in range(2):
		var sign_x := 1.0 if club == 0 else -1.0
		var owner: Footballer = game.teams[club][10]
		var runner: Footballer = game.teams[club][8]
		var recycle: Footballer = game.teams[club][6]
		var marker: Footballer = game.teams[1 - club][4]
		var centre: Vector2 = game.match_pitch.get_center()
		for team in game.teams:
			for actor: Footballer in team:
				actor.global_position = centre + Vector2(0, -420.0)
				actor.velocity = Vector2.ZERO
		owner.global_position = centre
		runner.global_position = centre + Vector2(80.0 * sign_x, 200.0)
		marker.global_position = runner.global_position + Vector2(-85.0 * sign_x, 80.0)
		game._select_player(owner if club == 0 else game.teams[0][10])
		game.ball.attach_to(owner)
		if club == 0:
			game.ai_xi_human_support_slots = [runner, recycle]
		else:
			game.ai_xi_support_rank_slots = [runner, recycle]
		var destination := centre + Vector2(330.0 * sign_x, 200.0)
		runner.scouting_vision = 60
		assert(not game._ai_xi_vision_support_run(runner, destination))
		runner.scouting_vision = 95
		runner.stamina = runner.STAMINA_MAX
		assert(game._ai_xi_vision_support_run(runner, destination), "Skilled lead must see an open forward escape")
		# A shallow support does not trigger a sprint by itself. A skilled
		# runner can seek the next real receiving space on both flanks.
		var shallow := centre + Vector2(130.0 * sign_x, 200.0)
		assert(not game._ai_xi_vision_support_run(runner, shallow))
		var deeper: Vector2 = game._ai_xi_vision_run_destination(runner, shallow)
		assert(deeper == shallow + Vector2(120.0 * sign_x, 0.0))
		assert(game._ai_xi_vision_support_run(runner, deeper))
		# Arrival is not a new sprint. Preserve the open target rather
		# than oscillating between the old triangle and deeper space.
		var original_runner_position: Vector2 = runner.global_position
		runner.global_position = deeper - Vector2(35.0 * sign_x, 0)
		assert(not game._ai_xi_vision_support_run(runner, deeper))
		assert(game._ai_xi_vision_run_destination(runner, shallow) == deeper, "Keep a valid receiving destination when approaching it")
		runner.global_position = deeper
		assert(game._ai_xi_vision_run_destination(runner, shallow) == deeper, "Hold the receiving space after arrival")
		recycle.global_position = deeper
		assert(game._ai_xi_vision_run_destination(runner, shallow) != deeper, "Release a blocked commitment immediately")
		recycle.global_position = centre + Vector2(0, -420.0)
		runner.global_position = original_runner_position
		assert(game._ai_xi_vision_run_destination(runner, destination) == destination)
		assert(game._ai_xi_vision_run_destination(recycle, shallow) == shallow)
		# A teammate can occupy the deep target or cross the running path.
		# Reject both cases, even when the opponent's lane is clear.
		recycle.global_position = deeper
		assert(not game._ai_xi_vision_support_run(runner, deeper), "Do not sprint into an occupied teammate destination")
		assert(game._ai_xi_vision_run_destination(runner, shallow) != deeper)
		recycle.global_position = runner.global_position.lerp(destination, 0.5)
		assert(not game._ai_xi_vision_support_run(runner, destination), "Do not sprint through a teammate")
		recycle.global_position = centre + Vector2(0, -420.0)
		assert(game._ai_xi_vision_support_run(runner, destination))
		runner.scouting_vision = 60
		assert(game._ai_xi_vision_run_destination(runner, shallow) == shallow)
		runner.scouting_vision = 95
		runner.stamina = 10.0
		assert(game._ai_xi_vision_run_destination(runner, shallow) == shallow)
		runner.stamina = runner.STAMINA_MAX
		assert(not game._ai_xi_vision_support_run(recycle, destination))
		runner.stamina = 10.0
		assert(not game._ai_xi_vision_support_run(runner, destination))
		runner.stamina = runner.STAMINA_MAX
		marker.global_position = destination
		assert(not game._ai_xi_vision_support_run(runner, destination), "Vision cannot sprint into a marked target")
		marker.global_position = runner.global_position + Vector2(-85.0 * sign_x, 80.0)
		assert(game._ai_xi_vision_run_destination(runner, shallow) == deeper)
		game.ball.release(Vector2.ZERO, 0.0)
		assert(not game._ai_xi_vision_support_run(runner, destination))
		assert(game._ai_xi_vision_run_destination(runner, shallow) == shallow)
		assert(game.ai_xi_vision_run_memory.is_empty(), "Never preserve a deep target after possession loss")
	print("FOOTBALL_XI_VISION_OFFBALL_RUN_OK both_clubs=true open_space=true stamina=true possession_guard=true recycler_unchanged=true deeper_target=true teammate_spacing=true arrival_hold=true")
	print("FOOTBALL_XI_VISION_READ_OK clubs=2 identity_catalog=true neutral_fallback=true bounded=true critical_roles_unfiltered=true")
	game.queue_free()


# Contact used the default 5v5 clamp even in XI, relocating athletes
# from the extended strips back into the old pitch. Verify real contact
# on both teams, all four edges, both inward/outward directions and 5v5.
func _contact_active_pitch(packed: PackedScene) -> void:
	for size in [5, 11]:
		var game = packed.instantiate()
		game.match_team_size = size
		root.add_child(game)
		await process_frame
		await process_frame
		game.set_process(false)
		game.set_physics_process(false)
		var pitch: Rect2 = game.match_pitch
		var centre := pitch.get_center()
		var points: Array[Vector2] = [
			Vector2(pitch.position.x + 32.0, centre.y),
			Vector2(pitch.end.x - 32.0, centre.y),
			Vector2(centre.x, pitch.position.y + 32.0),
			Vector2(centre.x, pitch.end.y - 32.0),
		]
		var outward: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
		for club in range(2):
			var actor: Footballer = game.teams[club][1]
			for i in range(points.size()):
				for direction_sign in [-1.0, 1.0]:
					var push: Vector2 = outward[i] * direction_sign
					actor.global_position = points[i]
					var expected := ChessFootballMath.clamp_to_pitch(points[i] + push * 24.0, pitch)
					actor.receive_tackle_contact(push)
					assert(actor.global_position.is_equal_approx(expected))
					assert(actor.global_position.distance_to(points[i]) <= 24.01)
					assert(actor.contact_stun_seconds > 0.0)
		root.remove_child(game)
		game.queue_free()
		await process_frame
	print("FOOTBALL_CONTACT_ACTIVE_PITCH_OK sizes=2 clubs=2 edges=4 directions=2 max_push=24")


# Check the real local F2 sampler, not the selected-player-only reading.
# These deliberately injected positions are diagnostic test fixtures only.
func _all_actor_motion_probe(packed: PackedScene) -> void:
	var game = packed.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.kickoff_active = false
	game.goal_restart_active = false
	game.set_piece_active = false
	game.pause_menu_open = false
	var selected: Footballer = game.teams[0][10]
	var other: Footballer = game.teams[1][6]
	var next_selected: Footballer = game.teams[0][5]
	game._select_player(selected)
	game._toggle_performance_overlay()
	assert(game.performance_label.visible)
	assert(game.performance_actor_positions.size() == 22)
	# Inject monotonic timestamps only in this deterministic fixture.
	game._sample_performance_frame(1000000, 100)
	game._sample_performance_frame(1016000, 101)
	game._sample_performance_frame(1066000, 104)
	game._sample_performance_frame(1100000, 106)
	assert(game.performance_frame_samples == 3)
	assert(game.performance_frame_slow_count == 2)
	assert(is_equal_approx(game.performance_frame_max_ms, 50.0))
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	game._sample_performance_frame(10000000, 400)
	assert(game.performance_frame_samples == 3)
	game._sample_performance_frame(10016000, 401)
	assert(game.performance_frame_samples == 4)
	assert(game.performance_frame_slow_count == 2)
	assert(is_equal_approx(game.performance_frame_max_ms, 50.0))
	# The 50 ms interval had three physical ticks. Focus loss must not
	# make the skipped engine frames look like a huge catch-up burst.
	assert(game.performance_frame_peak_physics == 3)
	assert(game.performance_frame_max_physics == 3)
	assert(game.performance_frame_multi_physics == 2)
	assert(game.performance_frame_physics_samples == 4)
	other.global_position += Vector2(35.0, 0.0)
	game._sample_performance_motion()
	assert(is_equal_approx(game.performance_actor_max_step, 35.0))
	assert(game.performance_actor_large_steps == 0)
	assert(game.performance_actor_max_identity == "RIV %d" % other.shirt_number)
	assert(is_zero_approx(game.performance_motion_max_step))
	other.global_position += Vector2(95.0, 0.0)
	game._sample_performance_motion()
	assert(is_equal_approx(game.performance_actor_max_step, 95.0))
	assert(game.performance_actor_large_steps == 1)
	assert(is_zero_approx(game.performance_motion_max_step))
	game._select_player(next_selected)
	game._sample_performance_motion()
	assert(game.performance_motion_switches == 1)
	assert(game.performance_actor_large_steps == 1)
	game.set_piece_active = true
	other.global_position += Vector2(300.0, 0.0)
	game._sample_performance_motion()
	assert(game.performance_actor_positions.is_empty())
	game.set_piece_active = false
	game._sample_performance_motion()
	assert(game.performance_actor_large_steps == 1)
	assert(is_equal_approx(game.performance_actor_max_step, 95.0))
	# Coherent peak breakdown: all three phases must come from the same
	# slowest open-play tick. Do not mix independent stage maxima.
	game._record_performance_tick(1000, 3000, 4000, 9000, game.match_pitch.end.y - 20.0)
	game._record_performance_tick(10000, 16000, 16500, 17000, game.match_pitch.get_center().y)
	assert(game.performance_tick_samples == 2)
	assert(game.performance_tick_peak_usec == 8000)
	assert(game.performance_tick_peak_parts == Vector3i(2000, 1000, 5000))
	assert(game.performance_tick_peak_lane == "banda inferior")
	game._record_performance_tick(20000, 19000, 21000, 22000, game.match_pitch.position.y)
	game.set_piece_active = true
	game._record_performance_tick(30000, 40000, 50000, 60000, game.match_pitch.position.y)
	game.set_piece_active = false
	assert(game.performance_tick_samples == 2 and game.performance_tick_peak_usec == 8000)
	game._update_performance_overlay(1.0)
	assert(game.performance_label.text.contains("Pico tick 8.0 ms (banda inferior)"))
	assert(game.performance_label.text.contains("Ticks físicos/intervalo: pico 3 · máx 3 · múltiples 2/4"))
	assert(game.performance_frame_peak_phase == "juego abierto")
	assert(is_equal_approx(game.performance_frame_open_max_ms, 50.0))
	# Distinguish an interval crossing a restart from stable endpoints.
	# Keep the original overall peak and physics pairing, and never
	# attribute an endpoint transition to either state alone.
	game.set_piece_active = true
	game.set_piece_kind = "SAQUE DE BANDA"
	game._sample_performance_frame(10106000, 406)
	assert(game.performance_frame_peak_phase == "juego abierto → saque de banda")
	assert(is_equal_approx(game.performance_frame_transition_max_ms, 90.0))
	assert(game.performance_frame_peak_physics == 5)
	game._sample_performance_frame(10166000, 410)
	assert(is_equal_approx(game.performance_frame_restart_max_ms, 60.0))
	assert(is_equal_approx(game.performance_frame_open_max_ms, 50.0))
	game.set_piece_active = false
	game._sample_performance_frame(10186000, 411)
	game._sample_performance_frame(10256000, 415)
	assert(is_equal_approx(game.performance_frame_open_max_ms, 70.0))
	assert(is_equal_approx(game.performance_frame_max_ms, 90.0))
	game._update_performance_overlay(1.0)
	assert(game.performance_label.text.contains("Contexto pico: juego abierto → saque de banda"))
	game._toggle_performance_overlay()
	assert(game.performance_frame_previous_phase.is_empty() and game.performance_frame_peak_phase.is_empty())
	assert(is_zero_approx(game.performance_frame_open_max_ms))
	assert(is_zero_approx(game.performance_frame_restart_max_ms))
	assert(is_zero_approx(game.performance_frame_transition_max_ms))
	print("FOOTBALL_XI_FRAME_PHASE_OK endpoints=true peak_paired=true opt_in=true")
	assert(not game.performance_label.visible and game.performance_actor_positions.is_empty())
	assert(game.performance_actor_large_steps == 0)
	assert(game.performance_frame_samples == 0 and game.performance_frame_slow_count == 0)
	assert(game.performance_tick_samples == 0 and game.performance_tick_peak_usec == 0)
	game._record_performance_tick(1000, 2000, 3000, 4000, game.match_pitch.end.y)
	assert(game.performance_tick_samples == 0)
	print("FOOTBALL_XI_TICK_BREAKDOWN_OK same_tick=true opt_in=true restarts_excluded=true")
	assert(is_zero_approx(game.performance_frame_max_ms))
	game._sample_performance_frame(20000000)
	assert(game.performance_frame_previous_usec == -1)
	assert(game.performance_frame_previous_physics == -1)
	assert(game.performance_frame_peak_physics == -1 and game.performance_frame_physics_samples == 0)
	assert(game.performance_frame_max_physics == 0 and game.performance_frame_multi_physics == 0)
	print("FOOTBALL_XI_PHYSICS_BURST_OK paired=true focus_reset=true opt_in=true")
	print("FOOTBALL_XI_FRAME_INTERVAL_OK monotonic=true focus_reset=true opt_in=true")
	print("FOOTBALL_XI_LOCAL_ACTOR_PROBE_OK all=22 handoff_separate=true restart_excluded=true local_only=true")
	game.queue_free()
