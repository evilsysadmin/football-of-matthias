extends RefCounted

# Locomotion-only bank transaction. No live activation until the complete
# generation (including idle/actions) is approved. Both clubs are prepared
# before any driver is touched; no await, requests or gameplay mutation.
const VIEWS := ["side", "front", "front_diagonal", "back", "back_diagonal"]

# A stopped footballer must stand on both boots, not hold run frame zero.
# The pinned Dense sheets already contain painted standing poses: the end of
# each club's pass recovery, and the closed-feet phase of the rear gait.
# [family, frame] by club. These reuse loaded textures; there is no new or
# generated art here. Dedicated five-view idle art is still outstanding (#487).
const OPEN_STANCE := [["pass", 14], ["pass", 12]]
const REAR_STANCE := [["run_back", 0], ["run_back", 2]]

# A standing tackle borrows the painted kick until dedicated art exists (#18):
# the leg is already out on the launch tick, when contact can first count,
# then withdraws. Frames of the pass row, the same for both clubs. The slide still has no suitable painting:
# the fall row goes down hands first, with the boots behind the body.
const TACKLE_POSES := [7, 8, 9, 10, 11, 12, 13, 14]
# The first poses fill the window in which the engine accepts contact.
const TACKLE_REACH_POSES := 3
# Like kicks, the gesture ends before the action lock: the player keeps
# moving during recovery, and a planted pose would skate over the grass.
const TACKLE_VISIBLE_SECONDS := 0.32

# A fall is NOT a slide. After real contact ends and movement stops,
# borrow two lowering poses, then the existing upright tail. Never use
# prone/impact poses during slide contact. Same pinned art, no new assets.
const SLIDE_RISE_POSES := [2, 3, 12, 13, 14, 15]
const SLIDE_RISE_SECONDS := 0.40
const SLIDE_RISE_TAIL_SECONDS := 0.32
const SLIDE_SETTLE_COUNT := 2

static func has_slide_rise(frames: SpriteFrames) -> bool:
	if frames == null or not frames.has_animation(&"slide_rise") or not frames.has_animation(&"fall_recover"):
		return false
	if frames.get_frame_count(&"slide_rise") != SLIDE_RISE_POSES.size() or frames.get_frame_count(&"fall_recover") != 16:
		return false
	if frames.get_animation_loop(&"slide_rise"):
		return false
	for i in range(SLIDE_RISE_POSES.size()):
		if frames.get_frame_texture(&"slide_rise", i) != frames.get_frame_texture(&"fall_recover", SLIDE_RISE_POSES[i]):
			return false
	return true

static func slide_rise_active(total: float, remaining: float, contact_active: bool) -> bool:
	return total >= SLIDE_RISE_SECONDS and remaining > 0.0 and remaining <= SLIDE_RISE_SECONDS and not contact_active


# Preserve the previous four rise timings exactly. The new descent only
# fills the 80ms stopped gap before the existing 320ms recovery tail.
static func slide_rise_phase(remaining: float) -> float:
	if remaining > SLIDE_RISE_TAIL_SECONDS:
		var settle := SLIDE_RISE_SECONDS - SLIDE_RISE_TAIL_SECONDS
		var progress := clampf((SLIDE_RISE_SECONDS - remaining) / settle, 0.0, 1.0)
		return minf(floorf(progress * SLIDE_SETTLE_COUNT), SLIDE_SETTLE_COUNT - 1)
	var progress := clampf(1.0 - remaining / SLIDE_RISE_TAIL_SECONDS, 0.0, 1.0)
	var count := SLIDE_RISE_POSES.size() - SLIDE_SETTLE_COUNT
	return SLIDE_SETTLE_COUNT + minf(floorf(progress * count), count - 1)


# True only when the tackle really is the painted sequence above, so any
# other bank keeps its own timing and deformation.
static func has_painted_tackle(frames: SpriteFrames) -> bool:
	if (
		frames == null or not frames.has_animation(&"tackle") or not frames.has_animation(&"pass")
		or frames.get_frame_count(&"tackle") != TACKLE_POSES.size() or frames.get_frame_count(&"pass") != 16
	):
		return false
	for i in range(TACKLE_POSES.size()):
		if frames.get_frame_texture(&"tackle", i) != frames.get_frame_texture(&"pass", TACKLE_POSES[i]):
			return false
	return true


static func tackle_recovered(total: float, remaining: float) -> bool:
	return total > 0.0 and total - remaining >= minf(total, TACKLE_VISIBLE_SECONDS)


# The leg is out while contact counts; the withdrawal fills the rest of the
# visible gesture. The gameplay lock is only read.
static func tackle_phase(lock_total: float, remaining: float, active: float) -> float:
	if lock_total <= 0.0:
		return 0.0
	var total := minf(lock_total, TACKLE_VISIBLE_SECONDS)
	var count := TACKLE_POSES.size()
	var elapsed := clampf(lock_total - remaining, 0.0, total)
	var window := clampf(active, 0.001, total)
	if elapsed < window:
		return minf(floorf(elapsed / window * float(TACKLE_REACH_POSES)), float(TACKLE_REACH_POSES - 1))
	var rest := maxf(total - window, 0.001)
	return minf(
		float(TACKLE_REACH_POSES) + floorf((elapsed - window) / rest * float(count - TACKLE_REACH_POSES)),
		float(count - 1))


