extends SceneTree

func _initialize() -> void:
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
