extends SceneTree

# Deterministic one-on-one XI duel laboratory. Uses the actual 22-player
# match scene, Footballer.move_human/move_ai, match._update_ai (including real
# presser selection and tackle commits), ball physics and first-touch claims.
# This is a controlled 0.8s local duel, NOT a simulated league win rate.
const Formation = preload("res://scripts/football_match_formation.gd")
const XI: Rect2 = Formation.ELEVEN_PITCH_RECT
const DT := 1.0 / 60.0
const FRAMES := 48
const ACTIONS := ["run", "feint", "cut", "burst"]
const DISTANCES := ["close", "far"]

func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	assert(packed != null)
	var game = packed.instantiate()
	game.match_team_size = 11
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.kickoff_active = false
	assert(game.match_pitch == XI and game.debug_team_counts() == [11, 11])
	var carrier: Footballer = game.teams[0][10]
	var presser: Footballer = game.teams[1][5]
	for team in game.teams:
		for actor: Footballer in team:
			actor.set_process(false)
			actor.set_physics_process(false)
	var rows: Array[Dictionary] = []
	for difficulty in ["normal", "hard"]:
		for distance_id in DISTANCES:
			for action in ACTIONS:
				_reset_duel(game, carrier, presser, difficulty, distance_id)
				var lane_sign := -1.0 if distance_id == "close" else 1.0
				var input_direction := Vector2(1.0, lane_sign * 0.76).normalized()
				if action == "feint":
					carrier.velocity = Vector2.ZERO
				if action != "run":
					assert(carrier.start_dribble(input_direction, action))
					assert(carrier.dribble_mode == action)
					assert(game.ball.carrier == carrier)
				var origin: Vector2 = carrier.global_position
				var first_gap := carrier.global_position.distance_to(presser.global_position)
				var minimum_gap := first_gap
				var tackle_attempts := 0
				var contact_frame := -1
				var foul := false
				var loose_frames := 0
				var body_contacts: Dictionary = {}
				var carrier_fell := false
				var played := 0
				var prior_tackle: float = 0.0
				for frame_index in range(FRAMES):
					await physics_frame
					var previous_carrier: Vector2 = carrier.global_position
					var previous_defender: Vector2 = presser.global_position
					# Keep the same normal running command after the short
					# dribble action. No custom motion/physics implementation.
					carrier.move_human(DT, Vector2.RIGHT, false)
					game._update_ai(DT)
					if presser.tackle_cooldown_seconds > prior_tackle + 0.25:
						tackle_attempts += 1
					prior_tackle = presser.tackle_cooldown_seconds
					game._update_active_tackle_contacts()
					# Same ordering as the live match. A real body clash can
					# happen even if no defender commits an explicit tackle.
					var body_outcome: String = game._update_xi_dribble_body_contacts()
					if not body_outcome.is_empty():
						body_contacts[body_outcome] = int(body_contacts.get(body_outcome, 0)) + 1
					carrier_fell = carrier_fell or carrier.xi_collision_down_seconds > 0.0
					game.ball.tick_ball(DT)
					game._update_pending_tackle_claim(DT)
					game._try_claim_loose_ball()
					if game.ball.carrier == null:
						loose_frames += 1
					if contact_frame < 0 and (
						carrier.contact_stun_seconds > 0.0
						or game.ball.carrier != carrier
					):
						contact_frame = frame_index
					foul = game.set_piece_active
					played += 1
					# Actual physical movement is bounded; collisions may
					# displace the victim 24 units on a real tackle.
					if not foul:
						assert(carrier.global_position.distance_to(previous_carrier) < 41.0)
						assert(presser.global_position.distance_to(previous_defender) < 18.0)
						assert(XI.has_point(carrier.global_position))
						assert(XI.has_point(presser.global_position))
					minimum_gap = minf(
						minimum_gap,
						carrier.global_position.distance_to(presser.global_position)
					)
					carrier._process(DT)
					presser._process(DT)
					if foul or (game.ball.carrier != null and game.ball.carrier != carrier):
						break
				var outcome := "foul" if foul else (
					"retained" if game.ball.carrier == carrier else
					"loose" if game.ball.carrier == null else "recovered"
				)
				# A clean physical contact cannot be manufactured by a
				# presentation-only animation or by reading a helper value.
				if contact_frame >= 0:
					assert(tackle_attempts > 0 or not body_contacts.is_empty() or game.ball.carrier != carrier)
				assert(played >= 1 and played <= FRAMES)
				assert(not is_nan(minimum_gap))
				rows.append({
					"difficulty": difficulty,
					"approach": distance_id,
					"action": action,
					"frames": played,
					"result": outcome,
					"tackle_attempts": tackle_attempts,
					"contact_frame": contact_frame,
					"loose_frames": loose_frames,
					"body_contacts": body_contacts,
					"carrier_fell": carrier_fell,
					"first_gap": snappedf(first_gap, 0.1),
					"minimum_gap": snappedf(minimum_gap, 0.1),
					"attacker_advance": snappedf(carrier.global_position.x - origin.x, 0.1),
					"attacker_lateral": snappedf(carrier.global_position.y - origin.y, 0.1)
				})
				if rows.size() % 4 == 0:
					print("FOOTBALL_XI_DUEL_LAB_PROGRESS completed=%d/16" % rows.size())
	# All three real E/F actions plus a neutral run, in two approach
	# distances and two difficulty settings; no inferred win percentages.
	assert(rows.size() == 16)
	# Guard a useful range for this fixed, isolated XI laboratory only.
	# Not a claim about match win rates: Normal must leave several real
	# opportunities to beat a defender AND real consequences for mistakes.
	var outcome_counts: Dictionary = {
		"normal": {"retained": 0, "loose": 0, "recovered": 0, "foul": 0},
		"hard": {"retained": 0, "loose": 0, "recovered": 0, "foul": 0}
	}
	for item in rows:
		var level: String = String(item["difficulty"])
		var result: String = String(item["result"])
		var counts: Dictionary = outcome_counts[level]
		counts[result] = int(counts[result]) + 1
		outcome_counts[level] = counts
	# Print measured outcomes before any balance assertion, so a failed run
	# preserves the exact physical scenarios without relaxing the gate.
	print("FOOTBALL_XI_DUEL_LAB_DIAGNOSTIC " + JSON.stringify({"counts": outcome_counts, "rows": rows}))
	# End-of-window possession is not uninterrupted dribbling. The
	# attacker can lose the ball and subsequently reclaim it legally.
	# Maintain 3..6 clean escapes and >=2 physical disruptions on Normal.
	# Nearby recovery by either team, height/speed limits and unreachable
	# balls are tested independently in xi_committed_tackle_smoke.gd.
	# Require actual CPU possession in the Hard live duel matrix as well.
	var normal_clean_escapes := 0
	var normal_disruptions := 0
	for item in rows:
		if String(item["difficulty"]) != "normal":
			continue
		if String(item["result"]) == "retained" and int(item["loose_frames"]) == 0:
			normal_clean_escapes += 1
		if int(item["loose_frames"]) > 0 or String(item["result"]) == "recovered":
			assert(int(item["contact_frame"]) >= 0)
			normal_disruptions += 1
	assert(normal_clean_escapes >= 3 and normal_clean_escapes <= 6,
		"Normal XI must reward skill without gifting uninterrupted possession")
	assert(normal_disruptions >= 2,
		"Normal XI must physically dispossess the human in at least two scenarios")
	assert(int(outcome_counts["hard"]["recovered"]) >= 1,
		"At least one Hard XI duel must end in actual CPU possession")
	print("FOOTBALL_XI_DUEL_PHYSICAL_CONTESTS " + JSON.stringify({
		"normal_clean_escapes": normal_clean_escapes,
		"normal_disruptions": normal_disruptions,
		"hard_recovered": outcome_counts["hard"]["recovered"]
	}))
	var matrix: Dictionary = {}
	var body_summary: Dictionary = {}
	for item in rows:
		var action_key := String(item["difficulty"]) + "/" + String(item["action"])
		var summary: Dictionary = body_summary.get(action_key, {"trials": 0, "falls": 0, "contacts": {}})
		summary["trials"] = int(summary["trials"]) + 1
		if bool(item["carrier_fell"]):
			summary["falls"] = int(summary["falls"]) + 1
		var contacts: Dictionary = summary["contacts"]
		var recorded: Dictionary = item["body_contacts"]
		for kind in recorded:
			contacts[kind] = int(contacts.get(kind, 0)) + int(recorded[kind])
		summary["contacts"] = contacts
		body_summary[action_key] = summary
		if String(item["action"]) != "cut":
			assert(recorded.is_empty(), "Body-cut collision must not trigger during other actions")
	for item in rows:
		var key := String(item["difficulty"]) + "/" + String(item["approach"])
		if not matrix.has(key):
			matrix[key] = {}
		var row: Dictionary = matrix[key]
		row[String(item["action"])] = item["result"]
		matrix[key] = row
	for key in matrix:
		assert((matrix[key] as Dictionary).size() == ACTIONS.size())
	# Gameplay regression: the first false plant should buy a real escape in
	# the fixed near-presser XI duel. Do not count a merely loose ball as a win.
	var close_normal: Dictionary = matrix["normal/close"]
	assert(String(close_normal["feint"]) == "retained",
		"Normal XI close feint must beat one real presser without immunity")
	# XI Hard/Expert should observe a real first boot plant, not poke at
	# frame 2 then waste their cooldown. The normal legal hitbox is unchanged.
	_reset_duel(game, carrier, presser, "hard", "close")
	carrier.global_position = XI.get_center()
	presser.global_position = carrier.global_position + Vector2(32.0, 0.0)
	presser.velocity = Vector2.LEFT * presser.base_speed
	assert(bool(game._tackle_hitbox(presser, carrier.global_position)["clean"]))
	game.ball.possession_seconds = game.AI_XI_HARD_FIRST_TOUCH_READ - 0.01
	assert(not game._ai_xi_tackle_commit_ready(presser, carrier, false),
		"Hard cannot immediately waste a tackle during the first plant")
	game.ball.possession_seconds = game.AI_XI_HARD_FIRST_TOUCH_READ + 0.01
	assert(game._ai_xi_tackle_commit_ready(presser, carrier, false),
		"Hard must still make a legal tackle after observing the touch")
	# Cover may challenge at legal range too, but must use the same read.
	game.ball.possession_seconds = 0.02
	assert(not game._ai_xi_tackle_commit_ready(presser, carrier, true))
	game._set_quick_difficulty("expert")
	game.ball.possession_seconds = game.AI_XI_EXPERT_FIRST_TOUCH_READ - 0.01
	assert(not game._ai_xi_tackle_commit_ready(presser, carrier, false))
	game.ball.possession_seconds = game.AI_XI_EXPERT_FIRST_TOUCH_READ + 0.01
	assert(game._ai_xi_tackle_commit_ready(presser, carrier, false),
		"Expert reads faster than Hard but still cannot act instantly")
	game._set_quick_difficulty("easy")
	game.ball.possession_seconds = 0.02
	assert(game._ai_xi_tackle_commit_ready(presser, carrier, false),
		"Easy keeps its legacy timing")
	print("FOOTBALL_XI_HARD_TACKLE_FIRST_TOUCH_READ_OK hard=0.22 expert=0.12")

	# E still needs two visible plants, but after the second plant the human
	# can drive the exit. Exercise actual Footballer motion rather than
	# asserting a coefficient in isolation. No extra tackle protection.
	_reset_duel(game, carrier, presser, "normal", "far")
	carrier.velocity = Vector2.ZERO
	assert(carrier.start_dribble(Vector2(1.0, 0.76), "feint"))
	assert(carrier._xi_feint_exit_ratio() == 0.0)
	carrier.dribble_burst_seconds = carrier.dribble_duration_seconds * 0.60
	assert(carrier._xi_feint_exit_ratio() == 0.0)
	carrier.dribble_burst_seconds = carrier.dribble_duration_seconds * 0.08
	assert(carrier._xi_feint_exit_ratio() > 0.99)
	var velocity_before_exit: Vector2 = carrier.velocity
	await physics_frame
	carrier.move_human(DT, Vector2.UP, false)
	assert(carrier.velocity.y < velocity_before_exit.y,
		"Human input after the second feint plant must steer the exit")
	assert(game.ball.carrier == carrier and carrier.contact_stun_seconds == 0.0)
	carrier.match_pitch = ChessFootballMath.PITCH_RECT
	assert(carrier._xi_feint_exit_ratio() == 0.0,
		"Legacy 5v5 must not receive XI feint exit")
	carrier.match_pitch = XI
	carrier.dribble_mode = "burst"
	assert(carrier._xi_feint_exit_ratio() == 0.0,
		"XI long touch must retain its historical motion")
	carrier.dribble_mode = "feint"
	carrier.has_ball = false
	assert(carrier._xi_feint_exit_ratio() == 0.0,
		"Feint exit cannot continue without real possession")
	carrier.has_ball = true

	# A moving XI E cut formerly locked steering until the action expired.
	# The first boot still commits; the final boot allows a gradual, bounded
	# exit turn under actual 60 Hz Footballer movement. Never grant a 180 turn.
	_reset_duel(game, carrier, presser, "normal", "far")
	carrier.velocity = Vector2.RIGHT * carrier.base_speed
	assert(carrier.start_dribble(Vector2.RIGHT, "cut"))
	assert(carrier._xi_cut_exit_ratio() == 0.0)
	carrier.dribble_burst_seconds = carrier.dribble_duration_seconds * 0.60
	assert(carrier._xi_cut_exit_ratio() == 0.0)
	await physics_frame
	carrier.move_human(DT, Vector2.UP, false)
	assert(absf(carrier.velocity.y) < 0.001,
		"First cut plant must remain committed despite opposite input")
	carrier.dribble_burst_seconds = carrier.dribble_duration_seconds * 0.04
	assert(carrier._xi_cut_exit_ratio() > 0.99)
	var cut_velocity_before_exit: Vector2 = carrier.velocity
	await physics_frame
	carrier.move_human(DT, Vector2.UP, false)
	assert(carrier.velocity.y < cut_velocity_before_exit.y - 1.0,
		"Late XI cut must obey human exit steering")
	assert(carrier.velocity.x > 0.0,
		"Late cut cannot teleport or instantly rotate backward")
	assert(carrier.velocity.length() <= (
		carrier.base_speed * carrier.DRIBBLE_SPEED_MULTIPLIER *
		carrier.technique_control_multiplier + 1.0
	), "Manual cut exit must not grant extra speed")
	assert(game.ball.carrier == carrier and carrier.contact_stun_seconds == 0.0)
	# No input must keep the committed cut heading instead of inventing a turn.
	carrier.velocity = Vector2.RIGHT * 100.0
	await physics_frame
	carrier.move_human(DT, Vector2.ZERO, false)
	assert(absf(carrier.velocity.y) < 0.001)
	carrier.match_pitch = ChessFootballMath.PITCH_RECT
	assert(carrier._xi_cut_exit_ratio() == 0.0,
		"Legacy 5v5 must keep the original locked cut")
	carrier.match_pitch = XI
	carrier.role = "keeper"
	assert(carrier._xi_cut_exit_ratio() == 0.0,
		"Goalkeepers must retain their old handling")
	carrier.role = "forward"
	carrier.dribble_mode = "feint"
	assert(carrier._xi_cut_exit_ratio() == 0.0)
	carrier.dribble_mode = "burst"
	assert(carrier._xi_cut_exit_ratio() == 0.0,
		"F long touch must remain committed and unchanged")
	carrier.dribble_mode = "cut"
	carrier.has_ball = false
	assert(carrier._xi_cut_exit_ratio() == 0.0,
		"Steering cannot persist after losing possession")
	carrier.has_ball = true
	print("FOOTBALL_XI_CUT_EXIT_STEERING_OK limited_turn=45 first_plant=locked no_speed_buff=1")

	# Preserve a genuine incoming plant and complete the physical lane
	# change early enough to avoid running into a closing defender.
	_reset_duel(game, carrier, presser, "normal", "far")
	carrier.velocity = Vector2.RIGHT * carrier.base_speed
	var cut_lane := Vector2(1.0, -0.76).normalized()
	assert(carrier.start_dribble(cut_lane, "cut"))
	assert(carrier._xi_cut_motion_direction().is_equal_approx(Vector2.RIGHT))
	var origin_before_cut: Vector2 = carrier.global_position
	for tick in range(8):
		await physics_frame
		carrier.move_human(DT, cut_lane, false)
		carrier._process(DT)
	assert(carrier._xi_cut_motion_direction().is_equal_approx(cut_lane))
	assert(carrier.global_position.y < origin_before_cut.y - 3.0)
	assert(carrier.velocity.length() <= carrier.base_speed * carrier.DRIBBLE_SPEED_MULTIPLIER * carrier.technique_control_multiplier + 1.0)
	assert(game.ball.carrier == carrier)
	print("FOOTBALL_XI_CUT_EARLY_LANE_OK plant=true lane=true speed_capped=true")
	
	# A defender partway along a nominally clear diagonal must influence
	# contextual E's choice. Explicit diagonals remain manual.
	_reset_duel(game, carrier, presser, "normal", "far")
	for rival: Footballer in game.teams[1]:
		rival.global_position = XI.position + Vector2(150.0, 150.0)
		rival.velocity = Vector2.ZERO
	carrier.global_position = XI.get_center()
	var upper: Vector2 = Vector2(0.74, -0.67).normalized()
	presser.global_position = carrier.global_position + upper * 60.0
	var chosen: Vector2 = game._xi_contextual_cut_direction(carrier, Vector2.RIGHT)
	assert(chosen.y > 0.0, "Contextual cut must avoid the blocked approach")
	assert(game._xi_contextual_cut_direction(carrier, upper).is_equal_approx(upper),
		"Explicit diagonal input remains authoritative")
	# Physical body collisions are part of the match tick, not just tackle
	# contacts. Check the real consequence in a committed head-on clash.
	presser.global_position = carrier.global_position + Vector2(35.0, 0.0)
	carrier.velocity = Vector2.RIGHT * 220.0
	presser.velocity = Vector2.LEFT * 180.0
	assert(carrier.start_dribble(Vector2.RIGHT, "cut"))
	carrier.dribble_burst_seconds = carrier.dribble_duration_seconds * 0.50
	var clash: String = game._update_xi_dribble_body_contacts()
	assert(clash == "both_down" and carrier.xi_collision_down_seconds > 0.0)
	assert(presser.xi_collision_down_seconds > 0.0 and game.ball.carrier == null)
	print("FOOTBALL_XI_CUT_CORRIDOR_OK manual=true real_body_clash=true")

	print("FOOTBALL_XI_LIVE_DRIBBLE_DUELS " + JSON.stringify({
		"mode": "isolated_deterministic_60hz_real_godot_physics_not_live_matches",
		"scenarios": rows.size(),
		"frames_per_scenario": FRAMES,
		"matrix": matrix,
		"outcome_counts": outcome_counts,
		"body_summary": body_summary,
		"rows": rows
	}))
	print("FOOTBALL_XI_LIVE_DRIBBLE_DUELS_OK")
	quit(0)


