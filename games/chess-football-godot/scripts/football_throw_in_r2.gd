class_name ChessFootballThrowInR2
extends RefCounted

# Exact uploaded front-facing sheets. The ball is baked into poses 0-5.
# Runtime keeps the authoritative FootballBall alive throughout.
const ROOT := "https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v1/"
const CELL := Vector2i(128, 144)
const FOOTLINE := 132
const ANIMATION := &"xi_throw_in_front"
const FILES := ["fc_matthias_throw_in_front_v1.webp", "real_enroque_throw_in_front_v1.webp"]
const HASHES := [
	"b067265916371607f5228ceffccbbe302b87cd233e3fc3b32da52f796883d932",
	"5b3cddaef4667b35ba50b0a15455fd1740956b757c61cdb82ce3f3dd2126b61b",
]


static func metadata(team_id: int) -> Dictionary:
	if team_id not in [0, 1]:
		return {}
	return {
		"url": ROOT + FILES[team_id], "sha256": HASHES[team_id],
		"cell": {"width": CELL.x, "height": CELL.y}, "columns": 8, "rows": 1,
	}


static func frames_from_image(image: Image) -> Array[Texture2D]:
	var textures: Array[Texture2D] = []
	if image == null or image.get_size() != Vector2i(1024, 144):
		return textures
	var crops: Array[Image] = []
	for i in range(8):
		var crop := image.get_region(Rect2i(i * CELL.x, 0, CELL.x, CELL.y))
		var bounds := crop.get_used_rect()
		if bounds.size.x < 35 or bounds.size.y < 65 or bounds.position.x < 4 or bounds.end.x > 124 or bounds.end.y < 125:
			return []
		crops.append(crop)
	for crop in crops:
		var texture := ImageTexture.create_from_image(crop)
		# The painted ground ball extends below the boots in early frames.
		ChessFootballSpriteBank._register_frame_bottom(texture, crop, 60, FOOTLINE)
		textures.append(texture)
	return textures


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
