extends SceneTree

# Offline candidate review: capture every verified row on the real XI keeper,
# then select frames during a legal save through the actual presenter. The
# independent ball stays hidden in candidate pose montages; no ball rule changes.
const TILE := Vector2i(160, 160)
const CandidateClock = preload("res://tests/keeper_recovery_candidate_live_clock.gd")

func _assert_complete_review_bank() -> void:
	var config := ChessFootballKeeperDiveR2.metadata()
	var bank := ChessFootballKeeperDiveR2.review_bank(config)
	assert(bank.size() == 8)
	for team_id in range(2):
		for action in ChessFootballKeeperDiveR2.ACTIONS:
			assert(not ChessFootballKeeperDiveR2.review_entry(team_id, action).is_empty())
	var incomplete := config.duplicate(true)
	incomplete["entries"].pop_back()
	assert(ChessFootballKeeperDiveR2.review_bank(incomplete).is_empty())
	var duplicate := config.duplicate(true)
	duplicate["entries"][7] = duplicate["entries"][0].duplicate(true)
	assert(ChessFootballKeeperDiveR2.review_bank(duplicate).is_empty())
	var wrong_file := config.duplicate(true)
	wrong_file["entries"][7]["file"] = "wrong.webp"
	assert(ChessFootballKeeperDiveR2.review_bank(wrong_file).is_empty())
	var bad_shape := config.duplicate(true)
	bad_shape["entries"] = {}
	assert(ChessFootballKeeperDiveR2.review_bank(bad_shape).is_empty())
	var bad_digest := config.duplicate(true)
	bad_digest["entries"][7]["sha256"] = "invalid"
	assert(ChessFootballKeeperDiveR2.review_bank(bad_digest).is_empty())


