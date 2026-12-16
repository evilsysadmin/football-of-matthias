extends SceneTree

# Staging activation uses an explicitly pinned dedicated R2 development origin.
# This smoke never accesses the network; the CI preflight verifies the exact
# published WebP bytes and CORS, and the visual job captures actual Godot poses.
func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	assert(packed != null)
	var match_node = packed.instantiate()
	root.add_child(match_node)
	await process_frame
	await process_frame
	match_node.set_process(false)
	match_node.set_physics_process(false)
	var presenter: ChessFootball3DPresenter = match_node.presentation_3d
	var metadata := ChessFootballKeeperCatchR2.metadata()
	assert(metadata.get("version") == 1)
	assert(metadata.get("quality_contract") == "football-keeper-catch-v1")
	assert(metadata.get("bucket") == "football")
	assert(metadata.get("prefix") == "atlases/v1/")
	assert(metadata.get("enabled") == true)
	assert(String(metadata.get("cdn_base", "")) ==
		"https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v1")
	assert((metadata.get("entries", []) as Array).size() == 2)
	assert(ChessFootballKeeperCatchR2.source_entry(-1).is_empty())
	# The published origin is selected solely by the bundled manifest.
	# Verify that existing shared-CDN consumers cannot use it accidentally.
	var proposed: Dictionary = metadata.duplicate(true)
	proposed["enabled"] = true
	proposed["cdn_base"] = "https://football-assets.example.org/atlases/v1"
	var approved_root := ChessFootballKeeperCatchR2.trusted_public_root(proposed)
	assert(approved_root == "https://football-assets.example.org/atlases/v1/")
	assert(ChessFootballKeeperCatchR2.public_root() ==
		"https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v1/")
	var invalid_bases := [
		"http://football-assets.example.org/atlases/v1",
		"https://football-assets.example.org/other/v1",
		"https://football-assets.example.org/atlases/v1?token=bad",
		"https://football-assets.example.org/atlases/v1/",
		"https://football-assets.example.org:8443/atlases/v1",
		"https://127.0.0.1/atlases/v1",
		"https://football-assets.example.org.evil.invalid/atlases/v1/../v1",
		"https://assets.chess-studio.shadowops.dpdns.org/football/atlases/v1",
	]
	for candidate_base in invalid_bases:
		proposed["cdn_base"] = candidate_base
		assert(ChessFootballKeeperCatchR2.trusted_public_root(proposed).is_empty())
	proposed["cdn_base"] = "https://football-assets.example.org/atlases/v1"
	proposed["bucket"] = "chess-studio-assets"
	assert(ChessFootballKeeperCatchR2.trusted_public_root(proposed).is_empty())
	proposed["bucket"] = "football"
	proposed["prefix"] = "football/atlases/v1/"
	assert(ChessFootballKeeperCatchR2.trusted_public_root(proposed).is_empty())
	var original_score: Array = match_node.score.duplicate()
	var original_time: float = match_node.match_seconds
	var verified_candidate_frames: Dictionary = {}
	for team_id in range(2):
		var source := ChessFootballKeeperCatchR2.source_entry(team_id)
		assert(String(source.get("file", "")).ends_with("_keeper_catch_v1.webp"))
		assert(String(source.get("sha256", "")).length() == 64)
		var actual: Dictionary = ChessFootballKeeperCatchR2.active_entry(team_id)
		assert(ChessFootballR2AtlasLoader.valid_metadata(
			actual, ChessFootballKeeperCatchR2.public_root()
		))
		assert(String(actual["url"]) == ChessFootballKeeperCatchR2.public_root() + String(source["file"]))
		assert(actual["sha256"] == source["sha256"])
		var keeper: Footballer = match_node.teams[team_id][0]
		var sprite: AnimatedSprite3D = presenter.player_sprites[keeper.get_instance_id()]
		var original_run: Texture2D = sprite.sprite_frames.get_frame_texture(&"run", 0)
		var original_tackle: Texture2D = sprite.sprite_frames.get_frame_texture(&"tackle", 0)
		assert(not sprite.sprite_frames.has_animation(&"keeper_catch"))
		# Reject bad sizes and empty, full-canvas or clipped frames.
		var bad := Image.create(1024, 144, false, Image.FORMAT_RGBA8)
		bad.fill(Color.TRANSPARENT)
		assert(ChessFootballKeeperCatchR2.frames_from_image(bad, source).is_empty())
		bad.fill(Color.WHITE)
		assert(ChessFootballKeeperCatchR2.frames_from_image(bad, source).is_empty())
		assert(ChessFootballKeeperCatchR2.frames_from_image(
			Image.create(512, 144, false, Image.FORMAT_RGBA8), source
		).is_empty())
		var candidate := Image.create(1024, 144, false, Image.FORMAT_RGBA8)
		candidate.fill(Color.TRANSPARENT)
		for i in range(8):
			candidate.fill_rect(
				Rect2i(128 * i + 32 + i, 9, 64 - i * 2, 123),
				Color(0.2 + float(i) * 0.08, 0.6, 0.25, 1.0)
			)
		# The shared loader still rejects the keeper's other origin by
		# default; accepting one exact approved prefix cannot allow siblings,
		# traversal, query strings, a bad hash or untrusted binary.
		var test_meta: Dictionary = source.duplicate(true)
		test_meta["url"] = approved_root + String(source["file"])
		test_meta["cell"] = metadata["cell"]
		test_meta["columns"] = 8
		test_meta["rows"] = 1
		assert(not ChessFootballR2AtlasLoader.valid_metadata(test_meta))
		assert(ChessFootballR2AtlasLoader.valid_metadata(test_meta, approved_root))
		var encoded: PackedByteArray = candidate.save_webp_to_buffer(false)
		assert(not encoded.is_empty())
		var hasher := HashingContext.new()
		assert(hasher.start(HashingContext.HASH_SHA256) == OK)
		assert(hasher.update(encoded) == OK)
		test_meta["sha256"] = hasher.finish().hex_encode()
		assert(ChessFootballR2AtlasLoader.decode_verified_webp(encoded, test_meta) == null)
		var decoded: Image = ChessFootballR2AtlasLoader.decode_verified_webp(
			encoded, test_meta, approved_root
		)
		assert(decoded != null and decoded.get_size() == Vector2i(1024, 144))
		var corrupted: PackedByteArray = encoded.duplicate()
		corrupted[corrupted.size() - 1] ^= 1
		assert(ChessFootballR2AtlasLoader.decode_verified_webp(
			corrupted, test_meta, approved_root
		) == null)
		for malicious in [
			"https://football-assets.example.org.evil.invalid/atlases/v1/" + String(source["file"]),
			"https://football-assets.example.org/atlases/v1/../bad.webp",
			"https://football-assets.example.org/atlases/v1/%2e%2e/bad.webp",
			"https://football-assets.example.org/atlases/v1/" + String(source["file"]) + "?v=2",
			"https://assets.chess-studio.shadowops.dpdns.org/football/atlases/v1/" + String(source["file"]),
		]:
			var altered: Dictionary = test_meta.duplicate(true)
			altered["url"] = malicious
			assert(not ChessFootballR2AtlasLoader.valid_metadata(altered, approved_root))
		var textures := ChessFootballKeeperCatchR2.frames_from_image(candidate, source)
		assert(textures.size() == 8)
		verified_candidate_frames[team_id] = textures
		for i in range(8):
			assert(textures[i].get_size() == Vector2(128, 144))
		assert(not presenter._keeper_catch_r2_loaded.has(team_id))
		presenter._apply_verified_keeper_catch_frames([], team_id)
		assert(not sprite.sprite_frames.has_animation(&"keeper_catch"))
		presenter._apply_verified_keeper_catch_frames(textures, team_id)
		assert(sprite.sprite_frames.has_animation(&"keeper_catch"))
		assert(sprite.sprite_frames.get_frame_count(&"keeper_catch") == 8)
		assert(sprite.sprite_frames.get_frame_texture(&"keeper_catch", 7) == textures[7])
		assert(sprite.sprite_frames.get_frame_texture(&"run", 0) == original_run)
		assert(sprite.sprite_frames.get_frame_texture(&"tackle", 0) == original_tackle)
		assert(presenter._keeper_catch_r2_loaded.has(team_id))
		# Presentation swaps on actual keeper possession only; the 3D glove
		# fallback is hidden while the authored palms are in the sprite.
		match_node.ball.attach_to(keeper)
		presenter.sync_presentation(0.0, "broadcast")
		assert(sprite.animation == &"keeper_catch")
		assert(sprite.frame == 0)
		assert(not presenter.debug_keeper_catch_hands_visible(keeper))
		presenter.sync_presentation(0.25, "broadcast")
		presenter.sync_presentation(0.0, "broadcast")
		assert(sprite.frame == 7)
		# The real 3D ball must meet the centre of the two painted palms.
		assert(absf(presenter.ball_node.position.x - presenter.world_to_stage(keeper.global_position).x) < 0.04)
		assert(not presenter.ball_shadow.visible)
		assert(match_node.ball.carrier == keeper)
		match_node.ball.release(Vector2.RIGHT, 200.0)
		presenter.sync_presentation(0.0, "broadcast")
		assert(sprite.animation != &"keeper_catch")
		assert(not presenter.debug_keeper_catch_hands_visible(keeper))
		assert(presenter.ball_shadow.visible)
	assert(match_node.score == original_score)
	assert(is_equal_approx(match_node.match_seconds, original_time))

	# A TRUE successful XI save must show the existing tackle/dive action
	# BEFORE starting the eight-frame R2 reception. Exercise the 2D match's
	# legal save function, not a fabricated "saved" UI flag; wrong-side or
	# out-of-range ball contacts still cannot be saved.
	assert(ChessFootball3DPresenter.xi_keeper_dive_before_catch(11, true, true, true))
	for invalid in [
		[5, true, true, true],
		[11, false, true, true],
		[11, true, false, true],
		[11, true, true, false],
	]:
		assert(not ChessFootball3DPresenter.xi_keeper_dive_before_catch(
			invalid[0], invalid[1], invalid[2], invalid[3]
		))
	var xi_game = packed.instantiate()
	xi_game.match_team_size = 11
	root.add_child(xi_game)
	await process_frame
	await process_frame
	xi_game.set_process(false)
	xi_game.set_physics_process(false)
	var xi_presenter: ChessFootball3DPresenter = xi_game.presentation_3d
	assert(xi_game.debug_team_counts() == [11, 11])
	var xi_score: Array = xi_game.score.duplicate()
	# Exercise the asynchronous pair-admission boundary with the same
	# verified geometry fixture, including a late arrival during possession.
	xi_presenter._queue_verified_keeper_catch_frames(verified_candidate_frames[0], 0)
	xi_presenter._queue_verified_keeper_catch_frames([], 1)
	xi_presenter.sync_presentation(0.0, "broadcast")
	assert(xi_presenter._keeper_catch_r2_loaded.is_empty())
	assert(xi_presenter._keeper_catch_r2_pending.size() == 1)
	var pending_keeper: Footballer = xi_game.teams[0][0]
	var pending_sprite: AnimatedSprite3D = xi_presenter.player_sprites[pending_keeper.get_instance_id()]
	xi_game.ball.attach_to(pending_keeper)
	xi_presenter._queue_verified_keeper_catch_frames(verified_candidate_frames[1], 1)
	xi_presenter.sync_presentation(0.0, "broadcast")
	assert(xi_presenter._keeper_catch_r2_loaded.is_empty())
	assert(xi_presenter.debug_keeper_catch_hands_visible(pending_keeper))
	assert(not pending_sprite.sprite_frames.has_animation(&"keeper_catch"))
	xi_game.ball.release(Vector2.RIGHT, 0.0)
	pending_keeper.keeper_save_total = 0.58
	pending_keeper.keeper_save_seconds = 0.25
	xi_presenter.sync_presentation(0.0, "broadcast")
	assert(xi_presenter._keeper_catch_r2_loaded.is_empty())
	assert(xi_presenter._keeper_catch_r2_pending.size() == 2)
	pending_keeper.keeper_save_seconds = 0.0
	xi_presenter.sync_presentation(0.0, "broadcast")
	assert(xi_presenter._keeper_catch_r2_loaded.size() == 2)
	assert(xi_presenter._keeper_catch_r2_pending.is_empty())
	for team_id in range(2):
		var keeper: Footballer = xi_game.teams[team_id][0]
		var sprite: AnimatedSprite3D = xi_presenter.player_sprites[keeper.get_instance_id()]
		var toward_field := 1.0 if team_id == 0 else -1.0
		var goal: Vector2 = ChessFootballMath.goal_center(1 - team_id, xi_game.match_pitch)
		keeper.global_position = goal + Vector2(toward_field * xi_game.KEEPER_LINE_OFFSET, 0.0)
		keeper.velocity = Vector2.ZERO
		keeper.action_lock_seconds = 0.0
		xi_game.ball.release(Vector2.RIGHT, 0.0)
		xi_game.ball.global_position = keeper.global_position + Vector2(toward_field * 110.0, 0)
		xi_game.ball.velocity = Vector2(-toward_field * 880.0, 0.0)
		xi_game.ball.flight_height = 0.0
		assert(not xi_game._keeper_try_save(keeper),
			"Keep the existing REAL save radius: no fake out-of-reach dives")
		xi_game.ball.global_position = keeper.global_position + Vector2(toward_field * 12.0, 0)
		assert(xi_game._keeper_try_save(keeper),
			"Close, goalward shot should activate the existing legal save")
		assert(xi_game.ball.carrier == keeper and keeper.keeper_save_active())
		assert(is_zero_approx(keeper.keeper_dive_extension), "Central save is not a full horizontal dive")
		xi_presenter.sync_presentation(0.06, "broadcast")
		assert(sprite.animation == &"tackle",
			"The R2 catch cannot instantly replace the real goalkeeper dive")
		assert(is_zero_approx(xi_presenter.keeper_catch_elapsed),
			"Do not advance the R2 grip frames while the dive is playing")
		var first_save_ball: Vector3 = xi_presenter.ball_node.position
		xi_presenter.sync_presentation(1.0 / 60.0, "broadcast")
		assert(xi_presenter.ball_node.position.distance_to(first_save_ball) < 0.12,
			"During a real save the carried ball must approach the gloves smoothly")
		assert(sprite.animation == &"tackle")
		var diving_ball: Vector3 = xi_presenter.ball_node.position
		assert(not xi_presenter.ball_shadow.visible)
		assert(not xi_presenter.debug_keeper_catch_hands_visible(keeper))
		keeper.keeper_save_seconds = 0.0
		xi_presenter.sync_presentation(0.0, "broadcast")
		assert(sprite.animation == &"keeper_catch" and sprite.frame == 0,
			"R2 reception must start at its first pose after the actual save")
		assert(xi_presenter.ball_node.position.distance_to(diving_ball) < 0.01,
			"Saved ball must not teleport when the dive becomes the catch")
		xi_presenter.sync_presentation(0.10, "broadcast")
		assert(sprite.frame == 3, "XI grip pose must advance in the same render tick as the ball")
		assert(is_equal_approx(xi_presenter.keeper_catch_elapsed, 0.10))
		xi_presenter.sync_presentation(0.20, "broadcast")
		assert(sprite.frame == 7, "No extra zero-delta refresh to reach the held pose")
		assert(xi_game.ball.carrier == keeper)
		# The final grip belongs to the actual perspective-scaled XI quad,
		# not to a fixed player-world belly offset. Test both lenses.
		for view in ["broadcast", "tactical"]:
			xi_presenter.sync_presentation(0.0, view)
			var quad: MeshInstance3D = xi_presenter.xi_raster_meshes[keeper.get_instance_id()]
			var panel := quad.mesh as QuadMesh
			assert(not (quad.material_override as StandardMaterial3D).no_depth_test,
				"Held ball must remain visible in front of the authored catch")
			var camera: Camera3D = xi_game.get_viewport().get_camera_3d()
			var up := camera.global_transform.basis.y.normalized() if view == "tactical" else Vector3.UP
			var plane_grip := quad.global_position + up * (
				panel.size.y * quad.scale.y * 0.10
			)
			var displayed: Vector3 = xi_presenter.ball_node.global_position
			assert(camera.unproject_position(displayed).distance_to(
				camera.unproject_position(plane_grip)
			) < 0.5, "Held ball must project to the visible grip landmark")
			var right := camera.global_transform.basis.x.normalized()
			if view == "broadcast":
				right.y = 0.0
				right = right.normalized()
			var normal := right.cross(up).normalized()
			assert(absf((displayed - plane_grip).dot(normal)) >=
				xi_presenter.XI_BALL_VISUAL_RADIUS, "Ball must clear the keeper plane")
			assert(xi_game.ball.carrier == keeper)
		xi_presenter.sync_presentation(0.0, "broadcast")
		# Distribution is authoritative, not an eight-frame animation timer.
		# While the real hold lock is active, AI cannot release the ball.
		keeper.keeper_hold_seconds = 0.10
		xi_game._update_keeper_ai(keeper, 0.0)
		xi_presenter.sync_presentation(0.0, "broadcast")
		assert(xi_game.ball.carrier == keeper and sprite.animation == &"keeper_catch")
		assert(not xi_presenter.ball_shadow.visible)
		# Once the hold expires, force the existing decision deadline, not
		# a fabricated release event. A legal outlet or clearance may win.
		keeper.keeper_hold_seconds = 0.0
		var keeper_key: int = int(keeper.get_instance_id())
		xi_game.keeper_distribution_started_at[keeper_key] = (
			xi_game.match_seconds - xi_game.KEEPER_DISTRIBUTION_WAIT_SECONDS - 0.01
		)
		xi_game._update_keeper_ai(keeper, 0.0)
		assert(xi_game.ball.carrier == null and xi_game.ball.velocity.length() > 0.0,
			"The real AI distribution must release in its decision tick")
		assert(not xi_game.keeper_distribution_started_at.has(keeper_key))
		xi_presenter.sync_presentation(0.0, "broadcast")
		assert(sprite.animation != &"keeper_catch")
		assert((xi_presenter.xi_raster_meshes[keeper.get_instance_id()].material_override as StandardMaterial3D).no_depth_test,
			"Normal XI keeper depth behavior must resume after release")
		assert(xi_presenter.ball_shadow.visible)
	# Transfer the authoritative possession between keepers without an
	# intervening presentation of a loose ball. The old held-pose clock
	# must not leak into the receiving keeper's first render.
	var first_keeper: Footballer = xi_game.teams[0][0]
	var second_keeper: Footballer = xi_game.teams[1][0]
	first_keeper.keeper_save_seconds = 0.0
	second_keeper.keeper_save_seconds = 0.0
	xi_game.ball.attach_to(first_keeper)
	xi_presenter.sync_presentation(0.20, "broadcast")
	var first_sprite: AnimatedSprite3D = xi_presenter.player_sprites[first_keeper.get_instance_id()]
	assert(first_sprite.animation == &"keeper_catch" and first_sprite.frame == 7)
	xi_game.ball.attach_to(second_keeper)
	var second_sprite: AnimatedSprite3D = xi_presenter.player_sprites[second_keeper.get_instance_id()]
	var held_position: Vector2 = xi_game.ball.global_position
	xi_presenter.sync_presentation(0.0, "broadcast")
	assert(second_sprite.animation == &"keeper_catch" and second_sprite.frame == 0)
	assert(is_zero_approx(xi_presenter.keeper_catch_elapsed))
	xi_presenter.sync_presentation(0.06, "broadcast")
	assert(second_sprite.frame == 2 and is_equal_approx(xi_presenter.keeper_catch_elapsed, 0.06))
	assert(xi_game.ball.carrier == second_keeper and xi_game.ball.global_position == held_position)
	xi_game.ball.release(Vector2.RIGHT, 0.0)
	xi_presenter.sync_presentation(0.0, "broadcast")
	assert(second_sprite.animation != &"keeper_catch")
	print("FOOTBALL_XI_KEEPER_CATCH_CLOCK_OK same_tick=true carrier_reset=true")
	assert(xi_game.score == xi_score)
	# Existing visual save fixtures were loose-ball releases, not real shots.
	assert(xi_game.ball.shot_attempts_by_team == [0, 0])
	assert(xi_game.ball.keeper_shot_stops_by_team == [0, 0])
	for team_id in range(2):
		var keeper: Footballer = xi_game.teams[team_id][0]
		var shooter: Footballer = xi_game.teams[1 - team_id][10]
		var toward_field := 1.0 if team_id == 0 else -1.0
		xi_game.ball.attach_to(shooter)
		xi_game.ball.release(Vector2(-toward_field, 0.0), 880.0, 0.0, true)
		xi_game.ball.global_position = keeper.global_position + Vector2(toward_field * 110.0, 0.0)
		assert(not xi_game._keeper_try_save(keeper))
		assert(xi_game.ball.keeper_shot_stops_by_team[team_id] == 0)
		xi_game.ball.global_position = keeper.global_position + Vector2(toward_field * 12.0, 0.0)
		assert(xi_game._keeper_try_save(keeper))
		assert(xi_game.ball.keeper_shot_stops_by_team[team_id] == 1)
		assert(not xi_game._keeper_try_save(keeper))
		assert(xi_game.ball.keeper_shot_stops_by_team[team_id] == 1)
		# An equally fast pass caught in the same legal geometry is not a shot.
		xi_game.ball.attach_to(shooter)
		xi_game.ball.release(Vector2(-toward_field, 0.0), 880.0)
		xi_game.ball.global_position = keeper.global_position + Vector2(toward_field * 12.0, 0.0)
		assert(xi_game._keeper_try_save(keeper))
		assert(xi_game.ball.keeper_shot_stops_by_team[team_id] == 1)
	assert(xi_game.ball.shot_attempts_by_team == [1, 1])
	assert(xi_game.ball.keeper_shot_stops_by_team == [1, 1])
	xi_game._toggle_pause_menu()
	xi_game._restart_match()
	assert(xi_game.ball.shot_attempts_by_team == [0, 0])
	assert(xi_game.ball.keeper_shot_stops_by_team == [0, 0])
	assert(xi_game.ball.last_counted_shot_team == -1)
	print("FOOTBALL_SHOT_STATS_OK controlled_releases=2 keeper_stops=2 passes_excluded=true restart=true")
	# Skill changes the actual legal reach. The same near-limit shot is
	# unreachable for a novice but becomes a real lateral save for a veteran.
	for team_id in range(2):
		var keeper: Footballer = xi_game.teams[team_id][0]
		var toward_field := 1.0 if team_id == 0 else -1.0
		var original_keeping := keeper.scouting_keeping
		var reach: float = xi_game.KEEPER_SAVE_RANGE
		xi_game.ball.release(Vector2(-toward_field, 0.0), 880.0)
		xi_game.ball.global_position = keeper.global_position + Vector2(toward_field * 5.0, reach)
		keeper.scouting_keeping = 30
		assert(not xi_game._keeper_try_save(keeper))
		keeper.scouting_keeping = 99
		assert(xi_game._keeper_try_save(keeper))
		assert(keeper.keeper_dive_extension > 0.90)
		assert(keeper.keeper_dive_landing == "roll")
		assert(is_equal_approx(keeper.keeper_save_total, 0.66))
		assert(keeper.keeper_save_direction > 0.0)
		assert(xi_game.ball.carrier == keeper)
		var landing_pos: Vector2 = keeper.global_position
		keeper.move_human(0.10, Vector2.DOWN, true)
		keeper.move_ai(0.10, landing_pos + Vector2(0, 100), 1.0)
		assert(keeper.global_position == landing_pos and keeper.velocity == Vector2.ZERO)
		if team_id == 0:
			assert(not xi_game._begin_directional_pass_charge(Vector2.RIGHT))
			assert(not xi_game.mobile_begin_context_shot())
			assert(not xi_game._try_dribble(Vector2.RIGHT))
		keeper._process(0.67)
		assert(not keeper.keeper_dive_recovery_active())
		# Every landing is linked to a legal lateral save, at 80% of
		# that keeper's actual reflex-limited range, for both clubs.
		for sample in [[45, "belly", 0.98], [75, "side", 0.78], [95, "roll", 0.66]]:
			keeper.scouting_keeping = sample[0]
			var lateral_reach: float = reach * keeper.keeper_reflex_multiplier() * 0.80
			xi_game.ball.release(Vector2(-toward_field, 0), 880.0)
			xi_game.ball.global_position = keeper.global_position + Vector2(toward_field * 5.0, -lateral_reach)
			assert(xi_game._keeper_try_save(keeper))
			assert(keeper.keeper_dive_landing == sample[1])
			assert(is_equal_approx(keeper.keeper_save_total, float(sample[2])))
			assert(keeper.keeper_save_direction < 0.0 and keeper.keeper_dive_recovery_active())
			assert(keeper.keeper_hold_seconds >= keeper.keeper_save_total)
			keeper._process(keeper.keeper_save_total + 0.01)
			assert(not keeper.keeper_dive_recovery_active())
		keeper.scouting_keeping = original_keeping
		xi_game.ball.release(Vector2.RIGHT, 0.0)
	print("FOOTBALL_KEEPER_LANDING_OK skill=45/75/95 belly_side_roll=true recovery_and_motion_lock=true")
	print("FOOTBALL_KEEPER_DIVE_REACH_OK skill_bound=true central_vs_lateral=true both_teams=true")
	print("football keeper catch R2 two-sheet staging, 8 poses and fallback: OK")
	quit(0)
