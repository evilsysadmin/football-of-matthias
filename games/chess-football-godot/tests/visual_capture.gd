extends SceneTree

func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	assert(packed != null)
	var match_node = packed.instantiate()
	root.add_child(match_node)

	for _frame in range(8):
		await process_frame
		await physics_frame

	# Turf must use one shared, pitch-space shader across all 16 bands.
	# This catches accidental material fallbacks and duplicate shader builds.
	var turf_shader: Shader = null
	for stripe_id in range(16):
		var stripe := match_node.presentation_3d.get_node_or_null(
			"TurfStripe_%02d" % stripe_id
		) as MeshInstance3D
		assert(stripe != null, "Pitch stripe missing")
		assert(stripe.mesh is PlaneMesh)
		assert(stripe.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var material := stripe.material_override as ShaderMaterial
		assert(material != null, "Pitch stripe needs the authored turf shader")
		if turf_shader == null:
			turf_shader = material.shader
		assert(material.shader == turf_shader and turf_shader != null)
		assert(material.get_shader_parameter("stripe_color") is Color)

	# End-stand patrons are visual-only. Verify the real renderer has
	# all 192 bodies and heads, with both terraces outside the pitch.
	var stand_bodies := match_node.presentation_3d.get_node_or_null(
		"EndStandSupporterBodies"
	) as MultiMeshInstance3D
	var stand_heads := match_node.presentation_3d.get_node_or_null(
		"EndStandSupporterHeads"
	) as MultiMeshInstance3D
	assert(stand_bodies != null and stand_heads != null)
	assert(stand_bodies.multimesh.instance_count == 192)
	assert(stand_heads.multimesh.instance_count == 192)
	assert(stand_bodies.multimesh.use_colors and stand_heads.multimesh.use_colors)
	assert(stand_bodies.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert(stand_heads.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert(stand_bodies.get_child_count() == 0 and stand_heads.get_child_count() == 0)
	for n in [0, 95, 96, 191]:
		var body_pos := stand_bodies.multimesh.get_instance_transform(n).origin
		var head_pos := stand_heads.multimesh.get_instance_transform(n).origin
		assert(absf(body_pos.x) > match_node.presentation_3d.field_width * 0.5)
		assert(is_equal_approx(head_pos.y - body_pos.y, 0.20))
		assert(head_pos.x == body_pos.x and head_pos.z == body_pos.z)
		var wall_index := 0 if n < 96 else 1
		var rear_wall := match_node.presentation_3d.get_node_or_null(
			"EndStandRearWall_%d" % wall_index
		) as MeshInstance3D
		assert(rear_wall != null and rear_wall.mesh is BoxMesh)
		var wall_front_x: float = (
			absf(rear_wall.position.x) - (rear_wall.mesh as BoxMesh).size.x * 0.5
		)
		assert(wall_front_x > absf(body_pos.x) + 0.12,
			"Rear stadium wall clips the seated supporter")

	# Side-stand architecture must stay behind the spectators and must
	# never add dynamic lighting, physics or shadows in WebGL.
	for side_index in range(2):
		var rim := match_node.presentation_3d.get_node_or_null(
			"EndStandParapetRim_%d" % side_index
		) as MeshInstance3D
		var wall := match_node.presentation_3d.get_node_or_null(
			"EndStandRearWall_%d" % side_index
		) as MeshInstance3D
		assert(rim != null and wall != null)
		assert(rim.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert(rim.position.y > wall.position.y)
		assert((rim.material_override as StandardMaterial3D).shading_mode ==
			BaseMaterial3D.SHADING_MODE_UNSHADED)
		for pillar_index in range(7):
			var pillar := match_node.presentation_3d.get_node_or_null(
				"EndStandParapetPillar_%d_%d" % [side_index, pillar_index]
			) as MeshInstance3D
			assert(pillar != null)
			assert(pillar.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert(pillar.get_child_count() == 0)

	# Architectural depth is on the visible five riser faces, not hidden
	# under the top HUD. The paint is visual-only and must never shadow players.
	for tier in range(5):
		var riser := match_node.presentation_3d.get_node_or_null(
			"FarStandRiser_%02d" % tier
		) as MeshInstance3D
		var nosing := match_node.presentation_3d.get_node_or_null(
			"FarStandNosing_%02d" % tier
		) as MeshInstance3D
		assert(riser != null and riser.mesh is BoxMesh)
		assert(nosing != null and nosing.mesh is BoxMesh)
		assert(nosing.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert(nosing.position.z > riser.position.z + 0.32)
		assert(nosing.position.y > riser.position.y)
		assert(nosing.position.y < riser.position.y + 0.20)
		assert(nosing.get_child_count() == 0)
		assert((nosing.mesh as BoxMesh).size.x < (riser.mesh as BoxMesh).size.x)

	# The transient event must not monopolize the full broadcast canvas.
	var event_chyron := match_node.goal_label as Label
	assert(event_chyron != null and event_chyron.name == "MatchEventChyron")
	assert(event_chyron.size.x == 520.0)
	assert(event_chyron.size.y == 36.0)
	assert(event_chyron.position.y >= 100.0)
	assert(event_chyron.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(event_chyron.get_theme_stylebox("normal") is StyleBoxFlat)
	assert(event_chyron.visible == (not match_node.last_goal_text.is_empty()))

	# Both club-colour corner flags live beyond the touchlines; a pennant
	# and pole never add a shadow, light, or collider to the playable pitch.
	for x_index in range(2):
		for z_index in range(2):
			var pole := match_node.presentation_3d.get_node_or_null(
				"CornerPole_%d_%d" % [x_index, z_index]
			) as MeshInstance3D
			var pennant := match_node.presentation_3d.get_node_or_null(
				"CornerPennant_%d_%d" % [x_index, z_index]
			) as MeshInstance3D
			assert(pole != null and pennant != null)
			assert(pole.mesh is BoxMesh and pennant.mesh is ArrayMesh)
			assert(pole.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert(pennant.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert(absf(pole.position.x) > match_node.presentation_3d.field_width * 0.5)
			assert(absf(pole.position.z) > match_node.presentation_3d.field_depth * 0.5)
			assert(is_equal_approx(pole.position.x, pennant.position.x))
			assert(is_equal_approx(pole.position.z, pennant.position.z))
			assert(pennant.mesh.surface_get_array_len(0) == 9)
			var corners := pennant.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var outward := -1.0 if x_index == 0 else 1.0
			assert(corners[7].x * outward > 0.8,
				"Club flag must fly away from corner taker and announcement")
			assert((pennant.material_override as StandardMaterial3D).vertex_color_use_as_albedo)
			assert(pennant.get_child_count() == 0)

	# A real goal is the only trigger for the LED boards to celebrate. Test
	# both clubs, and ensure the original signs/accents are restored afterwards.
	var first_sign := match_node.presentation_3d.get_node("MatchLedSign_00") as Label3D
	var second_sign := match_node.presentation_3d.get_node("MatchLedSign_01") as Label3D
	var first_accent := match_node.presentation_3d.get_node("MatchLedAccent_00") as MeshInstance3D
	var first_material := first_accent.material_override as StandardMaterial3D
	var normal_message := first_sign.text
	var normal_color := first_material.albedo_color
	var previous_announcement: String = String(match_node.last_goal_text)
	match_node.last_goal_text = "GOAL · FC Matthias"
	match_node.presentation_3d._sync_goal_ad_panels()
	assert(first_sign.text == "GOOOL!")
	assert(second_sign.text == "FC MATTHIAS")
	assert(first_material.albedo_color != normal_color)
	match_node.last_goal_text = "GOAL · Real Enroque"
	match_node.presentation_3d._sync_goal_ad_panels()
	assert(second_sign.text == "REAL ENROQUE")
	match_node.last_goal_text = previous_announcement
	match_node.presentation_3d._sync_goal_ad_panels()
	assert(first_sign.text == normal_message)
	assert(first_material.albedo_color == normal_color)
	assert(match_node.presentation_3d.ad_last_goal_team == -1)

	# Pin a real pre-kickoff tableau: both teams in their own halves and the
	# selected team standing over the centre spot.
	match_node.debug_prepare_kickoff(0)
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "kickoff", "VISUAL_CAPTURE_KICKOFF")
	# Review *all eight* pitch directions inside the real 3D stadium.
	# Suspend match simulation for one deterministic, carefully arranged frame,
	# keeping a mix of both team kits and the actual 3D renderer.
	match_node.set_process(false)
	match_node.set_physics_process(false)
	# Exact-SHA regression image: five front/back pitch depths in both kits.
	# Keep every pair fully inside 1280x720, including the nearest-right pair
	# previously clipped at the touchline; spread clubs apart for readability.
	# All ten billboards should read as equal-size players even though their
	# perspective distances and screen positions are deliberately different.
	for team_id in range(2):
		for i in range(5):
			var comparison: Footballer = match_node.teams[team_id][i]
			comparison.global_position = ChessFootballMath.PITCH_RECT.get_center() + Vector2(
				(float(i) - 2.0) * 210.0 + (float(team_id) - 0.5) * 100.0,
				(float(i) - 2.0) * 260.0,
			)
			comparison.action_lock_seconds = 0.0
			comparison.velocity = Vector2.ZERO
			comparison.visual.play("idle")
	match_node.presentation_3d.camera.position = Vector3(
		0.0, ChessFootball3DPresenter.BROADCAST_HEIGHT,
		ChessFootball3DPresenter.BROADCAST_DEPTH,
	)
	match_node.presentation_3d.camera.look_at(Vector3(0.0, 0.0, -0.85))
	match_node.presentation_3d.last_camera_mode = "broadcast"
	match_node.debug_sync_presentation()
	# QA captures must show *both* kits at all five depths, not crop an edge
	# player and make the actual perspective comparison ambiguous.
	var review_width := match_node.get_viewport().get_visible_rect().size.x
	for team in match_node.teams:
		for player in team:
			var proxy: Node3D = match_node.presentation_3d.player_nodes[player.get_instance_id()]
			var projected: Vector2 = match_node.presentation_3d.camera.unproject_position(
				proxy.global_position + Vector3.UP * ChessFootball3DPresenter.PLAYER_BASE_Y
			)
			assert(projected.x > 55.0 and projected.x < review_width - 55.0,
				"Perspective QA player clipped at horizontal viewport edge")
	await _save_capture(match_node, "perspective-parity", "VISUAL_CAPTURE_PERSPECTIVE_PARITY")
	match_node.debug_prepare_kickoff(0)
	# Visual contract for new touchline width and off-ball support: put a
	# real midfield dribbler under pressure with teammates in distinct lanes.
	var wide_carrier: Footballer = match_node.teams[0][2]
	wide_carrier.global_position = ChessFootballMath.PITCH_RECT.get_center() + Vector2(-160.0, 0.0)
	match_node._select_player(wide_carrier)
	match_node.ball.attach_to(wide_carrier)
	for index in [1, 3, 4]:
		var supporter: Footballer = match_node.teams[0][index]
		supporter.global_position = match_node._ai_support_target(supporter)
	for index in range(1, 5):
		var defender: Footballer = match_node.teams[1][index]
		defender.global_position = ChessFootballMath.PITCH_RECT.get_center() + Vector2(
			170.0 + float(index % 2) * 140.0,
			(float(index) - 2.5) * 260.0,
		)
	match_node.debug_toggle_camera_mode()
	match_node.debug_focus_presentation()
	await _save_capture(match_node, "wide-pitch-lanes", "VISUAL_CAPTURE_WIDE_PITCH_LANES")
	match_node.debug_toggle_camera_mode()
	match_node.debug_prepare_kickoff(0)
	# The preceding screenshot uses a top-down tactical camera. Merely
	# toggling back to broadcast changes the label, not the smoothed 3D
	# camera immediately: subsequent review PNGs showed only contact shadows.
	# Move the camera into its intended position before visual QA.
	match_node.debug_focus_presentation()
	assert(match_node.presentation_3d.camera.position.y < 12.0)
	var directions := [
		Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP,
		Vector2(1.0, 1.0).normalized(), Vector2(-1.0, 1.0).normalized(),
		Vector2(1.0, -1.0).normalized(), Vector2(-1.0, -1.0).normalized(),
	]
	var pitch_center := ChessFootballMath.PITCH_RECT.get_center()
	for n in range(directions.size()):
		var team_index: int = int(n / 4)
		var runner: Footballer = match_node.teams[team_index][1 + n % 4]
		runner.global_position = pitch_center + Vector2(
			(float(n % 4) - 1.5) * 250.0,
			(float(team_index) - 0.5) * 300.0,
		)
		runner.velocity = directions[n] * runner.base_speed
		runner.visual.play("run")
		runner.visual.frame = 3
		runner._sync_facing()
		runner._sync_locomotion(false)
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "directional-runs", "VISUAL_CAPTURE_DIRECTIONAL_RUNS")
	# Camera-scale comparison: same pitch depth, same eight-frame pose,
	# five canonical views next to each other for each team's complete roster.
	# A two-row, five-column grid makes diagonal bloat evident without
	# introducing false size differences from the 3D camera perspective.
	var scale_view_directions := [
		Vector2.RIGHT, Vector2.DOWN, Vector2.UP,
		Vector2(1.0, 1.0).normalized(), Vector2(1.0, -1.0).normalized(),
	]
	for team_index in range(2):
		for squad_index in range(5):
			var figure: Footballer = match_node.teams[team_index][squad_index]
			figure.global_position = pitch_center + Vector2(
				(float(squad_index) - 2.0) * 330.0,
				(float(team_index) - 0.5) * 240.0,
			)
			figure.velocity = scale_view_directions[squad_index] * figure.base_speed
			figure.visual.play("run")
			figure.visual.frame = 3
			figure._sync_facing()
			figure._sync_locomotion(false)
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "directional-scale-grid", "VISUAL_CAPTURE_DIRECTIONAL_SCALE_GRID")
	await _save_capture(match_node, "tonal-parity", "VISUAL_CAPTURE_TONAL_PARITY")
	# All on-field actions must retain the approved raster identity for BOTH
	# teams, not briefly turn a player into the old little vector silhouette.
	var review_actions := ["pass", "shoot", "tackle", "celebrate"]
	for team_index in range(2):
		for actor_index in range(4):
			var actor: Footballer = match_node.teams[team_index][actor_index + 1]
			actor.action_lock_seconds = 0.0
			actor.play_action(review_actions[actor_index], 1.0)
			actor.visual.frame = 3
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "canonical-actions", "VISUAL_CAPTURE_CANONICAL_ACTIONS")
	# Two real, differently recolored keepers at the same pitch depth.
	# Put outfield players outside the camera only for this comparison shot.
	for team_id in range(2):
		for field_index in range(1, 5):
			match_node.teams[team_id][field_index].global_position = pitch_center + Vector2(
				4200.0 + float(field_index) * 100.0, 2600.0
			)
		var keeper: Footballer = match_node.teams[team_id][0]
		keeper.global_position = pitch_center + Vector2(-190.0 if team_id == 0 else 190.0, 0.0)
		keeper.action_lock_seconds = 0.0
		keeper.velocity = Vector2.DOWN * keeper.base_speed
		keeper.visual.play("run")
		keeper.visual.frame = 3
		keeper._sync_facing()
		keeper._sync_locomotion(false)
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "keepers-front", "VISUAL_CAPTURE_KEEPERS_FRONT")
	for team_id in range(2):
		var keeper: Footballer = match_node.teams[team_id][0]
		keeper.velocity = Vector2(1.0, -1.0).normalized() * keeper.base_speed
		keeper.visual.play("run")
		keeper.visual.frame = 3
		keeper._sync_facing()
		keeper._sync_locomotion(false)
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "keepers-diagonal", "VISUAL_CAPTURE_KEEPERS_DIAGONAL")
	# Capture actual keeper animation at two different phases, with both
	# goalkeepers side by side. Their hidden 2D frame is intentionally frozen,
	# so these frames are evidence of the visible 3D animation clock.
	for team_id in range(2):
		var keeper: Footballer = match_node.teams[team_id][0]
		keeper.action_lock_seconds = 0.0
		keeper.velocity = Vector2.DOWN * keeper.base_speed
		keeper.visual.play("run")
		keeper.visual.frame = 0
		keeper._sync_locomotion(false)
	for tick in range(6):
		for team_id in range(2):
			match_node.teams[team_id][0].visual.frame = 0
		match_node.presentation_3d.sync_presentation(1.0 / 60.0, "broadcast")
	var early_frame: int = match_node.presentation_3d.player_sprites[
		match_node.teams[0][0].get_instance_id()
	].frame
	await _save_capture(match_node, "keepers-stride-early", "VISUAL_CAPTURE_KEEPERS_STRIDE_EARLY")
	await _save_keeper_detail(match_node, "keepers-stride-detail-early", "VISUAL_CAPTURE_KEEPERS_STRIDE_DETAIL_EARLY")
	for tick in range(24):
		for team_id in range(2):
			match_node.teams[team_id][0].visual.frame = 0
		match_node.presentation_3d.sync_presentation(1.0 / 60.0, "broadcast")
	var late_frame: int = match_node.presentation_3d.player_sprites[
		match_node.teams[0][0].get_instance_id()
	].frame
	assert(late_frame != early_frame, "Keeper pose unchanged across the stride")
	await _save_capture(match_node, "keepers-stride-late", "VISUAL_CAPTURE_KEEPERS_STRIDE_LATE")
	await _save_keeper_detail(match_node, "keepers-stride-detail-late", "VISUAL_CAPTURE_KEEPERS_STRIDE_DETAIL_LATE")
	for team_index in range(2):
		for actor_index in range(4):
			var actor: Footballer = match_node.teams[team_index][actor_index + 1]
			actor.action_lock_seconds = 0.0
	for team in match_node.teams:
		for runner in team:
			runner.velocity = Vector2.ZERO
			runner._sync_locomotion(false)
	match_node.debug_prepare_kickoff(0)
	match_node.set_process(true)
	match_node.set_physics_process(true)
	match_node.debug_force_kickoff_ready()
	assert(match_node.ball.carrier == null)
	assert(match_node.ball.velocity.length() > 0.0)
	var mobile_controls = match_node.get_node_or_null("MobileControls")
	assert(mobile_controls != null)
	mobile_controls.debug_force_controls_visible(true)
	var joystick_origin := Vector2(135.0, 605.0)
	assert(mobile_controls.debug_touch_down(91, joystick_origin))
	mobile_controls.debug_touch_move(91, joystick_origin + Vector2(52.0, -18.0))
	match_node.controlled.debug_set_stamina(55.0)
	await process_frame
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "kickoff-touch", "VISUAL_CAPTURE_KICKOFF_TOUCH")
	match_node.controlled.debug_set_stamina(100.0)
	mobile_controls.debug_touch_up(91, joystick_origin + Vector2(52.0, -18.0))

	# Pin the peak of a real contextual dribble: possession remains attached but
	# the ball is visibly touched outside the ordinary running anchor.
	var review_dribbler: Footballer = match_node.teams[0][3]
	match_node._select_player(review_dribbler)
	review_dribbler.global_position = ChessFootballMath.PITCH_RECT.get_center()
	review_dribbler.velocity = Vector2.ZERO
	match_node.ball.attach_to(review_dribbler)
	assert(match_node.debug_try_dribble(Vector2(1.0, -0.55)))
	review_dribbler._process(0.10)
	review_dribbler.move_human(0.08, Vector2.ZERO, false)
	match_node.ball.tick_ball(0.0)
	assert(review_dribbler.debug_dribble_active())
	assert(match_node.ball.carrier == review_dribbler)
	match_node.debug_focus_presentation()
	await _save_capture(match_node, "dribble", "VISUAL_CAPTURE_DRIBBLE")
	review_dribbler._process(0.70)

	var pass_passer: Footballer = match_node.teams[0][2]
	var pass_receiver: Footballer = match_node.teams[0][3]
	match_node._select_player(pass_passer)
	match_node.ball.attach_to(pass_passer)
	match_node.debug_sync_presentation()
	var pass_target_screen: Vector2 = match_node.mobile_player_screen_position(pass_receiver)
	assert(mobile_controls.debug_touch_down(92, pass_target_screen))
	match_node._handle_human(0.68)
	match_node.debug_refresh_hud()
	assert(match_node.shot_meter.visible)
	assert(match_node.shot_meter_label.text == "PASE LARGO")
	await _save_capture(match_node, "pass-charge", "VISUAL_CAPTURE_PASS_CHARGE")
	mobile_controls.debug_touch_up(92, pass_target_screen)

	mobile_controls.debug_force_controls_visible(false)
	await process_frame
	# Keep the shot-review tableau deterministic. The dribble review leaves the
	# selected attacker near midfield; without isolating opponents here, a real
	# AI tackle may legitimately cancel the charged shot during _save_capture's
	# process frame and make visual evidence timing-dependent.
	for opponent in match_node.teams[1]:
		opponent.global_position = Vector2(
			ChessFootballMath.PITCH_RECT.end.x - 180.0,
			ChessFootballMath.PITCH_RECT.position.y + 150.0 + opponent.squad_index * 190.0,
		)
		opponent.velocity = Vector2.ZERO
	match_node.controlled.global_position = Vector2(
		ChessFootballMath.PITCH_RECT.get_center().x - 420.0,
		ChessFootballMath.PITCH_RECT.get_center().y,
	)
	match_node.controlled.velocity = Vector2.ZERO
	match_node.ball.attach_to(match_node.controlled)
	match_node.debug_force_shot_charge(0.68)
	await process_frame
	await _save_capture(match_node, "broadcast", "VISUAL_CAPTURE_BROADCAST")

	match_node.debug_release_charged_shot()
	# Advance the real ball simulation deterministically instead of letting the
	# surrounding AI/claim loop race the review capture.
	match_node.ball.tick_ball(0.10)
	assert(match_node.ball.flight_height > 0.0)
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "airborne", "VISUAL_CAPTURE_AIRBORNE")

	# Explicitly review both extremes: a near-ground driven shot and a fully
	# charged blast. The old single airborne frame could hide profile collapse.
	match_node.ball.attach_to(match_node.controlled)
	match_node.debug_force_shot_charge(0.12)
	match_node.debug_release_charged_shot()
	match_node.ball.tick_ball(0.08)
	assert(match_node.ball.flight_height < 8.0)
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "drive", "VISUAL_CAPTURE_DRIVE")

	match_node.ball.attach_to(match_node.controlled)
	match_node.debug_force_shot_charge(1.0)
	match_node.debug_release_charged_shot()
	match_node.ball.tick_ball(0.10)
	assert(match_node.ball.flight_height > 30.0)
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "blast", "VISUAL_CAPTURE_BLAST")

	# Goal-frame review: pin the ball immediately after real collision response,
	# then snap the broadcast camera to the goal so the rebound is legible.
	var frame_goal_x: float = ChessFootballMath.PITCH_RECT.end.x
	var frame_center_y: float = ChessFootballMath.PITCH_RECT.get_center().y
	var frame_post_y: float = frame_center_y - ChessFootballMath.GOAL_HALF_HEIGHT

	match_node.ball.attach_to(match_node.controlled)
	match_node.ball.release(Vector2.RIGHT, 980.0)
	var post_previous := Vector2(frame_goal_x - 18.0, frame_post_y)
	match_node.ball.global_position = Vector2(frame_goal_x + 12.0, frame_post_y)
	match_node.ball.flight_height = 18.0
	assert(match_node.debug_resolve_goal_frame_collision(post_previous, 18.0) == "post")
	assert(match_node.ball.velocity.x < 0.0)
	match_node.debug_focus_presentation()
	await _save_capture(match_node, "post", "VISUAL_CAPTURE_POST")

	match_node.ball.attach_to(match_node.controlled)
	match_node.ball.release(Vector2.RIGHT, 1080.0, 190.0)
	var crossbar_previous := Vector2(frame_goal_x - 18.0, frame_center_y)
	match_node.ball.global_position = Vector2(frame_goal_x + 12.0, frame_center_y)
	match_node.ball.flight_height = ChessFootballMath.GOAL_FRAME_CROSSBAR_HEIGHT
	match_node.ball.vertical_velocity = 55.0
	assert(
		match_node.debug_resolve_goal_frame_collision(
			crossbar_previous,
			ChessFootballMath.GOAL_FRAME_CROSSBAR_HEIGHT,
		) == "crossbar"
	)
	assert(match_node.ball.velocity.x < 0.0)
	assert(match_node.ball.vertical_velocity < 0.0)
	match_node.debug_focus_presentation()
	await _save_capture(match_node, "crossbar", "VISUAL_CAPTURE_CROSSBAR")

	# Keeper review: drive a save to one side, advance the save state to its
	# strongest silhouette and keep the caught ball anchored to the keeper.
	var review_keeper: Footballer = match_node.teams[1][0]
	review_keeper.global_position = Vector2(
		ChessFootballMath.PITCH_RECT.end.x - 110.0,
		ChessFootballMath.PITCH_RECT.get_center().y,
	)
	match_node.ball.release(Vector2.RIGHT, 760.0)
	match_node.ball.global_position = review_keeper.global_position + Vector2(-42.0, 26.0)
	match_node.ball.velocity = Vector2.RIGHT * 760.0
	# Camera is prepositioned before contact: its 1-second focus tick would
	# otherwise complete the short glove animation before the first screenshot.
	match_node.debug_focus_presentation()
	assert(match_node.debug_try_keeper_save(review_keeper))
	assert(review_keeper.debug_keeper_save_active())
	assert(review_keeper.debug_keeper_save_direction() > 0.0)
	match_node.presentation_3d.sync_presentation(0.018, match_node.camera_mode)
	await _save_keeper_detail(match_node, "keeper-catch-open-detail",
		"VISUAL_CAPTURE_KEEPER_CATCH_OPEN_DETAIL", 1)
	review_keeper._process(0.29)
	if review_keeper.visual != null and String(review_keeper.visual.animation) == "tackle":
		review_keeper.visual.pause()
		review_keeper.visual.frame = 4
	match_node.debug_focus_presentation()
	await _save_capture(match_node, "keeper-save", "VISUAL_CAPTURE_KEEPER_SAVE")
	await _save_keeper_detail(match_node, "keeper-catch-detail",
		"VISUAL_CAPTURE_KEEPER_CATCH_DETAIL", 1)
	await _save_keeper_detail(match_node, "keeper-catch-closed-detail",
		"VISUAL_CAPTURE_KEEPER_CATCH_CLOSED_DETAIL", 1)

	match_node.debug_toggle_camera_mode()
	for _frame in range(10):
		await process_frame
		await physics_frame
	await _save_capture(match_node, "tactical", "VISUAL_CAPTURE_TACTICAL")

	# Freeze a readable tackle-contact beat: victim recoils, ball is loose, then
	# the normal delayed claim resolves in gameplay.
	match_node.debug_toggle_camera_mode()
	var tackler: Footballer = match_node.teams[0][1]
	var victim: Footballer = match_node.teams[1][2]
	# Earlier visual states may leave the controlled player action-locked by a
	# shot. Use a dedicated defender and clear any incidental animation lock so
	# this capture proves tackle contact, not prior-state timing.
	tackler._process(2.0)
	tackler.global_position = Vector2(640.0, 500.0)
	victim.global_position = Vector2(668.0, 500.0)
	tackler.velocity = Vector2.RIGHT * tackler.base_speed
	match_node.ball.attach_to(victim)
	assert(match_node.debug_try_tackle(tackler))
	assert(match_node.ball.carrier == null)
	assert(victim.contact_stun_active())
	# Freeze the players at the impact pose, but advance only the loose ball so
	# the deflection is visible outside both silhouettes.
	tackler.velocity = Vector2.ZERO
	victim.velocity = Vector2.ZERO
	assert(tackler.global_position.distance_to(victim.global_position) > 50.0)
	if tackler.visual != null and String(tackler.visual.animation) == "tackle":
		tackler.visual.pause()
		tackler.visual.frame = 4
	# Runtime smoke owns the real deflection timing contract. For the visual
	# review, pin the already-loose ball just outside the silhouettes so render
	# timing cannot make the screenshot flaky on main.
	var visual_ball_direction: Vector2 = match_node.ball.velocity.normalized()
	if visual_ball_direction.length_squared() < 0.001:
		visual_ball_direction = Vector2.RIGHT
	match_node.ball.global_position = tackler.global_position + visual_ball_direction * 30.0
	assert(match_node.ball.carrier == null)
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "contact", "VISUAL_CAPTURE_CONTACT")

	# Shift+E uses the same authored tackle atlas but a much lower, longer
	# runtime silhouette so the risky slide reads immediately.
	tackler._process(2.0)
	tackler.global_position = Vector2(760.0, 620.0)
	victim.global_position = Vector2(798.0, 620.0)
	tackler.velocity = Vector2.RIGHT * tackler.base_speed
	match_node.ball.attach_to(victim)
	assert(match_node.debug_try_tackle(tackler, true))
	assert(tackler.debug_tackle_aggressive())
	if tackler.visual != null and String(tackler.visual.animation) == "tackle":
		tackler.visual.pause()
		tackler.visual.frame = 4
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "slide-tackle", "VISUAL_CAPTURE_SLIDE_TACKLE")

	# A reckless Shift+E challenge inside the box produces both the booking
	# notice and a penalty. Use a lateral, forward contact so it is yellow, not
	# the straight-red "from behind" case.
	match_node.debug_force_set_piece_ready()
	var penalty_tackler: Footballer = match_node.teams[1][1]
	var penalty_victim: Footballer = match_node.teams[0][4]
	var penalty_goal := ChessFootballMath.goal_center(0)
	var penalty_foul_spot := Vector2(penalty_goal.x - 120.0, penalty_goal.y)
	penalty_tackler._process(2.0)
	penalty_tackler.global_position = penalty_foul_spot + Vector2(-24.0, -28.0)
	penalty_tackler.velocity = Vector2.RIGHT * penalty_tackler.base_speed
	penalty_victim.global_position = penalty_foul_spot
	match_node.ball.attach_to(penalty_victim)
	assert(match_node.debug_try_tackle(penalty_tackler, true))
	assert(penalty_tackler.debug_yellow_cards() == 1)
	assert(not penalty_tackler.debug_sent_off())
	assert(match_node.debug_set_piece_kind() == "PENALTI")
	match_node.debug_refresh_hud()
	match_node.debug_focus_presentation()
	await _save_capture(match_node, "penalty", "VISUAL_CAPTURE_PENALTY")

	# Once the whistle freeze ends, the human penalty remains live instead of
	# auto-firing. The amber goal marker must track the chosen W/S aim.
	match_node.debug_force_set_piece_ready()
	assert(match_node.debug_set_piece_active())
	assert(match_node.debug_human_penalty_ready())
	match_node.debug_set_penalty_aim(-0.72)
	match_node.debug_refresh_hud()
	match_node.debug_sync_presentation()
	assert(match_node.debug_penalty_aim_visible())
	await _save_capture(match_node, "penalty-aim", "VISUAL_CAPTURE_PENALTY_AIM")

	# Build a readable goal tableau instead of reusing the tackle setup.
	match_node.debug_prepare_kickoff(0)
	match_node.debug_force_kickoff_ready()
	var scorer: Footballer = match_node.teams[0][4]
	scorer.global_position = ChessFootballMath.goal_center(0) - Vector2(130.0, 0.0)
	match_node.ball.release(Vector2.RIGHT, 0.0)
	match_node.ball.global_position = ChessFootballMath.goal_center(0) + Vector2(28.0, 0.0)
	match_node.debug_score_goal(0)
	assert(match_node.debug_goal_restart_active())
	# Pin a readable mid-pose directly. Visual review must not depend on wall
	# clock/frame duration or sprite import/render cost.
	for player in match_node.teams[0]:
		if player.visual != null and String(player.visual.animation) == "celebrate":
			player.visual.pause()
			player.visual.frame = 4
	assert(match_node.debug_goal_restart_active())
	match_node.debug_refresh_hud()
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "goal", "VISUAL_CAPTURE_GOAL")
	match_node.debug_force_goal_restart_ready()
	assert(match_node.debug_kickoff_active())
	assert(match_node.debug_kickoff_team() == 1)
	match_node.debug_refresh_hud()
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "restart", "VISUAL_CAPTURE_RESTART")
	match_node.debug_force_kickoff_ready()

	# Review real out-of-play restarts instead of letting the ball disappear
	# beyond the pitch forever.
	match_node.ball.attach_to(match_node.teams[0][3])
	match_node.ball.release(Vector2.UP, 420.0)
	match_node.ball.global_position = Vector2(
		ChessFootballMath.PITCH_RECT.get_center().x + 210.0,
		ChessFootballMath.PITCH_RECT.position.y - 24.0
	)
	match_node.debug_check_ball_out()
	assert(match_node.debug_set_piece_kind() == "SAQUE DE BANDA")
	match_node.debug_refresh_hud()
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "throw-in", "VISUAL_CAPTURE_THROW_IN")
	match_node.debug_force_set_piece_ready()

	match_node.ball.attach_to(match_node.teams[1][1])
	match_node.ball.release(Vector2.RIGHT, 520.0)
	match_node.ball.global_position = Vector2(
		ChessFootballMath.PITCH_RECT.end.x + 24.0,
		ChessFootballMath.PITCH_RECT.position.y + 44.0
	)
	match_node.debug_check_ball_out()
	assert(match_node.debug_set_piece_kind() == "CÓRNER")
	match_node.debug_refresh_hud()
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "corner", "VISUAL_CAPTURE_CORNER")
	# The important user-facing change is AFTER the whistle: both the
	# corner and the throw-in remain waiting, with an actionable control hint.
	match_node.debug_force_set_piece_ready()
	assert(match_node.human_set_piece_available())
	match_node.debug_refresh_hud()
	# Settle the actual broadcast camera before inspecting the actionable
	# far-corner image. The taker's head must clear the event chyron.
	match_node.debug_focus_presentation()
	_assert_far_restart_hud_clearance(match_node)
	# Real review PNG must contain the new, passive recipient marker.
	var corner_receiver: Footballer = null
	for candidate in match_node.teams[0]:
		if candidate != match_node.set_piece_player and candidate.role != "keeper" and not candidate.sent_off:
			corner_receiver = candidate
			break
	assert(corner_receiver != null)
	var corner_proxy: Node3D = match_node.presentation_3d.player_nodes.get(corner_receiver.get_instance_id())
	assert((corner_proxy.get_node("SetPieceReceiverDisc") as MeshInstance3D).visible)
	await _save_capture(match_node, "corner-playable", "VISUAL_CAPTURE_CORNER_PLAYABLE")
	assert(match_node._release_outfield_set_piece())

	match_node.ball.attach_to(match_node.teams[1][3])
	match_node.ball.release(Vector2.UP, 420.0)
	match_node.ball.global_position = Vector2(
		ChessFootballMath.PITCH_RECT.get_center().x + 210.0,
		ChessFootballMath.PITCH_RECT.position.y - 24.0
	)
	match_node.debug_check_ball_out()
	assert(match_node.debug_set_piece_kind() == "SAQUE DE BANDA")
	assert(match_node.debug_set_piece_team() == 0)
	match_node.debug_force_set_piece_ready()
	assert(match_node.human_set_piece_available())
	match_node.debug_refresh_hud()
	match_node.debug_focus_presentation()
	_assert_far_restart_hud_clearance(match_node)
	match_node.debug_sync_presentation()
	await _save_capture(match_node, "throw-in-playable", "VISUAL_CAPTURE_THROW_IN_PLAYABLE")
	assert(match_node._release_outfield_set_piece())

	# Near touchline: same live Godot scene with the legacy angle and the
	# corrected angle. Capture both *without advancing physics* between
	# screenshots so perspective/foot clearance can be compared honestly.
	var near_pitch := ChessFootballMath.PITCH_RECT
	match_node.ball.attach_to(match_node.teams[1][3])
	match_node.ball.release(Vector2.DOWN, 420.0)
	match_node.ball.global_position = Vector2(
		near_pitch.get_center().x + 210.0, near_pitch.end.y + 24.0
	)
	match_node.debug_check_ball_out()
	assert(match_node.debug_set_piece_kind() == "SAQUE DE BANDA")
	assert(match_node.debug_set_piece_team() == 0)
	match_node.debug_force_set_piece_ready()
	assert(match_node.human_set_piece_available())
	match_node.debug_refresh_hud()
	for _settle in range(3):
		match_node.debug_focus_presentation()
	var near_presenter: ChessFootball3DPresenter = match_node.presentation_3d
	_assert_near_throw_in_bounds(match_node)
	var near_look := near_presenter.smoothed_restart_look_z
	match_node.set_physics_process(false)
	near_presenter.camera.look_at(
		Vector3(near_presenter.camera.position.x, 0.0,
			ChessFootball3DPresenter.BROADCAST_BASE_LOOK_Z),
		Vector3.UP
	)
	await _save_capture(match_node, "throw-in-near-before", "VISUAL_CAPTURE_THROW_IN_NEAR_BEFORE")
	near_presenter.camera.look_at(
		Vector3(near_presenter.camera.position.x, 0.0, near_look),
		Vector3.UP
	)
	await _save_capture(match_node, "throw-in-near-playable", "VISUAL_CAPTURE_THROW_IN_NEAR_PLAYABLE")
	assert(match_node._release_outfield_set_piece())

	# The opposite corner has its own camera problem: its taker and selection
	# ring used to sit at the bottom of the broadcast viewport. This is the
	# SAME playable Godot corner with old/new view angles, no synthetic poses.
	match_node.ball.attach_to(match_node.teams[1][1])
	match_node.ball.release(Vector2.RIGHT, 520.0)
	match_node.ball.global_position = Vector2(
		near_pitch.end.x + 24.0, near_pitch.end.y - 44.0
	)
	match_node.debug_check_ball_out()
	assert(match_node.debug_set_piece_kind() == "CÓRNER")
	assert(match_node.debug_set_piece_team() == 0)
	match_node.debug_force_set_piece_ready()
	assert(match_node.human_set_piece_available())
	match_node.debug_refresh_hud()
	for _settle in range(3):
		match_node.debug_focus_presentation()
	_assert_near_corner_composition(match_node)
	var near_corner_look := near_presenter.smoothed_restart_look_z
	var near_corner_depth := near_presenter.camera.position.z
	match_node.set_process(false)
	# Restore BOTH lens position and pitch angle for a faithful baseline.
	near_presenter.camera.position.z = ChessFootball3DPresenter.BROADCAST_DEPTH
	near_presenter.camera.look_at(
		Vector3(near_presenter.camera.position.x, 0.0,
			ChessFootball3DPresenter.BROADCAST_BASE_LOOK_Z), Vector3.UP
	)
	await _save_capture(match_node, "corner-near-before", "VISUAL_CAPTURE_CORNER_NEAR_BEFORE")
	near_presenter.camera.position.z = near_corner_depth
	near_presenter.camera.look_at(
		Vector3(near_presenter.camera.position.x, 0.0, near_corner_look), Vector3.UP
	)
	await _save_capture(match_node, "corner-near-playable", "VISUAL_CAPTURE_CORNER_NEAR_PLAYABLE")
	# Keep player/AI simulation frozen to isolate camera continuity, but
	# let the real released ball travel toward the box. The pitch stays low
	# while the ball is near the touchline, then eases back as it moves infield.
	# Review 80 ms, 430 ms and 1830 ms in the actual Godot renderer.
	assert(match_node._release_outfield_set_piece())
	assert(not match_node.debug_set_piece_active())
	var depth_at_release := near_presenter.camera.position.z
	var pitch_at_release := near_presenter.smoothed_restart_look_z
	match_node.ball.tick_ball(0.08)
	near_presenter.sync_presentation(0.08, "broadcast")
	assert(near_presenter.camera.position.z < depth_at_release)
	assert(near_presenter.camera.position.z > depth_at_release - 1.0)
	assert(near_presenter.smoothed_restart_look_z < pitch_at_release)
	await _save_capture(match_node, "corner-near-release-early", "VISUAL_CAPTURE_CORNER_NEAR_RELEASE_EARLY")
	var depth_early := near_presenter.camera.position.z
	match_node.ball.tick_ball(0.35)
	near_presenter.sync_presentation(0.35, "broadcast")
	assert(near_presenter.camera.position.z < depth_early)
	assert(near_presenter.camera.position.z > ChessFootball3DPresenter.BROADCAST_DEPTH + 1.0)
	await _save_capture(match_node, "corner-near-release-mid", "VISUAL_CAPTURE_CORNER_NEAR_RELEASE_MID")
	match_node.ball.tick_ball(1.40)
	near_presenter.sync_presentation(1.40, "broadcast")
	assert(absf(near_presenter.camera.position.z - ChessFootball3DPresenter.BROADCAST_DEPTH) < 0.30)
	assert(absf(near_presenter.smoothed_restart_look_z - ChessFootball3DPresenter.BROADCAST_BASE_LOOK_Z) < 0.22)
	await _save_capture(match_node, "corner-near-release-settled", "VISUAL_CAPTURE_CORNER_NEAR_RELEASE_SETTLED")

	# Real in-flight coverage was previously missing: the snapshots above
	# evolve camera only while ball and players stand still. Recreate the same
	# playable near corner and run the MATCH physics tick at 60 Hz, including
	# ball kinematics, AI movement, interceptions and camera follow.
	match_node.ball.attach_to(match_node.teams[1][1])
	match_node.ball.release(Vector2.RIGHT, 520.0)
	match_node.ball.global_position = Vector2(
		near_pitch.end.x + 24.0, near_pitch.end.y - 44.0
	)
	match_node.debug_check_ball_out()
	assert(match_node.debug_set_piece_kind() == "CÓRNER")
	assert(match_node.debug_set_piece_team() == 0)
	match_node.debug_force_set_piece_ready()
	assert(match_node.human_set_piece_available())
	match_node.debug_refresh_hud()
	for _settle in range(3):
		match_node.debug_focus_presentation()
	var live_corner_ball_start: Vector2 = match_node.ball.global_position
	var live_corner_player_start: Array[Vector2] = []
	for runner in match_node.teams[1]:
		live_corner_player_start.append(runner.global_position)
	assert(match_node._release_outfield_set_piece())
	assert(match_node.ball.velocity.length() > 500.0)
	assert(match_node.ball.vertical_velocity > 0.0)
	var max_ball_distance_from_corner := 0.0
	for _tick in range(9):
		match_node._physics_process(1.0 / 60.0)
		max_ball_distance_from_corner = maxf(
			max_ball_distance_from_corner,
			match_node.ball.global_position.distance_to(live_corner_ball_start)
		)
	_assert_live_corner_ball_frame(match_node, true)
	assert(match_node.ball.flight_height > 1.0)
	assert(match_node.ball.global_position.distance_to(live_corner_ball_start) > 60.0)
	await _save_capture(match_node, "corner-cross-live-150ms", "VISUAL_CAPTURE_CORNER_CROSS_LIVE_150MS")
	for _tick in range(18):
		match_node._physics_process(1.0 / 60.0)
		max_ball_distance_from_corner = maxf(
			max_ball_distance_from_corner,
			match_node.ball.global_position.distance_to(live_corner_ball_start)
		)
	_assert_live_corner_ball_frame(match_node)
	assert(
		near_presenter.camera.position.x
		> near_presenter.field_width * ChessFootball3DPresenter.BROADCAST_X_LIMIT_RATIO + 0.4,
		"Live near-corner cross is still pinned to the ordinary broadcast edge"
	)
	await _save_capture(match_node, "corner-cross-live-450ms", "VISUAL_CAPTURE_CORNER_CROSS_LIVE_450MS")
	for _tick in range(18):
		match_node._physics_process(1.0 / 60.0)
		max_ball_distance_from_corner = maxf(
			max_ball_distance_from_corner,
			match_node.ball.global_position.distance_to(live_corner_ball_start)
		)
	_assert_live_corner_ball_frame(match_node)
	var moved_defenders := 0
	for defender_index in range(match_node.teams[1].size()):
		if match_node.teams[1][defender_index].global_position.distance_to(
			live_corner_player_start[defender_index]
		) > 5.0:
			moved_defenders += 1
	assert(moved_defenders >= 2, "Corner QA did not actually move the defenders")
	# A legal interception can send the ball back toward the corner by
	# 750 ms. Judge the actual cross's maximum travel, not its last position.
	assert(max_ball_distance_from_corner > 150.0,
		"Live corner cross never travelled far enough before the interception")
	await _save_capture(match_node, "corner-cross-live-750ms", "VISUAL_CAPTURE_CORNER_CROSS_LIVE_750MS")
	match_node.set_process(true)

	match_node.debug_toggle_pause_menu()
	for _frame in range(4):
		await process_frame
	await _save_capture(match_node, "menu", "VISUAL_CAPTURE_MENU")

	# Full source atlases are review evidence too: every animation and every
	# authored frame must remain inspectable instead of trusting one runtime pose.
	await _save_texture_preview(
		"res://assets/players/fc_matthias_atlas.svg",
		"atlas-fc-matthias",
		"VISUAL_CAPTURE_ATLAS_FC_MATTHIAS",
	)
	await _save_texture_preview(
		"res://assets/players/real_enroque_atlas.svg",
		"atlas-real-enroque",
		"VISUAL_CAPTURE_ATLAS_REAL_ENROQUE",
	)
	for variant_index in range(2, 5):
		await _save_texture_preview(
			"res://assets/players/fc_matthias_v%d_atlas.svg" % variant_index,
			"atlas-fc-matthias-v%d" % variant_index,
			"VISUAL_CAPTURE_ATLAS_FC_MATTHIAS_V%d" % variant_index,
		)
		await _save_texture_preview(
			"res://assets/players/real_enroque_v%d_atlas.svg" % variant_index,
			"atlas-real-enroque-v%d" % variant_index,
			"VISUAL_CAPTURE_ATLAS_REAL_ENROQUE_V%d" % variant_index,
		)
	await _save_texture_preview(
		"res://assets/players/fc_matthias_keeper_atlas.svg",
		"atlas-fc-matthias-keeper",
		"VISUAL_CAPTURE_ATLAS_FC_MATTHIAS_KEEPER",
	)
	await _save_texture_preview(
		"res://assets/players/real_enroque_keeper_atlas.svg",
		"atlas-real-enroque-keeper",
		"VISUAL_CAPTURE_ATLAS_REAL_ENROQUE_KEEPER",
	)
	await _save_texture_preview(
		"res://assets/players/run_directions_v1/directional_run_v1.png",
		"atlas-directional-run",
		"VISUAL_CAPTURE_ATLAS_DIRECTIONAL_RUN",
	)
	# Inspect the actual eleven-player match, not a five-a-side stand-in.
	root.remove_child(match_node)
	match_node.queue_free()
	await process_frame
	var xi_match = packed.instantiate()
	xi_match.match_team_size = 11
	root.add_child(xi_match)
	for _frame in range(4):
		await process_frame
		await physics_frame
	assert(xi_match.debug_team_counts() == [11, 11])
	xi_match.debug_toggle_pause_menu()
	xi_match._open_pause_lineups()
	assert(xi_match._pause_lineup_rows(0).size() == 11)
	for _frame in range(4):
		await process_frame
	await _save_capture(xi_match, "lineup-own", "VISUAL_CAPTURE_LINEUP_OWN")
	xi_match._show_pause_lineup(1)
	assert(xi_match._pause_lineup_rows(1).size() == 11)
	for _frame in range(4):
		await process_frame
	await _save_capture(xi_match, "lineup-rival", "VISUAL_CAPTURE_LINEUP_RIVAL")
	xi_match._close_pause_lineups()
	xi_match.debug_toggle_pause_menu()
	xi_match.set_process(false)
	xi_match.set_physics_process(false)
	xi_match.kickoff_active = false
	xi_match.goal_restart_active = false
	xi_match.set_piece_active = false
	xi_match._toggle_performance_overlay()
	# Deterministic synthetic intervals for layout review, not live metrics.
	xi_match._sample_performance_frame(1000000)
	xi_match._sample_performance_frame(1016000)
	xi_match._sample_performance_frame(1066000)
	# Deliberate fixture displacement for layout review, NOT live metrics.
	var probe: Footballer = xi_match.teams[1][6]
	probe.global_position += Vector2(95.0, 0.0)
	xi_match.performance_refresh_seconds = 0.0
	xi_match._update_performance_overlay(0.0)
	assert(xi_match.performance_label.text.contains("95.0"))
	assert(xi_match.performance_label.text.contains("Saltos >80: 1"))
	assert(xi_match.performance_label.text.contains("Intervalo máx. 50.0 ms"))
	assert(xi_match.performance_label.text.contains(">33,3 ms: 1/2"))
	assert(xi_match.performance_label.text.contains("RIV %d" % probe.shirt_number))
	xi_match.presentation_3d.sync_presentation(0.0, "broadcast")
	await process_frame
	await _save_capture(xi_match, "xi-actor-motion-f2", "VISUAL_CAPTURE_XI_ACTOR_MOTION")
	xi_match._toggle_performance_overlay()
	quit(0)