func _initialize() -> void:
	_assert_complete_review_bank()
	CandidateClock.self_test()
	var pack_dir := OS.get_environment("FOOTBALL_KEEPER_DIVE_REVIEW_DIR")
	var output_dir := OS.get_environment("FOOTBALL_KEEPER_DIVE_CAPTURE_DIR")
	assert(not pack_dir.is_empty() and not output_dir.is_empty())
	assert(DirAccess.dir_exists_absolute(output_dir))
	var packed := load("res://main.tscn") as PackedScene
	assert(packed != null)
	var game = packed.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	for _step in range(4):
		await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	assert(game.debug_team_counts() == [11, 11])
	var presenter: ChessFootball3DPresenter = game.presentation_3d
	var score_before: Array = game.score.duplicate()
	var time_before: float = game.match_seconds
	var centre: Vector2 = game.match_pitch.get_center()
	game.kickoff_active = false
	game.goal_restart_active = false
	game.set_piece_active = false
	for team_id in range(2):
		for player in game.teams[team_id]:
			player.global_position = game.match_pitch.position + Vector2(
				90.0 + float(player.squad_index) * 55.0, 90.0 + float(team_id) * 180.0
			)
			player.velocity = Vector2.ZERO
			player.action_lock_seconds = 0.0
			player._sync_locomotion(false)
	game.ball.release(Vector2.RIGHT, 0.0)
	game.ball.global_position = centre
	# Native fixture exercises the exact Web callback/paired admission path.
	assert(ChessFootballKeeperDiveR2.metadata().get("enabled") == true)
	for team_id in range(2):
		for action in ChessFootballKeeperDiveR2.ACTIONS:
			var source := ChessFootballKeeperDiveR2.review_entry(team_id, action)
			var raw := FileAccess.get_file_as_bytes(pack_dir.path_join(String(source["file"])))
			assert(raw.size() == int(source["bytes"]))
			var image := ChessFootballR2AtlasLoader.decode_verified_webp(raw, source, ChessFootballKeeperDiveR2.ROOT)
			assert(image != null)
			presenter._on_keeper_dive_atlas_ready(image, team_id, action, source)
			if team_id == 0:
				presenter._flush_pending_keeper_dive_atlases()
				assert(not presenter._keeper_dive_r2_installed)
	game.ball.attach_to(game.teams[0][0])
	presenter._flush_pending_keeper_dive_atlases()
	assert(not presenter._keeper_dive_r2_installed)
	game.ball.release(Vector2.RIGHT, 0.0)
	game.ball.global_position = centre
	presenter._flush_pending_keeper_dive_atlases()
	assert(presenter._keeper_dive_r2_installed and presenter._keeper_dive_r2_pending.is_empty())
	var captures := 0
	for team_id in range(2):
		var keeper: Footballer = game.teams[team_id][0]
		var old_position: Vector2 = keeper.global_position
		keeper.global_position = centre
		# Each club's candidate review starts from the same real camera
		# target. The previous legal save leaves the ball at the far goal
		# (and may leave control on an outfielder), outside the next crop.
		game.ball.release(Vector2.RIGHT, 0.0)
		game.ball.global_position = centre
		for _focus in range(4):
			game.debug_focus_presentation()
		presenter.sync_presentation(0.0, "broadcast")
		var sprite: AnimatedSprite3D = presenter.player_sprites[keeper.get_instance_id()]
		var proxy: Node3D = presenter.player_nodes[keeper.get_instance_id()]
		# XI renders a QuadMesh; AnimatedSprite3D is only the hidden frame driver.
		var raster := presenter.xi_raster_meshes[keeper.get_instance_id()] as MeshInstance3D
		assert(raster != null and raster.is_visible_in_tree() and not sprite.is_visible_in_tree())
		var panel := raster.mesh as QuadMesh
		var material := raster.material_override as StandardMaterial3D
		assert(panel != null and material != null)
		var shadow := proxy.get_node_or_null("ContactShadow") as MeshInstance3D
		assert(shadow != null and shadow.visible)
		var ordinary_texture := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		var body_scale: float = sprite.scale.y
		var ground_y: float = sprite.position.y - (
			ChessFootballSpriteBank.frame_bottom(ordinary_texture) - 72.0
		) * sprite.pixel_size * body_scale
		var shadow_position: Vector3 = shadow.global_position
		var viewport := game.get_viewport() as Viewport
		var camera := viewport.get_camera_3d()
		assert(camera != null)
		var anchor := camera.unproject_position(proxy.global_position + Vector3(0, 0.8, 0))
		presenter.ball_node.hide()
		presenter.ball_shadow.hide()
		for action in ChessFootballKeeperDiveR2.ACTIONS:
			var meta := ChessFootballKeeperDiveR2.review_entry(team_id, action)
			assert(not meta.is_empty())
			var bytes := FileAccess.get_file_as_bytes(pack_dir.path_join(String(meta["file"])))
			var frames := ChessFootballKeeperDiveR2.frames_from_verified_bytes(bytes, meta)
			assert(frames.size() == 8)
			var animation := ChessFootballKeeperDiveR2.animation_name(action)
			var bank := sprite.sprite_frames
			assert(bank.has_animation(animation))
			var isolated := SpriteFrames.new()
			var incomplete: Array[Texture2D] = frames.duplicate()
			incomplete.pop_back()
			assert(not ChessFootballKeeperDiveR2.install_verified_row(isolated, action, incomplete))
			assert(not isolated.has_animation(animation))
			var wrong_size: Array[Texture2D] = frames.duplicate()
			wrong_size[0] = ordinary_texture
			assert(not ChessFootballKeeperDiveR2.install_verified_row(isolated, action, wrong_size))
			assert(not isolated.has_animation(animation))
			assert(not ChessFootballKeeperDiveR2.install_verified_row(isolated, "unknown", frames))
			assert(not presenter._install_verified_keeper_dive_row(-1, action, frames))
			assert(not presenter._install_verified_keeper_dive_row(team_id, action, frames))
			# Match texture bytes rather than independent decoder object IDs.
			for frame_id in range(8):
				assert(bank.get_frame_texture(animation, frame_id).get_image().get_data() == frames[frame_id].get_image().get_data())
			for club in range(2):
				for athlete: Footballer in game.teams[club]:
					if athlete.role == "keeper":
						continue
					var outfield: AnimatedSprite3D = presenter.player_sprites[athlete.get_instance_id()]
					assert(not outfield.sprite_frames.has_animation(animation))
			assert(bank.get_frame_count(animation) == 8 and not bank.get_animation_loop(animation))
			sprite.play(animation)
			sprite.pause()
			# Preserve standing anatomical scale and authored 130px ground
			# baseline. Do not ground each frame's alpha bottom: the actual
			# airborne poses intentionally sit above the fixed baseline.
			sprite.position.x = 0.0
			sprite.position.y = ground_y + (130.0 - 72.0) * sprite.pixel_size * body_scale
			sprite.rotation.z = 0.0
			sprite.scale = Vector3(body_scale, body_scale, 1.0)
			sprite.flip_h = false
			# Apply the authored candidate to the real visible XI body, keeping
			# the review's fixed ground baseline (no per-frame alpha grounding).
			raster.position = sprite.position
			raster.rotation = sprite.rotation
			raster.scale = sprite.scale
			material.uv1_scale = Vector3.ONE
			material.uv1_offset = Vector3.ZERO
			material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
			var crop_hashes := {}
			var montage := Image.create(TILE.x * 4, TILE.y * 2, false, Image.FORMAT_RGBA8)
			for frame_id in range(8):
				sprite.frame = frame_id
				var candidate: Texture2D = sprite.sprite_frames.get_frame_texture(animation, frame_id)
				assert(candidate.get_image().get_data() == frames[frame_id].get_image().get_data())
				panel.size = Vector2(candidate.get_width(), candidate.get_height()) * sprite.pixel_size
				material.albedo_texture = candidate
				await process_frame
				await RenderingServer.frame_post_draw
				assert(sprite.animation == animation and sprite.frame == frame_id)
				assert(raster.is_visible_in_tree() and material.albedo_texture == candidate,
					"Review must display the verified candidate on the visible XI quad")
				assert(keeper.global_position == centre and shadow.global_position == shadow_position)
				var image := viewport.get_texture().get_image()
				assert(image != null and not image.is_empty())
				var corner := Vector2i(anchor) - TILE / 2
				assert(corner.x >= 0 and corner.y >= 0)
				assert(corner.x + TILE.x <= image.get_width() and corner.y + TILE.y <= image.get_height())
				var crop := image.get_region(Rect2i(corner, TILE))
				crop.convert(Image.FORMAT_RGBA8)
				var digest := crop.get_data().hex_encode().sha256_text()
				assert(not crop_hashes.has(digest), "Repeated rendered keeper pose: %s %d" % [action, frame_id])
				crop_hashes[digest] = true
				montage.blit_rect(crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(
					(frame_id % 4) * TILE.x, int(frame_id / 4.0) * TILE.y
				))
				captures += 1
			assert(crop_hashes.size() == 8)
			montage.resize(montage.get_width() * 3, montage.get_height() * 3, Image.INTERPOLATE_NEAREST)
			var name := String(meta["file"]).trim_suffix(".webp") + "-godot-review.png"
			assert(montage.save_png(output_dir.path_join(name)) == OK)
			print("FOOTBALL_KEEPER_DIVE_CAPTURE ", name)
		# Exercise a real legal save through match authority after all four
		# verified rows are installed. The visible frame follows its save timer.
		keeper.set_process(false)
		keeper.set_physics_process(false)
		game.ball.set_process(false)
		game.ball.set_physics_process(false)
		game.ball.release(Vector2.RIGHT, 0.0)
		var save_direction := 1.0 if team_id == 0 else -1.0
		var save_goal := ChessFootballMath.goal_center(1 - team_id, game.match_pitch)
		var save_position := save_goal + Vector2((1.0 if team_id == 0 else -1.0) * 250.0, 0.0)
		keeper.global_position = save_position
		game.ball.global_position = save_position + Vector2(0.0, save_direction * 50.0)
		for _focus in range(4):
			game.debug_focus_presentation()
		game.ball.velocity = Vector2(-650.0 if team_id == 0 else 650.0, 0.0)
		game.ball.flight_height = 0.0
		assert(game.debug_try_keeper_save(keeper))
		assert(game.ball.carrier == keeper and keeper.keeper_dive_recovery_active())
		var live_action := "land_" + keeper.keeper_dive_landing
		var live_animation := ChessFootballKeeperDiveR2.animation_name(live_action)
		var live_bank := sprite.sprite_frames
		assert(live_bank.has_animation(live_animation))
		var live_montage := Image.create(TILE.x * 4, TILE.y * 2, false, Image.FORMAT_RGBA8)
		var fixed_foot_y := -INF
		for frame_id in range(8):
			keeper.keeper_save_seconds = keeper.keeper_save_total * (1.0 - (float(frame_id) + 0.5) / 8.0)
			presenter.sync_presentation(0.0, "broadcast")
			await process_frame
			await RenderingServer.frame_post_draw
			assert(sprite.animation == live_animation and sprite.frame == frame_id)
			assert(sprite.flip_h == (save_direction < 0.0))
			assert(is_zero_approx(sprite.rotation.z))
			assert(material.albedo_texture == live_bank.get_frame_texture(live_animation, frame_id))
			assert(game.ball.carrier == keeper and keeper.global_position == save_position)
			if frame_id == 0:
				fixed_foot_y = sprite.position.y
			else:
				assert(absf(sprite.position.y - fixed_foot_y) < 0.001)
			var live_image := viewport.get_texture().get_image()
			var live_anchor := camera.unproject_position(proxy.global_position + Vector3(0, 0.8, 0))
			var live_corner := Vector2i(live_anchor) - TILE / 2
			assert(live_corner.x >= 0 and live_corner.y >= 0)
			assert(live_corner.x + TILE.x <= live_image.get_width() and live_corner.y + TILE.y <= live_image.get_height())
			live_montage.blit_rect(live_image, Rect2i(live_corner, TILE), Vector2i(
				(frame_id % 4) * TILE.x, int(frame_id / 4.0) * TILE.y
			))
		# Review the independently rendered ball at the one annotated
		# contact of this real save row, in both actual match cameras.
		# Do not install a guessed trajectory for the seven unknown points.
		var live_meta := ChessFootballKeeperDiveR2.review_entry(team_id, live_action)
		keeper.keeper_save_seconds = keeper.keeper_save_total * (1.0 - 3.5 / 8.0)
		var held_at: Vector2 = game.ball.global_position
		var held_height: float = game.ball.flight_height
		for mode in ["broadcast", "tactical"]:
			presenter.sync_presentation(8.0, mode)
			presenter.sync_presentation(0.0, mode)
			assert(sprite.animation == live_animation and sprite.frame == 3)
			assert(sprite.flip_h == (save_direction < 0.0))
			var grip := ChessFootballKeeperDiveR2.projected_grip(
				camera, raster, live_meta, sprite.frame, sprite.flip_h, mode == "tactical",
				presenter.XI_BALL_VISUAL_RADIUS, presenter.XI_KEEPER_GRIP_CLEARANCE
			)
			assert(not grip.is_empty())
			assert(ChessFootballKeeperDiveR2.projected_grip(
				camera, raster, live_meta, 2, sprite.flip_h, mode == "tactical",
				presenter.XI_BALL_VISUAL_RADIUS, presenter.XI_KEEPER_GRIP_CLEARANCE
			).is_empty())
			var plane: Vector3 = grip["plane"]
			var displayed: Vector3 = grip["ball"]
			var normal: Vector3 = grip["normal"]
			assert(camera.unproject_position(displayed).distance_to(camera.unproject_position(plane)) < 0.5)
			assert(absf((displayed - plane).dot(normal)) >= presenter.XI_BALL_VISUAL_RADIUS)
			# Review only: use the existing sphere and depth-test the body.
			# Live selection/ball follow remain unchanged until every pose
			# has a verified attachment and the complete trajectory is reviewed.
			var old_ball_at: Vector3 = presenter.ball_node.global_position
			var old_depth: bool = material.no_depth_test
			var old_ball_visible: bool = presenter.ball_node.visible
			presenter.ball_node.global_position = displayed
			presenter.ball_node.show()
			material.no_depth_test = false
			await process_frame
			await RenderingServer.frame_post_draw
			var contact_image := viewport.get_texture().get_image()
			var contact_anchor := camera.unproject_position(proxy.global_position + Vector3(0, 0.8, 0))
			var contact_corner := Vector2i(contact_anchor) - TILE / 2
			assert(contact_corner.x >= 0 and contact_corner.y >= 0)
			assert(contact_corner.x + TILE.x <= contact_image.get_width() and contact_corner.y + TILE.y <= contact_image.get_height())
			var contact_crop := contact_image.get_region(Rect2i(contact_corner, TILE))
			contact_crop.resize(TILE.x * 4, TILE.y * 4, Image.INTERPOLATE_NEAREST)
			assert(contact_crop.save_png(output_dir.path_join("keeper-grip-%d-%s.png" % [team_id, mode])) == OK)
			assert(game.ball.carrier == keeper and game.ball.global_position == held_at)
			assert(game.ball.flight_height == held_height and keeper.global_position == save_position)
			presenter.ball_node.global_position = old_ball_at
			presenter.ball_node.visible = old_ball_visible
			material.no_depth_test = old_depth
		keeper.keeper_save_seconds = 0.0
		presenter.sync_presentation(0.0, "broadcast")
		assert(not String(sprite.animation).begins_with("keeper_dive_"))
		live_montage.resize(live_montage.get_width() * 3, live_montage.get_height() * 3, Image.INTERPOLATE_NEAREST)
		assert(live_montage.save_png(output_dir.path_join("keeper-live-save-%d.png" % team_id)) == OK)
		print("FOOTBALL_KEEPER_LIVE_SAVE_CAPTURE team=%d landing=%s frames=8" % [team_id, live_action])
		await _review_roll_hold(game, presenter, keeper, sprite, raster, save_position, save_direction, pack_dir, output_dir)
		keeper.global_position = old_position
	assert(captures == 64 and game.score == score_before and game.match_seconds == time_before)
	print("FOOTBALL_KEEPER_DIVE_GRIP_REVIEW_OK clubs=2 cameras=2 captures=4 single_ball=true review_only=true")
	print("FOOTBALL_KEEPER_DIVE_VISUAL_OK sheets=8 poses=64 live_saves=2 fixed_ground=true review_only=true")
	quit(0)


