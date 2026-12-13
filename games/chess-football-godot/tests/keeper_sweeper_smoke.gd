extends SceneTree

# XI sweeper-keeper decisions use the real match ball, claims and distribution.
func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	assert(packed != null)
	var game = packed.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	for _step in range(4):
		await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	assert(game.debug_team_counts() == [11, 11])
	game.kickoff_active = false
	game.goal_restart_active = false
	game.set_piece_active = false
	var ball: FootballBall = game.ball
	ball.set_process(false)
	ball.set_physics_process(false)
	var score_before: Array = game.score.duplicate()
	var time_before: float = game.match_seconds
	var controlled_before: Footballer = game.controlled
	for team_id in range(2):
		var goal := ChessFootballMath.goal_center(1 - team_id, game.match_pitch)
		var forward := 1.0 if team_id == 0 else -1.0
		var keeper: Footballer = game.teams[team_id][0]
		keeper.scouting_vision = 75
		keeper.action_lock_seconds = 0.0
		keeper.keeper_save_seconds = 0.0
		keeper.keeper_hold_seconds = 0.0
		keeper.global_position = goal + Vector2(forward * game.KEEPER_LINE_OFFSET, 0.0)
		keeper.velocity = Vector2.ZERO
		for club in range(2):
			for athlete: Footballer in game.teams[club]:
				if athlete.role != "keeper":
					athlete.global_position = game.match_pitch.get_center() + Vector2(
						float(athlete.squad_index) * 55.0, float(club) * 280.0
					)
		ball.release(Vector2.RIGHT, 0.0)
		ball.global_position = goal + Vector2(forward * (
			ChessFootballMath.penalty_area_depth(game.match_pitch) + 80.0
		), 0.0)
		ball.velocity = Vector2.ZERO
		ball.flight_height = 0.0
		var target: Variant = game._keeper_sweep_target(keeper)
		assert(target is Vector2 and target.distance_to(ball.global_position) < 1.0)
		assert(not game._in_penalty_area(1 - team_id, target))
		game._update_keeper_ai(keeper, 1.0 / 60.0)
		assert(keeper.velocity.x * forward > 0.0)
		var rival: Footballer = game.teams[1 - team_id][1]
		var rival_old := rival.global_position
		rival.global_position = ball.global_position + Vector2(10.0, 0.0)
		assert(game._keeper_sweep_target(keeper) == null)
		rival.global_position = rival_old
		var teammate: Footballer = game.teams[team_id][1]
		var teammate_old := teammate.global_position
		teammate.global_position = ball.global_position + Vector2(10.0, 0.0)
		assert(game._keeper_sweep_target(keeper) == null)
		teammate.global_position = teammate_old
		ball.velocity = Vector2(-forward * 850.0, 0.0)
		assert(game._keeper_sweep_target(keeper) == null)

		# Outside the area the keeper may win the ball with their feet, but
		# must never be granted the hands-only shot-stop path.
		keeper.global_position = ball.global_position
		assert(not game.debug_try_keeper_save(keeper))
		ball.velocity = Vector2.ZERO
		game._try_claim_loose_ball()
		assert(ball.carrier == keeper)
		if team_id == 0:
			assert(game.controlled == keeper, "Human XI foot reception must transfer control")
		teammate.global_position = keeper.global_position + Vector2(forward * 205.0, 0.0)
		var short_plan: Dictionary = game._keeper_distribution_plan(keeper, 0.0)
		assert(short_plan.get("kind") == "short" and short_plan.get("target") == teammate)
		if team_id == 0:
			# The full AI loop would immediately distribute to this safe
			# outlet if input ownership had not transferred.
			keeper.velocity = Vector2.ZERO
			var claim_start := keeper.global_position
			Input.action_press("move_up")
			for tick in range(8):
				# CharacterBody2D.move_and_slide uses the engine's frame
				# delta, not the argument passed to our movement helper.
				await physics_frame
				game._handle_human(1.0 / 60.0)
				game._update_ai(1.0 / 60.0)
				ball.tick_ball(1.0 / 60.0)
			Input.action_release("move_up")
			assert(game.controlled == keeper and ball.carrier == keeper)
			assert(keeper.global_position.y < claim_start.y - 1.0)
			# Return this fixture to its original AI distribution setup.
			keeper.global_position = claim_start
			keeper.velocity = Vector2.ZERO
			game._select_player(controlled_before)
			ball.attach_to(keeper)
		var slow_pass_speed := 0.0
		for passing in [50, 100]:
			keeper.scouting_passing = passing
			keeper.action_lock_seconds = 0.0
			ball.attach_to(keeper)
			game._update_keeper_ai(keeper, 1.0 / 60.0)
			assert(ball.carrier == null and keeper.visual.animation == &"pass")
			var pass_speed: float = ball.velocity.length()
			assert(is_equal_approx(pass_speed, game.KEEPER_SHORT_PASS_POWER * keeper.pass_power_multiplier()))
			if passing == 50:
				slow_pass_speed = pass_speed
			else:
				assert(pass_speed > slow_pass_speed)
		keeper.scouting_passing = 75
		teammate.global_position = teammate_old
		assert(game._keeper_distribution_plan(keeper, 0.0).get("kind") == "clear")
		ball.attach_to(keeper)
		keeper.action_lock_seconds = 0.0
		game._update_keeper_ai(keeper, 1.0 / 60.0)
		assert(ball.carrier == null and ball.velocity.x * forward > 0.0)
		assert(is_equal_approx(ball.velocity.length(), game.KEEPER_CLEAR_POWER))
		assert(keeper.visual.animation == &"shoot")

		# A clear passing lane is not sufficient while its receiver is
		# physically knocked down. The real distribution plan should pick
		# a standing outlet, recover the original option when eligible,
		# and clear if nobody can receive outside the area.
		var alternate: Footballer = game.teams[team_id][2]
		var alternate_old := alternate.global_position
		var old_down: float = teammate.xi_collision_down_seconds
		teammate.global_position = keeper.global_position + Vector2(forward * 205.0, 0.0)
		teammate.xi_collision_down_seconds = 0.5
		assert(game._keeper_safe_outlet(keeper) == null)
		assert(game._keeper_distribution_plan(keeper, 0.0).get("kind") == "clear")
		alternate.global_position = keeper.global_position + Vector2(forward * 180.0, -110.0)
		assert(game._keeper_safe_outlet(keeper) == alternate)
		var alternate_plan: Dictionary = game._keeper_distribution_plan(keeper, 0.0)
		assert(alternate_plan.get("kind") == "short" and alternate_plan.get("target") == alternate)
		alternate.global_position = alternate_old
		teammate.xi_collision_down_seconds = 0.0
		assert(game._keeper_safe_outlet(keeper) == teammate)
		teammate.xi_collision_down_seconds = old_down
		teammate.global_position = teammate_old

		# Long clearances must not use fallen teammates as directional targets.
		# First remove every available receiver, then recover a single distant
		# wide teammate who is beyond the short-pass range.
		var saved_down: Dictionary = {}
		for athlete: Footballer in game.teams[team_id]:
			if athlete.role == "keeper":
				continue
			saved_down[athlete] = athlete.xi_collision_down_seconds
			athlete.xi_collision_down_seconds = 0.5
		assert(is_zero_approx(game._keeper_clear_y_bias(keeper)))
		var neutral_plan: Dictionary = game._keeper_distribution_plan(keeper, 0.0)
		assert(neutral_plan.get("kind") == "clear")
		assert(is_zero_approx(float(neutral_plan.get("clear_y", 1.0))))
		ball.attach_to(keeper)
		keeper.action_lock_seconds = 0.0
		game._update_keeper_ai(keeper, 1.0 / 60.0)
		assert(ball.carrier == null and ball.velocity.x * forward > 0.0)
		assert(is_zero_approx(ball.velocity.y))
		assert(is_equal_approx(ball.velocity.length(), game.KEEPER_CLEAR_POWER))
		teammate.global_position = keeper.global_position + Vector2(
			forward * (game.KEEPER_SHORT_PASS_MAX_DISTANCE + 100.0), -300.0
		)
		teammate.xi_collision_down_seconds = 0.0
		var wide_plan: Dictionary = game._keeper_distribution_plan(keeper, 0.0)
		assert(wide_plan.get("kind") == "clear")
		assert(is_equal_approx(float(wide_plan.get("clear_y", 0.0)), -0.48))
		ball.attach_to(keeper)
		keeper.action_lock_seconds = 0.0
		game._update_keeper_ai(keeper, 1.0 / 60.0)
		assert(ball.carrier == null and ball.velocity.x * forward > 0.0)
		assert(ball.velocity.y < 0.0)
		assert(is_equal_approx(ball.velocity.length(), game.KEEPER_CLEAR_POWER))
		teammate.global_position = teammate_old
		for athlete: Footballer in saved_down.keys():
			athlete.xi_collision_down_seconds = float(saved_down[athlete])
		# An actual in-area save gives the human the ball. The rival
		# keeper remains autonomous.
		keeper.global_position = goal + Vector2(forward * game.KEEPER_LINE_OFFSET, 0.0)
		keeper.keeper_save_seconds = 0.0
		ball.release(Vector2.RIGHT, 0.0)
		ball.global_position = keeper.global_position + Vector2(0.0, 45.0)
		ball.velocity = Vector2(-forward * 650.0, 0.0)
		assert(game.debug_try_keeper_save(keeper))
		assert(ball.carrier == keeper)
		if team_id == 0:
			assert(game.controlled == keeper, "Human XI save must transfer control")
			if keeper.keeper_dive_recovery_active():
				assert(game.contextual_help_text() == "PORTERO · recuperándose de la parada")
				assert(game.contextual_help_text(true) == game.contextual_help_text())
			# Let the genuine save recovery finish before testing movement.
			keeper._process(2.0)
			keeper.velocity = Vector2.ZERO
			var save_start := keeper.global_position
			assert("Space pase" in game.contextual_help_text())
			assert("compañero: pase" in game.contextual_help_text(true))
			Input.action_press("move_right")
			for tick in range(8):
				# CharacterBody2D.move_and_slide uses the engine's frame
				# delta, not the argument passed to our movement helper.
				await physics_frame
				game._handle_human(1.0 / 60.0)
				game._update_ai(1.0 / 60.0)
				ball.tick_ball(1.0 / 60.0)
			Input.action_release("move_right")
			assert(game.controlled == keeper and ball.carrier == keeper)
			assert(keeper.global_position.x > save_start.x + 1.0)
			# Isolate a reachable outlet on the actual launch ray. No
			# synthetic receiver assignment or ball teleport after release.
			for club in range(2):
				for athlete: Footballer in game.teams[club]:
					if athlete != keeper:
						athlete.global_position = game.match_pitch.get_center() + Vector2(
							float(athlete.squad_index) * 55.0, float(club) * 280.0 + 500.0
						)
			keeper.velocity = Vector2.ZERO
			ball.tick_ball(1.0 / 60.0)
			teammate.global_position = ball.global_position + Vector2(150.0, 0.0)
			teammate.velocity = Vector2.ZERO
			# No automatic distribution: the real Space input decides when
			# the ball leaves the keeper. The regular pass handoff follows.
			Input.action_press("pass_ball")
			game._handle_human(0.10)
			assert(game.pass_charging and ball.carrier == keeper)
			assert("suelta Space" in game.contextual_help_text())
			Input.action_release("pass_ball")
			game._handle_human(1.0 / 60.0)
			assert(ball.carrier == null)
			assert(game.pending_human_pass_receiver == teammate,
				"Keeper must use the real targeted pass handoff")
			assert(game.xi_one_two_passer == null,
				"Keeper distribution must not prime a wall return")
			game._restore_outfield_control_after_keeper_release()
			assert(game.controlled == keeper,
				"Do not preempt the intended receiver with an unrelated outfielder")
			var handed_off := false
			for tick in range(120):
				ball.tick_ball(1.0 / 60.0)
				game._try_claim_loose_ball()
				game._maybe_select_pass_receiver()
				if game.controlled == teammate:
					handed_off = true
					break
			assert(handed_off, "A physical keeper pass must hand control to its receiver")
			# Independently verify fallback and manual selection semantics.
			game._select_player(keeper)
			ball.release(Vector2.RIGHT, 0.0)
			game._restore_outfield_control_after_keeper_release()
			assert(game.controlled != keeper and game.controlled.role != "keeper")
			assert(game.mobile_activate_teammate(keeper))
			game._restore_outfield_control_after_keeper_release()
			assert(game.controlled == keeper, "Explicit touch selection stays manual without possession")
			assert(not "Space pase" in game.contextual_help_text())
			assert("toca compañero para cambiar" in game.contextual_help_text(true))
			game._select_player(controlled_before)
		else:
			assert(game.controlled == controlled_before)
		ball.release(Vector2.RIGHT, 0.0)
		keeper.keeper_save_seconds = 0.0
		keeper.keeper_hold_seconds = 0.0
		keeper.action_lock_seconds = 0.0
	assert(game.score == score_before and game.match_seconds == time_before)
	print("FOOTBALL_XI_KEEPER_CLEAR_OUTLET_OK clubs=2 neutral=true recovered_wide=true power_unchanged=true")
	print("FOOTBALL_XI_KEEPER_OUTLET_READY_OK clubs=2 fallen_excluded=true alternate=true recovered=true")
	print("FOOTBALL_XI_KEEPER_SWEEPER_OK clubs=2 claim=feet save=area pass=short clear=outside human=possession_control")
	quit(0)