func _assert_far_restart_hud_clearance(match_node: Node) -> void:
	var presenter: ChessFootball3DPresenter = match_node.presentation_3d
	assert(match_node.human_set_piece_available())
	assert(match_node.set_piece_player != null)
	assert(presenter.smoothed_restart_look_z < -2.6)
	var head := presenter.screen_position_for_world(
		match_node.set_piece_player.global_position, 1.65
	)
	var chyron_bottom: float = match_node.goal_label.position.y + match_node.goal_label.size.y
	assert(head.y >= chyron_bottom + 8.0,
		"Far-side restart taker's head collides with the match event chyron")



func _assert_near_throw_in_bounds(match_node: Node) -> void:
	var presenter: ChessFootball3DPresenter = match_node.presentation_3d
	var player: Footballer = match_node.set_piece_player
	assert(player != null and match_node.human_set_piece_available())
	assert(presenter.smoothed_restart_look_z > 5.0)
	var feet := presenter.screen_position_for_world(player.global_position, 0.05)
	var head := presenter.screen_position_for_world(player.global_position, 1.65)
	var canvas_size := match_node.get_viewport().get_visible_rect().size
	assert(head.x > 28.0 and head.x < canvas_size.x - 28.0)
	assert(head.y >= match_node.goal_label.position.y + match_node.goal_label.size.y + 8.0)
	assert(head.y < feet.y)
	# The selected-player disc is wider than the boots and projects lower
	# than its world-space centre. A 100 px ground margin keeps the whole
	# amber control ring visible in the 1280x720 Godot screenshot.
	assert(feet.y < canvas_size.y - 100.0,
		"Near touchline thrower's selection ring lacks bottom clearance")
	assert(feet.y > canvas_size.y * 0.56)



