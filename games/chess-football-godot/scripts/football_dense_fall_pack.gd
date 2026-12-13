extends RefCounted

# The approved, same-kit fall/recovery sheets are bundled with the Web PCK.
# Validate both exact assets before constructing either club's textures.
const FILES := ["fc_matthias_fall_recover_16_v2.webp", "real_enroque_fall_recover_16_v2.webp"]
const SHA := ["1be622773177c5396c6dce11046a1729cdd6a5bac982788e792a3ce93020f442", "a05677013495edf6a3e8033a187360ae62eb56df43ab5faf79136de5ccfe66ff"]
const BYTES := [116802, 121900]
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
		var hash := HashingContext.new()
		if hash.start(HashingContext.HASH_SHA256) != OK or hash.update(payload) != OK:
			return {}
		if hash.finish().hex_encode() != SHA[club]:
			return {}
		var image := Image.new()
		if image.load_webp_from_buffer(payload) != OK:
			return {}
		if not geometry_error(image).is_empty():
			return {}
		images.append(image)
	# Validate both images before allocating texture resources.
	var result := {}
	for club in range(2):
		var frames: Array[Texture2D] = []
		for i in range(COUNT):
			var cell := images[club].get_region(Rect2i(i * CELL.x, 0, CELL.x, CELL.y))
			var texture := ChessFootballSpriteBank.smooth_frame_texture(cell)
			# A real prone body is shorter than the old standing threshold.
			ChessFootballSpriteBank._register_frame_bottom(texture, cell, 20)
			frames.append(texture)
		result[club] = frames
	return result


static func load_bundled_pack() -> Dictionary:
	return load_pack(func(filename: String) -> PackedByteArray:
		var path := ChessFootballR2AtlasLoader.BUNDLED_ATLAS_DIR + filename + ".bin"
		return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	)

