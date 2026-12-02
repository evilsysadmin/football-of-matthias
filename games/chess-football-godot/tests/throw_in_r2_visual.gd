extends SceneTree

# The native headless smoke uses synthetic textures. This review uses the
# exact public R2 payloads already checked for staging CORS and SHA-256,
# then repeats the production decoder and runs real XI restarts.
var capture_dir: String


func _initialize() -> void:
	var asset_dir := OS.get_environment("FOOTBALL_THROW_REVIEW_DIR")
	capture_dir = OS.get_environment("FOOTBALL_THROW_CAPTURE_DIR")
	assert(not asset_dir.is_empty() and not capture_dir.is_empty())
	var packed := load("res://main.tscn") as PackedScene
	assert(packed != null)
	var game = packed.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	for _frame in range(4):
		await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	var stage: ChessFootball3DPresenter = game.presentation_3d
	assert(game.debug_team_counts() == [11, 11])
	var spot := Vector2(game.match_pitch.get_center().x,
		game.match_pitch.position.y + game.RESTART_TOUCHLINE_INSET)
	var exit_point := Vector2(spot.x, game.match_pitch.position.y - 32.0)
	var score_before: Array = game.score.duplicate()
	for team_id in range(2):
		var meta := ChessFootballThrowInR2.metadata(team_id)
		var filename: String = ChessFootballThrowInR2.FILES[team_id]
		var file_path := asset_dir.path_join(filename)
		assert(FileAccess.file_exists(file_path))
		var decoded := ChessFootballR2AtlasLoader.decode_verified_webp(
			FileAccess.get_file_as_bytes(file_path), meta, ChessFootballThrowInR2.ROOT
		)
		assert(decoded != null, "Real published throw WebP failed runtime verification")
		# Reject a clipped visible hand/head, clipped pickup ball or a
		# post-pickup silhouette extending below the canonical boot line.
		for point in [Vector2i(4 * 128 + 64, 0), Vector2i(128 + 64, 143), Vector2i(7 * 128 + 64, 138)]:
			var damaged: Image = decoded.duplicate()
			damaged.convert(Image.FORMAT_RGBA8)
			damaged.set_pixel(point.x, point.y, Color.WHITE)
			assert(ChessFootballThrowInR2.frames_from_image(damaged, team_id).is_empty())
		var frames := ChessFootballThrowInR2.frames_from_image(decoded, team_id)
		assert(frames.size() == 8, "Real published throw WebP geometry rejected")
		# The real source ball and contacting hands must survive kit remapping
		# byte-for-byte, including neutral dark panels and white highlights.
		for frame in range(ChessFootballThrowInR2.BALL_REGIONS.size()):
			var region: Rect2i = ChessFootballThrowInR2.BALL_REGIONS[frame]
			var source_region := decoded.get_region(Rect2i(region.position + Vector2i(frame * 128, 0), region.size))
			var adapted_region := frames[frame].get_image().get_region(region)
			source_region.convert(Image.FORMAT_RGBA8)
			adapted_region.convert(Image.FORMAT_RGBA8)
			assert(source_region.get_data() == adapted_region.get_data(), "Kit remapping changed baked ball pixels")
		if team_id == 0:
			# First delivery arrives after physics release but BEFORE the
			# presenter sees its receipt. No retroactive authored gesture.
			game.kickoff_active = false
			game.goal_restart_active = false
			game._prepare_set_piece("SAQUE DE BANDA", team_id, spot, exit_point)
			var receipt_thrower: Footballer = game.set_piece_player
			game.debug_force_set_piece_ready()
			assert(game.xi_throw_phase == "ready")
			game.set_piece_seconds_remaining = 0.0
			assert(game._release_outfield_set_piece())
			game._update_set_piece(game.XI_THROW_WINDUP_SECONDS + 0.01)
			assert(not game.set_piece_active and game.ball.carrier == null)
			assert(game.xi_throw_release_serial != stage._throw_seen_release_serial)
			assert(stage._throw_in_r2_pending.is_empty())
			stage._on_throw_in_atlas_ready(decoded, team_id)
			assert(stage._throw_in_r2_pending.has(team_id))
			assert(not stage._throw_in_r2_loaded.has(team_id))
			stage.sync_presentation(0.0, "broadcast")
			var receipt_sprite: AnimatedSprite3D = stage.player_sprites[receipt_thrower.get_instance_id()]
			assert(receipt_sprite.animation != ChessFootballThrowInR2.ANIMATION)
			assert(stage._throw_follow_key == 0 and stage._throw_in_r2_pending.is_empty())
			assert(stage.ball_node.visible)
			print("FOOTBALL_XI_THROW_RELEASE_CALLBACK_RACE_OK")
		else:
			# Model a real R2 response arriving during the rival's first pickup.
			game.kickoff_active = false
			game.goal_restart_active = false
			game._prepare_set_piece("SAQUE DE BANDA", team_id, spot, exit_point)
			var delayed_thrower: Footballer = game.set_piece_player
			for _tick in range(600):
				if game.xi_throw_phase != "collect":
					break
				game._update_set_piece(1.0 / 60.0)
			assert(game.xi_throw_phase == "pickup")
			stage._on_throw_in_atlas_ready(decoded, team_id)
			assert(stage._throw_in_r2_pending.has(team_id))
			assert(not stage._throw_in_r2_loaded.has(team_id))
			stage.sync_presentation(0.0, "broadcast")
			var delayed_sprite: AnimatedSprite3D = stage.player_sprites[delayed_thrower.get_instance_id()]
			assert(delayed_sprite.animation != ChessFootballThrowInR2.ANIMATION)
			assert(stage.ball_node.visible and game.ball.carrier == delayed_thrower)
			game.debug_force_set_piece_ready()
			assert(not game.set_piece_active and game.ball.carrier == null)
			stage.sync_presentation(0.0, "broadcast")
			assert(stage._throw_in_r2_pending.is_empty())
			assert(delayed_sprite.animation != ChessFootballThrowInR2.ANIMATION)
			assert(stage.ball_node.visible)
			stage.sync_presentation(0.0, "broadcast")
			assert(delayed_sprite.animation != ChessFootballThrowInR2.ANIMATION)
			print("FOOTBALL_XI_THROW_LATE_R2_OK")
		assert(stage._throw_in_r2_loaded.has(team_id))
		# Both the immediate and delayed installers must warm the exact
		# identity used by the live sprite, not a temporary decoded bank.
		for athlete: Footballer in game.teams[team_id]:
			if athlete.role == "keeper":
				continue
			var live_sprite: AnimatedSprite3D = stage.player_sprites[athlete.get_instance_id()]
			var bank := live_sprite.sprite_frames
			var identity: int = (
				bank.get_frame_texture(ChessFootballThrowInR2.ANIMATION, 0).get_instance_id()
				if stage._dense_live_outfield_installed and bank.has_animation(&"fall_recover")
				else bank.get_instance_id()
			)
			var tone_key := "%d:%s" % [identity, String(ChessFootballThrowInR2.ANIMATION)]
			assert(stage.tone_gain_cache.has(tone_key), "Throw-in tone cache is cold after installation")
			var gain: float = stage.tone_gain_cache[tone_key]
			assert(gain >= 0.88 and gain <= 1.12)
			assert(is_equal_approx(gain, stage._tonal_view_gain_for(bank, ChessFootballThrowInR2.ANIMATION)))
	print("FOOTBALL_XI_THROW_TONE_PREWARM_OK clubs=2")

	for team_id in range(2):
		game.kickoff_active = false
		game.goal_restart_active = false
		game._prepare_set_piece("SAQUE DE BANDA", team_id, spot, exit_point)
		assert(game.xi_throw_phase == "collect" and game.xi_throw_inward.y > 0.0)
		var thrower: Footballer = game.set_piece_player
		assert(thrower != null and thrower.team_id == team_id)
		for _tick in range(600):
			if game.xi_throw_phase != "collect":
				break
			game._update_set_piece(1.0 / 60.0)
		assert(game.xi_throw_phase == "pickup")
		game._update_set_piece(game.XI_THROW_PICKUP_SECONDS * 0.5)
		await _capture(game, stage, thrower, "pickup", 2)
		game._update_set_piece(game.XI_THROW_PICKUP_SECONDS)
		assert(game.xi_throw_phase == "carry")
		await _capture(game, stage, thrower, "carry", 3)
		for _tick in range(600):
			if game.xi_throw_phase != "carry":
				break
			game._update_set_piece(1.0 / 60.0)
		assert(game.xi_throw_phase == "ready")
		await _capture(game, stage, thrower, "ready", 3)
		game.set_piece_seconds_remaining = 0.0
		assert(game._release_outfield_set_piece())
		game._update_set_piece(game.XI_THROW_WINDUP_SECONDS * 0.25)
		await _capture(game, stage, thrower, "windup-low", 4)
		game._update_set_piece(game.XI_THROW_WINDUP_SECONDS * 0.5)
		await _capture(game, stage, thrower, "windup-high", 5)
		game._update_set_piece(game.XI_THROW_WINDUP_SECONDS)
		assert(not game.set_piece_active and game.ball.carrier == null)
		await _capture(game, stage, thrower, "released", 6, 0.0)
		await _capture(game, stage, thrower, "follow-through", 7, 0.10)
		await _capture(game, stage, thrower, "settled", -1, 0.10)
		# A second real restart tests interruption, independently of the
		# uninterrupted eight-frame visual sequence captured above.
		game._prepare_set_piece("SAQUE DE BANDA", team_id, spot, exit_point)
		for _tick in range(600):
			if game.xi_throw_phase == "ready":
				break
			game._update_set_piece(1.0 / 60.0)
		assert(game.xi_throw_phase == "ready")
		var moving_thrower: Footballer = game.set_piece_player
		game.set_piece_seconds_remaining = 0.0
		assert(game._release_outfield_set_piece())
		game._update_set_piece(game.XI_THROW_WINDUP_SECONDS + 0.01)
		assert(not game.set_piece_active and game.ball.carrier == null)
		var moving_sprite: AnimatedSprite3D = stage.player_sprites[moving_thrower.get_instance_id()]
		stage.sync_presentation(0.0, "broadcast")
		assert(moving_sprite.animation == ChessFootballThrowInR2.ANIMATION and moving_sprite.frame == 6)
		var ball_before: Vector2 = game.ball.global_position
		var height_before: float = game.ball.flight_height
		moving_thrower.velocity = Vector2(30.0, 0.0)
		stage.sync_presentation(0.01, "broadcast")
		assert(stage._throw_follow_key == 0 and is_zero_approx(stage._throw_follow_remaining))
		assert(moving_sprite.animation != ChessFootballThrowInR2.ANIMATION)
		moving_thrower.velocity = Vector2.ZERO
		stage.sync_presentation(0.01, "broadcast")
		assert(moving_sprite.animation != ChessFootballThrowInR2.ANIMATION)
		assert(stage.ball_node.visible and game.ball.carrier == null)
		assert(game.ball.global_position == ball_before and game.ball.flight_height == height_before)
	print("FOOTBALL_XI_THROW_INTERRUPTION_OK clubs=2")
	# Preserve a real near-touchline baseline before introducing rear art.
	# Front-facing assets must never be substituted for rear poses.
	await _review_near_touchline(game, stage)
	assert(game.score == score_before)
	print("FOOTBALL_XI_THROW_R2_REAL_VISUAL_OK clubs=2 phases=8")
	quit(0)