func _assert_near_corner_composition(match_node: Node) -> void:
	var presenter: ChessFootball3DPresenter = match_node.presentation_3d
	assert(match_node.human_set_piece_available())
	assert(match_node.set_piece_kind == "CÓRNER")
	assert(presenter.smoothed_restart_look_z > 2.5)
	assert(presenter.camera.position.z > ChessFootball3DPresenter.BROADCAST_DEPTH + 5.0)
	var take: Footballer = match_node.set_piece_player
	var screen: Vector2 = match_node.get_viewport().get_visible_rect().size
	var head := presenter.screen_position_for_world(take.global_position, 1.65)
	var feet := presenter.screen_position_for_world(take.global_position, 0.05)
	assert(head.x > 22.0 and head.x < screen.x - 22.0)
	assert(head.y >= match_node.goal_label.position.y + match_node.goal_label.size.y + 8.0)
	assert(feet.y < screen.y - 85.0, "Near corner taker's selection ring is cropped")
	assert(head.y < feet.y)
	var goal := presenter.screen_position_for_world(ChessFootballMath.goal_center(0), 1.15)
	assert(goal.x > 28.0 and goal.x < screen.x - 28.0)
	assert(goal.y > 150.0 and goal.y < screen.y - 60.0,
		"Near corner framing loses the goal mouth")
	var visible_receivers := 0
	for teammate in match_node.teams[0]:
		if teammate == take or teammate.role == "keeper" or teammate.sent_off:
			continue
		var point := presenter.screen_position_for_player(teammate)
		if point.x > 18.0 and point.x < screen.x - 18.0 and point.y > 145.0 and point.y < screen.y - 25.0:
			visible_receivers += 1
	assert(visible_receivers >= 2, "Near corner framing hides passing options")



