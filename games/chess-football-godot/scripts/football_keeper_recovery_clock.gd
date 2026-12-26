extends RefCounted

# Authoritative held roll and recovery art selector. No clock of its own: both countdowns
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



# The first annotated grip starts at cell 3, not its midpoint. Ease
# from a single captured approach origin before then; exact grip from
# the first contact frame onward. No render-delta accumulation.
static func approach_weight(remaining: float, total: float) -> float:
	if not is_finite(remaining) or not is_finite(total) or total <= 0.0 or remaining < 0.0 or remaining > total:
		return 0.0
	return smoothstep(0.0, 1.0, clampf((1.0 - remaining / total) * 8.0 / 3.0, 0.0, 1.0))
