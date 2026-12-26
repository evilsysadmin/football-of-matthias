class_name ChessFootballKeeperDiveR2
extends RefCounted

# Candidate-only decoder. No live request or SpriteFrames mutation until
# reviewed goalkeeper mechanics, grip anchors and visual timing are merged.
const META_PATH := "res://optional_keeper_dive_v1.json"
const CELL_SIZE := Vector2i(160, 144)
const SHEET_SIZE := Vector2i(1280, 144)
const FOOTLINE := 130
const ACTIONS := ["dive", "land_belly", "land_side", "land_roll"]
const ROOT := "https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v1/"


static func metadata() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	return parsed if parsed is Dictionary else {}


# Candidate metadata is admitted as a complete paired bank, never first-match
# rows. This is a review-only structural gate, not permission to activate art.
static func review_bank(config: Dictionary) -> Dictionary:
	if config.get("bucket") != "football" or config.get("prefix") != "atlases/v1/" or config.get("review_cdn_base") != ROOT.trim_suffix("/"):
		return {}
	var entries: Variant = config.get("entries")
	if not entries is Array or entries.size() != 2 * ACTIONS.size():
		return {}
	var bank: Dictionary = {}
	for entry in entries:
		if not entry is Dictionary:
			return {}
		if entry.get("team") not in ["fc_matthias", "real_enroque"] or entry.get("action") not in ACTIONS:
			return {}
		var expected := "%s_keeper_%s_v1.webp" % [entry.get("team"), entry.get("action")]
		if entry.get("file") != expected or bank.has(expected):
			return {}
		var selected: Dictionary = entry.duplicate(true)
		selected["url"] = ROOT + expected
		selected["cell"] = {"width": CELL_SIZE.x, "height": CELL_SIZE.y}
		selected["columns"] = 8
		selected["rows"] = 1
		if not ChessFootballR2AtlasLoader.valid_metadata(selected, ROOT):
			return {}
		bank[expected] = selected
	return bank


static func review_entry(team_id: int, action: String) -> Dictionary:
	if team_id not in [0, 1] or action not in ACTIONS:
		return {}
	var team := "fc_matthias" if team_id == 0 else "real_enroque"
	var expected := "%s_keeper_%s_v1.webp" % [team, action]
	return review_bank(metadata()).get(expected, {})


static func frames_from_verified_bytes(payload: PackedByteArray, source: Dictionary) -> Array[Texture2D]:
	var textures: Array[Texture2D] = []
	if payload.size() != int(source.get("bytes", -1)):
		return textures
	var image := ChessFootballR2AtlasLoader.decode_verified_webp(payload, source, ROOT)
	return frames_from_verified_image(image, source)


# Only call with an Image returned by the SHA-verifying atlas loader.
# This is the same geometry gate for native review and future Web loading.
static func frames_from_verified_image(image: Image, source: Dictionary) -> Array[Texture2D]:
	var textures: Array[Texture2D] = []
	if image == null or image.get_size() != SHEET_SIZE:
		return textures
	if not ChessFootballR2AtlasLoader.valid_metadata(source, ROOT):
		return textures
	var lifts: Variant = source.get("lift_px", [])
	if not lifts is Array or lifts.size() != 8:
		return textures
	for lift in lifts:
		if typeof(lift) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(lift)):
			return textures
		if float(lift) < 0.0 or float(lift) > 30.0 or float(lift) != floorf(float(lift)):
			return textures
	var crops: Array[Image] = []
	for index in range(8):
		var region := image.get_region(Rect2i(index * CELL_SIZE.x, 0, CELL_SIZE.x, CELL_SIZE.y))
		var bounds := region.get_used_rect()
		if bounds.position.x < 5 or bounds.end.x > 155 or bounds.position.y < 4:
			return []
		if bounds.size.x < 40 or bounds.size.y < 25 or bounds.end.y != FOOTLINE - int(lifts[index]):
			return []
		crops.append(region)
	for crop in crops:
		textures.append(ImageTexture.create_from_image(crop))
	return textures

# Authored grip points are cell-local coordinates measured from the top-left
# edge, with pixel centres at half-integer coordinates. Return a displacement
# from the fixed standing footline in billboard pixels (+y is up). Mirroring
# must reflect x only. Missing/unreviewed points deliberately have no fallback:
# never guess a ball attachment from the silhouette or alpha bounds.
static func grip_offset_px(source: Dictionary, frame: int, mirrored: bool) -> Variant:
	if frame < 0 or frame >= 8:
		return null
	var anchors: Variant = source.get("grip_px", null)
	if not anchors is Array or anchors.size() != 8:
		return null
	var point: Variant = anchors[frame]
	if not point is Array or point.size() != 2:
		return null
	for component in point:
		if typeof(component) not in [TYPE_INT, TYPE_FLOAT]:
			return null
		if not is_finite(float(component)):
			return null
	var x := float(point[0])
	var y := float(point[1])
	if x < 0.0 or x >= float(CELL_SIZE.x) or y < 0.0 or y >= float(CELL_SIZE.y):
		return null
	var horizontal := x - float(CELL_SIZE.x) / 2.0
	return Vector2(-horizontal if mirrored else horizontal, float(FOOTLINE) - y)


