extends RefCounted

# V3 exact-live-kit candidate pins. Both exact sheets must be admitted
# by release CI; the public runtime only reads the packaged bytes.
const ROOT := ChessFootballDenseV1R2.TRUSTED_ROOT
const FILES := ["fc_matthias_fall_recover_16_v3.webp", "real_enroque_fall_recover_16_v3.webp"]
const SHA := ["e41c41fe2a82640a30671aa1c220ba530173d91dcc1acaae57fe9c9b88d8d0de", "1b4b21fb1b6d7399ecdf4c694baee9c4a4c504e77e3e9d13e86a98766082924b"]
const BYTES := [118102, 126316]
const CELL := Vector2i(128, 144)
const COUNT := 16

static func geometry_error(image: Image) -> String:
	if image == null or image.get_size() != Vector2i(CELL.x * COUNT, CELL.y):
		return "dimensions"
	for i in range(COUNT):
		var bounds := image.get_region(Rect2i(i * CELL.x, 0, CELL.x, CELL.y)).get_used_rect()
		if bounds.position.x < 4 or bounds.position.y < 4 or bounds.end.x > 124 or bounds.end.y < 129 or bounds.end.y > 139 or bounds.size.x < 25 or bounds.size.y < 20:
			return "body:%d" % i
		if i in [0, 15] and bounds.size.y < 95:
			return "upright:%d" % i
		if i >= 6 and i <= 9 and (bounds.size.x < 70 or bounds.size.y > 70 or float(bounds.size.x) < 1.2 * float(bounds.size.y)):
			return "prone:%d" % i
		if i in [4, 11] and bounds.size.y >= 95:
			return "transition:%d" % i
	return ""


static func load_pack(reader: Callable) -> Dictionary:
	var images: Array[Image] = []
	for club in range(2):
		var payload: PackedByteArray = reader.call(FILES[club])
		if payload.size() != BYTES[club]:
			return {}
		var meta := {"url": ROOT + FILES[club], "sha256": SHA[club],
			"cell": {"width": CELL.x, "height": CELL.y}, "columns": COUNT, "rows": 1}
		var image := ChessFootballR2AtlasLoader.decode_verified_webp(payload, meta, ROOT)
		if not geometry_error(image).is_empty():
			return {}
		images.append(image)
	# Validate both images before allocating texture resources.
	var result := {}
	for club in range(2):
		var frames: Array[Texture2D] = []
		for i in range(COUNT):
			var cell := images[club].get_region(Rect2i(i * CELL.x, 0, CELL.x, CELL.y))
			var texture := ImageTexture.create_from_image(cell)
			# A real prone body is shorter than the old standing threshold.
			ChessFootballSpriteBank._register_frame_bottom(texture, cell, 20)
			frames.append(texture)
		result[club] = frames
	return result


static func load_bundled() -> Dictionary:
	return load_pack(func(filename: String) -> PackedByteArray:
		var path := ChessFootballR2AtlasLoader.BUNDLED_ATLAS_DIR + filename + ".bin"
		return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	)
