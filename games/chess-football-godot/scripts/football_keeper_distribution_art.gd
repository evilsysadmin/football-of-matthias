extends RefCounted

# Candidate presentation descriptor only. Neither bank admission nor physics
# belongs here. Every sample is derived from existing authoritative clocks.
const EPSILON := 0.00001


static func preparation_pose(advisory: Dictionary, horizon: float, landing: String) -> Dictionary:
	var kind := String(advisory.get("kind", ""))
	var phase := String(advisory.get("phase", ""))
	if kind not in ["ground", "lifted"] or phase not in ["hold", "deadline"]:
		return {}
	var remaining: float = float(advisory.get("remaining_seconds", -1.0))
	if not is_finite(horizon) or not is_finite(remaining) or horizon <= 0.0 or remaining <= 0.0 or remaining > horizon + EPSILON:
		return {}
	var slot := clampi(floori((1.0 - remaining / horizon) * 4.0 + EPSILON), 0, 3)
	# A keeper already standing near the clearance deadline must not
	# replay an old roll. For a genuine roll hold use the reviewed C pose.
	if slot == 0:
		return {"bank": "recovery", "frame": 1 if phase == "hold" and landing == "roll" else 4,
			"ball_mode": "grip", "kind": kind, "phase": phase}
	if slot == 1:
		return {"bank": "recovery", "frame": 0, "ball_mode": "grip", "kind": kind, "phase": phase}
	return {"bank": "transition", "frame": slot - 2,
		"ball_mode": "grip" if slot == 2 else "ground", "kind": kind, "phase": phase}


static func followthrough_pose(kind: String, action_left: float, action_total: float) -> Dictionary:
	if kind not in ["ground", "lifted"] or not is_finite(action_left) or not is_finite(action_total):
		return {}
	if action_left <= 0.0 or action_total <= 0.0 or action_left > action_total + EPSILON:
		return {}
	var elapsed := maxf(0.0, action_total - action_left) + EPSILON
	var frame := 0
	if kind == "ground":
		if elapsed >= 14.0 / 60.0:
			frame = 3
		elif elapsed >= 0.10:
			frame = 2
	else:
		if elapsed >= 20.0 / 60.0:
			frame = 3
		elif elapsed >= 0.20:
			frame = 2
		elif elapsed >= 0.10:
			frame = 1
	return {"bank": "foot", "frame": frame, "ball_mode": "native", "kind": kind, "phase": "released"}