func _review_near_touchline(game: Node, stage: ChessFootball3DPresenter) -> void:
	var near_spot := Vector2(game.match_pitch.get_center().x,
		game.match_pitch.end.y - game.RESTART_TOUCHLINE_INSET)
	var near_exit := Vector2(near_spot.x, game.match_pitch.end.y + 32.0)
	for club_id in range(2):
		game.kickoff_active = false
		game.goal_restart_active = false
		game._prepare_set_piece("SAQUE DE BANDA", club_id, near_spot, near_exit)
		assert(game.xi_throw_phase == "collect" and game.xi_throw_inward.y < 0.0)
		var rear_taker: Footballer = game.set_piece_player
		assert(rear_taker != null and rear_taker.team_id == club_id)
		for _tick in range(600):
			if game.xi_throw_phase != "collect":
				break
			game._update_set_piece(1.0 / 60.0)
		assert(game.xi_throw_phase == "pickup")
		game._update_set_piece(game.XI_THROW_PICKUP_SECONDS * 0.5)
		await _capture(game, stage, rear_taker, "near-pickup", -1, 8.0, true)
		game._update_set_piece(game.XI_THROW_PICKUP_SECONDS)
		assert(game.xi_throw_phase == "carry")
		await _capture(game, stage, rear_taker, "near-carry", -1, 8.0, true)
		for _tick in range(600):
			if game.xi_throw_phase != "carry":
				break
			game._update_set_piece(1.0 / 60.0)
		assert(game.xi_throw_phase == "ready")
		await _capture(game, stage, rear_taker, "near-ready", -1, 8.0, true)
		game.set_piece_seconds_remaining = 0.0
		assert(game._release_outfield_set_piece())
		game._update_set_piece(game.XI_THROW_WINDUP_SECONDS * 0.75)
		await _capture(game, stage, rear_taker, "near-windup", -1, 8.0, true)
		game._update_set_piece(game.XI_THROW_WINDUP_SECONDS)
		assert(not game.set_piece_active and game.ball.carrier == null)
		await _capture(game, stage, rear_taker, "near-released", -1, 0.0)
		assert(stage._throw_follow_key == 0)
	print("FOOTBALL_XI_THROW_NEAR_BASELINE_OK clubs=2 phases=5")


