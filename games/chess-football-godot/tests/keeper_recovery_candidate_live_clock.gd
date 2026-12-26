extends RefCounted

# Review-only candidate selector. No clock of its own: both countdowns
# belong to the actor. Snapshot hold total at the legal save, not on render.
static func select_pose(save_left: float, save_total: float, hold_left: float,
	hold_total: float, landing: String, owns_ball: bool) -> Dictionary:
	return preload("res://scripts/football_keeper_recovery_clock.gd").select_pose(
		save_left, save_total, hold_left, hold_total, landing, owns_ball)

static func self_test() -> void:
	var total := 0.66
	var hold := 0.80
	var clock = preload("res://scripts/football_keeper_recovery_clock.gd")
	assert(is_zero_approx(clock.approach_weight(total, total)))
	assert(is_equal_approx(clock.approach_weight(total * (1.0 - 1.5 / 8.0), total), 0.5))
	assert(is_equal_approx(clock.approach_weight(total * (1.0 - 3.0 / 8.0), total), 1.0))
	assert(is_equal_approx(clock.approach_weight(0.0, total), 1.0))
	assert(is_zero_approx(clock.approach_weight(-1.0, total)))
	assert(is_zero_approx(clock.approach_weight(0.0, 0.0)))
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
