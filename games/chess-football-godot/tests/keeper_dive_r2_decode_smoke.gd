extends SceneTree

func _initialize() -> void:
	_verify_grip_coordinates()
	_verify_save_pose_selection()
	var pack_dir := OS.get_environment("FOOTBALL_KEEPER_DIVE_REVIEW_DIR")
	assert(not pack_dir.is_empty())
	assert(ChessFootballKeeperDiveR2.metadata().get("enabled") == false)
	assert(ChessFootballKeeperDiveR2.review_entry(2, "dive").is_empty())
	assert(ChessFootballKeeperDiveR2.review_entry(0, "catch").is_empty())
	for team_id in range(2):
		for action in ChessFootballKeeperDiveR2.ACTIONS:
			var meta := ChessFootballKeeperDiveR2.review_entry(team_id, action)
			assert(not meta.is_empty())
			var bytes := FileAccess.get_file_as_bytes(pack_dir.path_join(String(meta["file"])))
			var frames := ChessFootballKeeperDiveR2.frames_from_verified_bytes(bytes, meta)
			assert(frames.size() == 8)
			# Only the visually annotated airborne contact has a grip point.
			# Grounded recovery poses do not imply continuous ball possession.
			var contact_frame := 4 if action == "dive" else 3
			for frame_id in range(8):
				var normal: Variant = ChessFootballKeeperDiveR2.grip_offset_px(meta, frame_id, false)
				var mirrored: Variant = ChessFootballKeeperDiveR2.grip_offset_px(meta, frame_id, true)
				if frame_id != contact_frame:
					assert(normal == null and mirrored == null)
					continue
				assert(normal is Vector2 and mirrored is Vector2)
				assert(normal.x > 40.0 and normal.x < 70.0)
				assert(normal.y > 50.0 and normal.y < 85.0)
				assert(mirrored == Vector2(-normal.x, normal.y))
			for texture in frames:
				assert(texture.get_size() == Vector2(160, 144))
			var changed := bytes.duplicate()
			changed[changed.size() - 1] = changed[changed.size() - 1] ^ 1
			assert(ChessFootballKeeperDiveR2.frames_from_verified_bytes(changed, meta).is_empty())
	print("FOOTBALL_KEEPER_DIVE_GODOT_DECODE_OK sheets=8 frames=64 corrupt_rejected=true review_only=true")
	quit(0)


func _verify_grip_coordinates() -> void:
	var fixture := {"grip_px": [null, null, null, null, [120.5, 65.5], [80, 130], null, null]}
	assert(ChessFootballKeeperDiveR2.grip_offset_px({}, 4, false) == null)
	assert(ChessFootballKeeperDiveR2.grip_offset_px(fixture, 0, false) == null)
	assert(ChessFootballKeeperDiveR2.grip_offset_px(fixture, -1, false) == null)
	assert(ChessFootballKeeperDiveR2.grip_offset_px(fixture, 8, false) == null)
	assert(ChessFootballKeeperDiveR2.grip_offset_px(fixture, 4, false) == Vector2(40.5, 64.5))
	assert(ChessFootballKeeperDiveR2.grip_offset_px(fixture, 4, true) == Vector2(-40.5, 64.5))
	assert(ChessFootballKeeperDiveR2.grip_offset_px(fixture, 5, true) == Vector2.ZERO)
	for invalid in [[160, 10], [10, 144], [-1, 10], [10, -1], [NAN, 10], [10, INF], ["12", 10], [10], 42]:
		fixture["grip_px"][4] = invalid
		assert(ChessFootballKeeperDiveR2.grip_offset_px(fixture, 4, false) == null)
	assert(ChessFootballKeeperDiveR2.grip_offset_px({"grip_px": [null]}, 0, false) == null)


func _verify_save_pose_selection() -> void:
	for sample in [["belly", 0.98], ["side", 0.78], ["roll", 0.66]]:
		var landing: String = sample[0]
		var total: float = sample[1]
		for direction in [-1.0, 1.0]:
			for frame_id in range(8):
				# Midpoint of each time cell avoids floating point boundaries.
				var remaining := total * (1.0 - (float(frame_id) + 0.5) / 8.0)
				var pose := ChessFootballKeeperDiveR2.save_pose_for(landing, remaining, total, direction)
				assert(pose.get("action") == "land_" + landing)
				assert(pose.get("frame") == frame_id)
				assert(pose.get("mirrored") == (direction < 0.0))
			assert(ChessFootballKeeperDiveR2.save_pose_for(landing, total, total, direction).get("frame") == 0)
			assert(ChessFootballKeeperDiveR2.save_pose_for(landing, total * 0.001, total, direction).get("frame") == 7)
			assert(ChessFootballKeeperDiveR2.save_pose_for(landing, 0.0, total, direction).is_empty())
	for invalid in ["none", "", "dive", "unknown"]:
		assert(ChessFootballKeeperDiveR2.save_pose_for(invalid, 0.5, 1.0, 1.0).is_empty())
	for invalid in [[-0.1, 1.0, 1.0], [1.1, 1.0, 1.0], [0.5, 0.0, 1.0], [0.5, 1.0, 0.0], [NAN, 1.0, 1.0], [0.5, INF, 1.0], [0.5, 1.0, NAN]]:
		assert(ChessFootballKeeperDiveR2.save_pose_for("roll", invalid[0], invalid[1], invalid[2]).is_empty())
	print("FOOTBALL_KEEPER_POSE_SELECTION_OK three_landing_rows=true timer_owned=true mirrored=true")
