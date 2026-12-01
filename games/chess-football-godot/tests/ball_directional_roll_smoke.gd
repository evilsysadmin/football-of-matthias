extends SceneTree

# The real Godot renderer must roll its panelled 3D ball with the physical
# travel direction; all 2D physics, position, shot and score remain authoritative.
func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	assert(packed != null)
	var match_node = packed.instantiate()
	root.add_child(match_node)
	await process_frame
	await process_frame
	match_node.set_process(false)
	match_node.set_physics_process(false)
	var presenter: ChessFootball3DPresenter = match_node.presentation_3d
	var ball: FootballBall = match_node.ball
	var ball_mesh: MeshInstance3D = presenter.ball_node
	assert(ball_mesh != null and ball_mesh.mesh is SphereMesh)
	# The new size calibration applies only to 11v11, not the legacy 5v5
	# ball, its shadow or any movement/shot/possession rule.
	assert(match_node.match_team_size == 5)
	assert(is_equal_approx((ball_mesh.mesh as SphereMesh).radius, 0.16))
	assert(is_equal_approx((ball_mesh.mesh as SphereMesh).height, 0.32))
	assert(is_equal_approx(
		(presenter.ball_shadow.mesh as CylinderMesh).top_radius, 0.105
	))
	var original_score: Array = match_node.score.duplicate()
	var original_time: float = match_node.match_seconds

	# No axis on a stopped ball, proper X/Z orientation on each run direction.
	assert(ChessFootball3DPresenter.ball_roll_axis(Vector2.ZERO) == Vector3.ZERO)
	assert(ChessFootball3DPresenter.ball_roll_axis(Vector2.RIGHT) == Vector3(0.0, 0.0, -1.0))
	assert(ChessFootball3DPresenter.ball_roll_axis(Vector2.LEFT) == Vector3(0.0, 0.0, 1.0))
	assert(ChessFootball3DPresenter.ball_roll_axis(Vector2.DOWN) == Vector3(1.0, 0.0, 0.0))
	var diagonal_axis := ChessFootball3DPresenter.ball_roll_axis(Vector2(3.0, 4.0))
	assert(is_equal_approx(diagonal_axis.length(), 1.0))
	assert(is_zero_approx(diagonal_axis.y))

	ball.release(Vector2.RIGHT, 600.0)
	var position_before: Vector2 = ball.global_position
	ball_mesh.basis = Basis.IDENTITY
	presenter.sync_presentation(0.10, "broadcast")
	var across_field: Basis = ball_mesh.basis
	assert(absf(across_field.y.x) > 0.10)
	assert(absf(across_field.y.z) < 0.001)
	assert(ball.global_position == position_before)
	assert(ball.velocity == Vector2(600.0, 0.0))

	ball.velocity = Vector2(0.0, 600.0)
	ball_mesh.basis = Basis.IDENTITY
	presenter.sync_presentation(0.10, "broadcast")
	var along_field: Basis = ball_mesh.basis
	assert(absf(along_field.y.x) < 0.001)
	assert(absf(along_field.y.z) > 0.10)
	assert(ball.global_position == position_before)
	assert(ball.velocity == Vector2(0.0, 600.0))

	ball.velocity = Vector2(300.0, 400.0)
	ball_mesh.basis = Basis.IDENTITY
	presenter.sync_presentation(0.10, "broadcast")
	assert(absf(ball_mesh.basis.y.x) > 0.05)
	assert(absf(ball_mesh.basis.y.z) > 0.05)
	assert(ball.global_position == position_before)
	assert(ball.velocity == Vector2(300.0, 400.0))

	# A stopped game or ball must never introduce phantom spin.
	ball_mesh.basis = Basis.IDENTITY
	presenter.sync_presentation(0.0, "broadcast")
	assert(ball_mesh.basis.is_equal_approx(Basis.IDENTITY))
	presenter.sync_presentation(-0.10, "broadcast")
	assert(ball_mesh.basis.is_equal_approx(Basis.IDENTITY))
	ball.velocity = Vector2.ZERO
	presenter.sync_presentation(0.10, "broadcast")
	assert(ball_mesh.basis.is_equal_approx(Basis.IDENTITY))

	# Held possession must never rotate the ball, including an authored keeper catch.
	var keeper: Footballer = match_node.teams[0][0]
	ball.attach_to(keeper)
	ball_mesh.basis = Basis.IDENTITY
	presenter.sync_presentation(0.10, "broadcast")
	assert(ball_mesh.basis.is_equal_approx(Basis.IDENTITY))
	assert(ball.carrier == keeper)
	assert(match_node.score == original_score)
	assert(is_equal_approx(match_node.match_seconds, original_time))
	# Curve is physical and opt-in, not a render-only displacement.
	# Use the actual XI carrier contract without changing match authority.
	var shooter: Footballer = match_node.teams[0][1]
	var original_pitch: Rect2 = shooter.match_pitch
	shooter.match_pitch = FootballMatchFormation.ELEVEN_PITCH_RECT
	var origin := Vector2(400.0, 400.0)
	var straight := Vector2.ZERO
	var straight_speed := 0.0
	var bend := 0.0
	for rate in [0.0, 0.7, -0.7]:
		ball.attach_to(shooter)
		ball.release(Vector2.RIGHT, 800.0, 420.0, true, rate)
		ball.global_position = origin
		for step in range(24):
			ball.tick_ball(1.0 / 60.0)
		var travel := ball.global_position - origin
		if rate == 0.0:
			straight = travel
			straight_speed = ball.velocity.length()
			assert(absf(travel.y) < 0.001)
		elif rate > 0.0:
			bend = travel.y
			assert(bend > 20.0 and travel.x < straight.x)
			assert(is_equal_approx(ball.velocity.length(), straight_speed))
		else:
			assert(absf(travel.y + bend) < 0.01)
			assert(is_equal_approx(ball.velocity.length(), straight_speed))
		assert(ball.flight_height > 0.0)
	# Clamp abusive inputs, stop curve on landing, and reset on next touch.
	ball.attach_to(shooter)
	ball.release(Vector2.RIGHT, 800.0, 420.0, true, 99.0)
	assert(ball.shot_curve_rate == ball.XI_MAX_SHOT_CURVE)
	for step in range(120):
		ball.tick_ball(1.0 / 60.0)
	assert(ball.shot_curve_rate == 0.0)
	ball.attach_to(shooter)
	ball.release(Vector2.RIGHT, 800.0, 420.0, true, NAN)
	assert(ball.shot_curve_rate == 0.0)
	ball.attach_to(shooter)
	ball.release(Vector2.RIGHT, 800.0, 420.0, false, 0.7)
	assert(ball.shot_curve_rate == 0.0)
	shooter.match_pitch = original_pitch
	ball.attach_to(shooter)
	ball.release(Vector2.RIGHT, 800.0, 420.0, true, 0.7)
	assert(ball.shot_curve_rate == 0.0)
	print("FOOTBALL_XI_SHOT_CURVE_OK mirrored=true energy_preserved=true bounded=true reset=true legacy=true")
	print("FOOTBALL_BALL_DIRECTIONAL_ROLL_OK axes=4 position_and_match_authority_unchanged")
	quit(0)
