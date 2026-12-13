extends SceneTree

const MatchScouting = preload("res://scripts/football_match_scouting.gd")

# Identity + visual contract for authentic XI back-shirt numbers.
# Each roster ID owns one shirt number regardless of lineup slot.
# Real Godot renders approved back/diagonal rasters plus composited ink
# on an Image COPY; original pixels/5v5 and match authority stay untouched.

func _initialize() -> void:
	var catalog: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/scouting_rosters_v1.json")
	)
	assert(catalog is Dictionary and catalog["version"] == 1)
	var shirt_catalog: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/shirt_numbers_v1.json")
	)
	assert(shirt_catalog is Dictionary and shirt_catalog["version"] == 1)
	var shirt_by_id: Dictionary = shirt_catalog["numbersByPlayerId"]
	assert(shirt_by_id.size() == 72)
	var validated := 0
	for club_id in catalog["clubs"]:
		var profiles: Array = catalog["clubs"][club_id].duplicate()
		profiles.append_array(catalog["eleven"][club_id]["extraPlayers"])
		assert(profiles.size() == 12)
		var ids := {}
		var numbers := {}
		for profile in profiles:
			var id: String = String(profile["id"])
			var number: int = int(shirt_by_id.get(id, 0))
			assert(not ids.has(id) and number >= 1 and number <= 99)
			assert(not numbers.has(number),
				"Shirt numbers must be unique PER club including substitutes")
			ids[id] = true
			numbers[number] = true
			validated += 1
		assert(numbers.size() == 12)
	assert(validated == 72)

	var packed := load("res://main.tscn") as PackedScene
	assert(packed != null)
	var game: Node2D = packed.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	for _i in range(8):
		await process_frame
		await physics_frame
	game.set_process(false)
	game.set_physics_process(false)
	var stage: ChessFootball3DPresenter = game.presentation_3d
	assert(stage != null and stage.xi_raster_meshes.size() == 22)
	game.kickoff_active = false
	game.goal_restart_active = false
	game.set_piece_active = false
	game.last_goal_text = ""
	var initial_score: Array = game.score.duplicate()
	var initial_time: float = game.match_seconds
	var home: Footballer = game.teams[0][10]
	var away: Footballer = game.teams[1][1]
	for team in game.teams:
		for player: Footballer in team:
			player.set_process(false)
			player.set_physics_process(false)
			player.velocity = Vector2.ZERO
			player.global_position = Vector2(-9999.0, -9999.0)
			var profile := MatchScouting.starter(
				player.team_id, player.squad_index, 11
			)
			assert(player.scouting_player_id == String(profile["id"]))
			assert(player.shirt_number == int(profile["shirtNumber"]))
			assert(player.shirt_number >= 1 and player.shirt_number <= 99)
			assert(stage.player_nodes[player.get_instance_id()].get_node_or_null(
				"RearShirtNumber") == null, "No floating text mesh over shirt")
	assert(home.shirt_number == 11 and away.shirt_number == 2)
	# Uniform synthetic jersey fixtures isolate ink contrast from art layout.
	# Test the actual image compositor, not only its chosen colour.
	for player in [home, away]:
		for background in [Color(0.10, 0.13, 0.18), Color(0.87, 0.89, 0.91)]:
			var image := Image.create(128, 144, false, Image.FORMAT_RGBA8)
			image.fill(Color.TRANSPARENT)
			image.fill_rect(Rect2i(34, 12, 60, 122), background)
			var source := ImageTexture.create_from_image(image)
			var before := source.get_image().get_data()
			var number: Dictionary = stage._xi_rear_number(player, source, &"run_back")
			assert(not number.is_empty())
			assert(stage._xi_rear_number(player, source, &"run_back") == number)
			assert(stage._xi_rear_number(player, source, &"run_front").is_empty())
			assert(source.get_image().get_data() == before)
			var rect: Rect2i = number["ink"]
			assert(Rect2i(34, 12, 60, 122).encloses(rect))
			assert(absf(float(rect.position.x + rect.end.x) * 0.5 - 64.0) <= 1.0,
				"Number must be centred on a shirt with room on both sides")
			var digits: Image = number["texture"].get_image()
			digits.clear_mipmaps()
			var drawn := digits.get_used_rect()
			assert(drawn.size.y == rect.size.y and drawn.size.x <= rect.size.x)
			var ink: Color = digits.get_pixel(drawn.position.x, drawn.end.y - 1)
			for x in range(drawn.position.x, drawn.end.x):
				if digits.get_pixel(x, drawn.end.y - 1).a > 0.5:
					ink = digits.get_pixel(x, drawn.end.y - 1)
			var contrast: float = ink.get_luminance() - background.get_luminance()
			assert(contrast > 0.40 if background.r < 0.5 else contrast < -0.40)
			# The digits cover the same shirt area whether or not the body is
			# mirrored, at the mirrored position of the body in the second case.
			for mirrored in [false, true]:
				var offset := ChessFootball3DPresenter.xi_rear_number_offset(number, mirrored)
				var left: int = (128 - rect.size.x) / 2 - roundi(offset.x * 128.0)
				assert(left == (128 - rect.end.x if mirrored else rect.position.x))
	print("FOOTBALL_XI_DORSAL_CONTRAST_OK dark=true light=true alpha_unchanged=true")
	var center: Vector2 = game.match_pitch.get_center()
	home.global_position = center + Vector2(-170.0, 55.0)
	away.global_position = center + Vector2(110.0, -25.0)
	home.velocity = Vector2.UP * 230.0
	away.velocity = Vector2.UP * 215.0
	home.visual.play(&"run")
	away.visual.play(&"run")
	game.ball.attach_to(home)
	game._select_player(home)

	for mode in ["broadcast", "tactical"]:
		game.camera_mode = mode
		game._refresh_hud()
		stage._sync_camera(1.0, mode)
		stage.sync_presentation(0.0, mode)
		for player in [home, away]:
			var key: int = player.get_instance_id()
			var driver: AnimatedSprite3D = stage.player_sprites[key]
			assert(String(driver.animation).contains("_back"))
			var raw: Texture2D = stage._xi_frame_texture(player, driver)
			var render: Texture2D = (
				stage.xi_raster_meshes[key].material_override as StandardMaterial3D
			).albedo_texture
			assert(raw != null and raw == render, "The body must render the unmodified atlas frame")
			assert((stage.xi_raster_meshes[key].material_override as StandardMaterial3D).detail_albedo
				!= stage._blank_number(), "A back view must show its shirt number")
		await process_frame
		await RenderingServer.frame_post_draw
		var frame: Image = game.get_viewport().get_texture().get_image()
		assert(frame != null and frame.get_size() == Vector2i(1280, 720))
		var path: String = "user://xi-rear-dorsals-" + mode + ".png"
		assert(frame.save_png(path) == OK)
		print("FOOTBALL_XI_DORSALS_CAPTURE_" + mode.to_upper() + "=" +
			ProjectSettings.globalize_path(path))
		var body_px: Vector2 = stage.screen_position_for_player(home)
		var left := clampi(int(body_px.x) - 160, 0, 1280 - 480)
		var top := clampi(int(body_px.y) - 150, 0, 720 - 320)
		var detail: Image = frame.get_region(Rect2i(left, top, 480, 320))
		var detail_path: String = "user://xi-rear-dorsals-detail-" + mode + ".png"
		assert(detail.save_png(detail_path) == OK)
		print("FOOTBALL_XI_DORSALS_DETAIL_" + mode.to_upper() + "=" +
			ProjectSettings.globalize_path(detail_path))

	# Turning around must restore the very SAME approved source texture,
	# not show shirt ink on the chest, the side or on passing actions.
	home.velocity = Vector2.DOWN * 215.0
	away.velocity = Vector2.RIGHT * 215.0
	home.visual.play(&"run")
	away.visual.play(&"run")
	stage.sync_presentation(0.0, "broadcast")
	for player in [home, away]:
		var key: int = player.get_instance_id()
		var driver: AnimatedSprite3D = stage.player_sprites[key]
		var raw: Texture2D = stage._xi_frame_texture(player, driver)
		var render: Texture2D = (
			stage.xi_raster_meshes[key].material_override as StandardMaterial3D
		).albedo_texture
		assert(raw == render, "No digit pixels allowed on front/side raster frames")
		assert((stage.xi_raster_meshes[key].material_override as StandardMaterial3D).detail_albedo
			== stage._blank_number(), "No shirt number on front/side views")
	home.velocity = Vector2.UP * 230.0
	home.visual.play(&"run")
	stage.sync_presentation(0.0, "broadcast")
	assert((stage.xi_raster_meshes[home.get_instance_id()].material_override
		as StandardMaterial3D).detail_albedo != stage._blank_number())
	await _check_rendered_digits(game, stage, home)
	assert(home.shirt_number == 11 and home.scouting_player_id == "fc-matthias-del-3")
	assert(game.score == initial_score)
	assert(is_equal_approx(game.match_seconds, initial_time))
	assert(game.ball.carrier == home)
	print("FOOTBALL_XI_DORSALS_OK catalog=72 teams=2 live=22 unique_per_club=1 identity_bound=1 back_only=1 views=2 front_side_unpainted=1 atlas_immutable=1 authority_unchanged=1")
	quit(0)