func _reset_duel(
	game: Node, carrier: Footballer, presser: Footballer,
	difficulty: String, distance_id: String
) -> void:
	game._set_quick_difficulty(difficulty)
	game.match_seconds = 0.0
	game.kickoff_active = false
	game.goal_restart_active = false
	game.set_piece_active = false
	game.set_piece_player = null
	game.pending_tackle_player = null
	game.pending_tackle_seconds = 0.0
	game.ai_primary_presser_cache = [null, null]
	game.ai_secondary_presser_cache = [null, null]
	game.ai_xi_defensive_role_owner = null
	game.ai_adaptive_level = 0
	for team in game.teams:
		for actor: Footballer in team:
			actor.global_position = XI.position + Vector2(
				80.0 + float(actor.squad_index) * 60.0,
				90.0 + float(actor.team_id) * 210.0
			)
			actor.velocity = Vector2.ZERO
			actor.tackle_cooldown_seconds = 0.0
			actor.tackle_recovery_seconds = 0.0
			actor.tackle_active_seconds = 0.0
			actor.tackle_aggressive = false
			actor.action_lock_seconds = 0.0
			actor.dribble_cooldown_seconds = 0.0
			actor.dribble_burst_seconds = 0.0
			actor.contact_stun_seconds = 0.0
			actor.xi_collision_down_seconds = 0.0
			actor.xi_collision_guard_seconds = 0.0
			actor.stamina = actor.STAMINA_MAX
			actor.sprint_exhausted = false
	var center := XI.get_center()
	carrier.global_position = center + Vector2(-200.0, 0.0)
	carrier.velocity = Vector2(200.0, 0.0)
	var offset := (
		Vector2(74.0, -24.0) if distance_id == "close"
		else Vector2(220.0, 52.0)
	)
	presser.global_position = carrier.global_position + offset
	presser.velocity = Vector2(-160.0, 0.0)
	game._select_player(carrier)
	game.ball.attach_to(carrier)
	assert(game._ai_primary_presser(1) == presser)
	assert(game.ball.carrier == carrier and carrier.has_ball)
