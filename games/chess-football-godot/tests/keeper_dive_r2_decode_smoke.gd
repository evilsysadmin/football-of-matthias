extends SceneTree

func _initialize() -> void:
	_verify_grip_coordinates()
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
