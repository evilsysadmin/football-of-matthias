extends RefCounted

const ROOT := "https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v1/"
const META_PATH := "res://optional_keeper_foot_v1.json"
const TEAMS := ["fc_matthias", "real_enroque"]
const CELL := Vector2i(160, 144)


static func active_bank() -> Dictionary:
	return active_family(META_PATH, "_keeper_foot_distribution_candidate_v1.webp", 4)


static func active_family(path: String, suffix: String, columns: int) -> Dictionary:
	var config: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not config is Dictionary or config.get("enabled") != true or config.get("status") != "active":
		return {}
	if config.get("columns") != columns or config.get("rows") != 1 or config.get("footline") != 130:
		return {}
	var entries: Variant = config.get("entries")
	if not entries is Array or entries.size() != 2:
		return {}
	var bank := {}
	for entry in entries:
		if not entry is Dictionary or entry.get("team") not in TEAMS:
			return {}
		var team_id := TEAMS.find(entry["team"])
		var name := String(TEAMS[team_id]) + suffix
		if bank.has(team_id) or entry.get("file") != name or int(entry.get("bytes", 0)) <= 0:
			return {}
		var bounds: Variant = entry.get("frame_bounds")
		if not bounds is Array or bounds.size() != columns:
			return {}
		for rect in bounds:
			if not rect is Array or rect.size() != 4:
				return {}
		var source: Dictionary = entry.duplicate(true)
		source["url"] = ROOT + name
		source["cell"] = {"width": 160, "height": 144}
		source["columns"] = columns
		source["rows"] = 1
		if not ChessFootballR2AtlasLoader.valid_metadata(source, ROOT):
			return {}
		bank[team_id] = source
	return bank


static func frames_from_verified_image(image: Image, source: Dictionary) -> Array[Texture2D]:
	var frames: Array[Texture2D] = []
	var columns := int(source.get("columns", 0))
	if columns not in [2, 3, 4, 8] or image == null or image.get_size() != Vector2i(160 * columns, 144):
		return frames
	var bounds: Variant = source.get("frame_bounds")
	if not bounds is Array or bounds.size() != columns:
		return frames
	for index in range(columns):
		var crop := image.get_region(Rect2i(index * CELL.x, 0, CELL.x, CELL.y))
		var rect := crop.get_used_rect()
		var expected: Array = bounds[index]
		if rect.position != Vector2i(int(expected[0]), int(expected[1])) or rect.end != Vector2i(int(expected[2]), int(expected[3])):
			return []
		frames.append(ImageTexture.create_from_image(crop))
	return frames
