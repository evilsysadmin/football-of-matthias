extends SceneTree
# Offline art review only. Never referenced by the shipped match or Web entrypoint.
const FILENAMES := [
	"fc_matthias_idle_directional_retro_hd_preview_v0.webp",
	"real_enroque_idle_directional_retro_hd_preview_v0.webp",
]
const HASHES := [
	"bbcbd5bb8e0ad0236174fb450e5e095abcfc140d6a2bd4da5ba7cc117f45b6dc",
	"3119f403ac5b855d5a3b6937b7cad8cf2149b5c954d3f2963f0260d648f84189",
]
const VIEWS := ["front", "front_diagonal", "side", "back_diagonal", "back"]
const CELL := Vector2i(128, 144)


func _initialize() -> void:
	call_deferred("_run")


func _fail(reason: String) -> void:
	printerr("RETRO_HD_LAB_REJECTED: ", reason)
	quit(1)


func _read_pack(directory: String) -> Dictionary:
	var result := {}
	for club in range(2):
		var path := directory.path_join(FILENAMES[club])
		if not FileAccess.file_exists(path):
			return {}
		var bytes := FileAccess.get_file_as_bytes(path)
		var hash := HashingContext.new()
		if hash.start(HashingContext.HASH_SHA256) != OK or hash.update(bytes) != OK:
			return {}
		if hash.finish().hex_encode() != HASHES[club]:
			return {}
		var image := Image.new()
		if image.load_webp_from_buffer(bytes) != OK or image.get_size() != Vector2i(640, 144):
			return {}
		var views := {}
		for i in range(VIEWS.size()):
			var pose := image.get_region(Rect2i(Vector2i(i * CELL.x, 0), CELL))
			var bounds := pose.get_used_rect()
			if bounds.position.y != 15 or bounds.end.y != 135 or bounds.position.x < 4 or bounds.end.x > 124 or bounds.size.x < 30:
				return {}
			var texture := ImageTexture.create_from_image(pose)
			ChessFootballSpriteBank._register_frame_bottom(texture, pose)
			views[VIEWS[i]] = texture
		result[club] = views
	return result


func _capture(path: String) -> Error:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(path)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		_fail("usage: -- <absolute art directory> <absolute output directory or --validate-only>")
		return
	var pack := _read_pack(args[0])
	if pack.size() != 2:
		_fail("both exact V0 atlases and all ten poses required")
		return
	if args[1] == "--validate-only":
		print("RETRO_HD_LAB_PACK_OK clubs=2 views=5")
		quit(0)
		return
	if DisplayServer.get_name() == "headless":
		_fail("a real graphical Godot session is required for screenshots")
		return
	var output := String(args[1])
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		_fail("cannot create output directory")
		return
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	var match_node = load("res://main.tscn").instantiate()
	match_node.match_team_size = 11
	root.add_child(match_node)
	match_node.process_mode = Node.PROCESS_MODE_DISABLED
	var presenter = match_node.presentation_3d
	# Native setup normally uses the local fallback. Explicitly require the
	# same verified full Dense bundle as staging; never label fallback as live.
	if not presenter._dense_live_outfield_installed:
		if not presenter._install_bundled_dense_outfield():
			_fail("verified Dense runtime bundle required for baseline")
			return
	match_node.debug_focus_presentation()
	var replacements: Array[Dictionary] = []
	for club in range(2):
		for athlete in match_node.teams[club]:
			if athlete.role == "keeper":
				continue
			var id: int = athlete.get_instance_id()
			var driver: AnimatedSprite3D = presenter.player_sprites.get(id)
			var quad: MeshInstance3D = presenter.xi_raster_meshes.get(id)
			if driver == null or quad == null or not quad.visible:
				_fail("missing visible XI raster")
				return
			var view := String(driver.animation).trim_prefix("idle_")
			if driver.animation == &"idle":
				view = "side"
			if not VIEWS.has(view):
				_fail("static idle comparison only: " + String(driver.animation))
				return
			var material := quad.material_override as StandardMaterial3D
			var current := presenter._xi_frame_texture(athlete, driver) as Texture2D
			var next := pack[club][view] as Texture2D
			if material == null or current == null or current.get_size() != Vector2(CELL) or next == null:
				_fail("incompatible runtime cell or material")
				return
			# Actual baseline foot contact stays fixed. All geometry and
			# camera settings are otherwise identical between screenshots.
			var feet_delta := float(ChessFootballSpriteBank.frame_bottom(next) - ChessFootballSpriteBank.frame_bottom(current))
			var shift := feet_delta * driver.pixel_size * driver.scale.y
			var right: Vector3 = presenter.camera.global_transform.basis.x.normalized()
			right.y = 0.0
			right = right.normalized()
			var up := Vector3.UP * cos(driver.rotation.z) - right * sin(driver.rotation.z)
			replacements.append({"quad": quad, "texture": next, "shift": up * shift})
	if replacements.size() != 20:
		_fail("expected exactly 20 outfield players")
		return
	var baseline_error: Error = await _capture(output.path_join("01-dense-baseline.png"))
	if baseline_error != OK:
		_fail("baseline capture failed")
		return
	for entry in replacements:
		var quad: MeshInstance3D = entry["quad"]
		var material := quad.material_override as StandardMaterial3D
		material.albedo_texture = entry["texture"]
		quad.global_position += entry["shift"]
	var concept_error: Error = await _capture(output.path_join("02-retro-hd-v0-concept.png"))
	if concept_error != OK:
		_fail("concept capture failed")
		return
	print("RETRO_HD_LAB_CAPTURE_OK outfield=20 keepers=unchanged")
	quit(0)
