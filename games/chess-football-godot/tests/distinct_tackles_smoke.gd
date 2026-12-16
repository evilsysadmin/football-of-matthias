extends SceneTree

# A genuine standalone slide state permits new R2 art later. Today its frames
# must remain byte-identical to canonical tackle, without affecting physics.
const SlideContact = preload("res://scripts/football_slide_contact.gd")

func _initialize() -> void:
	_verify_slide_geometry()
	var packed := load("res://main.tscn") as PackedScene
	assert(packed != null)
	var match_node = packed.instantiate()
	root.add_child(match_node)
	await process_frame
	await process_frame
	match_node.set_process(false)
	match_node.set_physics_process(false)
	var presenter: ChessFootball3DPresenter = match_node.presentation_3d
	for team_id in range(2):
		var player: Footballer = match_node.teams[team_id][1]
		var visual: AnimatedSprite2D = player.visual
		var sprite: AnimatedSprite3D = presenter.player_sprites[player.get_instance_id()]
		for bank in [visual.sprite_frames, sprite.sprite_frames]:
			assert(bank.has_animation(&"tackle") and bank.has_animation(&"slide_tackle"))
			assert(bank.get_frame_count(&"tackle") == 8)
			assert(bank.get_frame_count(&"slide_tackle") == 8)
			assert(bank.get_animation_speed(&"tackle") == bank.get_animation_speed(&"slide_tackle"))
			assert(bank.get_animation_loop(&"tackle") == bank.get_animation_loop(&"slide_tackle"))
			for i in range(8):
				assert(bank.get_frame_texture(&"slide_tackle", i) == bank.get_frame_texture(&"tackle", i))
		player.has_ball = false
		player.sent_off = false
		player.action_lock_seconds = 0.0
		player.tackle_cooldown_seconds = 0.0
		assert(player.start_tackle(false))
		assert(visual.animation == &"tackle")
		assert(is_equal_approx(player.tackle_active_seconds, Footballer.TACKLE_ACTIVE_SECONDS))
		assert(is_equal_approx(player.action_lock_seconds, 0.50))
		presenter.sync_presentation(0.0, "broadcast")
		assert(sprite.animation == &"tackle")
		player.action_lock_seconds = 0.0
		player.tackle_cooldown_seconds = 0.0
		player.tackle_recovery_seconds = 0.0
		assert(player.start_tackle(true))
		assert(visual.animation == &"slide_tackle")
		assert(is_equal_approx(player.tackle_active_seconds, Footballer.SLIDE_TACKLE_ACTIVE_SECONDS))
		assert(is_equal_approx(player.action_lock_seconds, 0.64))
		assert(player.tackle_aggressive_active())
		presenter.sync_presentation(0.0, "broadcast")
		assert(sprite.animation == &"slide_tackle")
		# The new visual state does not redefine cooldown, card or physics rules.
		assert(is_equal_approx(player.tackle_cooldown_seconds, 1.45))
		assert(is_equal_approx(player.tackle_recovery_seconds, 0.68))
	# Isolate the XI actor lifecycle from the legacy visual fixture above.
	var slider: Footballer = match_node.teams[0][1]
	slider.set_process(false)
	slider.match_pitch = FootballMatchFormation.ELEVEN_PITCH_RECT
	slider.has_ball = false
	slider.action_lock_seconds = 0.0
	slider.tackle_cooldown_seconds = 0.0
	slider.contact_stun_seconds = 0.0
	slider.stamina = slider.STAMINA_MAX
	slider.visual.flip_h = true
	slider.velocity = Vector2.LEFT * slider.base_speed
	assert(slider.start_xi_slide(Vector2.RIGHT))
	assert(not slider.visual.flip_h, "Reverse slide must face right before any movement tick")
	assert(slider.xi_tackle_launch_heading == Vector2.RIGHT)
	assert(slider.xi_slide_recovery_active())
	slider._process(slider.XI_SLIDE_ACTIVE_SECONDS + 0.01)
	assert(not slider.xi_slide_motion_active() and slider.xi_slide_recovery_active())
	assert(not slider.visual.flip_h, "Stopped recovery keeps the launch facing")
	var recovery_point: Vector2 = slider.global_position
	slider.move_human(1.0 / 60.0, Vector2.UP, true)
	assert(slider.global_position == recovery_point and slider.velocity == Vector2.ZERO)
	slider.move_ai(1.0 / 60.0, recovery_point + Vector2(100, 0), 1.0)
	assert(slider.global_position == recovery_point and slider.velocity == Vector2.ZERO)
	slider._process(slider.XI_SLIDE_RECOVERY_SECONDS)
	assert(not slider.xi_slide_recovery_active())
	slider.tackle_cooldown_seconds = 0.0
	assert(slider.start_xi_slide(Vector2.LEFT))
	assert(slider.visual.flip_h, "Reverse slide must face left before any movement tick")
	assert(slider.xi_tackle_launch_heading == Vector2.LEFT)
	var paid_stamina: float = slider.stamina
	var paid_cooldown: float = slider.tackle_cooldown_seconds
	slider.cancel_xi_slide()
	assert(not slider.xi_slide_motion_active() and not slider.xi_slide_recovery_active())
	assert(slider.velocity == Vector2.ZERO and slider.xi_tackle_launch_heading == Vector2.ZERO)
	assert(slider.stamina == paid_stamina and slider.tackle_cooldown_seconds == paid_cooldown)
	slider.tackle_cooldown_seconds = 0.0
	# A purely vertical slide cannot choose a meaningful horizontal side.
	assert(slider.start_xi_slide(Vector2.UP))
	assert(slider.visual.flip_h and slider.xi_tackle_launch_heading == Vector2.UP)
	slider.cancel_xi_slide()
	slider.stamina = slider.STAMINA_MAX
	slider.tackle_cooldown_seconds = 0.0
	assert(slider.start_xi_slide(Vector2.RIGHT))
	slider.xi_collision_fall(Vector2.LEFT, 0.65)
	assert(not slider.xi_slide_motion_active() and not slider.xi_slide_recovery_active())
	assert(slider.xi_collision_down_seconds >= 0.65)
	print("FOOTBALL_XI_SLIDE_RECOVERY_OK grounded=true cancel_without_refund=true fall_cancels=true")
	print("football separate standing/slide tackles with canonical fallback: OK")
	quit(0)


