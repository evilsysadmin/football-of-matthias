extends RefCounted

# Review-only geometry analysis. No gameplay clock, atlas admission or physics.
# Time is measured from the start of roll cell 3, not from shot contact.
const ROLL_CELL_SECONDS := 0.66 / 8.0
const ROLL_DURATION := ROLL_CELL_SECONDS * 5.0
const RECOVERY_DURATION := 0.18
const RECOVERY_CELL_SECONDS := RECOVERY_DURATION / 4.0
const DURATION := ROLL_DURATION + RECOVERY_DURATION
const RATES := [15, 30, 60]
const PHASES := [0.0, 0.25, 0.5, 0.75]

static func pose_index_at(t: float) -> int:
	if t < ROLL_DURATION:
		return clampi(floori(t / ROLL_CELL_SECONDS), 0, 4)
	return 5 + clampi(floori((t - ROLL_DURATION) / RECOVERY_CELL_SECONDS), 0, 3)


static func midpoint(index: int) -> float:
	if index < 5:
		return (float(index) + 0.5) * ROLL_CELL_SECONDS
	return ROLL_DURATION + (float(index - 5) + 0.5) * RECOVERY_CELL_SECONDS


static func continuous_at(points: Array[Vector2], t: float) -> Vector2:
	assert(points.size() == 9)
	if t <= midpoint(0):
		return points[0]
	for i in range(8):
		var end := midpoint(i + 1)
		if t <= end:
			var start := midpoint(i)
			return points[i].lerp(points[i + 1], clampf((t - start) / (end - start), 0.0, 1.0))
	return points[8]


static func sample(points: Array[Vector2], fps: int, phase: float) -> Dictionary:
	assert(fps in RATES and phase in PHASES)
	var previous_raw := points[0]
	var previous_smooth := points[0]
	var raw_step := 0.0
	var smooth_step := 0.0
	var drift := 0.0
	var worst_pose := 0
	var samples := 0
	var times: Array[float] = [0.0]
	var n := 0
	while (float(n) + phase) / float(fps) < DURATION:
		var t := (float(n) + phase) / float(fps)
		if t > 0.0:
			times.append(t)
		n += 1
	times.append(DURATION)
	for t in times:
		var index := pose_index_at(t)
		var raw := points[index]
		var smooth := continuous_at(points, t)
		raw_step = maxf(raw_step, raw.distance_to(previous_raw))
		smooth_step = maxf(smooth_step, smooth.distance_to(previous_smooth))
		var error := smooth.distance_to(raw)
		if error > drift:
			drift = error
			worst_pose = index
		previous_raw = raw
		previous_smooth = smooth
		samples += 1
	assert(previous_raw.is_equal_approx(points[8]) and previous_smooth.is_equal_approx(points[8]))
	return {"fps": fps, "phase": phase, "samples": samples,
		"raw_step_screen_px": raw_step, "smooth_step_screen_px": smooth_step,
		"max_anchor_drift_screen_px": drift, "worst_pose": worst_pose}


static func self_test() -> void:
	var points: Array[Vector2] = []
	for i in range(9):
		points.append(Vector2(float(i) * 10.0, 0.0))
	assert(pose_index_at(0.0) == 0 and pose_index_at(ROLL_DURATION) == 5)
	assert(pose_index_at(DURATION) == 8)
	for i in range(9):
		assert(continuous_at(points, midpoint(i)).is_equal_approx(points[i]))
	for i in range(8):
		var t := (midpoint(i) + midpoint(i + 1)) * 0.5
		assert(continuous_at(points, t).is_equal_approx((points[i] + points[i + 1]) * 0.5))
	for fps in RATES:
		for phase in PHASES:
			var row := sample(points, fps, phase)
			assert(row["samples"] > 2 and row["max_anchor_drift_screen_px"] > 0.0)