# Live-flight assertion uses the rendered 3D ball height, not its flat
# simulation coordinate: a high cross must be visible above the crowd.
# After the initial flight, a legal catch or out-of-play restart ends the
# cross: subsequent screenshots show that state, not an in-flight ball.
func _assert_live_corner_ball_frame(match_node: Node, require_flight: bool = false) -> void:
	if match_node.debug_set_piece_active():
		assert(not require_flight, "Corner cross returned to a set piece before the initial flight")
		print("FOOTBALL_LIVE_CORNER_ENDED=restart")
		return
	if match_node.ball.carrier != null:
		assert(not require_flight, "Corner cross was caught before the initial flight")
		print("FOOTBALL_LIVE_CORNER_ENDED=interception")
		return
	var presenter: ChessFootball3DPresenter = match_node.presentation_3d
	var ball_screen := presenter.screen_position_for_world(
		match_node.ball.global_position,
		0.18 + float(match_node.ball.flight_height) * ChessFootball3DPresenter.WORLD_SCALE
	)
	var screen := match_node.get_viewport().get_visible_rect().size
	print("FOOTBALL_LIVE_CORNER_SCREEN=%s WORLD=%s HEIGHT=%.2f CAM=%s LOOK=%.2f CARRIER=%s" % [
		str(ball_screen), str(match_node.ball.global_position),
		float(match_node.ball.flight_height), str(presenter.camera.position),
		presenter.smoothed_restart_look_z, str(match_node.ball.carrier != null),
	])
	assert(ball_screen.x > 20.0 and ball_screen.x < screen.x - 20.0,
		"Live corner cross is offscreen horizontally")
	assert(ball_screen.y > 115.0 and ball_screen.y < screen.y - 28.0,
		"Live corner cross falls under the HUD or below the frame")

