class_name ChessFootballThrowInR2
extends RefCounted

# Exact uploaded front-facing sheets. The ball is baked into poses 0-5.
# Runtime keeps the authoritative FootballBall alive throughout.
const ROOT := "https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v1/"
const CELL := Vector2i(128, 144)
const FOOTLINE := 132
const ANIMATION := &"xi_throw_in_front"
# Conservative per-cell ball bounds measured on both SHA-pinned V1 sources.
# Include anti-aliased edges and the hands in contact with the ball.
const BALL_REGIONS := [
	Rect2i(54, 118, 22, 26), Rect2i(54, 117, 23, 25),
	Rect2i(54, 105, 23, 21), Rect2i(54, 58, 23, 22),
	Rect2i(56, 3, 22, 23), Rect2i(56, 10, 22, 19),
]
const FILES := ["real_enroque_throw_in_front_v1.webp", "fc_matthias_throw_in_front_v1.webp"]
const HASHES := [
	"5b3cddaef4667b35ba50b0a15455fd1740956b757c61cdb82ce3f3dd2126b61b",
	"b067265916371607f5228ceffccbbe302b87cd233e3fc3b32da52f796883d932",
]


static func metadata(team_id: int) -> Dictionary:
	if team_id not in [0, 1]:
		return {}
	return {
		"url": ROOT + FILES[team_id], "sha256": HASHES[team_id],
		"cell": {"width": CELL.x, "height": CELL.y}, "columns": 8, "rows": 1,
	}


static func frames_from_image(image: Image, team_id: int = 0) -> Array[Texture2D]:
	var textures: Array[Texture2D] = []
	if image == null or image.get_size() != Vector2i(1024, 144):
		return textures
	var crops: Array[Image] = []
	for i in range(8):
		var crop := image.get_region(Rect2i(i * CELL.x, 0, CELL.x, CELL.y))
		var bounds := crop.get_used_rect()
		if bounds.size.x < 35 or bounds.size.y < 65 or bounds.position.x < 4 or bounds.end.x > 124 or bounds.end.y < 125:
			return []
		# Preserve the known V1 ground-ball crop in unused frame zero only.
		# The other poses need transparent head/hand clearance; after the
		# pickup, boots must also remain close to the authored footline.
		if bounds.position.y < 2 or (i > 0 and bounds.end.y > 142):
			return []
		if i >= 2 and bounds.end.y > FOOTLINE + 3:
			return []
		_adapt_current_kit(crop, team_id, i)
		crops.append(crop)
	for crop in crops:
		var texture := ImageTexture.create_from_image(crop)
		# The painted ground ball extends below the boots in early frames.
		ChessFootballSpriteBank._register_frame_bottom(texture, crop, 60, FOOTLINE)
		textures.append(texture)
	return textures


# The published V1 poses use the old dark/blue club palette. Current XI art is
# blue/white FC and red/white Enroque. Keep both source poses and their hashes;
# remap only the opaque uniform pixels after SHA verification.
static func _adapt_current_kit(crop: Image, team_id: int, frame: int) -> void:
	if team_id not in [0, 1]:
		return
	crop.convert(Image.FORMAT_RGBA8)
	var protected_ball: Rect2i = BALL_REGIONS[frame] if baked_ball(frame) else Rect2i()
	for y in range(32, 123):
		for x in range(crop.get_width()):
			if protected_ball.has_point(Vector2i(x, y)):
				continue
			var color := crop.get_pixel(x, y)
			if color.a < 0.65:
				continue
			var neutral := absf(color.r - color.g) < 0.12 and absf(color.g - color.b) < 0.12
			if team_id == 0:
				# Blue V1 source already has the correct shirt. Its white shorts
				# and blue socks become the current FC blue shorts/white socks.
				if y >= 72 and y <= 94 and neutral and color.v > 0.42:
					var shade := clampf(color.v * 0.92, 0.0, 1.0)
					crop.set_pixel(x, y, Color(0.12 * shade, 0.38 * shade, 0.82 * shade, color.a))
				elif y >= 96 and color.h > 0.55 and color.h < 0.72 and color.s > 0.32:
					var sock_shade := clampf(color.v * 1.25, 0.0, 1.0)
					crop.set_pixel(x, y, Color(sock_shade, sock_shade, sock_shade, color.a))
			else:
				# Dark V1 source keeps its own face and silhouette. Map only
				# neutral shirt/short fabric; skin, hair, trim and ball remain.
				if y <= 95 and neutral and color.v < 0.48:
					var fabric_value := clampf(0.18 + color.v * 1.4, 0.18, 0.82)
					if y <= 69:
						crop.set_pixel(x, y, Color.from_hsv(0.98, 0.70, fabric_value, color.a))
					else:
						crop.set_pixel(x, y, Color.from_hsv(0.98, 0.66, fabric_value * 0.67, color.a))
				elif y >= 96 and neutral and color.v < 0.40:
					var sock_value := clampf(0.42 + color.v * 1.1, 0.42, 0.86)
					crop.set_pixel(x, y, Color(sock_value, sock_value, sock_value, color.a))


static func phase_frame(phase: String, progress: float, inward: Vector2) -> int:
	# Front art is valid on the far touchline only. Never fake the rear view
	# by mirroring a front-facing face/torso.
	if inward.y <= 0.0:
		return -1
	var ratio := clampf(progress, 0.0, 1.0)
	match phase:
		"pickup":
			# Frame zero has a ground ball at the cell edge. Collection
			# uses the normal world ball; start the authored lift at one.
			return mini(3, 1 + int(floorf(ratio * 3.0)))
		"carry", "ready":
			return 3
		"windup":
			return 4 if ratio < 0.5 else 5
	return -1


static func baked_ball(frame: int) -> bool:
	return frame >= 0 and frame <= 5