# Experimental anatomical review only. The original source SHA and
# published contact (frame 3) remain untouched. Frames 4–7 below are
# hand-inspected hypotheses, not approved manifest landmarks.
func _review_roll_hold(
	game: Node, presenter: ChessFootball3DPresenter, keeper: Footballer,
	sprite: AnimatedSprite3D, raster: MeshInstance3D, save_position: Vector2,
	direction: float, pack_dir: String, output_dir: String
) -> void:
	var team_id: int = keeper.team_id
	var roll_meta := ChessFootballKeeperDiveR2.review_entry(team_id, "land_roll")
	assert(not roll_meta.is_empty())
	var review_meta: Dictionary = roll_meta.duplicate(true)
	var anchors: Array = review_meta["grip_px"]
	# Both source sheets have the same pose geometry and matching gloves.
	# Frame 5 and 6 have only one clearly visible glove: these are
	# especially uncertain and must be rejected if the ball covers a face.
	anchors[4] = [96.5, 113.5]
	anchors[5] = [78.5, 102.5]
	anchors[6] = [69.5, 104.5]
	anchors[7] = [96.5, 82.5]
	# Reuse the catch preflight's exact admitted bytes from the same
	# runner temp directory. No extra download, workflow, or runtime asset.
	var catch_meta := ChessFootballKeeperCatchR2.active_entry(team_id)
	assert(not catch_meta.is_empty())
	var catch_dir := pack_dir.get_base_dir().path_join("football-keeper-catch-r2")
	var catch_bytes := FileAccess.get_file_as_bytes(catch_dir.path_join(String(catch_meta["file"])))
	var catch_sheet := ChessFootballR2AtlasLoader.decode_verified_webp(
		catch_bytes, catch_meta, ChessFootballKeeperCatchR2.public_root()
	)
	var catch_frames := ChessFootballKeeperCatchR2.frames_from_image(
		catch_sheet, ChessFootballKeeperCatchR2.source_entry(team_id)
	)
	assert(catch_frames.size() == 8)
	presenter._apply_verified_keeper_catch_frames(catch_frames, team_id)
	assert(presenter._keeper_catch_r2_loaded.has(team_id))

	var original_skill: int = keeper.scouting_keeping
	keeper.scouting_keeping = 90
	game.ball.release(Vector2.RIGHT, 0.0)
	keeper.global_position = save_position
	var reach: float = game.KEEPER_SAVE_RANGE * keeper.keeper_reflex_multiplier()
	game.ball.global_position = save_position + Vector2(0.0, direction * reach * 0.85)
	game.ball.velocity = Vector2(-650.0 if team_id == 0 else 650.0, 0.0)
	game.ball.flight_height = 0.0
	assert(game.debug_try_keeper_save(keeper))
	assert(keeper.keeper_dive_landing == "roll" and game.ball.carrier == keeper)
	var saved_at: Vector2 = game.ball.global_position
	var saved_height: float = game.ball.flight_height
	var material := raster.material_override as StandardMaterial3D
	var viewport := game.get_viewport() as Viewport
	var camera := viewport.get_camera_3d()
	var proxy: Node3D = presenter.player_nodes[keeper.get_instance_id()]
	for mode in ["broadcast", "tactical"]:
		presenter.sync_presentation(8.0, mode)
		var montage := Image.create(TILE.x * 3, TILE.y * 2, false, Image.FORMAT_RGBA8)
		for frame_id in range(3, 8):
			keeper.keeper_save_seconds = keeper.keeper_save_total * (1.0 - (float(frame_id) + 0.5) / 8.0)
			presenter.sync_presentation(0.0, mode)
			assert(sprite.animation == &"keeper_dive_land_roll" and sprite.frame == frame_id)
			assert(sprite.flip_h == (direction < 0.0))
			var grip := ChessFootballKeeperDiveR2.projected_grip(
				camera, raster, review_meta, frame_id, sprite.flip_h, mode == "tactical",
				presenter.XI_BALL_VISUAL_RADIUS, presenter.XI_KEEPER_GRIP_CLEARANCE
			)
			assert(not grip.is_empty())
			var plane: Vector3 = grip["plane"]
			var ball_at: Vector3 = grip["ball"]
			assert(camera.unproject_position(ball_at).distance_to(camera.unproject_position(plane)) < 0.5)
			presenter.ball_node.global_position = ball_at
			presenter.ball_node.show()
			material.no_depth_test = false
			# Candidate projection is deliberately NOT fed back into the
			# production catch clock or the physical ball.
			await process_frame
			await RenderingServer.frame_post_draw
			_roll_review_tile(viewport, camera, proxy, montage, frame_id - 3)
			assert(game.ball.carrier == keeper and game.ball.global_position == saved_at)
			assert(game.ball.flight_height == saved_height and keeper.global_position == save_position)
		# Actual existing catch endpoint, not a painted ball or guessed
		# standing pose. The last roll tile and this tile expose the jump.
		keeper.keeper_save_seconds = 0.0
		presenter.sync_presentation(0.24, mode)
		assert(sprite.animation == &"keeper_catch" and sprite.frame == 7)
		await process_frame
		await RenderingServer.frame_post_draw
		_roll_review_tile(viewport, camera, proxy, montage, 5)
		assert(game.ball.carrier == keeper and game.ball.global_position == saved_at)
		montage.resize(montage.get_width() * 3, montage.get_height() * 3, Image.INTERPOLATE_NEAREST)
		assert(montage.save_png(output_dir.path_join("keeper-roll-hold-candidate-%d-%s.png" % [team_id, mode])) == OK)
		# Restart the isolated visual sample in the next lens; no new
		# physical save and no changes to score or possession.
		keeper.keeper_save_seconds = keeper.keeper_save_total
	keeper.keeper_save_seconds = 0.0
	game.ball.release(Vector2.RIGHT, 0.0)
	presenter.sync_presentation(0.0, "broadcast")
	await _review_roll_clock(game, presenter, keeper, sprite, raster, save_position, direction, review_meta, output_dir)
	keeper.scouting_keeping = original_skill
	print("FOOTBALL_KEEPER_ROLL_HOLD_CANDIDATE team=%d cameras=2 samples=12 review_only=true" % team_id)


