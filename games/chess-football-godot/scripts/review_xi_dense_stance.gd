extends SceneTree

# Real XI match-camera review of the standing pose and the standing tackle
# for the live Dense bank.
# args: directions_dir dense_dir falls_dir output_dir. Same frozen kickoff,
# cameras and actors: "before" holds run frame zero, "after" the stance.
# This script never downloads, activates or writes artwork.
const Pack = preload("res://scripts/football_dense_direction_pack.gd")
const Falls = preload("res://scripts/football_dense_fall_pack.gd")
const Bank = preload("res://scripts/football_dense_run_bank.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	assert(args.size() == 4)
	assert(DirAccess.make_dir_recursive_absolute(args[3]) == OK)
	var game = (load("res://main.tscn") as PackedScene).instantiate()
	game.match_team_size = 11
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	var stage: ChessFootball3DPresenter = game.presentation_3d
	var rows := Pack.load_pack(func(_club: int, view: String, filename: String) -> PackedByteArray:
		return FileAccess.get_file_as_bytes(args[1 if view == "front_diagonal" else 0].path_join(filename)))
	var falls := Falls.load_pack(func(filename: String) -> PackedByteArray:
		return FileAccess.get_file_as_bytes(args[2].path_join(filename)))
	assert(rows.size() == 2 and falls.size() == 2)
	var kicks := {}
	for club in range(2):
		var actions := {}
		for action in ChessFootballDenseV1R2.ACTIONS:
			var meta := ChessFootballDenseV1R2.sheet_meta(club, action)
			actions[action] = ChessFootballDenseV1R2.frames_from_image(
				ChessFootballR2AtlasLoader.decode_verified_webp(
					FileAccess.get_file_as_bytes(args[1].path_join(String(meta["url"]).get_file())),
					meta, ChessFootballDenseV1R2.TRUSTED_ROOT), 16)
			assert(actions[action].size() == 16)
		kicks[club] = actions
	assert(Bank.install_all(game.teams, stage.player_sprites, stage.outfield_visual_phases,
		stage.outfield_visual_names, rows, false, kicks, falls))
	stage._dense_live_outfield_installed = true
	stage.body_scale_cache.clear()
	stage.tone_gain_cache.clear()

	var checked := 0
	for club in range(2):
		for view: String in Bank.VIEWS:
			var source := Bank.stance_source(club, view)
			var row: Array = rows[club]["back"] if source[0] == "run_back" else kicks[club][&"pass"]
			var texture: Texture2D = row[source[1]]
			_assert_planted(texture, club, view)
			var driver: AnimatedSprite3D = stage.player_sprites[game.teams[club][6].get_instance_id()]
			var idle := ChessFootballRunDirection.animation_for(&"idle", view)
			assert(driver.sprite_frames.get_frame_texture(idle, 0) == texture)
			# No body-size pop between the stance and the row it came from.
			driver.play(idle)
			driver.pause()
			var standing: float = stage._canonical_body_scale(driver, "", club)
			driver.play(StringName(source[0]))
			driver.pause()
			assert(is_equal_approx(standing, stage._canonical_body_scale(driver, "", club)))
			checked += 1

	for athlete: Footballer in game.teams[0] + game.teams[1]:
		athlete.set_process(false)
		athlete.set_physics_process(false)
		athlete.velocity = Vector2.ZERO
		athlete.action_lock_seconds = 0.0
	var positions: Array[Vector2] = []
	for athlete: Footballer in game.teams[0] + game.teams[1]:
		positions.append(athlete.global_position)
	var captures := 0
	for phase in ["before", "after"]:
		for club in range(2):
			for athlete: Footballer in game.teams[club]:
				if athlete.role == "keeper":
					continue
				var frames: SpriteFrames = stage.player_sprites[athlete.get_instance_id()].sprite_frames
				for view: String in Bank.VIEWS:
					frames.set_frame(ChessFootballRunDirection.animation_for(&"idle", view), 0,
						rows[club][view][0] if phase == "before" else Bank.stance_texture(frames, club, view))
		for mode in ["broadcast", "tactical"]:
			for facing in ["kickoff", "all"]:
				_face(game, stage, facing)
				stage._sync_camera(10.0, mode)
				stage.sync_presentation(0.0, mode)
				await process_frame
				await RenderingServer.frame_post_draw
				var name := "stance-%s-%s-%s.png" % [facing, mode, phase]
				assert(game.get_viewport().get_texture().get_image().save_png(args[3].path_join(name)) == OK)
				captures += 1
	var index := 0
	for athlete: Footballer in game.teams[0] + game.teams[1]:
		assert(athlete.global_position == positions[index] and athlete.velocity == Vector2.ZERO)
		index += 1
	print("FOOTBALL_DENSE_STANCE_OK clubs=2 views=%d planted=true scale_stable=true captures=%d" % [checked, captures])
	await _review_tackle(game, stage, args[3])
	await _review_slide_recovery(game, stage, args[3])
	await _review_moving_slide(game, stage, args[3])
	await _review_celebration(game, stage, args[3])
	quit(0)


# Both boots support the body: two foot contacts, or one closed-feet base,
# inside the last pixels above the footline, below an upright torso.
func _assert_planted(texture: Texture2D, club: int, view: String) -> void:
	var image := texture.get_image()
	var used := image.get_used_rect()
	assert(used.size.y >= 112, "Standing pose must be upright: %d/%s" % [club, view])
	var contact := 0
	for x in range(used.position.x, used.end.x):
		for y in range(used.end.y - 8, used.end.y):
			if image.get_pixel(x, y).a >= 0.2:
				contact += 1
				break
	assert(contact >= 16, "Both boots must reach the ground: %d/%s %d" % [club, view, contact])


# "kickoff" keeps the natural opening view; "all" spreads the five facings.
func _face(game: Node, stage: ChessFootball3DPresenter, facing: String) -> void:
	for club in range(2):
		for athlete: Footballer in game.teams[club]:
			if athlete.role == "keeper":
				continue
			var view := "front" if facing == "kickoff" else String(Bank.VIEWS[athlete.squad_index % 5])
			stage.player_run_views[athlete.get_instance_id()] = view


# A real standing tackle by each club. The leg must be out on every tick in
# which the engine accepts contact, and the gesture must end before the
# player has moved far enough to skate. Simulation clocks are only read.
func _review_tackle(game: Node, stage: ChessFootball3DPresenter, output: String) -> void:
	var center: Vector2 = game.match_pitch.get_center()
	var strip := Image.create(1280, 640, false, Image.FORMAT_RGB8)
	# Keep the kickoff pair out of the close-up.
	for athlete: Footballer in game.teams[0] + game.teams[1]:
		if athlete.global_position.distance_to(center) < 260.0:
			athlete.global_position.y -= 300.0
	for club in range(2):
		var tackler: Footballer = game.teams[club][3]
		var key: int = tackler.get_instance_id()
		var driver: AnimatedSprite3D = stage.player_sprites[key]
		var material: StandardMaterial3D = stage.xi_raster_meshes[key].material_override
		tackler.global_position = center + Vector2(-60.0, 0.0) * (1.0 if club == 0 else -1.0)
		tackler.visual.flip_h = club == 1
		game.ball.global_position = center
		tackler.tackle_cooldown_seconds = 0.0
		tackler.tackle_recovery_seconds = 0.0
		tackler.action_lock_seconds = 0.0
		tackler.velocity = Vector2(150.0, 0.0) * (1.0 if club == 0 else -1.0)
		assert(tackler.start_tackle(false))
		var duration: float = tackler.action_visual_duration_seconds
		assert(is_equal_approx(duration, 0.50) and is_equal_approx(tackler.tackle_active_seconds, 0.18))
		assert(Bank.has_painted_tackle(driver.sprite_frames))
		# One settled camera, so any size change would come from the player.
		stage._sync_camera(10.0, "broadcast")
		var standing_scale := 0.0
		var previous := -1
		var active_ticks := 0
		var seen := {}
		for tick in range(19):
			tackler.action_lock_seconds = duration - float(tick) / 60.0
			tackler.tackle_active_seconds = maxf(0.0, 0.18 - float(tick) / 60.0)
			stage.sync_presentation(0.0, "broadcast")
			assert(driver.animation == &"tackle" and driver.frame >= previous)
			assert(material.albedo_texture == driver.sprite_frames.get_frame_texture(&"pass", 7 + driver.frame))
			assert(tackler.tackle_active() == (driver.frame < Bank.TACKLE_REACH_POSES),
				"Leg must be out exactly while contact counts")
			# One body size for the whole gesture: no squash, no size pumping.
			if tick == 0:
				standing_scale = driver.scale.y
			assert(is_equal_approx(driver.scale.y, standing_scale) and is_equal_approx(driver.scale.x, standing_scale))
			if driver.frame != previous:
				var view := stage.camera.global_transform
				var fov := stage.camera.fov
				if driver.frame == 0:
					await process_frame
					await RenderingServer.frame_post_draw
					assert(game.get_viewport().get_texture().get_image().save_png(
						output.path_join("tackle-contact-club-%d.png" % club)) == OK)
				stage.camera.look_at(stage.world_to_stage(center) + Vector3.UP * 0.6)
				stage.camera.fov = 11.0
				await process_frame
				await RenderingServer.frame_post_draw
				var shot: Image = game.get_viewport().get_texture().get_image()
				shot.convert(Image.FORMAT_RGB8)
				shot = shot.get_region(Rect2i(320, 180, 640, 320))
				shot.resize(320, 160, Image.INTERPOLATE_LANCZOS)
				strip.blit_rect(shot, Rect2i(0, 0, 320, 160),
					Vector2i((driver.frame % 4) * 320, (club * 2 + driver.frame / 4) * 160))
				stage.camera.fov = fov
				stage.camera.global_transform = view
			active_ticks += int(tackler.tackle_active())
			seen[driver.frame] = true
			previous = driver.frame
		assert(active_ticks >= 10 and seen.size() == 8)
		tackler.action_lock_seconds = duration - 0.33
		stage.sync_presentation(0.0, "broadcast")
		assert(String(driver.animation).begins_with("run") or String(driver.animation).begins_with("sprint"))
		assert(is_equal_approx(tackler.action_lock_seconds, duration - 0.33), "Renderer must not shorten the lock")
		tackler.global_position = center + Vector2(0.0, -600.0)
		tackler.velocity = Vector2.ZERO
		tackler.action_lock_seconds = 0.0
		tackler.tackle_recovery_seconds = 0.0
	assert(strip.save_png(output.path_join("tackle-strip.png")) == OK)
	print("FOOTBALL_DENSE_TACKLE_OK clubs=2 poses=8 reach_matches_contact=true gameplay_lock_unchanged=true")


# Real scoring action, not an independently triggered synthetic effect.
func _review_celebration(game: Node, stage: ChessFootball3DPresenter, output: String) -> void:
	var duration: float = game.GOAL_CELEBRATION_SECONDS
	for progress in [0.0, 0.5, 1.0]:
		assert(is_zero_approx(Bank.celebration_hop(duration, duration * (1.0 - progress))))
	for progress in [0.25, 0.75]:
		assert(is_equal_approx(Bank.celebration_hop(duration, duration * (1.0 - progress)), 1.0))
	assert(is_zero_approx(Bank.celebration_hop(0.0, 0.0)))
	var captures := 0
	for club in range(2):
		game.kickoff_active = false
		game.set_piece_active = false
		game.goal_restart_active = false
		for athlete: Footballer in game.teams[0] + game.teams[1]:
			athlete.action_lock_seconds = 0.0
			athlete.velocity = Vector2.ZERO
			athlete._sync_locomotion(false)
		var previous_score: int = game.score[club]
		game._score_goal(club)
		assert(game.score[club] == previous_score + 1 and game.goal_restart_active)
		var actor: Footballer = game.teams[club][6]
		var key := actor.get_instance_id()
		var driver: AnimatedSprite3D = stage.player_sprites[key]
		var material: StandardMaterial3D = stage.xi_raster_meshes[key].material_override
		var position: Vector2 = actor.global_position
		var stance := Bank.stance_texture(driver.sprite_frames, club, "side")
		for athlete: Footballer in game.teams[club]:
			if athlete.role == "keeper":
				continue
			var frames: SpriteFrames = stage.player_sprites[athlete.get_instance_id()].sprite_frames
			assert(Bank.has_held_celebration(frames, club))
			assert(not frames.get_animation_loop(&"celebrate"))
		for mode in ["broadcast", "tactical"]:
			game.goal_restart_seconds_remaining = duration
			stage._sync_camera(10.0, mode)
			stage.sync_presentation(0.0, mode)
			assert(driver.animation == &"celebrate" and driver.frame == 0)
			assert(material.albedo_texture == stance)
			var ground: float = driver.position.y
			var size: Vector3 = driver.scale
			for progress in [0.0, 0.25, 0.5, 0.75]:
				var remaining := duration * (1.0 - float(progress))
				game.goal_restart_seconds_remaining = remaining
				for athlete: Footballer in game.teams[club]:
					athlete.action_lock_seconds = remaining
				stage.sync_presentation(0.0, mode)
				assert(driver.animation == &"celebrate" and driver.frame == 0)
				assert(material.albedo_texture == stance)
				assert(is_equal_approx(driver.position.y, ground + 0.095 * Bank.celebration_hop(duration, remaining)))
				assert(driver.scale.is_equal_approx(size) and is_zero_approx(driver.rotation.z))
				assert(actor.global_position == position and actor.velocity == Vector2.ZERO)
				assert(is_equal_approx(actor.action_lock_seconds, remaining))
				assert(is_equal_approx(game.goal_restart_seconds_remaining, remaining))
				if progress in [0.0, 0.25]:
					await process_frame
					await RenderingServer.frame_post_draw
					var name := "celebration-%d-%s-%d.png" % [club, mode, int(progress * 100)]
					assert(game.get_viewport().get_texture().get_image().save_png(output.path_join(name)) == OK)
					captures += 1
	print("FOOTBALL_DENSE_CELEBRATION_OK clubs=2 cameras=2 held_stance=true goal_timer=true captures=%d" % captures)


# Real committed slide, frozen snapshots at contact end and recovery.
# The contact fallback stays unchanged; only the stopped recovery tail borrows real same-kit rise poses.
func _review_slide_recovery(game: Node, stage: ChessFootball3DPresenter, output: String) -> void:
	var duration := Footballer.XI_SLIDE_RECOVERY_SECONDS
	assert(is_zero_approx(stage.xi_dense_slide_recovery_weight(duration, duration)))
	assert(is_zero_approx(stage.xi_dense_slide_recovery_weight(duration, 0.0)))
	assert(is_equal_approx(stage.xi_dense_slide_recovery_weight(duration, 0.40), 1.0))
	assert(stage.xi_dense_slide_recovery_weight(duration, 0.12) < 0.30)
	assert(not Bank.slide_rise_active(duration, 0.41, false))
	assert(not Bank.slide_rise_active(duration, 0.39, true))
	assert(not Bank.slide_rise_active(duration, 0.0, false))
	assert(Bank.slide_rise_active(duration, 0.40, false))
	assert(Bank.slide_rise_active(duration, 0.32, false))
	# Independent expected pose order: two 40ms descent samples, then
	# the four existing 80ms rise samples. Never change contact duration.
	var expected_by_elapsed := {0.43: 0, 0.47: 1, 0.51: 2, 0.59: 3, 0.67: 4, 0.75: 5, 0.80: 5}
	assert(Bank.SLIDE_RISE_POSES == [2, 3, 12, 13, 14, 15])
	for elapsed in expected_by_elapsed:
		assert(int(Bank.slide_rise_phase(duration - float(elapsed))) == expected_by_elapsed[elapsed])
	var captures := 0
	game.kickoff_active = false
	game.set_piece_active = false
	game.goal_restart_active = false
	for club in range(2):
		var athlete: Footballer = game.teams[club][5]
		var key := athlete.get_instance_id()
		var driver: AnimatedSprite3D = stage.player_sprites[key]
		athlete.global_position = game.match_pitch.get_center() + Vector2(-60.0 if club == 0 else 60.0, 0.0)
		athlete.action_lock_seconds = 0.0
		athlete.tackle_cooldown_seconds = 0.0
		athlete.tackle_recovery_seconds = 0.0
		athlete.contact_stun_seconds = 0.0
		athlete.xi_collision_down_seconds = 0.0
		athlete.stamina = athlete.STAMINA_MAX
		var heading := Vector2.RIGHT if club == 0 else Vector2.LEFT
		var expected_mirror := heading.x < 0.0
		# Deliberately approach and face the opposite way. The launch tick
		# must correct the visual immediately, before any movement occurs.
		athlete.velocity = -heading * athlete.base_speed
		athlete.visual.flip_h = not expected_mirror
		assert(athlete.start_xi_slide(heading))
		assert(athlete.visual.flip_h == expected_mirror)
		assert(athlete.xi_tackle_launch_heading == heading)
		var location: Vector2 = athlete.global_position
		var stamina: float = athlete.stamina
		var bank: SpriteFrames = driver.sprite_frames
		var count := bank.get_frame_count(&"slide_tackle")
		assert(Bank.has_slide_rise(bank))
		var material: StandardMaterial3D = stage.xi_raster_meshes[key].material_override
		var launch_velocity: Vector2 = athlete.velocity
		for mode in ["broadcast", "tactical"]:
			stage._sync_camera(10.0, mode)
			var last_frame := -1
			var seen_rise := {}
			for elapsed in [0.0, 0.20, 0.41, 0.43, 0.47, 0.51, 0.59, 0.67, 0.75, 0.80]:
				var remaining := duration - float(elapsed)
				athlete.action_lock_seconds = remaining
				athlete.tackle_recovery_seconds = remaining
				athlete.tackle_active_seconds = maxf(0.0, Footballer.XI_SLIDE_ACTIVE_SECONDS - float(elapsed))
				athlete.xi_slide_committed = athlete.tackle_active_seconds > 0.0
				# The real character stops after contact; frozen snapshots
				# emulate that state without using the renderer to move it.
				athlete.velocity = launch_velocity if athlete.xi_slide_committed else Vector2.ZERO
				var physical_velocity: Vector2 = athlete.velocity
				stage.sync_presentation(0.0, mode)
				assert(driver.flip_h == expected_mirror, "Slide and rise must share the committed facing")
				if elapsed < 0.42:
					assert(driver.animation == &"slide_tackle")
					assert(driver.frame >= last_frame)
					assert(driver.frame == int(stage.xi_complete_action_phase(count, duration, remaining)))
					var expected_lean := 31.0 * stage.xi_dense_slide_recovery_weight(duration, remaining)
					assert(is_equal_approx(absf(rad_to_deg(driver.rotation.z)), expected_lean))
					last_frame = driver.frame
				else:
					assert(driver.animation == &"slide_rise")
					var expected: int = expected_by_elapsed[elapsed]
					assert(driver.frame == expected)
					assert(material.albedo_texture == bank.get_frame_texture(&"fall_recover", Bank.SLIDE_RISE_POSES[expected]))
					assert(is_zero_approx(driver.rotation.z))
					seen_rise[driver.frame] = true
				assert(athlete.global_position == location and athlete.velocity == physical_velocity)
				assert(is_equal_approx(athlete.stamina, stamina))
				assert(is_equal_approx(athlete.action_lock_seconds, remaining))
				assert(is_equal_approx(athlete.tackle_recovery_seconds, remaining))
				if elapsed in [0.41, 0.43, 0.47, 0.51, 0.67, 0.80]:
					await process_frame
					await RenderingServer.frame_post_draw
					var name := "slide-recovery-%d-%s-%d.png" % [club, mode, roundi(float(elapsed) * 100)]
					assert(game.get_viewport().get_texture().get_image().save_png(output.path_join(name)) == OK)
					captures += 1
			assert(seen_rise.size() == 6)
		# Collision still wins over a slide recovery, then cancellation
		# must discard the borrowed animation.
		athlete.xi_collision_down_seconds = 0.10
		athlete.xi_collision_down_total = 1.0
		stage.sync_presentation(0.0, "broadcast")
		assert(driver.animation == &"fall_recover")
		athlete.xi_collision_down_seconds = 0.0
		athlete.cancel_xi_slide()
		stage.sync_presentation(0.0, "broadcast")
		assert(driver.animation != &"slide_rise")
		athlete.global_position += Vector2(0.0, -400.0)
	print("FOOTBALL_DENSE_SLIDE_RECOVERY_OK clubs=2 cameras=2 real_clock=true same_kit_rise=true bridge=true captures=%d" % captures)


# Complement the exact frozen-pose review with real actor clock/movement
# methods on physics frames. Other actors and the match remain frozen:
# this is an isolated moving action, not an adversarial full-match test.
func _review_moving_slide(game: Node, stage: ChessFootball3DPresenter, output: String) -> void:
	const STEP := 1.0 / 60.0
	var center: Vector2 = game.match_pitch.get_center()
	var captures := 0
	var runs := 0
	game.kickoff_active = false
	game.set_piece_active = false
	game.goal_restart_active = false
	# Keep the entire swept lane clear, without changing collision rules.
	for other: Footballer in game.teams[0] + game.teams[1]:
		if other.global_position.distance_to(center) < 400.0:
			other.global_position += Vector2(0.0, -600.0)
	for club in range(2):
		var athlete: Footballer = game.teams[club][5]
		var key := athlete.get_instance_id()
		var driver: AnimatedSprite3D = stage.player_sprites[key]
		var material: StandardMaterial3D = stage.xi_raster_meshes[key].material_override
		var heading := Vector2.RIGHT if club == 0 else Vector2.LEFT
		for mode in ["broadcast", "tactical"]:
			athlete.cancel_xi_slide()
			athlete.global_position = center - heading * 60.0
			athlete.has_ball = false
			athlete.action_lock_seconds = 0.0
			athlete.tackle_cooldown_seconds = 0.0
			athlete.tackle_recovery_seconds = 0.0
			athlete.contact_stun_seconds = 0.0
			athlete.xi_collision_down_seconds = 0.0
			athlete.stamina = athlete.STAMINA_MAX
			athlete.velocity = -heading * athlete.base_speed
			athlete.visual.flip_h = heading.x > 0.0
			assert(athlete.start_xi_slide(heading))
			var origin: Vector2 = athlete.global_position
			var paid_stamina: float = athlete.stamina
			var seen: Array[int] = []
			var recovery_origin := Vector2.ZERO
			var stopped := false
			stage._sync_camera(10.0, mode)
			for tick in range(1, 51):
				await physics_frame
				# Advance the normal actor clock exactly once, then its actual
				# movement path. Opposite input must not steer a committed slide.
				athlete._process(STEP)
				athlete.move_human(STEP, -heading if athlete.xi_slide_recovery_active() else Vector2.ZERO, false)
				var physical_position: Vector2 = athlete.global_position
				var physical_velocity: Vector2 = athlete.velocity
				var remaining: float = athlete.action_lock_seconds
				stage.sync_presentation(0.0, mode)
				assert(athlete.global_position == physical_position and athlete.velocity == physical_velocity)
				assert(is_equal_approx(athlete.action_lock_seconds, remaining))
				if athlete.xi_slide_motion_active():
					assert(driver.animation == &"slide_tackle")
					assert(physical_velocity.dot(heading) > 0.0)
					assert((physical_position - origin).dot(heading) >= 0.0)
				elif athlete.xi_slide_recovery_active():
					if not stopped:
						stopped = true
						recovery_origin = physical_position
						assert((recovery_origin - origin).dot(heading) > 1.0)
					assert(physical_velocity == Vector2.ZERO)
					assert(physical_position.is_equal_approx(recovery_origin))
					assert(driver.animation == &"slide_rise")
					assert(driver.frame >= 0 and driver.frame < Bank.SLIDE_RISE_POSES.size())
					assert(material.albedo_texture == driver.sprite_frames.get_frame_texture(
						&"fall_recover", Bank.SLIDE_RISE_POSES[driver.frame]))
					if seen.is_empty() or seen[-1] != driver.frame:
						seen.append(driver.frame)
				else:
					assert(tick == 50 and not athlete.xi_slide_motion_active())
					assert(driver.animation != &"slide_rise" and driver.animation != &"slide_tackle")
				if athlete.xi_slide_recovery_active():
					assert(driver.flip_h == (heading.x < 0.0))
					assert(is_equal_approx(athlete.stamina, paid_stamina))
				if tick in [25, 26, 28, 31, 40, 49]:
					await process_frame
					await RenderingServer.frame_post_draw
					var name := "slide-moving-%d-%s-%02d.png" % [club, mode, tick]
					assert(game.get_viewport().get_texture().get_image().save_png(output.path_join(name)) == OK)
					captures += 1
			assert(stopped and seen == [0, 1, 2, 3, 4, 5])
			assert(not athlete.xi_slide_recovery_active())
			runs += 1
		athlete.global_position = center + Vector2(0.0, -600.0)
	print("FOOTBALL_DENSE_MOVING_SLIDE_OK runs=%d tick_hz=60 physical_motion=true ordered_rise=true captures=%d" % [runs, captures])
