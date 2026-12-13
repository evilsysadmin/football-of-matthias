extends SceneTree

# 11v11 real ball-out and restart contracts on the 4,000 x 2,600 pitch.
# The default public 5v5 rules remain unchanged.
const Formation = preload("res://scripts/football_match_formation.gd")
const FIVE := ChessFootballMath.PITCH_RECT
const XI := Formation.ELEVEN_PITCH_RECT

func _deliver(game: Node, last_team: int, point: Vector2) -> void:
	game.kickoff_active = false
	game.goal_restart_active = false
	game.set_piece_active = false
	game.set_piece_player = null
	game.ball.attach_to(game.teams[last_team][1])
	game.ball.release(Vector2.RIGHT, 540.0)
	game.ball.global_position = point
	game.ball.flight_height = 0.0
	game._check_ball_out()

func _verify_spread(game: Node) -> void:
	for team_id in range(2):
		var positions: Array[Vector2] = []
		for player in game.teams[team_id]:
			var thrower_outside: bool = game.set_piece_kind == "SAQUE DE BANDA" and game.set_piece_player == player and game.xi_throw_phase in ["collect", "pickup", "carry", "ready", "windup"]
			assert(XI.has_point(player.global_position) or thrower_outside, "%s team=%d slot=%d pos=%s" % [game.set_piece_kind, team_id, player.squad_index, player.global_position])
			if player.sent_off:
				continue
			for other in positions:
				assert(player.global_position.distance_to(other) >= 28.0,
					"Two XI teammates overlap during a restart")
			positions.append(player.global_position)

func _verify_available_throw_taker(game: Node) -> void:
	for club in range(2):
		var spot := Vector2(XI.get_center().x, XI.position.y + game.RESTART_TOUCHLINE_INSET)
		var nearest: Footballer = game.teams[club][1]
		var available: Footballer = game.teams[club][2]
		var saved_down: Dictionary = {}
		for athlete: Footballer in game.teams[club]:
			if athlete.role == "keeper":
				continue
			saved_down[athlete] = athlete.xi_collision_down_seconds
			athlete.xi_collision_down_seconds = 0.5
			athlete.global_position = XI.get_center()
		nearest.global_position = spot
		available.global_position = spot + Vector2(180.0, 100.0)
		available.xi_collision_down_seconds = 0.0
		assert(game._nearest_outfield_player_to_point(club, spot) == nearest)
		assert(game._nearest_outfield_player_to_point(club, spot, true) == available)
		_deliver(game, 1 - club, Vector2(spot.x, XI.position.y - 32.0))
		assert(game.set_piece_kind == "SAQUE DE BANDA" and game.set_piece_team_id == club)
		assert(game.set_piece_player == available and game.xi_throw_phase == "collect")
		assert(game.ball.carrier == null)
		# All-down emergency still selects the nearest outfielder instead
		# of leaving a null restarter. Do not clear anyone's fall timer.
		for athlete: Footballer in saved_down.keys():
			athlete.xi_collision_down_seconds = 0.5
			athlete.global_position = XI.get_center()
		nearest.global_position = spot
		assert(game._nearest_outfield_player_to_point(club, spot, true) == null)
		_deliver(game, 1 - club, Vector2(spot.x, XI.position.y - 32.0))
		assert(game.set_piece_player == nearest and game.xi_throw_phase == "collect")
		assert(is_equal_approx(nearest.xi_collision_down_seconds, 0.5))
		for athlete: Footballer in saved_down.keys():
			athlete.xi_collision_down_seconds = float(saved_down[athlete])
	print("FOOTBALL_XI_THROW_TAKER_READY_OK clubs=2 fallback=true")