# Read the digit back from real rendered pixels, running away to the right
# and to the left. A mirrored "7" or "2" does not match its own glyph.
func _check_rendered_digits(game: Node, stage: ChessFootball3DPresenter, player: Footballer) -> void:
	var original := player.shirt_number
	var fov := stage.camera.fov
	var placed := stage.camera.global_transform
	var quad: MeshInstance3D = stage.xi_raster_meshes[player.get_instance_id()]
	var canvas: StandardMaterial3D = quad.material_override
	var seen := {}
	for digit in [7, 2]:
		player.shirt_number = digit
		for side in [1.0, -1.0]:
			player.velocity = Vector2(side, -1.0).normalized() * 230.0
			stage.sync_presentation(0.0, "broadcast")
			seen[canvas.uv1_scale.x < 0.0] = true
			stage.camera.look_at(quad.global_position)
			stage.camera.fov = 4.0
			await process_frame
			await RenderingServer.frame_post_draw
			var frame: Image = game.get_viewport().get_texture().get_image()
			var capture := "user://xi-rear-digit-%d-%s.png" % [digit, "right" if side > 0.0 else "left"]
			assert(frame.save_png(capture) == OK)
			print("FOOTBALL_XI_DORSAL_DIGIT=" + ProjectSettings.globalize_path(capture))
			var ink: Color = (canvas.detail_albedo as ImageTexture).get_image().get_pixel(0, 0)
			var driver: AnimatedSprite3D = stage.player_sprites[player.get_instance_id()]
			var number: Dictionary = stage._xi_rear_number(
				player, stage._xi_frame_texture(player, driver), driver.animation)
			var rect: Rect2i = number["ink"]
			var left: int = 128 - rect.end.x if canvas.uv1_scale.x < 0.0 else rect.position.x
			var body := (quad.mesh as QuadMesh).size * Vector2(quad.global_basis.x.length(), quad.global_basis.y.length())
			var read := ""
			for row in range(5):
				for column in range(3):
					var cell := Vector2(
						(float(left) + (float(column) + 0.5) * float(rect.size.x) / 3.0) / 128.0,
						(float(rect.position.y) + (float(row) + 0.5) * float(rect.size.y) / 5.0) / 144.0)
					var point := stage.camera.unproject_position(quad.global_position
						+ stage.camera.global_basis.x * (cell.x - 0.5) * body.x
						+ Vector3.UP * (0.5 - cell.y) * body.y)
					var pixel := frame.get_pixelv(Vector2i(point))
					var distance := absf(pixel.r - ink.r) + absf(pixel.g - ink.g) + absf(pixel.b - ink.b)
					read += "1" if distance < 0.35 else "0"
			assert(read == stage.SHIRT_DIGITS[str(digit)],
				"Shirt number %d reads %s facing %s" % [digit, read, "right" if side > 0.0 else "left"])
			stage.camera.fov = fov
			stage.camera.global_transform = placed
	assert(seen.size() == 2, "Both mirrored and unmirrored bodies must be read")
	player.shirt_number = original
	player.velocity = Vector2.UP * 230.0
	stage.sync_presentation(0.0, "broadcast")
	print("FOOTBALL_XI_DORSAL_READABLE_OK digits=2 facings=2 rendered=true")