static func stance_source(club: int, view: String) -> Array:
	if club not in [0, 1] or view not in VIEWS:
		return []
	return (REAR_STANCE if view in ["back", "back_diagonal"] else OPEN_STANCE)[club]


# Resolve a stance through an installed bank, so callers can check that the
# visible idle really is this texture before relying on its source family.
static func stance_texture(frames: SpriteFrames, club: int, view: String) -> Texture2D:
	var source := stance_source(club, view)
	if source.is_empty() or frames == null:
		return null
	var family := StringName(source[0])
	if not frames.has_animation(family) or frames.get_frame_count(family) <= int(source[1]):
		return null
	return frames.get_frame_texture(family, int(source[1]))


# The celebration is an explicit held standing painting, not a new atlas.
# Check the actual texture so an unrelated future one-frame bank is untouched.
static func has_held_celebration(frames: SpriteFrames, club: int) -> bool:
	if frames == null or not frames.has_animation(&"celebrate") or frames.get_frame_count(&"celebrate") != 1:
		return false
	var stance := stance_texture(frames, club, "side")
	return stance != null and frames.get_frame_texture(&"celebrate", 0) == stance


# Two small presentation-only hops during the authoritative goal interval.
# Start/end at ground level, and never advance while the match is paused.
static func celebration_hop(total: float, remaining: float) -> float:
	if total <= 0.0:
		return 0.0
	var progress := 1.0 - clampf(remaining / total, 0.0, 1.0)
	var beat := sin(TAU * progress)
	return beat * beat


# Kicks are scaled by the side gait and rear poses by the rear gait. A stance
# keeps its source's scale, so pass -> standing never changes body size.
static func stance_scale_reference(view: String) -> StringName:
	return &"run_back" if view in ["back", "back_diagonal"] else &"run"


static func expected_count(view: String, compare_v5: bool = false) -> int:
	return 16 if view == "front" and compare_v5 else 24

static func build_bank(original: SpriteFrames, rows: Dictionary, compare_v5: bool = false, kicks: Dictionary = {}, falls: Array = [], club: int = 0) -> SpriteFrames:
	# Build the entire replacement on a copy. Any missing/invalid view leaves
	# the original untouched. This helper is not an approval or release gate.
	if original == null or rows.size() != VIEWS.size() or club not in [0, 1]:
		return null
	for i in range(VIEWS.size()):
		var view: String = VIEWS[i]
		var row: Variant = rows.get(view)
		if not row is Array or row.size() != expected_count(view, compare_v5):
			return null
		for texture in row:
			if not texture is Texture2D or texture.get_size() != Vector2(128, 144):
				return null
		for base in [&"run", &"sprint"]:
			var name := ChessFootballRunDirection.animation_for(base, view)
			if not original.has_animation(name) or original.get_frame_count(name) < 1:
				return null
	if not falls.is_empty():
		if compare_v5 or kicks.is_empty() or falls.size() != 16 or original.has_animation(&"fall_recover"):
			return null
		for texture in falls:
			if not texture is Texture2D or texture.get_size() != Vector2(128, 144):
				return null
	var result := original.duplicate() as SpriteFrames
	for view in VIEWS:
		var row: Array = rows[view]
		for base in [&"run", &"sprint"]:
			var name := ChessFootballRunDirection.animation_for(base, view)
			var fps := original.get_animation_speed(name)
			var old_count := original.get_frame_count(name)
			result.clear(name)
			result.set_animation_loop(name, true)
			result.set_animation_speed(name, fps * float(row.size()) / float(old_count))
			for texture in row:
				result.add_frame(name, texture)
	# Live Dense uses one generation for all outfield poses. Dedicated
	# slide/celebration art is still outstanding. Hold a real standing
	# painting for a goal; retain the temporary slide until suitable art exists.
	# No action timing, gameplay or input is changed.
	if not kicks.is_empty():
		if compare_v5 or kicks.size() != 2:
			return null
		for action in [&"pass", &"shoot"]:
			var poses: Variant = kicks.get(action)
			if not poses is Array or poses.size() != 16 or not result.has_animation(action) or result.get_frame_count(action) < 1:
				return null
			for texture in poses:
				if not texture is Texture2D or texture.get_size() != Vector2(128, 144):
					return null
		for action in [&"pass", &"shoot"]:
			var speed := result.get_animation_speed(action)
			var count := result.get_frame_count(action)
			result.clear(action)
			result.set_animation_speed(action, speed * 16.0 / float(count))
			result.set_animation_loop(action, false)
			for texture in kicks[action]:
				result.add_frame(action, texture)
		# After the kicks and gait are in place: standing poses come from them.
		for view in VIEWS:
			var idle := ChessFootballRunDirection.animation_for(&"idle", view)
			var stance := stance_texture(result, club, view)
			if stance == null or not result.has_animation(idle):
				return null
			result.clear(idle)
			result.add_frame(idle, stance)
		if not result.has_animation(&"tackle"):
			return null
		result.clear(&"tackle")
		for pose in TACKLE_POSES:
			result.add_frame(&"tackle", kicks[&"pass"][pose])
		# Preserve the existing slide fallback, but never pedal in place
		# during a goal freeze. The presenter animates the held stance
		# against the real goal timer; this is not dedicated celebration art.
		if not result.has_animation(&"slide_tackle") or not result.has_animation(&"celebrate"):
			return null
		var schedule: Array = ChessFootballSpriteBank.CANONICAL_ACTION_POSES["tackle"]
		var count := result.get_frame_count(&"slide_tackle")
		if count < 1:
			return null
		result.clear(&"slide_tackle")
		for i in range(count):
			result.add_frame(&"slide_tackle", rows["side"][int(schedule[i % schedule.size()]) * 3])
		var celebration_stance := stance_texture(result, club, "side")
		if celebration_stance == null:
			return null
		result.clear(&"celebrate")
		result.set_animation_loop(&"celebrate", false)
		result.add_frame(&"celebrate", celebration_stance)
		# Fresh canonical banks contain only these families. Never quietly
		# keep an unknown old-style animation in a live Dense bank.
		var allowed: Array[StringName] = [&"pass", &"shoot", &"tackle", &"slide_tackle", &"celebrate"]
		if not falls.is_empty():
			result.add_animation(&"fall_recover")
			result.set_animation_loop(&"fall_recover", false)
			for texture in falls:
				result.add_frame(&"fall_recover", texture)
			allowed.append(&"fall_recover")
			# Separate animation leaves every legacy slide frame untouched.
			result.add_animation(&"slide_rise")
			result.set_animation_loop(&"slide_rise", false)
			for pose in SLIDE_RISE_POSES:
				result.add_frame(&"slide_rise", falls[pose])
			allowed.append(&"slide_rise")
		for view in VIEWS:
			for base in [&"idle", &"run", &"sprint"]:
				allowed.append(ChessFootballRunDirection.animation_for(base, view))
		for animation in result.get_animation_names():
			if StringName(animation) not in allowed:
				return null
	return result