func _verify_standing_throw_support(game: Node) -> void:
	for club in range(2):
		for side in [-1.0, 1.0]:
			var spot := Vector2(XI.get_center().x, XI.get_center().y + side * (XI.size.y * 0.5 - game.RESTART_TOUCHLINE_INSET))
			var taker: Footballer = game.teams[club][1]
			var outlet: Footballer = game.teams[club][2]
			var saved_down: Dictionary = {}
			for athlete: Footballer in game.teams[club]:
				if athlete.role == "keeper":
					continue
				saved_down[athlete] = athlete.xi_collision_down_seconds
				athlete.xi_collision_down_seconds = 0.5
				athlete.global_position = XI.get_center()
			taker.xi_collision_down_seconds = 0.0
			taker.global_position = spot
			outlet.xi_collision_down_seconds = 0.0
			var direction := 1.0 if club == 0 else -1.0
			var expected := spot + Vector2(-130.0 * direction, -155.0 * side)
			_deliver(game, 1 - club, Vector2(spot.x, XI.get_center().y + side * (XI.size.y * 0.5 + 32.0)))
			assert(game.set_piece_player == taker)
			assert(outlet.global_position.is_equal_approx(expected),
				"The only available outlet must occupy the first short throw slot")
			for athlete: Footballer in saved_down.keys():
				if athlete != outlet and athlete != taker:
					assert(athlete.global_position.is_equal_approx(ChessFootballMath.clamp_to_pitch(athlete.home_position, XI)))
					assert(is_equal_approx(athlete.xi_collision_down_seconds, 0.5))
				athlete.xi_collision_down_seconds = float(saved_down[athlete])
	print("FOOTBALL_XI_THROW_SUPPORT_READY_OK clubs=2 touchlines=2")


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
	assert(game.match_pitch == XI)
	assert(game.debug_team_counts() == [11, 11])
	assert(XI.get_center() == FIVE.get_center())
	# Crossing an OLD five-a-side line is still inside the expanded pitch.
	_deliver(game, 1, Vector2(XI.get_center().x, FIVE.position.y - 30.0))
	assert(not game.set_piece_active)
	_deliver(game, 0, Vector2(XI.get_center().x, FIVE.end.y + 30.0))
	assert(not game.set_piece_active)
	_deliver(game, 1, Vector2(FIVE.end.x + 30.0, XI.get_center().y + 450.0))
	assert(not game.set_piece_active)
	_deliver(game, 0, Vector2(FIVE.position.x - 30.0, XI.get_center().y - 450.0))
	assert(not game.set_piece_active)
	# Touchline on either side; the OTHER team takes the throw.
	_deliver(game, 1, Vector2(XI.get_center().x - 220.0, XI.position.y - 32.0))
	assert(game.set_piece_kind == "SAQUE DE BANDA" and game.set_piece_team_id == 0)
	assert(is_equal_approx(game.set_piece_spot.y, XI.position.y + game.RESTART_TOUCHLINE_INSET))
	assert(game.ball.carrier == null and game.xi_throw_phase == "collect")
	var presenter: ChessFootball3DPresenter = game.presentation_3d
	var candidate := Image.create(1024, 144, false, Image.FORMAT_RGBA8)
	candidate.fill(Color.TRANSPARENT)
	for i in range(8):
		candidate.fill_rect(Rect2i(i * 128 + 38, 40, 52, 94), Color.WHITE)
	var throw_frames := ChessFootballThrowInR2.frames_from_image(candidate)
	assert(throw_frames.size() == 8)
	assert(ChessFootballSpriteBank.frame_bottom(throw_frames[0]) == 132.0)
	for team_id in range(2):
		assert(ChessFootballR2AtlasLoader.valid_metadata(ChessFootballThrowInR2.metadata(team_id), ChessFootballThrowInR2.ROOT))
		presenter._apply_verified_throw_in_frames(throw_frames, team_id)
	assert(ChessFootballThrowInR2.phase_frame("ready", 0.0, Vector2.UP) == -1)
	assert(ChessFootballThrowInR2.phase_frame("windup", 0.9, Vector2.DOWN) == 5)
	var exit_point: Vector2 = Vector2(XI.get_center().x - 220.0, XI.position.y - 32.0)
	assert(game.ball.global_position == exit_point)
	var thrower: Footballer = game.set_piece_player
	assert(thrower.team_id == 0 and not game.human_set_piece_available())
	var collection_start: Vector2 = thrower.global_position
	game._update_set_piece(1.0 / 60.0)
	assert(thrower.global_position.distance_to(collection_start) <= game.XI_THROW_COLLECT_SPEED / 60.0 + 0.01)
	assert(game.ball.global_position == exit_point)
	assert(not game._release_outfield_set_piece())
	var nearby := 0
	for teammate in game.teams[0]:
		if teammate != game.set_piece_player and teammate.role != "keeper":
			if teammate.global_position.distance_to(game.set_piece_spot) < 425.0:
				nearby += 1
	assert(nearby >= 2)
	# Exercise the exact pickup phase before the dead-ball return walk.
	for step in range(600):
		if game.xi_throw_phase != "collect":
			break
		game._update_set_piece(1.0 / 60.0)
	assert(game.xi_throw_phase == "pickup")
	assert(game.ball.carrier == thrower and game.ball.global_position == exit_point)
	assert(thrower.global_position == exit_point and thrower.velocity == Vector2.ZERO)
	presenter.sync_presentation(0.0, "broadcast")
	var throw_sprite: AnimatedSprite3D = presenter.player_sprites[thrower.get_instance_id()]
	assert(throw_sprite.animation == ChessFootballThrowInR2.ANIMATION and throw_sprite.frame == 1)
	assert(not presenter.ball_node.visible and not presenter.ball_shadow.visible)
	var pickup_position: Vector2 = thrower.global_position
	game._update_set_piece(game.XI_THROW_PICKUP_SECONDS * 0.5)
	assert(game.xi_throw_phase == "pickup")
	assert(thrower.global_position == pickup_position and thrower.velocity == Vector2.ZERO)
	assert(is_equal_approx(game.ball.flight_height, game.XI_THROW_HOLD_HEIGHT * 0.5))
	assert(not game._release_outfield_set_piece())
	game._update_set_piece(game.XI_THROW_PICKUP_SECONDS)
	assert(game.xi_throw_phase == "carry")
	assert(thrower.global_position == pickup_position)
	assert(game.ball.flight_height == game.XI_THROW_HOLD_HEIGHT)
	game._update_set_piece(1.0 / 60.0)
	assert(thrower.global_position.distance_to(pickup_position) <= game.XI_THROW_COLLECT_SPEED / 60.0 + 0.01)
	assert(game.ball.flight_height == game.XI_THROW_HOLD_HEIGHT)
	assert(thrower.velocity.length_squared() > 0.0 and game.ball.carrier == thrower)
	var hand_carry_rotation: Quaternion = presenter.ball_node.quaternion
	var hand_carry_ball_position: Vector2 = game.ball.global_position
	presenter._sync_ball_visual_roll(0.10)
	assert(presenter.ball_node.quaternion.is_equal_approx(hand_carry_rotation))
	assert(game.ball.global_position == hand_carry_ball_position)
	assert(game.ball.carrier == thrower and game.ball.flight_height == game.XI_THROW_HOLD_HEIGHT)
	print("FOOTBALL_XI_THROW_HAND_CARRY_SPIN_OK")
	print("FOOTBALL_XI_STATIONARY_THROW_PICKUP_OK grounded_contact=true distinct_carry=true")
	game.debug_force_set_piece_ready()
	assert(game.human_set_piece_available())
	assert(game.ball.carrier == thrower and game.ball.flight_height == game.XI_THROW_HOLD_HEIGHT)
	assert(thrower.global_position.y < XI.position.y)
	_verify_spread(game)
	var release_before: int = game.xi_throw_release_serial
	assert(game._release_outfield_set_piece(null, Vector2.DOWN))
	assert(game.xi_throw_release_serial == release_before)
	assert(game.xi_throw_phase == "windup" and game.ball.carrier == thrower)
	assert(not game.human_set_piece_available() and not game._release_outfield_set_piece())
	presenter.sync_presentation(0.0, "broadcast")
	assert(throw_sprite.frame == 4 and not presenter.ball_node.visible)
	game._update_set_piece(game.XI_THROW_WINDUP_SECONDS * 0.5)
	assert(game.ball.carrier == thrower and game.ball.flight_height > game.XI_THROW_HOLD_HEIGHT)
	game._update_set_piece(game.XI_THROW_WINDUP_SECONDS)
	assert(game.ball.carrier == null and not game.set_piece_active)
	assert(game.ball.global_position.y == XI.position.y)
	assert(game.ball.flight_height == game.XI_THROW_RELEASE_HEIGHT and game.ball.velocity.y > 0.0)
	assert(thrower.visual.animation != &"pass")
	assert(game.xi_throw_release_serial == release_before + 1)
	assert(game.xi_throw_released_player == thrower)
	presenter.sync_presentation(0.0, "broadcast")
	assert(presenter.ball_node.visible and presenter.ball_shadow.visible)
	assert(throw_sprite.animation == ChessFootballThrowInR2.ANIMATION and throw_sprite.frame == 6)
	presenter.sync_presentation(0.10, "broadcast")
	assert(throw_sprite.animation == ChessFootballThrowInR2.ANIMATION and throw_sprite.frame == 7)
	assert(presenter.ball_node.visible and presenter.ball_shadow.visible)
	presenter.sync_presentation(0.10, "broadcast")
	assert(throw_sprite.animation != ChessFootballThrowInR2.ANIMATION)
	assert(game.xi_throw_release_serial == release_before + 1)
	print("FOOTBALL_XI_THROW_R2_HAND_POSES_OK")
	_deliver(game, 0, Vector2(XI.get_center().x + 300.0, XI.end.y + 32.0))
	assert(game.set_piece_kind == "SAQUE DE BANDA" and game.set_piece_team_id == 1)
	assert(is_equal_approx(game.set_piece_spot.y, XI.end.y - game.RESTART_TOUCHLINE_INSET))
	assert(game.ball.carrier == null and game.ball.global_position.y > XI.end.y)
	var rival_thrower: Footballer = game.set_piece_player
	game.debug_force_set_piece_ready()
	assert(not game.set_piece_active and game.ball.carrier == null)
	assert(game.ball.global_position.y == XI.end.y and game.ball.velocity.y < 0.0)
	assert(game.ball.flight_height == game.XI_THROW_RELEASE_HEIGHT and rival_thrower.visual.animation != &"pass")
	assert(game.ball.last_touch_team_id == 1)
	print("FOOTBALL_XI_THROW_SEQUENCE_OK both_sides=true bounded_collection=true elevated_release=true no_foot_kick=true")
	# Explicit receiver throws: compare physical first landing, not just
	# a helper return. Mirror both touchlines and test short/long options.
	for side in [-1.0, 1.0]:
		for distance in [180.0, 310.0]:
			var inward := Vector2(0.0, -side)
			var line := XI.get_center() + Vector2(0.0, side * XI.size.y * 0.5)
			_deliver(game, 1, line - inward * 32.0)
			game.debug_force_set_piece_ready()
			assert(game.human_set_piece_available())
			var current_thrower: Footballer = game.set_piece_player
			var current_sprite: AnimatedSprite3D = presenter.player_sprites[current_thrower.get_instance_id()]
			presenter.sync_presentation(0.0, "broadcast")
			if side > 0.0:
				assert(current_sprite.animation != ChessFootballThrowInR2.ANIMATION)
				assert(presenter.ball_node.visible)
			var receipt_before: int = game.xi_throw_release_serial
			var recipient: Footballer = null
			for teammate in game.teams[0]:
				if teammate != game.set_piece_player and teammate.role != "keeper" and not teammate.sent_off:
					recipient = teammate
					break
			assert(recipient != null)
			recipient.global_position = line + Vector2(0.6, -side * 0.8) * distance
			# An explicit touch cannot commit a throw to a receiver who fell
			# during the dead ball. Keep the same ready throw and physical ball.
			recipient.xi_collision_down_seconds = 0.5
			assert(not game.mobile_begin_context_pass(recipient),
				"Touch must not offer an already fallen XI restart receiver")
			assert(game.set_piece_touch_target == null)
			assert(not game.mobile_release_context_pass())
			assert(not game._release_outfield_set_piece(recipient))
			assert(game.set_piece_active and game.xi_throw_phase == "ready")
			assert(game.ball.carrier == current_thrower)
			# The automatic choice must apply the same availability rule for
			# every outfield restart, with no target when everyone is down.
			var previous_down: Dictionary = {}
			for teammate: Footballer in game.teams[0]:
				if teammate == current_thrower or teammate.sent_off:
					continue
				previous_down[teammate] = teammate.xi_collision_down_seconds
				teammate.xi_collision_down_seconds = 0.5
			for kind in ["SAQUE DE BANDA", "CÓRNER", "SAQUE DE PUERTA", "FALTA"]:
				assert(game._restart_receiver(0, current_thrower, kind) == null)
			# Directional restarts use the uncharged target scorer. Check
			# availability independently of the charged-pass distance intent.
			var manual_direction := (recipient.global_position - current_thrower.global_position).normalized()
			assert(game._best_directional_pass_target(current_thrower, manual_direction) == null)
			recipient.xi_collision_down_seconds = 0.0
			assert(game._best_directional_pass_target(current_thrower, manual_direction) == recipient)
			for kind in ["SAQUE DE BANDA", "CÓRNER", "SAQUE DE PUERTA", "FALTA"]:
				assert(game._restart_receiver(0, current_thrower, kind) == recipient)
			for teammate: Footballer in previous_down.keys():
				teammate.xi_collision_down_seconds = float(previous_down[teammate])
			recipient.xi_collision_down_seconds = 0.0
			var target: Vector2 = recipient.global_position
			assert(game.mobile_begin_context_pass(recipient))
			# Revalidate after the gesture as well: availability can change
			# between touch-down and release.
			recipient.xi_collision_down_seconds = 0.5
			assert(not game.mobile_release_context_pass())
			assert(game.human_set_piece_available() and game.ball.carrier == current_thrower)
			assert(game.set_piece_touch_target == null)
			recipient.xi_collision_down_seconds = 0.0
			assert(game.mobile_begin_context_pass(recipient))
			assert(game.mobile_release_context_pass())
			assert(game.xi_throw_direction.is_equal_approx((target - line).normalized()))
			assert(is_equal_approx(game.xi_throw_power, game.xi_throw_power_for_distance(distance)))
			game._update_set_piece(game.XI_THROW_WINDUP_SECONDS + 0.01)
			assert(not game.set_piece_active and game.ball.carrier == null)
			assert(game.ball.global_position == line)
			assert(game.ball.velocity.normalized().is_equal_approx((target - line).normalized()))
			assert(game.xi_throw_release_serial == receipt_before + 1)
			# No render occurred during windup: the release receipt is sufficient.
			presenter.sync_presentation(0.0, "broadcast")
			assert(presenter.ball_node.visible)
			if side < 0.0:
				assert(current_sprite.animation == ChessFootballThrowInR2.ANIMATION and current_sprite.frame == 6)
			else:
				assert(current_sprite.animation != ChessFootballThrowInR2.ANIMATION)
			for flight_tick in range(90):
				game.ball.tick_ball(1.0 / 60.0)
				if game.ball.flight_height <= 0.0:
					break
			assert(game.ball.flight_height <= 0.0)
			assert(game.ball.global_position.distance_to(target) < 20.0)
	assert(game.xi_throw_power_for_distance(0.0) == game.XI_THROW_MIN_POWER)
	assert(game.xi_throw_power_for_distance(10000.0) == game.XI_THROW_MAX_POWER)
	print("FOOTBALL_XI_THROW_RANGE_OK physical_landing=true mirrored=true short_long=true bounded=true")
	# Exercise the actual directional throw with no eligible receiver.
	# An unavailable target must not alter manual aim, speed or ownership.
	for side in [-1.0, 1.0]:
		var inward := Vector2(0.0, -side)
		var line := XI.get_center() + Vector2(0.0, side * XI.size.y * 0.5)
		_deliver(game, 1, line - inward * 32.0)
		game.debug_force_set_piece_ready()
		assert(game.human_set_piece_available())
		var directional_thrower: Footballer = game.set_piece_player
		var previous_down: Dictionary = {}
		for teammate: Footballer in game.teams[0]:
			if teammate == directional_thrower or teammate.sent_off:
				continue
			previous_down[teammate] = teammate.xi_collision_down_seconds
			teammate.xi_collision_down_seconds = 0.5
		var controlled_before: Footballer = game.controlled
		var aim := Vector2(0.6, -side * 0.8)
		assert(game._release_outfield_set_piece(null, aim))
		assert(game.xi_throw_receiver == null)
		assert(game.xi_throw_direction.is_equal_approx(aim.normalized()))
		assert(is_equal_approx(game.xi_throw_power, game.RESTART_THROW_POWER))
		game._update_set_piece(game.XI_THROW_WINDUP_SECONDS + 0.01)
		assert(not game.set_piece_active and game.ball.carrier == null)
		assert(game.ball.velocity.normalized().is_equal_approx(aim.normalized()))
		assert(is_equal_approx(game.ball.velocity.length(), game.RESTART_THROW_POWER))
		assert(game.controlled == controlled_before)
		for teammate: Footballer in previous_down.keys():
			teammate.xi_collision_down_seconds = float(previous_down[teammate])
	print("FOOTBALL_XI_THROW_DIRECTIONAL_FALLBACK_OK mirrored=true manual_aim=true no_receiver=true")
	_verify_available_throw_taker(game)
	_verify_standing_throw_support(game)

	# Reproduce the previously intermittent out-of-bounds corner taker
	# with BOTH inherited facings at all four corners. Force only facing,
	# not the placement or ball anchor that the real restart computes.
	for club in range(2):
		for flank in [-1.0, 1.0]:
			for face_left in [false, true]:
				for athlete in game.teams[club]:
					if athlete.visual != null:
						athlete.visual.flip_h = face_left
					athlete.dribble_burst_seconds = 0.0
					athlete.velocity = Vector2.ZERO
				var goal_x: float = XI.end.x if club == 0 else XI.position.x
				var corner_y: float = XI.position.y + 55.0 if flank < 0.0 else XI.end.y - 55.0
				_deliver(game, 1 - club, Vector2(goal_x + (32.0 if club == 0 else -32.0), corner_y))
				assert(game.set_piece_kind == "CÓRNER")
				assert(XI.has_point(game.set_piece_player.global_position))
				assert(game.ball.global_position == game.set_piece_spot)
				_verify_spread(game)
	print("FOOTBALL_XI_CORNER_BOUNDARY_OK all_corners=true both_facings=true exact_ball_mark=true")
	# Right corner after defender touches; 11 starters must NOT collapse
	# onto the four 5v5 slots.
	_deliver(game, 1, Vector2(XI.end.x + 32.0, XI.position.y + 55.0))
	assert(game.set_piece_kind == "CÓRNER" and game.set_piece_team_id == 0)
	assert(is_equal_approx(game.set_piece_spot.x, XI.end.x - game.RESTART_GOAL_LINE_INSET))
	assert(game.ball.carrier.team_id == 0)
	_verify_spread(game)
	game.debug_force_set_piece_ready()
	assert(game.human_set_piece_available())
	assert(game._release_outfield_set_piece())
	assert(game.ball.vertical_velocity > 0.0)
	# Left corner after the opposing defender touches.
	_deliver(game, 0, Vector2(XI.position.x - 32.0, XI.end.y - 55.0))
	assert(game.set_piece_kind == "CÓRNER" and game.set_piece_team_id == 1)
	assert(is_equal_approx(game.set_piece_spot.x, XI.position.x + game.RESTART_GOAL_LINE_INSET))
	_verify_spread(game)
	game.debug_refresh_hud()
	assert(game.help_label.text == "CÓRNER RIVAL · espera la reanudación")
	game.debug_force_set_piece_ready()
	assert(not game.set_piece_active)
	# An attacking last touch produces a keeper goal kick.
	_deliver(game, 0, Vector2(XI.end.x + 32.0, XI.get_center().y + 260.0))
	assert(game.set_piece_kind == "SAQUE DE PUERTA" and game.set_piece_team_id == 1)
	assert(game.ball.carrier == game.teams[1][0])
	game.debug_refresh_hud()
	assert(game.help_label.text == "SAQUE DE PUERTA RIVAL · espera la reanudación")
	assert(is_equal_approx(game.set_piece_spot.x, XI.end.x - ChessFootballMath.goal_area_depth(XI)))
	_verify_spread(game)
	game.debug_force_set_piece_ready()
	assert(not game.set_piece_active and game.ball.velocity.length() > 0.0)
	_deliver(game, 1, Vector2(XI.position.x - 32.0, XI.get_center().y - 260.0))
	assert(game.set_piece_kind == "SAQUE DE PUERTA" and game.set_piece_team_id == 0)
	assert(game.ball.carrier == game.teams[0][0])
	game.debug_refresh_hud()
	assert(game.help_label.text == "SAQUE DE PUERTA · espera la reanudación")
	assert(is_equal_approx(game.set_piece_spot.x, XI.position.x + ChessFootballMath.goal_area_depth(XI)))
	_verify_spread(game)
	var goal_kick_keeper: Footballer = game.teams[0][0]
	assert(game.controlled == goal_kick_keeper)
	game.debug_force_set_piece_ready()
	assert(game.human_set_piece_available() and game.ball.carrier == goal_kick_keeper,
		"Human XI goal kick must wait for the user's distribution")
	game.debug_refresh_hud()
	assert("ESPACIO saca" in game.help_label.text or "TOCA un compañero" in game.help_label.text)
	var goal_kick_receiver: Footballer = game._restart_receiver(0, goal_kick_keeper, "SAQUE DE PUERTA")
	assert(goal_kick_receiver != null)
	var goal_kick_ray: Vector2 = (goal_kick_receiver.global_position - goal_kick_keeper.global_position).normalized()
	assert(game.mobile_begin_context_pass(goal_kick_receiver))
	assert(game.mobile_release_context_pass())
	assert(not game.set_piece_active and game.ball.carrier == null)
	assert(game.controlled == goal_kick_receiver)
	assert(game.ball.velocity.normalized().is_equal_approx(goal_kick_ray))
	# A second real goal kick has the same bounded idle timeout as corners.
	_deliver(game, 1, Vector2(XI.position.x - 32.0, XI.get_center().y - 260.0))
	game.debug_force_set_piece_ready()
	assert(game.human_set_piece_available())
	game._update_set_piece(game.RESTART_HUMAN_DECISION_SECONDS + 0.01)
	assert(not game.set_piece_active and game.ball.carrier == null)
	print("FOOTBALL_XI_HUMAN_GOAL_KICK_OK manual=true timeout=true rival_auto=true")
	# Five deterministic roll samples exercise the XI taker's genuinely
	# precommitted left/centre/right distribution without probabilistic tests.
	assert(is_equal_approx(game.ai_penalty_aim_from_roll(0.0), -0.90))
	assert(is_equal_approx(game.ai_penalty_aim_from_roll(0.2), -0.71))
	assert(is_equal_approx(game.ai_penalty_aim_from_roll(0.5), 0.0))
	assert(is_equal_approx(game.ai_penalty_aim_from_roll(0.8), 0.71))
	assert(is_equal_approx(game.ai_penalty_aim_from_roll(1.0), 0.90))
	# A penalty is also a full-XI restart. The historical five-a-side
	# penalty geometry put the goalkeeper several hundred units from the
	# actual XI goal and stacked ten outfielders on four recycled slots.
	for attacking_team in [0, 1]:
		var defending_team: int = 1 - attacking_team
		var attacking_direction: float = 1.0 if attacking_team == 0 else -1.0
		var goal: Vector2 = ChessFootballMath.goal_center(attacking_team, XI)
		var mark: Vector2 = goal - Vector2(
			attacking_direction * ChessFootballMath.penalty_spot_depth(XI), 0.0
		)
		assert(game.debug_penalty_area_contains(
			attacking_team, goal - Vector2(attacking_direction * 120.0, 0.0)
		), "XI referee missed a foul inside the REAL penalty area")
		var box_depth := ChessFootballMath.penalty_area_depth(XI)
		var box_half_width := ChessFootballMath.penalty_area_half_width(XI)
		assert(game.debug_penalty_area_contains(attacking_team, goal + Vector2(
			-attacking_direction * (box_depth - 1.0), box_half_width - 1.0)))
		assert(not game.debug_penalty_area_contains(attacking_team, goal + Vector2(
			-attacking_direction * (box_depth + 1.0), 0.0)))
		assert(not game.debug_penalty_area_contains(attacking_team, goal + Vector2(
			-attacking_direction * 100.0, box_half_width + 1.0)))
		assert(not game.debug_penalty_area_contains(
			attacking_team, FIVE.get_center()
		), "XI penalty area must not be measured on the old 5v5 pitch")
		game.debug_prepare_penalty(attacking_team)
		var committed_aim: float = game.penalty_ai_committed_aim_y
		assert(absf(committed_aim) <= 0.91)
		if attacking_team == 0:
			assert(is_zero_approx(committed_aim),
				"The CPU's hidden decision must not leak into a human penalty")
		assert(game.debug_set_piece_spot().is_equal_approx(mark),
			"XI penalty mark does not match the painted spot at the full-size goal")
		assert(game.ball.carrier == game.set_piece_player)
		assert(game.set_piece_player.team_id == attacking_team)
		assert(game.set_piece_player.role != "keeper")
		var defending_keeper: Footballer = game.teams[defending_team][0]
		assert(defending_keeper.global_position.distance_to(
			goal - Vector2(attacking_direction * 42.0, 0.0)
		) < 0.1, "XI penalty keeper is not stationed at its own goal line")
		var occupied: Array[Vector2] = []
		var outfielders := 0
		for team in game.teams:
			for player in team:
				if player.sent_off:
					continue
				assert(XI.has_point(player.global_position))
				for previous in occupied:
					assert(player.global_position.distance_to(previous) > 90.0,
						"XI penalty players overlap or obstruct the kicker")
				occupied.append(player.global_position)
				if player == game.set_piece_player or player.role == "keeper":
					continue
				outfielders += 1
				assert(
					(goal.x - player.global_position.x) * attacking_direction
					> ChessFootballMath.penalty_area_depth(XI) + 135.0
				, "Non-kicking XI outfielder is inside the penalty area")
				assert(player.global_position.distance_to(mark) > ChessFootballMath.penalty_arc_radius(XI),
					"Non-kicking XI outfielder is inside the penalty arc")
		assert(outfielders == 19, "11v11 needs 19 non-kicking outfield players")
		if attacking_team == 0:
			assert(game.debug_penalty_target(0.0).is_equal_approx(goal),
				"XI penalty shot target must be the full-size goal")
			game.debug_force_set_piece_ready()
			assert(game.debug_human_penalty_ready())
			# The aim marker is a 3D presentation object; sync the frozen
			# SceneTree before checking visibility, just like visual_capture.gd.
			game.debug_sync_presentation()
			assert(game.debug_penalty_aim_visible())
			game.debug_force_human_penalty_shot(0.65, 0.35)
			assert(not game.set_piece_active and game.ball.carrier == null)
			assert(game.ball.velocity.x > 0.0)
		else:
			var release_from: Vector2 = game.set_piece_player.global_position
			var chosen_target: Vector2 = game._penalty_target(1, committed_aim)
			var keeper_before: Vector2 = game.teams[0][0].global_position
			game.debug_move_penalty_keeper(1.0, 0.1)
			assert(game.teams[0][0].global_position.x == keeper_before.x,
				"Human keeper moved off the XI penalty goal line")
			assert(game.teams[0][0].global_position.y > keeper_before.y)
			game.debug_move_penalty_keeper(-1.0, 0.2)
			assert(game.teams[0][0].global_position.y < keeper_before.y,
				"Human keeper must be free to dive the other way before release")
			assert(is_equal_approx(game.penalty_ai_committed_aim_y, committed_aim),
				"The CPU must not switch target after seeing keeper movement")
			game.debug_force_set_piece_ready()
			assert(not game.set_piece_active and game.ball.carrier == null)
			assert(game.ball.velocity.x < 0.0)
			assert(game.ball.velocity.normalized().distance_to(
				(chosen_target - release_from).normalized()
			) < 0.01, "XI CPU penalty trajectory must follow its early choice")
	# Near-miss audio contract uses the new goal plane; old default stays.
	var old_near := Vector2(FIVE.end.x + 25.0, FIVE.get_center().y + ChessFootballMath.GOAL_HALF_HEIGHT + 22.0)
	assert(ChessFootballMath.close_shot_miss_at_goal_line(old_near, 0.0, 0))
	assert(not ChessFootballMath.close_shot_miss_at_goal_line(old_near, 0.0, 0, XI))
	var xi_near := Vector2(XI.end.x + 25.0, XI.get_center().y + ChessFootballMath.goal_half_width(XI) + 22.0)
	assert(ChessFootballMath.close_shot_miss_at_goal_line(xi_near, 0.0, 0, XI))
	# Both XI takers wait in a neutral pose. A shot from the previous
	# play cannot bleed into the freeze; the pass pose begins on release.
	for team_id in range(2):
		var taker: Footballer = game.teams[team_id][10]
		taker.play_action("shoot", 0.78)
		game._prepare_kickoff(team_id, false)
		assert(game.kickoff_active and game.ball.carrier == taker)
		assert(taker.action_lock_seconds == 0.0 and taker.visual.animation == &"idle")
		game.debug_sync_presentation()
		var sprite: AnimatedSprite3D = game.presentation_3d.player_sprites[taker.get_instance_id()]
		assert(not String(sprite.animation).begins_with("pass") and not String(sprite.animation).begins_with("shoot"))
		game._update_kickoff(game.KICKOFF_FREEZE_SECONDS - 0.01)
		assert(game.kickoff_active and game.ball.carrier == taker)
		game._update_kickoff(0.02)
		assert(not game.kickoff_active and game.ball.carrier == null)
		assert(taker.visual.animation == &"pass")
	# Dismissed preferred taker and fallen preferred receiver must never
	# steal the real kickoff pass from its eligible replacement.
	for club in range(2):
		var absent_starter: Footballer = game.teams[club][10]
		var fallen_receiver: Footballer = game.teams[club][6]
		var saved_red: bool = absent_starter.sent_off
		var saved_fall: float = fallen_receiver.xi_collision_down_seconds
		absent_starter.sent_off = true
		fallen_receiver.xi_collision_down_seconds = 0.5
		game._prepare_kickoff(club, false)
		var actual_taker: Footballer = game.ball.carrier
		assert(actual_taker != null and actual_taker != absent_starter and actual_taker != fallen_receiver)
		assert(not actual_taker.sent_off and actual_taker.xi_collision_down_seconds <= 0.0)
		var expected_receiver: Footballer = null
		var expected_distance := INF
		for option: Footballer in game.teams[club]:
			if option == actual_taker or option.sent_off or option.role == "keeper" or option.xi_collision_down_seconds > 0.0:
				continue
			var distance: float = option.global_position.distance_squared_to(game.ball.global_position)
			if distance < expected_distance:
				expected_distance = distance
				expected_receiver = option
		assert(expected_receiver != null)
		var expected_ray: Vector2 = (expected_receiver.global_position - actual_taker.global_position).normalized()
		game._update_kickoff(game.KICKOFF_FREEZE_SECONDS + 0.01)
		assert(not game.kickoff_active and game.ball.carrier == null)
		assert(actual_taker.visual.animation == &"pass")
		assert(absent_starter.visual.animation != &"pass")
		assert(game.ball.velocity.normalized().is_equal_approx(expected_ray))
		if club == 0:
			assert(game.controlled == expected_receiver)
		absent_starter.sent_off = saved_red
		fallen_receiver.xi_collision_down_seconds = saved_fall
	print("FOOTBALL_XI_KICKOFF_ACTUAL_TAKER_OK clubs=2")
	# The standard five-a-side match never inherits XI sizes.
	assert(ChessFootballMath.clamp_to_pitch(Vector2(0.0, 0.0)) == Vector2(100.0, 0.0))
	print("FOOTBALL_XI_RESTARTS_OK touchlines=2 corners=2 goal_kicks=2 no_phantom_5v5=1 unique_xi_lanes=1")
	quit(0)
