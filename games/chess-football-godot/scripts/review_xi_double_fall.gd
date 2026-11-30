extends SceneTree

# Controlled real-match collision, with the same exact bank transaction as
# the public Web build. No alternate physics, no synthetic art.
const Pack = preload("res://scripts/football_dense_direction_pack.gd")
const Falls = preload("res://scripts/football_dense_fall_pack.gd")
const Bank = preload("res://scripts/football_dense_run_bank.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	assert(args.size() == 4 and DisplayServer.get_name() != "headless")
	assert(DirAccess.make_dir_recursive_absolute(args[3]) == OK)
	var scene := load("res://main.tscn") as PackedScene
	var game = scene.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	await process_frame
	await physics_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.kickoff_active = false
	game.goal_restart_active = false
	game.set_piece_active = false
	var stage: ChessFootball3DPresenter = game.presentation_3d
	var rows := Pack.load_pack(func(_club: int, view: String, filename: String) -> PackedByteArray:
		return FileAccess.get_file_as_bytes(args[1].path_join(filename) if view == "front_diagonal" else args[0].path_join(filename))
	)
	var falls := Falls.load_pack(func(filename: String) -> PackedByteArray:
		return FileAccess.get_file_as_bytes(args[2].path_join(filename))
	)
	assert(rows.size() == 2 and falls.size() == 2)
	var kicks := {}
	for club in range(2):
		var actions := {}
		for action in ChessFootballDenseV1R2.ACTIONS:
			var meta := ChessFootballDenseV1R2.sheet_meta(club, action)
			var image := ChessFootballR2AtlasLoader.decode_verified_webp(
				FileAccess.get_file_as_bytes(args[1].path_join(String(meta["url"]).get_file())), meta, ChessFootballDenseV1R2.TRUSTED_ROOT)
			actions[action] = ChessFootballDenseV1R2.frames_from_image(image, 16)
			assert(actions[action].size() == 16)
		kicks[club] = actions
	# Save source pixels from the EXACT admitted live bank, not the old
	# V3 or V5 reference art. Row 0: eight side gait samples (including
	# the current idle); rows 1-2: all fall poses; row 3: pass/shoot.
	for club in range(2):
		var board := Image.create(1024, 576, false, Image.FORMAT_RGBA8)
		board.fill(Color("#243a30"))
		for i in range(8):
			_board_cell(board, rows[club]["side"][i * 3], i, 0)
		for i in range(16):
			_board_cell(board, falls[club][i], i % 8, 1 + int(i / 8))
		for i in range(4):
			_board_cell(board, kicks[club][&"pass"][i * 4], i, 3)
			_board_cell(board, kicks[club][&"shoot"][i * 4], i + 4, 3)
		assert(board.save_png(args[3].path_join("kit-reference-%d.png" % club)) == OK)
		print("FOOTBALL_FALL_KIT_SOURCE club=", club, " side_sha=", Pack.sheet_meta(club, "side")["sha256"])
	assert(Bank.install_all(game.teams, stage.player_sprites, stage.outfield_visual_phases, stage.outfield_visual_names, rows, false, kicks, falls))
	stage._dense_live_outfield_installed = true
	stage.body_scale_cache.clear()
	stage.tone_gain_cache.clear()
	var centre: Vector2 = game.match_pitch.get_center()
	var carrier: Footballer = game.teams[0][6]
	var defender: Footballer = game.teams[1][6]
	for team in game.teams:
		for athlete: Footballer in team:
			athlete.set_process(false)
			athlete.set_physics_process(false)
			athlete.global_position = athlete.home_position
			athlete.velocity = Vector2.ZERO
			athlete.action_lock_seconds = 0.0
			athlete.xi_collision_guard_seconds = 0.0
			athlete.xi_collision_down_seconds = 0.0
			if athlete != carrier and athlete != defender and athlete.global_position.distance_to(centre) < 180.0:
				athlete.global_position += Vector2(0, 280)
	# A full collision must be within the new 36-unit fall radius.
	# Peripheral 40-unit contact now correctly produces only a stumble.
	carrier.global_position = centre - Vector2(16, 0)
	defender.global_position = centre + Vector2(16, 0)
	game._select_player(carrier)
	game.ball.release(Vector2.ZERO, 0.0)
	game.ball.global_position = centre
	carrier.velocity = Vector2(230, 0)
	defender.velocity = Vector2(-170, 0)
	# Before the collision, use the same two actors, world positions and
	# real bank that will be used for the fallen and recovered captures.
	for mode in ["broadcast", "tactical"]:
		await _capture_running_pair(game, stage, carrier, defender, rows, mode, args[3], "before")
	game.ball.attach_to(carrier)
	carrier.dribble_mode = "cut"
	carrier.dribble_duration_seconds = 0.34
	carrier.dribble_burst_seconds = 0.17
	carrier.velocity = Vector2(230, 0)
	defender.velocity = Vector2(-170, 0)
	assert(game._update_xi_dribble_body_contacts() == "both_down")
	assert(game.ball.carrier == null and game.controlled != carrier)
	var initial_positions := [carrier.global_position, defender.global_position]
	for mode in ["broadcast", "tactical"]:
		stage._sync_camera(10.0, mode)
		for i in range(16):
			var progress := (float(i) + 0.25) / 16.0
			for club in range(2):
				var athlete: Footballer = [carrier, defender][club]
				athlete.xi_collision_down_seconds = athlete.xi_collision_down_total * (1.0 - progress)
			stage.sync_presentation(0.0, mode)
			for club in range(2):
				var athlete: Footballer = [carrier, defender][club]
				var id: int = athlete.get_instance_id()
				var driver: AnimatedSprite3D = stage.player_sprites[id]
				var quad: MeshInstance3D = stage.xi_raster_meshes[id]
				var material: StandardMaterial3D = quad.material_override
				assert(driver.animation == &"fall_recover" and driver.frame == i)
				assert(material.albedo_texture == falls[club][i])
				assert(absf(driver.rotation.z) < 0.001)
				assert(athlete.global_position == initial_positions[club])
			await process_frame
			await RenderingServer.frame_post_draw
			var capture := game.get_viewport().get_texture().get_image()
			assert(capture.save_png(args[3].path_join("fall-%s-%02d.png" % [mode, i])) == OK)
	# Exit through Footballer's actual status clock, not an invented
	# recovered visual state. Both actors must be able to run again.
	for athlete: Footballer in [carrier, defender]:
		athlete._process(1.0)
		assert(athlete.xi_collision_down_seconds <= 0.0)
		assert(athlete.contact_stun_seconds <= 0.0)
	carrier.velocity = Vector2(230, 0)
	defender.velocity = Vector2(-170, 0)
	for mode in ["broadcast", "tactical"]:
		await _capture_running_pair(game, stage, carrier, defender, rows, mode, args[3], "after")
		assert(carrier.global_position == initial_positions[0] and defender.global_position == initial_positions[1])
	print("FOOTBALL_FALL_KIT_CONTINUITY_OK references=2 endpoints=4 actual_recovery=true")
	print("FOOTBALL_XI_DOUBLE_FALL_REVIEW_OK clubs=2 frames=32 cameras=2 real_contact=true")
	quit(0)


func _board_cell(board: Image, texture: Texture2D, column: int, row: int) -> void:
	var source := texture.get_image()
	source.convert(Image.FORMAT_RGBA8)
	assert(source.get_size() == Vector2i(128, 144))
	board.blend_rect(source, Rect2i(0, 0, 128, 144), Vector2i(column * 128, row * 144))


func _capture_running_pair(game: Node, stage: ChessFootball3DPresenter,
	carrier: Footballer, defender: Footballer, rows: Dictionary, mode: String,
	output: String, endpoint: String) -> void:
	stage._sync_camera(10.0, mode)
	stage.sync_presentation(0.0, mode)
	for club in range(2):
		var athlete: Footballer = [carrier, defender][club]
		var id: int = athlete.get_instance_id()
		var driver: AnimatedSprite3D = stage.player_sprites[id]
		var material: StandardMaterial3D = stage.xi_raster_meshes[id].material_override
		assert(driver.animation == &"run")
		assert(material.albedo_texture == rows[club]["side"][driver.frame])
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := game.get_viewport().get_texture().get_image()
	assert(capture.save_png(output.path_join("endpoint-%s-%s.png" % [endpoint, mode])) == OK)