func _save_texture_preview(source_path: String, filename: String, marker: String) -> void:
	var texture := load(source_path) as Texture2D
	assert(texture != null, "No se pudo cargar atlas de Chess Football")
	var image := texture.get_image()
	assert(image != null and not image.is_empty(), "Atlas de Chess Football vacío")
	var path := "user://chess-football-%s.png" % filename
	var error := image.save_png(path)
	assert(error == OK, "No se pudo escribir preview de atlas")
	print("%s=%s" % [marker, ProjectSettings.globalize_path(path)])
	await process_frame

# Detail crops are taken from the same *actual* Godot Web renderer frame,
# not from an idealized atlas or a synthetic animation preview.
func _save_keeper_detail(match_node: Node, filename: String, marker: String, team_id: int = 0) -> void:
	await process_frame
	var viewport := match_node.get_viewport()
	var image := viewport.get_texture().get_image()
	var current_camera := viewport.get_camera_3d()
	assert(current_camera != null)
	var keeper: Footballer = match_node.teams[team_id][0]
	var sprite: AnimatedSprite3D = match_node.presentation_3d.player_sprites[keeper.get_instance_id()]
	var screen_point := current_camera.unproject_position(sprite.global_position)
	var region_width := 116
	var region_height := 144
	var x := clampi(int(screen_point.x) - region_width / 2, 0, image.get_width() - region_width)
	var y := clampi(int(screen_point.y) - region_height / 2, 0, image.get_height() - region_height)
	var closeup := image.get_region(Rect2i(x, y, region_width, region_height))
	closeup.resize(region_width * 4, region_height * 4, Image.INTERPOLATE_NEAREST)
	var path := "user://chess-football-%s.png" % filename
	assert(closeup.save_png(path) == OK)
	print("%s=%s" % [marker, ProjectSettings.globalize_path(path)])


func _save_capture(match_node: Node, filename: String, marker: String) -> void:
	await process_frame
	var image := match_node.get_viewport().get_texture().get_image()
	assert(image != null and not image.is_empty(), "No se pudo capturar Chess Football")
	var path := "user://chess-football-%s.png" % filename
	var error := image.save_png(path)
	assert(error == OK, "No se pudo escribir la captura de Chess Football")
	print("%s=%s" % [marker, ProjectSettings.globalize_path(path)])