func _verify_slide_geometry() -> void:
	var start := Vector2.ZERO
	var finish := Vector2(30, 0)
	# A ball far beyond the actual foot segment cannot be stolen.
	assert(is_inf(SlideContact.first_contact_fraction(start, finish, Vector2(80, 0), Vector2(80, 0), 8.0)))
	# True contact can occur between the two 60 Hz samples.
	var ball_hit := SlideContact.first_contact_fraction(start, finish, Vector2(20, 0), Vector2(20, 0), 5.0)
	var body_hit := SlideContact.first_contact_fraction(start, finish, Vector2(28, 0), Vector2(28, 0), 5.0)
	assert(is_equal_approx(ball_hit, 0.5))
	assert(SlideContact.classify(ball_hit, body_hit) == "ball_first")
	assert(SlideContact.classify(body_hit, ball_hit) == "body_first")
	assert(SlideContact.classify(ball_hit, ball_hit) == "body_first")
	assert(SlideContact.classify(INF, INF) == "none")
	assert(SlideContact.classify(ball_hit, INF) == "ball_first")
	assert(SlideContact.classify(INF, body_hit) == "body_first")
	# Relative motion: a moving target can cross the foot within one tick.
	assert(is_equal_approx(SlideContact.first_contact_fraction(start, finish, Vector2(15, 20), Vector2(15, -20), 5.0), 0.4))
	assert(is_inf(SlideContact.first_contact_fraction(start, finish, Vector2(10, 0), Vector2(40, 0), 5.0)))
	assert(is_inf(SlideContact.first_contact_fraction(start, finish, Vector2(15, 10), Vector2(15, 10), 5.0)))
	assert(SlideContact.first_contact_fraction(start, start, start, start, 5.0) == 0.0)
	assert(is_inf(SlideContact.first_contact_fraction(start, start, Vector2(20, 0), Vector2(20, 0), 5.0)))
	assert(is_inf(SlideContact.first_contact_fraction(start, finish, start, start, -1.0)))
	assert(is_inf(SlideContact.first_contact_fraction(start, finish, Vector2(NAN, 0), start, 5.0)))
	# Horizontal mirror preserves time-of-impact.
	assert(is_equal_approx(SlideContact.first_contact_fraction(-start, -finish, Vector2(-20, 0), Vector2(-20, 0), 5.0), ball_hit))
	print("FOOTBALL_XI_SLIDE_SWEEP_OK ball_first=true body_first=true moving_target=true no_remote_contact=true")