# Project a reviewed cell-local contact into the actual displayed XI quad.
# No guessed anchors for unreviewed frames and no movement/possession change.
# The same viewing ray keeps the sphere centre on the painted glove pixel
# while moving its whole radius in front of the billboard plane.
static func projected_grip(
	view_camera: Camera3D, quad: MeshInstance3D, source: Dictionary,
	frame: int, mirrored: bool, tactical: bool, radius: float, clearance: float
) -> Dictionary:
	var offset: Variant = grip_offset_px(source, frame, mirrored)
	if offset == null or view_camera == null or quad == null:
		return {}
	var panel := quad.mesh as QuadMesh
	if panel == null or radius <= 0.0 or clearance < 0.0:
		return {}
	var local: Vector2 = offset
	var right := view_camera.global_transform.basis.x.normalized()
	var up := view_camera.global_transform.basis.y.normalized() if tactical else Vector3.UP
	if not tactical:
		right.y = 0.0
		right = right.normalized()
	var normal := right.cross(up).normalized()
	var plane := quad.global_position + right * (
		local.x / float(CELL_SIZE.x) * panel.size.x * quad.scale.x
	) + up * (
		(local.y - (float(FOOTLINE) - float(CELL_SIZE.y) * 0.5))
		/ float(CELL_SIZE.y) * panel.size.y * quad.scale.y
	)
	if view_camera.is_position_behind(plane):
		return {}
	var ray := view_camera.project_ray_normal(view_camera.unproject_position(plane))
	var incidence := absf(normal.dot(ray))
	if incidence < 0.01:
		return {}
	return {"plane": plane, "normal": normal, "ball": plane - ray * ((radius + clearance) / incidence)}


# Review trajectory: interpolate only between annotated pose midpoints.
# Before contact, expose the first reviewed grip as a destination, not
# as a fabricated anchor for the preceding anticipation poses. Ease from
# the captured approach origin over the entire first 3.5 time cells.
static func projected_roll_grip(
	view_camera: Camera3D, quad: MeshInstance3D, source: Dictionary,
	progress: float, mirrored: bool, tactical: bool, radius: float, clearance: float
) -> Dictionary:
	if not is_finite(progress) or progress < 0.0 or progress > 1.0:
		return {}
	var phase := clampf(progress * 8.0 - 0.5, 3.0, 7.0)
	var first := floori(phase)
	var second := mini(first + 1, 7)
	var a := projected_grip(view_camera, quad, source, first, mirrored, tactical, radius, clearance)
	var b := projected_grip(view_camera, quad, source, second, mirrored, tactical, radius, clearance)
	if a.is_empty() or b.is_empty():
		return {}
	var from: Vector3 = a["ball"]
	var to: Vector3 = b["ball"]
	return {"ball": from.lerp(to, phase - float(first)),
		"weight": smoothstep(0.0, 1.0, clampf(progress * 8.0 / 3.5, 0.0, 1.0))}


# All three landing strips already contain anticipation, takeoff and recovery.
# Select ONE complete strip, never replay the generic dive before it.
# The authoritative save timer drives the frame; no presentation delta or
# independent animation clock. Ordinary catches and invalid states fall back.
static func save_pose_for(landing: String, remaining: float, total: float, direction: float) -> Dictionary:
	if landing not in ["belly", "side", "roll"]:
		return {}
	if not is_finite(remaining) or not is_finite(total) or not is_finite(direction):
		return {}
	if total <= 0.0 or remaining <= 0.0 or remaining > total or is_zero_approx(direction):
		return {}
	var progress := clampf(1.0 - remaining / total, 0.0, 1.0)
	return {
		"action": "land_" + landing,
		"frame": clampi(floori(progress * 8.0), 0, 7),
		"mirrored": direction < 0.0
	}

# Install a full verified row atomically. No mutation on missing/invalid
# textures or an existing animation. The caller owns its per-keeper bank.
# The authoritative save timer, not SpriteFrames playback, selects frames.
static func animation_name(action: String) -> StringName:
	return StringName("keeper_dive_" + action) if action in ACTIONS else &""


static func install_verified_row(bank: SpriteFrames, action: String, frames: Array[Texture2D]) -> bool:
	var name := animation_name(action)
	if bank == null or name == &"" or frames.size() != 8 or bank.has_animation(name):
		return false
	for texture in frames:
		if texture == null or texture.get_size() != Vector2(CELL_SIZE):
			return false
	bank.add_animation(name)
	bank.set_animation_loop(name, false)
	for texture in frames:
		bank.add_frame(name, texture)
	return true
