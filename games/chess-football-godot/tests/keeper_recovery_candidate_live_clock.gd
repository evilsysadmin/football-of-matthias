extends RefCounted

# Review-only candidate selector. No clock of its own: both countdowns
# belong to the actor. Snapshot hold total at the legal save, not on render.
static func select_pose(save_left: float, save_total: float, hold_left: float,
	hold_total: float, landing: String, owns_ball: bool) -> Dictionary:
	if not owns_ball or landing != "roll":
		return {}
	for value in [save_left, save_total, hold_left, hold_total]:
		if not is_finite(value):
			return {}
	if save_total <= 0.0 or hold_total < save_total or save_left < 0.0 or save_left > save_total or hold_left < 0.0 or hold_left > hold_total:
		return {}
	if save_left > 0.0:
		var cell := clampf((1.0 - save_left / save_total) * 8.0, 0.0, 8.0)
		if cell >= 3.0 and cell < 5.0:
			# Original cells 3 and 4 share their existing time with A/B/C.
			var slot := clampi(floori((cell - 3.0) * 2.5), 0, 4)
			if slot == 0:
				return {"bank": "roll", "frame": 3}
			if slot == 4:
				return {"bank": "roll", "frame": 4}
			return {"bank": "bridge", "frame": slot - 1}
		return {"bank": "roll", "frame": clampi(floori(cell), 0, 7)}
	var budget := hold_total - save_total
	if budget <= 0.0 or hold_left <= 0.0:
		return {"bank": "recovery", "frame": 4}
	var progress := clampf(1.0 - hold_left / budget, 0.0, 1.0)
	return {"bank": "recovery", "frame": 1 + clampi(floori(progress * 4.0), 0, 3)}


static func self_test() -> void:
	var total := 0.66
	var hold := 0.80
	assert(select_pose(total, total, hold, hold, "roll", true) == {"bank": "roll", "frame": 0})
	for slot in range(5):
		var cell := 3.0 + (float(slot) + 0.5) * 2.0 / 5.0
		var elapsed := total * cell / 8.0
		var pose := select_pose(total - elapsed, total, hold - elapsed, hold, "roll", true)
		if slot == 0 or slot == 4:
			assert(pose["bank"] == "roll" and pose["frame"] == (3 if slot == 0 else 4))
		else:
			assert(pose["bank"] == "bridge" and pose["frame"] == slot - 1)
	for i in range(4):
		var remaining := (hold - total) * (1.0 - (float(i) + 0.5) / 4.0)
		assert(select_pose(0.0, total, remaining, hold, "roll", true) == {"bank": "recovery", "frame": i + 1})
	assert(select_pose(0.0, total, 0.0, hold, "roll", true)["frame"] == 4)
	assert(select_pose(0.0, total, 0.0, hold, "roll", false).is_empty())
	assert(select_pose(total, total, hold, hold, "side", true).is_empty())
	assert(select_pose(total, total, hold, 0.5, "roll", true).is_empty())
