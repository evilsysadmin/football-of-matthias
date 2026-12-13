extends SceneTree

# Real XI match-camera review of the standing pose for the live Dense bank.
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