static func install_all(teams: Array, drivers: Dictionary, phases: Dictionary,
	names: Dictionary, rows_by_club: Dictionary, compare_v5: bool = false, kicks_by_club: Dictionary = {}, falls_by_club: Dictionary = {}) -> bool:
	if teams.size() != 2 or rows_by_club.size() != 2:
		return false
	if not kicks_by_club.is_empty() and (kicks_by_club.size() != 2 or not kicks_by_club.has(0) or not kicks_by_club.has(1)):
		return false
	if not falls_by_club.is_empty():
		if compare_v5 or kicks_by_club.is_empty() or falls_by_club.size() != 2 or not falls_by_club.has(0) or not falls_by_club.has(1):
			return false
		for club in range(2):
			if not falls_by_club[club] is Array or falls_by_club[club].size() != 16:
				return false
	var prepared := {}
	for club in range(2):
		if teams[club].size() != 11 or not rows_by_club.has(club):
			return false
		var outfield := 0
		for athlete: Footballer in teams[club]:
			if athlete == null or athlete.team_id != club:
				return false
			if athlete.role == "keeper":
				continue
			var id: int = athlete.get_instance_id()
			var driver: AnimatedSprite3D = drivers.get(id)
			if driver == null or prepared.has(id):
				return false
			var kicks: Dictionary = kicks_by_club.get(club, {})
			if not kicks_by_club.is_empty() and kicks.is_empty():
				return false
			var bank := build_bank(driver.sprite_frames, rows_by_club[club], compare_v5, kicks, falls_by_club.get(club, []), club)
			if bank == null:
				return false
			var animation: StringName = driver.animation
			if not bank.has_animation(animation) or not driver.sprite_frames.has_animation(animation):
				return false
			var old_count := driver.sprite_frames.get_frame_count(animation)
			var new_count := bank.get_frame_count(animation)
			if old_count < 1 or new_count < 1:
				return false
			var phase := float(driver.frame)
			if names.get(id, &"") == animation:
				phase = float(phases.get(id, driver.frame))
			if bank.get_animation_loop(animation):
				phase = fposmod(phase, float(old_count)) * float(new_count) / float(old_count)
			else:
				phase = clampf(phase, 0.0, float(new_count - 1))
			prepared[id] = {"bank": bank, "animation": animation, "phase": phase}
			outfield += 1
		if outfield != 10:
			return false
	if prepared.size() != 20:
		return false
	# No mutation until every actor, both clubs and all five views validated.
	for id in prepared:
		var driver: AnimatedSprite3D = drivers[id]
		var entry: Dictionary = prepared[id]
		driver.sprite_frames = entry["bank"]
		driver.play(entry["animation"])
		driver.pause()
		driver.frame = floori(float(entry["phase"]))
		names[id] = entry["animation"]
		phases[id] = entry["phase"]
	return true
