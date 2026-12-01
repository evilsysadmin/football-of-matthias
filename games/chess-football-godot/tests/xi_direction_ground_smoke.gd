extends SceneTree

# XI players are upright, grounded quads with a single directional/idle
# animation clock. Test from actual runtime transforms; the screenshot gate
# also checks that distant coloured player bodies remain visible.
func _initialize() -> void:
	var scene := load("res://main.tscn") as PackedScene
	assert(scene != null)
	var game = scene.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	var stage: ChessFootball3DPresenter = game.presentation_3d
	assert(stage != null and stage.xi_raster_meshes.size() == 22)
	# Resolve actual children once at construction, not by name per tick.
	assert(stage.player_ground_parts.size() == 22)
	for team in game.teams:
		for athlete: Footballer in team:
			var id: int = athlete.get_instance_id()
			var proxy: Node3D = stage.player_nodes[id]
			var parts: Array = stage.player_ground_parts[id]
			assert(parts.size() == 5)
			for index in range(5):
				assert(parts[index] == proxy.get_node(["ContactShadow", "ActiveDisc", "SetPieceReceiverDisc", "StaminaBack", "StaminaFill"][index]))

	# Compare actual bundled fallback silhouettes at identical render depth.
	# Any disparity here is an atlas/view scale problem, NOT perspective.
	for team_id in range(2):
		var sample: Footballer = game.teams[team_id][2]
		var driver: AnimatedSprite3D = stage.player_sprites[sample.get_instance_id()]
		for animation in [
			&"idle", &"idle_front", &"run", &"run_front", &"run_back",
			&"run_front_diagonal", &"run_back_diagonal", &"sprint",
			&"pass", &"shoot",
		]:
			if not driver.sprite_frames.has_animation(animation):
				continue
			driver.play(animation)
			driver.pause()
			var texture := driver.sprite_frames.get_frame_texture(animation, 0)
			var rect := (texture as ImageTexture).get_image().get_used_rect()
			var scale := stage._canonical_body_scale(driver, sample.role, team_id)
			var normalized_height := float(rect.size.y) * scale
			assert(absf(normalized_height - stage.CANONICAL_BODY_HEIGHT_PIXELS) < 8.0,
				"XI pose height drifted between teams, facing views or locomotion")
			print("FOOTBALL_XI_SIZE_AUDIT team=%d animation=%s opaque=%dx%d scaled_height=%.2f" % [
				team_id, String(animation), rect.size.x, rect.size.y,
				normalized_height,
			])

	assert(is_equal_approx(stage.outfield_display_scale(11, "forward"), 0.90))
	assert(stage.outfield_display_scale(11, "keeper") == 1.0)
	assert(stage.outfield_display_scale(5, "forward") == 1.0)
	for team_id in range(2):
		var outfield: Footballer = game.teams[team_id][1]
		var keeper: Footballer = game.teams[team_id][0]
		var driver: AnimatedSprite3D = stage.player_sprites[outfield.get_instance_id()]
		var keeper_driver: AnimatedSprite3D = stage.player_sprites[keeper.get_instance_id()]
		assert(is_equal_approx(driver.pixel_size, stage.PLAYER_PIXEL_SIZE * 0.90))
		assert(is_equal_approx(keeper_driver.pixel_size, stage.PLAYER_PIXEL_SIZE))
		var contact := stage.player_nodes[outfield.get_instance_id()].get_node("ContactShadow") as MeshInstance3D
		assert((contact.mesh as QuadMesh).size.is_equal_approx(Vector2(0.74, 0.46) * 0.90))

	# The XI ball is visually proportional to the approved sprites, while
	# its collision/possession authority and the legacy 5v5 remain unchanged.
	var xi_ball_mesh := stage.ball_node.mesh as SphereMesh
	assert(xi_ball_mesh != null)
	assert(is_equal_approx(
		xi_ball_mesh.radius, ChessFootball3DPresenter.XI_BALL_VISUAL_RADIUS
	))
	assert(is_equal_approx(xi_ball_mesh.height, xi_ball_mesh.radius * 2.0))
	var xi_shadow_mesh := stage.ball_shadow.mesh as CylinderMesh
	assert(xi_shadow_mesh != null)
	assert(is_equal_approx(xi_shadow_mesh.top_radius, ChessFootball3DPresenter.XI_BALL_SHADOW_RADIUS))
	assert(is_equal_approx(xi_shadow_mesh.bottom_radius, ChessFootball3DPresenter.XI_BALL_SHADOW_RADIUS))
	var authoritative_ball_position: Vector2 = game.ball.global_position
	var authoritative_ball_velocity: Vector2 = game.ball.velocity
	stage.sync_presentation(0.0, "broadcast")
	assert(is_equal_approx(
		stage.ball_node.position.y,
		xi_ball_mesh.radius + ChessFootball3DPresenter.BALL_VISUAL_GROUND_CLEARANCE
	))
	assert(game.ball.global_position == authoritative_ball_position)
	assert(game.ball.velocity == authoritative_ball_velocity)

	# Covers both teams, vertical directions, the original lateral run,
	# stationary idle, and tactical/broadcast camera tilt. No R2 required.
	for mode in ["broadcast", "tactical"]:
		for direction in [Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Vector2.ZERO]:
			for team_id in range(2):
				var player: Footballer = game.teams[team_id][1]
				var key: int = player.get_instance_id()
				player.action_lock_seconds = 0.0
				player.velocity = direction * player.base_speed
				player._sync_locomotion(false)
				stage.sync_presentation(1.0 / 60.0, mode)
				var sprite: AnimatedSprite3D = stage.player_sprites[key]
				var expected_view := ChessFootballRunDirection.view_for_velocity(
					player.velocity, String(stage.player_run_views.get(key, "front"))
				)
				var expected := ChessFootballRunDirection.animation_for(
					StringName(player.visual.animation), expected_view
				)
				if sprite.sprite_frames.has_animation(expected):
					assert(sprite.animation == expected)
				var quad: MeshInstance3D = stage.xi_raster_meshes[key]
				assert(quad.is_visible_in_tree())
				var material := quad.material_override as StandardMaterial3D
				assert(material != null)
				var tactical: bool = mode == "tactical"
				assert(material.billboard_mode == (
					BaseMaterial3D.BILLBOARD_ENABLED if tactical
					else BaseMaterial3D.BILLBOARD_FIXED_Y
				))
				# Otherwise the driver scale updates but the GPU billboard
				# silently drops that scale, recreating the old fat diagonals.
				assert(material.billboard_keep_scale,
					"XI billboard must preserve actual per-orientation raster size")
				assert(material.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST)
				assert(material.alpha_scissor_threshold < 0.05)
				var actual_frame: Texture2D = stage._xi_frame_texture(player, sprite)
				assert(actual_frame != null)
				# The identity-owned jersey is the ONLY deliberate exception
				# to exact source texture identity. Rear-facing frames use
				# a rendered COPY, with same bounds/boots/alpha silhouette;
				# every front, side and non-rear action remains untouched.
				var rear_ink: bool = (
					String(sprite.animation).ends_with("_back")
					or String(sprite.animation).ends_with("_back_diagonal")
				)
				if rear_ink and player.shirt_number > 0:
					assert(material.albedo_texture != actual_frame)
					assert(material.albedo_texture.get_size() == actual_frame.get_size())
					assert(material.albedo_texture.get_image().get_used_rect() ==
						actual_frame.get_image().get_used_rect())
					var numbered_pixels: PackedByteArray = material.albedo_texture.get_image().get_data()
					var source_pixels: PackedByteArray = actual_frame.get_image().get_data()
					if numbered_pixels == source_pixels:
						var source_png: String = "user://xi-dorsal-empty-source.png"
						var rendered_png: String = "user://xi-dorsal-empty-rendered.png"
						assert(actual_frame.get_image().save_png(source_png) == OK)
						assert(material.albedo_texture.get_image().save_png(rendered_png) == OK)
						print("FOOTBALL_XI_DORSAL_EMPTY_SOURCE=" +
							ProjectSettings.globalize_path(source_png))
						print("FOOTBALL_XI_DORSAL_EMPTY_RENDERED=" +
							ProjectSettings.globalize_path(rendered_png))
						print("FOOTBALL_XI_DORSAL_EMPTY_PIXELS mode=%s team=%d shirt=%d animation=%s source=%d used=%s" % [
							mode, team_id, player.shirt_number, String(sprite.animation),
							actual_frame.get_instance_id(), str(actual_frame.get_image().get_used_rect())
						])
					assert(numbered_pixels != source_pixels,
						"Rendered back must have real shirt ink, not merely another texture instance")
				else:
					assert(material.albedo_texture == actual_frame)
				assert(quad.scale == sprite.scale)
				var frame_foot := ChessFootballSpriteBank.frame_bottom(actual_frame)
				var half_height := float(actual_frame.get_height()) * 0.5
				var foot_extent: float = (frame_foot - half_height) * sprite.pixel_size * sprite.scale.y
				var up_axis: Vector3 = (
					stage.camera.global_transform.basis.y.normalized() if tactical
					else Vector3.UP
				)
				var right_axis: Vector3 = stage.camera.global_transform.basis.x.normalized()
				if not tactical:
					right_axis.y = 0.0
					right_axis = right_axis.normalized()
				var required_offset: Vector3 = stage.xi_rotated_foot_anchor_offset(
					stage.camera, actual_frame, sprite.pixel_size, sprite.scale.y,
					quad.rotation.z, tactical
				)
				assert(quad.position.is_equal_approx(sprite.position + required_offset))
				if direction != Vector2.ZERO:
					# At the far touchline a deliberately damped lean must remain
					# nonzero; requiring the old full 2° there rejected the fix.
					var body_depth: float = stage.perspective_body_scale(
						stage.camera, stage.player_nodes[key].global_position
					)
					var min_lean := deg_to_rad(
						2.0 * stage.xi_distant_stride_weight(body_depth)
					)
					assert(absf(quad.rotation.z) >= min_lean,
						"Running XI pose must retain a depth-calibrated tilted billboard")
				else:
					assert(absf(quad.rotation.z) < 0.001)
				# The GPU rotates the billboard, so reconstruct its lowest opaque
				# pixel using the same local lean and camera axes as the renderer.
				# An unrotated foot estimate can hide a genuine floating runner.
				var boot_world: Vector3 = (
					quad.global_position
					+ (right_axis * sin(quad.rotation.z) - up_axis * cos(quad.rotation.z)) * foot_extent
				)
				var shadow := stage.player_nodes[key].get_node("ContactShadow") as MeshInstance3D
				# The far-side shadow must grow with the same compensation as
				# its visible XI body; otherwise the player appears airborne.
				var expected_depth: float = (
					stage.xi_projected_body_scale(stage.camera, stage.player_nodes[key].global_position)
					if mode == "broadcast"
					else stage.perspective_body_scale(stage.camera, stage.player_nodes[key].global_position)
				)
				# Fast-path and original camera projection must be numerically
				# identical for both teams/views/lanes: no size or boot drift.
				if mode == "broadcast":
					var cached_reference: float = stage.xi_projected_reference_pixels(stage.camera)
					assert(cached_reference > 0.0)
					var cached_depth: float = stage.xi_projected_body_scale(
						stage.camera, stage.player_nodes[key].global_position, cached_reference
					)
					assert(is_equal_approx(expected_depth, cached_depth))
				assert(is_equal_approx(shadow.scale.x, expected_depth))
				assert(is_equal_approx(shadow.scale.z, expected_depth))
				var shadow_world := shadow.global_position
				assert(absf(boot_world.y - shadow_world.y) < 0.050,
					"Boots float above the shadow in " + mode + " " + String(expected))
				var boot_pixel := stage.camera.unproject_position(boot_world)
				var shadow_pixel := stage.camera.unproject_position(shadow_world)
				assert(absf(boot_pixel.y - shadow_pixel.y) < 4.0,
					"Projected boots visibly detach from grass: " + mode)
				assert(stage.player_nodes[key].get_node_or_null("XI_KitSculpt") == null
					or not stage.player_nodes[key].get_node("XI_KitSculpt").visible)
	# Move a single runner from far to near turf. The body's depth
	# compensation and the contact mark must track the *same* ratio.
	var winger: Footballer = game.teams[1][4]
	var winger_key: int = winger.get_instance_id()
	winger.action_lock_seconds = 0.0
	winger.velocity = Vector2.RIGHT * winger.base_speed
	winger._sync_locomotion(false)
	var center_x: float = game.match_pitch.get_center().x
	winger.global_position = Vector2(center_x, game.match_pitch.position.y + 110.0)
	stage.sync_presentation(0.0, "broadcast")
	var far_body_scale: float = stage.player_sprites[winger_key].scale.x
	var far_shadow_scale: float = (
		stage.player_nodes[winger_key].get_node("ContactShadow") as MeshInstance3D
	).scale.x
	var marker_proxy: Node3D = stage.player_nodes[winger_key]
	var active_ring := marker_proxy.get_node("ActiveDisc") as MeshInstance3D
	var receiver_ring := marker_proxy.get_node("SetPieceReceiverDisc") as MeshInstance3D
	var far_ring_scale: float = active_ring.scale.x
	assert(is_equal_approx(far_ring_scale, far_shadow_scale))
	assert(is_equal_approx(receiver_ring.scale.x, far_shadow_scale))
	assert(is_equal_approx(active_ring.scale.z, far_shadow_scale))
	assert(is_equal_approx(receiver_ring.scale.z, far_shadow_scale))
	assert(is_equal_approx(active_ring.scale.y, 1.0))
	winger.global_position = Vector2(center_x, game.match_pitch.end.y - 110.0)
	stage.sync_presentation(0.0, "broadcast")
	var near_body_scale: float = stage.player_sprites[winger_key].scale.x
	var near_shadow_scale: float = (
		stage.player_nodes[winger_key].get_node("ContactShadow") as MeshInstance3D
	).scale.x
	var near_ring_scale: float = active_ring.scale.x
	assert(is_equal_approx(near_ring_scale, near_shadow_scale))
	assert(is_equal_approx(receiver_ring.scale.x, near_shadow_scale))
	assert(is_equal_approx(active_ring.scale.z, near_shadow_scale))
	assert(is_equal_approx(receiver_ring.scale.z, near_shadow_scale))
	assert(far_body_scale > near_body_scale)
	assert(far_shadow_scale > near_shadow_scale)
	assert(far_ring_scale > near_ring_scale)
	# A ring should stay proportionate to its actor, rather than shrink
	# on the far touchline while the approved body scales to stay readable.
	var far_ring_to_body: float = far_ring_scale / far_body_scale
	var near_ring_to_body: float = near_ring_scale / near_body_scale
	assert(absf(far_ring_to_body / near_ring_to_body - 1.0) < 0.08)
	# Only additional synthetic motion fades with distance. Both runners
	# keep their approved atlas, identical locomotion phase and actual pace.
	assert(is_equal_approx(stage.xi_distant_stride_weight(0.80), 1.0))
	assert(is_equal_approx(stage.xi_distant_stride_weight(1.00), 1.0))
	assert(stage.xi_distant_stride_weight(1.25) < 1.0)
	assert(is_equal_approx(stage.xi_distant_stride_weight(1.80), 0.35))
	var far_weight: float = stage.xi_distant_stride_weight(far_shadow_scale)
	var near_weight: float = stage.xi_distant_stride_weight(near_shadow_scale)
	assert(far_weight < near_weight)
	# Fix the sub-frame phase and hold the same runner/velocity at both
	# depth extremes; the projected lean must be milder on the far side.
	winger.global_position = Vector2(center_x, game.match_pitch.position.y + 110.0)
	stage.sync_presentation(0.0, "broadcast")
	stage.outfield_visual_phases[winger_key] = 1.50
	stage.sync_presentation(0.0, "broadcast")
	var far_sprite: AnimatedSprite3D = stage.player_sprites[winger_key]
	var far_lean: float = absf(far_sprite.rotation.z)
	winger.global_position = Vector2(center_x, game.match_pitch.end.y - 110.0)
	stage.sync_presentation(0.0, "broadcast")
	var near_sprite: AnimatedSprite3D = stage.player_sprites[winger_key]
	var near_lean: float = absf(near_sprite.rotation.z)
	assert(far_lean < near_lean)
	# Existing tilted-boot anchoring must remain true at BOTH depth extremes.
	for point in [
		Vector2(center_x, game.match_pitch.position.y + 110.0),
		Vector2(center_x, game.match_pitch.end.y - 110.0),
	]:
		winger.global_position = point
		stage.sync_presentation(0.0, "broadcast")
		var frame: Texture2D = stage._xi_frame_texture(winger, near_sprite)
		var contact_y: float = (
			ChessFootballSpriteBank.frame_bottom(frame) - float(frame.get_height()) * 0.5
		) * near_sprite.pixel_size * near_sprite.scale.y
		var quad: MeshInstance3D = stage.xi_raster_meshes[winger_key]
		var shadow: MeshInstance3D = stage.player_nodes[winger_key].get_node("ContactShadow")
		var boot_world: Vector3 = (
			quad.global_position
			+ (Vector3.RIGHT * sin(quad.rotation.z) - Vector3.UP * cos(quad.rotation.z)) * contact_y
		)
		assert(absf(boot_world.y - shadow.global_position.y) < 0.050)

	# The contact decal tracks camera perspective exactly; the raster's
	# *additional* width squash now eases by depth (a few percent). Do not
	# demand identical ratios from two deliberately different transforms.
	var shadow_ratio: float = far_shadow_scale / near_shadow_scale
	var body_ratio: float = far_body_scale / near_body_scale
	assert(absf(body_ratio / shadow_ratio - 1.0) < 0.05)
	# XI-only pose clock follows real travel distance, not a near-fixed
	# 2D animation speed. Slowing down must slow the feet without altering
	# physical velocity or the older 5v5 / keeper clocks.
	assert(is_equal_approx(stage.xi_outfield_stride_advance(0.0, 0.2, 8, 12.0, false), 0.0))
	assert(is_equal_approx(stage.xi_outfield_stride_advance(250.0, 0.0, 8, 12.0, false), 0.0))
	# At normal refresh the distance-driven cadence must remain exact.
	var cadence_delta := 1.0 / 60.0
	var slow_advance := stage.xi_outfield_stride_advance(75.0, cadence_delta, 8, 12.0, false)
	var run_advance := stage.xi_outfield_stride_advance(250.0, cadence_delta, 8, 12.0, false)
	var sprint_advance := stage.xi_outfield_stride_advance(335.0, cadence_delta, 8, 15.0, true)
	assert(run_advance > slow_advance * 3.0)
	assert(sprint_advance > run_advance)
	assert(is_equal_approx(
		stage.xi_outfield_stride_advance(250.0, cadence_delta, 12, 18.0, false)
		/ run_advance, 1.5
	))
	assert(is_equal_approx(stage.xi_outfield_stride_advance(10000.0, cadence_delta, 8, 12.0, false), 12.0 * 1.35 * cadence_delta))
	# At low refresh a carrier, like an off-ball runner, must not skip
	# authored poses. The old 1.62-frame expectation contradicted that.
	assert(is_equal_approx(stage.xi_outfield_stride_advance(10000.0, 0.10, 8, 12.0, false), 0.99))
	# At ordinary 60 Hz the short XI off-ball cycle still follows real
	# support speed exactly. At a slower Web tick it must NEVER jump over
	# any painted frame, even if a sprint consumes several stride pixels.
	var visual_delta := 1.0 / 60.0
	var old_support: float = stage.xi_outfield_stride_advance(175.0, visual_delta, 12, 18.0, false)
	var new_support: float = stage.xi_offball_stride_advance(175.0, visual_delta, 12, 18.0, false)
	assert(new_support > old_support * 1.4)
	assert(is_equal_approx(
		new_support, 175.0 * 12.0 / stage.XI_OFFBALL_RUN_CYCLE_PX * visual_delta
	))
	assert(stage.xi_offball_stride_advance(0.0, 0.1, 12, 18.0, false) == 0.0)
	assert(stage.xi_offball_stride_advance(175.0, 0.0, 12, 18.0, false) == 0.0)
	assert(stage.xi_offball_stride_advance(330.0, visual_delta, 12, 22.5, true) >
		stage.xi_outfield_stride_advance(330.0, visual_delta, 12, 22.5, true))
	assert(is_equal_approx(
		stage.xi_offball_stride_advance(10000.0, 0.1, 12, 18.0, false), 0.99
	))
	assert(stage.xi_offball_stride_advance(330.0, 1.0 / 15.0, 12, 22.5, true) <= 0.99)

	var runner: Footballer = game.teams[0][2]
	var runner_key: int = runner.get_instance_id()
	var runner_sprite: AnimatedSprite3D = stage.player_sprites[runner_key]
	runner.action_lock_seconds = 0.0
	runner.velocity = Vector2.RIGHT * runner.base_speed * 0.30
	runner._sync_locomotion(false)
	stage.outfield_visual_names.erase(runner_key)
	stage.outfield_visual_phases.erase(runner_key)
	stage._sync_visible_animation(runner_key, runner, runner_sprite, &"run", 0.0)
	stage.outfield_visual_phases[runner_key] = 0.0
	stage._sync_visible_animation(runner_key, runner, runner_sprite, &"run", visual_delta)
	var slow_phase: float = stage.outfield_visual_phases[runner_key]
	runner.velocity = Vector2.RIGHT * runner.base_speed
	runner._sync_locomotion(false)
	stage.outfield_visual_phases[runner_key] = 0.0
	stage._sync_visible_animation(runner_key, runner, runner_sprite, &"run", visual_delta)
	var fast_phase: float = stage.outfield_visual_phases[runner_key]
	# A bounded high-speed frame clock saturates at 1.35× authored FPS.
	# Pace ratings above the neutral 250 px/s should not be forced to
	# exceed that cap just to satisfy the old >3.0 acceleration heuristic.
	assert(fast_phase > slow_phase * 2.65)
	assert(is_equal_approx(
		fast_phase, stage.xi_offball_stride_advance(
			runner.base_speed, visual_delta, runner_sprite.sprite_frames.get_frame_count(&"run"),
			runner_sprite.sprite_frames.get_animation_speed(&"run"), false
		)
	))
	# Rendering cadence must not mutate physics or move any actor.
	assert(is_equal_approx(runner.velocity.length(), runner.base_speed))
	# Exercise the real XI presenter with test-only copied textures.
	# These rows are routing fixtures, NOT new authored art.
	game.kickoff_active = false
	game.goal_restart_active = false
	game.set_piece_active = false
	for club in range(2):
		var kicker: Footballer = game.teams[club][10]
		var key: int = kicker.get_instance_id()
		var sprite: AnimatedSprite3D = stage.player_sprites[key]
		var original_bank := sprite.sprite_frames
		var bank := original_bank.duplicate() as SpriteFrames
		sprite.sprite_frames = bank
		kicker.velocity = Vector2.ZERO
		kicker.play_action("shoot", 0.8, "chip")
		stage.sync_presentation(0.0, "broadcast")
		assert(sprite.animation == &"shoot")
		var sample := bank.get_frame_texture(&"shoot", 0)
		bank.add_animation(&"shoot_chip")
		bank.set_animation_loop(&"shoot_chip", false)
		for frame in range(7):
			bank.add_frame(&"shoot_chip", sample)
		assert(stage.xi_shot_variant_animation(bank, "chip") == &"shoot")
		bank.add_frame(&"shoot_chip", sample)
		bank.set_animation_loop(&"shoot_chip", true)
		assert(stage.xi_shot_variant_animation(bank, "chip") == &"shoot")
		bank.set_animation_loop(&"shoot_chip", false)
		assert(stage.xi_shot_variant_animation(bank, "chip") == &"shoot_chip")
		assert(stage.xi_shot_variant_animation(bank, "unknown") == &"shoot")
		kicker.play_action("shoot", 0.8, "chip")
		var position: Vector2 = kicker.global_position
		stage.sync_presentation(0.0, "broadcast")
		assert(sprite.animation == &"shoot_chip" and sprite.frame == 0)
		kicker.advance_action_clock(0.4)
		stage.sync_presentation(0.0, "broadcast")
		assert(sprite.animation == &"shoot_chip" and sprite.frame >= 3)
		assert(kicker.global_position == position and kicker.visual.animation == &"shoot")
		kicker.advance_action_clock(0.5)
		stage.sync_presentation(0.0, "broadcast")
		assert(sprite.animation != &"shoot_chip")
		sprite.sprite_frames = original_bank
	print("FOOTBALL_XI_SHOT_VARIANT_ROUTING_OK both_clubs=true incomplete_fallback=true action_clock=true")
	# Lower-flank broadcast camera: the direct solver must preserve the
	# old perspective guarantee, including different lens/viewport sizes.
	var line_z: float = game.match_pitch.size.y * 0.5 * stage.WORLD_SCALE
	for lens in [37.5, 41.0, 44.0]:
		for height in [720.0, 1080.0]:
			for depth in [30.26, 34.0]:
				var camera_pose := Vector3(0.0, 14.112, depth)
				var original := -0.85
				var margin := stage.XI_BROADCAST_NEAR_LINE_MARGIN_PX
				var safe: float = stage.xi_broadcast_near_line_safe_look_z(camera_pose, lens, height, line_z, original, margin)
				var lower := original
				var upper := minf(depth - 0.5, line_z + 8.0)
				if stage.xi_broadcast_line_screen_y(camera_pose, original, line_z, lens, height) <= height - margin:
					upper = original
				else:
					for step in range(16):
						var middle := (lower + upper) * 0.5
						if stage.xi_broadcast_line_screen_y(camera_pose, middle, line_z, lens, height) > height - margin:
							lower = middle
						else:
							upper = middle
				assert(absf(safe - upper) < 0.002)
				assert(stage.xi_broadcast_line_screen_y(camera_pose, safe, line_z, lens, height) <= height - margin + 0.02)
	# Sweep through the old 0.98 cliff in small steps and back. A fixed
	# correction of 6 stage units used to jump in one frame at that edge.
	var prior: float = stage.xi_near_line_live_correction(0.0, 6.0, 0.64)
	for step in range(1, 361):
		var weight: float = 0.64 + float(step) * 0.001
		var corrected: float = stage.xi_near_line_live_correction(0.0, 6.0, weight)
		assert(corrected >= prior and corrected - prior < 0.03)
		prior = corrected
	assert(is_equal_approx(prior, 6.0))
	assert(stage.xi_near_line_live_correction(8.0, 6.0, 1.0) == 8.0)
	print("FOOTBALL_XI_NEAR_FLANK_CAMERA_OK direct_projection=true continuous_guard=true full_margin=true")
	# Cached CPU silhouette metrics must match the former GPU readback
	# exactly, including a cold body-scale cache on each new run view.
	for club in range(2):
		var athlete: Footballer = game.teams[club][2]
		var driver: AnimatedSprite3D = stage.player_sprites[athlete.get_instance_id()]
		for animation in [&"run", &"run_front", &"run_back", &"run_front_diagonal", &"run_back_diagonal"]:
			if not driver.sprite_frames.has_animation(animation):
				continue
			driver.play(animation)
			driver.pause()
			var count := driver.sprite_frames.get_frame_count(animation)
			var heights: Array[float] = []
			var samples := [0, 3, 6] if count == 8 else [0, 4, 8]
			for frame in samples:
				var texture := driver.sprite_frames.get_frame_texture(animation, frame) as ImageTexture
				assert(texture != null)
				var measured := float(texture.get_image().get_used_rect().size.y)
				assert(ChessFootballSpriteBank.frame_height(texture) == measured)
				heights.append(measured)
			heights.sort()
			var expected: float = stage.normalized_body_scale(heights[1])
			stage.body_scale_cache.clear()
			assert(is_equal_approx(stage._canonical_body_scale(driver, athlete.role, club), expected))
	print("FOOTBALL_XI_CACHED_BODY_HEIGHT_OK both_clubs=true exact_geometry=true cold_cache=true")
	# The actual kickoff timer owns the wind-up. Native fixture installs
	# a test-only 16-frame bank to exercise the Dense routing, without
	# claiming these copied frames are the reviewed Web art.
	assert(stage.xi_kickoff_windup_frame(8, 0.1, 0.18) == -1)
	assert(stage.xi_kickoff_windup_frame(16, 0.20, 0.18) == -1)
	assert(stage.xi_kickoff_windup_frame(16, 0.18, 0.18) == 0)
	assert(stage.xi_kickoff_windup_frame(16, 0.001, 0.18) == 6)
	var was_dense: bool = stage._dense_live_outfield_installed
	for club in range(2):
		game._prepare_kickoff(club, true)
		var taker: Footballer = game.ball.carrier
		var driver: AnimatedSprite3D = stage.player_sprites[taker.get_instance_id()]
		var original_bank := driver.sprite_frames
		var bank := original_bank.duplicate() as SpriteFrames
		var sample := bank.get_frame_texture(&"pass", 0)
		bank.clear(&"pass")
		for pose in range(16):
			bank.add_frame(&"pass", sample)
		bank.set_animation_loop(&"pass", false)
		driver.sprite_frames = bank
		stage._dense_live_outfield_installed = true
		var center: Vector2 = game.match_pitch.get_center()
		assert(game.ball.global_position.is_equal_approx(center))
		game._update_kickoff(game.KICKOFF_FREEZE_SECONDS - 0.12)
		stage.sync_presentation(0.0, "broadcast")
		assert(game.kickoff_active and game.ball.carrier == taker)
		assert(driver.animation == &"pass" and driver.frame < stage.DENSE_PASS_CONTACT_FRAME)
		game._update_kickoff(0.13)
		stage.sync_presentation(0.0, "broadcast")
		assert(not game.kickoff_active and game.ball.carrier == null)
		assert(driver.animation == &"pass" and driver.frame == stage.DENSE_PASS_CONTACT_FRAME)
		assert(game.ball.global_position.is_equal_approx(center))
		assert(is_equal_approx(game.ball.velocity.length(), game.KICKOFF_AI_PASS_POWER))
		driver.sprite_frames = original_bank
		stage._dense_live_outfield_installed = was_dense
	print("FOOTBALL_XI_KICKOFF_CONTACT_OK both_clubs=true windup=true real_release=true fallback=true")
	# Rival throw-ins are now real visible dead-ball retrievals, not an
	# instant foot pass. Exercise both actual XI touchlines and check that
	# the camera includes the single out-of-play ball and the ready taker.
	var throw_pitch: Rect2 = game.match_pitch
	for side in [-1.0, 1.0]:
		var inward := Vector2(0.0, -side)
		var line := throw_pitch.get_center() + Vector2(0.0, side * throw_pitch.size.y * 0.5)
		var spot: Vector2 = line + inward * game.RESTART_TOUCHLINE_INSET
		var exit_point := line - inward * 32.0
		assert(is_equal_approx(stage.broadcast_restart_look_z(true, 1, "SAQUE DE BANDA", spot, throw_pitch), stage.broadcast_restart_look_z(true, 0, "SAQUE DE BANDA", spot, throw_pitch)))
		assert(stage.broadcast_restart_look_z(true, 1, "CÓRNER", spot, throw_pitch) == stage.BROADCAST_BASE_LOOK_Z)
		assert(stage.broadcast_restart_look_z(false, 1, "SAQUE DE BANDA", spot, throw_pitch) == stage.BROADCAST_BASE_LOOK_Z)
		assert(stage.broadcast_restart_look_z(true, 1, "SAQUE DE BANDA", spot) == stage.BROADCAST_BASE_LOOK_Z)
		game._prepare_set_piece("SAQUE DE BANDA", 1, spot, exit_point)
		assert(game.ball.carrier == null)
		for settle in range(3):
			stage.sync_presentation(1.0, "broadcast")
		var canvas: Vector2 = game.get_viewport().get_visible_rect().size
		var ball_px := stage.camera.unproject_position(stage.ball_node.global_position)
		assert(ball_px.y > 0.0 and ball_px.y < canvas.y)
		for tick in range(600):
			if game.xi_throw_phase == "ready":
				break
			game._update_set_piece(0.05)
		assert(game.xi_throw_phase == "ready")
		for settle in range(3):
			stage.sync_presentation(1.0, "broadcast")
		var feet := stage.screen_position_for_world(game.set_piece_player.global_position, 0.05)
		var head := stage.screen_position_for_world(game.set_piece_player.global_position, 1.65)
		assert(feet.y > 0.0 and feet.y < canvas.y)
		assert(head.y > 0.0 and head.y < feet.y)
		game.debug_force_set_piece_ready()
		assert(not game.set_piece_active)
	print("FOOTBALL_XI_RIVAL_THROW_CAMERA_OK both_touchlines=true legacy_unchanged=true")
	# 5v5 stays on the original Sprite3D renderer and has no XI quads.
	var small = scene.instantiate()
	small.match_team_size = 5
	root.add_child(small)
	await process_frame
	await process_frame
	assert(small.presentation_3d.xi_raster_meshes.is_empty())
	assert(small.presentation_3d.player_ground_parts.size() == 10)
	var small_player: Footballer = small.teams[1][1]
	small_player.velocity = Vector2.ZERO
	small_player.action_lock_seconds = 0.0
	small_player._sync_locomotion(false)
	small.presentation_3d.sync_presentation(0.0, "broadcast")
	var small_shadow := small.presentation_3d.player_nodes[
		small_player.get_instance_id()
	].get_node("ContactShadow") as MeshInstance3D
	assert(is_equal_approx(small_shadow.scale.x, 1.0))
	assert(is_equal_approx(small_shadow.scale.z, 1.0))
	var small_marker: Node3D = small.presentation_3d.player_nodes[
		small_player.get_instance_id()
	]
	assert((small_marker.get_node("ActiveDisc") as MeshInstance3D).scale == Vector3.ONE)
	assert((small_marker.get_node("SetPieceReceiverDisc") as MeshInstance3D).scale == Vector3.ONE)
	print("FOOTBALL_XI_DIRECTION_GROUND_OK clubs=2 views=4 cameras=2 boot_gap_px_lt_4 shadow_depth=1 markers_match_body=1 small_unchanged=1")
	quit(0)
