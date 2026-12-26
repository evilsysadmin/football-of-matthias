extends SceneTree

# Review-only pose projection. Never installed into the live animation bank.
const CELL := Vector2i(160, 144)
const TILE := Vector2i(160, 160)
const TEAMS := ["fc_matthias", "real_enroque"]
const HELD_FRAMES := 5
const Trajectory = preload("res://tests/keeper_recovery_candidate_trajectory.gd")
const CandidateClock = preload("res://tests/keeper_recovery_candidate_live_clock.gd")
# Review annotations only. The shared dive manifest remains unchanged.
const ROLL_FIRST := 3
const ROLL_COUNT := 5
const ROLL_SECONDS := 0.66
const ROLL_GRIPS := [null, null, null, [143.5, 74.5], [96.5, 114.5], [78.5, 101.5], [68.5, 106.5], [96.5, 83.5]]

func _initialize() -> void:
	var input_dir := OS.get_environment("FOOTBALL_KEEPER_RECOVERY_REVIEW_DIR")
	var output_dir := OS.get_environment("FOOTBALL_KEEPER_RECOVERY_CAPTURE_DIR")
	assert(not input_dir.is_empty() and not output_dir.is_empty())
	assert(DirAccess.dir_exists_absolute(output_dir))
	var config: Variant = JSON.parse_string(FileAccess.get_file_as_string(input_dir.path_join("candidate-review.json")))
	assert(config is Dictionary and config.get("enabled") == false and config.get("status") == "candidate_only")
	# Godot JSON decodes numbers as floats; Dictionary equality also
	# compares the nested Variant types. Validate dimensions explicitly.
	var cell_meta: Variant = config.get("cell")
	assert(cell_meta is Dictionary and cell_meta.size() == 2)
	for key in ["width", "height"]:
		var value: Variant = cell_meta.get(key)
		assert(typeof(value) in [TYPE_INT, TYPE_FLOAT])
		assert(float(value) == (160.0 if key == "width" else 144.0))
	assert(config.get("columns") == 8 and config.get("rows") == 1 and config.get("footline") == 130)
	assert(config.get("grip_review", {}).get("release_frame") == null)
	var entries: Variant = config.get("entries")
	assert(entries is Array and entries.size() == 2)
	var bank: Dictionary = {}
	for entry in entries:
		assert(entry is Dictionary and entry.get("team") in TEAMS and not bank.has(entry.get("team")))
		assert(entry.get("file") == String(entry["team"]) + "_keeper_recovery_candidate_v1.webp")
		var payload := FileAccess.get_file_as_bytes(input_dir.path_join(String(entry["file"])))
		assert(not payload.is_empty() and payload.size() == int(entry["bytes"]))
		var hasher := HashingContext.new()
		assert(hasher.start(HashingContext.HASH_SHA256) == OK and hasher.update(payload) == OK)
		assert(hasher.finish().hex_encode() == entry["sha256"])
		var sheet := Image.new()
		assert(sheet.load_webp_from_buffer(payload) == OK and sheet.get_size() == Vector2i(1280, 144))
		assert(entry.get("grip_px") is Array and entry["grip_px"].size() == 8)
		var textures: Array[Texture2D] = []
		var pose_hashes := {}
		for i in range(8):
			var cell := sheet.get_region(Rect2i(i * CELL.x, 0, CELL.x, CELL.y))
			var bounds := cell.get_used_rect()
			assert(bounds.position.x >= 5 and bounds.end.x <= 155 and bounds.position.y >= 4 and bounds.end.y == 130)
			assert(bounds.size.x >= 40 and bounds.size.y >= 25)
			var digest := cell.get_data().hex_encode().sha256_text()
			assert(not pose_hashes.has(digest))
			pose_hashes[digest] = true
			if i < HELD_FRAMES:
				var offset: Variant = ChessFootballKeeperDiveR2.grip_offset_px(entry, i, false)
				assert(offset is Vector2)
				var xy: Array = entry["grip_px"][i]
				assert(cell.get_pixel(int(xy[0]), int(xy[1])).a > 0.78)
			else:
				assert(entry["grip_px"][i] == null)
			textures.append(ImageTexture.create_from_image(cell))
		bank[entry["team"]] = {"meta": entry, "textures": textures}
	assert(bank.size() == 2)
	var bridge_config: Variant = JSON.parse_string(FileAccess.get_file_as_string(input_dir.path_join("bridge-review.json")))
	assert(bridge_config is Dictionary and bridge_config.get("enabled") == false and bridge_config.get("status") == "candidate_only")
	assert(bridge_config.get("columns") == 3 and bridge_config.get("rows") == 1 and bridge_config.get("footline") == 130)
	var bridge_entries: Variant = bridge_config.get("entries")
	assert(bridge_entries is Array and bridge_entries.size() == 2)
	for entry in bridge_entries:
		assert(entry is Dictionary and entry.get("team") in TEAMS and not bank[entry["team"]].has("bridge"))
		assert(entry["file"] == String(entry["team"]) + "_keeper_roll_bridge_candidate_v2.webp")
		var raw := FileAccess.get_file_as_bytes(input_dir.path_join(String(entry["file"])))
		var digest := HashingContext.new()
		assert(raw.size() == int(entry["bytes"]))
		assert(digest.start(HashingContext.HASH_SHA256) == OK and digest.update(raw) == OK)
		assert(digest.finish().hex_encode() == entry["sha256"])
		var sheet := Image.new()
		assert(sheet.load_webp_from_buffer(raw) == OK and sheet.get_size() == Vector2i(480, 144))
		var textures: Array[Texture2D] = []
		assert(entry["grip_px"].size() == 3 and entry["lift_px"].size() == 3)
		for i in range(3):
			var cell := sheet.get_region(Rect2i(i * CELL.x, 0, CELL.x, CELL.y))
			var bounds := cell.get_used_rect()
			assert(bounds.position.x >= 5 and bounds.end.x <= 155 and bounds.position.y >= 4)
			assert(bounds.end.y == 130 - int(entry["lift_px"][i]))
			textures.append(ImageTexture.create_from_image(cell))
		# Adapt to the existing eight-slot grip projection contract only
		# inside this review. The actual three-cell strip stays separate.
		var anchors: Array = entry["grip_px"].duplicate(true)
		anchors.resize(8)
		var bridge_meta: Dictionary = entry.duplicate(true)
		bridge_meta["grip_px"] = anchors
		for i in range(3):
			assert(ChessFootballKeeperDiveR2.grip_offset_px(bridge_meta, i, false) is Vector2)
		bank[entry["team"]]["bridge"] = {"meta": bridge_meta, "textures": textures}
	var foot_config: Variant = JSON.parse_string(FileAccess.get_file_as_string(input_dir.path_join("foot-review.json")))
	assert(foot_config is Dictionary and foot_config.get("enabled") == false and foot_config.get("status") == "candidate_only")
	assert(foot_config.get("columns") == 4 and foot_config.get("rows") == 1 and foot_config.get("footline") == 130)
	assert(foot_config.get("ball_baked") == false and foot_config.get("shadow_baked") == false)
	assert(foot_config.get("entries") is Array and foot_config["entries"].size() == 2)
	for entry in foot_config["entries"]:
		assert(entry is Dictionary and entry.get("team") in TEAMS and not bank[entry["team"]].has("foot"))
		var raw := FileAccess.get_file_as_bytes(input_dir.path_join(String(entry["file"])))
		var digest := HashingContext.new()
		assert(raw.size() == int(entry["bytes"]))
		assert(digest.start(HashingContext.HASH_SHA256) == OK and digest.update(raw) == OK)
		assert(digest.finish().hex_encode() == entry["sha256"])
		var sheet := Image.new()
		assert(sheet.load_webp_from_buffer(raw) == OK and sheet.get_size() == Vector2i(640, 144))
		var textures: Array[Texture2D] = []
		for i in range(4):
			var cell := sheet.get_region(Rect2i(i * CELL.x, 0, CELL.x, CELL.y))
			var bounds := cell.get_used_rect()
			assert(bounds.end.y == 130 and bounds.position.x >= 5 and bounds.end.x <= 155)
			textures.append(ImageTexture.create_from_image(cell))
		bank[entry["team"]]["foot"] = textures
	var transition_config: Variant = JSON.parse_string(FileAccess.get_file_as_string(input_dir.path_join("foot-transition-review.json")))
	assert(transition_config is Dictionary and transition_config.get("enabled") == false and transition_config.get("status") == "candidate_only")
	assert(transition_config.get("columns") == 2 and transition_config.get("rows") == 1 and transition_config.get("footline") == 130)
	assert(transition_config.get("ball_baked") == false and transition_config.get("shadow_baked") == false)
	assert(transition_config.get("entries") is Array and transition_config["entries"].size() == 2)
	for entry in transition_config["entries"]:
		assert(entry is Dictionary and entry.get("team") in TEAMS and not bank[entry["team"]].has("transition"))
		var raw := FileAccess.get_file_as_bytes(input_dir.path_join(String(entry["file"])))
		var digest := HashingContext.new()
		assert(raw.size() == int(entry["bytes"]))
		assert(digest.start(HashingContext.HASH_SHA256) == OK and digest.update(raw) == OK)
		assert(digest.finish().hex_encode() == entry["sha256"])
		var sheet := Image.new()
		assert(sheet.load_webp_from_buffer(raw) == OK and sheet.get_size() == Vector2i(320, 144))
		var textures: Array[Texture2D] = []
		for i in range(2):
			var cell := sheet.get_region(Rect2i(i * CELL.x, 0, CELL.x, CELL.y))
			assert(cell.get_used_rect().end.y == 130)
			textures.append(ImageTexture.create_from_image(cell))
		var anchors: Array = transition_config["grip_px"].duplicate(true)
		anchors.resize(8)
		bank[entry["team"]]["transition"] = {"textures": textures, "meta": {"grip_px": anchors}}
	for team_id in range(2):
		var roll_meta := ChessFootballKeeperDiveR2.review_entry(team_id, "land_roll")
		assert(not roll_meta.is_empty())
		var roll_bytes := FileAccess.get_file_as_bytes(input_dir.path_join(String(roll_meta["file"])))
		var roll_textures := ChessFootballKeeperDiveR2.frames_from_verified_bytes(roll_bytes, roll_meta)
		assert(roll_textures.size() == 8)
		# Retain the existing verified contact; only supplement the local
		# review copy with the manually annotated landing/recovery grips.
		var contact: Array = roll_meta["grip_px"][ROLL_FIRST]
		assert(float(contact[0]) == 143.5 and float(contact[1]) == 74.5)
		roll_meta["grip_px"] = ROLL_GRIPS.duplicate(true)
		bank[TEAMS[team_id]]["roll"] = {"meta": roll_meta, "textures": roll_textures}

	var packed := load("res://main.tscn") as PackedScene
	assert(packed != null)
	var game = packed.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	for _step in range(4):
		await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.ball.set_process(false)
	game.ball.set_physics_process(false)
	assert(game.debug_team_counts() == [11, 11])
	var presenter: ChessFootball3DPresenter = game.presentation_3d
	var score_before: Array = game.score.duplicate()
	var time_before: float = game.match_seconds
	var centre: Vector2 = game.match_pitch.get_center()
	game.kickoff_active = false
	game.goal_restart_active = false
	game.set_piece_active = false
	for team_id in range(2):
		for athlete in game.teams[team_id]:
			athlete.set_process(false)
			athlete.set_physics_process(false)
			athlete.global_position = game.match_pitch.position + Vector2(90.0 + float(athlete.squad_index) * 55.0, 90.0 + float(team_id) * 180.0)
			athlete.velocity = Vector2.ZERO
			athlete.action_lock_seconds = 0.0
	Trajectory.self_test()
	_review_distribution_selector_boundaries()
	var trajectory_rows: Array[Dictionary] = []
	var captures := 0
	var roll_captures := 0
	var bridge_captures := 0
	var shadow_pairs := 0
	var clock_captures := 0
	var original_ball_cast := presenter.ball_node.cast_shadow
	assert(original_ball_cast == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	var bridge_rows: Array[Dictionary] = []
	for team_id in range(2):
		var keeper: Footballer = game.teams[team_id][0]
		var original_pos := keeper.global_position
		keeper.global_position = centre
		game.ball.attach_to(keeper)
		var physical_ball: Vector2 = game.ball.global_position
		for view in ["broadcast", "tactical"]:
			for _focus in range(4):
				game.debug_focus_presentation()
			presenter.sync_presentation(0.0, view)
			# The candidate already paints its sleeves and gloves. This
			# manually staged review must suppress the legacy 3D catch rig,
			# just as the real presenter does for an admitted catch atlas.
			# Never set the live loaded flag or install candidate textures.
			var rig: Node3D = presenter.keeper_catch_rigs.get(int(keeper.get_instance_id()))
			assert(rig != null, "Expected real XI fallback catch rig")
			rig.hide()
			assert(not presenter.debug_keeper_catch_hands_visible(keeper))
			var sprite: AnimatedSprite3D = presenter.player_sprites[keeper.get_instance_id()]
			var quad := presenter.xi_raster_meshes[keeper.get_instance_id()] as MeshInstance3D
			assert(quad != null and quad.is_visible_in_tree() and not sprite.is_visible_in_tree())
			var panel := quad.mesh as QuadMesh
			var material := quad.material_override as StandardMaterial3D
			assert(panel != null and material != null)
			var camera := game.get_viewport().get_camera_3d() as Camera3D
			assert(camera != null)
			var ordinary := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
			var body_scale: float = sprite.scale.y
			var ground_y: float = sprite.position.y - (ChessFootballSpriteBank.frame_bottom(ordinary) - 72.0) * sprite.pixel_size * body_scale
			quad.position.y = ground_y + (130.0 - 72.0) * sprite.pixel_size * body_scale
			quad.position.x = 0.0
			quad.rotation.z = 0.0
			quad.scale = Vector3(body_scale, body_scale, 1.0)
			panel.size = Vector2(CELL) * sprite.pixel_size
			material.no_depth_test = false
			material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if view == "tactical" else BaseMaterial3D.BILLBOARD_FIXED_Y
			# The mesh can cast a real directional-light shadow even when
			# the separate auxiliary ball_shadow node is hidden. Keep the
			# real keeper's ground decal untouched throughout this review.
			var proxy: Node3D = presenter.player_nodes[keeper.get_instance_id()]
			var contact_shadow := proxy.get_node_or_null("ContactShadow") as MeshInstance3D
			assert(contact_shadow != null and contact_shadow.visible)
			var contact_transform := contact_shadow.global_transform
			presenter.ball_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var anchor := camera.unproject_position(quad.global_position)
			var montage := Image.create(TILE.x * HELD_FRAMES, TILE.y * 2, false, Image.FORMAT_RGBA8)
			var candidate: Dictionary = bank[TEAMS[team_id]]
			var roll: Dictionary = candidate["roll"]
			var roll_montage := Image.create(TILE.x * ROLL_COUNT, TILE.y * 2, false, Image.FORMAT_RGBA8)
			var crop_hashes := {}
			var roll_crop_hashes := {}
			var bridge: Dictionary = candidate["bridge"]
			var bridge_montage := Image.create(TILE.x * 3, TILE.y * 2, false, Image.FORMAT_RGBA8)
			var bridge_hashes := {}
			for direction in range(2):
				var mirrored := direction == 1
				material.uv1_scale = Vector3(-1.0, 1.0, 1.0) if mirrored else Vector3.ONE
				material.uv1_offset = Vector3(1.0, 0.0, 0.0) if mirrored else Vector3.ZERO
				var points: Array[Vector2] = []
				# Sample the existing save-clock selector at each roll cell
				# midpoint. This is deterministic staged visual review, not
				# a live save simulation or a new gameplay animation clock.
				for j in range(ROLL_COUNT):
					var expected_frame := ROLL_FIRST + j
					var remaining := ROLL_SECONDS * (1.0 - (float(expected_frame) + 0.5) / 8.0)
					var pose := ChessFootballKeeperDiveR2.save_pose_for("roll", remaining, ROLL_SECONDS, -1.0 if mirrored else 1.0)
					assert(pose.get("action") == "land_roll" and pose.get("frame") == expected_frame and pose.get("mirrored") == mirrored)
					material.albedo_texture = roll["textures"][expected_frame]
					var roll_grip := ChessFootballKeeperDiveR2.projected_grip(camera, quad, roll["meta"], expected_frame, mirrored, view == "tactical", presenter.XI_BALL_VISUAL_RADIUS, 0.01)
					assert(not roll_grip.is_empty())
					points.append(camera.unproject_position(roll_grip["ball"]))
					presenter.ball_node.global_position = roll_grip["ball"]
					presenter.ball_node.show()
					presenter.ball_shadow.hide()
					await process_frame
					await RenderingServer.frame_post_draw
					assert(game.ball.carrier == keeper and game.ball.global_position == physical_ball and keeper.global_position == centre)
					assert(material.albedo_texture == roll["textures"][expected_frame])
					assert(not presenter.debug_keeper_catch_hands_visible(keeper) and not presenter.ball_shadow.visible)
					assert(camera.unproject_position(presenter.ball_node.global_position).distance_to(camera.unproject_position(roll_grip["plane"])) < 0.5)
					var roll_image: Image = game.get_viewport().get_texture().get_image()
					var roll_corner := Vector2i(anchor) - TILE / 2
					assert(roll_corner.x >= 0 and roll_corner.y >= 0 and roll_corner.x + TILE.x <= roll_image.get_width() and roll_corner.y + TILE.y <= roll_image.get_height())
					var roll_crop := roll_image.get_region(Rect2i(roll_corner, TILE))
					roll_crop.convert(Image.FORMAT_RGBA8)
					var roll_digest := roll_crop.get_data().hex_encode().sha256_text()
					assert(not roll_crop_hashes.has(roll_digest), "Repeated roll candidate capture")
					roll_crop_hashes[roll_digest] = true
					roll_montage.blit_rect(roll_crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(j * TILE.x, direction * TILE.y))
					assert(presenter.ball_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
					assert(contact_shadow.visible and contact_shadow.global_transform.is_equal_approx(contact_transform))
					roll_captures += 1
				for i in range(HELD_FRAMES):
					material.albedo_texture = candidate["textures"][i]
					var grip := ChessFootballKeeperDiveR2.projected_grip(camera, quad, candidate["meta"], i, mirrored, view == "tactical", presenter.XI_BALL_VISUAL_RADIUS, 0.01)
					assert(not grip.is_empty())
					if i > 0:
						points.append(camera.unproject_position(grip["ball"]))
					presenter.ball_node.global_position = grip["ball"]
					presenter.ball_node.show()
					presenter.ball_shadow.hide()
					await process_frame
					await RenderingServer.frame_post_draw
					assert(game.ball.carrier == keeper and game.ball.global_position == physical_ball and keeper.global_position == centre)
					assert(material.albedo_texture == candidate["textures"][i])
					assert(not presenter.debug_keeper_catch_hands_visible(keeper),
						"Legacy catch hands must not contaminate the painted candidate")
					assert(not presenter.ball_shadow.visible)
					assert(camera.unproject_position(presenter.ball_node.global_position).distance_to(camera.unproject_position(grip["plane"])) < 0.5)
					var image: Image = game.get_viewport().get_texture().get_image()
					var corner := Vector2i(anchor) - TILE / 2
					assert(corner.x >= 0 and corner.y >= 0 and corner.x + TILE.x <= image.get_width() and corner.y + TILE.y <= image.get_height())
					var crop := image.get_region(Rect2i(corner, TILE))
					crop.convert(Image.FORMAT_RGBA8)
					var digest := crop.get_data().hex_encode().sha256_text()
					assert(not crop_hashes.has(digest), "Repeated candidate capture")
					crop_hashes[digest] = true
					montage.blit_rect(crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(i * TILE.x, direction * TILE.y))
					assert(presenter.ball_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
					assert(contact_shadow.visible and contact_shadow.global_transform.is_equal_approx(contact_transform))
					captures += 1
				# Variant B: roll 3..7 then recovery 1..4. Compare a
				# continuous projected trajectory to the displayed pose anchor.
				# Report drift; do not mistake smoother motion for contact.
				assert(points.size() == 9)
				var bridged: Array[Vector2] = [points[0]]
				for i in range(3):
					material.albedo_texture = bridge["textures"][i]
					var grip := ChessFootballKeeperDiveR2.projected_grip(camera, quad, bridge["meta"], i, mirrored, view == "tactical", presenter.XI_BALL_VISUAL_RADIUS, 0.01)
					assert(not grip.is_empty())
					bridged.append(camera.unproject_position(grip["ball"]))
					presenter.ball_node.global_position = grip["ball"]
					await process_frame
					await RenderingServer.frame_post_draw
					assert(game.ball.carrier == keeper and game.ball.global_position == physical_ball and keeper.global_position == centre)
					assert(material.albedo_texture == bridge["textures"][i])
					assert(not presenter.debug_keeper_catch_hands_visible(keeper) and not presenter.ball_shadow.visible)
					assert(camera.unproject_position(presenter.ball_node.global_position).distance_to(camera.unproject_position(grip["plane"])) < 0.5)
					var image: Image = game.get_viewport().get_texture().get_image()
					var corner := Vector2i(anchor) - TILE / 2
					assert(corner.x >= 0 and corner.y >= 0 and corner.x + TILE.x <= image.get_width() and corner.y + TILE.y <= image.get_height())
					var crop := image.get_region(Rect2i(corner, TILE))
					crop.convert(Image.FORMAT_RGBA8)
					var digest := crop.get_data().hex_encode().sha256_text()
					assert(not bridge_hashes.has(digest))
					bridge_hashes[digest] = true
					bridge_montage.blit_rect(crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(i * TILE.x, direction * TILE.y))
					assert(presenter.ball_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
					assert(contact_shadow.visible and contact_shadow.global_transform.is_equal_approx(contact_transform))
					bridge_captures += 1
					if direction == 0 and i == 0:
						# Same pose, camera, ball and contact decal; toggle
						# only the ball mesh's native shadow for evidence.
						presenter.ball_node.cast_shadow = original_ball_cast
						await process_frame
						await RenderingServer.frame_post_draw
						var before: Image = game.get_viewport().get_texture().get_image().get_region(Rect2i(corner, TILE))
						before.convert(Image.FORMAT_RGBA8)
						var pair := Image.create(TILE.x * 2, TILE.y, false, Image.FORMAT_RGBA8)
						pair.blit_rect(before, Rect2i(Vector2i.ZERO, TILE), Vector2i.ZERO)
						pair.blit_rect(crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(TILE.x, 0))
						assert(pair.save_png(output_dir.path_join("keeper-ball-shadow-ab-%s-%s.png" % [TEAMS[team_id], view])) == OK)
						assert(contact_shadow.visible and contact_shadow.global_transform.is_equal_approx(contact_transform))
						assert(not presenter.ball_shadow.visible and game.ball.global_position == physical_ball and game.ball.carrier == keeper)
						print("FOOTBALL_KEEPER_SHADOW_PAIR ", TEAMS[team_id], " ", view, " pixels_changed=", before.get_data() != crop.get_data())
						presenter.ball_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						shadow_pairs += 1
				for i in range(1, points.size()):
					bridged.append(points[i])
				assert(bridged.size() == 12)
				for fps in Trajectory.RATES:
					for phase in Trajectory.PHASES:
						var comparison := Trajectory.sample(bridged, fps, phase, true)
						comparison["team"] = TEAMS[team_id]
						comparison["view"] = view
						comparison["mirrored"] = mirrored
						bridge_rows.append(comparison)
				for fps in Trajectory.RATES:
					for phase in Trajectory.PHASES:
						var row := Trajectory.sample(points, fps, phase)
						row["team"] = TEAMS[team_id]
						row["view"] = view
						row["mirrored"] = mirrored
						trajectory_rows.append(row)
			assert(montage.save_png(output_dir.path_join("keeper-recovery-%s-%s.png" % [TEAMS[team_id], view])) == OK)
			assert(roll_montage.save_png(output_dir.path_join("keeper-roll-seam-%s-%s.png" % [TEAMS[team_id], view])) == OK)
			assert(bridge_montage.save_png(output_dir.path_join("keeper-bridge-%s-%s.png" % [TEAMS[team_id], view])) == OK)
		presenter.ball_node.cast_shadow = original_ball_cast
		game.ball.release(Vector2.RIGHT, 0.0)
		clock_captures += await _review_authoritative_render(game, presenter, keeper, bank[TEAMS[team_id]], output_dir)
		keeper.global_position = original_pos
		presenter.sync_presentation(0.0, "broadcast")
	await _review_native_foot_renderer(game, presenter, bank, output_dir)
	_review_live_recovery_bank(game, presenter, bank)
	_review_live_preparation_bank(game, presenter)
	assert(captures == 40 and game.score == score_before and game.match_seconds == time_before)
	assert(roll_captures == 40)
	assert(clock_captures == 128)
	print("FOOTBALL_KEEPER_NATIVE_CLOCK_RENDER_OK captures=128 legal_saves=8 release_ai=true review_only=true")
	assert(shadow_pairs == 4 and presenter.ball_node.cast_shadow == original_ball_cast)
	print("FOOTBALL_KEEPER_SHADOW_REVIEW_OK pairs=4 body_contact_preserved=true mesh_cast_restored=true")
	assert(trajectory_rows.size() == 96 and bridge_rows.size() == 96 and bridge_captures == 24)
	var report := FileAccess.open(output_dir.path_join("keeper-trajectory-report.json"), FileAccess.WRITE)
	assert(report != null)
	report.store_string(JSON.stringify({"review_only": true, "variant": "B", "coordinate_space": "native screen pixels", "rows": trajectory_rows}, "\t"))
	report.close()
	var bridge_report := FileAccess.open(output_dir.path_join("keeper-bridge-trajectory-report.json"), FileAccess.WRITE)
	assert(bridge_report != null)
	bridge_report.store_string(JSON.stringify({"review_only": true, "variant": "C", "coordinate_space": "native screen pixels", "duration_seconds": Trajectory.DURATION, "rows": bridge_rows}, "\t"))
	bridge_report.close()
	print("FOOTBALL_KEEPER_BRIDGE_REVIEW_OK captures=24 rows=96 disabled=true")
	print("FOOTBALL_KEEPER_TRAJECTORY_REVIEW_OK rows=96 fps=15/30/60 contact_not_approved=true")
	print("FOOTBALL_KEEPER_RECOVERY_REVIEW_OK captures=40 held_only=true disabled=true")
	print("FOOTBALL_KEEPER_ROLL_SEAM_REVIEW_OK captures=40 save_clock_sampled=true provisional=true")
	quit(0)


# The normal presenter now consumes the actual selector after opt-in.
# Unlike the earlier strips this does not change any quad or material by hand.
func _review_native_foot_renderer(game: Node, presenter: ChessFootball3DPresenter, bank: Dictionary, output_dir: String) -> void:
	# Verify the shipped manifest and decoder, not a second hand-built row.
	var loader = preload("res://scripts/football_keeper_foot_r2.gd")
	var active: Dictionary = loader.active_bank()
	assert(active.size() == 2)
	var rows := {}
	for team_id in range(2):
		var source: Dictionary = active[team_id]
		var raw := FileAccess.get_file_as_bytes(OS.get_environment("FOOTBALL_KEEPER_RECOVERY_REVIEW_DIR").path_join(String(source["file"])))
		assert(raw.size() == int(source["bytes"]))
		var image := ChessFootballR2AtlasLoader.decode_verified_webp(raw, source, loader.ROOT)
		var frames: Array[Texture2D] = loader.frames_from_verified_image(image, source)
		assert(frames.size() == 4)
		for index in range(4):
			assert(frames[index].get_image().get_data() == bank[TEAMS[team_id]]["foot"][index].get_image().get_data())
		rows[team_id] = frames
	var viewport := game.get_viewport() as Viewport
	var camera := viewport.get_camera_3d()
	var previous: Footballer = game.controlled
	var saved_positions := {}
	for club in game.teams:
		for athlete: Footballer in club:
			saved_positions[athlete] = athlete.global_position
	for team_id in range(2):
		var keeper: Footballer = game.teams[team_id][0]
		keeper.advance_action_clock(keeper.action_lock_seconds + 1.0)
		keeper.begin_keeper_hold(0.0)
	game.ball.release(Vector2.RIGHT, 0.0)
	assert(not presenter.install_keeper_foot_review_bank({0: rows[0]}))
	assert(not presenter.install_keeper_foot_review_bank({0: rows[0], 1: []}))
	for team_id in range(2):
		var keeper: Footballer = game.teams[team_id][0]
		var sprite: AnimatedSprite3D = presenter.player_sprites[keeper.get_instance_id()]
		assert(not sprite.sprite_frames.has_animation(presenter.KEEPER_FOOT_REVIEW_ANIMATION))
	game.ball.attach_to(game.teams[0][0])
	assert(not presenter.install_keeper_foot_review_bank(rows))
	game.ball.release(Vector2.RIGHT, 0.0)
	assert(presenter.install_keeper_foot_review_bank(rows))
	assert(not presenter.install_keeper_foot_review_bank(rows))
	game._select_player(game.teams[0][1])
	var sequences := 0
	for team_id in range(2):
		var keeper: Footballer = game.teams[team_id][0]
		var direction := 1.0 if team_id == 0 else -1.0
		var goal := ChessFootballMath.goal_center(1 - team_id, game.match_pitch)
		var save_position := goal + Vector2(direction * 250.0, 0.0)
		var outlet: Footballer = game.teams[team_id][1]
		var key := int(keeper.get_instance_id())
		var sprite: AnimatedSprite3D = presenter.player_sprites[key]
		var quad: MeshInstance3D = presenter.xi_raster_meshes[key]
		var material := quad.material_override as StandardMaterial3D
		var proxy: Node3D = presenter.player_nodes[key]
		for mode in ["broadcast", "tactical"]:
			for kind in ["ground", "lifted"]:
				game.ball.release(Vector2.RIGHT, 0.0)
				for athlete: Footballer in saved_positions:
					athlete.global_position = game.match_pitch.get_center() + Vector2(
						(1.0 if athlete.team_id == 0 else -1.0) * (40.0 + 24.0 * float(athlete.squad_index)),
						(float(athlete.squad_index) - 5.0) * 55.0)
				keeper.global_position = save_position
				keeper.advance_action_clock(keeper.action_lock_seconds + 1.0)
				keeper.begin_keeper_hold(0.0)
				if kind == "ground":
					outlet.global_position = save_position + Vector2(direction * 250.0, 100.0)
				game.ball.attach_to(keeper)
				presenter.sync_presentation(8.0, mode)
				assert(sprite.animation != presenter.KEEPER_FOOT_REVIEW_ANIMATION)
				var physical: Vector2 = game.ball.global_position
				var age: float = 0.0 if kind == "ground" else game.KEEPER_DISTRIBUTION_WAIT_SECONDS + 0.01
				game.keeper_distribution_started_at[key] = game.match_seconds - age
				game._update_keeper_ai(keeper, 0.0)
				assert(game.ball.carrier == null and game.ball.global_position == physical and game.ball.keeper_distribution_for(keeper) == kind)
				var samples := PackedInt32Array([0, 6, 14]) if kind == "ground" else PackedInt32Array([0, 6, 12, 20])
				var expected := PackedInt32Array([0, 2, 3]) if kind == "ground" else PackedInt32Array([0, 1, 2, 3])
				var sheet := Image.create(TILE.x * expected.size(), TILE.y, false, Image.FORMAT_RGBA8)
				var slot := 0
				for tick in range(samples[samples.size() - 1] + 1):
					if tick > 0:
						keeper.advance_action_clock(1.0 / 60.0)
						game.ball.tick_ball(1.0 / 60.0)
					var origin: Vector2 = game.ball.global_position
					var height: float = game.ball.flight_height
					var velocity: Vector2 = game.ball.velocity
					presenter.sync_presentation(0.0 if tick == 0 else 1.0 / 60.0, mode)
					assert(game.ball.carrier == null and game.ball.global_position == origin and game.ball.flight_height == height and game.ball.velocity == velocity)
					assert(sprite.animation == presenter.KEEPER_FOOT_REVIEW_ANIMATION)
					assert(sprite.flip_h == (direction < 0.0))
					var selected := presenter.keeper_distribution_art_pose(keeper)
					assert(sprite.frame == int(selected["frame"]) and material.albedo_texture == rows[team_id][sprite.frame])
					assert(presenter.ball_shadow.visible and presenter.ball_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
					assert(not material.no_depth_test)
					if tick == samples[slot]:
						assert(sprite.frame == expected[slot])
						await process_frame
						await RenderingServer.frame_post_draw
						sheet.blit_rect(_clock_render_crop(viewport, camera, proxy), Rect2i(Vector2i.ZERO, TILE), Vector2i(slot * TILE.x, 0))
						slot += 1
						if slot == expected.size():
							break
				assert(slot == expected.size())
				assert(sheet.save_png(output_dir.path_join("keeper-foot-native-renderer-%s-%s-%s.png" % [TEAMS[team_id], mode, kind])) == OK)
				keeper.advance_action_clock(keeper.action_lock_seconds + 0.01)
				presenter.sync_presentation(0.0, mode)
				assert(sprite.animation != presenter.KEEPER_FOOT_REVIEW_ANIMATION)
				sequences += 1
	game.ball.release(Vector2.RIGHT, 0.0)
	for athlete: Footballer in saved_positions:
		athlete.global_position = saved_positions[athlete]
	if previous != null:
		game._select_player(previous)
	assert(sequences == 8)
	print("FOOTBALL_KEEPER_NATIVE_FOOT_RENDERER_OK sequences=8 paired=true no_manual_texture=true native_only=true")


# The same decoder and paired admission as Web; no manual quad changes.
func _review_live_recovery_bank(game: Node, presenter: ChessFootball3DPresenter, bank: Dictionary) -> void:
	game.ball.release(Vector2.RIGHT, 0.0)
	var positions := {}
	for club in game.teams:
		for athlete: Footballer in club:
			positions[athlete] = athlete.global_position
	for team_id in range(2):
		var keeper: Footballer = game.teams[team_id][0]
		keeper.advance_action_clock(keeper.action_lock_seconds + 1.0)
		keeper.begin_keeper_hold(0.0)
		var frames: Array[Texture2D] = []
		frames.assign(bank[TEAMS[team_id]]["roll"]["textures"])
		assert(presenter._install_verified_keeper_dive_row(team_id, "land_roll", frames))
	assert(presenter._load_keeper_recovery_bank(OS.get_environment("FOOTBALL_KEEPER_RECOVERY_REVIEW_DIR"), false))
	presenter._flush_keeper_recovery_bank()
	assert(presenter._keeper_recovery_installed)
	var previous: Footballer = game.controlled
	game._select_player(game.teams[0][1])
	for team_id in range(2):
		var keeper: Footballer = game.teams[team_id][0]
		var old_skill: int = keeper.scouting_keeping
		keeper.scouting_keeping = 90
		var direction := 1.0 if team_id == 0 else -1.0
		var position: Vector2 = ChessFootballMath.goal_center(1 - team_id, game.match_pitch) + Vector2(direction * 250.0, 0.0)
		var sprite: AnimatedSprite3D = presenter.player_sprites[keeper.get_instance_id()]
		var quad: MeshInstance3D = presenter.xi_raster_meshes[keeper.get_instance_id()]
		var material := quad.material_override as StandardMaterial3D
		for mode in ["broadcast", "tactical"]:
			game.ball.release(Vector2.RIGHT, 0.0)
			keeper.global_position = position
			var reach: float = game.KEEPER_SAVE_RANGE * keeper.keeper_reflex_multiplier()
			game.ball.global_position = position + Vector2(0.0, direction * reach * 0.85)
			game.ball.velocity = Vector2(-650.0 if team_id == 0 else 650.0, 0.0)
			game.ball.flight_height = 0.0
			assert(game.debug_try_keeper_save(keeper))
			assert(keeper.keeper_dive_landing == "roll")
			var physical: Vector2 = game.ball.global_position
			var seen := {}
			var approach_start := Vector3.ZERO
			var approach_samples := 0
			for tick in range(48):
				if tick > 0:
					keeper._process(1.0 / 60.0)
				presenter.sync_presentation(8.0 if tick == 0 else 1.0 / 60.0, mode)
				var pose := CandidateClock.select_pose(keeper.keeper_save_seconds, keeper.keeper_save_total,
					keeper.keeper_hold_seconds, keeper.keeper_hold_total, "roll", true)
				var family := String(pose["bank"])
				var animation := &"keeper_dive_land_roll"
				if family == "bridge":
					animation = presenter.KEEPER_BRIDGE_ANIMATION
				elif family == "recovery":
					animation = presenter.KEEPER_RECOVERY_ANIMATION
				assert(sprite.animation == animation and sprite.frame == int(pose["frame"]))
				assert(material.albedo_texture == sprite.sprite_frames.get_frame_texture(animation, sprite.frame))
				assert(game.ball.carrier == keeper and game.ball.global_position == physical and keeper.global_position == position)
				assert(not presenter.ball_shadow.visible and presenter.ball_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
				if tick == 0:
					approach_start = presenter._keeper_roll_approach_start
				var approaching: bool = family == "roll" and sprite.frame < 3
				var source: Dictionary = presenter._keeper_recovery_sources[team_id][family]
				var grip := ChessFootballKeeperDiveR2.projected_grip(presenter.camera, quad, source,
					3 if approaching else sprite.frame, sprite.flip_h, mode == "tactical",
					presenter.XI_BALL_VISUAL_RADIUS, presenter.XI_KEEPER_GRIP_CLEARANCE)
				assert(not grip.is_empty())
				var expected: Vector3 = grip["ball"]
				if approaching:
					assert(presenter._keeper_roll_approach_start == approach_start)
					var phase := 1.0 - keeper.keeper_save_ratio()
					expected = approach_start.lerp(expected, smoothstep(0.0, 1.0, clampf(phase * 8.0 / 3.0, 0.0, 1.0)))
					approach_samples += 1
				assert(presenter.ball_node.position.distance_to(expected) < 0.001, "Live roll contact must follow its authoritative clock")
				seen["%s:%d" % [family, sprite.frame]] = true
			assert(seen.size() == 15 and approach_samples == 15)
			print("FOOTBALL_KEEPER_LIVE_APPROACH_OK team=", team_id, " camera=", mode, " samples=", approach_samples)
			# Holding has ended, but the AI may legally wait for an outlet.
			# Verify the last recovery texture and ball remain continuous.
			keeper.velocity = Vector2.ZERO
			var final_contact: Vector3 = presenter.ball_node.position
			var final_texture := material.albedo_texture
			var serial: int = keeper.action_visual_serial
			keeper._process(0.30)
			assert(not keeper.keeper_save_active() and not keeper.keeper_hold_active())
			for sample in range(3):
				presenter.sync_presentation(0.0, mode)
				assert(sprite.animation == presenter.KEEPER_RECOVERY_ANIMATION and sprite.frame == 4)
				assert(material.albedo_texture == final_texture)
				assert(presenter.ball_node.position.distance_to(final_contact) < 0.001)
				assert(game.ball.carrier == keeper and game.ball.global_position == physical and keeper.action_visual_serial == serial)
				assert(not presenter.ball_shadow.visible and presenter.ball_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			# Movement is allowed even with time left in the existing hold.
			# Exercise real body displacement, not just a changed velocity.
			keeper.begin_keeper_hold(0.10)
			keeper.velocity = Vector2(direction * 50.0, 0.0)
			var origin_before_move := presenter.keeper_catch_origin
			var actor_before := presenter.world_to_stage(keeper.global_position)
			keeper.global_position += Vector2(direction * 8.0, 3.0)
			game.ball.tick_ball(0.0)
			var moved_physical: Vector2 = game.ball.global_position
			var displacement := presenter.world_to_stage(keeper.global_position) - actor_before
			presenter.sync_presentation(0.0, mode)
			assert(sprite.animation != presenter.KEEPER_RECOVERY_ANIMATION)
			assert(presenter.keeper_catch_origin.distance_to(origin_before_move + displacement) < 0.001)
			assert(presenter.ball_node.position.distance_to(final_contact + displacement) < 0.001)
			assert(keeper.keeper_hold_active())
			presenter.sync_presentation(0.0, mode)
			assert(presenter.keeper_catch_origin.distance_to(origin_before_move + displacement) < 0.001)
			assert(game.ball.carrier == keeper and game.ball.global_position == moved_physical)
			keeper.velocity = Vector2.ZERO
			keeper.global_position = position
			game.ball.tick_ball(0.0)
			presenter.sync_presentation(0.0, mode)
			assert(sprite.animation != presenter.KEEPER_RECOVERY_ANIMATION)
			assert(game.ball.carrier == keeper and game.ball.global_position == physical)
			assert(presenter.keeper_catch_origin.distance_to(origin_before_move) < 0.001)
			print("FOOTBALL_KEEPER_CARRY_ORIGIN_OK team=", team_id, " camera=", mode)
			print("FOOTBALL_KEEPER_STANDING_GRIP_OK team=", team_id, " camera=", mode)
			game.ball.release(Vector2(direction, 0.0), 300.0)
			presenter.sync_presentation(0.0, mode)
			assert(presenter.ball_shadow.visible and presenter.ball_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			keeper.begin_keeper_hold(0.0)
		keeper.scouting_keeping = old_skill
	for athlete: Footballer in positions:
		athlete.global_position = positions[athlete]
	if previous != null:
		game._select_player(previous)
	print("FOOTBALL_KEEPER_RECOVERY_LIVE_NATIVE_OK clubs=2 cameras=2 poses=15")


# Test actual advisory renderer, ground deposit, immediate committed release
# and cancellation without modifying authoritative ball position or time.
func _review_live_preparation_bank(game: Node, presenter: ChessFootball3DPresenter) -> void:
	game.ball.release(Vector2.RIGHT, 0.0)
	var positions := {}
	for club in game.teams:
		for athlete: Footballer in club:
			positions[athlete] = athlete.global_position
	for team_id in range(2):
		var keeper: Footballer = game.teams[team_id][0]
		keeper.advance_action_clock(keeper.action_lock_seconds + 1.0)
		keeper.begin_keeper_hold(0.0)
	assert(presenter._load_keeper_preparation_bank(OS.get_environment("FOOTBALL_KEEPER_RECOVERY_REVIEW_DIR"), false))
	presenter._flush_keeper_preparation_bank()
	assert(presenter._keeper_preparation_installed)
	var previous: Footballer = game.controlled
	var saved_time: float = game.match_seconds
	game._select_player(game.teams[0][1])
	var sequences := 0
	for team_id in range(2):
		var keeper: Footballer = game.teams[team_id][0]
		var outlet: Footballer = game.teams[team_id][1]
		var key := int(keeper.get_instance_id())
		var direction := 1.0 if team_id == 0 else -1.0
		var position: Vector2 = ChessFootballMath.goal_center(1 - team_id, game.match_pitch) + Vector2(direction * 250.0, 0.0)
		var sprite: AnimatedSprite3D = presenter.player_sprites[key]
		var quad: MeshInstance3D = presenter.xi_raster_meshes[key]
		var material := quad.material_override as StandardMaterial3D
		for mode in ["broadcast", "tactical"]:
			for kind in ["ground", "lifted"]:
				game.ball.release(Vector2.RIGHT, 0.0)
				game.match_seconds = saved_time
				for athlete: Footballer in positions:
					athlete.global_position = game.match_pitch.get_center() + Vector2(
						(1.0 if athlete.team_id == 0 else -1.0) * (40.0 + 24.0 * float(athlete.squad_index)),
						(float(athlete.squad_index) - 5.0) * 55.0)
				keeper.global_position = position
				keeper.advance_action_clock(keeper.action_lock_seconds + 1.0)
				keeper.begin_keeper_hold(0.0)
				game.ball.attach_to(keeper)
				if kind == "ground":
					outlet.global_position = position + Vector2(direction * 250.0, 100.0)
				else:
					game.keeper_distribution_started_at[key] = saved_time
				var physical: Vector2 = game.ball.global_position
				var serial: int = keeper.action_visual_serial
				for slot in range(4):
					var remaining: float = (1.0 - (float(slot) + 0.5) / 4.0) * float(game.XI_KEEPER_PREPARATION_SECONDS)
					if kind == "ground":
						keeper.begin_keeper_hold(remaining)
					else:
						game.match_seconds = saved_time + game.KEEPER_DISTRIBUTION_WAIT_SECONDS - remaining
					var advisory := presenter.keeper_distribution_art_pose(keeper)
					assert(advisory.get("kind") == kind)
					presenter.sync_presentation(8.0 if slot == 0 else 0.0, mode)
					var animation := presenter.KEEPER_RECOVERY_ANIMATION if slot < 2 else presenter.KEEPER_TRANSITION_ANIMATION
					assert(sprite.animation == animation and sprite.frame == int(advisory["frame"]))
					assert(sprite.flip_h == (direction < 0.0))
					assert(material.albedo_texture == sprite.sprite_frames.get_frame_texture(animation, sprite.frame))
					assert(game.ball.carrier == keeper and game.ball.global_position == physical and keeper.action_visual_serial == serial)
					assert(presenter.ball_shadow.visible == (slot == 3))
					if slot == 3:
						var origin := presenter.world_to_stage(physical, presenter.XI_BALL_VISUAL_RADIUS + presenter.BALL_VISUAL_GROUND_CLEARANCE)
						assert(presenter.ball_node.position.distance_to(origin) < 0.001)
				# The existing AI releases without waiting for any new art timer.
				keeper.begin_keeper_hold(0.0)
				if kind == "lifted":
					game.match_seconds = saved_time + game.KEEPER_DISTRIBUTION_WAIT_SECONDS + 0.01
				game._update_keeper_ai(keeper, 0.0)
				assert(game.ball.carrier == null and game.ball.keeper_distribution_for(keeper) == kind and game.ball.global_position == physical)
				presenter.sync_presentation(0.0, mode)
				assert(sprite.animation == presenter.KEEPER_FOOT_REVIEW_ANIMATION and sprite.frame == 0)
				assert(presenter.ball_shadow.visible and presenter.ball_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
				sequences += 1
		# Cancel a predicted short release: no outlet, no ready pose or ground shadow.
		game.ball.attach_to(keeper)
		outlet.global_position = position + Vector2(direction * 250.0, 100.0)
		keeper.advance_action_clock(keeper.action_lock_seconds + 1.0)
		keeper.begin_keeper_hold(0.01)
		presenter.sync_presentation(0.0, "broadcast")
		assert(sprite.animation == presenter.KEEPER_TRANSITION_ANIMATION)
		outlet.global_position = game.match_pitch.get_center()
		presenter.sync_presentation(0.0, "broadcast")
		assert(sprite.animation != presenter.KEEPER_TRANSITION_ANIMATION and not presenter.ball_shadow.visible and game.ball.carrier == keeper)
		keeper.begin_keeper_hold(0.0)
		game.ball.release(Vector2.RIGHT, 0.0)
		game.keeper_distribution_started_at.erase(key)
	for athlete: Footballer in positions:
		athlete.global_position = positions[athlete]
	game.match_seconds = saved_time
	if previous != null:
		game._select_player(previous)
	assert(sequences == 8)
	print("FOOTBALL_KEEPER_PREPARATION_LIVE_NATIVE_OK sequences=8 no_delay=true cancellation=true")

# Advance the real actor countdowns, then draw the selected verified candidate
# on the existing XI raster. Never install it in the runtime SpriteFrames.
# Frozen match physics is deliberate: this is an isolated legal save fixture,
# not a full live match or a measured device FPS benchmark.
func _review_authoritative_render(
	game: Node, presenter: ChessFootball3DPresenter, keeper: Footballer,
	candidate: Dictionary, output_dir: String
) -> int:
	var key := int(keeper.get_instance_id())
	var team_id: int = keeper.team_id
	var direction := 1.0 if team_id == 0 else -1.0
	var goal := ChessFootballMath.goal_center(1 - team_id, game.match_pitch)
	var save_position := goal + Vector2(direction * 250.0, 0.0)
	var original_skill: int = keeper.scouting_keeping
	var original_cast := presenter.ball_node.cast_shadow
	var viewport := game.get_viewport() as Viewport
	var camera := viewport.get_camera_3d()
	var sprite: AnimatedSprite3D = presenter.player_sprites[key]
	var quad: MeshInstance3D = presenter.xi_raster_meshes[key]
	var panel := quad.mesh as QuadMesh
	var material := quad.material_override as StandardMaterial3D
	var rig: Node3D = presenter.keeper_catch_rigs[key]
	var proxy: Node3D = presenter.player_nodes[key]
	var body_shadow := proxy.get_node_or_null("ContactShadow") as MeshInstance3D
	assert(panel != null and material != null and body_shadow != null and camera != null)
	keeper.scouting_keeping = 90
	var captures := 0
	var release_rows: Array[Dictionary] = []
	var expected := ["roll:0", "roll:1", "roll:2", "roll:3",
		"bridge:0", "bridge:1", "bridge:2", "roll:4", "roll:5",
		"roll:6", "roll:7", "recovery:1", "recovery:2", "recovery:3", "recovery:4"]
	# Explicitly arrange legal outlet geometry instead of relying on the
	# original fixture accidentally choosing a clearance in every case.
	# Preserve all actor positions for the surrounding review.
	var saved_positions := {}
	for club in game.teams:
		for athlete: Footballer in club:
			if athlete != keeper:
				saved_positions[athlete] = athlete.global_position
	var outlet: Footballer = game.teams[team_id][1]
	assert(outlet.role != "keeper" and not outlet.sent_off and outlet.xi_collision_down_seconds <= 0.0)
	for scenario in ["broadcast:lifted", "tactical:lifted", "broadcast:ground", "tactical:ground"]:
		var parts: PackedStringArray = scenario.split(":")
		var mode := parts[0]
		var intended_kind := parts[1]
		var suffix := mode if intended_kind == "lifted" else mode + "-ground"
		game.ball.release(Vector2.RIGHT, 0.0)
		keeper.global_position = save_position
		for athlete: Footballer in saved_positions:
			athlete.global_position = game.match_pitch.get_center() + Vector2(
				(1.0 if athlete.team_id == 0 else -1.0) * (40.0 + 24.0 * float(athlete.squad_index)),
				(float(athlete.squad_index) - 5.0) * 55.0)
		if intended_kind == "ground":
			outlet.global_position = save_position + Vector2(direction * 250.0, 100.0)
		var initial_plan: Dictionary = game._keeper_distribution_plan(keeper, 0.0)
		if intended_kind == "ground":
			assert(initial_plan.get("kind") == "short" and initial_plan.get("target") == outlet)
		else:
			assert(initial_plan.get("kind") == "hold")
		var reach: float = game.KEEPER_SAVE_RANGE * keeper.keeper_reflex_multiplier()
		game.ball.global_position = save_position + Vector2(0.0, direction * reach * 0.85)
		# debug_focus_presentation uses game.camera_mode, NOT the mode
		# passed to sync_presentation. Calling it here silently switched
		# the tactical fixture back to broadcast before its first capture.
		# Settle the requested camera directly; no mixed-mode samples.
		presenter.sync_presentation(8.0, mode)
		presenter.sync_presentation(0.0, mode)
		var ordinary := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		var body_scale: float = sprite.scale.y
		var ground_y: float = sprite.position.y - (ChessFootballSpriteBank.frame_bottom(ordinary) - 72.0) * sprite.pixel_size * body_scale
		game.ball.velocity = Vector2(-650.0 if team_id == 0 else 650.0, 0.0)
		game.ball.flight_height = 0.0
		assert(game.debug_try_keeper_save(keeper))
		assert(keeper.keeper_dive_landing == "roll" and game.ball.carrier == keeper)
		assert(game.ball.keeper_distribution_for(keeper) == "" and game.ball.keeper_distribution_actor_id == 0)
		var save_total: float = keeper.keeper_save_total
		var hold_total: float = keeper.keeper_hold_seconds
		assert(absf(save_total - 0.66) < 0.001 and absf(hold_total - save_total - 0.14) < 0.001)
		var physical_ball: Vector2 = game.ball.global_position
		var physical_height: float = game.ball.flight_height
		var montage := Image.create(TILE.x * 4, TILE.y * 4, false, Image.FORMAT_RGBA8)
		var seen: Array[String] = []
		var crop_hashes := {}
		var transition_sheet := Image.create(TILE.x * 5, TILE.y * 2, false, Image.FORMAT_RGBA8)
		var transition_points: Array[Vector2] = []
		var baseline_points: Array[Vector2] = []
		var transition_ticks: Array[int] = []
		for tick in range(52):
			if tick > 0:
				keeper._process(1.0 / 60.0)
			presenter.sync_presentation(0.0 if tick == 0 else 1.0 / 60.0, mode)
			if tick == 0 and mode == "tactical":
				assert(absf(camera.fov - 43.0) < 0.01, "Expected settled XI tactical lens")
				print("FOOTBALL_KEEPER_TACTICAL_NATIVE_LENS team=", team_id, " fov=", camera.fov,
					" anchor=", camera.unproject_position(proxy.global_position + Vector3(0, 0.8, 0)))
			var pose := CandidateClock.select_pose(keeper.keeper_save_seconds, save_total,
				keeper.keeper_hold_seconds, hold_total, keeper.keeper_dive_landing,
				game.ball.carrier == keeper)
			assert(not pose.is_empty())
			var kind := String(pose["bank"])
			var index := int(pose["frame"])
			var source: Dictionary = candidate if kind == "recovery" else candidate[kind]
			var texture: Texture2D = source["textures"][index]
			var mirrored := keeper.keeper_save_direction < 0.0
			quad.position = Vector3(0.0, ground_y + (130.0 - 72.0) * sprite.pixel_size * body_scale, quad.position.z)
			quad.rotation.z = 0.0
			quad.scale = Vector3(body_scale, body_scale, 1.0)
			panel.size = Vector2(CELL) * sprite.pixel_size
			material.albedo_texture = texture
			material.uv1_scale = Vector3(-1.0, 1.0, 1.0) if mirrored else Vector3.ONE
			material.uv1_offset = Vector3(1.0, 0.0, 0.0) if mirrored else Vector3.ZERO
			material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if mode == "tactical" else BaseMaterial3D.BILLBOARD_FIXED_Y
			material.no_depth_test = false
			rig.hide()
			presenter.ball_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			presenter.ball_shadow.hide()
			# No annotated grip exists for roll cells 0..2. Keep the
			# normal presenter's ball position instead of inventing one.
			if kind != "roll" or index >= 3:
				var grip := ChessFootballKeeperDiveR2.projected_grip(camera, quad, source["meta"],
					index, mirrored, mode == "tactical", presenter.XI_BALL_VISUAL_RADIUS, 0.01)
				assert(not grip.is_empty())
				presenter.ball_node.global_position = grip["ball"]
				assert(camera.unproject_position(presenter.ball_node.global_position).distance_to(camera.unproject_position(grip["plane"])) < 0.5)
			presenter.ball_node.show()
			assert(game.ball.carrier == keeper and game.ball.global_position == physical_ball)
			assert(game.ball.flight_height == physical_height and keeper.global_position == save_position)
			assert(body_shadow.visible and not rig.visible and quad.is_visible_in_tree() and not sprite.is_visible_in_tree())
			var label := "%s:%d" % [kind, index]
			if seen.is_empty() or seen.back() != label:
				var slot := seen.size()
				seen.append(label)
				await process_frame
				await RenderingServer.frame_post_draw
				assert(material.albedo_texture == texture and game.ball.carrier == keeper)
				var crop := _clock_render_crop(viewport, camera, proxy)
				var hash := crop.get_data().hex_encode().sha256_text()
				assert(not crop_hashes.has(hash), "Repeated clock-rendered pose")
				crop_hashes[hash] = true
				montage.blit_rect(crop, Rect2i(Vector2i.ZERO, TILE), Vector2i((slot % 4) * TILE.x, int(slot / 4.0) * TILE.y))
				captures += 1
				# Compare the same native recovery slots, not a second or
				# prolonged hold. The alternative is a review-only pose
				# substitution while the authoritative carrier remains.
				if kind == "recovery":
					var col := index - 1
					var original_ball: Vector3 = presenter.ball_node.global_position
					baseline_points.append(camera.unproject_position(original_ball))
					transition_ticks.append(tick)
					transition_sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(col * TILE.x, 0))
					if index == 2:
						# Stay low after roll recovery instead of rising to
						# recovery:2 only to immediately bend again. Reuse
						# the existing deep-crouch texture and its grip.
						material.albedo_texture = candidate["textures"][0]
						var crouched := ChessFootballKeeperDiveR2.projected_grip(camera, quad, candidate["meta"], 0, mirrored,
							mode == "tactical", presenter.XI_BALL_VISUAL_RADIUS, 0.01)
						assert(not crouched.is_empty())
						presenter.ball_node.global_position = crouched["ball"]
					elif index >= 3:
						var transition: Dictionary = candidate["transition"]
						material.albedo_texture = transition["textures"][index - 3]
						if index == 3:
							var lowered := ChessFootballKeeperDiveR2.projected_grip(camera, quad, transition["meta"], 0, mirrored,
								mode == "tactical", presenter.XI_BALL_VISUAL_RADIUS, 0.01)
							assert(not lowered.is_empty())
							presenter.ball_node.global_position = lowered["ball"]
						else:
							# Depicted ball has been set down but still belongs
							# to the keeper. No second ball or change of origin.
							presenter.ball_node.global_position = presenter.world_to_stage(physical_ball,
								presenter.XI_BALL_VISUAL_RADIUS + presenter.BALL_VISUAL_GROUND_CLEARANCE)
					transition_points.append(camera.unproject_position(presenter.ball_node.global_position))
					await process_frame
					await RenderingServer.frame_post_draw
					assert(game.ball.carrier == keeper and game.ball.global_position == physical_ball and game.ball.flight_height == physical_height)
					var alternative := _clock_render_crop(viewport, camera, proxy)
					transition_sheet.blit_rect(alternative, Rect2i(Vector2i.ZERO, TILE), Vector2i(col * TILE.x, TILE.y))
					material.albedo_texture = texture
					presenter.ball_node.global_position = original_ball
		assert(seen == expected and not keeper.keeper_hold_active())
		# Measure the last held pose at the actual release boundary, not
		# the earlier first occurrence of recovery:4 in the montage.
		var held_world: Vector3 = presenter.ball_node.global_position
		var held_screen := camera.unproject_position(held_world)
		var held_physical: Vector2 = game.ball.global_position
		var held_height: float = game.ball.flight_height
		await process_frame
		await RenderingServer.frame_post_draw
		var held_crop := _clock_render_crop(viewport, camera, proxy)
		assert(game.ball.carrier == keeper and game.ball.global_position == held_physical)
		# Use the actual AI distribution decision, with its normal deadline
		# reached. No fabricated physical release or candidate wind-up.
		presenter.ball_node.cast_shadow = original_cast
		var distribution_age: float = game.KEEPER_DISTRIBUTION_WAIT_SECONDS + 0.01 if intended_kind == "lifted" else 0.0
		var release_plan: Dictionary = game._keeper_distribution_plan(keeper, distribution_age)
		assert(release_plan.get("kind") == ("short" if intended_kind == "ground" else "clear"))
		if intended_kind == "ground":
			assert(release_plan.get("target") == outlet)
		game.keeper_distribution_started_at[key] = game.match_seconds - distribution_age
		game._update_keeper_ai(keeper, 0.0)
		assert(game.ball.carrier == null and game.ball.velocity.length() > 0.0)
		assert(game.ball.global_position == held_physical and game.ball.flight_height == held_height)
		var release_velocity: Vector2 = game.ball.velocity
		var release_lift: float = game.ball.vertical_velocity
		var release_kind := "lifted" if release_lift > 0.0 else "ground"
		assert(release_kind == intended_kind)
		assert(game.ball.keeper_distribution_for(keeper) == intended_kind)
		assert(game.ball.keeper_distribution_for(outlet) == "")
		assert(game.ball.keeper_distribution_actor_id == key)
		if release_kind == "ground":
			assert(release_velocity.normalized().dot((outlet.global_position - save_position).normalized()) > 0.999)
			assert(absf(release_velocity.length() - game.KEEPER_SHORT_PASS_POWER * keeper.pass_power_multiplier()) < 0.01)
		else:
			assert(absf(release_lift - game.KEEPER_CLEAR_LIFT) < 0.01)
		assert(CandidateClock.select_pose(keeper.keeper_save_seconds, save_total,
			keeper.keeper_hold_seconds, hold_total, keeper.keeper_dive_landing, false).is_empty())
		presenter.sync_presentation(0.0, mode)
		assert(presenter.ball_shadow.visible and presenter.ball_node.cast_shadow == original_cast)
		assert(material.albedo_texture == sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame))
		await process_frame
		await RenderingServer.frame_post_draw
		var release_crop := _clock_render_crop(viewport, camera, proxy)
		var free_world: Vector3 = presenter.ball_node.global_position
		var free_screen := camera.unproject_position(free_world)
		# Project both world positions through the SAME post-release camera
		# to isolate the seam from any camera transform or FOV change.
		var held_same_camera := camera.unproject_position(held_world)
		assert(held_world.is_finite() and free_world.is_finite() and held_same_camera.is_finite() and free_screen.is_finite())
		var row := {"team": TEAMS[team_id], "camera": mode, "kind": release_kind,
			"held_world": [held_world.x, held_world.y, held_world.z],
			"free_world": [free_world.x, free_world.y, free_world.z],
			"physical_origin": [held_physical.x, held_physical.y],
			"launch_velocity": [release_velocity.x, release_velocity.y], "launch_lift": release_lift,
			"world_jump": held_world.distance_to(free_world),
			"screen_jump_px": held_same_camera.distance_to(free_screen),
			"camera_contribution_px": held_screen.distance_to(held_same_camera),
			"ball_radius_world": presenter.XI_BALL_VISUAL_RADIUS,
			"physical_origin_unchanged": true}
		release_rows.append(row)
		var pair := Image.create(TILE.x * 2, TILE.y, false, Image.FORMAT_RGBA8)
		pair.blit_rect(held_crop, Rect2i(Vector2i.ZERO, TILE), Vector2i.ZERO)
		pair.blit_rect(release_crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(TILE.x, 0))
		assert(pair.save_png(output_dir.path_join("keeper-distribution-seam-%s-%s.png" % [TEAMS[team_id], suffix])) == OK)
		print("FOOTBALL_KEEPER_DISTRIBUTION_SEAM ", JSON.stringify(row))
		assert(transition_points.size() == 4 and baseline_points.size() == 4 and transition_ticks.size() == 4)
		var base_max := 0.0
		var candidate_max := 0.0
		baseline_points.append(free_screen)
		transition_points.append(free_screen)
		var base_steps: Array[float] = []
		var candidate_steps: Array[float] = []
		for i in range(1, 5):
			base_steps.append(baseline_points[i - 1].distance_to(baseline_points[i]))
			candidate_steps.append(transition_points[i - 1].distance_to(transition_points[i]))
			base_max = maxf(base_max, base_steps.back())
			candidate_max = maxf(candidate_max, candidate_steps.back())
		transition_sheet.blit_rect(release_crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(4 * TILE.x, 0))
		# Use the first candidate post-contact pose at the same release
		# boundary, with the native free ball untouched.
		var release_texture: Texture2D = material.albedo_texture
		var release_position := quad.position
		var release_rotation := quad.rotation
		var release_scale := quad.scale
		var release_size := panel.size
		var release_uv_scale := material.uv1_scale
		var release_uv_offset := material.uv1_offset
		var release_billboard := material.billboard_mode
		quad.position = Vector3(0.0, ground_y + (130.0 - 72.0) * sprite.pixel_size * body_scale, quad.position.z)
		quad.rotation.z = 0.0
		quad.scale = Vector3(body_scale, body_scale, 1.0)
		panel.size = Vector2(CELL) * sprite.pixel_size
		material.albedo_texture = candidate["foot"][0]
		material.uv1_scale = Vector3(-1.0, 1.0, 1.0) if release_velocity.x < 0.0 else Vector3.ONE
		material.uv1_offset = Vector3(1.0, 0.0, 0.0) if release_velocity.x < 0.0 else Vector3.ZERO
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if mode == "tactical" else BaseMaterial3D.BILLBOARD_FIXED_Y
		await process_frame
		await RenderingServer.frame_post_draw
		assert(game.ball.carrier == null and game.ball.global_position == held_physical and presenter.ball_node.global_position.is_equal_approx(free_world))
		transition_sheet.blit_rect(_clock_render_crop(viewport, camera, proxy), Rect2i(Vector2i.ZERO, TILE), Vector2i(4 * TILE.x, TILE.y))
		quad.position = release_position
		quad.rotation = release_rotation
		quad.scale = release_scale
		panel.size = release_size
		material.albedo_texture = release_texture
		material.uv1_scale = release_uv_scale
		material.uv1_offset = release_uv_offset
		material.billboard_mode = release_billboard
		assert(transition_sheet.save_png(output_dir.path_join("keeper-foot-transition-%s-%s.png" % [TEAMS[team_id], suffix])) == OK)
		print("FOOTBALL_KEEPER_FOOT_TRANSITION ", JSON.stringify({"team": TEAMS[team_id], "camera": mode,
			"kind": release_kind, "budget_ms": (hold_total - save_total) * 1000.0, "sample_ticks": transition_ticks,
			"baseline_steps_px": base_steps, "candidate_steps_px": candidate_steps,
			"baseline_max_px": base_max, "candidate_max_px": candidate_max,
			"candidate_deposit_step_px": candidate_steps[2], "candidate_release_step_px": candidate_steps[3],
			"candidate_sequence": ["recovery:1", "recovery:0", "transition:0", "transition:1"],
			"review_only": true, "held_ground_target_is_visual_only": true}))
		montage.blit_rect(release_crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(TILE.x * 3, TILE.y * 3))
		captures += 1
		assert(montage.save_png(output_dir.path_join("keeper-native-clock-%s-%s.png" % [TEAMS[team_id], suffix])) == OK)
		print("FOOTBALL_KEEPER_NATIVE_CLOCK_RENDER ", TEAMS[team_id], " ", mode, " poses=15 release=1")
		await _review_foot_followthrough(game, presenter, keeper, candidate["foot"], mode, suffix, held_crop, release_crop, body_scale, ground_y, output_dir)
	# Explicitly exercise clearing the tag on action expiry, possession
	# and unmarked releases. A loose-ball deflection cannot become a
	# keeper distribution even with a nonzero lift.
	var release_serial := keeper.action_visual_serial
	keeper.advance_action_clock(keeper.action_lock_seconds + 0.01)
	assert(game.ball.keeper_distribution_for(keeper) == "")
	keeper.play_action("pass", 0.72)
	assert(keeper.action_visual_serial > release_serial)
	assert(game.ball.keeper_distribution_for(keeper) == "", "A new action must not revive expired provenance")
	game.ball.attach_to(keeper)
	assert(game.ball.keeper_distribution_kind == "" and game.ball.keeper_distribution_actor_id == 0)
	keeper.play_action("pass", 0.72)
	game.ball.release(Vector2.RIGHT, 100.0, 20.0)
	assert(game.ball.keeper_distribution_for(keeper) == "" and game.ball.keeper_distribution_actor_id == 0)
	game.ball.release(Vector2.RIGHT, 100.0, 20.0, false, 0.0, true)
	assert(game.ball.keeper_distribution_actor_id == 0)
	game.ball.attach_to(outlet)
	outlet.play_action("pass", 0.72)
	game.ball.release(Vector2.RIGHT, 100.0, 0.0, false, 0.0, true)
	assert(game.ball.keeper_distribution_actor_id == 0)
	if team_id == 0:
		_review_human_distribution(game, keeper, outlet)
	_review_preparation_window(game, keeper, outlet)
	assert(release_rows.size() == 4)
	for athlete: Footballer in saved_positions:
		athlete.global_position = saved_positions[athlete]
	var report := FileAccess.open(output_dir.path_join("keeper-distribution-seam-%s.json" % TEAMS[team_id]), FileAccess.WRITE)
	assert(report != null)
	report.store_string(JSON.stringify({"review_only": true, "same_camera_projection": true, "rows": release_rows}, "\t"))
	report.close()
	keeper.scouting_keeping = original_skill
	return captures




# Review candidate art only after the actual committed release. The ball
# remains the native free ball; advance its own integrator without inventing
# collision/restart simulation in this isolated fixture.
func _review_foot_followthrough(
	game: Node, presenter: ChessFootball3DPresenter, keeper: Footballer,
	textures: Array[Texture2D], mode: String, suffix: String,
	held_crop: Image, legacy_crop: Image, body_scale: float, ground_y: float,
	output_dir: String
) -> void:
	var kind: String = game.ball.keeper_distribution_for(keeper)
	assert(kind in ["ground", "lifted"] and game.ball.carrier == null)
	var key := int(keeper.get_instance_id())
	var sprite: AnimatedSprite3D = presenter.player_sprites[key]
	var quad: MeshInstance3D = presenter.xi_raster_meshes[key]
	var panel := quad.mesh as QuadMesh
	var material := quad.material_override as StandardMaterial3D
	var proxy: Node3D = presenter.player_nodes[key]
	var viewport := game.get_viewport() as Viewport
	var camera := viewport.get_camera_3d()
	var mirrored: bool = game.ball.velocity.x < 0.0
	var expected := PackedInt32Array([0, 2, 3]) if kind == "ground" else PackedInt32Array([0, 1, 2, 3])
	var samples := PackedInt32Array([0, 6, 14]) if kind == "ground" else PackedInt32Array([0, 6, 12, 20])
	var sheet := Image.create(TILE.x * (expected.size() + 2), TILE.y, false, Image.FORMAT_RGBA8)
	sheet.blit_rect(held_crop, Rect2i(Vector2i.ZERO, TILE), Vector2i.ZERO)
	sheet.blit_rect(legacy_crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(TILE.x, 0))
	var slot := 0
	var serial := keeper.action_visual_serial
	for tick in range(samples[samples.size() - 1] + 1):
		if tick > 0:
			keeper.advance_action_clock(1.0 / 60.0)
			game.ball.tick_ball(1.0 / 60.0)
		presenter.sync_presentation(0.0 if tick == 0 else 1.0 / 60.0, mode)
		assert(game.ball.keeper_distribution_for(keeper) == kind and keeper.action_visual_serial == serial)
		var selected := presenter.keeper_distribution_art_pose(keeper)
		assert(selected.get("bank") == "foot" and selected.get("ball_mode") == "native" and selected.get("kind") == kind)
		if tick != samples[slot]:
			continue
		assert(selected.get("frame") == expected[slot], "Production selector must follow the reviewed timeline")
		var physical: Vector2 = game.ball.global_position
		var rendered: Vector3 = presenter.ball_node.global_position
		var shadow: Transform3D = presenter.ball_shadow.global_transform
		var cast := presenter.ball_node.cast_shadow
		quad.position = Vector3(0.0, ground_y + (130.0 - 72.0) * sprite.pixel_size * body_scale, quad.position.z)
		quad.rotation.z = 0.0
		quad.scale = Vector3(body_scale, body_scale, 1.0)
		panel.size = Vector2(CELL) * sprite.pixel_size
		material.albedo_texture = textures[int(selected["frame"])]
		material.uv1_scale = Vector3(-1.0, 1.0, 1.0) if mirrored else Vector3.ONE
		material.uv1_offset = Vector3(1.0, 0.0, 0.0) if mirrored else Vector3.ZERO
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if mode == "tactical" else BaseMaterial3D.BILLBOARD_FIXED_Y
		material.no_depth_test = false
		await process_frame
		await RenderingServer.frame_post_draw
		assert(game.ball.carrier == null and game.ball.global_position == physical)
		assert(presenter.ball_node.global_position.is_equal_approx(rendered))
		assert(presenter.ball_shadow.visible and presenter.ball_shadow.global_transform.is_equal_approx(shadow))
		assert(presenter.ball_node.cast_shadow == cast and material.albedo_texture == textures[expected[slot]])
		var crop := _clock_render_crop(viewport, camera, proxy)
		sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, TILE), Vector2i((slot + 2) * TILE.x, 0))
		slot += 1
		if slot == expected.size():
			break
	assert(slot == expected.size())
	assert(sheet.save_png(output_dir.path_join("keeper-foot-followthrough-%s-%s.png" % [TEAMS[keeper.team_id], suffix])) == OK)
	presenter.sync_presentation(0.0, mode)
	assert(material.albedo_texture == sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame))
	print("FOOTBALL_KEEPER_FOOT_FOLLOWTHROUGH ", TEAMS[keeper.team_id], " ", mode, " ", kind, " frames=", expected, " native_ball=true review_only=true")



func _review_distribution_selector_boundaries() -> void:
	var selector = preload("res://scripts/football_keeper_distribution_art.gd")
	var phases := ["hold", "deadline"]
	for phase in phases:
		for slot in range(4):
			var remaining := 0.14 * (1.0 - (float(slot) + 0.5) / 4.0)
			var pose: Dictionary = selector.preparation_pose({"kind": "lifted", "phase": phase, "remaining_seconds": remaining}, 0.14, "roll")
			assert(pose.get("bank") == ("recovery" if slot < 2 else "transition"))
			var expected_frame := (1 if phase == "hold" else 4) if slot == 0 else (0 if slot == 1 else slot - 2)
			assert(pose.get("frame") == expected_frame)
			assert(pose.get("ball_mode") == ("ground" if slot == 3 else "grip"))
	assert(selector.preparation_pose({}, 0.14, "roll").is_empty())
	assert(selector.preparation_pose({"kind": "ground", "phase": "hold", "remaining_seconds": 0.0}, 0.14, "roll").is_empty())
	assert(selector.preparation_pose({"kind": "ground", "phase": "hold", "remaining_seconds": 0.15}, 0.14, "roll").is_empty())
	assert(selector.followthrough_pose("ground", 0.0, 0.72).is_empty())
	assert(selector.followthrough_pose("", 0.72, 0.72).is_empty())
	assert(selector.followthrough_pose("ground", 0.72 - 0.099, 0.72).get("frame") == 0)
	assert(selector.followthrough_pose("ground", 0.72 - 0.10, 0.72).get("frame") == 2)
	assert(selector.followthrough_pose("lifted", 0.72 - 0.10, 0.72).get("frame") == 1)
	assert(selector.followthrough_pose("lifted", 0.72 - 0.20, 0.72).get("frame") == 2)
	print("FOOTBALL_KEEPER_ART_SELECTOR_OK")

# Exercise the read-only preparation query against real AI plans and the
# existing deadline. No candidate pose is installed in this test.
func _review_preparation_window(game: Node, keeper: Footballer, outlet: Footballer) -> void:
	var previous: Footballer = game.controlled
	var saved_time: float = game.match_seconds
	var saved_outlet: Vector2 = outlet.global_position
	var key := int(keeper.get_instance_id())
	var presenter: ChessFootball3DPresenter = game.presentation_3d
	if game.controlled == keeper:
		game._select_player(game.teams[0][1])
	game.ball.attach_to(keeper)
	assert(game.controlled != keeper and not keeper.keeper_save_active())
	keeper.begin_keeper_hold(0.30)
	assert(game.xi_keeper_distribution_preparation(keeper).is_empty())
	assert(presenter.keeper_distribution_art_pose(keeper).is_empty())
	keeper.begin_keeper_hold(0.10)
	var physical: Vector2 = game.ball.global_position
	var action_serial := keeper.action_visual_serial
	var plan: Dictionary = game.xi_keeper_distribution_preparation(keeper)
	assert(plan.get("kind") == "ground" and plan.get("phase") == "hold")
	assert(absf(float(plan["remaining_seconds"]) - 0.10) < 0.0001)
	assert(game.xi_keeper_distribution_preparation(keeper) == plan)
	var selected := presenter.keeper_distribution_art_pose(keeper)
	assert(selected.get("phase") == "hold" and selected.get("kind") == "ground" and selected.get("bank") == "recovery")
	assert(game.ball.carrier == keeper and game.ball.global_position == physical)
	assert(keeper.action_visual_serial == action_serial and absf(keeper.keeper_hold_seconds - 0.10) < 0.0001)
	game._update_keeper_ai(keeper, 0.0)
	assert(game.ball.carrier == keeper)
	# If the outlet disappears, the advisory preparation disappears too.
	outlet.global_position = game.match_pitch.get_center()
	assert(game.xi_keeper_distribution_preparation(keeper).is_empty())
	assert(presenter.keeper_distribution_art_pose(keeper).is_empty())
	keeper.begin_keeper_hold(0.0)
	game.keeper_distribution_started_at.erase(key)
	game._update_keeper_ai(keeper, 0.0)
	assert(game.ball.carrier == keeper and game.keeper_distribution_started_at.has(key))
	assert(game.xi_keeper_distribution_preparation(keeper).is_empty())
	game.match_seconds = saved_time + game.KEEPER_DISTRIBUTION_WAIT_SECONDS - 0.10
	plan = game.xi_keeper_distribution_preparation(keeper)
	assert(plan.get("kind") == "lifted" and plan.get("phase") == "deadline")
	selected = presenter.keeper_distribution_art_pose(keeper)
	assert(selected.get("bank") == "recovery" and selected.get("frame") == 0 and selected.get("phase") == "deadline")
	assert(absf(float(plan["remaining_seconds"]) - 0.10) < 0.0001)
	game._update_keeper_ai(keeper, 0.0)
	assert(game.ball.carrier == keeper)
	# Set-piece and human control cannot inherit the advisory.
	game.set_piece_active = true
	assert(game.xi_keeper_distribution_preparation(keeper).is_empty())
	assert(presenter.keeper_distribution_art_pose(keeper).is_empty())
	game.set_piece_active = false
	# A new outlet makes the original AI release now, not after a new timer.
	outlet.global_position = saved_outlet
	assert(game.xi_keeper_distribution_preparation(keeper).is_empty())
	game._update_keeper_ai(keeper, 0.0)
	assert(game.ball.carrier == null and game.ball.keeper_distribution_for(keeper) == "ground")
	assert(game.xi_keeper_distribution_preparation(keeper).is_empty())
	assert(presenter.keeper_distribution_art_pose(keeper).get("frame") == 0)
	assert(presenter.keeper_distribution_art_pose(keeper).get("ball_mode") == "native")
	# Test genuine deadline expiry through the existing AI decision.
	outlet.global_position = game.match_pitch.get_center()
	game.ball.attach_to(keeper)
	game.keeper_distribution_started_at.erase(key)
	game._update_keeper_ai(keeper, 0.0)
	game.match_seconds += game.KEEPER_DISTRIBUTION_WAIT_SECONDS + 0.01
	assert(game.xi_keeper_distribution_preparation(keeper).is_empty())
	game._update_keeper_ai(keeper, 0.0)
	assert(game.ball.carrier == null and game.ball.keeper_distribution_for(keeper) == "lifted")
	game.ball.attach_to(keeper)
	keeper.begin_keeper_hold(0.10)
	outlet.global_position = saved_outlet
	game._select_player(keeper)
	assert(game.xi_keeper_distribution_preparation(keeper).is_empty())
	assert(presenter.keeper_distribution_art_pose(keeper).is_empty())
	keeper.begin_keeper_hold(0.0)
	game.ball.release(Vector2.RIGHT, 0.0)
	game.keeper_distribution_started_at.erase(key)
	game.match_seconds = saved_time
	if previous != null:
		game._select_player(previous)
	print("FOOTBALL_KEEPER_PREPARATION_WINDOW_OK team=", keeper.team_id, " hold=true deadline=true immediate=true human_excluded=true")

# Same real human command handlers as input, without asynchronous key events.
func _review_human_distribution(game: Node, keeper: Footballer, outlet: Footballer) -> void:
	var previous: Footballer = game.controlled
	var original_style: String = game.xi_shot_style
	game.ball.attach_to(keeper)
	game._select_player(keeper)
	assert(game.controlled == keeper and not keeper.keeper_dive_recovery_active())
	var origin: Vector2 = game.ball.global_position
	assert(game._begin_pass_charge(outlet))
	assert(game.debug_release_charged_pass())
	assert(game.ball.carrier == null and game.ball.global_position == origin)
	assert(game.ball.velocity.length() > 0.0 and game.ball.vertical_velocity == 0.0)
	assert(game.ball.keeper_distribution_for(keeper) == "ground")
	# Interrupt an active release with a new action without touching the
	# ball; stale provenance must disappear even before clock expiry.
	keeper.play_action("pass", 0.72)
	assert(game.ball.keeper_distribution_for(keeper) == "")
	game.ball.attach_to(keeper)
	game._select_player(keeper)
	origin = game.ball.global_position
	game.xi_shot_style = "chip"
	game.debug_force_shot_charge(0.7)
	game.debug_release_charged_shot()
	assert(game.ball.carrier == null and game.ball.global_position == origin)
	assert(game.ball.velocity.length() > 0.0 and game.ball.vertical_velocity > 0.0)
	assert(game.ball.keeper_distribution_for(keeper) == "lifted")
	assert(game.ball.last_release_was_shot and game.ball.last_counted_shot_team == 0)
	game.xi_shot_style = original_style
	game.ball.attach_to(outlet)
	assert(game.ball.keeper_distribution_for(keeper) == "")
	game.ball.release(Vector2.RIGHT, 0.0)
	if previous != null:
		game._select_player(previous)
	print("FOOTBALL_KEEPER_HUMAN_DISTRIBUTION_OK ground=1 lifted=1 stale_action_rejected=true")

func _clock_render_crop(viewport: Viewport, camera: Camera3D, proxy: Node3D) -> Image:
	var image := viewport.get_texture().get_image()
	var world_anchor := proxy.global_position + Vector3(0, 0.8, 0)
	assert(not camera.is_position_behind(world_anchor))
	var anchor := camera.unproject_position(world_anchor)
	var screen := Rect2i(Vector2i.ZERO, image.get_size())
	# The tactical camera frames the whole pitch; a keeper near either
	# goal can be visible even when the 160px diagnostic tile exceeds
	# the viewport. Keep the tile centered, padding only unseen margins.
	# Require a visible central 48px region rather than hiding a clipped
	# actor or moving the actual camera to satisfy the screenshot helper.
	assert(screen.encloses(Rect2i(Vector2i(anchor) - Vector2i(24, 24), Vector2i(48, 48))),
		"Keeper too close to viewport edge for native review: %s screen=%s" % [anchor, screen])
	var requested := Rect2i(Vector2i(anchor) - TILE / 2, TILE)
	var visible := requested.intersection(screen)
	assert(visible.has_area())
	var crop := Image.create(TILE.x, TILE.y, false, Image.FORMAT_RGBA8)
	crop.fill(Color(0.08, 0.08, 0.08, 1.0))
	var region := image.get_region(visible)
	region.convert(Image.FORMAT_RGBA8)
	crop.blit_rect(region, Rect2i(Vector2i.ZERO, visible.size), visible.position - requested.position)
	if visible != requested:
		print("FOOTBALL_KEEPER_CLOCK_CROP_PAD anchor=", anchor, " visible=", visible)
	return crop