func _capture(game: Node, stage: ChessFootball3DPresenter, thrower: Footballer,
		phase: String, expected_frame: int, presentation_delta: float = 8.0,
		fallback_held: bool = false) -> void:
	# Presentation may move the camera, never the physical ball or carrier.
	var ball_pos: Vector2 = game.ball.global_position
	var ball_height: float = game.ball.flight_height
	var carrier: Footballer = game.ball.carrier
	var authoritative_phase: String = game.xi_throw_phase
	game.debug_refresh_hud()
	stage.sync_presentation(presentation_delta, "broadcast")
	var sprite: AnimatedSprite3D = stage.player_sprites[thrower.get_instance_id()]
	if expected_frame >= 0:
		assert(sprite.animation == ChessFootballThrowInR2.ANIMATION)
		assert(sprite.frame == expected_frame)
	else:
		assert(sprite.animation != ChessFootballThrowInR2.ANIMATION)
	if ChessFootballThrowInR2.baked_ball(expected_frame):
		assert(not stage.ball_node.visible and not stage.ball_shadow.visible)
		assert(carrier == thrower)
	else:
		assert(stage.ball_node.visible and stage.ball_shadow.visible)
		assert(carrier == thrower if fallback_held else carrier == null)
	for _render in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	assert(game.ball.global_position == ball_pos and game.ball.flight_height == ball_height)
	assert(game.ball.carrier == carrier and game.xi_throw_phase == authoritative_phase)
	var viewport := game.get_viewport()
	var image: Image = viewport.get_texture().get_image()
	assert(image != null and not image.is_empty())
	var club := "fc" if thrower.team_id == 0 else "enroque"
	var name := "throw-r2-%s-%s" % [club, phase]
	assert(image.save_png(capture_dir.path_join(name + ".png")) == OK)
	var camera := viewport.get_camera_3d()
	var center := camera.unproject_position(sprite.global_position)
	assert(center.x >= 0.0 and center.x < image.get_width())
	assert(center.y >= 0.0 and center.y < image.get_height())
	var size := Vector2i(128, 160)
	var x := clampi(int(center.x) - size.x / 2, 0, image.get_width() - size.x)
	var y := clampi(int(center.y) - size.y / 2, 0, image.get_height() - size.y)
	var detail := image.get_region(Rect2i(Vector2i(x, y), size))
	detail.resize(size.x * 4, size.y * 4, Image.INTERPOLATE_NEAREST)
	assert(detail.save_png(capture_dir.path_join(name + "-detail.png")) == OK)