func _roll_review_tile(
	viewport: Viewport, camera: Camera3D, proxy: Node3D, montage: Image, slot: int
) -> void:
	var frame := viewport.get_texture().get_image()
	var anchor := camera.unproject_position(proxy.global_position + Vector3(0, 0.8, 0))
	var corner := Vector2i(anchor) - TILE / 2
	assert(corner.x >= 0 and corner.y >= 0)
	assert(corner.x + TILE.x <= frame.get_width() and corner.y + TILE.y <= frame.get_height())
	var tile := frame.get_region(Rect2i(corner, TILE))
	tile.convert(Image.FORMAT_RGBA8)
	montage.blit_rect(tile, Rect2i(Vector2i.ZERO, TILE), Vector2i(
		(slot % 3) * TILE.x, int(slot / 3.0) * TILE.y
	))


# Advance the actual actor timer and normal presenter at 60 Hz. No manual
# assignment of the ball transform or save time once the legal save starts.
func _review_roll_clock(
	game: Node, presenter: ChessFootball3DPresenter, keeper: Footballer,
	sprite: AnimatedSprite3D, raster: MeshInstance3D, save_position: Vector2,
	direction: float, review_meta: Dictionary, output_dir: String
) -> void:
	var key := int(keeper.get_instance_id())
	var team_id: int = keeper.team_id
	var viewport := game.get_viewport() as Viewport
	var camera := viewport.get_camera_3d()
	var proxy: Node3D = presenter.player_nodes[key]
	var material := raster.material_override as StandardMaterial3D
	presenter._keeper_roll_review_grips[key] = review_meta
	for mode in ["broadcast", "tactical"]:
		game.ball.release(Vector2.RIGHT, 0.0)
		keeper.global_position = save_position
		var reach: float = game.KEEPER_SAVE_RANGE * keeper.keeper_reflex_multiplier()
		game.ball.global_position = save_position + Vector2(0.0, direction * reach * 0.85)
		presenter.sync_presentation(8.0, mode)
		game.ball.velocity = Vector2(-650.0 if team_id == 0 else 650.0, 0.0)
		game.ball.flight_height = 0.0
		assert(game.debug_try_keeper_save(keeper))
		assert(keeper.keeper_dive_landing == "roll" and game.ball.carrier == keeper)
		var saved_at: Vector2 = game.ball.global_position
		var saved_height: float = game.ball.flight_height
		var montage := Image.create(TILE.x * 3, TILE.y * 2, false, Image.FORMAT_RGBA8)
		# Snapshot the actual legal save's clocks once. The proposed 180 ms
		# recovery from the staged comparison must fit the real hold margin.
		var save_total: float = keeper.keeper_save_total
		var hold_total: float = keeper.keeper_hold_seconds
		assert(absf(hold_total - save_total - 0.14) < 0.001)
		var candidate_seen: Array[String] = []
		var ticks := [0, 18, 23, 29, 39, 51]
		var seen: Array[int] = []
		var previous := Vector3.ZERO
		var max_step := 0.0
		var max_step_tick := -1
		var max_screen_step := 0.0
		var previous_screen := Vector2.ZERO
		for tick in range(52):
			if tick > 0:
				keeper._process(1.0 / 60.0)
			presenter.sync_presentation(0.0 if tick == 0 else 1.0 / 60.0, mode)
			var proposed := CandidateClock.select_pose(
				keeper.keeper_save_seconds, save_total, keeper.keeper_hold_seconds,
				hold_total, keeper.keeper_dive_landing, game.ball.carrier == keeper
			)
			assert(not proposed.is_empty())
			var pose_key := "%s:%d" % [proposed["bank"], proposed["frame"]]
			if candidate_seen.is_empty() or candidate_seen.back() != pose_key:
				candidate_seen.append(pose_key)
			var displayed: Vector3 = presenter.ball_node.global_position
			assert(displayed.is_finite())
			assert(game.ball.carrier == keeper and game.ball.global_position == saved_at)
			assert(game.ball.flight_height == saved_height and keeper.global_position == save_position)
			assert(presenter.ball_node.visible and not presenter.ball_shadow.visible)
			var screen := camera.unproject_position(displayed)
			if tick > 0:
				var step := displayed.distance_to(previous)
				if step > max_step:
					max_step = step
					max_step_tick = tick
				max_screen_step = maxf(max_screen_step, screen.distance_to(previous_screen))
			previous = displayed
			previous_screen = screen
			if keeper.keeper_save_active():
				assert(sprite.animation == &"keeper_dive_land_roll")
				if not seen.has(sprite.frame):
					seen.append(sprite.frame)
				if 1.0 - keeper.keeper_save_ratio() >= 3.5 / 8.0:
					var expected := ChessFootballKeeperDiveR2.projected_roll_grip(
						camera, raster, review_meta, 1.0 - keeper.keeper_save_ratio(),
						sprite.flip_h, mode == "tactical", presenter.XI_BALL_VISUAL_RADIUS,
						presenter.XI_KEEPER_GRIP_CLEARANCE
					)
					assert(not expected.is_empty() and displayed.distance_to(expected["ball"]) < 0.001)
					assert(not material.no_depth_test)
			else:
				assert(sprite.animation == &"keeper_catch")
			if tick in ticks:
				await process_frame
				await RenderingServer.frame_post_draw
				_roll_review_tile(viewport, camera, proxy, montage, ticks.find(tick))
		assert(seen == [0, 1, 2, 3, 4, 5, 6, 7])
		assert(candidate_seen == ["roll:0", "roll:1", "roll:2", "roll:3",
			"bridge:0", "bridge:1", "bridge:2", "roll:4", "roll:5",
			"roll:6", "roll:7", "recovery:1", "recovery:2", "recovery:3", "recovery:4"])
		assert(not keeper.keeper_hold_active())
		print("FOOTBALL_KEEPER_CANDIDATE_CLOCK team=%d camera=%s hold_margin=%f poses=%d review_only=true" % [team_id, mode, hold_total - save_total, candidate_seen.size()])
		assert(sprite.frame == 7)
		# Export diagnostic evidence before checking the motion budget so a
		# failed tactical run is inspectable, not silently missing.
		montage.resize(montage.get_width() * 3, montage.get_height() * 3, Image.INTERPOLATE_NEAREST)
		assert(montage.save_png(output_dir.path_join("keeper-roll-clock-%d-%s.png" % [team_id, mode])) == OK)
		print("FOOTBALL_KEEPER_ROLL_CLOCK_DIAGNOSTIC team=%d camera=%s ticks=52 max_step=%f max_step_tick=%d max_screen_step=%f" % [team_id, mode, max_step, max_step_tick, max_screen_step])
		game.ball.release(Vector2.RIGHT, 0.0)
		presenter.sync_presentation(0.0, mode)
		assert(presenter.ball_shadow.visible)
		assert(CandidateClock.select_pose(keeper.keeper_save_seconds, save_total, keeper.keeper_hold_seconds, hold_total, keeper.keeper_dive_landing, game.ball.carrier == keeper).is_empty())
		assert(max_step < 0.5,
			"Excessive held-ball jump: %f tick=%d camera=%s" % [max_step, max_step_tick, mode])
		print("FOOTBALL_KEEPER_ROLL_CLOCK team=%d camera=%s ticks=52 max_step=%f" % [team_id, mode, max_step])
	presenter._keeper_roll_review_grips.erase(key)
