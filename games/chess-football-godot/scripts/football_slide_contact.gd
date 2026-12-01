extends RefCounted

# Pure geometry for a committed XI slide. Positions are actual world-space
# foot/body samples at the start and end of the SAME physics interval.
# No target seeking, speculative movement or art-driven hitbox.
const NO_CONTACT := INF
const EPSILON := 0.00001
# A same-tick near tie is body-first rather than a free clean tackle.
const ORDER_EPSILON := 0.001


static func first_contact_fraction(foot_start: Vector2, foot_end: Vector2,
		target_start: Vector2, target_end: Vector2, radius: float) -> float:
	if not foot_start.is_finite() or not foot_end.is_finite() or not target_start.is_finite() or not target_end.is_finite():
		return NO_CONTACT
	if not is_finite(radius) or radius <= 0.0:
		return NO_CONTACT
	var relative_start := foot_start - target_start
	var relative_delta := (foot_end - foot_start) - (target_end - target_start)
	var c := relative_start.length_squared() - radius * radius
	if c <= 0.0:
		return 0.0
	var a := relative_delta.length_squared()
	if a <= EPSILON:
		return NO_CONTACT
	var b := 2.0 * relative_start.dot(relative_delta)
	var discriminant := b * b - 4.0 * a * c
	if discriminant < 0.0:
		return NO_CONTACT
	var entry := (-b - sqrt(discriminant)) / (2.0 * a)
	if entry < 0.0 or entry > 1.0:
		return NO_CONTACT
	return entry


# Geometry only: the caller remains responsible for ball height, possession,
# actual launch heading, foul severity, restart and once-per-slide state.
# A body-first collision is not automatically a red card.
static func classify(ball_fraction: float, body_fraction: float) -> String:
	var ball_hit := is_finite(ball_fraction) and ball_fraction >= 0.0 and ball_fraction <= 1.0
	var body_hit := is_finite(body_fraction) and body_fraction >= 0.0 and body_fraction <= 1.0
	if not ball_hit and not body_hit:
		return "none"
	if ball_hit and (not body_hit or ball_fraction + ORDER_EPSILON < body_fraction):
		return "ball_first"
	return "body_first"
