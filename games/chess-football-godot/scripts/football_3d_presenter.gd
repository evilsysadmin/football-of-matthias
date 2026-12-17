class_name ChessFootball3DPresenter
extends Node3D

const DenseRunBank = preload("res://scripts/football_dense_run_bank.gd")
const KeeperDistributionArt = preload("res://scripts/football_keeper_distribution_art.gd")
const KeeperFootR2 = preload("res://scripts/football_keeper_foot_r2.gd")
const KeeperRecoveryClock = preload("res://scripts/football_keeper_recovery_clock.gd")
const KEEPER_BRIDGE_ANIMATION := &"keeper_dive_bridge"
const KEEPER_RECOVERY_ANIMATION := &"keeper_dive_recovery"
const KEEPER_TRANSITION_ANIMATION := &"keeper_dive_transition"
var _keeper_preparation_pending: Dictionary = {}
var _keeper_preparation_sources: Dictionary = {}
var _keeper_preparation_installed := false
var _keeper_recovery_sources: Dictionary = {}
var _keeper_recovery_pending: Dictionary = {}
var _keeper_recovery_installed := false
var _keeper_recovery_actor_id := 0
var _keeper_recovery_action_serial := -1
var _keeper_roll_approach_actor_id := 0
var _keeper_roll_approach_serial := -1
var _keeper_roll_approach_start := Vector3.ZERO
var _keeper_recovery_cast_suppressed := false
const KEEPER_FOOT_REVIEW_ANIMATION := &"keeper_foot_review"
var _keeper_foot_review_installed := false
var _keeper_foot_r2_requested := false
var _keeper_foot_r2_failed := false
var _keeper_foot_r2_pending: Dictionary = {}
const WORLD_SCALE := ChessFootballMath.PITCH_WORLD_SCALE
const GOAL_POST_HEIGHT := 1.50
# Presentation-only grass runoff beyond the near sideline. The camera now
# includes this area during human throw-ins; keeping the same authored pitch
# shader avoids a dark foreground band with no new draw calls or hitboxes.
const NEAR_TURF_RUNOFF_DEPTH := 4.0
const CAMERA_LERP_SPEED := 3.25
# Ease the *depth and pitch only* back from the near-corner wide shot.
# Horizontal ball tracking keeps its usual pace to follow the cross.
const CAMERA_CORNER_RELEASE_SPEED := 1.80
const CAMERA_CORNER_RELEASE_DEPTH_EPSILON := 0.30
# During the live near-corner cross the goalmouth is near the right edge
# under the default horizontal cap. Give the camera a little more room to
# track that one short transition without altering ordinary broadcast play.
const BROADCAST_X_LIMIT_RATIO := 0.32
const CORNER_CROSS_X_LIMIT_RATIO := 0.39
const CAMERA_FOCUS_SMOOTH_SPEED := 2.65
const CAMERA_LEAD_SMOOTH_SPEED := 2.10
const CAMERA_FOCUS_DEAD_ZONE := 0.42
const SET_PIECE_CAMERA_PAN_SECONDS := 0.38
const SET_PIECE_CAMERA_PAN_DISTANCE := 1.15
# The far-touchline thrower/corner taker can end up under the 105-141px
# event chyron at 1280x720. Aim a little deeper into that far edge while
# the human decides the restart. Do not change the lens, world or hitboxes.
const BROADCAST_BASE_LOOK_Z := -0.85
const FAR_RESTART_LOOK_SHIFT := 2.35
# With broadcast's camera behind the near touchline, its thrower/receiver
# feet can fall below the viewport. The angle needs separate corner/throw-in
# tuning because goalmouth players sit much farther from the taker.
# Leave enough space below the near thrower for the larger selected-player
# ring, not just the feet. Calibrated against 1280x720 actual Godot PNGs.
const NEAR_RESTART_LOOK_SHIFT := 8.3
# Near corners span a long diagonal from the taker to the goalmouth.
# Retreat the same broadcast camera rather than widening its lens: both
# remain readable, with unaltered player scale rules and no cut-off taker.
const NEAR_CORNER_LOOK_SHIFT := 3.85
const NEAR_CORNER_CAMERA_RETREAT := 6.2
# When the near XI corner is framed, keep the end stand in the shot instead
# of parking the entire stadium to one side of a black canvas.
# This is a stage-space camera offset only: no effect on player positions.
const XI_NEAR_CORNER_STADIUM_PAN := 12.0
const BROADCAST_HEIGHT := 9.8
const BROADCAST_DEPTH := 17.8
# XI broadcast is a playable close-follow camera, not an entire-field aerial.
# The previous all-field 1.73/2.25 / 45.5-degree framing made 22 sprites tiny.
# V remains the full-pitch tactical overview; no atlas/physics scaling changes.
const XI_BROADCAST_HEIGHT_SCALE := 1.44
const XI_BROADCAST_DEPTH_SCALE := 1.70
const XI_BROADCAST_FOV := 41.0
# Optional ISS-inspired steeper oblique live view. Keep the same screen axes,
# horizontal follow, restart compositions and camera depth.
const XI_RETRO_HD_HEIGHT_MULTIPLIER := 1.26
const XI_RETRO_HD_EXTRA_FOV := 1.25
# Extra horizontal room on wider screens allows a slightly closer XI lens.
# Keep 16:9 unchanged and retain the safe wide lens for restarts/corner release.
const XI_BROADCAST_WIDE_FOV := 37.5
const XI_BROADCAST_WIDE_ASPECT := 2.10
# During central open play, trade a little empty foreground for larger actors.
# Move back to the proven safe lens before reaching either touchline.
const XI_BROADCAST_CENTER_ZOOM_DEGREES := 3.5
const XI_BROADCAST_FOCUS_LANE_START := 0.36
const XI_BROADCAST_FOCUS_LANE_END := 0.80
# Keep the actual XI goal visible without pushing most of the stadium off
# the opposite edge during a penalty. Mirror for both attacking teams.
const XI_PENALTY_STADIUM_PAN := 11.5
# Dedicated behind-the-kicker 3/4 composition, restricted to a live XI
# penalty. Stage-space only: the simulation still owns every ball/keeper.
const XI_PENALTY_CAMERA_BEHIND := 7.4
const XI_PENALTY_CAMERA_HEIGHT := 8.4
const XI_PENALTY_CAMERA_NEAR_Z := 13.4
const XI_PENALTY_CAMERA_FOV := 38.0
const XI_PENALTY_CAMERA_BLEND_SPEED := 4.5
const XI_BROADCAST_X_LIMIT_RATIO := 0.43
const XI_BROADCAST_VERTICAL_FOLLOW := 0.31
const XI_BROADCAST_VERTICAL_FOLLOW_MIN := -5.2
const XI_BROADCAST_VERTICAL_FOLLOW_MAX := 6.3
# During open play the broadcast near touchline must stay inside the screen
# when the live ball or the selected human enters its final 28% of the pitch.
# Measured from the ACTUAL projected white line, not an arbitrary camera pan.
const XI_BROADCAST_NEAR_GUARD_START := 0.72
const XI_BROADCAST_NEAR_GUARD_FULL := 0.87
const XI_BROADCAST_NEAR_LINE_MARGIN_PX := 48.0
# Keep XI actors legible while the near-corner wide camera includes the taker
# and goalmouth. The ordinary neutral view is about 28% larger on screen.
const XI_NEAR_CORNER_BODY_REFERENCE_RATIO := 0.88
const TACTICAL_HEIGHT := 27.0
const PLAYER_PIXEL_SIZE := 0.0124
const TACTICAL_PLAYER_PIXEL_SIZE := 0.0162
# First measured XI outfield scale step. Keep camera compensation, authored
# frames, keeper glove alignment and every 2D gameplay dimension untouched.
const XI_OUTFIELD_BODY_SCALE := 0.90
const PLAYER_BASE_Y := 0.76
# The approved front/back atlas bodies are about 120px tall. Normalize the
# approved side run to the same perceived height without changing PNG bytes.
const CANONICAL_BODY_HEIGHT_PIXELS := 120.0
# Perspective makes identical world-sized billboards look bigger near the
# camera and smaller far away. Compensate their *projected* size only.
# Keep gameplay coordinates, canonical atlas bytes and shadows unchanged.
const MIN_PERSPECTIVE_BODY_SCALE := 0.45
const MAX_PERSPECTIVE_BODY_SCALE := 1.80
# Diagonal artwork has broader shoulders but comparable body height.
# The canonical scale already equalizes each view to 120px; a second vertical
# multiplier made *every* diagonal smaller than front/back and side.
# Correct the width only. Do not modify any approved PNG.
const DIAGONAL_WIDTH_COMPENSATION := 0.91
# The lateral ball carrier uses an 8-frame carry atlas, while diagonal
# running uses V3's 12-pose atlas. The older view correction (0.91) and
# V3 trim stack: the former 0.86 left XI diagonals only 78% of their
# authored width, making them look undersized beside the same-depth side
# carrier. Ease ONLY the extra V3 trim to 0.92 (net 0.8372), preserving
# slight torso perspective without changing height, foot anchor, atlas,
# keepers, fallback V2, legacy 5v5 or match physics.
const XI_V3_DIAGONAL_WIDTH_TRIM := 0.92
const PLAYER_RUN_BOB := 0.050
const PLAYER_SPRINT_BOB := 0.072
# The approved keeper frames do move, but many poses are only a few pixels
# apart at broadcast zoom. Make the real stride readable using a modest
# diegetic lean/sway/weight transfer; do not change canonical raster anatomy.
const KEEPER_STRIDE_EXTRA_SWAY := 0.095
const KEEPER_STRIDE_EXTRA_BOB := 0.035
const KEEPER_STRIDE_EXTRA_LEAN_DEGREES := 13.0
# XI penalty keeper: only a visual ready posture, never a new save radius.
# Ease it out when the shot leaves the foot, so the 3/4 camera never pops.
const XI_PENALTY_KEEPER_GUARD_BLEND_SPEED := 4.0
const XI_PENALTY_KEEPER_GUARD_WIDTH := 1.06
const XI_PENALTY_KEEPER_GUARD_HEIGHT := 0.94
const XI_PENALTY_KEEPER_GUARD_LEAN_DEGREES := 5.0
const STAMINA_BAR_WIDTH := 0.76
const STAMINA_BAR_DEPTH := 0.10
const STAMINA_BAR_Z := 0.62
# Keeper-only visual grip. No changes to ball authority/collision.
# Secure at chest level; previous hip-height hold made the keeper look
# as though he was carrying a loose ball in front of the shorts.
const KEEPER_CATCH_HEIGHT := 1.25
const KEEPER_CATCH_FRONT := 0.48
const KEEPER_CATCH_SIDE := 0.12
# The gloves first reach wide, then cup the ball during the existing catch blend.
# No visual catch may start more than an arm's reach from the keeper.
const KEEPER_CATCH_START_REACH := 0.32
const KEEPER_CATCH_OPEN_HAND_SPAN := 0.29
const KEEPER_CATCH_CLOSED_HAND_SPAN := 0.188
const KEEPER_CATCH_BLEND_SECONDS := 0.18
# Provisional normalized catch-sheet grip landmark, pending pixel review of
# the exact R2 art. Unlike the legacy world offset it follows the visible quad.
const XI_KEEPER_GRIP_UV := Vector2(0.5, 0.40)
const XI_KEEPER_GRIP_CLEARANCE := 0.025
# R2 goalkeepers should finish the real save/dive before their catch sheet
# starts. This is only the visual offset of the already-captured ball.
const XI_KEEPER_SAVE_BALL_REACH := 0.20
# Keep the established visual spin rate, but roll around the axis
# perpendicular to the ball's actual 2D travel on the X/Z pitch plane.
# This changes no movement, velocity, 2D authority, collisions or ball art.
const BALL_VISUAL_SPIN_PER_PIXEL := 0.004
# XI only: presentation-space calibration, never the 2D collision radius.
const XI_BALL_VISUAL_RADIUS := ChessFootballMath.XI_BALL_WORLD_RADIUS
const XI_BALL_SHADOW_RADIUS := XI_BALL_VISUAL_RADIUS * (0.082 / 0.12)
const LEGACY_BALL_VISUAL_RADIUS := 0.16
const BALL_VISUAL_GROUND_CLEARANCE := ChessFootballMath.BALL_GROUND_CLEARANCE

# Experimental position-only replay capture. Never owns live match state.
const XI_REPLAY_SAMPLE_INTERVAL := 1.0 / 15.0
const XI_REPLAY_WINDOW_SECONDS := 4.0
const XI_REPLAY_MAX_SAMPLES := 61
var _xi_replay_rolling: Array[Dictionary] = []
var _xi_replay_last_goal: Array[Dictionary] = []
var _xi_replay_clock: float = 0.0
var _xi_replay_sample_clock: float = 0.0
var _xi_replay_goal_latched: bool = false

var match_node: Node
var camera: Camera3D
var player_nodes: Dictionary = {}
var player_sprites: Dictionary = {}
# Stable children of each player proxy, created together and never swapped
# by atlas installation. Avoid six NodePath traversals per actor/tick.
enum GroundPart { SHADOW, ACTIVE, RECEIVER, STAMINA_BACK, STAMINA_FILL }
var player_ground_parts: Dictionary = {}
# 11v11-only QuadMesh bodies fed by the canonical AnimatedSprite3D frames.
# Legacy 5v5 continues to render AnimatedSprite3D directly.
var xi_raster_meshes: Dictionary = {}
# Temporary XI fallback until exact optional WebP sheets verify.
var xi_actor_models: Dictionary = {}
# All XI athletes (including when optional R2 is unavailable) must use
# their canonical local raster. No geometric proxy on the playing field.
var player_run_views: Dictionary = {}
var player_run_mirrors: Dictionary = {}
# Keeper run/action poses tick independently in the visible 3D runtime.
# Hidden authoritative 2D AnimatedSprite2D nodes are not a reliable clock.
var keeper_visual_phases: Dictionary = {}
var keeper_visual_names: Dictionary = {}
var penalty_keeper_guard_blends: Dictionary = {}
# Outfield actors also need a visible 3D clock. The hidden 2D sprites can
# remain on a stale frame in the Web runtime while match physics continues.
var outfield_visual_phases: Dictionary = {}
var outfield_visual_names: Dictionary = {}
var body_scale_cache: Dictionary = {}
# Lighting is already disabled for billboards. The remaining brightness jump
# comes from shadows baked differently into the authored view families.
var tone_gain_cache: Dictionary = {}
# Keep the 96 shared Dense rear source cells on the CPU. Painting one jersey
# number per player must not read the same WebGL texture back from the GPU.
var rear_shirt_source_image_cache: Dictionary = {}
# Where a shirt number goes on each rear frame, keyed by source frame, digits
# and club. The frame itself is never copied: the number is the detail layer
# of the same material, so mirroring the body does not mirror the digits.
var rear_number_placements: Dictionary = {}
# One texture per digits/ink/size, shared by every frame and player using it.
var rear_number_textures: Dictionary = {}
var _blank_number_texture: ImageTexture = null
const NUMBER_CANVAS := Vector2i(128, 144)
const XI_PIXEL_ALPHA_SCISSOR := 0.02
const XI_PAINTED_ALPHA_SCISSOR := 0.40
const SHIRT_DIGITS := {
	"0": "111101101101111",
	"1": "010110010010111",
	"2": "111001111100111",
	"3": "111001111001111",
	"4": "101101111001001",
	"5": "111100111001111",
	"6": "111100111101111",
	"7": "111001010010010",
	"8": "111101111101111",
	"9": "111101111001111",
}
var ball_node: MeshInstance3D
var ball_shadow: MeshInstance3D
var keeper_catch_rigs: Dictionary = {}
# A keeper switches only after all eight verified CDN frames arrive.
var _keeper_catch_r2_loaded: Dictionary = {}
var _keeper_catch_r2_pending: Dictionary = {}
var _throw_in_r2_loaded: Dictionary = {}
var _throw_in_r2_pending: Dictionary = {}
var _throw_seen_release_serial: int = 0
var _throw_follow_key: int = 0
var _throw_follow_remaining: float = 0.0
var _keeper_dive_r2_requested: Dictionary = {}
var _keeper_dive_r2_pending: Dictionary = {}
var _keeper_dive_r2_failed := false
var _keeper_dive_r2_installed := false
# Native review injection only: empty in shipped matches. No live manifest admission.
var _keeper_roll_review_grips: Dictionary = {}
var _keeper_roll_review_start := Vector3.ZERO
# A successful R2 idle replacement is atomic for its entire actor family.
# Legacy one-frame front responses must not overwrite animated frame zero.
var _animated_idle_r2_loaded: Dictionary = {}
# v2 run replaces only outfield locomotion after every pose verifies.
var _run_v2_r2_loaded: Dictionary = {}
# V3 supersedes V2 only after its entire 12x5 sheet verifies for each club.
var _run_v3_r2_loaded: Dictionary = {}
# Higher-density optical-flow sheets are opt-in only after public R2 QA.
var _motion_v4_loaded: Dictionary = {}
# Exact two-team V5 art is optional. No GPU work/requests before operator
# publishes and enables the SHA-pinned manifest.
var _hero_v5_loaded: Dictionary = {}
# Authored action replacement becomes active per-club only after full verification.
var _pass_shoot_r2_loaded: Dictionary = {}
var _dense_live_outfield_installed := false
var _dense_broadcast_size_mix: float = 0.0
# Both SHA-pinned 16-pose Dense pass sheets first show the extended
# striking leg at index 7 (zero-based). The ball release is immediate.
const DENSE_PASS_CONTACT_FRAME := 7
# A short pass is a quick strike, not a full 0.58–0.80s leg swing.
# Keep the simulation's action lock separate from the visible gesture.
const DENSE_PASS_VISIBLE_SECONDS := Footballer.XI_PASS_PLANT_SECONDS
# Reviewed against the exact pinned Dense shoot sheets: each club has
# its own first extended striking-leg pose. Do not assume pass timing.
const DENSE_SHOT_CONTACT_FRAMES := [7, 10]
const DENSE_SHOT_VISIBLE_SECONDS := 0.32
var _dense_kick_loaded: Dictionary = {}
var _dense_kick_pending: Dictionary = {}
var _dense_diagonal_loaded: Dictionary = {}
# Verified side-view carrier animations. Never alter the 2D ball or physics.
var _carry_dribble_r2_loaded: Dictionary = {}
# Independent v2 action sheet state: one verified replacement per club/action.
var _action_poses_r2_loaded: Dictionary = {}
var _contact_shadow_material: ShaderMaterial
var keeper_catch_carrier_id: int = 0
var keeper_catch_origin: Vector3 = Vector3.ZERO
var _keeper_catch_actor_stage := Vector3.ZERO
var keeper_catch_elapsed: float = 0.0
var penalty_aim_marker: MeshInstance3D
var field_width: float
var field_depth: float
var smoothed_focus_x: float = 0.0
var smoothed_lead_x: float = 0.0
var smoothed_restart_look_z: float = BROADCAST_BASE_LOOK_Z
var last_camera_mode: String = "broadcast"
# Keep the aerial-to-broadcast transition distinct from a genuine corner
# recovery until the interpolating camera has cleared its aerial depth.
var xi_returning_from_tactical: bool = false
var penalty_camera_mix: float = 0.0
var penalty_camera_position: Vector3 = Vector3.ZERO
var penalty_camera_target: Vector3 = Vector3.ZERO
# Keep the static sponsor signs as the source of truth outside a real goal.
var ad_default_messages: Array[String] = []
var ad_default_accents: Array[Color] = []
var ad_last_goal_team: int = -1
# Visual-only grandstand celebration. Resting transforms are captured once.
var xi_crowd_bodies: MultiMesh
var xi_crowd_heads: MultiMesh
var xi_crowd_body_rest: Array[Transform3D] = []
var xi_crowd_head_rest: Array[Transform3D] = []
var xi_crowd_reacting_team: int = -1
var xi_crowd_reaction_phase: int = -1

func _request_animated_idle_from_r2() -> void:
	if not OS.has_feature("web"):
		return
	# Exactly three requests per presenter, never one request per footballer.
	for kind in ChessFootballIdleR2.KINDS:
		var meta := ChessFootballIdleR2.sheet_meta(kind)
		if meta.is_empty():
			continue
		var loader := ChessFootballR2AtlasLoader.new()
		loader.name = "AnimatedIdleR2_" + kind
		add_child(loader)
		loader.atlas_ready.connect(_on_animated_idle_ready.bind(kind))
		loader.start(meta, ChessFootballIdleR2.TRUSTED_ROOT)


func _on_animated_idle_ready(image: Image, kind: String) -> void:
	var textures := ChessFootballIdleR2.frames_from_image(image, kind)
	if textures.size() != ChessFootballIdleR2.FRAME_COUNT * ChessFootballIdleR2.ROW_COUNT:
		return
	var away_keeper_textures: Array[Texture2D] = []
	if kind == "keeper":
		away_keeper_textures = ChessFootballIdleR2.frames_from_image(image, kind, true)
		if away_keeper_textures.size() != textures.size():
			return
	_apply_animated_idle_frames(kind, textures, away_keeper_textures)
	# Keepers have no v2 run sheet: a verified 5-view keeper idle sheet
	# already supplies a valid raster body and can replace the fallback sculpt.
	if kind == "keeper" and _animated_idle_r2_loaded.has("keeper"):
		for team in match_node.teams:
			for player in team:
				if player.role != "keeper":
					continue
				var key: int = player.get_instance_id()
				var model_proxy := xi_actor_models.get(key) as Node3D
				var raster := xi_raster_meshes.get(key) as MeshInstance3D
				if model_proxy != null and raster != null:
					model_proxy.hide()
					raster.show()


func _apply_animated_idle_frames(
	kind: String, textures: Array[Texture2D], away_keeper_textures: Array[Texture2D]
) -> void:
	if kind not in ChessFootballIdleR2.KINDS:
		return
	if textures.size() != ChessFootballIdleR2.FRAME_COUNT * ChessFootballIdleR2.ROW_COUNT:
		return
	if kind == "keeper" and away_keeper_textures.size() != textures.size():
		return
	var targets: Array[AnimatedSprite3D] = []
	var teams: Array[int] = []
	for team in match_node.teams:
		for player in team:
			var player_kind := "keeper" if player.role == "keeper" else (
				"fc_matthias" if player.team_id == 0 else "real_enroque"
			)
			if player_kind != kind:
				continue
			var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
			if sprite == null:
				return
			var bank := sprite.sprite_frames
			for anim in ChessFootballIdleR2.IDLE_ANIMATIONS:
				var name := StringName(anim)
				if not bank.has_animation(name) or bank.get_frame_count(name) not in [1, 8]:
					return
			targets.append(sprite)
			teams.append(int(player.team_id))
	if targets.is_empty():
		return
	for index in range(targets.size()):
		var bank := targets[index].sprite_frames
		var chosen: Array[Texture2D] = (
			away_keeper_textures if kind == "keeper" and teams[index] == 1 else textures
		)
		for row in range(ChessFootballIdleR2.IDLE_ANIMATIONS.size()):
			var name := StringName(ChessFootballIdleR2.IDLE_ANIMATIONS[row])
			if name == &"idle_front" and _hero_v5_loaded.has("%d:locomotion" % teams[index]):
				continue
			bank.clear(name)
			bank.set_animation_speed(name, 7.0)
			bank.set_animation_loop(name, true)
			for frame_id in range(ChessFootballIdleR2.FRAME_COUNT):
				bank.add_frame(name, chosen[row * ChessFootballIdleR2.FRAME_COUNT + frame_id])
	_animated_idle_r2_loaded[kind] = true
	# The 8-frame breathing silhouettes replace the previous idle source.
	# Discard only derived display-size references, never actor/game state.
	body_scale_cache.clear()
	tone_gain_cache.clear()


func _request_idle_front_from_r2() -> void:
	# Legacy shared-CDN still appears in optional metadata for offline
	# compatibility tests, but it is not a live dependency: the approved
	# local idle frame and independently verified animated-idle R2 suffice.
	# Never issue the old DNS request when disabled, even in Web CI.
	if not OS.has_feature("web"):
		return
	var meta: Dictionary = ChessFootballSpriteBank.optional_idle_meta()
	if meta.get("enabled") != true:
		return
	var loader := ChessFootballR2AtlasLoader.new()
	loader.name = "OptionalIdleFrontR2"
	add_child(loader)
	loader.atlas_ready.connect(_on_idle_front_atlas_ready)
	loader.start(meta)


func _on_idle_front_atlas_ready(image: Image) -> void:
	var textures := ChessFootballSpriteBank.idle_front_textures_from_image(image)
	if textures.size() == 4:
		_apply_idle_front_textures(textures)


func _apply_idle_front_textures(textures: Array[Texture2D]) -> void:
	# The third sheet cell is the yellow keeper; the fourth texture is the
	# derived teal away variant. Neither alters the canonical move frames.
	if textures.size() != 4:
		return
	for team in match_node.teams:
		for player in team:
			var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
			if sprite == null:
				continue
			var frames := sprite.sprite_frames
			if not frames.has_animation(&"idle_front"):
				continue
			var player_kind := "keeper" if player.role == "keeper" else (
				"fc_matthias" if player.team_id == 0 else "real_enroque"
			)
			if bool(_animated_idle_r2_loaded.get(player_kind, false)) or (
				player.role != "keeper" and _hero_v5_loaded.has("%d:locomotion" % player.team_id)
			):
				continue
			var index: int = 2 + int(player.team_id) if player.role == "keeper" else int(player.team_id)
			frames.set_frame(&"idle_front", 0, textures[index])
	# A late successful optional sheet invalidates any cached tonal correction.
	tone_gain_cache.clear()


# Staged activation: metadata remains disabled until Infra has publicly
# accredited both R2 sheets and exact byte/CORS parity.
# Both user-uploaded 12-pose atlases have fixed URLs, checksums and dimensions.
# V2 remains active if the v3 HTTP request, SHA/CORS or frame check fails.
func _request_run_v3_from_r2() -> void:
	if not OS.has_feature("web") or match_node.match_team_size != 11:
		return
	for team_id in range(2):
		var meta := ChessFootballRunV3R2.sheet_meta(team_id)
		if meta.is_empty():
			continue
		var loader := ChessFootballR2AtlasLoader.new()
		loader.name = "RunV3R2_%d" % team_id
		add_child(loader)
		loader.atlas_ready.connect(_on_run_v3_ready.bind(team_id))
		loader.start(meta, ChessFootballRunV3R2.TRUSTED_ROOT)


func _on_run_v3_ready(image: Image, team_id: int) -> void:
	_apply_verified_run_v3(ChessFootballRunV3R2.frames_from_image(image), team_id)


func _apply_verified_run_v3(textures: Array[Texture2D], team_id: int) -> void:
	if team_id not in [0, 1] or _run_v3_r2_loaded.has(team_id) or _motion_v4_loaded.has("%d:run" % team_id) or _hero_v5_loaded.has("%d:locomotion" % team_id):
		return
	if textures.size() != ChessFootballRunV3R2.ROWS * ChessFootballRunV3R2.COLUMNS:
		return
	var targets: Array[AnimatedSprite3D] = []
	# Validate all actors and both animation families BEFORE mutating any.
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if sprite == null or sprite.sprite_frames == null:
			return
		for row_name in ChessFootballRunV3R2.ANIMATIONS:
			for base in ["run", "sprint"]:
				var animation := StringName(row_name.replace("run", base))
				if not sprite.sprite_frames.has_animation(animation):
					return
				if sprite.sprite_frames.get_frame_count(animation) != ChessFootballRunV2R2.COLUMNS:
					return
		targets.append(sprite)
	if targets.size() != match_node.match_team_size - 1:
		return
	for sprite in targets:
		var frames := sprite.sprite_frames
		for row in range(ChessFootballRunV3R2.ROWS):
			for base in ["run", "sprint"]:
				var name := StringName(ChessFootballRunV3R2.ANIMATIONS[row].replace("run", base))
				var previous_fps := frames.get_animation_speed(name)
				frames.clear(name)
				frames.set_animation_speed(name,
					previous_fps * float(ChessFootballRunV3R2.COLUMNS) / float(ChessFootballRunV2R2.COLUMNS))
				for i in range(ChessFootballRunV3R2.COLUMNS):
					frames.add_frame(name, textures[row * ChessFootballRunV3R2.COLUMNS + i])
		# Preserve the physical gait position when changing the number of
		# poses mid-run. Never restart from frame zero on an async CDN arrival.
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var key: int = player.get_instance_id()
		var driver := player_sprites[key] as AnimatedSprite3D
		if _keeper_locomotion(driver.animation):
			var old_phase: float = float(outfield_visual_phases.get(key, float(driver.frame)))
			var new_phase: float = fposmod(old_phase * float(ChessFootballRunV3R2.COLUMNS) /
				float(ChessFootballRunV2R2.COLUMNS), float(ChessFootballRunV3R2.COLUMNS))
			outfield_visual_phases[key] = new_phase
			driver.frame = int(floorf(new_phase))
		var sculpt := xi_actor_models.get(key) as Node3D
		var quad := xi_raster_meshes.get(key) as MeshInstance3D
		if sculpt != null and quad != null:
			sculpt.hide()
			quad.show()
	_run_v3_r2_loaded[team_id] = true
	# Cached view-height normalization was sampled from the old eight poses.
	# Recompute on the v3 silhouettes or players visibly shrink/grow on swap.
	body_scale_cache.clear()
	tone_gain_cache.clear()


func _request_run_v2_from_r2() -> void:
	if not OS.has_feature("web"):
		return
	# One download per team, NOT per outfield player.
	for team_id in range(2):
		var meta := ChessFootballRunV2R2.sheet_meta(team_id)
		if meta.is_empty():
			continue
		var loader := ChessFootballR2AtlasLoader.new()
		loader.name = "RunV2R2_%d" % team_id
		add_child(loader)
		loader.atlas_ready.connect(_on_run_v2_ready.bind(team_id))
		loader.start(meta, ChessFootballRunV2R2.TRUSTED_ROOT)


func _on_run_v2_ready(image: Image, team_id: int) -> void:
	_apply_verified_run_v2(ChessFootballRunV2R2.frames_from_image(image), team_id)


func _apply_verified_run_v2(textures: Array[Texture2D], team_id: int) -> void:
	if _run_v3_r2_loaded.has(team_id) or _motion_v4_loaded.has("%d:run" % team_id) or _hero_v5_loaded.has("%d:locomotion" % team_id):
		return
	if team_id not in [0, 1] or textures.size() != ChessFootballRunV2R2.COLUMNS * ChessFootballRunV2R2.ROWS:
		return
	var targets: Array[SpriteFrames] = []
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if sprite == null:
			return
		var frames := sprite.sprite_frames
		for base in ["run", "sprint"]:
			for named in ChessFootballRunV2R2.ANIMATIONS:
				var anim := StringName(named.replace("run", base))
				if not frames.has_animation(anim) or frames.get_frame_count(anim) != 8:
					return
		targets.append(frames)
	if targets.is_empty():
		return
	# All-or-nothing change for this club's outfield animations only.
	# Idle, tackles, passes, shots, goalkeepers and the 2D match authority
	# retain their existing assets and phase clocks.
	for frames in targets:
		for row in range(ChessFootballRunV2R2.ROWS):
			for base in ["run", "sprint"]:
				var anim := StringName(ChessFootballRunV2R2.ANIMATIONS[row].replace("run", base))
				for frame_id in range(ChessFootballRunV2R2.COLUMNS):
					frames.set_frame(anim, frame_id, textures[row * ChessFootballRunV2R2.COLUMNS + frame_id])
	_run_v2_r2_loaded[team_id] = true
	# Running silhouettes have changed: a cached scale from the bundled
	# atlas would make otherwise identical XI actors visibly different sizes
	# after the asynchronous WebP replacement. This does not touch physics.
	body_scale_cache.clear()
	# On verified success, switch the entire club from its provisional
	# no-duplicate model to the real 8-frame raster in one visual update.
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var key: int = player.get_instance_id()
		var model_proxy := xi_actor_models.get(key) as Node3D
		var raster := xi_raster_meshes.get(key) as MeshInstance3D
		if model_proxy != null and raster != null:
			model_proxy.hide()
			raster.show()
	tone_gain_cache.clear()


func _request_lateral_run_from_r2() -> void:
	if not OS.has_feature("web"):
		return
	for team_id in range(2):
		var meta := ChessFootballSpriteBank.lateral_run_meta(team_id)
		if meta.is_empty():
			continue
		var loader := ChessFootballR2AtlasLoader.new()
		loader.name = "OptionalLateralRun_%d" % team_id
		add_child(loader)
		loader.atlas_ready.connect(_on_lateral_run_atlas_ready.bind(team_id))
		loader.start(meta)


func _on_lateral_run_atlas_ready(image: Image, team_id: int) -> void:
	var textures := ChessFootballSpriteBank.validated_lateral_run_frames(image, team_id)
	_apply_verified_lateral_run(textures, team_id)


func _apply_verified_lateral_run(textures: Array[Texture2D], team_id: int) -> void:
	# An older v1 request may complete after the v2 atlas. It must not
	# overwrite the newly validated running frames.
	if _run_v2_r2_loaded.has(team_id) or _run_v3_r2_loaded.has(team_id) or _motion_v4_loaded.has("%d:run" % team_id) or _hero_v5_loaded.has("%d:locomotion" % team_id):
		return
	# Keep all original run phases, FPS, action indices and facing animations;
	# switching only the eight side frames cannot change game simulation.
	if textures.size() != 8 or team_id not in [0, 1]:
		return
	var names := [&"idle", &"run", &"sprint", &"pass", &"shoot", &"tackle", &"celebrate"]
	var targets: Array[SpriteFrames] = []
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if sprite == null:
			return
		var frames := sprite.sprite_frames
		for animation in names:
			if not frames.has_animation(animation):
				return
			var expected := 1 if animation == &"idle" else 8
			if frames.get_frame_count(animation) != expected:
				return
		targets.append(frames)
	for frames in targets:
		frames.set_frame(&"idle", 0, textures[0])
		for animation in names:
			if animation == &"idle":
				continue
			if animation == &"tackle" and (
				_tackle_r2_loaded.has("%d:tackle" % team_id)
				or _action_poses_r2_loaded.has("%d:tackle" % team_id)
			):
				continue
			if animation in [&"pass", &"shoot"] and _pass_shoot_r2_loaded.has(team_id):
				continue
			var poses: Array = ChessFootballSpriteBank.CANONICAL_ACTION_POSES.get(String(animation), [])
			for index in range(8):
				var source := index if animation in [&"run", &"sprint"] else int(poses[index])
				frames.set_frame(animation, index, textures[source])
	# Recalculate the side/idle body-height reference on an atomic atlas swap.
	# Keeping the previous reference would cause scale jumps as players turn.
	body_scale_cache.clear()
	tone_gain_cache.clear()


# A single verified 2x8 sheet supplies both actions for one club.
# Never request one image per footballer and never touch match authority.
func _request_pass_shoot_from_r2() -> void:
	if not OS.has_feature("web"):
		return
	for team_id in range(2):
		var meta := ChessFootballPassShootR2.sheet_meta(team_id)
		if meta.is_empty():
			continue
		var loader := ChessFootballR2AtlasLoader.new()
		loader.name = "OptionalPassShootR2_%d" % team_id
		add_child(loader)
		loader.atlas_ready.connect(_on_pass_shoot_ready.bind(team_id))
		loader.start(meta, ChessFootballPassShootR2.TRUSTED_ROOT)


func _on_pass_shoot_ready(image: Image, team_id: int) -> void:
	_apply_verified_pass_shoot_frames(ChessFootballPassShootR2.frames_from_image(image), team_id)


func _apply_verified_pass_shoot_frames(textures: Array[Texture2D], team_id: int) -> void:
	if _motion_v4_loaded.has("%d:pass_shoot" % team_id) or _dense_kick_loaded.has(team_id):
		return
	if team_id not in [0, 1] or textures.size() != 16:
		return
	var targets: Array[SpriteFrames] = []
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if sprite == null:
			return
		var frames := sprite.sprite_frames
		for animation in ChessFootballPassShootR2.ANIMATIONS:
			if not frames.has_animation(animation) or frames.get_frame_count(animation) != 8:
				return
		targets.append(frames)
	if targets.is_empty():
		return
	for frames in targets:
		for row in range(ChessFootballPassShootR2.ROWS):
			var animation: StringName = ChessFootballPassShootR2.ANIMATIONS[row]
			for index in range(ChessFootballPassShootR2.COLUMNS):
				frames.set_frame(animation, index, textures[row * 8 + index])
	_pass_shoot_r2_loaded[team_id] = true
	tone_gain_cache.clear()


# A bounded local console receipt, also in deployed Web builds. No telemetry,
# user identifiers, URL parameters, or changes to the localhost CI bridge.
func _dense_atlas_receipt(team_id: int, family: StringName, state: String, detail: String) -> void:
	if OS.has_feature("web"):
		print("FOOTBALL_ATLAS dense-v1 team=%d family=%s state=%s detail=%s" % [team_id, String(family), state, detail])


func _on_dense_atlas_failed(reason: String, team_id: int, family: StringName) -> void:
	_dense_atlas_receipt(team_id, family, "fallback", reason)


# New immutable kick sheets: two requests per club, atomic installation.
func _request_dense_kicks_from_r2() -> void:
	if not OS.has_feature("web") or match_node.match_team_size != 11:
		return
	for team_id in range(2):
		for action in ChessFootballDenseV1R2.ACTIONS:
			var meta := ChessFootballDenseV1R2.sheet_meta(team_id, action)
			if meta.is_empty():
				_dense_atlas_receipt(team_id, action, "fallback", "metadata_rejected")
				continue
			var loader := ChessFootballR2AtlasLoader.new()
			add_child(loader)
			loader.atlas_ready.connect(_on_dense_kick_ready.bind(team_id, action))
			loader.atlas_failed.connect(_on_dense_atlas_failed.bind(team_id, action))
			_dense_atlas_receipt(team_id, action, "requested", "r2")
			loader.start(meta, ChessFootballDenseV1R2.TRUSTED_ROOT, 30.0)


func _on_dense_kick_ready(image: Image, team_id: int, action: StringName) -> void:
	if team_id not in [0, 1] or action not in ChessFootballDenseV1R2.ACTIONS or _dense_kick_loaded.has(team_id):
		return
	var textures := ChessFootballDenseV1R2.frames_from_image(image)
	if textures.size() != 16:
		_dense_atlas_receipt(team_id, action, "fallback", "frame_validation_rejected")
		return
	_dense_atlas_receipt(team_id, action, "verified", "awaiting_atomic_pair")
	var pending: Dictionary = _dense_kick_pending.get(team_id, {})
	pending[action] = textures
	_dense_kick_pending[team_id] = pending
	if not pending.has(&"pass") or not pending.has(&"shoot"):
		return
	var targets: Array[SpriteFrames] = []
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var driver := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if driver == null or driver.sprite_frames == null:
			_dense_atlas_receipt(team_id, &"pass_shoot", "fallback", "missing_driver")
			return
		for name in ChessFootballDenseV1R2.ACTIONS:
			if not driver.sprite_frames.has_animation(name) or driver.sprite_frames.get_frame_count(name) not in [8, 16]:
				_dense_atlas_receipt(team_id, &"pass_shoot", "fallback", "incompatible_bank")
				return
		targets.append(driver.sprite_frames)
	if targets.size() != match_node.match_team_size - 1:
		_dense_atlas_receipt(team_id, &"pass_shoot", "fallback", "incomplete_team")
		return
	for bank in targets:
		for name in ChessFootballDenseV1R2.ACTIONS:
			var count: int = bank.get_frame_count(name)
			var fps: float = bank.get_animation_speed(name)
			bank.clear(name)
			bank.set_animation_loop(name, false)
			bank.set_animation_speed(name, fps * 16.0 / float(count))
			for texture: Texture2D in pending[name]:
				bank.add_frame(name, texture)
	# SpriteFrames.clear() resets the visible frame. Restore active kicks
	# immediately from their authoritative action clock, not the old
	# eight-pose index. Never restart or prolong a gameplay action.
	for player: Footballer in match_node.teams[team_id]:
		if player.role == "keeper" or player.action_lock_seconds <= 0.0:
			continue
		var id: int = player.get_instance_id()
		var driver: AnimatedSprite3D = player_sprites[id]
		var action_name: StringName = driver.animation
		if action_name not in ChessFootballDenseV1R2.ACTIONS or player.action_visual_duration_seconds <= 0.0:
			continue
		var phase: float = xi_complete_action_phase(
			16, player.action_visual_duration_seconds, player.action_lock_seconds)
		outfield_visual_names[id] = action_name
		outfield_visual_phases[id] = phase
		driver.pause()
		driver.frame = int(phase)
	_dense_kick_loaded[team_id] = true
	_dense_atlas_receipt(team_id, &"pass_shoot", "installed", "16_frames_each")
	_dense_kick_pending.erase(team_id)
	_pass_shoot_r2_loaded[team_id] = true
	tone_gain_cache.clear()
	body_scale_cache.clear()
	if OS.has_feature("web") and _dense_kick_loaded.size() == 2:
		JavaScriptBridge.eval(
			"if (location.hostname === '127.0.0.1' && window.__chessFootballInputProbe === true) window.parent.postMessage({source:'chess-football-godot', type:'ci-dense-kicks-installed', team_size:11, sheets:4}, '*');",
			true
		)


# Download at most one carry/dribble atlas per club, never one per actor.
# The candidate contract stays disabled until public R2/CORS/SHA approval.
func _request_carry_dribble_from_r2() -> void:
	if not OS.has_feature("web"):
		return
	for team_id in range(2):
		var meta := ChessFootballCarryDribbleR2.sheet_meta(team_id)
		if meta.is_empty():
			continue
		var loader := ChessFootballR2AtlasLoader.new()
		loader.name = "OptionalCarryDribbleR2_%d" % team_id
		add_child(loader)
		loader.atlas_ready.connect(_on_carry_dribble_ready.bind(team_id))
		loader.start(meta, ChessFootballCarryDribbleR2.TRUSTED_ROOT)


func _on_carry_dribble_ready(image: Image, team_id: int) -> void:
	_apply_verified_carry_dribble_frames(
		ChessFootballCarryDribbleR2.frames_from_image(image), team_id
	)


func _apply_verified_carry_dribble_frames(textures: Array[Texture2D], team_id: int) -> void:
	if _motion_v4_loaded.has("%d:carry_dribble" % team_id):
		return
	if team_id not in [0, 1] or textures.size() != 16:
		return
	var targets: Array[SpriteFrames] = []
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if sprite == null:
			return
		var frames := sprite.sprite_frames
		for animation in ChessFootballCarryDribbleR2.ANIMATIONS:
			if frames.has_animation(animation):
				return
		targets.append(frames)
	if targets.is_empty():
		return
	# All 10 outfield SpriteFrames receive all 16 verified poses or none.
	for frames in targets:
		for row in range(ChessFootballCarryDribbleR2.ROWS):
			var name: StringName = ChessFootballCarryDribbleR2.ANIMATIONS[row]
			frames.add_animation(name)
			frames.set_animation_speed(name, 12.0 if row == 0 else 36.0)
			frames.set_animation_loop(name, row == 0)
			for frame_id in range(ChessFootballCarryDribbleR2.COLUMNS):
				frames.add_frame(name, textures[row * 8 + frame_id])
	_carry_dribble_r2_loaded[team_id] = true
	# Carrier source art has its OWN silhouette envelope, independent of v3
	# side running. Clear any cached reference from before the async swap.
	body_scale_cache.clear()
	tone_gain_cache.clear()


# Optional v4 animation density. The published manifest remains DISABLED until
# operator-provided R2 WebPs pass real browser SHA/CORS/visual sign-off.
# Keep the existing certified v1/v2/v3 animation if one v4 sheet fails.
func _request_motion_v4_from_r2() -> void:
	if not OS.has_feature("web") or match_node.match_team_size != 11:
		return
	for team_id in range(2):
		for family in ChessFootballMotionV4R2.FAMILIES:
			var meta := ChessFootballMotionV4R2.sheet_meta(team_id, family)
			if meta.is_empty():
				continue
			var loader := ChessFootballR2AtlasLoader.new()
			loader.name = "MotionV4_%d_%s" % [team_id, family]
			add_child(loader)
			loader.atlas_ready.connect(_on_motion_v4_ready.bind(team_id, family))
			loader.start(meta, ChessFootballMotionV4R2.TRUSTED_ROOT)


func _on_motion_v4_ready(image: Image, team_id: int, family: String) -> void:
	var textures := ChessFootballMotionV4R2.frames_from_image(image, family)
	if family == "run":
		_apply_motion_v4_run(textures, team_id)
	elif family == "carry_dribble":
		_apply_motion_v4_carry_dribble(textures, team_id)
	elif family == "pass_shoot":
		_apply_motion_v4_pass_shoot(textures, team_id)


func _apply_motion_v4_run(textures: Array[Texture2D], team_id: int) -> void:
	var key := "%d:run" % team_id
	if team_id not in [0, 1] or _motion_v4_loaded.has(key) or _hero_v5_loaded.has("%d:locomotion" % team_id) or textures.size() != 120:
		return
	var targets: Array[AnimatedSprite3D] = []
	var previous_count := 0
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if sprite == null or sprite.sprite_frames == null:
			return
		var bank := sprite.sprite_frames
		for row_name in ChessFootballRunV3R2.ANIMATIONS:
			for base in ["run", "sprint"]:
				var name := StringName(row_name.replace("run", base))
				if not bank.has_animation(name) or bank.get_frame_count(name) not in [8, 12]:
					return
		var count: int = bank.get_frame_count(&"run")
		if previous_count > 0 and count != previous_count:
			return
		previous_count = count
		targets.append(sprite)
	if targets.size() != match_node.match_team_size - 1:
		return
	for sprite in targets:
		var bank := sprite.sprite_frames
		for row in range(5):
			for base in ["run", "sprint"]:
				var name := StringName(ChessFootballRunV3R2.ANIMATIONS[row].replace("run", base))
				var old_fps: float = bank.get_animation_speed(name)
				bank.clear(name)
				bank.set_animation_speed(name, old_fps * 24.0 / float(previous_count))
				for i in range(24):
					bank.add_frame(name, textures[row * 24 + i])
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var id: int = player.get_instance_id()
		var driver := player_sprites[id] as AnimatedSprite3D
		if _keeper_locomotion(driver.animation):
			var old_phase: float = float(outfield_visual_phases.get(id, float(driver.frame)))
			var new_phase: float = fposmod(old_phase * 24.0 / float(previous_count), 24.0)
			outfield_visual_phases[id] = new_phase
			driver.frame = int(floorf(new_phase))
		var sculpt := xi_actor_models.get(id) as Node3D
		var quad := xi_raster_meshes.get(id) as MeshInstance3D
		if sculpt != null and quad != null:
			sculpt.hide()
			quad.show()
	_motion_v4_loaded[key] = true
	body_scale_cache.clear()
	tone_gain_cache.clear()


func _apply_motion_v4_pass_shoot(textures: Array[Texture2D], team_id: int) -> void:
	var key := "%d:pass_shoot" % team_id
	if team_id not in [0, 1] or _motion_v4_loaded.has(key) or _dense_kick_loaded.has(team_id) or textures.size() != 32:
		return
	var targets: Array[SpriteFrames] = []
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if sprite == null or sprite.sprite_frames == null:
			return
		var bank := sprite.sprite_frames
		for action in ChessFootballPassShootR2.ANIMATIONS:
			if not bank.has_animation(action) or bank.get_frame_count(action) != 8:
				return
		targets.append(bank)
	if targets.size() != match_node.match_team_size - 1:
		return
	for bank in targets:
		for row in range(2):
			var name: StringName = ChessFootballPassShootR2.ANIMATIONS[row]
			var fps: float = bank.get_animation_speed(name)
			var looping: bool = bank.get_animation_loop(name)
			bank.clear(name)
			bank.set_animation_speed(name, fps * 2.0)
			bank.set_animation_loop(name, looping)
			for i in range(16):
				bank.add_frame(name, textures[row * 16 + i])
	_motion_v4_loaded[key] = true
	tone_gain_cache.clear()


func _apply_motion_v4_carry_dribble(textures: Array[Texture2D], team_id: int) -> void:
	var key := "%d:carry_dribble" % team_id
	if team_id not in [0, 1] or _motion_v4_loaded.has(key) or textures.size() != 32:
		return
	var targets: Array[SpriteFrames] = []
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if sprite == null or sprite.sprite_frames == null:
			return
		var bank := sprite.sprite_frames
		var has_carry: bool = bank.has_animation(&"carry")
		var has_dribble: bool = bank.has_animation(&"dribble")
		if has_carry != has_dribble:
			return
		if has_carry and (bank.get_frame_count(&"carry") != 8 or bank.get_frame_count(&"dribble") != 8):
			return
		targets.append(bank)
	if targets.size() != match_node.match_team_size - 1:
		return
	for bank in targets:
		for row in range(2):
			var name: StringName = ChessFootballCarryDribbleR2.ANIMATIONS[row]
			var old_fps: float = bank.get_animation_speed(name) if bank.has_animation(name) else (12.0 if row == 0 else 36.0)
			if not bank.has_animation(name):
				bank.add_animation(name)
			bank.clear(name)
			bank.set_animation_speed(name, old_fps * 2.0)
			bank.set_animation_loop(name, row == 0)
			for i in range(16):
				bank.add_frame(name, textures[row * 16 + i])
	_motion_v4_loaded[key] = true
	body_scale_cache.clear()
	tone_gain_cache.clear()


# V5 artwork is an independent per-family/club, SHA-locked candidate.
# The attached ball remains Godot-authoritative; the WebP masks contain
# only the player silhouette, never a second rendered football.
func _request_hero_v5_from_r2() -> void:
	if not OS.has_feature("web") or match_node.match_team_size != 11:
		return
	for team_id in range(2):
		for family in ChessFootballHeroV5R2.FAMILIES:
			if family == "locomotion":
				_dense_atlas_receipt(team_id, &"run_front_diagonal", "pending", "waiting_for_v5_locomotion")
			var meta := ChessFootballHeroV5R2.sheet_meta(team_id, family)
			if OS.has_feature("web"):
				JavaScriptBridge.eval(
					"if (location.hostname === '127.0.0.1' && window.__chessFootballInputProbe === true) console.log('FOOTBALL_HERO_V5_META_%d_%s:%s');" % [
						team_id, family, "missing" if meta.is_empty() else "ready"
					],
					true
				)
			if meta.is_empty():
				if family == "locomotion":
					_dense_atlas_receipt(team_id, &"run_front_diagonal", "fallback", "v5_metadata_rejected")
				continue
			var loader := ChessFootballR2AtlasLoader.new()
			loader.name = "HeroV5_%d_%s" % [team_id, family]
			add_child(loader)
			loader.atlas_ready.connect(_on_hero_v5_ready.bind(team_id, family))
			loader.atlas_failed.connect(_on_hero_v5_failed.bind(team_id, family))
			loader.start(meta, ChessFootballHeroV5R2.TRUSTED_ROOT, 30.0)


func _on_hero_v5_failed(reason: String, team_id: int, family: String) -> void:
	if family == "locomotion":
		_dense_atlas_receipt(team_id, &"run_front_diagonal", "fallback", "v5_" + reason)
	# Keep the detailed CI bridge restricted to localhost.
	if OS.has_feature("web"):
		JavaScriptBridge.eval(
			"if (location.hostname === '127.0.0.1' && window.__chessFootballInputProbe === true) console.warn('FOOTBALL_HERO_V5_FAILED_%d_%s:%s');" % [
				team_id, family, reason
			], true
		)


func _on_hero_v5_ready(image: Image, team_id: int, family: String) -> void:
	var frames := ChessFootballHeroV5R2.frames_from_image(image, family)
	if OS.has_feature("web"):
		JavaScriptBridge.eval(
			"if (location.hostname === '127.0.0.1' && window.__chessFootballInputProbe === true) console.log('FOOTBALL_HERO_V5_FRAMES_%d_%s:%d');" % [
				team_id, family, frames.size()
			], true
		)
	if family == "locomotion":
		_apply_hero_v5_locomotion(frames, team_id)
	elif family == "dribbles":
		_apply_hero_v5_dribbles(frames, team_id)


func _apply_hero_v5_locomotion(textures: Array[Texture2D], team_id: int) -> void:
	var key := "%d:locomotion" % team_id
	if team_id not in [0, 1] or match_node.match_team_size != 11 or _hero_v5_loaded.has(key):
		return
	if textures.size() != 48:
		_dense_atlas_receipt(team_id, &"run_front_diagonal", "fallback", "v5_frame_validation_rejected")
		return
	var targets: Array[AnimatedSprite3D] = []
	var names: Array[StringName] = [&"idle_front", &"run_front", &"sprint_front", &"run_front_diagonal", &"sprint_front_diagonal"]
	var prior_cycles: Dictionary = {}
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if sprite == null or sprite.sprite_frames == null:
			_dense_atlas_receipt(team_id, &"run_front_diagonal", "fallback", "v5_missing_driver")
			return
		for name in names:
			if not sprite.sprite_frames.has_animation(name):
				_dense_atlas_receipt(team_id, &"run_front_diagonal", "fallback", "v5_missing_animation")
				return
			if sprite.sprite_frames.get_frame_count(name) not in [1, 8, 12, 24]:
				_dense_atlas_receipt(team_id, &"run_front_diagonal", "fallback", "v5_unexpected_frame_count")
				return
		# Capture actual counts and fallback frame BEFORE clearing the bank.
		# Async arrivals need not occur in the same order for every view.
		if sprite.animation in names:
			var id: int = player.get_instance_id()
			var count: int = sprite.sprite_frames.get_frame_count(sprite.animation)
			var phase: float = float(outfield_visual_phases.get(id, float(sprite.frame)))
			prior_cycles[id] = fposmod(phase, float(count)) / float(count)
		targets.append(sprite)
	if targets.size() != match_node.match_team_size - 1:
		_dense_atlas_receipt(team_id, &"run_front_diagonal", "fallback", "v5_incomplete_team")
		return
	# Preserve real gait cadence, currently playing phase, and all views not
	# supplied by the new 3-row sheet (side, back, back-diagonal, keepers).
	for sprite in targets:
		var bank := sprite.sprite_frames
		for name in names:
			var old_count := bank.get_frame_count(name)
			var old_fps := bank.get_animation_speed(name)
			var row := 0 if name == &"idle_front" else (
				2 if name in [&"run_front_diagonal", &"sprint_front_diagonal"] else 1
			)
			bank.clear(name)
			bank.set_animation_loop(name, true)
			bank.set_animation_speed(name, 14.0 if row == 0 else old_fps * 16.0 / float(old_count))
			for i in range(16):
				bank.add_frame(name, textures[row * 16 + i])
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var id: int = player.get_instance_id()
		var driver := player_sprites[id] as AnimatedSprite3D
		if prior_cycles.has(id):
			var new_phase: float = float(prior_cycles[id]) * 16.0
			outfield_visual_phases[id] = new_phase
			driver.frame = clampi(int(floorf(new_phase)), 0, 15)
	_hero_v5_loaded[key] = true
	_emit_hero_v5_ci_receipt()
	body_scale_cache.clear()
	tone_gain_cache.clear()
	_request_dense_diagonal_from_r2(team_id)


func _request_dense_diagonal_from_r2(team_id: int) -> void:
	# Chain behind V5: the older loaders can no longer replace this
	# direction, and no additional startup requests compete with V5.
	if not OS.has_feature("web") or match_node.match_team_size != 11:
		return
	var meta := ChessFootballDenseV1R2.sheet_meta(team_id, &"run_front_diagonal")
	if meta.is_empty():
		_dense_atlas_receipt(team_id, &"run_front_diagonal", "fallback", "metadata_rejected")
		return
	var loader := ChessFootballR2AtlasLoader.new()
	add_child(loader)
	loader.atlas_ready.connect(_on_dense_diagonal_ready.bind(team_id))
	loader.atlas_failed.connect(_on_dense_atlas_failed.bind(team_id, &"run_front_diagonal"))
	_dense_atlas_receipt(team_id, &"run_front_diagonal", "requested", "r2")
	loader.start(meta, ChessFootballDenseV1R2.TRUSTED_ROOT, 30.0)


func _on_dense_diagonal_ready(image: Image, team_id: int) -> void:
	if team_id not in [0, 1] or match_node.match_team_size != 11 or _dense_diagonal_loaded.has(team_id):
		return
	if not _hero_v5_loaded.has("%d:locomotion" % team_id):
		return
	var textures := ChessFootballDenseV1R2.frames_from_image(image, 24)
	if textures.size() != 24:
		_dense_atlas_receipt(team_id, &"run_front_diagonal", "fallback", "frame_validation_rejected")
		return
	_dense_atlas_receipt(team_id, &"run_front_diagonal", "verified", "24_frames")
	var names: Array[StringName] = [&"run_front_diagonal", &"sprint_front_diagonal"]
	var targets: Array[AnimatedSprite3D] = []
	for athlete: Footballer in match_node.teams[team_id]:
		if athlete.role == "keeper":
			continue
		var driver := player_sprites.get(athlete.get_instance_id()) as AnimatedSprite3D
		if driver == null or driver.sprite_frames == null:
			_dense_atlas_receipt(team_id, &"run_front_diagonal", "fallback", "missing_driver")
			return
		for name in names:
			if not driver.sprite_frames.has_animation(name) or driver.sprite_frames.get_frame_count(name) != 16:
				_dense_atlas_receipt(team_id, &"run_front_diagonal", "fallback", "incompatible_bank")
				return
		targets.append(driver)
	if targets.size() != match_node.match_team_size - 1:
		_dense_atlas_receipt(team_id, &"run_front_diagonal", "fallback", "incomplete_team")
		return
	for athlete: Footballer in match_node.teams[team_id]:
		if athlete.role == "keeper":
			continue
		var id: int = athlete.get_instance_id()
		var driver: AnimatedSprite3D = player_sprites[id]
		var bank := driver.sprite_frames
		var active: StringName = driver.animation
		var phase: float = fposmod(float(outfield_visual_phases.get(id, float(driver.frame))), 16.0)
		for name in names:
			var fps: float = bank.get_animation_speed(name)
			bank.clear(name)
			bank.set_animation_loop(name, true)
			bank.set_animation_speed(name, fps * 1.5)
			for texture in textures:
				bank.add_frame(name, texture)
		if active in names:
			outfield_visual_phases[id] = phase * 1.5
			driver.frame = floori(phase * 1.5)
	_dense_diagonal_loaded[team_id] = true
	_dense_atlas_receipt(team_id, &"run_front_diagonal", "installed", "24_run_and_sprint_frames")
	body_scale_cache.clear()
	tone_gain_cache.clear()
	if OS.has_feature("web") and _dense_diagonal_loaded.size() == 2:
		JavaScriptBridge.eval(
			"if (location.hostname === '127.0.0.1' && window.__chessFootballInputProbe === true) window.parent.postMessage({source:'chess-football-godot', type:'ci-dense-diagonal-installed', team_size:11, sheets:2}, '*');",
			true
		)


func _apply_hero_v5_dribbles(textures: Array[Texture2D], team_id: int) -> void:
	var key := "%d:dribbles" % team_id
	if team_id not in [0, 1] or match_node.match_team_size != 11 or _hero_v5_loaded.has(key) or textures.size() != 32:
		return
	var targets: Array[SpriteFrames] = []
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if sprite == null or sprite.sprite_frames == null:
			return
		if sprite.sprite_frames.has_animation(&"hero_feint") or sprite.sprite_frames.has_animation(&"hero_cut"):
			return
		targets.append(sprite.sprite_frames)
	if targets.size() != match_node.match_team_size - 1:
		return
	for bank in targets:
		for row in range(2):
			var name: StringName = &"hero_feint" if row == 0 else &"hero_cut"
			bank.add_animation(name)
			bank.set_animation_loop(name, false)
			# Real action progress, not a free-running FPS timer, chooses
			# its rendered frame at the end of sync_presentation().
			bank.set_animation_speed(name, 64.0)
			for i in range(16):
				bank.add_frame(name, textures[row * 16 + i])
	_hero_v5_loaded[key] = true
	_emit_hero_v5_ci_receipt()
	body_scale_cache.clear()
	tone_gain_cache.clear()


# Real-browser install proof, only for CI's localhost WASM smoke.
# Never send gameplay state or diagnostics to real staging/production.
func _emit_hero_v5_ci_receipt() -> void:
	if not OS.has_feature("web") or match_node.match_team_size != 11:
		return
	var progress: String = JSON.stringify({
		"source": "chess-football-godot",
		"type": "ci-hero-v5-progress", "team_size": 11,
		"installed": _hero_v5_loaded.keys(),
	})
	JavaScriptBridge.eval(
		"if (location.hostname === '127.0.0.1' && window.__chessFootballInputProbe === true) window.parent.postMessage(%s, '*');" % progress,
		true
	)
	if _hero_v5_loaded.size() != 4:
		return
	for team_id in range(2):
		for family in ChessFootballHeroV5R2.FAMILIES:
			if not _hero_v5_loaded.has("%d:%s" % [team_id, family]):
				return
	JavaScriptBridge.eval(
		"if (location.hostname === '127.0.0.1' && window.__chessFootballInputProbe === true) window.parent.postMessage({source:'chess-football-godot', type:'ci-hero-v5-installed', team_size:11, sheets:4}, '*');",
		true
	)


# Native R2 v2 eight-pose action pack, independent of the legacy source-
# sized tackler decoder. A failed fetch/shape/hash leaves local canon intact.
# Localhost-only CI tracing; never publish token, profile or browser state.
func _ci_action_pose_trace(event_name: String, team_id: int, action: StringName, detail: String = "") -> void:
	if not OS.has_feature("web") or match_node.match_team_size != 11:
		return
	var payload := JSON.stringify({
		"event": event_name, "team": team_id, "action": String(action),
		"detail": detail, "installed": _action_poses_r2_loaded.size(),
	})
	JavaScriptBridge.eval(
		"if (location.hostname === '127.0.0.1' && window.__chessFootballInputProbe === true) console.log('FOOTBALL_XI_ACTION_POSE_DIAG ' + JSON.stringify(%s));" % payload,
		true
	)

func _request_action_poses_from_r2() -> void:
	# Old 5v5 remains the canon-only headless fixture.
	if not OS.has_feature("web") or match_node.match_team_size != 11:
		return
	for team_id in range(2):
		for action in ChessFootballActionPosesR2.ACTIVE_ANIMATIONS:
			var meta := ChessFootballActionPosesR2.sheet_meta(team_id, action)
			if meta.is_empty():
				_ci_action_pose_trace("missing_meta", team_id, action)
				continue
			var loader := ChessFootballR2AtlasLoader.new()
			loader.name = "ActionPosesV2_%d_%s" % [team_id, String(action)]
			add_child(loader)
			loader.atlas_ready.connect(_on_action_pose_ready.bind(team_id, action))
			loader.atlas_failed.connect(_on_action_pose_failed.bind(team_id, action))
			_ci_action_pose_trace("request_start", team_id, action)
			# Eight concurrent action sheets share the slow software-WebGL
			# startup with V5. Use the same bounded request allowance.
			loader.start(meta, ChessFootballActionPosesR2.TRUSTED_ROOT, 30.0)


func _on_action_pose_failed(reason: String, team_id: int, action: StringName) -> void:
	_ci_action_pose_trace("loader_failed", team_id, action, reason)


func _on_action_pose_ready(image: Image, team_id: int, action: StringName) -> void:
	var textures: Array[Texture2D] = ChessFootballActionPosesR2.frames_from_image(image, action)
	_ci_action_pose_trace("verified_webp", team_id, action, str(textures.size()))
	_apply_verified_action_pose_frames(textures, team_id, action)


func _apply_verified_action_pose_frames(
	textures: Array[Texture2D], team_id: int, action: StringName
) -> void:
	if team_id not in [0, 1] or action not in ChessFootballActionPosesR2.ACTIVE_ANIMATIONS:
		_ci_action_pose_trace("reject_contract", team_id, action)
		return
	if textures.size() != ChessFootballActionPosesR2.COLUMNS:
		_ci_action_pose_trace("reject_frame_count", team_id, action, str(textures.size()))
		return
	var key := "%d:%s" % [team_id, String(action)]
	if _action_poses_r2_loaded.has(key):
		_ci_action_pose_trace("duplicate", team_id, action)
		return
	var targets: Array[SpriteFrames] = []
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if sprite == null or sprite.sprite_frames == null:
			_ci_action_pose_trace("reject_missing_sprite_bank", team_id, action)
			return
		var bank := sprite.sprite_frames
		if action in [&"tackle", &"slide_tackle"]:
			if not bank.has_animation(action) or bank.get_frame_count(action) != 8:
				_ci_action_pose_trace("reject_tackle_bank_shape", team_id, action)
				return
		elif bank.has_animation(action):
			_ci_action_pose_trace("reject_existing_animation", team_id, action)
			return
		targets.append(bank)
	if targets.size() != match_node.match_team_size - 1:
		_ci_action_pose_trace("reject_target_count", team_id, action, str(targets.size()))
		return
	for bank in targets:
		if action in [&"dribble_cut", &"dribble_burst"]:
			bank.add_animation(action)
			bank.set_animation_speed(action, 36.0 if action == &"dribble_cut" else 30.0)
			bank.set_animation_loop(action, false)
		for i in range(ChessFootballActionPosesR2.COLUMNS):
			if action in [&"tackle", &"slide_tackle"]:
				bank.set_frame(action, i, textures[i])
			else:
				bank.add_frame(action, textures[i])
	_action_poses_r2_loaded[key] = true
	_ci_action_pose_trace("installed", team_id, action)
	# Local, opt-in player-facing diagnostics. Report only the exact set of
	# verified R2 sheets installed in SpriteFrames, not network attempts,
	# gameplay, user identity or telemetry. Only the authenticated staging
	# parent may receive this read-only state; never broadcast to *.
	if match_node.match_team_size == 11 and OS.has_feature("web"):
		var installed: Array[String] = []
		for club_id in range(ChessFootballActionPosesR2.CLUBS.size()):
			for pose in ChessFootballActionPosesR2.ACTIVE_ANIMATIONS:
				var pose_key := "%d:%s" % [club_id, String(pose)]
				if _action_poses_r2_loaded.has(pose_key):
					installed.append(pose_key)
		var receipt: String = JSON.stringify({
			"source": "chess-football-godot",
			"type": "action-poses-status",
			"team_size": 11,
			"expected": 8,
			"installed": installed,
		})
		JavaScriptBridge.eval(
			"if (location.hostname === 'assets.chess-studio.shadowops.dpdns.org' && document.referrer.startsWith('https://staging.football.shadowops.dpdns.org/')) window.parent.postMessage(%s, 'https://staging.football.shadowops.dpdns.org');" % receipt,
			true
		)
	# Explicit CI-only proof from the ACTUAL browser renderer: all four
	# SHA-verified action sheets were installed for both teams, not merely
	# fetched successfully or rendered in native/headless Godot tests.
	# No user telemetry or public probe flag is introduced.
	if match_node.match_team_size == 11 and OS.has_feature("web"):
		var expected_sheets := (
			ChessFootballActionPosesR2.CLUBS.size()
			* ChessFootballActionPosesR2.ACTIVE_ANIMATIONS.size()
		)
		if _action_poses_r2_loaded.size() == expected_sheets:
			var every_sheet_installed := true
			for club_id in range(ChessFootballActionPosesR2.CLUBS.size()):
				for approved_action in ChessFootballActionPosesR2.ACTIVE_ANIMATIONS:
					if not _action_poses_r2_loaded.has(
						"%d:%s" % [club_id, String(approved_action)]
					):
						every_sheet_installed = false
			if every_sheet_installed:
				JavaScriptBridge.eval(
					"if (location.hostname === '127.0.0.1' && window.__chessFootballInputProbe === true) window.parent.postMessage({source:'chess-football-godot', type:'ci-action-poses-installed', team_size:11, sheets:8}, '*');",
					true
				)
	# The new artist poses have their own stable silhouette geometry; clear
	# only derived presenter measurements, not sprite/physics action clocks.
	body_scale_cache.clear()
	tone_gain_cache.clear()


# Four source-sized R2 sheets: standing tackle and slide tackle for each
# club. They are opt-in until the public endpoint, CORS and bytes are proven.
var _tackle_r2_loaded: Dictionary = {}


func _request_tackle_atlases_from_r2() -> void:
	if not OS.has_feature("web"):
		return
	for team_id in range(2):
		for animation in [&"tackle", &"slide_tackle"]:
			var meta := ChessFootballTackleR2.active_entry(team_id, animation)
			if meta.is_empty():
				continue
			var loader := ChessFootballR2AtlasLoader.new()
			loader.name = "OptionalTackle_%d_%s" % [team_id, String(animation)]
			add_child(loader)
			loader.atlas_ready.connect(_on_tackle_atlas_ready.bind(team_id, animation))
			loader.start(meta)


func _on_tackle_atlas_ready(image: Image, team_id: int, animation: StringName) -> void:
	var source := ChessFootballTackleR2.source_entry(team_id, animation)
	var textures := ChessFootballTackleR2.frames_from_image(image, source)
	_apply_verified_tackle_frames(textures, team_id, animation)


func _apply_verified_tackle_frames(
	textures: Array[Texture2D], team_id: int, animation: StringName
) -> void:
	if _action_poses_r2_loaded.has("%d:%s" % [team_id, String(animation)]):
		return
	if textures.size() != 8 or team_id not in [0, 1] or animation not in [&"tackle", &"slide_tackle"]:
		return
	var targets: Array[SpriteFrames] = []
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if sprite == null or not sprite.sprite_frames.has_animation(animation):
			return
		var bank := sprite.sprite_frames
		if bank.get_frame_count(animation) != 8:
			return
		targets.append(bank)
	for bank in targets:
		for index in range(8):
			bank.set_frame(animation, index, textures[index])
	_tackle_r2_loaded["%d:%s" % [team_id, String(animation)]] = true
	# Invalidate only derived tonal calculations. Do not reset running
	# phases, action animation time, kick/slide collision or match score.
	tone_gain_cache.clear()



# Native fixtures use the same paired installer as the verified Web loader.
func install_keeper_foot_review_bank(rows: Dictionary) -> bool:
	if OS.has_feature("web"):
		return false
	return _install_keeper_foot_bank(rows)


func _request_keeper_foot_atlases_from_r2() -> void:
	if not OS.has_feature("web") or match_node.match_team_size != 11 or _keeper_foot_r2_requested:
		return
	_keeper_foot_r2_requested = true
	var bank := KeeperFootR2.active_bank()
	if bank.size() != 2:
		return
	# The exported PCK contains the exact R2 bytes verified at build time.
	# Avoid browser cross-origin fetches entirely, including CI localhost.
	for team_id in range(2):
		var source: Dictionary = bank[team_id]
		var path := ChessFootballR2AtlasLoader.BUNDLED_ATLAS_DIR + String(source["file"]) + ".bin"
		if not FileAccess.file_exists(path):
			_on_keeper_foot_atlas_failed("missing_bundle", team_id)
			return
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.size() != int(source["bytes"]):
			_on_keeper_foot_atlas_failed("invalid_size", team_id)
			return
		var image := ChessFootballR2AtlasLoader.decode_verified_webp(bytes, source, KeeperFootR2.ROOT)
		_on_keeper_foot_atlas_ready(image, team_id, source)
		if _keeper_foot_r2_failed:
			return
		print("FOOTBALL_KEEPER_FOOT_PCK_VERIFIED file=%s" % String(source["file"]))


func _on_keeper_foot_atlas_failed(reason: String, team_id: int) -> void:
	_keeper_foot_r2_failed = true
	_keeper_foot_r2_pending.clear()
	print("FOOTBALL_KEEPER_FOOT_FALLBACK team=%d reason=%s" % [team_id, reason])


func _on_keeper_foot_atlas_ready(image: Image, team_id: int, source: Dictionary) -> void:
	if _keeper_foot_r2_failed or _keeper_foot_review_installed:
		return
	var rows := KeeperFootR2.frames_from_verified_image(image, source)
	if rows.size() != 4:
		_on_keeper_foot_atlas_failed("invalid_geometry", team_id)
		return
	_keeper_foot_r2_pending[team_id] = rows


func _flush_pending_keeper_foot_atlases() -> void:
	if _keeper_foot_r2_failed or _keeper_foot_r2_pending.size() != 2:
		return
	if _install_keeper_foot_bank(_keeper_foot_r2_pending):
		_keeper_foot_r2_pending.clear()
		print("FOOTBALL_KEEPER_FOOT_LIVE_INSTALLED clubs=2 frames=4")


# Preflight both isolated driver banks before mutating either one.
func _install_keeper_foot_bank(rows: Dictionary) -> bool:
	if _keeper_foot_review_installed or not is_instance_valid(match_node) or match_node.match_team_size != 11:
		return false
	if rows.size() != 2 or match_node.teams.size() != 2 or match_node.ball == null:
		return false
	var carrier: Footballer = match_node.ball.carrier
	if carrier != null and carrier.role == "keeper":
		return false
	var banks: Array[SpriteFrames] = []
	for team_id in range(2):
		var frames: Variant = rows.get(team_id)
		if not frames is Array or frames.size() != 4:
			return false
		for texture in frames:
			if not texture is Texture2D or texture.get_size() != Vector2(160, 144):
				return false
		var target: AnimatedSprite3D = null
		for player: Footballer in match_node.teams[team_id]:
			if player.role != "keeper":
				continue
			if target != null or player.keeper_save_active() or player.keeper_hold_active() or player.action_lock_seconds > 0.0:
				return false
			target = player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
			if target == null:
				return false
		if target == null or target.sprite_frames == null:
			return false
		if banks.has(target.sprite_frames) or target.sprite_frames.has_animation(KEEPER_FOOT_REVIEW_ANIMATION):
			return false
		banks.append(target.sprite_frames)
	for team_id in range(2):
		var bank := banks[team_id]
		bank.add_animation(KEEPER_FOOT_REVIEW_ANIMATION)
		bank.set_animation_loop(KEEPER_FOOT_REVIEW_ANIMATION, false)
		for texture in rows[team_id]:
			bank.add_frame(KEEPER_FOOT_REVIEW_ANIMATION, texture)
		_tonal_view_gain_for(bank, KEEPER_FOOT_REVIEW_ANIMATION)
	_keeper_foot_review_installed = true
	return true


# The paired post-contact bank consumes this selector in Web and native.
# Preparation remains separate; never modify held-ball position here.
func keeper_distribution_art_pose(player: Footballer) -> Dictionary:
	if not is_instance_valid(match_node) or not is_instance_valid(player) or match_node.match_team_size != 11:
		return {}
	if player.role != "keeper" or player.sent_off or player.xi_collision_down_seconds > 0.0:
		return {}
	if match_node.kickoff_active or match_node.set_piece_active or match_node.goal_restart_active or match_node.pause_menu_open:
		return {}
	var ball: FootballBall = match_node.ball
	if ball == null:
		return {}
	if ball.carrier == player:
		var advisory: Dictionary = match_node.xi_keeper_distribution_preparation(player)
		return KeeperDistributionArt.preparation_pose(advisory, match_node.XI_KEEPER_PREPARATION_SECONDS, player.keeper_dive_landing)
	# Committed release always has priority over advisory art. No old
	# pose can survive a new possession, interrupted action or expiry.
	var kind := ball.keeper_distribution_for(player)
	return KeeperDistributionArt.followthrough_pose(kind, player.action_lock_seconds, player.action_visual_duration_seconds)


# Decode both clubs and both supplemental rows before staging any of them.
# The same entry point is used by the real Web PCK and the native fixture.
func _load_keeper_recovery_bank(directory: String, bundled: bool) -> bool:
	if _keeper_recovery_installed or not _keeper_recovery_pending.is_empty():
		return false
	var recovery := KeeperFootR2.active_family("res://optional_keeper_recovery_v1.json", "_keeper_recovery_candidate_v1.webp", 8)
	var bridge := KeeperFootR2.active_family("res://optional_keeper_bridge_v1.json", "_keeper_roll_bridge_candidate_v2.webp", 3)
	if recovery.size() != 2 or bridge.size() != 2:
		return false
	var sources := {}
	var pending := {}
	for team_id in range(2):
		var rows := {"recovery": recovery[team_id], "bridge": bridge[team_id]}
		var roll := ChessFootballKeeperDiveR2.review_entry(team_id, "land_roll")
		if roll.is_empty():
			return false
		roll = roll.duplicate(true)
		roll["grip_px"][4] = [96.5, 114.5]
		roll["grip_px"][5] = [78.5, 101.5]
		roll["grip_px"][6] = [68.5, 106.5]
		roll["grip_px"][7] = [96.5, 83.5]
		var textures := {}
		for family in ["bridge", "recovery"]:
			var source: Dictionary = rows[family]
			var path := directory.path_join(String(source["file"]) + (".bin" if bundled else ""))
			if not FileAccess.file_exists(path):
				return false
			var raw := FileAccess.get_file_as_bytes(path)
			if raw.size() != int(source["bytes"]):
				return false
			var image := ChessFootballR2AtlasLoader.decode_verified_webp(raw, source, KeeperFootR2.ROOT)
			var frames := KeeperFootR2.frames_from_verified_image(image, source)
			if frames.size() != int(source["columns"]):
				return false
			# projected_grip accepts an eight-slot cell-local anchor row.
			source = source.duplicate(true)
			var anchors: Array = source["grip_px"]
			anchors.resize(8)
			rows[family] = source
			textures[family] = frames
			print("FOOTBALL_KEEPER_RECOVERY_BYTES_VERIFIED file=%s" % String(source["file"]))
		rows["roll"] = roll
		sources[team_id] = rows
		pending[team_id] = textures
	_keeper_recovery_sources = sources
	_keeper_recovery_pending = pending
	return true


func _flush_keeper_recovery_bank() -> void:
	if _keeper_recovery_installed or _keeper_recovery_pending.size() != 2 or match_node.match_team_size != 11:
		return
	if match_node.ball.carrier != null and match_node.ball.carrier.role == "keeper":
		return
	var banks: Array[SpriteFrames] = []
	for team_id in range(2):
		var target: AnimatedSprite3D = null
		for player: Footballer in match_node.teams[team_id]:
			if player.role != "keeper":
				continue
			if target != null or player.keeper_save_active() or player.keeper_hold_active() or player.action_lock_seconds > 0.0:
				return
			target = player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if target == null or target.sprite_frames == null or banks.has(target.sprite_frames):
			return
		var bank := target.sprite_frames
		if not bank.has_animation(&"keeper_dive_land_roll") or bank.has_animation(KEEPER_BRIDGE_ANIMATION) or bank.has_animation(KEEPER_RECOVERY_ANIMATION):
			return
		banks.append(bank)
	for team_id in range(2):
		for family in ["bridge", "recovery"]:
			var animation := KEEPER_BRIDGE_ANIMATION if family == "bridge" else KEEPER_RECOVERY_ANIMATION
			var bank := banks[team_id]
			bank.add_animation(animation)
			bank.set_animation_loop(animation, false)
			for texture in _keeper_recovery_pending[team_id][family]:
				bank.add_frame(animation, texture)
			_tonal_view_gain_for(bank, animation)
	_keeper_recovery_installed = true
	_keeper_recovery_pending.clear()
	print("FOOTBALL_KEEPER_RECOVERY_LIVE_INSTALLED clubs=2 rows=4")


# Optional paired lowering/ready bank. Its failure leaves the already
# working recovery and post-contact art intact.
func _load_keeper_preparation_bank(directory: String, bundled: bool) -> bool:
	if _keeper_preparation_installed or not _keeper_preparation_pending.is_empty():
		return false
	var active := KeeperFootR2.active_family("res://optional_keeper_transition_v1.json", "_keeper_foot_transition_candidate_v1.webp", 2)
	if active.size() != 2:
		return false
	var pending := {}
	for team_id in range(2):
		var source: Dictionary = active[team_id]
		var path := directory.path_join(String(source["file"]) + (".bin" if bundled else ""))
		if not FileAccess.file_exists(path):
			return false
		var raw := FileAccess.get_file_as_bytes(path)
		if raw.size() != int(source["bytes"]):
			return false
		var image := ChessFootballR2AtlasLoader.decode_verified_webp(raw, source, KeeperFootR2.ROOT)
		var frames := KeeperFootR2.frames_from_verified_image(image, source)
		if frames.size() != 2:
			return false
		var anchors: Array = source["grip_px"]
		anchors.resize(8)
		pending[team_id] = frames
		print("FOOTBALL_KEEPER_PREPARATION_BYTES_VERIFIED file=%s" % String(source["file"]))
	_keeper_preparation_pending = pending
	_keeper_preparation_sources = active
	return true


func _flush_keeper_preparation_bank() -> void:
	if not _keeper_recovery_installed or not _keeper_foot_review_installed or _keeper_preparation_installed or _keeper_preparation_pending.size() != 2:
		return
	if match_node.ball.carrier != null and match_node.ball.carrier.role == "keeper":
		return
	var banks: Array[SpriteFrames] = []
	for team_id in range(2):
		var target: AnimatedSprite3D = null
		for player: Footballer in match_node.teams[team_id]:
			if player.role != "keeper":
				continue
			if target != null or player.keeper_save_active() or player.keeper_hold_active() or player.action_lock_seconds > 0.0:
				return
			target = player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if target == null or target.sprite_frames == null or banks.has(target.sprite_frames) or target.sprite_frames.has_animation(KEEPER_TRANSITION_ANIMATION):
			return
		banks.append(target.sprite_frames)
	for team_id in range(2):
		var bank := banks[team_id]
		bank.add_animation(KEEPER_TRANSITION_ANIMATION)
		bank.set_animation_loop(KEEPER_TRANSITION_ANIMATION, false)
		for texture in _keeper_preparation_pending[team_id]:
			bank.add_frame(KEEPER_TRANSITION_ANIMATION, texture)
		_tonal_view_gain_for(bank, KEEPER_TRANSITION_ANIMATION)
		_keeper_recovery_sources[team_id]["transition"] = _keeper_preparation_sources[team_id]
	_keeper_preparation_installed = true
	_keeper_preparation_pending.clear()
	print("FOOTBALL_KEEPER_PREPARATION_LIVE_INSTALLED clubs=2 rows=2")


func _keeper_recovery_pose(keeper: Footballer) -> Dictionary:
	if not _keeper_recovery_installed or keeper == null or keeper.sent_off or keeper.xi_collision_down_seconds > 0.0 or match_node.set_piece_active or match_node.kickoff_active or match_node.goal_restart_active:
		_keeper_recovery_actor_id = 0
		_keeper_recovery_action_serial = -1
		return {}
	var key := int(keeper.get_instance_id())
	if keeper.keeper_dive_landing == "roll" and keeper.keeper_save_active():
		_keeper_recovery_actor_id = key
		_keeper_recovery_action_serial = keeper.action_visual_serial
	if _keeper_recovery_actor_id != key or _keeper_recovery_action_serial != keeper.action_visual_serial:
		return {}
	# Human movement is legal as soon as the save ends, even if the
	# CPU-oriented hold clock still has time left. Yield to it immediately.
	if not keeper.keeper_save_active() and keeper.velocity.length_squared() > 1.0:
		_keeper_recovery_actor_id = 0
		_keeper_recovery_action_serial = -1
		return {}
	if not keeper.keeper_save_active() and not keeper.keeper_hold_active():
		# Keep the already closed grip while stationary and awaiting an outlet.
		return {"bank": "recovery", "frame": 4}
	return KeeperRecoveryClock.select_pose(keeper.keeper_save_seconds, keeper.keeper_save_total,
		keeper.keeper_hold_seconds, keeper.keeper_hold_total, keeper.keeper_dive_landing, true)


# XI live landing art: stage the complete verified pair before changing
# either keeper. The existing authoritative save clock selects the pose.
func _request_keeper_dive_atlases_from_r2() -> void:
	if not OS.has_feature("web") or match_node.match_team_size != 11:
		return
	if ChessFootballKeeperDiveR2.metadata().get("enabled") != true:
		return
	for team_id in range(2):
		for action in ChessFootballKeeperDiveR2.ACTIONS:
			var key := "%d:%s" % [team_id, action]
			if _keeper_dive_r2_requested.has(key):
				continue
			var meta := ChessFootballKeeperDiveR2.review_entry(team_id, action)
			if meta.is_empty():
				continue
			_keeper_dive_r2_requested[key] = true
			var path := ChessFootballR2AtlasLoader.BUNDLED_ATLAS_DIR + String(meta["file"]) + ".bin"
			if not FileAccess.file_exists(path):
				_on_keeper_dive_atlas_failed("missing_bundle", team_id, action)
				return
			var bytes := FileAccess.get_file_as_bytes(path)
			if bytes.size() != int(meta["bytes"]):
				_on_keeper_dive_atlas_failed("invalid_size", team_id, action)
				return
			var image := ChessFootballR2AtlasLoader.decode_verified_webp(bytes, meta, ChessFootballKeeperDiveR2.ROOT)
			_on_keeper_dive_atlas_ready(image, team_id, action, meta)
			if _keeper_dive_r2_failed:
				return
			print("FOOTBALL_KEEPER_DIVE_PCK_VERIFIED file=%s" % String(meta["file"]))


func _on_keeper_dive_atlas_ready(image: Image, team_id: int, action: String, meta: Dictionary) -> void:
	if _keeper_dive_r2_failed or _keeper_dive_r2_installed:
		return
	var frames := ChessFootballKeeperDiveR2.frames_from_verified_image(image, meta)
	if frames.size() != 8:
		_on_keeper_dive_atlas_failed("invalid_geometry", team_id, action)
		return
	_keeper_dive_r2_pending["%d:%s" % [team_id, action]] = frames


func _on_keeper_dive_atlas_failed(reason: String, team_id: int, action: String) -> void:
	_keeper_dive_r2_failed = true
	_keeper_dive_r2_pending.clear()
	print("FOOTBALL_KEEPER_DIVE_FALLBACK team=%d action=%s reason=%s" % [team_id, action, reason])


func _flush_pending_keeper_dive_atlases() -> void:
	if _keeper_dive_r2_failed or _keeper_dive_r2_installed or not is_instance_valid(match_node) or match_node.match_team_size != 11:
		return
	if _keeper_dive_r2_pending.size() != 2 * ChessFootballKeeperDiveR2.ACTIONS.size() or match_node.teams.size() != 2:
		return
	var carrier: Footballer = match_node.ball.carrier
	if carrier != null and carrier.role == "keeper":
		return
	var banks: Array[SpriteFrames] = []
	for team_id in range(2):
		var target: AnimatedSprite3D = null
		for player: Footballer in match_node.teams[team_id]:
			if player.role != "keeper":
				continue
			if target != null or player.keeper_save_active() or player.keeper_hold_active() or player.action_lock_seconds > 0.0:
				return
			target = player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
			if target == null:
				return
		if target == null or target.sprite_frames == null or banks.has(target.sprite_frames):
			return
		for action in ChessFootballKeeperDiveR2.ACTIONS:
			var frames: Variant = _keeper_dive_r2_pending.get("%d:%s" % [team_id, action])
			if not frames is Array or frames.size() != 8 or target.sprite_frames.has_animation(ChessFootballKeeperDiveR2.animation_name(action)):
				return
			for texture in frames:
				if not texture is Texture2D or texture.get_size() != Vector2(160, 144):
					return
		banks.append(target.sprite_frames)
	# Every row has been preflighted; the existing installer is infallible
	# for these exact inputs, and there is no await between bank mutations.
	for team_id in range(2):
		for action in ChessFootballKeeperDiveR2.ACTIONS:
			var frames: Array[Texture2D] = _keeper_dive_r2_pending["%d:%s" % [team_id, action]]
			ChessFootballKeeperDiveR2.install_verified_row(banks[team_id], action, frames)
			_tonal_view_gain_for(banks[team_id], ChessFootballKeeperDiveR2.animation_name(action))
	_keeper_dive_r2_installed = true
	_keeper_dive_r2_pending.clear()
	print("FOOTBALL_KEEPER_DIVE_LIVE_INSTALLED clubs=2 rows=8")


func _install_verified_keeper_dive_row(team_id: int, action: String, frames: Array[Texture2D]) -> bool:
	if not is_instance_valid(match_node) or match_node.match_team_size != 11 or team_id not in [0, 1]:
		return false
	var target: AnimatedSprite3D = null
	for player: Footballer in match_node.teams[team_id]:
		if player.role != "keeper":
			continue
		# XI must have exactly one keeper per club. Do not partially mutate
		# a roster if it is incomplete or unexpectedly has two keepers.
		if target != null:
			return false
		target = player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if target == null:
			return false
	if target == null:
		return false
	var installed := ChessFootballKeeperDiveR2.install_verified_row(target.sprite_frames, action, frames)
	if installed:
		# Prepare the new row before its first real save frame.
		_tonal_view_gain_for(target.sprite_frames, ChessFootballKeeperDiveR2.animation_name(action))
	return installed


# Reception-only sheets never touch canonical run/tackle or keeper physics.
# Bad bytes, wrong poses or failed HTTP leave the old glove rig available.
func _request_throw_in_atlases_from_r2() -> void:
	if match_node.match_team_size != 11:
		return
	for team_id in range(2):
		var loader := ChessFootballR2AtlasLoader.new()
		loader.name = "OptionalThrowIn_%d" % team_id
		add_child(loader)
		loader.atlas_ready.connect(_on_throw_in_atlas_ready.bind(team_id))
		loader.start(ChessFootballThrowInR2.metadata(team_id), ChessFootballThrowInR2.ROOT)


func _on_throw_in_atlas_ready(image: Image, team_id: int) -> void:
	if image == null or team_id not in [0, 1] or _throw_in_r2_loaded.has(team_id):
		return
	# Do not swap an in-progress fallback hand sequence for baked-ball art.
	# Also defer texture creation/recoloring until the current restart ends.
	var released_player: Footballer = match_node.xi_throw_released_player
	var unconsumed_release: bool = (
		match_node.xi_throw_release_serial != _throw_seen_release_serial
		and is_instance_valid(released_player)
		and int(released_player.team_id) == team_id
	)
	if unconsumed_release or (
		match_node.set_piece_active and match_node.set_piece_kind == "SAQUE DE BANDA"
		and match_node.set_piece_team_id == team_id
		and match_node.xi_throw_phase in ["pickup", "carry", "ready", "windup"]
	):
		# A callback between the physics release and the next presentation
		# tick must also wait for that tick to consume the fallback receipt.
		_throw_in_r2_pending[team_id] = image
		return
	_apply_verified_throw_in_frames(ChessFootballThrowInR2.frames_from_image(image, team_id), team_id)


func _flush_pending_throw_in_atlases() -> void:
	if _throw_in_r2_pending.is_empty() or match_node.set_piece_active or _throw_follow_key != 0:
		return
	for team_id in _throw_in_r2_pending.keys():
		var image: Image = _throw_in_r2_pending[team_id]
		_apply_verified_throw_in_frames(ChessFootballThrowInR2.frames_from_image(image, int(team_id)), int(team_id))
	_throw_in_r2_pending.clear()


func _apply_verified_throw_in_frames(textures: Array[Texture2D], team_id: int) -> void:
	if team_id not in [0, 1] or textures.size() != 8 or _throw_in_r2_loaded.has(team_id):
		return
	var banks: Array[SpriteFrames] = []
	for player in match_node.teams[team_id]:
		if player.role == "keeper":
			continue
		var sprite: AnimatedSprite3D = player_sprites.get(player.get_instance_id())
		if sprite == null or sprite.sprite_frames == null:
			return
		if not banks.has(sprite.sprite_frames):
			banks.append(sprite.sprite_frames)
	if banks.is_empty():
		return
	for bank in banks:
		if bank.has_animation(ChessFootballThrowInR2.ANIMATION):
			return
	for bank in banks:
		bank.add_animation(ChessFootballThrowInR2.ANIMATION)
		bank.set_animation_loop(ChessFootballThrowInR2.ANIMATION, false)
		bank.set_animation_speed(ChessFootballThrowInR2.ANIMATION, 12.0)
		for texture in textures:
			bank.add_frame(ChessFootballThrowInR2.ANIMATION, texture)
		# Like the optional keeper rows, prepare the existing tonal correction
		# before the first live pose. Shared Dense textures reuse one entry.
		_tonal_view_gain_for(bank, ChessFootballThrowInR2.ANIMATION)
	_throw_in_r2_loaded[team_id] = true


func _request_keeper_catch_atlases_from_r2() -> void:
	if not OS.has_feature("web"):
		return
	for team_id in range(2):
		var meta := ChessFootballKeeperCatchR2.active_entry(team_id)
		if meta.is_empty():
			continue
		var loader := ChessFootballR2AtlasLoader.new()
		loader.name = "OptionalKeeperCatch_%d" % team_id
		add_child(loader)
		loader.atlas_ready.connect(_on_keeper_catch_atlas_ready.bind(team_id))
		# Pin only the receiving keeper to its independently owned R2 origin.
		# Every other atlas still uses the legacy shared CDN allowlist.
		loader.start(meta, ChessFootballKeeperCatchR2.public_root())


func _on_keeper_catch_atlas_ready(image: Image, team_id: int) -> void:
	var textures := ChessFootballKeeperCatchR2.frames_from_image(
		image, ChessFootballKeeperCatchR2.source_entry(team_id)
	)
	if match_node.match_team_size == 11:
		_queue_verified_keeper_catch_frames(textures, team_id)
	else:
		_apply_verified_keeper_catch_frames(textures, team_id)


# Keep the existing XI fallback for BOTH clubs until both complete
# verified reception strips arrive. Never upgrade a keeper mid-save.
func _queue_verified_keeper_catch_frames(textures: Array[Texture2D], team_id: int) -> void:
	if team_id not in [0, 1] or textures.size() != 8 or not _keeper_catch_r2_loaded.is_empty():
		return
	for texture in textures:
		if texture == null or texture.get_size() != Vector2(128, 144):
			return
	_keeper_catch_r2_pending[team_id] = textures.duplicate()


func _flush_pending_keeper_catch_atlases() -> void:
	if _keeper_catch_r2_pending.size() != 2 or not _keeper_catch_r2_loaded.is_empty():
		return
	if not is_instance_valid(match_node) or match_node.match_team_size != 11:
		return
	if match_node.teams.size() != 2:
		return
	var carrier: Footballer = match_node.ball.carrier
	if carrier != null and carrier.role == "keeper":
		return
	# Preflight both target banks before mutating either one. The direct
	# installer below cannot fail for these verified eight-frame inputs.
	var banks: Array[SpriteFrames] = []
	for team_id in range(2):
		if not _keeper_catch_r2_pending.has(team_id):
			return
		var target: AnimatedSprite3D = null
		for keeper: Footballer in match_node.teams[team_id]:
			if keeper.role != "keeper":
				continue
			if keeper.keeper_save_active() or target != null:
				return
			target = player_sprites.get(keeper.get_instance_id()) as AnimatedSprite3D
			if target == null:
				return
		if target == null or target.sprite_frames == null:
			return
		if target.sprite_frames.has_animation(&"keeper_catch") or banks.has(target.sprite_frames):
			return
		banks.append(target.sprite_frames)
	for team_id in range(2):
		var frames: Array[Texture2D] = _keeper_catch_r2_pending[team_id]
		_apply_verified_keeper_catch_frames(frames, team_id)
	_keeper_catch_r2_pending.clear()


func _apply_verified_keeper_catch_frames(textures: Array[Texture2D], team_id: int) -> void:
	if team_id not in [0, 1] or textures.size() != 8:
		return
	var targets: Array[AnimatedSprite3D] = []
	for player in match_node.teams[team_id]:
		if player.role != "keeper":
			continue
		var sprite := player_sprites.get(player.get_instance_id()) as AnimatedSprite3D
		if sprite == null or sprite.sprite_frames.has_animation(&"keeper_catch"):
			return
		targets.append(sprite)
	if targets.is_empty():
		return
	for sprite in targets:
		var bank := sprite.sprite_frames
		bank.add_animation(&"keeper_catch")
		bank.set_animation_speed(&"keeper_catch", 12.0)
		bank.set_animation_loop(&"keeper_catch", false)
		for texture in textures:
			bank.add_frame(&"keeper_catch", texture)
	_keeper_catch_r2_loaded[team_id] = true
	if _dense_live_outfield_installed:
		# A late keeper-only atlas must not discard the already warmed Dense
		# outfield gains and trigger pixel readbacks during open play.
		for sprite in targets:
			var keeper_prefix := str(sprite.sprite_frames.get_instance_id()) + ":"
			for key in tone_gain_cache.keys():
				if String(key).begins_with(keeper_prefix):
					tone_gain_cache.erase(key)
	else:
		tone_gain_cache.clear()


# Public art-generation hold: the approved V5/dense assets currently cover
# front and front-diagonal locomotion only. Do not enable partial new art
# in live matches (including kicks/dribbles). Replace this hold only with an
# atomic complete-bank installer for both clubs, after all five directions
# and actions have passed visual review. Preserve preview assets/tests.
static func complete_xi_art_release_ready() -> bool:
	return false


func _allow_xi_art_preview() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval(
		"location.hostname === '127.0.0.1' && window.__chessFootballInputProbe === true && window.__chessFootballPartialArtPreview === true",
		true))


# The fully authored release remains incomplete. This playable interim
# generation has authored run/sprint/pass/shoot and same-kit fallback
# poses for the other outfield actions. Never mix late legacy R2 upgrades.
func _install_bundled_dense_outfield() -> bool:
	var pack = preload("res://scripts/football_dense_direction_pack.gd")
	var installer = preload("res://scripts/football_dense_run_bank.gd")
	var rows: Dictionary = pack.load_bundled_pack()
	if rows.size() != 2:
		return false
	var kicks: Dictionary = pack.load_bundled_kicks()
	if kicks.size() != 2:
		return false
	var falls: Dictionary = preload("res://scripts/football_dense_fall_pack.gd").load_bundled_pack()
	if falls.size() != 2:
		return false
	if not installer.install_all(match_node.teams, player_sprites,
		outfield_visual_phases, outfield_visual_names, rows, false, kicks, falls):
		return false
	tone_gain_cache.clear()
	body_scale_cache.clear()
	rear_number_placements.clear()
	rear_shirt_source_image_cache.clear()
	_dense_live_outfield_installed = true
	_prime_dense_visual_caches(rows)
	return true


# These exact two-club atlases are already verified before installation.
# Finish the first-use tonal and shirt work while the Web match is loading,
# instead of blocking a physics frame at kickoff or on a later turn.
func _prime_dense_visual_caches(rows: Dictionary) -> void:
	var started: int = Time.get_ticks_msec()
	for club in range(2):
		var representative: AnimatedSprite3D = null
		for athlete: Footballer in match_node.teams[club]:
			if athlete.role != "keeper":
				representative = player_sprites.get(athlete.get_instance_id()) as AnimatedSprite3D
				break
		if representative == null:
			continue
		var frames: SpriteFrames = representative.sprite_frames
		for animation: StringName in frames.get_animation_names():
			_tonal_view_gain_for(frames, animation)
		for view in ["back", "back_diagonal"]:
			var source_row: Array = rows[club][view]
			for source: Texture2D in source_row:
				var source_id: int = source.get_instance_id()
				if not rear_shirt_source_image_cache.has(source_id):
					rear_shirt_source_image_cache[source_id] = source.get_image()
			for athlete: Footballer in match_node.teams[club]:
				if athlete.role == "keeper":
					continue
				for source: Texture2D in source_row:
					_xi_rear_number(athlete, source, StringName("run_" + view))
	print("FOOTBALL_DENSE_VISUAL_CACHE_READY tones=%d rear_sources=%d numbered=%d ms=%d" % [
		tone_gain_cache.size(), rear_shirt_source_image_cache.size(),
		rear_number_placements.size(), Time.get_ticks_msec() - started
	])


func setup(p_match: Node) -> void:
	match_node = p_match
	var pitch: Rect2 = match_node.match_pitch
	field_width = pitch.size.x * WORLD_SCALE
	field_depth = pitch.size.y * WORLD_SCALE
	_build_environment()
	_build_pitch()
	_build_goals()
	_build_player_proxies()
	_build_ball()
	_build_camera()
	sync_presentation(1.0, "broadcast")
	# Render approved XI atlases as real textured 3D meshes.
	_build_xi_quad_bodies()
	_request_keeper_foot_atlases_from_r2()
	if OS.has_feature("web") and match_node.match_team_size == 11:
		_load_keeper_recovery_bank(ChessFootballR2AtlasLoader.BUNDLED_ATLAS_DIR, true)
		_load_keeper_preparation_bank(ChessFootballR2AtlasLoader.BUNDLED_ATLAS_DIR, true)
	# Real exported XI game: verify and install both clubs before the
	# first rendered frame. The explicit localhost legacy preview is
	# retained for its existing regression tests, not public users.
	if OS.has_feature("web") and match_node.match_team_size == 11 and not _allow_xi_art_preview():
		if _install_bundled_dense_outfield():
			sync_presentation(0.0, "broadcast")
			_request_keeper_catch_atlases_from_r2()
			_request_throw_in_atlases_from_r2()
			_request_keeper_dive_atlases_from_r2()
			print("FOOTBALL_XI_DENSE_LIVE_INSTALLED clubs=2 outfield=20 directions=5 kicks=4 falls=2 source=pck temporary_idle_actions=true")
			return
		print("FOOTBALL_XI_DENSE_LIVE_FALLBACK incomplete_or_invalid_bundle")
	_request_idle_front_from_r2()
	_request_animated_idle_from_r2()
	_request_lateral_run_from_r2()
	_request_run_v2_from_r2()
	_request_run_v3_from_r2()
	_request_pass_shoot_from_r2()
	_request_carry_dribble_from_r2()
	_request_tackle_atlases_from_r2()
	_request_action_poses_from_r2()
	_request_keeper_catch_atlases_from_r2()
	_request_throw_in_atlases_from_r2()
	_request_keeper_dive_atlases_from_r2()
	_request_motion_v4_from_r2()
	if match_node.match_team_size == 11:
		if complete_xi_art_release_ready() or _allow_xi_art_preview():
			_request_hero_v5_from_r2()
			_request_dense_kicks_from_r2()
		elif OS.has_feature("web"):
			print("FOOTBALL_XI_ART_POLICY legacy incomplete_directional_family")

func _build_environment() -> void:
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.010, 0.018, 0.028)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.40, 0.49, 0.62)
	environment.ambient_light_energy = 0.82
	# XI Retro HD: a softer, neutral sky fill instead of the cold arena cast.
	# Keep the ambient energy and the number of lights unchanged.
	if match_node.match_team_size == 11:
		environment.ambient_light_color = Color(0.53, 0.59, 0.66)
	world_environment.environment = environment
	add_child(world_environment)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-58.0, -28.0, 0.0)
	key_light.light_color = Color(0.92, 0.95, 1.0)
	key_light.light_energy = 1.42
	if match_node.match_team_size == 11:
		# Gentle afternoon sunlight. Preserve the existing shadow direction
		# so stadium geometry and restart compositions remain predictable.
		key_light.light_color = Color(1.0, 0.96, 0.86)
		key_light.light_energy = 1.32
	key_light.shadow_enabled = true
	add_child(key_light)

	var warm_fill := DirectionalLight3D.new()
	warm_fill.rotation_degrees = Vector3(-42.0, 145.0, 0.0)
	warm_fill.light_color = Color(1.0, 0.76, 0.48)
	warm_fill.light_energy = 0.46
	if match_node.match_team_size == 11:
		# Subtle reflected light, rather than a saturated orange rim.
		warm_fill.light_color = Color(0.92, 0.94, 1.0)
		warm_fill.light_energy = 0.36
	warm_fill.shadow_enabled = false
	add_child(warm_fill)

func _material(color: Color, roughness: float = 0.84) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _build_pitch() -> void:
	_add_stadium_apron()
	# One shared shader gives every stripe continuous pitch-space variation,
	# without textures, extra geometry, or camera-dependent UV seams.
	var turf_shader := Shader.new()
	turf_shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform vec4 stripe_color : source_color;
uniform float retro_hd_turf = 0.0;
varying vec2 turf_coordinate;

void vertex() {
	turf_coordinate = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// Soft mowing grain, with a restrained cross-grain visible at match zoom.
	float broad = sin(turf_coordinate.x * 0.81 + turf_coordinate.y * 0.37)
		* sin(turf_coordinate.y * 0.91);
	float fiber = sin(turf_coordinate.x * 8.6 + turf_coordinate.y * 2.8)
		* sin(turf_coordinate.y * 7.4);
	float variation = 1.0 + 0.060 * broad + 0.014 * fiber;
	// World-space, low-contrast grass grain. Fade fine detail at distance
	// to avoid crawling patterns when the broadcast camera pans or zooms.
	if (retro_hd_turf > 0.5) {
		vec2 footprint = fwidth(turf_coordinate);
		float fine_visibility = 1.0 - smoothstep(0.06, 0.20, max(footprint.x, footprint.y));
		float grain = sin(turf_coordinate.x * 17.0 + turf_coordinate.y * 11.0)
			* sin(turf_coordinate.y * 19.0 - turf_coordinate.x * 3.0);
		float mowing = sin(turf_coordinate.y * 3.6 + sin(turf_coordinate.x * 0.7));
		variation = 1.0 + 0.045 * broad + 0.018 * mowing
			+ fine_visibility * (0.012 * fiber + 0.012 * grain);
	}
	// Narrow, softened wear in the two goalmouths; never cover pitch lines.
	float wear = smoothstep(12.7, 16.7, abs(turf_coordinate.x))
		* (1.0 - smoothstep(0.9, 3.2, abs(turf_coordinate.y)));
	vec3 turf = stripe_color.rgb * variation;
	ALBEDO = mix(turf, turf * vec3(1.14, 0.89, 0.76), wear * 0.25);
	ROUGHNESS = 0.96;
}
"""
	var stripe_width := field_width / 16.0
	for i in range(16):
		var stripe := MeshInstance3D.new()
		var mesh := PlaneMesh.new()
		# Extend only towards the broadcast camera: far-sideline shape and
		# every stripe's X coordinate stay identical. No extra MeshInstance3Ds.
		mesh.size = Vector2(stripe_width + 0.01, field_depth + NEAR_TURF_RUNOFF_DEPTH)
		stripe.mesh = mesh
		stripe.position = Vector3(
			-field_width * 0.5 + stripe_width * (float(i) + 0.5),
			0.0,
			NEAR_TURF_RUNOFF_DEPTH * 0.5,
		)
		stripe.name = "TurfStripe_%02d" % i
		var turf_material := ShaderMaterial.new()
		turf_material.shader = turf_shader
		turf_material.set_shader_parameter(
			"stripe_color",
			Color(0.150, 0.299, 0.140) if i % 2 == 0 else Color(0.185, 0.347, 0.159),
		)
		# XI-only palette pass: retain the calibrated 5v5 material unchanged.
		if match_node.match_team_size == 11:
			turf_material.set_shader_parameter("retro_hd_turf", 1.0)
			turf_material.set_shader_parameter(
				"stripe_color",
				Color(0.165, 0.340, 0.120) if i % 2 == 0 else Color(0.215, 0.414, 0.155),
			)
		stripe.material_override = turf_material
		stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(stripe)

	var line_color := Color(0.95, 0.96, 0.91)
	_add_box(Vector3(0.0, 0.018, -field_depth * 0.5), Vector3(field_width, 0.025, 0.055), line_color)
	_add_box(Vector3(0.0, 0.018, field_depth * 0.5), Vector3(field_width, 0.025, 0.055), line_color)
	_add_box(Vector3(-field_width * 0.5, 0.018, 0.0), Vector3(0.055, 0.025, field_depth), line_color)
	_add_box(Vector3(field_width * 0.5, 0.018, 0.0), Vector3(0.055, 0.025, field_depth), line_color)
	_add_box(Vector3(0.0, 0.022, 0.0), Vector3(0.045, 0.03, field_depth), line_color)
	_add_penalty_box(false, line_color)
	_add_penalty_box(true, line_color)
	_add_goal_area_markings(false, line_color)
	_add_goal_area_markings(true, line_color)
	_add_center_circle(line_color)
	_add_corner_flags()

	var far_stand := MeshInstance3D.new()
	var far_mesh := BoxMesh.new()
	far_mesh.size = Vector3(field_width + 6.2, 2.15, 2.35)
	far_stand.mesh = far_mesh
	far_stand.position = Vector3(0.0, 1.02, -field_depth * 0.5 - 3.05)
	far_stand.material_override = _material(Color(0.024, 0.033, 0.046), 0.96)
	add_child(far_stand)

	# Separate riser faces from their tread edges. Both remain static and
	# behind the LED hoardings/crowd; only the visible five levels get detail.
	for row in range(5):
		var step := MeshInstance3D.new()
		var step_mesh := BoxMesh.new()
		var tier_width := field_width + 5.5 - float(row) * 0.42
		step_mesh.size = Vector3(tier_width, 0.40, 0.64)
		step.mesh = step_mesh
		var tier_y := 0.23 + float(row) * 0.39
		var tier_z := -field_depth * 0.5 - 1.0 - float(row) * 0.49
		step.position = Vector3(0.0, tier_y, tier_z)
		step.name = "FarStandRiser_%02d" % row
		step.material_override = _material(
			Color(0.062 + float(row) * 0.009, 0.083 + float(row) * 0.011, 0.108 + float(row) * 0.012),
			0.94
		)
		add_child(step)
		# Thin, satin-metal nosing on the exposed front face (towards +Z).
		# It brings out the stadium's depth without additional lights/shadows.
		var nosing := _add_box(
			Vector3(0.0, tier_y + 0.135, tier_z + 0.338),
			Vector3(tier_width - 0.10, 0.052, 0.035),
			Color(0.17, 0.25, 0.31) if row % 2 == 0 else Color(0.19, 0.27, 0.33)
		)
		nosing.name = "FarStandNosing_%02d" % row
		nosing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_add_ad_panels()
	_add_crowd()
	_add_end_stands()
	_add_far_roof()
	# The camera now includes the near touchline on playable human throw-ins.
	# Replace the tall, shadow-casting brown parapet that used to fill the
	# lower screen edge with a low satin-green pitch-side trim, outside the
	# playable rect. The new name makes its pure decorative contract testable.
	var near_rim := _add_box(
		Vector3(0.0, 0.09, field_depth * 0.5 + 0.28),
		Vector3(field_width + 1.4, 0.14, 0.12),
		Color(0.088, 0.16, 0.13)
	)
	near_rim.name = "NearTouchlineTrim"
	near_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_benches()
	_add_floodlights()

func _add_corner_flags() -> void:
	# Four regulation-scale corner pennants: club colours help the pitch read
	# like a football ground. Entirely decorative, outside the playable rect.
	# One vertex-coloured pennant mesh and one pole per corner; no new lights.
	for x_index in range(2):
		var sx := -1.0 if x_index == 0 else 1.0
		for z_index in range(2):
			var sz := -1.0 if z_index == 0 else 1.0
			var position_x := sx * (field_width * 0.5 + 0.14)
			var position_z := sz * (field_depth * 0.5 + 0.14)
			var pole := _add_box(
				Vector3(position_x, 0.77, position_z),
				Vector3(0.045, 1.54, 0.045),
				Color(0.91, 0.92, 0.86)
			)
			pole.name = "CornerPole_%d_%d" % [x_index, z_index]
			pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# A contrasting hoist and a triangular club-colour fly share one mesh.
			# The pennant flies outward, away from the corner taker and match chyron.
			var fly_direction := sx
			var vertices := PackedVector3Array([
				Vector3(0.0, 1.49, 0.0),
				Vector3(fly_direction * 0.25, 1.40, 0.0),
				Vector3(0.0, 1.11, 0.0),
				Vector3(0.0, 1.11, 0.0),
				Vector3(fly_direction * 0.25, 1.40, 0.0),
				Vector3(fly_direction * 0.25, 1.20, 0.0),
				Vector3(fly_direction * 0.25, 1.40, 0.0),
				Vector3(fly_direction * 0.84, 1.30, 0.0),
				Vector3(fly_direction * 0.25, 1.20, 0.0),
			])
			var hoist_color := Color(0.91, 0.81, 0.50)
			var club_color := (
				Color(0.20, 0.64, 0.98) if x_index == 0
				else Color(0.92, 0.21, 0.31)
			)
			var colors := PackedColorArray()
			for vertex_id in range(vertices.size()):
				colors.append(hoist_color if vertex_id < 6 else club_color)
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_COLOR] = colors
			var pennant_mesh := ArrayMesh.new()
			pennant_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var pennant := MeshInstance3D.new()
			pennant.name = "CornerPennant_%d_%d" % [x_index, z_index]
			pennant.mesh = pennant_mesh
			pennant.position = Vector3(position_x, 0.0, position_z)
			var cloth := StandardMaterial3D.new()
			cloth.vertex_color_use_as_albedo = true
			cloth.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
			pennant.material_override = cloth
			pennant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(pennant)

func _add_stadium_apron() -> void:
	var apron := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(field_width + 8.0, field_depth + 8.0)
	apron.mesh = mesh
	apron.position = Vector3(0.0, -0.035, 0.0)
	apron.material_override = _material(Color(0.025, 0.052, 0.046), 0.98)
	apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(apron)

	_add_box(Vector3(0.0, -0.12, -field_depth * 0.5 - 4.0), Vector3(field_width + 8.0, 0.22, 0.16), Color(0.030, 0.038, 0.048))
	_add_box(Vector3(0.0, -0.12, field_depth * 0.5 + 4.0), Vector3(field_width + 8.0, 0.22, 0.16), Color(0.030, 0.038, 0.048))

func _add_end_stands() -> void:
	# The end terraces are very visible during corners and goals. Their seats
	# share a single mesh rather than adding hundreds of per-seat draw calls.
	var seat_pads := MultiMesh.new()
	seat_pads.transform_format = MultiMesh.TRANSFORM_3D
	seat_pads.use_colors = true
	var pad_mesh := BoxMesh.new()
	pad_mesh.size = Vector3(0.35, 0.075, 0.32)
	seat_pads.mesh = pad_mesh
	seat_pads.instance_count = 2 * 4 * 24
	# Two shared meshes add occupants to previously empty end stands without
	# hundreds of individual nodes or extra lighting in the WebGL renderer.
	var supporter_bodies := MultiMesh.new()
	supporter_bodies.transform_format = MultiMesh.TRANSFORM_3D
	supporter_bodies.use_colors = true
	var supporter_body_mesh := BoxMesh.new()
	supporter_body_mesh.size = Vector3(0.22, 0.24, 0.20)
	supporter_bodies.mesh = supporter_body_mesh
	supporter_bodies.instance_count = seat_pads.instance_count
	var supporter_heads := MultiMesh.new()
	supporter_heads.transform_format = MultiMesh.TRANSFORM_3D
	supporter_heads.use_colors = true
	var supporter_head_mesh := SphereMesh.new()
	supporter_head_mesh.radius = 0.080
	supporter_head_mesh.height = 0.16
	supporter_head_mesh.radial_segments = 8
	supporter_head_mesh.rings = 4
	supporter_heads.mesh = supporter_head_mesh
	supporter_heads.instance_count = seat_pads.instance_count
	var seat_id := 0
	# The structural wall must sit BEHIND the upper seating. The old block
	# overlapped rows 2-4, clipping torsos and leaving floating heads.
	var stand_x := field_width * 0.5 + 3.30
	for side_index in range(2):
		var side := -1.0 if side_index == 0 else 1.0
		var rear_wall := _add_box(
			Vector3(side * stand_x, 0.82, 0.0),
			Vector3(2.15, 1.70, field_depth + 1.8),
			Color(0.045, 0.067, 0.089)
		)
		rear_wall.name = "EndStandRearWall_%d" % side_index
		# Thin architectural accents are unshaded surfaces, NOT real floodlights.
		# Place them on the field-facing edge of the back wall, behind every
		# spectator row so the crowd remains the star of the corner camera.
		var wall_face_x := side * (stand_x - 1.10)
		var rim := _add_box(
			Vector3(wall_face_x, 1.71, 0.0),
			Vector3(0.065, 0.075, field_depth + 1.62),
			Color(0.26, 0.63, 0.77) if side_index == 0 else Color(0.77, 0.43, 0.32)
		)
		rim.name = "EndStandParapetRim_%d" % side_index
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rim_material := rim.material_override as StandardMaterial3D
		rim_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for pillar_index in range(7):
			var z := lerpf(-field_depth * 0.43, field_depth * 0.43, float(pillar_index) / 6.0)
			var pillar := _add_box(
				Vector3(wall_face_x, 1.00, z),
				Vector3(0.070, 1.34, 0.15),
				Color(0.16, 0.23, 0.27)
			)
			pillar.name = "EndStandParapetPillar_%d_%d" % [side_index, pillar_index]
			pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for row in range(4):
			var x := side * (field_width * 0.5 + 0.72 + float(row) * 0.42)
			var height := 0.22 + float(row) * 0.34
			var tier_depth := field_depth + 1.25 - float(row) * 0.24
			_add_box(
				Vector3(x, height, 0.0),
				Vector3(0.56, 0.34, tier_depth),
				Color(0.060, 0.083 + float(row) * 0.014, 0.115 + float(row) * 0.014)
			)
			# Continuous steel-blue aisle-edge safety rail, always outside play.
			var rail := _add_box(
				Vector3(x - side * 0.23, height + 0.24, 0.0),
				Vector3(0.065, 0.09, tier_depth - 0.20),
				Color(0.19, 0.30, 0.38)
			)
			rail.name = "EndStandTierRail_%d_%d" % [side_index, row]
			rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for seat in range(24):
				var z := lerpf(-tier_depth * 0.44, tier_depth * 0.44, (float(seat) + 0.5) / 24.0)
				seat_pads.set_instance_transform(
					seat_id,
					Transform3D(Basis.IDENTITY, Vector3(x, height + 0.22, z))
				)
				var color := Color(0.18, 0.31, 0.49)
				if (seat + row * 2 + side_index) % 7 == 0:
					color = Color(0.58, 0.42, 0.22)
				elif (seat + row + side_index) % 5 == 0:
					color = Color(0.27, 0.43, 0.58)
				seat_pads.set_instance_color(seat_id, color)
				# Bodies rest on the visible seating, and heads keep the far
				# grandstand's restrained, readable low-poly vocabulary.
				supporter_bodies.set_instance_transform(
					seat_id, Transform3D(Basis.IDENTITY, Vector3(x, height + 0.38, z))
				)
				supporter_heads.set_instance_transform(
					seat_id, Transform3D(Basis.IDENTITY, Vector3(x, height + 0.58, z))
				)
				var shirt := Color(0.15, 0.37, 0.67) if side_index == 0 else Color(0.51, 0.15, 0.22)
				if (seat + row * 3) % 9 == 0:
					shirt = Color(0.73, 0.56, 0.20)
				elif (seat + row + side_index) % 7 == 0:
					shirt = Color(0.34, 0.40, 0.47)
				supporter_bodies.set_instance_color(seat_id, shirt)
				var skin := Color(0.62, 0.46, 0.33)
				if (seat + row) % 3 == 0:
					skin = Color(0.37, 0.29, 0.24)
				elif (seat + row) % 3 == 2:
					skin = Color(0.74, 0.59, 0.44)
				supporter_heads.set_instance_color(seat_id, skin)
				seat_id += 1
	_add_crowd_instances("EndStandSeatPads", seat_pads)
	_add_crowd_instances("EndStandSupporterBodies", supporter_bodies)
	_add_crowd_instances("EndStandSupporterHeads", supporter_heads)

func _add_far_roof() -> void:
	var roof_z := -field_depth * 0.5 - 3.70
	_add_box(Vector3(0.0, 3.25, roof_z), Vector3(field_width + 6.4, 0.18, 2.4), Color(0.045, 0.050, 0.060))
	for x_value in [-field_width * 0.48, -field_width * 0.16, field_width * 0.16, field_width * 0.48]:
		var x: float = float(x_value)
		_add_box(Vector3(x, 1.75, roof_z + 0.55), Vector3(0.11, 3.0, 0.11), Color(0.20, 0.22, 0.24))
		_add_box(Vector3(x, 3.03, roof_z + 0.10), Vector3(0.10, 0.10, 1.05), Color(0.20, 0.22, 0.24))

	if match_node.match_team_size == 11:
		_add_xi_supporter_banners(roof_z)


func _add_xi_supporter_banners(roof_z: float) -> void:
	# Three static cloth-style signs mounted on the front roof fascia,
	# behind the playing surface and above the seated crowd.
	# Keep them distinct from the pitch-side, goal-reactive advertising.
	var messages: Array[String] = ["FORZA MATTHIAS", "FOOTBALL OF MATTHIAS", "REAL ENROQUE"]
	var colors: Array[Color] = [
		Color(0.09, 0.23, 0.43), Color(0.12, 0.15, 0.19), Color(0.43, 0.10, 0.15),
	]
	var inks: Array[Color] = [
		Color(0.91, 0.94, 1.0), Color(0.93, 0.77, 0.41), Color(1.0, 0.91, 0.87),
	]
	var width := minf(4.5, field_width * 0.22)
	for i in range(messages.size()):
		var x := float(i - 1) * field_width * 0.29
		var z := roof_z + 1.225
		var banner := _add_box(Vector3(x, 3.13, z), Vector3(width, 0.34, 0.035), colors[i])
		banner.name = "XISupporterBanner_%d" % i
		banner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cloth := banner.material_override as StandardMaterial3D
		cloth.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var lettering := Label3D.new()
		lettering.name = "XISupporterBannerText_%d" % i
		lettering.text = messages[i]
		lettering.font_size = 48
		lettering.pixel_size = minf(0.0040, width / 640.0)
		lettering.outline_size = 0
		lettering.modulate = inks[i]
		lettering.shaded = false
		lettering.no_depth_test = false
		lettering.position = Vector3(x, 3.13, z + 0.025)
		add_child(lettering)


func _add_benches() -> void:
	# The benches used to sit directly in the playable near-touchline
	# camera foreground. Keep their actual geometry and dimensions, but park
	# them beside the end terraces, beyond near-corner camera sightlines.
	for side_index in range(2):
		var side := -1.0 if side_index == 0 else 1.0
		var x := side * (field_width * 0.5 + 1.0)
		var base := _add_box(
			Vector3(x, 0.20, field_depth * 0.5 + 0.68),
			Vector3(1.7, 0.38, 0.52),
			Color(0.055, 0.070, 0.082)
		)
		base.name = "TouchlineBenchBase_%d" % side_index
		base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var canopy := _add_box(
			Vector3(x, 0.46, field_depth * 0.5 + 0.72),
			Vector3(1.7, 0.08, 0.56),
			Color(0.24, 0.26, 0.28)
		)
		canopy.name = "TouchlineBenchCanopy_%d" % side_index
		canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _add_floodlights() -> void:
	for z_value in [-field_depth * 0.5 - 3.15, field_depth * 0.5 + 3.15]:
		var z: float = float(z_value)
		for side_index in range(2):
			var side := -1.0 if side_index == 0 else 1.0
			# Near-side poles must not obscure the near corner in broadcast.
			# Keep all four existing lights; move only the foreground pair
			# just beyond the actual field/terrace corners.
			var x := side * (
				field_width * 0.5 + 2.5 if z > 0.0
				else field_width * 0.43
			)
			var post := _add_box(
				Vector3(x, 2.55, z), Vector3(0.10, 5.10, 0.10),
				Color(0.20, 0.22, 0.24)
			)
			var bar := _add_box(
				Vector3(x, 5.02, z), Vector3(1.25, 0.12, 0.26),
				Color(0.24, 0.26, 0.29)
			)
			if z > 0.0:
				post.name = "NearCornerFloodlightPost_%d" % side_index
				bar.name = "NearCornerFloodlightBar_%d" % side_index
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(x, 4.90, z)
			lamp.light_color = Color(0.84, 0.90, 1.0)
			lamp.light_energy = 0.72
			if match_node.match_team_size == 11:
				# In daylight the floodlights are secondary, avoiding blue
				# pools across the grass and bright corners.
				lamp.light_energy = 0.24
			lamp.omni_range = 12.0
			lamp.shadow_enabled = false
			add_child(lamp)

func _add_ad_panels() -> void:
	# Match-side signs are intentionally static and lightweight for Godot Web.
	# Distinctive club/studio identities replace the old primary-color blocks;
	# no external sponsors, animated textures, or extra realtime light sources.
	var messages := [
		"FC MATTHIAS", "CHESS FOOTBALL", "SHADOWOPS", "REAL ENROQUE",
		"FC MATTHIAS", "SHADOWOPS", "CHESS FOOTBALL", "REAL ENROQUE",
		"SHADOWOPS", "FC MATTHIAS", "REAL ENROQUE", "CHESS FOOTBALL",
	]
	var accents := [
		Color(0.26, 0.72, 0.91), Color(0.90, 0.69, 0.33),
		Color(0.62, 0.81, 0.89), Color(0.77, 0.41, 0.44),
	]
	ad_default_messages.clear()
	ad_default_accents.clear()
	var panel_count := messages.size()
	var panel_width := field_width / float(panel_count)
	var z := -field_depth * 0.5 - 0.30
	for i in range(panel_count):
		var x := -field_width * 0.5 + panel_width * (float(i) + 0.5)
		var color: Color = accents[i % accents.size()]
		ad_default_messages.append(messages[i])
		ad_default_accents.append(color)
		var panel := _add_box(
			Vector3(x, 0.24, z), Vector3(panel_width - 0.045, 0.43, 0.08),
			Color(0.045, 0.085, 0.124)
		)
		panel.name = "MatchLedPanel_%02d" % i
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Thin top accent is emissive-looking, but does not illuminate the pitch.
		var band := _add_box(
			Vector3(x, 0.462, z + 0.052),
			Vector3(panel_width - 0.055, 0.035, 0.012), color
		)
		band.name = "MatchLedAccent_%02d" % i
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var band_material := band.material_override as StandardMaterial3D
		band_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

		# Front-facing Label3D is visible to the broadcast camera (+Z).
		# The panel's mesh remains an actual stadium object, not HUD UI.
		var sign := Label3D.new()
		sign.name = "MatchLedSign_%02d" % i
		sign.text = messages[i]
		sign.font_size = 47
		sign.pixel_size = 0.0050
		sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sign.modulate = Color(0.97, 0.98, 1.0)
		sign.shaded = false
		sign.no_depth_test = false
		sign.position = Vector3(x, 0.253, z + 0.061)
		add_child(sign)


func _sync_goal_ad_panels() -> void:
	# Only the authoritative match announcement triggers this diegetic
	# celebration. A transition restores the original sponsor content exactly
	# once, so no per-frame churn, overlays, or made-up result data.
	var announcement := String(match_node.last_goal_text)
	var scoring_team := -1
	if announcement.begins_with("GOAL · FC Matthias"):
		scoring_team = 0
	elif announcement.begins_with("GOAL · Real Enroque"):
		scoring_team = 1
	if scoring_team == ad_last_goal_team:
		return
	ad_last_goal_team = scoring_team
	var winning_name := "FC MATTHIAS" if scoring_team == 0 else "REAL ENROQUE"
	var winning_accent := (
		Color(0.24, 0.70, 0.97) if scoring_team == 0
		else Color(0.96, 0.35, 0.38)
	)
	for index in range(ad_default_messages.size()):
		var board := get_node_or_null("MatchLedSign_%02d" % index) as Label3D
		if board != null:
			board.text = (
				("GOOOL!" if index % 2 == 0 else winning_name)
				if scoring_team >= 0 else ad_default_messages[index]
			)
		var accent_mesh := get_node_or_null("MatchLedAccent_%02d" % index) as MeshInstance3D
		if accent_mesh != null:
			var accent_mat := accent_mesh.material_override as StandardMaterial3D
			if accent_mat != null:
				accent_mat.albedo_color = (
					winning_accent if scoring_team >= 0 else ad_default_accents[index]
				)

func _add_crowd() -> void:
	# The grandstand is one authored crowd, not 170 individual shadow-casting
	# boxes. Shared 3D instances keep WebGL draw calls and memory predictable.
	var rows := 5
	var seats := 34
	var bodies := MultiMesh.new()
	bodies.transform_format = MultiMesh.TRANSFORM_3D
	bodies.use_colors = true
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.21, 0.24, 0.14)
	bodies.mesh = body_mesh
	var heads := MultiMesh.new()
	heads.transform_format = MultiMesh.TRANSFORM_3D
	heads.use_colors = true
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.075
	head_mesh.height = 0.15
	head_mesh.radial_segments = 8
	head_mesh.rings = 4
	heads.mesh = head_mesh

	# Leave two clearly readable stair aisles; crowd positions remain static,
	# deterministic and visually separate from footballers and the field.
	var crowd_positions: Array[Vector3] = []
	var body_colors: Array[Color] = []
	var head_colors: Array[Color] = []
	for row in range(rows):
		for seat in range(seats):
			if seat in [10, 11, 22, 23]:
				continue
			var ratio := (float(seat) + 0.5) / float(seats)
			var x := lerpf(-field_width * 0.47, field_width * 0.47, ratio)
			var y := 0.43 + float(row) * 0.38
			var z := -field_depth * 0.5 - 1.02 - float(row) * 0.48
			crowd_positions.append(Vector3(x, y, z))
			var palette := (seat + row * 3) % 9
			var shirt := Color(0.24, 0.29, 0.36)
			if palette in [0, 4]:
				shirt = Color(0.13, 0.37, 0.70)
			elif palette in [1, 6]:
				shirt = Color(0.49, 0.15, 0.21)
			elif palette == 2:
				shirt = Color(0.69, 0.53, 0.18)
			elif palette == 5:
				shirt = Color(0.55, 0.59, 0.65)
			if match_node.match_team_size == 11:
				# Recognizable home/away sections, with neutral clothing mixed
				# in. Deterministic: never consume the simulation's RNG.
				var section_pattern := (seat * 7 + row * 11) % 13
				if section_pattern < 8:
					shirt = Color(0.17, 0.39, 0.68) if seat < 22 else Color(0.56, 0.19, 0.25)
				var tone := 0.86 + float((seat * 3 + row * 7) % 9) * 0.025
				shirt = Color(shirt.r * tone, shirt.g * tone, shirt.b * tone, shirt.a)
			body_colors.append(shirt)
			head_colors.append(
				Color(0.49, 0.34, 0.26) if (seat + row) % 3 == 0
				else Color(0.64, 0.51, 0.39) if (seat + row) % 3 == 1
				else Color(0.33, 0.29, 0.27)
			)
	bodies.instance_count = crowd_positions.size()
	heads.instance_count = crowd_positions.size()
	for i in range(crowd_positions.size()):
		var body_position := crowd_positions[i]
		var body_basis := Basis.IDENTITY
		var head_offset := Vector3(0.0, 0.18, 0.0)
		if match_node.match_team_size == 11:
			# Slight silhouette differences, not duplicated identical torsos.
			# Anchor the body bottom; keep the head attached at every scale.
			var height_scale := 0.92 + float((i * 7) % 11) * 0.016
			var width_scale := 0.94 + float((i * 3) % 7) * 0.020
			body_basis = Basis.from_scale(Vector3(width_scale, height_scale, 1.0))
			body_position.y += 0.12 * (height_scale - 1.0)
			head_offset.y *= height_scale
		bodies.set_instance_transform(i, Transform3D(body_basis, body_position))
		bodies.set_instance_color(i, body_colors[i])
		heads.set_instance_transform(
			i, Transform3D(Basis.IDENTITY, body_position + head_offset)
		)
		heads.set_instance_color(i, head_colors[i])
	_add_crowd_instances("GrandstandCrowdBodies", bodies)
	_add_crowd_instances("GrandstandCrowdHeads", heads)
	if match_node.match_team_size == 11:
		xi_crowd_bodies = bodies
		xi_crowd_heads = heads
		xi_crowd_body_rest.clear()
		xi_crowd_head_rest.clear()
		for i in range(bodies.instance_count):
			xi_crowd_body_rest.append(bodies.get_instance_transform(i))
			xi_crowd_head_rest.append(heads.get_instance_transform(i))

	# Warm, unlit tread edges give both stair aisles depth without extra lights.
	# No light/shadow changes on the playing field or canonical player sprites.
	var treads := MultiMesh.new()
	treads.transform_format = MultiMesh.TRANSFORM_3D
	var tread_mesh := BoxMesh.new()
	tread_mesh.size = Vector3(0.52, 0.035, 0.10)
	treads.mesh = tread_mesh
	treads.instance_count = rows * 2
	for row in range(rows):
		for aisle in range(2):
			var middle_seat := 10.5 if aisle == 0 else 22.5
			var x := lerpf(-field_width * 0.47, field_width * 0.47, (middle_seat + 0.5) / float(seats))
			var y := 0.45 + float(row) * 0.39
			var z := -field_depth * 0.5 - 0.82 - float(row) * 0.49
			treads.set_instance_transform(
				row * 2 + aisle, Transform3D(Basis.IDENTITY, Vector3(x, y, z))
			)
	var tread_instance := MultiMeshInstance3D.new()
	tread_instance.name = "GrandstandAisleTreads"
	tread_instance.multimesh = treads
	var amber := _material(Color(0.91, 0.62, 0.25))
	amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tread_instance.material_override = amber
	tread_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tread_instance)

func _sync_xi_crowd_goal_reaction() -> void:
	if xi_crowd_bodies == null or xi_crowd_heads == null:
		return
	# Reuse the real goal announcement and restart clock. No wall-clock
	# animation, simulation RNG, or synthetic events. Pausing freezes it.
	var team: int = ad_last_goal_team if match_node.goal_restart_active else -1
	var phase: int = (
		ceili(maxf(0.0, float(match_node.goal_restart_seconds_remaining)) * 3.0)
		if team >= 0 else -1
	)
	if team == xi_crowd_reacting_team and phase == xi_crowd_reaction_phase:
		return
	var previous_team := xi_crowd_reacting_team
	xi_crowd_reacting_team = team
	xi_crowd_reaction_phase = phase
	# Only phase edges update transforms, never each rendered frame.
	# Shift each selected body/head pair together from its exact rest pose.
	# The split follows the second aisle and the supporter color sections.
	for i in range(xi_crowd_body_rest.size()):
		var body := xi_crowd_body_rest[i]
		var sector := 0 if body.origin.x < field_width * 0.14 else 1
		if sector != team and sector != previous_team:
			continue
		var head := xi_crowd_head_rest[i]
		if sector == team and phase > 0 and (i + phase) % 3 == 0:
			body.origin.y += 0.15
			head.origin.y += 0.15
		xi_crowd_bodies.set_instance_transform(i, body)
		xi_crowd_heads.set_instance_transform(i, head)


func _add_crowd_instances(label: String, instances: MultiMesh) -> void:
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = instances
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _add_penalty_box(right_side: bool, color: Color) -> void:
	var width := ChessFootballMath.penalty_area_depth(match_node.match_pitch) * WORLD_SCALE
	var depth := ChessFootballMath.penalty_area_half_width(match_node.match_pitch) * 2.0 * WORLD_SCALE
	var edge_x := field_width * 0.5 if right_side else -field_width * 0.5
	var center_x := edge_x - width * 0.5 if right_side else edge_x + width * 0.5
	var inner_x := edge_x - width if right_side else edge_x + width
	_add_box(Vector3(center_x, 0.022, -depth * 0.5), Vector3(width, 0.03, 0.04), color)
	_add_box(Vector3(center_x, 0.022, depth * 0.5), Vector3(width, 0.03, 0.04), color)
	_add_box(Vector3(inner_x, 0.022, 0.0), Vector3(0.04, 0.03, depth), color)
	var penalty_spot_x := (
		edge_x - ChessFootballMath.penalty_spot_depth(match_node.match_pitch) * WORLD_SCALE
		if right_side
		else edge_x + ChessFootballMath.penalty_spot_depth(match_node.match_pitch) * WORLD_SCALE
	)
	_add_box(Vector3(penalty_spot_x, 0.024, 0.0), Vector3(0.11, 0.025, 0.11), color)

func _add_goal_area_markings(right_side: bool, color: Color) -> void:
	# Both modes use the selected pitch geometry shared with the referee.
	var right_name := "Right" if right_side else "Left"
	var side := -1.0 if right_side else 1.0
	var edge_x := side * -field_width * 0.5
	var goal_area_depth := ChessFootballMath.goal_area_depth(match_node.match_pitch) * WORLD_SCALE
	var goal_area_half_width := ChessFootballMath.goal_area_half_width(match_node.match_pitch) * WORLD_SCALE
	var inner_x := edge_x + side * goal_area_depth
	var mid_x := edge_x + side * goal_area_depth * 0.5
	var line_thickness := 0.035

	for z_side in [-1.0, 1.0]:
		var mark := _add_box(
			Vector3(mid_x, 0.027, z_side * goal_area_half_width),
			Vector3(goal_area_depth, 0.026, line_thickness), color
		)
		mark.name = "GoalArea%sSide%s" % [right_name, "Near" if z_side > 0.0 else "Far"]
	var inner := _add_box(
		Vector3(inner_x, 0.027, 0.0),
		Vector3(line_thickness, 0.026, goal_area_half_width * 2.0), color
	)
	inner.name = "GoalArea%sInner" % right_name

	# Arc is clipped to the part outside the penalty rectangle. The centre of
	# the D is exactly the marked penalty spot; its ends touch the box edge.
	var arc_radius := ChessFootballMath.penalty_arc_radius(match_node.match_pitch) * WORLD_SCALE
	var spot_x := edge_x + side * ChessFootballMath.penalty_spot_depth(match_node.match_pitch) * WORLD_SCALE
	var box_gap := (
		ChessFootballMath.penalty_area_depth(match_node.match_pitch) - ChessFootballMath.penalty_spot_depth(match_node.match_pitch)
	) * WORLD_SCALE
	var cutoff_angle := acos(box_gap / arc_radius)
	var arc_mesh := ImmediateMesh.new()
	arc_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in range(33):
		var angle := lerpf(-cutoff_angle, cutoff_angle, float(i) / 32.0)
		arc_mesh.surface_add_vertex(
			Vector3(
				spot_x + side * cos(angle) * arc_radius,
				0.038,
				sin(angle) * arc_radius
			)
		)
	arc_mesh.surface_end()
	var penalty_arc := MeshInstance3D.new()
	penalty_arc.name = "PenaltyArc%s" % right_name
	penalty_arc.mesh = arc_mesh
	var arc_material := StandardMaterial3D.new()
	arc_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arc_material.albedo_color = color
	penalty_arc.material_override = arc_material
	penalty_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(penalty_arc)

func _add_center_circle(color: Color) -> void:
	var mesh := ImmediateMesh.new()
	var radius := ChessFootballMath.center_circle_radius(match_node.match_pitch) * WORLD_SCALE
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in range(49):
		var angle := TAU * float(i) / 48.0
		mesh.surface_add_vertex(Vector3(cos(angle) * radius, 0.035, sin(angle) * radius))
	mesh.surface_end()
	var circle := MeshInstance3D.new()
	circle.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	circle.material_override = material
	add_child(circle)

func _build_goals() -> void:
	var goal_half := ChessFootballMath.goal_post_center_half_width(match_node.match_pitch) * WORLD_SCALE
	var post_height := ChessFootballMath.goal_bar_world_height(match_node.match_pitch)
	var post := ChessFootballMath.goal_post_thickness(match_node.match_pitch)
	var depth := 1.00
	var white := Color(0.95, 0.96, 0.94)
	var net_color := Color(0.58, 0.63, 0.66)
	for side_value in [-1.0, 1.0]:
		var side: float = float(side_value)
		var x: float = side * field_width * 0.5
		var back_x: float = x + side * depth
		for z_value in [-goal_half, goal_half]:
			var z: float = float(z_value)
			_add_box(Vector3(x, post_height * 0.5, z), Vector3(post, post_height, post), white)
			_add_box(Vector3(back_x, post_height * 0.5, z), Vector3(post * 0.65, post_height, post * 0.65), net_color)
			_add_box(Vector3((x + back_x) * 0.5, post_height, z), Vector3(depth, post * 0.65, post * 0.65), net_color)
			_add_box(Vector3((x + back_x) * 0.5, 0.045, z), Vector3(depth, post * 0.55, post * 0.55), net_color)
		_add_box(Vector3(x, post_height, 0.0), Vector3(post, post, goal_half * 2.0 + post), white)
		_add_box(Vector3(back_x, post_height, 0.0), Vector3(post * 0.65, post * 0.65, goal_half * 2.0), net_color)
		_add_box(Vector3(back_x, 0.045, 0.0), Vector3(post * 0.55, post * 0.55, goal_half * 2.0), net_color)
		# Fine netting is one line-mesh draw per goal. Never add physics bodies:
		# gameplay goal-mouth checks stay owned by ChessFootballMath.
		_add_goal_net_grid(x, back_x, goal_half, post_height, side < 0.0)

func _add_net_segment(net: ImmediateMesh, from_point: Vector3, to_point: Vector3) -> void:
	net.surface_add_vertex(from_point)
	net.surface_add_vertex(to_point)

func _add_goal_net_grid(
	front_x: float, back_x: float, half_width: float, height: float, is_left: bool
) -> void:
	var net := ImmediateMesh.new()
	net.surface_begin(Mesh.PRIMITIVE_LINES)
	# Vertical and horizontal strands across the back of the goal.
	for z_index in range(17):
		var z := lerpf(-half_width, half_width, float(z_index) / 16.0)
		_add_net_segment(net, Vector3(back_x, 0.05, z), Vector3(back_x, height, z))
		_add_net_segment(net, Vector3(front_x, height, z), Vector3(back_x, height, z))
	for y_index in range(11):
		var y := lerpf(0.05, height, float(y_index) / 10.0)
		_add_net_segment(net, Vector3(back_x, y, -half_width), Vector3(back_x, y, half_width))
		# Side panels keep a clean opening between the front goalposts.
		for edge in [-half_width, half_width]:
			_add_net_segment(net, Vector3(front_x, y, edge), Vector3(back_x, y, edge))
	# Complete both side panels and the roof, rather than a few thick rails.
	for depth_index in range(7):
		var net_x := lerpf(front_x, back_x, float(depth_index) / 6.0)
		_add_net_segment(
			net, Vector3(net_x, height, -half_width), Vector3(net_x, height, half_width)
		)
		for edge in [-half_width, half_width]:
			_add_net_segment(net, Vector3(net_x, 0.05, edge), Vector3(net_x, height, edge))
	net.surface_end()
	var instance := MeshInstance3D.new()
	instance.name = "GoalNetLeft" if is_left else "GoalNetRight"
	instance.mesh = net
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.68, 0.74, 0.78)
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

# The XI quad always reuses the live sprite driver's canonical frame,
# including real idle, run direction and action poses while R2 is offline.
# Nearest filtering and the lowered alpha threshold on the quad preserve
# those local sprites at full-pitch zoom (the regression is pixel-tested).
# A tactical camera looks steeply downward; an upright FIXED_Y billboard
# looks like a flattened scrap of cloth from above. Use a camera-facing
# billboard there, but translate its centre so the actual boot pixel stays
# on exactly the same ground point as the upright broadcast billboard.
# All offsets are presentation-only and are recalculated each frame.
# The frame's lowest opaque pixel is not directly beneath its centre when
# the runner leans. Resolve that *rotated* boot pixel in billboard space,
# then shift the quad so it stays at the same world-ground point as the
# static contact shadow. FIXED_Y broadcast has a horizontal right axis;
# camera-facing tactical uses the full camera up/right basis.
# Caller supplies the FINAL perspective-corrected Y scale. No GPU readback.
static func xi_rotated_foot_anchor_offset(
	view_camera: Camera3D, frame: Texture2D, pixel_size: float,
	scale_y: float, tilt_radians: float, tactical: bool
) -> Vector3:
	if view_camera == null or frame == null:
		return Vector3.ZERO
	var foot_pixels: float = ChessFootballSpriteBank.frame_bottom(frame) - float(frame.get_height()) * 0.5
	var foot_extent: float = foot_pixels * pixel_size * scale_y
	var right_axis: Vector3 = view_camera.global_transform.basis.x.normalized()
	var up_axis := Vector3.UP
	if tactical:
		up_axis = view_camera.global_transform.basis.y.normalized()
	else:
		# A fixed-Y billboard never pitches its local horizontal axis.
		right_axis.y = 0.0
		right_axis = right_axis.normalized()
	var rotated_up := up_axis * cos(tilt_radians) - right_axis * sin(tilt_radians)
	return (rotated_up - Vector3.UP) * foot_extent


# Camera-facing explicit basis with roll preserved. The up vector is
# identical to the one used by xi_rotated_foot_anchor_offset, so the
# authored boot baseline remains anchored when shader billboarding is off.
static func xi_fallen_raster_basis(
	view_camera: Camera3D, roll: float, body_scale: Vector3, tactical: bool
) -> Basis:
	var right_axis: Vector3 = view_camera.global_transform.basis.x.normalized()
	var up_axis: Vector3 = view_camera.global_transform.basis.y.normalized() if tactical else Vector3.UP
	if not tactical:
		right_axis.y = 0.0
		right_axis = right_axis.normalized()
	var rolled_right: Vector3 = right_axis * cos(roll) + up_axis * sin(roll)
	var rolled_up: Vector3 = up_axis * cos(roll) - right_axis * sin(roll)
	var normal: Vector3 = right_axis.cross(up_axis).normalized()
	return Basis(rolled_right * body_scale.x, rolled_up * body_scale.y, normal * body_scale.z)


# Compatibility helper: zero-lean tactical stance uses the same anchor.
static func xi_tactical_foot_anchor_offset(
	view_camera: Camera3D, frame: Texture2D, pixel_size: float, scale_y: float
) -> Vector3:
	return xi_rotated_foot_anchor_offset(view_camera, frame, pixel_size, scale_y, 0.0, true)


# Paint contrasting ink into an IMAGE COPY of the authenticated rear
# raster frame. The digit pixels sit inside the visible jersey torso
# itself, so they move/scale with the runner and cannot float off the shirt.
# Front/side/pass frames and all source atlas ImageTextures remain untouched.
# This is presentation only; neither roster scoring nor ball physics reads it.
# Returns {} when this frame shows no number, otherwise the shared number
# texture and the ink rectangle in source-frame pixels.
func _xi_rear_number(
	player: Footballer, source: Texture2D, animation: StringName
) -> Dictionary:
	if source == null or player.shirt_number < 1 or player.shirt_number > 99:
		return {}
	var name := String(animation)
	if not (name.ends_with("_back") or name.ends_with("_back_diagonal")):
		return {}
	var key := str(source.get_instance_id()) + ":" + str(player.shirt_number) + ":" + str(player.team_id)
	if rear_number_placements.has(key):
		return rear_number_placements[key]
	var source_id: int = source.get_instance_id()
	var image: Image = rear_shirt_source_image_cache.get(source_id)
	if image == null:
		image = source.get_image()
		if image != null and not image.is_empty():
			rear_shirt_source_image_cache[source_id] = image
	if image == null or image.is_empty():
		return {}
	var used: Rect2i = image.get_used_rect()
	if used.size.y < 28 or used.size.x < 20:
		return {}
	var glyph_scale: int = clampi(roundi(float(used.size.y) / 46.0), 2, 4)
	if ChessFootballSpriteBank.is_smooth_frame(source):
		# Averaged strokes need the extra texel to stay legible at match zoom.
		# Two thick digits would not fit between the arms.
		glyph_scale = 4 if player.shirt_number < 10 else 3
	var digits := str(player.shirt_number)
	var ink_width: int = digits.length() * 3 * glyph_scale + (digits.length() - 1) * glyph_scale
	var initial_x: int = used.position.x + (used.size.x - ink_width) / 2
	# Equal candidates keep the first one, so the centred position goes first.
	# Some running frames tilt the jersey within the image. Search a small
	# torso-only region for a consistent, opaque backing before printing: never
	# paint empty padding, hair, or skin by assuming one fixed anchor.
	var best_score: int = -1
	var best_light_ink := false
	var x_left: int = initial_x
	var y_top: int = used.position.y + roundi(float(used.size.y) * 0.33) - (5 * glyph_scale) / 2
	for torso_fraction in [0.26, 0.30, 0.34, 0.38, 0.42, 0.46]:
		for horizontal_shift in [0, -4, 4, -8, 8]:
			var candidate_x: int = initial_x + horizontal_shift
			var candidate_y: int = used.position.y + roundi(
				float(used.size.y) * torso_fraction
			) - (5 * glyph_scale) / 2
			var opaque_samples := 0
			var dark_samples := 0
			var light_samples := 0
			for digit_index in range(digits.length()):
				var sample_glyph: String = SHIRT_DIGITS.get(digits.substr(digit_index, 1), "")
				for row in range(5):
					for col in range(3):
						if sample_glyph.substr(row * 3 + col, 1) != "1":
							continue
						var test_x: int = candidate_x + (digit_index * 4 + col) * glyph_scale + glyph_scale / 2
						var test_y: int = candidate_y + row * glyph_scale + glyph_scale / 2
						if test_x < 0 or test_x >= image.get_width() or test_y < 0 or test_y >= image.get_height():
							continue
						var sample: Color = image.get_pixel(test_x, test_y)
						if sample.a >= 0.30:
							opaque_samples += 1
							var luminance := sample.r * 0.2126 + sample.g * 0.7152 + sample.b * 0.0722
							if luminance < 0.45:
								dark_samples += 1
							else:
								light_samples += 1
			# Prioritize opaque coverage and a consistent backing; break
			# ties by the original search order, not bright highlights.
			var candidate_score := opaque_samples * 8 + maxi(dark_samples, light_samples)
			if candidate_score > best_score:
				best_score = candidate_score
				best_light_ink = dark_samples > light_samples
				x_left = candidate_x
				y_top = candidate_y
	var placement := {}
	if best_score >= 8:
		var ink := Color(0.025, 0.070, 0.155, 1.0)
		if best_light_ink:
			ink = Color(0.94, 0.79, 0.36, 1.0) if player.team_id == 0 else Color(0.96, 0.97, 0.99, 1.0)
		placement = {
			"texture": _rear_number_texture(digits, glyph_scale, ink),
			"ink": Rect2i(x_left, y_top, ink_width, 5 * glyph_scale),
			"frame": image.get_size(),
		}
	# Remember an unpaintable frame too, instead of scanning it every time
	# that gait pose returns during play.
	rear_number_placements[key] = placement
	return placement


static func _number_canvas_origin(ink_size: Vector2i) -> Vector2i:
	return (NUMBER_CANVAS - ink_size) / 2


func _rear_number_texture(digits: String, glyph_scale: int, ink: Color) -> ImageTexture:
	var key := "%s:%d:%s" % [digits, glyph_scale, ink.to_html()]
	if rear_number_textures.has(key):
		return rear_number_textures[key]
	var image := Image.create(NUMBER_CANVAS.x, NUMBER_CANVAS.y, false, Image.FORMAT_RGBA8)
	# Same colour everywhere, so reduced levels only fade the edge alpha.
	image.fill(Color(ink.r, ink.g, ink.b, 0.0))
	var origin := _number_canvas_origin(Vector2i((digits.length() * 4 - 1) * glyph_scale, 5 * glyph_scale))
	for index in range(digits.length()):
		var glyph: String = SHIRT_DIGITS.get(digits.substr(index, 1), "")
		for cell in range(glyph.length()):
			if glyph.substr(cell, 1) == "1":
				image.fill_rect(Rect2i(
					origin.x + (index * 4 + cell % 3) * glyph_scale,
					origin.y + (cell / 3) * glyph_scale, glyph_scale, glyph_scale
				), ink)
	var texture := ChessFootballSpriteBank.smooth_frame_texture(image, true)
	rear_number_textures[key] = texture
	return texture


# UV2 shift that brings the number texture's ink onto the shirt. A mirrored
# body shows its shirt at the mirrored position; the digits keep reading
# left to right because only the body's UV is flipped.
static func xi_rear_number_offset(placement: Dictionary, mirrored: bool) -> Vector3:
	var ink: Rect2i = placement["ink"]
	var frame: Vector2i = placement["frame"]
	var left: int = frame.x - ink.end.x if mirrored else ink.position.x
	var origin := _number_canvas_origin(ink.size)
	return Vector3(
		float(origin.x - left) / float(NUMBER_CANVAS.x),
		float(origin.y - ink.position.y) / float(NUMBER_CANVAS.y), 0.0
	)


func _blank_number() -> ImageTexture:
	if _blank_number_texture == null:
		var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		image.fill(Color(1.0, 1.0, 1.0, 0.0))
		_blank_number_texture = ChessFootballSpriteBank.smooth_frame_texture(image, true)
	return _blank_number_texture


func _apply_rear_number(canvas: StandardMaterial3D, placement: Dictionary, mirrored: bool) -> void:
	var texture: Texture2D = _blank_number() if placement.is_empty() else placement["texture"]
	if canvas.detail_albedo != texture:
		canvas.detail_albedo = texture
	if placement.is_empty():
		return
	var offset := xi_rear_number_offset(placement, mirrored)
	if canvas.uv2_offset != offset:
		canvas.uv2_offset = offset


func _xi_frame_texture(_player: Footballer, driver: AnimatedSprite3D) -> Texture2D:
	var frames := driver.sprite_frames
	if frames.has_animation(driver.animation):
		var count := frames.get_frame_count(driver.animation)
		if count > 0:
			return frames.get_frame_texture(driver.animation, clampi(driver.frame, 0, count - 1))
	# Fail closed to the known local raster if a transitional state names a
	# missing animation; never substitute a geometric placeholder.
	var run_count := frames.get_frame_count(&"run")
	if run_count > 0:
		return frames.get_frame_texture(&"run", driver.frame % run_count)
	return null


# XI-only raster mirrors the existing AnimatedSprite3D clock and atlas.
# Initialize after the 3D scene entered the tree, exactly like the real
# 22-actor visual diagnostic. The shipped 5v5 has no extra raster nodes.
# In XI, Godot's GLES3 Sprite3D batches intermittently skip distant bodies.
# A textured QuadMesh always renders the bundled canonical atlas and can
# optionally receive verified R2 frames. No sculpt or placeholder fallback.
# The hidden AnimatedSprite3D remains the animation clock.
func _build_xi_quad_bodies() -> void:
	if match_node.match_team_size != 11:
		return
	for team in match_node.teams:
		for player in team:
			var key: int = int(player.get_instance_id())
			var driver: AnimatedSprite3D = player_sprites.get(key)
			var proxy: Node3D = player_nodes.get(key)
			assert(driver != null and proxy != null)
			var frame_texture: Texture2D = _xi_frame_texture(player, driver)
			var panel := QuadMesh.new()
			panel.size = Vector2(frame_texture.get_width(), frame_texture.get_height()) * driver.pixel_size
			# Unpadded UV2 spans the body cell exactly; it places the number.
			panel.uv2_padding = 0.0
			panel.add_uv2 = true
			var material := StandardMaterial3D.new()
			material.albedo_texture = frame_texture
			# Always on, with an empty texture when there is no number, so
			# turning around never compiles another shader during play.
			material.detail_enabled = true
			material.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
			material.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			material.detail_albedo = _blank_number()
			material.albedo_color = driver.modulate
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			# The bundled legacy atlas has thin opaque strokes surrounded by
			# transparent padding. Linear mipmap averaging can reduce distant
			# actors below the alpha cutout threshold, effectively erasing them.
			# Preserve a texel-aligned silhouette at XI broadcast/tactical zoom.
			material.alpha_scissor_threshold = XI_PIXEL_ALPHA_SCISSOR
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			# Rotate only around world Y. A fully camera-facing billboard
			# tilts back with the broadcast camera and lifts the visible boots
			# away from the real grass contact/shadow point on distant players.
			material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
			# Critical: Godot billboard shaders discard MeshInstance3D.scale
			# unless KEEP_SCALE is enabled. Earlier per-view and depth corrections
			# changed sprite/quad transforms but NOT the visible pixel silhouette.
			# Keep the real authored scale in BOTH fixed-Y broadcast and full
			# camera-facing tactical modes. The foot anchor already uses it.
			material.billboard_keep_scale = true
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			# Prevent a distant, vertical raster body from sinking into turf
			# when the full-pitch aerial camera intersects the field depth.
			material.no_depth_test = true
			var quad := MeshInstance3D.new()
			quad.name = "XI_RasterBody"
			quad.mesh = panel
			quad.material_override = material
			quad.position = driver.position
			quad.rotation = driver.rotation
			quad.scale = driver.scale
			quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			proxy.add_child(quad)
			xi_raster_meshes[key] = quad
			# One visible body per actor: use the bundled canonical raster even
			# when optional R2 is offline. Keep the legacy sculpt hidden so
			# switching R2 frames never exposes a second body or a mannequin.
			var sculpt := xi_actor_models.get(key) as Node3D
			if sculpt != null:
				sculpt.hide()
			driver.hide()


func _build_xi_actor_sculpt(root: Node3D, player: Footballer) -> void:
	var model := Node3D.new()
	model.name = "XI_KitSculpt"
	var jersey := _material(player.team_color, 0.86)
	var shorts := _material(player.team_color.darkened(0.38), 0.91)
	var skin := _material(Color(0.69, 0.48, 0.33), 0.92)
	var boots := _material(Color(0.035, 0.046, 0.063), 0.90)
	var torso := MeshInstance3D.new()
	torso.name = "Jersey"
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.24
	body_mesh.bottom_radius = 0.19
	body_mesh.height = 0.58
	torso.mesh = body_mesh
	torso.position.y = 0.69
	torso.material_override = jersey
	torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(torso)
	var head := MeshInstance3D.new()
	head.name = "Head"
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.15
	head_mesh.height = 0.30
	head.mesh = head_mesh
	head.position.y = 1.13
	head.material_override = skin
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(head)
	for sign in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		var leg_mesh := CylinderMesh.new()
		leg_mesh.top_radius = 0.097
		leg_mesh.bottom_radius = 0.072
		leg_mesh.height = 0.48
		leg.mesh = leg_mesh
		leg.position = Vector3(sign * 0.12, 0.24, 0.0)
		leg.material_override = shorts
		leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(leg)
		var shoe := MeshInstance3D.new()
		var shoe_mesh := BoxMesh.new()
		shoe_mesh.size = Vector3(0.18, 0.095, 0.29)
		shoe.mesh = shoe_mesh
		shoe.position = Vector3(sign * 0.12, 0.055, -0.045)
		shoe.material_override = boots
		shoe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(shoe)
	root.add_child(model)
	xi_actor_models[int(player.get_instance_id())] = model


func _soft_contact_shadow_material() -> ShaderMaterial:
	if _contact_shadow_material != null:
		return _contact_shadow_material
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float strength : hint_range(0.0, 1.0) = 0.27;
uniform float retro_hd_contact = 0.0;
void fragment() {
	vec2 offset = (UV - vec2(0.5)) * 2.0;
	float distance_to_center = length(offset);
	float feather = 1.0 - smoothstep(0.05, 1.0, distance_to_center);
	ALBEDO = vec3(0.018, 0.025, 0.019);
	ALPHA = feather * feather * strength;
	if (retro_hd_contact > 0.5) {
		// Compact boot contact plus a wider, softer penumbra, within
		// the existing quad. Keep the centre under the authored feet.
		float core = 1.0 - smoothstep(0.02, 0.48, distance_to_center);
		ALPHA = strength * (0.62 * feather * feather + 0.38 * core);
	}
}
"""
	_contact_shadow_material = ShaderMaterial.new()
	_contact_shadow_material.shader = shader
	if match_node != null and match_node.match_team_size == 11:
		_contact_shadow_material.set_shader_parameter("strength", 0.39)
		_contact_shadow_material.set_shader_parameter("retro_hd_contact", 1.0)
	return _contact_shadow_material


static func outfield_display_scale(team_size: int, role: String) -> float:
	return XI_OUTFIELD_BODY_SCALE if team_size == 11 and role != "keeper" else 1.0


func _build_player_proxies() -> void:
	for team in match_node.teams:
		for player in team:
			var root := Node3D.new()
			root.name = "Player3D_%d_%d" % [player.team_id, player.squad_index]

			var sprite := AnimatedSprite3D.new()
			sprite.name = "Sprite"
			sprite.sprite_frames = ChessFootballSpriteBank.build_frames(
				player.team_id,
				player.role,
				player.squad_index,
				true,
			)
			sprite.centered = true
			sprite.pixel_size = PLAYER_PIXEL_SIZE * outfield_display_scale(match_node.match_team_size, player.role)
			sprite.position.y = PLAYER_BASE_Y
			sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			# Avoid blended transparent quads looking like ghosts in WebGL.
			# Raster footballers should render opaque body pixels, without pitch lighting.
			sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sprite.alpha_scissor_threshold = 0.12
			sprite.shaded = false
			sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sprite.flip_h = player.team_id == 1
			sprite.play("idle")
			root.add_child(sprite)
			if match_node.match_team_size == 11:
				_build_xi_actor_sculpt(root, player)
			if player.role == "keeper":
				keeper_catch_rigs[int(player.get_instance_id())] = _build_keeper_catch_rig(root, player.team_id)

			# One feathered ground decal per player, no ink-black cylinder
			# and no baked shadow attached to the animated body texture.
			var shadow := MeshInstance3D.new()
			shadow.name = "ContactShadow"
			var shadow_mesh := QuadMesh.new()
			shadow_mesh.size = Vector2(0.74, 0.46) * outfield_display_scale(match_node.match_team_size, player.role)
			shadow.mesh = shadow_mesh
			shadow.rotation.x = -PI * 0.5
			shadow.position.y = 0.012
			shadow.material_override = _soft_contact_shadow_material()
			shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(shadow)

			var active_disc := MeshInstance3D.new()
			active_disc.name = "ActiveDisc"
			var disc_mesh := TorusMesh.new()
			disc_mesh.inner_radius = 0.40
			disc_mesh.outer_radius = 0.48
			active_disc.mesh = disc_mesh
			active_disc.position.y = 0.035
			active_disc.material_override = _material(Color(1.0, 0.72, 0.16), 0.32)
			active_disc.visible = false
			root.add_child(active_disc)

			# Only during a playable human corner/throw: show which outfield
			# teammates can receive a tap. This is passive 3D decoration, never
			# a new input or match-state authority. Keep it separate from the
			# existing amber controlled-player ring.
			var receiver_disc := MeshInstance3D.new()
			receiver_disc.name = "SetPieceReceiverDisc"
			var receiver_mesh := TorusMesh.new()
			receiver_mesh.inner_radius = 0.59
			receiver_mesh.outer_radius = 0.67
			receiver_disc.mesh = receiver_mesh
			receiver_disc.position.y = 0.045
			receiver_disc.material_override = _material(Color(0.30, 0.92, 0.83), 0.34)
			receiver_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			receiver_disc.visible = false
			root.add_child(receiver_disc)

			var stamina_back := MeshInstance3D.new()
			stamina_back.name = "StaminaBack"
			var stamina_back_mesh := BoxMesh.new()
			stamina_back_mesh.size = Vector3(STAMINA_BAR_WIDTH + 0.06, 0.028, STAMINA_BAR_DEPTH + 0.04)
			stamina_back.mesh = stamina_back_mesh
			stamina_back.position = Vector3(0.0, 0.040, STAMINA_BAR_Z)
			stamina_back.material_override = _material(Color(0.025, 0.030, 0.032), 0.95)
			stamina_back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stamina_back.visible = false
			root.add_child(stamina_back)

			var stamina_fill := MeshInstance3D.new()
			stamina_fill.name = "StaminaFill"
			var stamina_fill_mesh := BoxMesh.new()
			stamina_fill_mesh.size = Vector3(STAMINA_BAR_WIDTH, 0.034, STAMINA_BAR_DEPTH)
			stamina_fill.mesh = stamina_fill_mesh
			stamina_fill.position = Vector3(0.0, 0.058, STAMINA_BAR_Z)
			stamina_fill.material_override = _material(Color(1.0, 0.72, 0.16), 0.45)
			stamina_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stamina_fill.visible = false
			root.add_child(stamina_fill)

			add_child(root)
			player_nodes[player.get_instance_id()] = root
			player_sprites[player.get_instance_id()] = sprite
			player_ground_parts[player.get_instance_id()] = [shadow, active_disc, receiver_disc, stamina_back, stamina_fill]


# The canonical keeper sprite remains untouched. A low-poly visual grip
# only appears while the keeper actually possesses the ball. Its narrow shirt
# sleeves lead into dark glove backs and smaller painted palms: no floating
# yellow spheres or thick tubular forearms at broadcast distance.
func _xi_authored_keeper_grip_target(keeper: Footballer, fallback: Vector3, mode: String) -> Vector3:
	var key := int(keeper.get_instance_id())
	var sprite: AnimatedSprite3D = player_sprites.get(key)
	var quad: MeshInstance3D = xi_raster_meshes.get(key)
	if camera == null or sprite == null or quad == null or sprite.animation != &"keeper_catch":
		return fallback
	var panel := quad.mesh as QuadMesh
	if panel == null:
		return fallback
	var tactical := mode == "tactical"
	var right := camera.global_transform.basis.x.normalized()
	var up := camera.global_transform.basis.y.normalized() if tactical else Vector3.UP
	if not tactical:
		right.y = 0.0
		right = right.normalized()
	var grip := quad.global_position + up * (
		(0.5 - XI_KEEPER_GRIP_UV.y) * panel.size.y * quad.scale.y
	)
	# Move along the viewing ray, not world +Z: the grip projects to the
	# same pixel while the entire ball stays in front of the sprite plane.
	var ray := camera.project_ray_normal(camera.unproject_position(grip))
	var plane_normal := right.cross(up).normalized()
	var incidence := maxf(absf(plane_normal.dot(ray)), 0.01)
	return grip - ray * ((XI_BALL_VISUAL_RADIUS + XI_KEEPER_GRIP_CLEARANCE) / incidence)


func _build_keeper_catch_rig(parent: Node3D, team_id: int) -> Node3D:
	var rig := Node3D.new()
	rig.name = "KeeperCatchHands"
	rig.visible = false
	parent.add_child(rig)
	var sleeve_color := Color(0.08, 0.30, 0.34) if team_id == 0 else Color(0.17, 0.21, 0.28)
	for suffix in ["Left", "Right"]:
		var sleeve := MeshInstance3D.new()
		sleeve.name = "Sleeve" + suffix
		var sleeve_mesh := CylinderMesh.new()
		sleeve_mesh.top_radius = 0.039
		sleeve_mesh.bottom_radius = 0.052
		sleeve_mesh.height = 1.0
		sleeve.mesh = sleeve_mesh
		var sleeve_mat := _material(sleeve_color, 0.98)
		sleeve_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sleeve.material_override = sleeve_mat
		sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(sleeve)

		var glove := MeshInstance3D.new()
		glove.name = "Glove" + suffix
		var glove_mesh := SphereMesh.new()
		glove_mesh.radius = 0.074
		glove_mesh.height = 0.135
		glove_mesh.radial_segments = 10
		glove_mesh.rings = 5
		glove.mesh = glove_mesh
		# The dark leather back gives each glove a cuff/silhouette, not a
		# second oversized flesh-coloured disk alongside the match ball.
		var glove_mat := _material(Color(0.28, 0.34, 0.38), 0.95)
		glove_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glove.material_override = glove_mat
		glove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(glove)

		var palm := MeshInstance3D.new()
		palm.name = "GripPalm"
		var palm_mesh := SphereMesh.new()
		palm_mesh.radius = 0.046
		palm_mesh.height = 0.080
		palm_mesh.radial_segments = 10
		palm_mesh.rings = 5
		palm.mesh = palm_mesh
		palm.position = Vector3(0.0, 0.002, 0.056)
		var palm_mat := _material(Color(0.83, 0.81, 0.58), 0.95)
		palm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		palm.material_override = palm_mat
		palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glove.add_child(palm)
	return rig

func _sync_keeper_catch_hands(
	carrier: Footballer, ball_at: Vector3, catch_progress: float
) -> void:
	for key in keeper_catch_rigs.keys():
		var rig: Node3D = keeper_catch_rigs[key]
		rig.visible = (
			carrier != null and int(carrier.get_instance_id()) == int(key)
			and not _keeper_catch_r2_loaded.has(int(carrier.team_id))
		)
	if carrier == null:
		return
	var rig: Node3D = keeper_catch_rigs.get(int(carrier.get_instance_id()))
	if rig == null:
		return
	if _keeper_catch_r2_loaded.has(int(carrier.team_id)):
		return
	var held_ball := ball_at - world_to_stage(carrier.global_position)
	# Both wrists move in from an open, anticipatory shape instead of appearing
	# as a rigid pair of grips already locked around a just-arrived ball.
	var hand_span := lerpf(
		KEEPER_CATCH_OPEN_HAND_SPAN, KEEPER_CATCH_CLOSED_HAND_SPAN,
		clampf(catch_progress, 0.0, 1.0),
	)
	for side in [-1, 1]:
		var suffix := "Left" if side < 0 else "Right"
		var glove := rig.get_node("Glove" + suffix) as MeshInstance3D
		var sleeve := rig.get_node("Sleeve" + suffix) as MeshInstance3D
		var palm := held_ball + Vector3(float(side) * hand_span, -0.015, 0.085)
		glove.position = palm
		var shoulder := Vector3(float(side) * 0.29, 1.08, 0.24)
		var wrist := palm + Vector3(float(side) * 0.055, -0.065, -0.04)
		var length := shoulder.distance_to(wrist)
		sleeve.position = (shoulder + wrist) * 0.5
		sleeve.scale.y = length
		if length > 0.001:
			sleeve.quaternion = Quaternion(Vector3.UP, (wrist - shoulder).normalized())


func debug_keeper_catch_hands_visible(keeper: Footballer) -> bool:
	var rig: Node3D = keeper_catch_rigs.get(int(keeper.get_instance_id()))
	return rig != null and rig.visible


func debug_keeper_catch_sleeve_length(keeper: Footballer, side: int) -> float:
	var rig: Node3D = keeper_catch_rigs.get(int(keeper.get_instance_id()))
	if rig == null:
		return INF
	var suffix := "Left" if side < 0 else "Right"
	var sleeve := rig.get_node("Sleeve" + suffix) as MeshInstance3D
	return sleeve.scale.y


func debug_keeper_catch_glove_span(keeper: Footballer) -> float:
	var rig: Node3D = keeper_catch_rigs.get(int(keeper.get_instance_id()))
	if rig == null:
		return 0.0
	var left := rig.get_node("GloveLeft") as MeshInstance3D
	var right := rig.get_node("GloveRight") as MeshInstance3D
	return left.global_position.distance_to(right.global_position)


func debug_keeper_catch_glove_distance(keeper: Footballer, side: int) -> float:
	var rig: Node3D = keeper_catch_rigs.get(int(keeper.get_instance_id()))
	if rig == null:
		return INF
	var suffix := "Left" if side < 0 else "Right"
	var glove := rig.get_node("Glove" + suffix) as MeshInstance3D
	return glove.global_position.distance_to(ball_node.global_position)


func _build_ball() -> void:
	ball_node = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	# Only the XI mesh gets a slightly smaller football relative to the
	# approved player sprites. Woodwork clearance follows its shared radius;
	# other 2D contact/shot mechanics and legacy 5v5 are unchanged.
	var xi_ball: bool = match_node.match_team_size == 11
	sphere.radius = XI_BALL_VISUAL_RADIUS if xi_ball else LEGACY_BALL_VISUAL_RADIUS
	sphere.height = sphere.radius * 2.0
	ball_node.mesh = sphere
	# The same original dark-panel ball stays recognizable in flight and
	# between the keeper's pale gloves; only its visual material changes.
	var ball_material := _material(Color.WHITE, 0.40)
	ball_material.albedo_texture = preload("res://assets/ball/football_panels.svg")
	ball_node.material_override = ball_material
	ball_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(ball_node)

	ball_shadow = MeshInstance3D.new()
	var shadow_mesh := CylinderMesh.new()
	# Match the slightly smaller XI footprint without changing its physics.
	shadow_mesh.top_radius = XI_BALL_SHADOW_RADIUS if xi_ball else 0.105
	shadow_mesh.bottom_radius = XI_BALL_SHADOW_RADIUS if xi_ball else 0.105
	shadow_mesh.height = 0.008
	ball_shadow.mesh = shadow_mesh
	ball_shadow.material_override = _material(Color(0.012, 0.020, 0.015), 1.0)
	ball_shadow.position.y = 0.010
	add_child(ball_shadow)

	penalty_aim_marker = MeshInstance3D.new()
	penalty_aim_marker.name = "PenaltyAimMarker"
	var aim_mesh := TorusMesh.new()
	aim_mesh.inner_radius = 0.20 if xi_ball else 0.12
	aim_mesh.outer_radius = 0.29 if xi_ball else 0.20
	penalty_aim_marker.mesh = aim_mesh
	penalty_aim_marker.material_override = _material(Color(1.0, 0.73, 0.16), 0.28)
	penalty_aim_marker.position.y = ChessFootballMath.goal_bar_world_height(match_node.match_pitch) * 0.55 if xi_ball else 0.040
	penalty_aim_marker.rotation.z = PI * 0.5 if xi_ball else 0.0
	penalty_aim_marker.visible = false
	penalty_aim_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(penalty_aim_marker)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 37.5
	camera.near = 0.08
	camera.far = 90.0
	add_child(camera)
	var focus := world_to_stage(match_node.ball.global_position)
	smoothed_focus_x = focus.x
	smoothed_lead_x = 0.0
	last_camera_mode = "broadcast"
	var xi: bool = match_node.match_team_size == 11
	camera.position = Vector3(
		focus.x,
		BROADCAST_HEIGHT * (XI_BROADCAST_HEIGHT_SCALE if xi else 1.0),
		BROADCAST_DEPTH * (XI_BROADCAST_DEPTH_SCALE if xi else 1.0),
	)
	camera.look_at(Vector3(focus.x, 0.0, -0.85), Vector3.UP)

func _add_box(position_3d: Vector3, size_3d: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size_3d
	instance.mesh = box
	instance.position = position_3d
	instance.material_override = _material(color)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(instance)
	return instance

func world_to_stage(world: Vector2, height: float = 0.0) -> Vector3:
	var center := ChessFootballMath.PITCH_RECT.get_center()
	return Vector3(
		(world.x - center.x) * WORLD_SCALE,
		height,
		(world.y - center.y) * WORLD_SCALE
	)

# A verified R2 catch should not erase the real 0.58s save pose on the
# very first frame of a successful save. Normal possession catches (without
# a save), fallback atlases and the old 5v5 path keep their existing timing.
static func xi_keeper_dive_before_catch(
	team_size: int, is_holding: bool, has_r2_catch: bool, save_active: bool
) -> bool:
	return team_size == 11 and is_holding and has_r2_catch and save_active



# A pair of shoulder-to-shoulder bodies may share a 34-unit 2D centre gap,
# but their tilted 3D raster bodies are much wider. Show the actual outward
# impact as a short, easing fall *render offset*, with an exact zero at the
# first contact and on recovery. This offset is never used for physics,
# score, camera targets, the authoritative ball or tackle/claim reach.
static func xi_collision_fall_display_offset(push: Vector2, progress: float) -> Vector3:
	if push.length_squared() <= 0.001:
		return Vector3.ZERO
	var t := clampf(progress, 0.0, 1.0)
	var move_out := smoothstep(0.05, 0.34, t)
	var return_to_feet := 1.0 - smoothstep(0.67, 0.97, t)
	var distance := 0.80 * move_out * return_to_feet
	var away := push.normalized()
	return Vector3(away.x * distance, 0.0, away.y * distance)


func sync_presentation(delta: float, mode: String) -> void:
	# Size compensation must use the camera pose from this same frame, not
	# yesterday's interpolated pose; otherwise footballers visibly pulse.
	_sync_camera(delta, mode)
	_sync_goal_ad_panels()
	_sync_xi_crowd_goal_reaction()
	# A single read-only lookup for all 22 foot rings (no repeated target
	# selection, distance ranking or CPU work in the render loop).
	var charged_receiver: Footballer = (
		match_node._xi_pass_charge_receiver()
		if match_node.match_team_size == 11 else null
	)
	# One reference per camera tick, not 22 identical screen projections.
	# Only XI broadcast uses this scale. Tactical/5v5 keep existing paths.
	var xi_reference_pixels := (
		xi_projected_reference_pixels(camera)
		if match_node.match_team_size == 11 and mode == "broadcast"
		else -1.0
	)
	# The live camera widens its lens at both touchlines for pitch safety.
	# Do not make all Dense bodies inherit that change in screen height.
	# Use a neutral, centre-play reference; blend away for cinematic restarts
	# and tactical transitions, and retain the existing bounded depth scale.
	if _dense_live_outfield_installed and mode == "broadcast" and xi_reference_pixels > 0.0:
		var ordinary_play: bool = (
			not match_node.kickoff_active and not match_node.goal_restart_active
			and not match_node.set_piece_active and not xi_returning_from_tactical
			and penalty_camera_mix < 0.05
			and camera.position.z <= BROADCAST_DEPTH * XI_BROADCAST_DEPTH_SCALE + CAMERA_CORNER_RELEASE_DEPTH_EPSILON
		)
		_dense_broadcast_size_mix = lerpf(
			_dense_broadcast_size_mix, 1.0 if ordinary_play else 0.0,
			_camera_smoothing_factor(CAMERA_LERP_SPEED, delta)
		)
		var stable_pixels := xi_dense_broadcast_reference_pixels(get_viewport().get_visible_rect().size)
		if stable_pixels > 0.0:
			xi_reference_pixels = lerpf(xi_reference_pixels, stable_pixels, _dense_broadcast_size_mix)
	else:
		_dense_broadcast_size_mix = 0.0
	if match_node.match_team_size == 11 and mode == "broadcast" and xi_reference_pixels > 0.0:
		# The near-corner camera retreats to show the whole cross. Its centre
		# projection shrinks every actor, including the selected thrower-side
		# runner. Hold a modest neutral-size floor through the camera's release
		# easing so the sprites do not pulse smaller for a few frames.
		var near_corner_wide: bool = (
			match_node.set_piece_active and match_node.set_piece_team_id == 0
			and match_node.set_piece_kind == "CÓRNER"
			and match_node.set_piece_spot.y >= match_node.match_pitch.get_center().y
				+ match_node.match_pitch.size.y * 0.35
		)
		var corner_release: bool = (
			not match_node.set_piece_active and not xi_returning_from_tactical
			and penalty_camera_mix < 0.05
			and camera.position.z > BROADCAST_DEPTH * XI_BROADCAST_DEPTH_SCALE
				+ CAMERA_CORNER_RELEASE_DEPTH_EPSILON
		)
		if near_corner_wide or corner_release:
			var neutral_pixels := xi_dense_broadcast_reference_pixels(
				get_viewport().get_visible_rect().size
			)
			xi_reference_pixels = maxf(
				xi_reference_pixels,
				neutral_pixels * XI_NEAR_CORNER_BODY_REFERENCE_RATIO
			)
	var human_restart_ready: bool = match_node.human_set_piece_available() and not match_node.pause_menu_open
	var holding_keeper: Footballer = match_node.ball.carrier
	if holding_keeper != null and holding_keeper.role != "keeper":
		holding_keeper = null
	var throw_ball_baked := false
	var active_throw_key := 0
	var active_throw_frame := -1
	var release_serial: int = match_node.xi_throw_release_serial
	var released_now := release_serial != _throw_seen_release_serial
	_throw_seen_release_serial = release_serial
	if match_node.match_team_size == 11 and match_node.set_piece_active:
		_throw_follow_key = 0
		_throw_follow_remaining = 0.0
		var taker: Footballer = match_node.set_piece_player
		if taker != null and match_node.set_piece_kind == "SAQUE DE BANDA" and _throw_in_r2_loaded.has(int(taker.team_id)):
			var throw_progress := 0.0
			if match_node.xi_throw_phase == "pickup":
				throw_progress = match_node.xi_throw_elapsed / match_node.XI_THROW_PICKUP_SECONDS
			elif match_node.xi_throw_phase == "windup":
				throw_progress = match_node.xi_throw_elapsed / match_node.XI_THROW_WINDUP_SECONDS
			active_throw_frame = ChessFootballThrowInR2.phase_frame(
				match_node.xi_throw_phase, throw_progress, match_node.xi_throw_inward
			)
			if active_throw_frame >= 0:
				active_throw_key = int(taker.get_instance_id())
	elif released_now:
		# A release can occur between rendered frames. Consume the actual
		# match receipt rather than guessing from the disappearance of windup.
		_throw_follow_key = 0
		_throw_follow_remaining = 0.0
		var released_player: Footballer = match_node.xi_throw_released_player
		if (
			match_node.match_team_size == 11 and is_instance_valid(released_player)
			and not released_player.sent_off and match_node.xi_throw_released_inward.y > 0.0
			and _throw_in_r2_loaded.has(int(released_player.team_id))
			and match_node.ball.carrier == null and not match_node.kickoff_active
			and not match_node.goal_restart_active and not match_node.halftime_active
			and not match_node.match_finished
		):
			_throw_follow_key = int(released_player.get_instance_id())
			_throw_follow_remaining = 0.18
	else:
		_throw_follow_remaining = maxf(0.0, _throw_follow_remaining - maxf(delta, 0.0))
		if _throw_follow_remaining <= 0.0 or match_node.ball.carrier != null or match_node.kickoff_active or match_node.goal_restart_active or match_node.halftime_active or match_node.match_finished:
			_throw_follow_key = 0
			_throw_follow_remaining = 0.0
	# Movement, a new action or a knockdown permanently interrupts the
	# short release gesture. Do not resume a stale pose if the player stops
	# again before the original 180 ms timer expires.
	if _throw_follow_key != 0:
		var following: Footballer = match_node.xi_throw_released_player
		if (
			not is_instance_valid(following)
			or int(following.get_instance_id()) != _throw_follow_key
			or following.sent_off or following.xi_collision_down_seconds > 0.0
			or following.velocity.length_squared() >= 1.0 or following.action_lock_seconds > 0.0
		):
			_throw_follow_key = 0
			_throw_follow_remaining = 0.0
	# Consume the release receipt before installing deferred art: a fallback
	# throw must not acquire an authored follow-through retroactively.
	if not _throw_in_r2_pending.is_empty():
		_flush_pending_throw_in_atlases()
	if not _keeper_catch_r2_pending.is_empty():
		_flush_pending_keeper_catch_atlases()
	if not _keeper_foot_r2_pending.is_empty():
		_flush_pending_keeper_foot_atlases()
	if not _keeper_dive_r2_pending.is_empty():
		_flush_pending_keeper_dive_atlases()
	if not _keeper_recovery_pending.is_empty():
		_flush_keeper_recovery_bank()
	if not _keeper_preparation_pending.is_empty():
		_flush_keeper_preparation_bank()
	var held_roll_pose := _keeper_recovery_pose(holding_keeper)
	var preparing_distribution := false
	if _keeper_preparation_installed and holding_keeper != null:
		var advisory := keeper_distribution_art_pose(holding_keeper)
		if advisory.get("bank") in ["recovery", "transition"]:
			held_roll_pose = advisory
			preparing_distribution = true
	var preparing_ground: bool = preparing_distribution and held_roll_pose.get("ball_mode") == "ground"
	var live_roll_approach: bool = holding_keeper != null and not preparing_distribution and held_roll_pose.get("bank") == "roll" and holding_keeper.keeper_save_active() and int(held_roll_pose.get("frame", 8)) < 3
	var live_roll_save: bool = holding_keeper != null and not preparing_distribution and not held_roll_pose.is_empty() and holding_keeper.keeper_save_active()
	if not live_roll_save:
		_keeper_roll_approach_actor_id = 0
		_keeper_roll_approach_serial = -1
	for team in match_node.teams:
		for player in team:
			var key: int = int(player.get_instance_id())
			var proxy: Node3D = player_nodes.get(key)
			var sprite: AnimatedSprite3D = player_sprites.get(key)
			if proxy == null or sprite == null:
				continue
			proxy.visible = not player.sent_off
			if player.sent_off:
				continue
			var ground_parts: Array = player_ground_parts[key]
			var contact_shadow: MeshInstance3D = ground_parts[GroundPart.SHADOW]
			proxy.position = world_to_stage(player.global_position)
			if match_node.match_team_size == 11 and player.xi_collision_down_seconds > 0.0:
				var fall_progress: float = 1.0 - player.xi_collision_down_ratio()
				# Move mesh, contact shadow and selection ring together, but
				# NEVER shift the Footballer body or its physical ball.
				proxy.position += xi_collision_fall_display_offset(
					player.xi_collision_push_direction, fall_progress
				)
			if player.visual != null:
				var wanted_animation := StringName(player.visual.animation)
				if match_node.match_team_size == 11 and wanted_animation == &"shoot":
					wanted_animation = xi_shot_variant_animation(sprite.sprite_frames, player.xi_active_shot_art_style())
				# Stop showing a completed Dense pass even if the gameplay
				# lock still has time left. Use actual motion, never fake a
				# run or unlock the underlying player/ball simulation.
				if (
					_dense_live_outfield_installed and player.role != "keeper"
					and wanted_animation == &"pass"
					and xi_dense_live_pass_recovered(
						player.action_visual_duration_seconds, player.action_lock_seconds
					)
				):
					wanted_animation = xi_outfield_motion_animation(player.velocity, player.last_sprinting)
				if (
					_dense_live_outfield_installed and player.role != "keeper"
					and wanted_animation == &"shoot"
					and player.action_visual_duration_seconds > 0.0
					and player.action_visual_duration_seconds - player.action_lock_seconds
						>= minf(player.action_visual_duration_seconds, DENSE_SHOT_VISIBLE_SECONDS)
				):
					wanted_animation = xi_outfield_motion_animation(player.velocity, player.last_sprinting)
				if (
					_dense_live_outfield_installed and player.role != "keeper"
					and wanted_animation == &"tackle"
					and DenseRunBank.has_painted_tackle(sprite.sprite_frames)
					and DenseRunBank.tackle_recovered(
						player.action_visual_duration_seconds, player.action_lock_seconds
					)
				):
					wanted_animation = xi_outfield_motion_animation(player.velocity, player.last_sprinting)
				# XI's VISIBLE off-ball raster must reflect physical movement even
				# if the hidden 2D sprite briefly remains in an idle state. Keep
				# possession/carry, locked actions, keeper and 5v5 rendering intact.
				if (
					match_node.match_team_size == 11
					and player.role != "keeper"
					and not player.has_ball
					and match_node.ball.carrier != player
					and player.action_lock_seconds <= 0.0
				):
					wanted_animation = xi_outfield_motion_animation(
						player.velocity, player.last_sprinting, sprite.animation
					)
				# Keep locomotion animations in phase with the authoritative 2D actor.
				# Non-locomotion actions preserve their established side-facing frames.
				var run_view := ChessFootballRunDirection.view_for_velocity(
					player.velocity, String(player_run_views.get(key, "front"))
				)
				player_run_views[key] = run_view
				var directional_animation := ChessFootballRunDirection.animation_for(wanted_animation, run_view)
				if sprite.sprite_frames.has_animation(directional_animation):
					wanted_animation = directional_animation
				# Side-facing real ball carriers may use verified 3D-only
				# carry/dribble poses. Gameplay and other facing views are untouched.
				var carrier_action := ChessFootballCarryDribbleR2.animation_for(
					wanted_animation, run_view, player.role,
					player.has_ball and match_node.ball.carrier == player,
					player.dribble_active(),
				)
				if sprite.sprite_frames.has_animation(carrier_action):
					wanted_animation = carrier_action
				# The new action pack is side-only and never overrides a shot,
				# keeper action, normal carry or an unapproved/failed R2 sheet.
				var action_pose := ChessFootballActionPosesR2.animation_for(
					wanted_animation, run_view, player.role,
					player.has_ball and match_node.ball.carrier == player,
					player.dribble_active(), player.dribble_mode
				)
				if sprite.sprite_frames.has_animation(action_pose):
					wanted_animation = action_pose
				# The verified R2 cut/burst atlas contains a real planted-foot
				# action, but was previously restricted to lateral running.
				# For a real XI front/diagonal dribble, briefly turn the body
				# into that authored planted stance before returning to the
				# correct directional runner. A non-Web/local R2 miss retains
				# the existing directional fallback without any proxy art.
				if match_node.match_team_size == 11 and player.role != "keeper":
					var pivot_progress := 1.0 - clampf(
						player.dribble_burst_seconds / maxf(player.dribble_duration_seconds, 0.001),
						0.0, 1.0
					)
					var pivot_pose := xi_verified_dribble_pivot_animation(
						wanted_animation, run_view, player.role,
						player.has_ball and match_node.ball.carrier == player,
						player.dribble_active(), player.dribble_mode, pivot_progress,
						_action_poses_r2_loaded.has("%d:dribble_cut" % player.team_id),
						_action_poses_r2_loaded.has("%d:dribble_burst" % player.team_id)
					)
					if sprite.sprite_frames.has_animation(pivot_pose):
						wanted_animation = pivot_pose
				# Hero V5 is a foreground-only 3D pose: never change the physical
				# ball or 2D action. Front/side views absent from the new source
				# keep their approved action visuals.
				var hero_name: StringName = ChessFootballHeroV5R2.action_animation(
					player.dribble_mode, player.has_ball and match_node.ball.carrier == player
					and player.dribble_active(), _hero_v5_loaded.has("%d:dribbles" % player.team_id)
				)
				if hero_name != &"" and (
					(hero_name == &"hero_feint" and run_view in ["front", "front_diagonal"])
					or (hero_name == &"hero_cut" and run_view in ["side", "front_diagonal"])
				) and sprite.sprite_frames.has_animation(hero_name):
					wanted_animation = hero_name
				# Only the stopped tail of a real committed XI slide can use
				# the same-kit painted rise. Legacy/verified R2 slides remain
				# unchanged; a true collision still has priority below.
				if (
					_dense_live_outfield_installed and match_node.match_team_size == 11
					and player.role != "keeper" and not player.sent_off
					and wanted_animation == &"slide_tackle" and player.xi_slide_recovery_active()
					and player.velocity.length_squared() < 1.0
					and not _action_poses_r2_loaded.has("%d:slide_tackle" % player.team_id)
					and DenseRunBank.has_slide_rise(sprite.sprite_frames)
					and DenseRunBank.slide_rise_active(player.action_visual_duration_seconds,
						player.action_lock_seconds, player.tackle_active())
				):
					wanted_animation = &"slide_rise"
				# Authored fall/recovery takes precedence over locomotion and actions.
				# Without a complete installed row, retain the historical fallback.
				if player.xi_collision_down_seconds > 0.0 and player.role != "keeper":
					wanted_animation = &"idle"
					if (
						match_node.match_team_size == 11
						and sprite.sprite_frames.has_animation(&"fall_recover")
						and sprite.sprite_frames.get_frame_count(&"fall_recover") == 16
						and not sprite.sprite_frames.get_animation_loop(&"fall_recover")
					):
						wanted_animation = &"fall_recover"
				# Kickoff has a real pre-contact phase in the last part of
				# the unchanged freeze, using only the verified Dense row.
				# Earlier waiting frames still suppress stale pass poses.
				var kickoff_windup_frame := -1
				if match_node.match_team_size == 11 and match_node.kickoff_active and match_node.ball.carrier == player and player.role != "keeper":
					if _dense_live_outfield_installed and sprite.sprite_frames.has_animation(&"pass"):
						kickoff_windup_frame = xi_kickoff_windup_frame(sprite.sprite_frames.get_frame_count(&"pass"), match_node.kickoff_seconds_remaining, match_node.XI_KICKOFF_WINDUP_SECONDS)
					if kickoff_windup_frame >= 0:
						wanted_animation = &"pass"
					elif String(wanted_animation).begins_with("pass"):
						var waiting_idle := ChessFootballRunDirection.animation_for(&"idle", run_view)
						wanted_animation = waiting_idle if sprite.sprite_frames.has_animation(waiting_idle) else &"idle"
				# A verified complete landing row follows the real keeper save timer.
				# Missing rows keep the established procedural XI/5v5 save.
				var keeper_dive_pose: Dictionary = {}
				if match_node.match_team_size == 11 and player.role == "keeper" and player.keeper_dive_recovery_active():
					var candidate := ChessFootballKeeperDiveR2.save_pose_for(
						player.keeper_dive_landing, player.keeper_save_seconds,
						player.keeper_save_total, player.keeper_save_direction
					)
					var authored_dive := ChessFootballKeeperDiveR2.animation_name(String(candidate.get("action", "")))
					if authored_dive != &"" and sprite.sprite_frames.has_animation(authored_dive) and sprite.sprite_frames.get_frame_count(authored_dive) == 8 and not sprite.sprite_frames.get_animation_loop(authored_dive):
						wanted_animation = authored_dive
						keeper_dive_pose = candidate
				var save_before_catch := xi_keeper_dive_before_catch(
					match_node.match_team_size, player == holding_keeper,
					_keeper_catch_r2_loaded.has(int(player.team_id)),
					player.keeper_save_active()
				)
				var authored_catch: bool = (
					player.role == "keeper" and player == holding_keeper
					and _keeper_catch_r2_loaded.has(int(player.team_id))
					and not save_before_catch
				)
				var throw_frame := active_throw_frame if key == active_throw_key else -1
				if key == _throw_follow_key and _throw_follow_remaining > 0.0 and player.velocity.length_squared() < 1.0 and player.action_lock_seconds <= 0.0:
					throw_frame = 6 if _throw_follow_remaining > 0.09 else 7
				var authored_throw := throw_frame >= 0 and sprite.sprite_frames.has_animation(ChessFootballThrowInR2.ANIMATION)
				var foot_review_pose: Dictionary = {}
				if _keeper_foot_review_installed and player.role == "keeper" and sprite.sprite_frames.has_animation(KEEPER_FOOT_REVIEW_ANIMATION):
					foot_review_pose = keeper_distribution_art_pose(player)
				var authored_foot: bool = foot_review_pose.get("bank") == "foot"
				var authored_recovery: bool = player == holding_keeper and not held_roll_pose.is_empty()
				if authored_recovery:
					var family := String(held_roll_pose["bank"])
					var animation := &"keeper_dive_land_roll"
					if family == "bridge":
						animation = KEEPER_BRIDGE_ANIMATION
					elif family == "recovery":
						animation = KEEPER_RECOVERY_ANIMATION
					elif family == "transition":
						animation = KEEPER_TRANSITION_ANIMATION
					if sprite.animation != animation:
						sprite.play(animation)
						sprite.pause()
					sprite.frame = int(held_roll_pose["frame"])
				elif authored_foot:
					if sprite.animation != KEEPER_FOOT_REVIEW_ANIMATION:
						sprite.play(KEEPER_FOOT_REVIEW_ANIMATION)
						sprite.pause()
					sprite.frame = int(foot_review_pose["frame"])
				elif authored_throw:
					if sprite.animation != ChessFootballThrowInR2.ANIMATION:
						sprite.play(ChessFootballThrowInR2.ANIMATION)
						sprite.pause()
					sprite.frame = throw_frame
					throw_ball_baked = throw_ball_baked or ChessFootballThrowInR2.baked_ball(throw_frame)
				elif authored_catch:
					if sprite.animation != &"keeper_catch":
						sprite.play(&"keeper_catch")
						sprite.pause()
					# XI must sample the same elapsed time as the ball later
					# in this sync, not the previous render tick. On a new
					# carrier the ball path resets its clock before advancing.
					# Keep the historical 5v5 timing unchanged.
					var grip_elapsed := keeper_catch_elapsed
					if match_node.match_team_size == 11:
						if keeper_catch_carrier_id != key:
							grip_elapsed = 0.0
						grip_elapsed += maxf(0.0, delta)
					var grip_ratio := clampf(
						grip_elapsed / KEEPER_CATCH_BLEND_SECONDS, 0.0, 1.0
					)
					sprite.frame = clampi(int(floorf(grip_ratio * 7.0)), 0, 7)
				else:
					_sync_visible_animation(key, player, sprite, wanted_animation, delta)
					if kickoff_windup_frame >= 0:
						sprite.frame = kickoff_windup_frame
						outfield_visual_phases[key] = float(kickoff_windup_frame)
					if wanted_animation in [&"hero_feint", &"hero_cut"]:
						var hero_progress: float = 1.0 - clampf(
							player.dribble_burst_seconds / maxf(player.dribble_duration_seconds, 0.001),
							0.0, 1.0
						)
						sprite.frame = clampi(int(floorf(hero_progress * 16.0)), 0, 15)
				if player.role == "keeper":
					# The approved front/back keeper atlas does not alternate which
					# leg leads strongly enough. Mirroring only the second half of
					# those symmetric views yields a real left/right step without
					# generating art or flipping the oblique facing direction.
					var direct_view := String(wanted_animation)
					var symmetric_run := direct_view in [
						"run_front", "run_back", "sprint_front", "sprint_back"
					]
					var alternate_leg := (
						symmetric_run
						and sprite.frame >= sprite.sprite_frames.get_frame_count(wanted_animation) / 2
					)
					sprite.flip_h = player.visual.flip_h != alternate_leg
					if not keeper_dive_pose.is_empty():
						sprite.flip_h = bool(keeper_dive_pose["mirrored"])
					if authored_recovery:
						sprite.flip_h = player.team_id == 1 if preparing_distribution else player.keeper_save_direction < 0.0
					if authored_foot:
						# spin_direction is latched at actual ball.release, not
						# current velocity after a bounce or deflection.
						sprite.flip_h = match_node.ball.spin_direction < 0.0
				else:
					# The feint has two opposed boot plants. The R2 lateral
					# pose used for front/diagonal XI turns previously showed
					# the same shoulder/leg orientation in both halves, even
					# while the physical ball visibly changed sides. Reverse
					# ONLY the painted second plant; the real facing, running
					# view, ball ownership and 2D game stay authoritative.
					var feint_progress := 1.0 - clampf(
						player.dribble_burst_seconds / maxf(player.dribble_duration_seconds, 0.001),
						0.0, 1.0
					)
					var base_mirror: bool = player.visual.flip_h
					# The complete dribble window owns its authored contact
					# orientation, including the directional lead-in/exit.
					# Never mix the free-run mirror with that footwork.
					if (
						match_node.match_team_size == 11
						and player.action_lock_seconds <= 0.0
						and not player.dribble_active()
						and (_keeper_locomotion(wanted_animation) or String(wanted_animation).begins_with("idle"))
					):
						base_mirror = ChessFootballRunDirection.mirror_for_velocity(
							player.velocity, run_view, bool(player_run_mirrors.get(key, base_mirror))
						)
						player_run_mirrors[key] = base_mirror
					sprite.flip_h = xi_feint_pivot_mirror(
						base_mirror, match_node.match_team_size,
						run_view, player.role,
						player.has_ball and match_node.ball.carrier == player,
						player.dribble_active(), player.dribble_mode,
						wanted_animation, feint_progress
					)
					if wanted_animation == &"fall_recover":
						# Source row falls towards screen right; mirror the impact.
						sprite.flip_h = player.contact_sway_sign < 0.0
				if authored_throw:
					sprite.flip_h = false
			sprite.pixel_size = (
				TACTICAL_PLAYER_PIXEL_SIZE if mode == "tactical" else PLAYER_PIXEL_SIZE
			) * outfield_display_scale(match_node.match_team_size, player.role)
			_sync_player_secondary_motion(player, sprite, proxy, delta, contact_shadow)
			var tone_gain := _tonal_view_gain(sprite)
			sprite.modulate = Color(tone_gain, tone_gain, tone_gain, 1.0)
			# Broadcast's steeply pitched camera projects vertical bodies
			# differently across near/far touchlines even after correcting
			# camera-forward distance. Match the actual on-screen projected
			# height, not an approximate depth ratio; keep legacy 5v5/tactical.
			var depth_scale := (
				xi_projected_body_scale(camera, proxy.global_position, xi_reference_pixels,
					_dense_broadcast_size_mix if _dense_live_outfield_installed else 0.0)
				if match_node.match_team_size == 11 and mode == "broadcast"
				else perspective_body_scale(camera, proxy.global_position)
			)
			# Apply to both axes AFTER each authored-view/role correction. Boot
			# baseline must also be scaled, or feet sink as players cross depth.
			var authored_y := sprite.scale.y
			sprite.scale.x *= depth_scale
			sprite.scale.y *= depth_scale
			var cell_half_height := ChessFootballSpriteBank.cell_size().y * 0.5
			var foot_y := (
				float(ChessFootballKeeperDiveR2.FOOTLINE) - cell_half_height
				if player.role == "keeper" and String(sprite.animation).begins_with("keeper_dive_")
				else ChessFootballSpriteBank.frame_bottom(
					sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
				) - cell_half_height
			)
			sprite.position.y += foot_y * sprite.pixel_size * (sprite.scale.y - authored_y)
			# XI bodies grow toward the far touchline to compensate projection,
			# but their contact shadows used to keep the unscaled world footprint.
			# Distant players then looked detached from tiny ground marks. Match
			# the shadow's planar footprint to the same bounded body correction.
			# The motion pass resets shadow.scale every tick, so this cannot
			# accumulate; neither physical collision nor 5v5 is affected.
			if match_node.match_team_size == 11:
				if contact_shadow != null:
					contact_shadow.scale.x *= depth_scale
					contact_shadow.scale.z *= depth_scale
			# A visible XI QuadMesh uses the original animation frame, position,
			# mirroring and footline. No separate animation or physics authority.
			var xi_quad: MeshInstance3D = xi_raster_meshes.get(key)
			if xi_quad != null:
				var panel: QuadMesh = xi_quad.mesh
				var canvas: StandardMaterial3D = xi_quad.material_override
				# The XI body normally draws above turf to keep distant boots legible.
				# During an authored catch it must depth-test against the single
				# held ball; otherwise its opaque torso paints over the sphere.
				var catching_ball: bool = (
					player.role == "keeper" and player == holding_keeper
					and sprite.animation == &"keeper_catch"
					and _keeper_catch_r2_loaded.has(int(player.team_id))
				)
				var reviewing_roll: bool = (
					player == holding_keeper and sprite.animation == &"keeper_dive_land_roll"
					and _keeper_roll_review_grips.has(key)
					and 1.0 - player.keeper_save_ratio() >= 2.5 / 8.0
				)
				var skip_depth: bool = not (catching_ball or reviewing_roll or sprite.animation == KEEPER_FOOT_REVIEW_ANIMATION or (player == holding_keeper and not held_roll_pose.is_empty()))
				if canvas.no_depth_test != skip_depth:
					canvas.no_depth_test = skip_depth
				var source_frame: Texture2D = _xi_frame_texture(player, sprite)
				if canvas.albedo_texture != source_frame:
					canvas.albedo_texture = source_frame
				# Painted frames average their texels when drawn small. Their
				# higher cutout keeps the silhouette at its authored width.
				var painted := ChessFootballSpriteBank.is_smooth_frame(source_frame)
				var wanted_filter := (
					BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if painted
					else BaseMaterial3D.TEXTURE_FILTER_NEAREST
				)
				if canvas.texture_filter != wanted_filter:
					canvas.texture_filter = wanted_filter
					canvas.alpha_scissor_threshold = (
						XI_PAINTED_ALPHA_SCISSOR if painted else XI_PIXEL_ALPHA_SCISSOR
					)
				var frame_size := Vector2(source_frame.get_width(), source_frame.get_height()) * sprite.pixel_size
				if panel.size != frame_size:
					panel.size = frame_size
				var flip_u: bool = sprite.flip_h
				var target_uv_scale := Vector3(-1.0, 1.0, 1.0) if flip_u else Vector3.ONE
				var target_uv_offset := Vector3(1.0, 0.0, 0.0) if flip_u else Vector3.ZERO
				if canvas.uv1_scale != target_uv_scale:
					canvas.uv1_scale = target_uv_scale
					canvas.uv1_offset = target_uv_offset
				_apply_rear_number(
					canvas, _xi_rear_number(player, source_frame, sprite.animation), flip_u
				)
				# Keep tactical silhouettes fully visible to the overhead camera
				# while anchoring the *same* boot pixel to the ground shadow.
				# Broadcast uses a genuinely upright billboard; tactical
				# faces the camera with a compensating 3D centre translation.
				var tactical_billboard := mode == "tactical"
				# Built-in billboard shaders rebuild the model basis and
				# discard roll. During a knockdown use an explicit camera
				# basis, so the visible raster really rotates with the pose.
				var fallen_body: bool = (
					player.xi_collision_down_seconds > 0.0 and sprite.animation != &"fall_recover"
				)
				var wanted_billboard := (
					BaseMaterial3D.BILLBOARD_DISABLED if fallen_body
					else BaseMaterial3D.BILLBOARD_ENABLED if tactical_billboard
					else BaseMaterial3D.BILLBOARD_FIXED_Y
				)
				if canvas.billboard_mode != wanted_billboard:
					canvas.billboard_mode = wanted_billboard
				# Keep the actual tilted boot pixel (not just the unrotated
				# frame bottom) pinned above the contact decal at every depth.
				# The sprite driver stays hidden in XI; only this quad is offset.
				var body_offset := xi_rotated_foot_anchor_offset(
					camera, source_frame, sprite.pixel_size, sprite.scale.y,
					sprite.rotation.z, tactical_billboard
				)
				var wanted_position := sprite.position + body_offset
				if xi_quad.position != wanted_position:
					xi_quad.position = wanted_position
				if fallen_body:
					xi_quad.basis = xi_fallen_raster_basis(
						camera, sprite.rotation.z, sprite.scale, tactical_billboard
					)
				else:
					if xi_quad.rotation != sprite.rotation:
						xi_quad.rotation = sprite.rotation
					if xi_quad.scale != sprite.scale:
						xi_quad.scale = sprite.scale
				if canvas.albedo_color != sprite.modulate:
					canvas.albedo_color = sprite.modulate
			# The existing secondary motion includes deliberate running bob,
			# which stays independent from depth and untouched here.
			var is_controlled: bool = player == match_node.controlled
			# The XI body and its contact shadow already compensate for
			# camera depth, but the controlled-player/receiver rings were
			# still fixed-world-size. Match their ground footprint to that
			# same visible body so a winger's yellow ring does not shrink
			# relative to his boots at the far touchline. 5v5 is unchanged.
			var marker_depth: float = depth_scale if match_node.match_team_size == 11 else 1.0
			var marker_footprint := Vector3(marker_depth, 1.0, marker_depth)
			var active_disc: MeshInstance3D = ground_parts[GroundPart.ACTIVE]
			if active_disc != null:
				active_disc.visible = is_controlled
				if active_disc.scale != marker_footprint:
					active_disc.scale = marker_footprint
			var receiver_disc: MeshInstance3D = ground_parts[GroundPart.RECEIVER]
			if receiver_disc != null:
				if receiver_disc.scale != marker_footprint:
					receiver_disc.scale = marker_footprint
				receiver_disc.visible = (
					player == charged_receiver
					or (
						human_restart_ready
						and player.team_id == 0
						and player != match_node.set_piece_player
						and player.role != "keeper"
						and not player.sent_off
					)
				)
			var stamina_back: MeshInstance3D = ground_parts[GroundPart.STAMINA_BACK]
			var stamina_fill: MeshInstance3D = ground_parts[GroundPart.STAMINA_FILL]
			var stamina_ratio: float = player.stamina_ratio()
			var show_stamina: bool = is_controlled and (player.last_sprinting or stamina_ratio < 0.995)
			if stamina_back != null:
				stamina_back.visible = show_stamina
			if stamina_fill != null:
				stamina_fill.visible = show_stamina
				var fill_ratio: float = maxf(0.015, stamina_ratio)
				stamina_fill.scale.x = fill_ratio
				stamina_fill.position.x = -STAMINA_BAR_WIDTH * 0.5 * (1.0 - fill_ratio)

	# Front/diagonal XI dribbles need a readable ball *touch*, not just a
	# shoulder lean. Keep the rendered ball and its contact shadow together.
	# Never move the actual 2D ball, its collision, or keeper possession.
	var dribble_ball_offset := Vector3.ZERO
	if match_node.match_team_size == 11 and holding_keeper == null:
		var ball_carrier: Footballer = match_node.ball.carrier
		if (
			ball_carrier != null and ball_carrier.role != "keeper"
			and ball_carrier.has_ball and ball_carrier.dribble_active()
		):
			var dribble_progress := 1.0 - clampf(
				ball_carrier.dribble_burst_seconds / maxf(ball_carrier.dribble_duration_seconds, 0.001),
				0.0, 1.0
			)
			dribble_ball_offset = xi_dribble_visual_ball_offset(
				ball_carrier.dribble_mode, dribble_progress, ball_carrier.dribble_direction
			)
			# Match the real overhead lens, not an arbitrary world-unit
			# multiplier. A small native-pixel countertouch stays readable in
			# tactical without inflating broadcast or changing the 2D ball.
			# The sinusoidal target fades to zero with the authoritative action.
			# The verified frontal/diagonal R2 feint is subsequently
			# pulled toward the *painted boot* from the same authoritative
			# base ball. The old tactical amplification must NOT run first:
			# it would double-tune the target and desynchronise the exact
			# contact/grass-shadow contract on that camera. Other modes
			# retain their existing tactical correction.
			var verified_cut := _action_poses_r2_loaded.has(
				"%d:dribble_cut" % ball_carrier.team_id
			)
			var verified_burst := _action_poses_r2_loaded.has(
				"%d:dribble_burst" % ball_carrier.team_id
			)
			var has_authored_foot_contact := (
				(verified_cut and ball_carrier.dribble_mode == "cut")
				or (verified_burst and ball_carrier.dribble_mode == "burst")
				or (
					verified_cut and ball_carrier.dribble_mode == "feint"
					and String(player_run_views.get(
						ball_carrier.get_instance_id(), "side"
					)) in ["front", "back", "front_diagonal", "back_diagonal"]
				)
			)
			if (
				mode == "tactical" and not has_authored_foot_contact
				and dribble_ball_offset.length_squared() > 0.000001
			):
				var ball_anchor := world_to_stage(
					match_node.ball.global_position,
					XI_BALL_VISUAL_RADIUS + BALL_VISUAL_GROUND_CLEARANCE
				)
				var start_px := camera.unproject_position(ball_anchor)
				var moved_px := camera.unproject_position(ball_anchor + dribble_ball_offset)
				var projected_pixels := start_px.distance_to(moved_px)
				if projected_pixels > 0.001:
					var target_pixels := 6.25 * maxf(0.0, sin(PI * dribble_progress))
					dribble_ball_offset *= clampf(
						target_pixels / projected_pixels, 1.0, 3.25
					)

	if ball_node != null:
		var grip_progress := 1.0
		# Keep clearance above the grass constant as visual radius changes;
		# otherwise a smaller rolling ball appears to hover over its shadow.
		var visual_radius: float = (
			XI_BALL_VISUAL_RADIUS if match_node.match_team_size == 11
			else LEGACY_BALL_VISUAL_RADIUS
		)
		var ground_center_y: float = visual_radius + BALL_VISUAL_GROUND_CLEARANCE
		var ball_at := world_to_stage(
			match_node.ball.global_position,
			ground_center_y + float(match_node.ball.flight_height) * WORLD_SCALE,
		)
		if holding_keeper != null:
			var current_keeper_id := int(holding_keeper.get_instance_id())
			# Authored palms meet around the centre of the chest. The old
			# side-offset remains untouched for the fallback glove rig.
			var catch_offset := (
				0.0 if _keeper_catch_r2_loaded.has(int(holding_keeper.team_id))
				else KEEPER_CATCH_SIDE * holding_keeper.keeper_save_direction
			)
			var target := (
				world_to_stage(holding_keeper.global_position, KEEPER_CATCH_HEIGHT)
				+ Vector3(catch_offset, 0.0, KEEPER_CATCH_FRONT)
			)
			if match_node.match_team_size == 11 and _keeper_catch_r2_loaded.has(int(holding_keeper.team_id)):
				target = _xi_authored_keeper_grip_target(holding_keeper, target, mode)
			var actor_stage := world_to_stage(holding_keeper.global_position)
			# The saved blend origin belongs to the keeper, not a patch of
			# grass. Translate it by the actual actor displacement exactly
			# once per sync, including zero-delta camera/debug samples.
			# Leave the active save approach and legacy 5v5 untouched.
			if match_node.match_team_size == 11 and keeper_catch_carrier_id == current_keeper_id and not holding_keeper.keeper_save_active():
				keeper_catch_origin += actor_stage - _keeper_catch_actor_stage
			_keeper_catch_actor_stage = actor_stage
			if keeper_catch_carrier_id != current_keeper_id:
				keeper_catch_carrier_id = current_keeper_id
				keeper_catch_elapsed = 0.0
				# The previously rendered ball can be in an old scene/restart
				# or at the outer edge of the save radius. Keep visual contact
				# inside arm's reach so no hand turns into a telescopic pole.
				keeper_catch_origin = target + (
					ball_node.position - target
				).limit_length(KEEPER_CATCH_START_REACH)
				if _keeper_roll_review_grips.has(current_keeper_id):
					_keeper_roll_review_start = keeper_catch_origin
			if live_roll_save and (_keeper_roll_approach_actor_id != current_keeper_id or _keeper_roll_approach_serial != holding_keeper.action_visual_serial):
				_keeper_roll_approach_actor_id = current_keeper_id
				_keeper_roll_approach_serial = holding_keeper.action_visual_serial
				# Keep the existing bounded starting reach, even if a save
				# follows another possession without an intervening render.
				_keeper_roll_approach_start = target + (ball_node.position - target).limit_length(KEEPER_CATCH_START_REACH)
			var dive_before_catch := xi_keeper_dive_before_catch(
				match_node.match_team_size, true,
				_keeper_catch_r2_loaded.has(int(holding_keeper.team_id)),
				holding_keeper.keeper_save_active()
			)
			if dive_before_catch:
				# The ball has ALREADY been legally saved and attached by the 2D
				# match. Follow the keeper's existing dive sway; do not invent
				# a second ball, delay possession or extend the save radius.
				var save_phase := 1.0 - holding_keeper.keeper_save_ratio()
				var reach := sin(PI * save_phase) * XI_KEEPER_SAVE_BALL_REACH
				var hand_target := target + Vector3(
					holding_keeper.keeper_save_direction * reach, 0.0, 0.0
				)
				# Do not snap the ball straight from the save contact point to
				# chest height on the first rendered dive frame. Track the hands
				# within the same bounded 0.18-second visual catch interval.
				keeper_catch_origin = keeper_catch_origin.lerp(
					hand_target,
					clampf(maxf(0.0, delta) / KEEPER_CATCH_BLEND_SECONDS, 0.0, 1.0)
				)
				# Only the native review fixture injects the provisional roll
				# landmarks. Normal fallback and release authority stay intact.
				var roll_source: Dictionary = _keeper_roll_review_grips.get(current_keeper_id, {})
				var roll_sprite: AnimatedSprite3D = player_sprites.get(current_keeper_id)
				if not roll_source.is_empty() and roll_sprite != null and roll_sprite.animation == &"keeper_dive_land_roll":
					var roll_grip := ChessFootballKeeperDiveR2.projected_roll_grip(
						camera, xi_raster_meshes.get(current_keeper_id), roll_source,
						save_phase, roll_sprite.flip_h, mode == "tactical",
						XI_BALL_VISUAL_RADIUS, XI_KEEPER_GRIP_CLEARANCE
					)
					if not roll_grip.is_empty():
						var projected: Vector3 = roll_grip["ball"]
						# Absolute timer easing from the captured approach origin,
						# rather than repeatedly lerping the prior output. This
						# removes the short, recursive 2.5-to-3.5-cell catch-up
						# that caused the measured tick-15 jump in both lenses.
						keeper_catch_origin = _keeper_roll_review_start.lerp(projected, float(roll_grip["weight"]))
				ball_at = keeper_catch_origin
				keeper_catch_elapsed = 0.0
				grip_progress = 0.0
			else:
				# Only once the save has finished does the R2 eight-frame
				# reception begin, blending from the last saved-ball position.
				keeper_catch_elapsed += maxf(0.0, delta)
				var progress := smoothstep(
					0.0, 1.0,
					clampf(keeper_catch_elapsed / KEEPER_CATCH_BLEND_SECONDS, 0.0, 1.0),
				)
				ball_at = keeper_catch_origin.lerp(target, progress)
				grip_progress = progress
			if preparing_ground:
				# This is only the visual deposit. The ball remains possessed
				# until the existing AI releases it, and starts at its real origin.
				ball_at = world_to_stage(match_node.ball.global_position, ground_center_y)
				keeper_catch_origin = ball_at
				keeper_catch_elapsed = 0.0
			elif not held_roll_pose.is_empty():
				var driver: AnimatedSprite3D = player_sprites.get(current_keeper_id)
				var source: Dictionary = _keeper_recovery_sources[holding_keeper.team_id][String(held_roll_pose["bank"])]
				var grip_frame := 3 if live_roll_approach else int(held_roll_pose["frame"])
				var grip := ChessFootballKeeperDiveR2.projected_grip(camera, xi_raster_meshes.get(current_keeper_id),
					source, grip_frame, driver.flip_h, mode == "tactical", XI_BALL_VISUAL_RADIUS, XI_KEEPER_GRIP_CLEARANCE)
				if not grip.is_empty():
					var contact: Vector3 = grip["ball"]
					ball_at = _keeper_roll_approach_start.lerp(contact, KeeperRecoveryClock.approach_weight(
						holding_keeper.keeper_save_seconds, holding_keeper.keeper_save_total)) if live_roll_approach else contact
					keeper_catch_origin = ball_at
					keeper_catch_elapsed = 0.0
		else:
			keeper_catch_carrier_id = 0
			keeper_catch_elapsed = 0.0
			_keeper_catch_actor_stage = Vector3.ZERO
		# A real frontal/diagonal XI R2 plant should touch the SINGLE
		# displayed ball, not leave it stranded at the far diagonal
		# possession anchor. Keep the physical 2D ball unchanged; keep
		# its 3D grass shadow on the exact same corrected path.
		var feint_carrier: Footballer = match_node.ball.carrier
		if (
			feint_carrier != null and holding_keeper == null
			and match_node.match_team_size == 11
			and feint_carrier.role != "keeper"
			and feint_carrier.has_ball and feint_carrier.dribble_active()
			and feint_carrier.dribble_mode == "feint"
			and _action_poses_r2_loaded.has("%d:dribble_cut" % feint_carrier.team_id)
			and String(player_run_views.get(feint_carrier.get_instance_id(), "side")) in [
				"front", "back", "front_diagonal", "back_diagonal"
			]
		):
			var feint_progress := 1.0 - clampf(
				feint_carrier.dribble_burst_seconds /
					maxf(feint_carrier.dribble_duration_seconds, 0.001),
				0.0, 1.0
			)
			var foot_anchor := world_to_stage(feint_carrier.global_position, ground_center_y)
			var corrected_ball := xi_feint_display_foot_contact(
				ball_at + dribble_ball_offset, foot_anchor,
				feint_carrier.dribble_direction, feint_carrier.team_id,
				feint_carrier.visual.flip_h, feint_progress
			)
			dribble_ball_offset = corrected_ball - ball_at
		elif (
			feint_carrier != null and holding_keeper == null
			and match_node.match_team_size == 11
			and feint_carrier.role != "keeper"
			and feint_carrier.has_ball and feint_carrier.dribble_active()
			and feint_carrier.dribble_mode in ["cut", "burst"]
			and _action_poses_r2_loaded.has(
				"%d:%s" % [
					feint_carrier.team_id,
					"dribble_cut" if feint_carrier.dribble_mode == "cut"
					else "dribble_burst"
				]
			)
		):
			# Both R2 actions share the same real outward kicking toe.
			# A BURST must read as an intentional long touch, not an
			# ungrounded forward ball with an unrelated extending boot.
			# The physical ball, possession, and speed stay authoritative.
			# Correct only the one visible ball + its existing grass shadow
			# toward the actual lateral R2 extended toe, including mirrored
			# side views. This fades out with the 0.22s cut action.
			var cut_progress := 1.0 - clampf(
				feint_carrier.dribble_burst_seconds /
					maxf(feint_carrier.dribble_duration_seconds, 0.001),
				0.0, 1.0
			)
			var cut_driver: AnimatedSprite3D = player_sprites.get(
				feint_carrier.get_instance_id()
			)
			if cut_driver != null:
				var cut_foot := world_to_stage(feint_carrier.global_position, ground_center_y)
				var visible_ball := xi_cut_display_ball_contact(
					ball_at + dribble_ball_offset, cut_foot,
					cut_driver.flip_h, cut_progress,
					0.68 if feint_carrier.dribble_mode == "burst" else 0.35
				)
				dribble_ball_offset = visible_ball - ball_at
		ball_node.visible = not throw_ball_baked
		ball_node.position = ball_at + dribble_ball_offset
		_sync_ball_visual_roll(delta)
		_sync_keeper_catch_hands(holding_keeper if held_roll_pose.is_empty() else null, ball_at, grip_progress)
		if not held_roll_pose.is_empty() and not preparing_ground:
			ball_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_keeper_recovery_cast_suppressed = true
		elif _keeper_recovery_cast_suppressed:
			ball_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_keeper_recovery_cast_suppressed = false
	if ball_shadow != null:
		# The carried ball is not simultaneously painted at the keeper's boots.
		ball_shadow.visible = (holding_keeper == null or preparing_ground) and not throw_ball_baked
		if ball_shadow.visible:
			ball_shadow.position = world_to_stage(match_node.ball.global_position, 0.010) + dribble_ball_offset
			var shadow_scale: float = lerpf(1.0, 0.62, clampf(float(match_node.ball.flight_height) / 90.0, 0.0, 1.0))
			ball_shadow.scale = Vector3(shadow_scale, 1.0, shadow_scale)

	if penalty_aim_marker != null:
		penalty_aim_marker.visible = match_node.penalty_preview_visible()
		if penalty_aim_marker.visible:
			if match_node.match_team_size == 11:
				var aim_direction: float = 1.0 if match_node.set_piece_team_id == 0 else -1.0
				penalty_aim_marker.position = world_to_stage(
					match_node.penalty_preview_target(),
					ChessFootballMath.goal_bar_world_height(match_node.match_pitch) * 0.55,
				) + Vector3(-aim_direction * 0.08, 0.0, 0.0)
			else:
				penalty_aim_marker.position = world_to_stage(
					match_node.penalty_preview_target(),
					0.045,
				)


	_capture_xi_replay_positions(delta)


# The stable team/roster order is used instead of dictionary iteration.
# Record actual presentation-space positions and visibility, not simulated
# guesses. Capture the actual raster pose alongside the root positions;
# texture references are private, never copied or read back from the GPU.
func _append_xi_replay_positions() -> void:
	if ball_node == null:
		return
	var positions := PackedVector3Array()
	positions.resize(23)
	var body_transforms: Array[Transform3D] = []
	var body_sizes := PackedVector2Array()
	var body_colors := PackedColorArray()
	var body_flags := PackedInt32Array()
	var body_textures: Array[Texture2D] = []
	var number_textures: Array[Texture2D] = []
	var number_offsets := PackedVector2Array()
	var visible_mask: int = 0
	var slot: int = 0
	for team in match_node.teams:
		for athlete: Footballer in team:
			var proxy: Node3D = player_nodes.get(athlete.get_instance_id())
			if proxy == null or slot >= 22:
				return
			var quad: MeshInstance3D = xi_raster_meshes.get(athlete.get_instance_id())
			if quad == null:
				return
			var panel := quad.mesh as QuadMesh
			var material := quad.material_override as StandardMaterial3D
			if panel == null or material == null or material.albedo_texture == null:
				return
			positions[slot] = proxy.position
			body_transforms.append(quad.global_transform)
			body_sizes.append(panel.size)
			body_colors.append(material.albedo_color)
			# bits 0/1/2: horizontal mirror, depth test disabled, body visible.
			# Higher bits: actual billboard mode, including fallen poses.
			var flags: int = int(material.billboard_mode) << 3
			if material.uv1_scale.x < 0.0:
				flags |= 1
			if material.no_depth_test:
				flags |= 2
			if quad.is_visible_in_tree():
				flags |= 4
			body_flags.append(flags)
			body_textures.append(material.albedo_texture)
			number_textures.append(material.detail_albedo)
			number_offsets.append(Vector2(material.uv2_offset.x, material.uv2_offset.y))
			if proxy.visible:
				visible_mask |= 1 << slot
			slot += 1
	if slot != 22:
		return
	positions[22] = ball_node.position
	if ball_node.visible:
		visible_mask |= 1 << 22
	_xi_replay_rolling.append({
		"time": _xi_replay_clock,
		"positions": positions,
		"visible_mask": visible_mask,
		"body_transforms": body_transforms,
		"body_sizes": body_sizes,
		"body_colors": body_colors,
		"body_flags": body_flags,
		"body_textures": body_textures,
		"number_textures": number_textures,
		"number_offsets": number_offsets,
		"ball_transform": ball_node.global_transform,
	})
	while _xi_replay_rolling.size() > XI_REPLAY_MAX_SAMPLES or (
		_xi_replay_rolling.size() > 1
		and _xi_replay_clock - float(_xi_replay_rolling[0]["time"]) > XI_REPLAY_WINDOW_SECONDS
	):
		_xi_replay_rolling.pop_front()


func _clear_xi_replay_rolling() -> void:
	_xi_replay_rolling.clear()
	_xi_replay_clock = 0.0
	_xi_replay_sample_clock = 0.0


func _capture_xi_replay_positions(delta: float) -> void:
	if match_node.match_team_size != 11 or not bool(match_node.get("retro_hd_camera")):
		_clear_xi_replay_rolling()
		_xi_replay_last_goal.clear()
		_xi_replay_goal_latched = false
		return
	if delta <= 0.0 or match_node.pause_menu_open:
		return
	if match_node.goal_restart_active:
		if not _xi_replay_goal_latched:
			_xi_replay_goal_latched = true
			_xi_replay_clock += delta
			_append_xi_replay_positions()
			# Copy once at the real goal transition. No pose playback yet.
			_xi_replay_last_goal = _xi_replay_rolling.duplicate(true) if _xi_replay_rolling.size() >= 2 else []
			_clear_xi_replay_rolling()
		return
	_xi_replay_goal_latched = false
	if match_node.kickoff_active or match_node.halftime_active or match_node.match_finished or match_node.set_piece_active:
		_clear_xi_replay_rolling()
		return
	_xi_replay_clock += delta
	_xi_replay_sample_clock += delta
	if _xi_replay_rolling.is_empty() or _xi_replay_sample_clock >= XI_REPLAY_SAMPLE_INTERVAL:
		# No catch-up samples after a slow frame: record only actual states.
		_xi_replay_sample_clock = fmod(_xi_replay_sample_clock, XI_REPLAY_SAMPLE_INTERVAL)
		_append_xi_replay_positions()


# Diagnostic boundary: expose pose values and texture IDs, never mutable
# texture resources. A future private replay renderer may reuse the refs.
func debug_xi_replay_last_goal() -> Array[Dictionary]:
	var snapshots: Array[Dictionary] = _xi_replay_last_goal.duplicate(true)
	for snapshot in snapshots:
		var texture_ids := PackedInt64Array()
		for texture: Texture2D in snapshot["body_textures"]:
			texture_ids.append(texture.get_instance_id())
		snapshot.erase("body_textures")
		snapshot["body_texture_ids"] = texture_ids
		var number_ids := PackedInt64Array()
		for texture: Texture2D in snapshot["number_textures"]:
			number_ids.append(texture.get_instance_id())
		snapshot.erase("number_textures")
		snapshot["number_texture_ids"] = number_ids
	return snapshots


# Given a 2D movement (X along the field, Y across it), the matching 3D
# movement is (X, 0, Z). Up cross travel gives the horizontal rolling axis;
# a fixed Z-axis spin visibly rolls sideways during vertical passes.
static func ball_roll_axis(velocity: Vector2) -> Vector3:
	if velocity.length_squared() <= 0.001:
		return Vector3.ZERO
	return Vector3(velocity.y, 0.0, -velocity.x).normalized()


func _sync_ball_visual_roll(delta: float) -> void:
	if ball_node == null or delta <= 0.0:
		return
	var velocity: Vector2 = match_node.ball.velocity
	if match_node.ball.carrier != null:
		var owner: Footballer = match_node.ball.carrier
		# XI carries are rolling ground touches, not a stationary ball
		# magnetically following the boots. Keep held keeper balls and
		# historical five-a-side rendering exactly as before.
		if owner.match_pitch != FootballMatchFormation.ELEVEN_PITCH_RECT or owner.role == "keeper":
			return
		# A throw-in ball is carried in the hands, not rolling under the
		# boots. This includes the visible fallback on the near touchline.
		if match_node.set_piece_active and match_node.set_piece_kind == "SAQUE DE BANDA" and owner == match_node.set_piece_player:
			return
		velocity = owner.velocity
	var axis := ball_roll_axis(velocity)
	if axis == Vector3.ZERO:
		return
	ball_node.rotate(axis, velocity.length() * delta * BALL_VISUAL_SPIN_PER_PIXEL)


static func _keeper_locomotion(animation_name: StringName) -> bool:
	var name := String(animation_name)
	return name == "run" or name == "sprint" or name.begins_with("run_") or name.begins_with("sprint_")


# A full XI gait needs to cover roughly the same amount of turf each cycle.
# A fixed FPS makes decelerating players keep pedalling at running speed,
# even though the 2D actor's real velocity is dropping. Advance the VISIBLE
# outfield pose by actual displacement only. This supports future 12-pose
# atlases without pretending that the current approved 8 poses are new art.
# Keep 5v5, keeper clocks, match physics and every authored atlas untouched.
# The XI raster must follow actual CharacterBody2D movement, rather than
# relying on the hidden 2D animation state during support/AI transitions.
static func xi_outfield_motion_animation(
	movement: Vector2, sprinting: bool, previous: StringName = &""
) -> StringName:
	# Avoid idle/run toggles at a single speed threshold. This affects
	# presentation only; do not alter real velocity, pose sizes or input.
	var threshold := 12.0
	var prior := String(previous)
	if prior.begins_with("idle"):
		threshold = 18.0
	elif prior.begins_with("run") or prior.begins_with("sprint"):
		threshold = 8.0
	if movement.length_squared() < threshold * threshold:
		return &"idle"
	return &"sprint" if sprinting else &"run"


# Normal off-ball support movement is usually 60-85% of maximum pace.
# The old 168/180 world-pixel gait covered multiple boot-lengths per loop,
# making teammates move across the grass before the next foot plant.
# Only the XI NON-CARRIER shortens that cycle; attackers with the ball,
# goalkeepers and historical 5v5 keep their existing cadence and assets.
const XI_OFFBALL_RUN_CYCLE_PX := 112.0
const XI_OFFBALL_SPRINT_CYCLE_PX := 132.0


static func xi_offball_stride_advance(
	travel_speed: float, delta: float, frame_count: int,
	base_fps: float, sprinting: bool
) -> float:
	if travel_speed <= 0.0 or delta <= 0.0 or frame_count < 1 or base_fps <= 0.0:
		return 0.0
	var cycle_px: float = (
		XI_OFFBALL_SPRINT_CYCLE_PX if sprinting else XI_OFFBALL_RUN_CYCLE_PX
	)
	var fps: float = travel_speed * float(frame_count) / cycle_px
	# Never skip a painted pose when the Web renderer/physics slows down:
	# a 12-frame sprint can otherwise jump 2-3 images in a 15-20 FPS tick,
	# especially for fast non-carriers. Prioritize completing EVERY pose
	# over catching up the visual gait during a slow frame. This is
	# presentation-only; movement, stamina and tackles remain untouched.
	return minf(delta * minf(fps, base_fps * 1.35), 0.99)


static func xi_outfield_stride_advance(
	travel_speed: float, delta: float, frame_count: int,
	base_fps: float, sprinting: bool
) -> float:
	if travel_speed <= 0.0 or delta <= 0.0 or frame_count < 1 or base_fps <= 0.0:
		return 0.0
	var cycle_travel_px := 180.0 if sprinting else 168.0
	var stride_fps := travel_speed * float(frame_count) / cycle_travel_px
	# Match the off-ball visual clock: a slow renderer must not skip
	# authored carrier stride poses either, especially with dense atlases.
	return minf(delta * minf(stride_fps, base_fps * 1.35), 0.99)


# Draw every original pass/shot pose in its actual lock window. For a
# 0.58-second pass the old fixed 10-FPS clock only reached ~frame 5/8.
# The visual phase uses the same lock that already controls gameplay;
# never prolong the kick or delay the authoritative ball release.
# A short, intentional pivot reveals the original authored side-action
# FOOTWORK for the otherwise unanimated front/diagonal XI dribble. This does
# not claim to be a new front atlas; it is a body turn during the genuine
# possession window. Outside the planted interval and without fully verified
# R2 action art the player's directional runner stays canonical.
static func xi_verified_dribble_pivot_animation(
	base: StringName, view: String, role: String,
	owns_ball: bool, active: bool, mode: String, progress: float,
	has_cut: bool, has_burst: bool
) -> StringName:
	if (
		role == "keeper" or not owns_ball or not active
		or view not in ["front", "back", "front_diagonal", "back_diagonal"]
		or base not in [
			&"run_front", &"run_back", &"run_front_diagonal", &"run_back_diagonal",
			&"sprint_front", &"sprint_back", &"sprint_front_diagonal", &"sprint_back_diagonal"
		]
	):
		return base
	var t := clampf(progress, 0.0, 1.0)
	if mode == "feint":
		return &"dribble_cut" if has_cut and t >= 0.14 and t <= 0.86 else base
	if mode == "cut":
		return &"dribble_cut" if has_cut and t >= 0.16 and t <= 0.87 else base
	if mode == "burst":
		return &"dribble_burst" if has_burst and t >= 0.12 and t <= 0.94 else base
	return base


# A real front/diagonal feint sells one painted R2 side step, then plants
# the opposite foot. The second half is a visual mirror of the SAME verified
# action texture, never a rotation or physical direction reversal. Other
# actions, keepers, five-a-side and fallback directional runs are untouched.
static func xi_feint_pivot_mirror(
	base_flip: bool, team_size: int, view: String, role: String,
	owns_ball: bool, active: bool, mode: String,
	animation: StringName, progress: float
) -> bool:
	if (
		team_size != 11 or role == "keeper" or not owns_ball or not active
		or mode != "feint" or animation != &"dribble_cut"
		or view not in ["front", "back", "front_diagonal", "back_diagonal"]
	):
		return base_flip
	# A clean two-beat counterstep: at the mid-point the shoulder and
	# support foot commit to the opposite side while the ball follows.
	return base_flip != (clampf(progress, 0.0, 1.0) >= 0.5)


# The real feint lasts only 0.24s: playing all eight painted R2 frames
# at ~33 FPS skips most of them on a 15-20 FPS Web client. Hold the two
# actual contact poses instead, so both planted steps are sampled at low
# frame rate. The countdown remains the ONLY clock; no gameplay slowdown.
static func xi_feint_r2_contact_pose(frame_count: int, progress: float) -> float:
	if frame_count < 6:
		return 0.0
	var t := clampf(progress, 0.0, 1.0)
	var fraction := 0.36 if t < 0.5 else 0.72
	return float(clampi(
		int(floorf(float(frame_count - 1) * fraction)), 0, frame_count - 1
	))


# Moving E uses CUT (0.22s), not the stationary FEINT. The original
# eight-frame R2 cut was scanned at ~36 FPS, so low-FPS Web samples could
# skip the authentic fully-extended kicking boot (frame 4) entirely.
# Hold a lead-in, the actual contact, and a short recovery at the same
# authoritative action progress; nothing modifies velocity/collisions.
# The images are the untouched signed R2 originals, never invented frames.
static func xi_cut_r2_contact_pose(frame_count: int, progress: float) -> float:
	if frame_count != ChessFootballActionPosesR2.COLUMNS:
		return 0.0
	var t := clampf(progress, 0.0, 1.0)
	if t < 0.16 or t > 0.87:
		return 0.0
	if t < 0.36:
		return 2.0
	return 4.0 if t <= 0.76 else 6.0


# XI F triggers the authored R2 LONG TOUCH in 0.27s. Its one decisive
# toe extension (frame 5) used to be exposed for only ~34ms at 8 poses /
# 0.27 seconds, so a 15-FPS Web viewer could never distinguish a touch
# from another running step. Hold real preparation, contact AND recovery
# drawings long enough for each to register at 15 FPS, including late
# rendering phases; gameplay speed and cooldown remain untouched.
static func xi_burst_r2_contact_pose(frame_count: int, progress: float) -> float:
	if frame_count != ChessFootballActionPosesR2.COLUMNS:
		return 0.0
	var t := clampf(progress, 0.0, 1.0)
	if t < 0.12 or t > 0.94:
		return 0.0
	if t < 0.37:
		return 3.0
	return 5.0 if t <= 0.69 else 6.0


# An in-place front/diagonal feint must actually change the planted LEG,
# not just tilt the same running frame. Two opposite painted strides from the
# existing approved directional atlas follow the authoritative countdown.
# Side-facing approved R2 poses and normal locomotion keep their own clock.
static func xi_front_feint_foot_pose(frame_count: int, progress: float) -> float:
	if frame_count < 2:
		return 0.0
	var stride := 0.25 if progress < 0.5 else 0.75
	return float(clampi(int(floorf(float(frame_count) * stride)), 0, frame_count - 1))


static func xi_complete_action_phase(
	frame_count: int, total_seconds: float, remaining_seconds: float
) -> float:
	if frame_count < 1 or total_seconds <= 0.0:
		return 0.0
	var progress: float = clampf(
		1.0 - remaining_seconds / total_seconds, 0.0, 1.0
	)
	return minf(float(frame_count - 1), floorf(progress * float(frame_count)))


# The authoritative pass already released the ball when play_action began.
# Do not render its pre-contact wind-up AFTER that event. Use the authored
# strike pose immediately, then the original follow-through/recovery over
# the unchanged action lock. No added input latency or physics delay.
static func _xi_dense_contact_phase(frame_count: int, total_seconds: float, remaining_seconds: float, contact: int, gesture_seconds: float) -> float:
	if frame_count != 16 or total_seconds <= 0.0:
		return xi_complete_action_phase(frame_count, total_seconds, remaining_seconds)
	var elapsed := maxf(0.0, total_seconds - remaining_seconds)
	var visible_seconds := minf(total_seconds, gesture_seconds)
	var progress := clampf(elapsed / visible_seconds, 0.0, 1.0)
	return minf(float(frame_count - 1),
		float(contact) + floorf(progress * float(frame_count - contact)))


# Pre-contact frames 0..6 only; the authoritative release uses frame 7.
# A fallback bank has no verified contact index and must not pretend.
static func xi_kickoff_windup_frame(frame_count: int, remaining: float, duration: float) -> int:
	if frame_count != 16 or duration <= 0.0 or remaining <= 0.0 or remaining > duration:
		return -1
	var progress := clampf(1.0 - remaining / duration, 0.0, 1.0)
	return mini(DENSE_PASS_CONTACT_FRAME - 1, floori(progress * DENSE_PASS_CONTACT_FRAME))


static func xi_dense_live_pass_phase(frame_count: int, total_seconds: float, remaining_seconds: float) -> float:
	return _xi_dense_contact_phase(frame_count, total_seconds, remaining_seconds,
		DENSE_PASS_CONTACT_FRAME, DENSE_PASS_VISIBLE_SECONDS)


static func xi_dense_live_shot_phase(team_id: int, frame_count: int, total_seconds: float, remaining_seconds: float) -> float:
	if team_id not in [0, 1]:
		return xi_complete_action_phase(frame_count, total_seconds, remaining_seconds)
	return _xi_dense_contact_phase(frame_count, total_seconds, remaining_seconds,
		DENSE_SHOT_CONTACT_FRAMES[team_id], DENSE_SHOT_VISIBLE_SECONDS)


static func xi_dense_live_pass_recovered(total_seconds: float, remaining_seconds: float) -> bool:
	return total_seconds > 0.0 and total_seconds - remaining_seconds >= minf(total_seconds, DENSE_PASS_VISIBLE_SECONDS)


# Select only a complete non-looping authored row with the same cell
# geometry as the existing shoot bank. Missing/unapproved rows are absent
# from the bank and retain the established shoot animation.
static func xi_shot_variant_animation(bank: SpriteFrames, style: String) -> StringName:
	if bank == null or style not in Footballer.XI_SHOT_ART_STYLES:
		return &"shoot"
	var candidate := StringName("shoot_" + style)
	if not bank.has_animation(candidate) or bank.get_frame_count(candidate) != 8 or bank.get_animation_loop(candidate):
		return &"shoot"
	if not bank.has_animation(&"shoot") or bank.get_frame_count(&"shoot") == 0:
		return &"shoot"
	var baseline := bank.get_frame_texture(&"shoot", 0)
	if baseline == null:
		return &"shoot"
	for frame in range(8):
		var texture := bank.get_frame_texture(candidate, frame)
		if texture == null or texture.get_size() != baseline.get_size():
			return &"shoot"
	return candidate


func _sync_visible_animation(
	key: int, player: Footballer, sprite: AnimatedSprite3D, wanted: StringName, delta: float
) -> void:
	# Keepers already use a dedicated visible raster clock; outfield actors
	# must use the same strategy or their 3D poses can freeze while the hidden
	# 2D game actor stays on a stale frame. Gameplay, actions and speed remain
	# authoritative in the 2D actor; only raster frame timing lives here.
	var frames := sprite.sprite_frames
	if not frames.has_animation(wanted):
		return
	var count := frames.get_frame_count(wanted)
	if count < 1:
		return
	var is_keeper := player.role == "keeper"
	var phases: Dictionary = keeper_visual_phases if is_keeper else outfield_visual_phases
	var names: Dictionary = keeper_visual_names if is_keeper else outfield_visual_names
	var previous: StringName = names.get(key, &"")
	var phase: float = float(phases.get(key, 0.0))
	if previous != wanted or sprite.animation != wanted:
		var keep_run_phase := _keeper_locomotion(previous) and _keeper_locomotion(wanted)
		var keep_idle_phase := String(previous).begins_with("idle") and String(wanted).begins_with("idle")
		if (
			match_node.match_team_size == 11 and not is_keeper
			and (keep_run_phase or keep_idle_phase)
			and previous != wanted and frames.has_animation(previous)
		):
			# V5 front/diagonal poses and other authored directions can
			# have different frame counts. Preserve fraction of the gait
			# cycle, not the old raw frame index, when turning.
			var previous_count: int = frames.get_frame_count(previous)
			if previous_count > 0 and previous_count != count:
				phase = fposmod(phase, float(previous_count)) * float(count) / float(previous_count)
		if not keep_run_phase and not keep_idle_phase:
			phase = 0.0
			if not is_keeper and _keeper_locomotion(wanted):
				# Retain the roster's deterministic staggered starting stride.
				# Subsequent turns and run/sprint switches keep the live 3D phase.
				phase = float(player.visual.frame)
		sprite.play(wanted)
		# Never race Godot's built-in AnimatedSprite3D clock against physics.
		sprite.pause()
		names[key] = wanted
	var advance := maxf(delta, 0.0) * frames.get_animation_speed(wanted)
	if (
		match_node.match_team_size == 11 and not is_keeper
		and wanted == &"fall_recover" and player.xi_collision_down_seconds > 0.0
	):
		phase = xi_complete_action_phase(
			count, player.xi_collision_down_total, player.xi_collision_down_seconds
		)
	elif (
		match_node.match_team_size == 11 and not is_keeper
		and player.has_ball and player.dribble_active() and player.dribble_mode == "feint"
		and String(wanted) in [
			"run_front", "run_front_diagonal", "run_back", "run_back_diagonal",
			"sprint_front", "sprint_front_diagonal", "sprint_back", "sprint_back_diagonal"
		]
	):
		var feint_progress := 1.0 - clampf(
			player.dribble_burst_seconds / maxf(player.dribble_duration_seconds, 0.001),
			0.0, 1.0
		)
		phase = xi_front_feint_foot_pose(count, feint_progress)
	elif is_keeper and String(wanted).begins_with("keeper_dive_") and player.keeper_dive_recovery_active():
		var save_pose := ChessFootballKeeperDiveR2.save_pose_for(
			player.keeper_dive_landing, player.keeper_save_seconds,
			player.keeper_save_total, player.keeper_save_direction
		)
		if ChessFootballKeeperDiveR2.animation_name(String(save_pose.get("action", ""))) == wanted:
			phase = float(save_pose["frame"])
	elif _keeper_locomotion(wanted):
		# Movement-phase continuity survives turns and run/sprint switches.
		# A stationary actor must not run in place.
		if player.velocity.length() >= 12.0:
			if not is_keeper and match_node.match_team_size == 11:
				var visible_sprinting: bool = String(wanted).begins_with("sprint")
				var off_ball: bool = (
					not player.has_ball and match_node.ball.carrier != player
				)
				# Shorter off-ball footstep distance means actual AI support runs
				# visibly cycle through all the painted leg poses, rather than
				# drifting across the grass with a slow, disconnected gait.
				if off_ball:
					phase += xi_offball_stride_advance(
						player.velocity.length(), delta, count,
						frames.get_animation_speed(wanted), visible_sprinting
					)
				else:
					phase += xi_outfield_stride_advance(
						player.velocity.length(), delta, count,
						frames.get_animation_speed(wanted), visible_sprinting
					)
			else:
				phase += advance * maxf(player.visual.speed_scale, 0.0)
	elif String(wanted).begins_with("idle"):
		# Old one-frame fallback holds; new eight-frame R2 idle breathes in place.
		if count > 1:
			phase += advance
	elif (
		match_node.match_team_size == 11
		and not is_keeper and player.has_ball
		and wanted == &"dribble_cut" and player.dribble_mode == "feint"
		and player.dribble_active()
		and String(player_run_views.get(key, "side")) in [
			"front", "back", "front_diagonal", "back_diagonal"
		]
	):
		var planted_progress := 1.0 - clampf(
			player.dribble_burst_seconds / maxf(player.dribble_duration_seconds, 0.001),
			0.0, 1.0
		)
		phase = xi_feint_r2_contact_pose(count, planted_progress)
	elif (
		match_node.match_team_size == 11
		and not is_keeper
		and player.has_ball and match_node.ball.carrier == player
		and wanted == &"dribble_cut" and player.dribble_mode == "cut"
		and player.dribble_active()
		and _action_poses_r2_loaded.has("%d:dribble_cut" % player.team_id)
		and count == ChessFootballActionPosesR2.COLUMNS
	):
		var cut_progress := 1.0 - clampf(
			player.dribble_burst_seconds / maxf(player.dribble_duration_seconds, 0.001),
			0.0, 1.0
		)
		phase = xi_cut_r2_contact_pose(count, cut_progress)
	elif (
		match_node.match_team_size == 11
		and not is_keeper
		and player.has_ball and match_node.ball.carrier == player
		and wanted == &"dribble_burst" and player.dribble_mode == "burst"
		and player.dribble_active()
		and _action_poses_r2_loaded.has("%d:dribble_burst" % player.team_id)
		and count == ChessFootballActionPosesR2.COLUMNS
	):
		var burst_progress := 1.0 - clampf(
			player.dribble_burst_seconds / maxf(player.dribble_duration_seconds, 0.001),
			0.0, 1.0
		)
		phase = xi_burst_r2_contact_pose(count, burst_progress)
	elif (
		match_node.match_team_size == 11
		and not is_keeper
		and wanted in [&"dribble_cut", &"dribble_burst"]
		and player.dribble_active()
	):
		phase = xi_complete_action_phase(
			count, player.dribble_duration_seconds, player.dribble_burst_seconds
		)
	elif (
		_dense_live_outfield_installed and match_node.match_team_size == 11 and not is_keeper
		and wanted == &"slide_rise" and player.xi_slide_recovery_active()
	):
		phase = DenseRunBank.slide_rise_phase(player.action_lock_seconds)
	elif (
		_dense_live_outfield_installed and match_node.match_team_size == 11 and not is_keeper
		and wanted == &"slide_tackle" and player.xi_slide_recovery_active()
		and not _action_poses_r2_loaded.has("%d:slide_tackle" % player.team_id)
	):
		phase = xi_complete_action_phase(count, player.action_visual_duration_seconds, player.action_lock_seconds)
	elif (
		_dense_live_outfield_installed and match_node.match_team_size == 11 and not is_keeper
		and wanted == &"tackle" and player.action_visual_duration_seconds > 0.0
		and DenseRunBank.has_painted_tackle(frames)
	):
		phase = DenseRunBank.tackle_phase(
			player.action_visual_duration_seconds, player.action_lock_seconds,
			Footballer.TACKLE_ACTIVE_SECONDS
		)
	elif (
		match_node.match_team_size == 11
		and not is_keeper
		and (
			wanted in [&"pass", &"shoot", &"shoot_ground", &"shoot_power", &"shoot_chip", &"shoot_finesse"]
			or (
				wanted in [&"tackle", &"slide_tackle"]
				and _action_poses_r2_loaded.has(
					"%d:%s" % [player.team_id, String(wanted)]
				)
			)
		)
		and player.action_lock_seconds > 0.0
		and player.action_visual_duration_seconds > 0.0
	):
		if _dense_live_outfield_installed and wanted == &"pass":
			phase = xi_dense_live_pass_phase(
				count, player.action_visual_duration_seconds, player.action_lock_seconds
			)
		elif _dense_live_outfield_installed and wanted == &"shoot":
			phase = xi_dense_live_shot_phase(
				player.team_id, count, player.action_visual_duration_seconds, player.action_lock_seconds
			)
		else:
			phase = xi_complete_action_phase(
				count, player.action_visual_duration_seconds, player.action_lock_seconds
			)
	else:
		phase += advance * maxf(player.visual.speed_scale, 0.0)
	if frames.get_animation_loop(wanted):
		phase = fposmod(phase, float(count))
	else:
		phase = minf(phase, float(count - 1))
	phases[key] = phase
	sprite.frame = clampi(int(floorf(phase)), 0, count - 1)


static func view_compensation(animation_name: StringName) -> Vector2:
	var name := String(animation_name)
	if name in [
		"run_front_diagonal", "run_back_diagonal",
		"sprint_front_diagonal", "sprint_back_diagonal",
	]:
		return Vector2(DIAGONAL_WIDTH_COMPENSATION, 1.0)
	return Vector2.ONE


static func xi_v3_diagonal_width_trim(
	animation_name: StringName, team_size: int, is_keeper: bool, v3_loaded: bool
) -> float:
	if team_size != 11 or is_keeper or not v3_loaded:
		return 1.0
	var name := String(animation_name)
	if name in [
		"run_front_diagonal", "run_back_diagonal",
		"sprint_front_diagonal", "sprint_back_diagonal",
	]:
		return XI_V3_DIAGONAL_WIDTH_TRIM
	return 1.0


# The broadcast camera is pitched toward the grass. Depth-ratio scaling
# alone does not equalize projected body height: the visible vertical span
# also changes with a footballer's lane (especially the NEAR touchline).
# Measure a ground-to-head reference segment through the actual camera.
# Keeping a single projected height across lanes avoids shrinking wingers;
# fixed-world gameplay coordinates, physical contact and PNGs are untouched.
# Reference depends on camera pose, not on the 22 individual actors.
# In broadcast, compute it once after updating this frame's camera.
static func xi_projected_reference_pixels(view_camera: Camera3D) -> float:
	if view_camera == null or view_camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return 0.0
	var reference := Vector3(view_camera.global_position.x, 0.02, 0.0)
	var head := reference + Vector3.UP * 1.48
	if view_camera.is_position_behind(reference) or view_camera.is_position_behind(head):
		return 0.0
	return view_camera.unproject_position(reference).distance_to(
		view_camera.unproject_position(head)
	)


# Project the same 1.48m reference segment through the neutral XI centre
# camera, using Godot's vertical FOV (KEEP_HEIGHT). This depends only on
# viewport geometry, not on ball lane, active actor or live camera pitch.
# No auxiliary Camera3D, texture readback or per-actor projection work.
static func xi_dense_broadcast_reference_pixels(view_size: Vector2) -> float:
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return 0.0
	var camera_y := BROADCAST_HEIGHT * XI_BROADCAST_HEIGHT_SCALE
	var camera_z := BROADCAST_DEPTH * XI_BROADCAST_DEPTH_SCALE
	var forward := Vector2(-camera_y, BROADCAST_BASE_LOOK_Z - camera_z).normalized()
	var up := Vector2(-forward.y, forward.x)
	var ground := Vector2(0.02 - camera_y, -camera_z)
	var head := ground + Vector2(1.48, 0.0)
	var fov := xi_broadcast_fov_for_aspect(view_size) - XI_BROADCAST_CENTER_ZOOM_DEGREES
	return absf(head.dot(up) / head.dot(forward) - ground.dot(up) / ground.dot(forward)) \
		* view_size.y * 0.5 / tan(deg_to_rad(fov) * 0.5)


# Project head and ground once, then use the same pair for the legacy
# and exact vertical scales. Dense open play needs both during camera
# blending; the original two-argument callers retain their old result.
static func xi_projected_body_scale(
	view_camera: Camera3D, stage_position: Vector3, reference_pixels: float = -1.0,
	vertical_mix: float = 0.0
) -> float:
	if view_camera == null or view_camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return 1.0
	var ground := Vector3(stage_position.x, 0.02, stage_position.z)
	var head := ground + Vector3.UP * 1.48
	if view_camera.is_position_behind(ground) or view_camera.is_position_behind(head):
		return 1.0
	var wanted_reference: float = (
		reference_pixels if reference_pixels >= 0.0
		else xi_projected_reference_pixels(view_camera)
	)
	if wanted_reference < 0.01:
		return 1.0
	var ground_screen := view_camera.unproject_position(ground)
	var head_screen := view_camera.unproject_position(head)
	var projected := ground_screen.distance_to(head_screen)
	if projected < 0.01:
		return 1.0
	var legacy := clampf(
		wanted_reference / projected,
		MIN_PERSPECTIVE_BODY_SCALE, MAX_PERSPECTIVE_BODY_SCALE
	)
	if vertical_mix <= 0.0 or reference_pixels <= 0.01:
		return legacy
	# Exact vertical projection, including the head's changing depth.
	# Preserve the existing fallback, clamps and cinematic blend.
	var vertical_pixels := absf(ground_screen.y - head_screen.y)
	if vertical_pixels <= 0.01:
		return legacy
	var forward := -view_camera.global_transform.basis.z
	var ground_depth := (ground - view_camera.global_position).dot(forward)
	var head_depth_delta := 1.48 * Vector3.UP.dot(forward)
	var ratio := reference_pixels / vertical_pixels
	var denominator := ground_depth + head_depth_delta * (1.0 - ratio)
	if ground_depth <= 0.01 or denominator <= 0.01:
		return legacy
	var exact := clampf(ratio * ground_depth / denominator,
		MIN_PERSPECTIVE_BODY_SCALE, MAX_PERSPECTIVE_BODY_SCALE)
	return lerpf(legacy, exact, vertical_mix)


static func xi_dense_vertical_body_scale(
	view_camera: Camera3D, stage_position: Vector3, reference_pixels: float
) -> float:
	return xi_projected_body_scale(view_camera, stage_position, reference_pixels, 1.0)


static func perspective_body_scale(view_camera: Camera3D, stage_position: Vector3) -> float:
	if view_camera == null or view_camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return 1.0
	# Use CAMERA FORWARD depth, not Euclidean distance: a player's horizontal
	# lane should not make them larger at the same pitch depth.
	var forward := -view_camera.global_transform.basis.z
	var reference_point := Vector3(view_camera.global_position.x, PLAYER_BASE_Y, 0.0)
	var reference_depth := (reference_point - view_camera.global_position).dot(forward)
	var player_depth := (
		(stage_position + Vector3.UP * PLAYER_BASE_Y) - view_camera.global_position
	).dot(forward)
	if reference_depth <= 0.01 or player_depth <= 0.01:
		return 1.0
	return clampf(
		player_depth / reference_depth,
		MIN_PERSPECTIVE_BODY_SCALE, MAX_PERSPECTIVE_BODY_SCALE
	)


# Remote XI footballers occupy fewer screen pixels: dramatic synthetic body
# sway, lean and squash can move the boot silhouette off its contact decal.
# Smoothly reduce only the EXTRA procedural motion at far broadcast depth.
# Never change the authored atlas, the perspective body-size correction, or
# the 2D match movement; 5v5 keeps its existing appearance.
static func xi_distant_stride_weight(depth_scale: float) -> float:
	var remote: float = clampf((depth_scale - 1.0) / 0.55, 0.0, 1.0)
	var eased: float = remote * remote * (3.0 - 2.0 * remote)
	return lerpf(1.0, 0.35, eased)


static func _animation_luminance(frames: SpriteFrames, name: StringName) -> float:
	if not frames.has_animation(name):
		return 0.0
	var count := frames.get_frame_count(name)
	if count < 1:
		return 0.0
	var sample_indexes := [0, maxi(0, count / 2), count - 1]
	var total := 0.0
	for sample_index in sample_indexes:
		total += ChessFootballSpriteBank.frame_luminance(
			frames.get_frame_texture(name, sample_index)
		)
	return total / float(sample_indexes.size())


func _tonal_view_gain(sprite: AnimatedSprite3D) -> float:
	return _tonal_view_gain_for(sprite.sprite_frames, sprite.animation)


func _tonal_view_gain_for(frames: SpriteFrames, animation: StringName) -> float:
	if not frames.has_animation(animation) or frames.get_frame_count(animation) < 1:
		return 1.0
	# The live Dense installer gives all ten outfielders of one club the
	# same Texture2D objects in separate SpriteFrames banks. Key by that
	# immutable source, so a new view is measured once per club, not ten
	# times on different physics frames.
	var dense_shared: bool = _dense_live_outfield_installed and frames.has_animation(&"fall_recover")
	var identity: int = (
		frames.get_frame_texture(animation, 0).get_instance_id()
		if dense_shared else frames.get_instance_id()
	)
	var key := "%d:%s" % [identity, String(animation)]
	if tone_gain_cache.has(key):
		return float(tone_gain_cache[key])
	var target := 0.0
	if dense_shared:
		var baseline_key := "baseline:%d:%d" % [
			frames.get_frame_texture(&"run_front", 0).get_instance_id(),
			frames.get_frame_texture(&"run", 0).get_instance_id()
		]
		if tone_gain_cache.has(baseline_key):
			target = float(tone_gain_cache[baseline_key])
		else:
			var frontal := _animation_luminance(frames, &"run_front")
			var side := _animation_luminance(frames, &"run")
			target = (frontal + side) * 0.5 if frontal > 0.01 and side > 0.01 else 0.0
			tone_gain_cache[baseline_key] = target
	else:
		var frontal := _animation_luminance(frames, &"run_front")
		var side := _animation_luminance(frames, &"run")
		target = (frontal + side) * 0.5 if frontal > 0.01 and side > 0.01 else 0.0
	var wanted := _animation_luminance(frames, animation)
	if target <= 0.01 or wanted <= 0.01:
		return 1.0
	# Equalize within each sprite identity, not across different club colors
	# or skin tones. This deliberately preserves the approved painted shading.
	var gain := clampf(target / wanted, 0.88, 1.12)
	tone_gain_cache[key] = gain
	return gain


static func normalized_body_scale(pixel_height: float) -> float:
	# The clamp fails safely on malformed or extremely short silhouettes;
	# smoke asserts that every approved source fits the expected body envelope.
	return clampf(CANONICAL_BODY_HEIGHT_PIXELS / maxf(pixel_height, 1.0), 0.80, 1.40)


func _canonical_body_scale(sprite: AnimatedSprite3D, role: String = "", team_id: int = -1) -> float:
	var current_name := String(sprite.animation)
	var view := "side"
	for prefix in ["run_", "sprint_", "idle_"]:
		if current_name.begins_with(prefix):
			view = current_name.trim_prefix(prefix)
			break
	var reference_name := ChessFootballRunDirection.animation_for(&"run", view)
	# A one-frame Dense idle is borrowed from another row of the same bank.
	# Scale it exactly like that row, instead of normalizing the stopped
	# pose on its own and changing body size whenever somebody stops.
	var shared_dense_idle := false
	if (
		_dense_live_outfield_installed and match_node.match_team_size == 11
		and role != "keeper" and (current_name == "idle" or current_name.begins_with("idle_"))
		and sprite.sprite_frames.get_frame_count(sprite.animation) == 1
		and sprite.sprite_frames.has_animation(reference_name)
		and sprite.sprite_frames.get_frame_count(reference_name) > 0
	):
		var held := sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
		if held == sprite.sprite_frames.get_frame_texture(reference_name, 0):
			shared_dense_idle = true
		elif held == DenseRunBank.stance_texture(sprite.sprite_frames, team_id, view):
			shared_dense_idle = true
			reference_name = DenseRunBank.stance_scale_reference(view)
	# In XI a verified animated R2 idle has eight breathing frames. Measuring
	# the CURRENT frame changes sprite scale each time the body moves, making
	# otherwise stationary players visibly swell/shrink. Use one stable
	# silhouette reference for the whole authored loop (no atlas edits).
	# One-frame historical idles and the legacy 5v5 retain their old path.
	if not shared_dense_idle and (current_name == "idle" or current_name.begins_with("idle_")):
		var idle_frames := sprite.sprite_frames
		var idle_count := idle_frames.get_frame_count(sprite.animation)
		if match_node.match_team_size == 11 and idle_count > 1:
			var idle_key := "idle:%s:%d:%s" % [role, team_id, current_name]
			if body_scale_cache.has(idle_key):
				return float(body_scale_cache[idle_key])
			var idle_heights: Array[float] = []
			for frame_id in range(idle_count):
				var frame_texture := idle_frames.get_frame_texture(sprite.animation, frame_id)
				var frame_height := ChessFootballSpriteBank.frame_height(frame_texture)
				if frame_height < 60.0:
					push_error("Chess Football: invalid animated idle silhouette")
					return 1.0
				idle_heights.append(frame_height)
			idle_heights.sort()
			var mid := int(idle_heights.size() / 2)
			var reference_height := (
				(idle_heights[mid - 1] + idle_heights[mid]) * 0.5
				if idle_heights.size() % 2 == 0 else idle_heights[mid]
			)
			var fixed_scale := normalized_body_scale(reference_height)
			body_scale_cache[idle_key] = fixed_scale
			return fixed_scale
		var stance := idle_frames.get_frame_texture(sprite.animation, sprite.frame)
		var height := ChessFootballSpriteBank.frame_height(stance)
		if height >= 60.0:
			return normalized_body_scale(height)
	# The ball carrier sometimes uses an older, separately painted 8-pose
	# carry/dribble atlas instead of the 12-pose v3 running row. Measuring
	# its height from v3 'run' makes the player pop in size on possession.
	if current_name in ["carry", "dribble", "dribble_cut", "dribble_burst", "hero_feint", "hero_cut"]:
		reference_name = StringName(current_name)
	# Different club sheets and action sources must never share a cached
	# height; measure only once per family, not once per actor or frame.
	var cache_key := "%s:%d:%s" % [role, team_id, String(reference_name)]
	if body_scale_cache.has(cache_key):
		return float(body_scale_cache[cache_key])
	if not sprite.sprite_frames.has_animation(reference_name):
		push_error("Chess Football: missing approved run reference " + String(reference_name))
		return 1.0
	# Measure once per authored view from three cycle poses, not once per
	# player/frame. This avoids size pumping as legs alternate and avoids
	# repeated GPU readbacks during play.
	var heights: Array[float] = []
	var samples := [0, 3, 6] if sprite.sprite_frames.get_frame_count(reference_name) == 8 else [0, 4, 8]
	for frame_id in samples:
		var sample := sprite.sprite_frames.get_frame_texture(reference_name, frame_id) as ImageTexture
		if sample == null:
			push_error("Chess Football: non-raster canonical height sample")
			return 1.0
		# Verified raster frames already register their opaque height
		# from CPU pixels during decode; avoid a first-use GPU readback.
		var sample_height := ChessFootballSpriteBank.frame_height(sample)
		if sample_height <= 0.0:
			# Compatibility for unregistered legacy or test-only textures.
			var source_image := sample.get_image()
			if source_image != null:
				sample_height = float(source_image.get_used_rect().size.y)
		if sample_height < 60.0:
			push_error("Chess Football: empty/invalid approved football silhouette")
			return 1.0
		heights.append(sample_height)
	heights.sort()
	var scale := normalized_body_scale(heights[1])
	body_scale_cache[cache_key] = scale
	return scale


# A short body-only scrape across the planted contact shadow, driven by
# the authoritative action lock. Zero before/after contact so the sprite
# never teleports on return to running; no player/collider movement.
# Temporary Dense slide uses the existing side-gait frames. Ease into the
# low pose and out of it across the real committed recovery clock, not the
# abrupt boolean contact window. This does not claim new slide paintings.
static func xi_dense_slide_recovery_weight(total: float, remaining: float) -> float:
	if total <= 0.0 or remaining <= 0.0:
		return 0.0
	var elapsed := clampf(total - remaining, 0.0, total)
	return smoothstep(0.0, 0.08, elapsed) * smoothstep(0.0, 0.36, remaining)


static func xi_slide_scrape_weight(total_seconds: float, remaining_seconds: float) -> float:
	if total_seconds <= 0.0 or remaining_seconds <= 0.0:
		return 0.0
	var progress := clampf(1.0 - remaining_seconds / total_seconds, 0.0, 1.0)
	return maxf(0.0, sin(PI * progress))


# (lateral sway in stage units, shoulder lean degrees, width multiplier).
# Fully fades at the beginning/end of a successful real dribble. Deliberately
# visual-only and deterministic: no timers, random effects or asset changes.
# Feints counter-lean; cuts/long touches plant once in the chosen direction.
static func xi_dribble_fallback_footwork(mode: String, progress: float) -> Vector3:
	var t := clampf(progress, 0.0, 1.0)
	var contact := sin(PI * t)
	if mode == "feint":
		var counterstep := sin(TAU * t) * contact
		# Two distinct, grounded shoulder plants at the actual broadcast scale.
		return Vector3(0.20 * counterstep, 25.0 * counterstep, 1.0 - 0.065 * contact)
	if mode == "burst":
		return Vector3(0.13 * contact, 19.0 * contact, 1.0 - 0.05 * contact)
	return Vector3(0.145 * contact, 22.0 * contact, 1.0 - 0.06 * contact)


# The authored SIDE R2 planted foot is on opposite screen sides for the
# two clubs, whereas the actual XI carrier anchor can sit well ahead in a
# diagonal. A bigger lateral offset alone made the ball visibly miss the
# painted boot. Blend the SAME displayed ball toward a bounded contact point
# at the player's feet, with a continuous right-to-left crossing (no snap
# when the second R2 frame is mirrored). Keep its 2D authority unchanged.
static func xi_feint_display_foot_contact(
	base_ball: Vector3, carrier_foot: Vector3,
	travel: Vector2, team_id: int, base_flip: bool, progress: float
) -> Vector3:
	if team_id not in [0, 1] or travel.length_squared() < 0.001:
		return base_ball
	var t := clampf(progress, 0.0, 1.0)
	var weight := clampf(sin(PI * t) * 1.08, 0.0, 0.94)
	if weight <= 0.0:
		return base_ball
	var dir := travel.normalized()
	var art_side := (1.0 if team_id == 0 else -1.0) * (
		-1.0 if base_flip else 1.0
	)
	# Traverse the two boots continuously even though the source R2
	# bitmap changes at 50%. The old diagonal ball could sit a full
	# boot-length beyond the painted leg.
	var cross := cos(PI * clampf((t - 0.14) / 0.72, 0.0, 1.0))
	var target := carrier_foot + Vector3(
		dir.x * 0.20 + art_side * 0.30 * cross, 0.0, dir.y * 0.20
	)
	return base_ball.lerp(target, weight)


# The real R2 moving CUT plants a fully extended boot to the lateral
# side of its authored SIDE frame. Holding that boot alone left the
# visible XI ball on the old forward axis (especially in front/diagonal
# camera views). Draw the SAME existing ball close to that foot, with
# a bounded smooth return to the unchanged 2D anchor. No new ball, trail,
# script timer, fake sprites, or gameplay change.
static func xi_cut_display_ball_contact(
	base_ball: Vector3, carrier_foot: Vector3,
	base_flip: bool, progress: float, kick_reach: float = 0.35
) -> Vector3:
	var t := clampf(progress, 0.0, 1.0)
	var weight := clampf(sin(PI * t) * 0.98, 0.0, 0.92)
	# F uses the farther authored kicking toe; fade its visual ball
	# back to the authoritative anchor DURING R2 recovery, not after
	# the regular runner returns. Moving E keeps its old envelope.
	if kick_reach > 0.35:
		weight *= 1.0 - smoothstep(0.69, 0.94, t)
	if weight <= 0.0:
		return base_ball
	var foot_sign := -1.0 if base_flip else 1.0
	var target := carrier_foot + Vector3(clampf(kick_reach, 0.0, 0.72) * foot_sign, 0.0, 0.04)
	return base_ball.lerp(target, weight)


# Only the DISPLAYED XI ball follows the planted foot while the actual
# possession action is active. Physics, keeper catches and the 2D ball remain
# authoritative and untouched. Bounded offsets return to zero at both ends;
# no independent clock or after-image can cause a phantom dribble.
# A feint sells one side with the shoulder, then nudges the ball across the
# opposite boot. A cut moves it laterally; a long touch pushes it forward.
static func xi_dribble_visual_ball_offset(mode: String, progress: float, direction: Vector2) -> Vector3:
	var t := clampf(progress, 0.0, 1.0)
	var weight := maxf(0.0, sin(PI * t))
	if weight <= 0.0 or direction.length_squared() < 0.001:
		return Vector3.ZERO
	var forward := direction.normalized()
	var side := Vector2(-forward.y, forward.x)
	var lateral := 0.0
	var lead := 0.0
	if mode == "feint":
		var counterstep := sin(TAU * t)
		# The previous first touch (0.08) was a third of the countertouch
		# and barely registered in XI broadcast. Balance the *display* ball
		# between the two real R2 planted feet. Both signed contacts still
		# decay to zero with the authoritative 0.24s action countdown.
		lateral = (0.26 * maxf(counterstep, 0.0) - 0.30 * maxf(-counterstep, 0.0)) * weight
	elif mode == "burst":
		lead = 0.33 * weight
	else:
		lateral = 0.31 * weight
		lead = 0.08 * weight
	var step: Vector2 = side * lateral + forward * lead
	return Vector3(step.x, 0.0, step.y)


func _sync_player_secondary_motion(
	player: Footballer, sprite: AnimatedSprite3D, proxy: Node3D, delta: float = 0.0,
	contact_shadow: MeshInstance3D = null
) -> void:
	var animation_name := String(sprite.animation)
	var frame_count := maxi(1, sprite.sprite_frames.get_frame_count(sprite.animation))
	# The visible 3D sprite changes texels on whole frames, but its secondary
	# weight transfer must follow the sub-frame clock. Quantizing sway/bob to
	# sprite.frame made each eight-pose run hitch at broadcast zoom.
	var phase_frames: float = float(sprite.frame)
	if _keeper_locomotion(sprite.animation):
		var phases: Dictionary = keeper_visual_phases if player.role == "keeper" else outfield_visual_phases
		phase_frames = float(phases.get(player.get_instance_id(), phase_frames))
	var phase := TAU * phase_frames / float(frame_count)
	var speed_ratio := clampf(player.velocity.length() / maxf(player.base_speed, 1.0), 0.0, 1.4)
	var moving_weight := clampf(speed_ratio, 0.0, 1.0)
	var bob := sin(phase) * 0.012
	var lateral_sway := sin(phase) * 0.010
	# V22 stops undoing the authored anatomy in the 3D presenter. The old
	# 0.90x/1.08y baseline made every improved atlas read tall and paper-thin
	# at broadcast scale. Keep the idle silhouette close to authored proportions;
	# reserve stronger deformation for genuinely explosive actions.
	var stretch_x := 0.98
	var stretch_y := 1.02
	var tilt_degrees := sin(phase) * 0.7
	var facing_sign := -1.0 if sprite.flip_h else 1.0
	var slide_scrape_weight := 0.0
	var authored_keeper_dive := player.role == "keeper" and animation_name.begins_with("keeper_dive_") and (player.keeper_dive_recovery_active() or sprite.animation in [KEEPER_RECOVERY_ANIMATION, KEEPER_TRANSITION_ANIMATION])
	if authored_keeper_dive:
		# The row itself paints takeoff, flight and landing; keep that anatomy.
		bob = 0.0
		lateral_sway = 0.0
		stretch_x = 1.0
		stretch_y = 1.0
		tilt_degrees = 0.0

	if animation_name == "idle" or animation_name.begins_with("idle_"):
		# The authored eight-frame cycle supplies its own breathing/weight shift.
		# No synthetic ground bob, tilt or sway: boots stay planted.
		bob = 0.0
		lateral_sway = 0.0
		tilt_degrees = 0.0
	elif animation_name == "run" or animation_name.begins_with("run_"):
		bob = absf(sin(phase)) * (PLAYER_RUN_BOB + 0.014) * moving_weight
		lateral_sway = sin(phase) * 0.029 * moving_weight
		stretch_x = 0.97 + absf(cos(phase)) * 0.018
		stretch_y = 1.025 - absf(cos(phase)) * 0.012
		tilt_degrees = -facing_sign * (4.5 + sin(phase) * 1.5) * moving_weight
	elif animation_name == "sprint" or animation_name.begins_with("sprint_"):
		bob = absf(sin(phase)) * (PLAYER_SPRINT_BOB + 0.020) * moving_weight
		lateral_sway = sin(phase) * 0.038 * moving_weight
		stretch_x = 0.95 + absf(cos(phase)) * 0.028
		stretch_y = 1.04 - absf(cos(phase)) * 0.018
		tilt_degrees = -facing_sign * (7.5 + sin(phase) * 1.8) * moving_weight
	elif animation_name == "pass":
		bob = absf(sin(phase)) * 0.025
		lateral_sway = -facing_sign * 0.026 * sin(phase)
		stretch_x = 0.98
		stretch_y = 1.02
		tilt_degrees = -facing_sign * 6.0
	elif animation_name == "shoot":
		bob = absf(sin(phase)) * 0.038
		lateral_sway = -facing_sign * 0.036 * sin(phase)
		stretch_x = 1.00
		stretch_y = 1.01
		tilt_degrees = -facing_sign * 12.0
	elif animation_name in ["shoot_ground", "shoot_power", "shoot_chip", "shoot_finesse", String(KEEPER_FOOT_REVIEW_ANIMATION)]:
		# A reviewed kick row supplies the body lean and planted foot.
		bob = 0.0
		lateral_sway = 0.0
		stretch_x = 1.0
		stretch_y = 1.0
		tilt_degrees = 0.0
	elif animation_name in ["dribble_cut", "dribble_burst", "hero_feint", "hero_cut"]:
		# The eight source poses supply the actual change of direction/stride.
		# Avoid a second procedural tilt or bounce that shifts the boots.
		bob = 0.0
		lateral_sway = 0.0
		stretch_x = 1.0
		stretch_y = 1.0
		tilt_degrees = 0.0
	elif animation_name == "slide_rise":
		# The painted lowering and rise poses supply the knee and hip trajectory.
		bob = 0.0
		lateral_sway = 0.0
		stretch_x = 1.0
		stretch_y = 1.0
		tilt_degrees = 0.0
	elif animation_name in ["tackle", "slide_tackle"]:
		if (
			_dense_live_outfield_installed and animation_name == "tackle"
			and DenseRunBank.has_painted_tackle(sprite.sprite_frames)
		):
			# The painted poses already show the effort: no squash or shift.
			bob = 0.0
			lateral_sway = 0.0
			stretch_x = 1.0
			stretch_y = 1.0
			tilt_degrees = 0.0
		elif _action_poses_r2_loaded.has("%d:%s" % [player.team_id, animation_name]):
			# Source slides are already low and horizontal. The old renderer
			# rotated/stretched the fallback tackle sprite into a fake slide.
			bob = 0.0
			lateral_sway = 0.0
			stretch_x = 1.0
			stretch_y = 1.0
			tilt_degrees = 0.0
			if animation_name == "slide_tackle" and match_node.match_team_size == 11:
				slide_scrape_weight = xi_slide_scrape_weight(
					player.action_visual_duration_seconds,
					player.action_lock_seconds
				)
				# A subtle forward pitch scrape; the frame's opaque boot baseline
				# remains grounded and the 2D action / collision never moves.
				lateral_sway = facing_sign * 0.075 * slide_scrape_weight
				tilt_degrees = -facing_sign * 2.5 * slide_scrape_weight
		elif (
			_dense_live_outfield_installed and match_node.match_team_size == 11
			and player.role != "keeper" and animation_name == "slide_tackle"
			and player.xi_slide_recovery_active()
		):
			var weight := xi_dense_slide_recovery_weight(
				player.action_visual_duration_seconds, player.action_lock_seconds)
			bob = -0.105 * weight
			lateral_sway = facing_sign * 0.095 * weight
			stretch_x = lerpf(1.0, 1.16, weight)
			stretch_y = lerpf(1.0, 0.80, weight)
			tilt_degrees = -facing_sign * 31.0 * weight
		elif player.tackle_aggressive_active():
			bob = -0.105
			lateral_sway = facing_sign * 0.095
			stretch_x = 1.16
			stretch_y = 0.80
			tilt_degrees = -facing_sign * 31.0
		else:
			bob = -0.050
			lateral_sway = facing_sign * 0.065
			stretch_x = 1.04
			stretch_y = 0.94
			tilt_degrees = -facing_sign * 17.0
	elif animation_name == "celebrate":
		if (
			_dense_live_outfield_installed and match_node.match_team_size == 11
			and player.role != "keeper"
			and DenseRunBank.has_held_celebration(sprite.sprite_frames, player.team_id)
		):
			# Both boots hold the same real painted stance. The existing
			# goal countdown alone drives the lift; no artificial leg cycle.
			bob = 0.095 * DenseRunBank.celebration_hop(
				match_node.GOAL_CELEBRATION_SECONDS, match_node.goal_restart_seconds_remaining
			) if match_node.goal_restart_active else 0.0
			lateral_sway = 0.0
			stretch_x = 1.0
			stretch_y = 1.0
			tilt_degrees = 0.0
		else:
			bob = absf(sin(phase)) * 0.095
			lateral_sway = sin(phase * 0.5) * 0.022
			stretch_x = 0.98
			stretch_y = 1.05

	# Only the keeper receives stronger *visible* weight transfer.
	# It shares the same 8-frame cadence; no animation restarts or added clocks.
	# At broadcast distance the current canonical feet and gloves otherwise
	# move less than a couple of screen pixels, reading as a sliding cut-out.
	# This is presentation only: collisions, AI speed and the authored atlas
	# remain unchanged; stops and save/tackle animations keep their own poses.
	if (
		player.role == "keeper"
		and moving_weight > 0.0
		and (animation_name == "run" or animation_name.begins_with("run_")
			or animation_name == "sprint" or animation_name.begins_with("sprint_"))
	):
		var foot_phase := sin(phase)
		lateral_sway += foot_phase * KEEPER_STRIDE_EXTRA_SWAY * moving_weight
		bob += absf(foot_phase) * KEEPER_STRIDE_EXTRA_BOB * moving_weight
		tilt_degrees += foot_phase * KEEPER_STRIDE_EXTRA_LEAN_DEGREES * moving_weight
		stretch_x *= 1.0 + foot_phase * 0.035 * moving_weight
	# During an actual XI penalty the defending keeper braces on the line.
	# This is camera-facing body posture only: no player, collision or save
	# position is changed. Real lateral velocity determines which way they
	# lean. The weight fades over several frames after the restart ends.
	if player.role == "keeper":
		var keeper_id: int = int(player.get_instance_id())
		var guard_active: bool = (
			match_node.match_team_size == 11
			and match_node.set_piece_active
			and match_node.set_piece_kind == "PENALTI"
			and player.team_id != match_node.set_piece_team_id
			and not player.keeper_save_active()
			and sprite.animation != &"keeper_catch"
		)
		var guard_weight: float = move_toward(
			float(penalty_keeper_guard_blends.get(keeper_id, 0.0)),
			1.0 if guard_active else 0.0,
			maxf(0.0, delta) * XI_PENALTY_KEEPER_GUARD_BLEND_SPEED
		)
		penalty_keeper_guard_blends[keeper_id] = guard_weight
		if guard_weight > 0.0:
			stretch_x = lerpf(stretch_x, XI_PENALTY_KEEPER_GUARD_WIDTH, guard_weight)
			stretch_y = lerpf(stretch_y, XI_PENALTY_KEEPER_GUARD_HEIGHT, guard_weight)
			var lateral_speed: float = clampf(
				player.velocity.y / maxf(match_node.PENALTY_KEEPER_MOVE_SPEED, 1.0),
				-1.0, 1.0
			)
			tilt_degrees += lateral_speed * XI_PENALTY_KEEPER_GUARD_LEAN_DEGREES * guard_weight
	if player.keeper_save_active() and sprite.animation != &"keeper_catch" and not authored_keeper_dive:
		var save_progress := 1.0 - player.keeper_save_ratio()
		var save_weight := sin(PI * clampf(save_progress, 0.0, 1.0))
		# Preserve legacy rendering. XI fallback anticipates dedicated authored
		# dive frames: central catches barely lean, edge saves extend sideways.
		var extension := player.keeper_dive_extension if match_node.match_team_size == 11 else 0.0
		var dive_strength := smoothstep(0.20, 0.95, extension) if match_node.match_team_size == 11 else 0.0
		lateral_sway = player.keeper_save_direction * lerpf(0.08, 0.48, dive_strength) * save_weight if match_node.match_team_size == 11 else player.keeper_save_direction * 0.23 * save_weight
		bob = maxf(bob, lerpf(0.035, 0.16, dive_strength) * save_weight if match_node.match_team_size == 11 else 0.075 * save_weight)
		stretch_x = lerpf(stretch_x, 1.12, save_weight)
		stretch_y = lerpf(stretch_y, 0.87, save_weight)
		var dive_angle := lerpf(12.0, 78.0, dive_strength) if match_node.match_team_size == 11 else 38.0
		tilt_degrees = lerpf(
			tilt_degrees,
			player.keeper_save_direction * dive_angle,
			save_weight,
		)

	if animation_name == "fall_recover" and player.xi_collision_down_seconds > 0.0:
		# Preserve the painted anatomy and the actual alpha ground contact.
		# No extra roll, stretch, bob or time authority over the authored row.
		bob = 0.0
		lateral_sway = 0.0
		stretch_x = 1.0
		stretch_y = 1.0
		tilt_degrees = 0.0
	elif player.xi_collision_down_seconds > 0.0 and match_node.match_team_size == 11:
		# Real knockdown, visually grounded by the existing contact shadow.
		# No new textures or collision geometry until the fall atlas is ready.
		var fall_progress := 1.0 - player.xi_collision_down_ratio()
		# Three readable beats: impact lean -> prone hold -> rise.
		# The side-roll returns progressively before the timer ends;
		# no last-frame snap and no procedural ghost/smear effect.
		var flat := smoothstep(0.01, 0.26, fall_progress) * (
			1.0 - smoothstep(0.60, 0.96, fall_progress)
		)
		bob = -0.14 * flat
		lateral_sway = player.contact_sway_sign * 0.08 * flat
		# Keep the painted body readable: a fall is a roll, not a
		# compression into a paper strip. Recovery still follows the
		# exact collision timer, with no gameplay change.
		stretch_x = lerpf(1.0, 1.04, flat)
		stretch_y = lerpf(1.0, 0.96, flat)
		tilt_degrees = -player.contact_sway_sign * 72.0 * flat

	if player.contact_stun_active() and player.xi_collision_down_seconds <= 0.0 and not authored_keeper_dive:
		var contact_weight := player.contact_stun_ratio()
		bob = minf(bob, -0.030 * contact_weight)
		lateral_sway += player.contact_sway_sign * 0.065 * contact_weight
		stretch_x *= 1.0 + 0.070 * contact_weight
		stretch_y *= 1.0 - 0.065 * contact_weight
		tilt_degrees += player.contact_sway_sign * 16.0 * contact_weight

	# The authored XI frames already contain running weight transfer.
	# Synthetic vertical bob raises the boots above the ground shadow in
	# broadcast, most visibly for small distant players. Keep it for 5v5
	# and for XI actions such as slide, save and celebrations, but not
	# for ordinary XI locomotion.
	if (
		match_node.match_team_size == 11
		and (animation_name in ["run", "sprint"]
			or animation_name.begins_with("run_")
			or animation_name.begins_with("sprint_"))
	):
		bob = 0.0
		# At the far touchline, procedural lean/sway made tiny bodies look
		# detached even with an exact boot anchor and a matched shadow size.
		# Dampen the extra movement BEFORE the approved body/view scales.
		var stride_weight := xi_distant_stride_weight(
			perspective_body_scale(camera, proxy.global_position)
		)
		lateral_sway *= stride_weight
		tilt_degrees *= stride_weight
		stretch_x = lerpf(1.0, stretch_x, stride_weight)
		stretch_y = lerpf(1.0, stretch_y, stride_weight)

	# XI action R2 paintings are side-only: front/diagonal dribbles use a
	# two-beat visual foot plant on the SAME approved directional runner.
	# Real possession time drives it; nothing here changes motion, contacts,
	# 2D ball/boots or the existing 3D contact shadow. A feint reverses
	# shoulder weight (sell one side, leave the other), while a cut/long touch
	# visibly commits the shoulder in the actual intended direction.
	if (
		match_node.match_team_size == 11 and player.role != "keeper"
		and player.has_ball and player.dribble_active()
		and player.xi_collision_down_seconds <= 0.0
		and animation_name not in ["dribble_cut", "dribble_burst", "hero_feint", "hero_cut"]
	):
		var progress := 1.0 - clampf(
			player.dribble_burst_seconds / maxf(player.dribble_duration_seconds, 0.001),
			0.0, 1.0
		)
		var step := xi_dribble_fallback_footwork(player.dribble_mode, progress)
		var pivot_sign := 1.0 if player.dribble_direction.y >= 0.0 else -1.0
		if absf(player.dribble_direction.y) <= 0.12:
			pivot_sign = -1.0 if sprite.flip_h else 1.0
		lateral_sway += pivot_sign * step.x
		tilt_degrees += pivot_sign * step.y
		stretch_x *= step.z

	if sprite.animation == ChessFootballThrowInR2.ANIMATION:
		bob = 0.0
		lateral_sway = 0.0
		stretch_x = 1.0
		stretch_y = 1.0
		tilt_degrees = 0.0

	# One body-height reference for both teams, all views and all roles.
	var canonical_scale := _canonical_body_scale(sprite, player.role, player.team_id)
	var view_adjust := view_compensation(sprite.animation)
	# The previous parity fix only corrected BODY HEIGHT. At equal pitch
	# position V3 diagonals still read as much broader than the 8-frame
	# lateral carrier. Keep height and boot/shadow anchor unchanged while
	# correcting just the apparent torso width of these verified V3 views.
	var v3_width_trim := xi_v3_diagonal_width_trim(
		sprite.animation, match_node.match_team_size, player.role == "keeper",
		_run_v3_r2_loaded.has(int(player.team_id))
	)
	stretch_x *= canonical_scale * view_adjust.x * v3_width_trim
	stretch_y *= canonical_scale * view_adjust.y
	# The 3D canvas is centered in the atlas cell. Keep the same clearance
	# between boot soles and the pitch in broadcast AND tactical zoom, even
	# when the authored silhouette needs uniform scale correction.
	var cell_height := ChessFootballSpriteBank.cell_size().y
	var canonical_foot_pixels := ChessFootballSpriteBank.footline() - cell_height * 0.5
	var clearance := PLAYER_BASE_Y - canonical_foot_pixels * PLAYER_PIXEL_SIZE
	# The *authored* foot bottom can differ between running frames and poses.
	# Use the alpha baseline recorded while slicing the 3D image, otherwise
	# a raised pose floats while another sinks despite identical sprite scale.
	# This lookup is cached and makes NO per-frame GPU image readbacks.
	var frame_texture := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var frame_foot_pixels := (
		float(ChessFootballKeeperDiveR2.FOOTLINE) - cell_height * 0.5
		if authored_keeper_dive else ChessFootballSpriteBank.frame_bottom(frame_texture) - cell_height * 0.5
	)
	sprite.position.x = lateral_sway
	sprite.position.y = clearance + frame_foot_pixels * sprite.pixel_size * stretch_y + bob
	sprite.rotation.z = deg_to_rad(tilt_degrees)
	sprite.scale = Vector3(stretch_x, stretch_y, 1.0)

	# Standalone diagnostic callers may omit the already-resolved child.
	var shadow := contact_shadow if contact_shadow != null else proxy.get_node_or_null("ContactShadow") as MeshInstance3D
	if shadow != null:
		var shadow_scale := clampf(1.0 - maxf(bob, 0.0) * 2.2, 0.76, 1.0)
		shadow.scale = Vector3(
			shadow_scale * (1.0 + 0.12 * slide_scrape_weight),
			1.0,
			shadow_scale * (1.0 - 0.05 * slide_scrape_weight)
		)

# Touchline restarts need extra camera clearance at either edge.
# XI rival throw-ins now have a real collection and elevated release,
# so frame those just like human throws. Preserve CPU corner and 5v5 framing.
static func broadcast_restart_look_z(
	active: bool, team_id: int, kind: String, spot: Vector2,
	pitch: Rect2 = ChessFootballMath.PITCH_RECT
) -> float:
	var xi_rival_throw := team_id == 1 and kind == "SAQUE DE BANDA" and pitch == FootballMatchFormation.ELEVEN_PITCH_RECT
	if not active or (team_id != 0 and not xi_rival_throw) or kind not in ["CÓRNER", "SAQUE DE BANDA"]:
		return BROADCAST_BASE_LOOK_Z
	var distance_from_center := spot.y - pitch.get_center().y
	if distance_from_center <= -pitch.size.y * 0.35:
		return BROADCAST_BASE_LOOK_Z - FAR_RESTART_LOOK_SHIFT
	if distance_from_center >= pitch.size.y * 0.35:
		if kind == "CÓRNER":
			return BROADCAST_BASE_LOOK_Z + NEAR_CORNER_LOOK_SHIFT
		return BROADCAST_BASE_LOOK_Z + NEAR_RESTART_LOOK_SHIFT
	return BROADCAST_BASE_LOOK_Z


# Pure framing contract. Only the human near-corner camera retreats;
# ordinary play, the far corner, CPU corners and all throw-ins keep depth.
static func broadcast_corner_camera_depth(
	active: bool, team_id: int, kind: String, spot: Vector2,
	pitch: Rect2 = ChessFootballMath.PITCH_RECT
) -> float:
	if (
		active and team_id == 0 and kind == "CÓRNER"
		and spot.y >= pitch.get_center().y + pitch.size.y * 0.35
	):
		return BROADCAST_DEPTH + NEAR_CORNER_CAMERA_RETREAT
	return BROADCAST_DEPTH


# A human near corner is a wide scene with a taker and a goalmouth. The
# standard ball-follow places the stadium against the outside edge, leaving
# too much empty black space. Shift the camera toward midfield just for XI,
# mirroring the bias at either end. Near throw-ins, far corners, 5v5 and CPU
# restarts are deliberately unchanged.
static func xi_corner_stadium_camera_x(
	camera_focus_x: float, xi: bool, active: bool, team_id: int,
	kind: String, spot: Vector2, pitch: Rect2
) -> float:
	if (
		not xi or not active or team_id != 0 or kind != "CÓRNER"
		or pitch.size.x <= 0.0 or pitch.size.y <= 0.0
	):
		return camera_focus_x
	var center: Vector2 = pitch.get_center()
	if (
		spot.y < center.y + pitch.size.y * 0.35
		or absf(spot.x - center.x) < pitch.size.x * 0.36
	):
		return camera_focus_x
	return camera_focus_x - signf(spot.x - center.x) * XI_NEAR_CORNER_STADIUM_PAN


# Only active XI penalties shift the stadium toward midfield horizontally.
# This changes no keeper, shot, ball or match-authoritative position.
static func xi_penalty_camera_x(
	camera_x: float, xi: bool, active: bool, kind: String, team_id: int
) -> float:
	if not xi or not active or kind != "PENALTI":
		return camera_x
	return camera_x - (XI_PENALTY_STADIUM_PAN if team_id == 0 else -XI_PENALTY_STADIUM_PAN)


# Authoritative penalty spot and goal are converted to stage coordinates
# using the full current pitch. This composition sits behind the taker,
# looking diagonally toward the real goal; the sign mirrors for both teams.
# Do not confuse it with the legacy horizontal stadium pan, which remains
# the fallback during the transition in and out.
static func xi_penalty_camera_pose(
	spot: Vector2, team_id: int, pitch: Rect2
) -> Dictionary:
	var direction: float = 1.0 if team_id == 0 else -1.0
	var center: Vector2 = pitch.get_center()
	var goal: Vector2 = ChessFootballMath.goal_center(team_id, pitch)
	var spot_x: float = (spot.x - center.x) * WORLD_SCALE
	var goal_x: float = (goal.x - center.x) * WORLD_SCALE
	return {
		"position": Vector3(
			spot_x - direction * XI_PENALTY_CAMERA_BEHIND,
			XI_PENALTY_CAMERA_HEIGHT, XI_PENALTY_CAMERA_NEAR_Z
		),
		"look": Vector3(goal_x - direction * 0.85, 0.70, 0.0),
		"fov": XI_PENALTY_CAMERA_FOV,
	}


# The corner is the only broadcast state that pushes the camera backward.
# Detect the outgoing composition from the real interpolated camera depth,
# not the new target: set_piece_active is cleared before the first ball frame.
static func broadcast_corner_release_active(
	mode: String, restart_active: bool, current_depth: float, xi: bool = false
) -> bool:
	# XI's normal camera is already farther back. Do not mistake every live
	# midfield frame for an outgoing corner and force corner-only smoothing.
	var neutral_depth := BROADCAST_DEPTH * (XI_BROADCAST_DEPTH_SCALE if xi else 1.0)
	return (
		mode == "broadcast"
		and not restart_active
		and current_depth > neutral_depth + CAMERA_CORNER_RELEASE_DEPTH_EPSILON
	)


static func broadcast_live_corner_x_limit_ratio(easing_corner_release: bool) -> float:
	return CORNER_CROSS_X_LIMIT_RATIO if easing_corner_release else BROADCAST_X_LIMIT_RATIO


# The real corner cross can be intercepted near the near touchline while
# the lens is already easing upward to the normal midfield view. Until the
# ball moves infield, retain enough downward pitch to keep that first touch
# and its selected-player ring visible. This only runs during near-corner
# release; no change to normal play, far corners or CPU restarts.
static func broadcast_live_corner_pitch_floor(
	ball_spot: Vector2, pitch: Rect2 = ChessFootballMath.PITCH_RECT
) -> float:
	var near_fraction := (ball_spot.y - pitch.get_center().y) / pitch.size.y
	var side_influence := smoothstep(0.30, 0.42, near_fraction)
	return BROADCAST_BASE_LOOK_Z + NEAR_CORNER_LOOK_SHIFT * side_influence


# Live XI camera pans toward the actual ball lane when it approaches either
# touchline. The tighter lens stays readable without cropping a controlled
# winger or using the 5v5 pitch proportions.
static func xi_broadcast_lane_look_z(ball_spot: Vector2, pitch: Rect2) -> float:
	var distance_z: float = (
		ball_spot.y - pitch.get_center().y
	) * WORLD_SCALE
	return BROADCAST_BASE_LOOK_Z + clampf(
		distance_z * XI_BROADCAST_VERTICAL_FOLLOW,
		XI_BROADCAST_VERTICAL_FOLLOW_MIN,
		XI_BROADCAST_VERTICAL_FOLLOW_MAX,
	)


# Match play has no authored restart shift, so both positive (near) and
# negative (far) lanes must control the lens. Preserve stronger special-shot
# framing ONLY when a human restart actually requested it.
static func xi_broadcast_target_look_z(lane_z: float, restart_z: float) -> float:
	if is_equal_approx(restart_z, BROADCAST_BASE_LOOK_Z):
		return lane_z
	if restart_z > BROADCAST_BASE_LOOK_Z:
		return maxf(restart_z, lane_z)
	return minf(restart_z, lane_z)


# Project one grass point onto the camera's vertical axis without moving
# the actual Camera3D. The camera aims in the stage's YZ plane in ordinary
# broadcast; fov is vertical because Godot keeps height by default.
static func xi_broadcast_line_screen_y(
	camera_position: Vector3, look_z: float, grass_z: float,
	vertical_fov: float, viewport_height: float
) -> float:
	if viewport_height <= 0.0 or vertical_fov <= 0.0:
		return INF
	var forward := Vector2(-camera_position.y, look_z - camera_position.z).normalized()
	var up := Vector2(-forward.y, forward.x)
	var to_grass := Vector2(0.02 - camera_position.y, grass_z - camera_position.z)
	var forward_distance: float = to_grass.dot(forward)
	if forward_distance <= 0.01:
		return INF
	var vertical_ratio: float = to_grass.dot(up) / forward_distance
	return viewport_height * 0.5 * (
		1.0 - vertical_ratio / tan(deg_to_rad(vertical_fov) * 0.5)
	)


# Find the MINIMUM broadcast pitch that keeps the actual lower white line
# visible with room for a controlled player's ground ring. This is used
# only near that touchline: midfield/far-side camera zoom stays untouched.
# Solve the same perspective equation directly in the YZ plane,
# without repeated projections or moving the actual camera.
static func xi_broadcast_near_line_safe_look_z(
	camera_position: Vector3, vertical_fov: float, viewport_height: float,
	near_line_z: float, original_look_z: float, margin_px: float
) -> float:
	if viewport_height <= margin_px or camera_position.y <= 0.0:
		return original_look_z
	var bottom_limit: float = viewport_height - margin_px
	if xi_broadcast_line_screen_y(
		camera_position, original_look_z, near_line_z, vertical_fov, viewport_height
	) <= bottom_limit:
		return original_look_z
	var upper: float = minf(camera_position.z - 0.5, near_line_z + 8.0)
	if upper <= original_look_z:
		return original_look_z
	# Screen offset = tan(grass_angle - look_angle) / tan(fov/2).
	# Solve for the minimum look angle that satisfies the bottom margin.
	var grass_angle := atan2(near_line_z - camera_position.z, camera_position.y - 0.02)
	var allowed_angle := atan((1.0 - 2.0 * margin_px / viewport_height) * tan(deg_to_rad(vertical_fov) * 0.5))
	var required_angle := grass_angle - allowed_angle
	var upper_angle := atan2(upper - camera_position.z, camera_position.y)
	var original_angle := atan2(original_look_z - camera_position.z, camera_position.y)
	if required_angle >= upper_angle:
		return upper
	if required_angle <= original_angle:
		return original_look_z
	return clampf(camera_position.z + camera_position.y * tan(required_angle) + 0.0001, original_look_z, upper)


# The previous final live correction jumped from zero to the entire
# safety offset at weight 0.98. Blend into the hard guarantee instead.
static func xi_near_line_live_correction(look_z: float, safe_look_z: float, guard_weight: float) -> float:
	return lerpf(look_z, maxf(look_z, safe_look_z), smoothstep(0.65, 0.98, guard_weight))


static func xi_broadcast_fov_for_aspect(view_size: Vector2, wide_restart: bool = false) -> float:
	if wide_restart or view_size.y <= 0.0:
		return XI_BROADCAST_FOV
	var aspect: float = view_size.x / view_size.y
	var mix: float = clampf(
		(aspect - 16.0 / 9.0) / (XI_BROADCAST_WIDE_ASPECT - 16.0 / 9.0),
		0.0, 1.0
	)
	return lerpf(XI_BROADCAST_FOV, XI_BROADCAST_WIDE_FOV, mix)


# Pure framing contract: central open play may zoom, but near-touchline
# positions and ALL restarts retain the safe viewport-aspect baseline.
static func xi_broadcast_live_fov(
	view_size: Vector2, ball_spot: Vector2, pitch: Rect2,
	wide_restart: bool = false
) -> float:
	var safe_fov: float = xi_broadcast_fov_for_aspect(view_size, wide_restart)
	if wide_restart or pitch.size.y <= 0.0:
		return safe_fov
	var half_depth: float = pitch.size.y * 0.5
	var lane_ratio: float = absf(ball_spot.y - pitch.get_center().y) / half_depth
	var focus_factor: float = 1.0 - smoothstep(
		XI_BROADCAST_FOCUS_LANE_START,
		XI_BROADCAST_FOCUS_LANE_END,
		lane_ratio
	)
	return safe_fov - XI_BROADCAST_CENTER_ZOOM_DEGREES * focus_factor


func _camera_smoothing_factor(speed: float, delta: float) -> float:
	if delta <= 0.0:
		return 0.0
	return 1.0 - exp(-speed * delta)

func _sync_camera(delta: float, mode: String) -> void:
	if camera == null:
		return

	# Ease into the cinematic composition while preparing, then ease back
	# to live follow as soon as the shot is released (also on saves/rebounds).
	# Keeping the last pose while the blend fades avoids a one-frame snap.
	var cinematic_penalty: bool = (
		mode == "broadcast" and match_node.match_team_size == 11
		and bool(match_node.set_piece_active)
		and String(match_node.set_piece_kind) == "PENALTI"
	)
	if cinematic_penalty:
		var penalty_pose: Dictionary = xi_penalty_camera_pose(
			match_node.set_piece_spot, int(match_node.set_piece_team_id),
			match_node.match_pitch
		)
		penalty_camera_position = penalty_pose["position"]
		penalty_camera_target = penalty_pose["look"]
	penalty_camera_mix = lerpf(
		penalty_camera_mix, 1.0 if cinematic_penalty else 0.0,
		_camera_smoothing_factor(XI_PENALTY_CAMERA_BLEND_SPEED, delta),
	)
	if mode == "tactical":
		penalty_camera_mix = 0.0

	var focus := world_to_stage(match_node.ball.global_position)
	# XI's tactical camera is slightly farther back than live broadcast.
	# A single-frame switch check is insufficient: for several rendered
	# frames the interpolated camera remains beyond the corner threshold.
	# Retain this transition state until ordinary broadcast depth returns.
	if match_node.match_team_size == 11:
		if mode == "tactical":
			xi_returning_from_tactical = false
		elif mode == "broadcast" and last_camera_mode == "tactical":
			xi_returning_from_tactical = true
	var easing_corner_release := (
		mode == last_camera_mode
		and not xi_returning_from_tactical
		and broadcast_corner_release_active(
			mode, bool(match_node.set_piece_active), camera.position.z,
			match_node.match_team_size == 11,
		)
	)
	var wanted_position: Vector3
	var wanted_look: Vector3
	var wanted_fov: float
	# The existing guard solves the FINAL camera target. Keep its activity
	# for one last projected-pixel check AFTER the real camera interpolates;
	# otherwise a fast arrival can crop the line for several live frames.
	var near_line_guard_weight: float = 0.0

	if mode != last_camera_mode:
		if mode == "broadcast":
			# A genuine switch from the XI aerial view must immediately
			# re-acquire the live ball, not keep an old broadcast focus.
			smoothed_focus_x = focus.x
			smoothed_lead_x = clampf(match_node.ball.velocity.x * WORLD_SCALE * 0.26, -2.2, 2.2)
		# Remember tactical mode too in XI. Otherwise the returning aerial
		# depth masquerades as a near-corner release and uses the slower
		# corner camera recovery. Legacy 5v5 state handling is unchanged.
		if match_node.match_team_size == 11 or mode == "broadcast":
			last_camera_mode = mode

	if mode == "tactical":
		smoothed_restart_look_z = BROADCAST_BASE_LOOK_Z
		var tactical_height: float = (
			maxf(TACTICAL_HEIGHT, field_depth * 1.36)
			if match_node.match_team_size == 11 else TACTICAL_HEIGHT
		)
		# The original near-vertical XI aerial lens views upright raster
		# players edge-on. A shallow stadiumward tilt keeps all 22 visible
		# without changing the normal 5v5 tactical camera.
		var tactical_depth: float = (
			field_depth * 0.90 if match_node.match_team_size == 11 else 0.35
		)
		wanted_position = Vector3(0.0, tactical_height, tactical_depth)
		wanted_look = Vector3.ZERO
		wanted_fov = 43.0
	else:
		var focus_delta := focus.x - smoothed_focus_x
		if absf(focus_delta) > CAMERA_FOCUS_DEAD_ZONE:
			var focus_target := focus.x - signf(focus_delta) * CAMERA_FOCUS_DEAD_ZONE
			smoothed_focus_x = lerpf(
				smoothed_focus_x,
				focus_target,
				_camera_smoothing_factor(CAMERA_FOCUS_SMOOTH_SPEED, delta),
			)

		var raw_lead := clampf(match_node.ball.velocity.x * WORLD_SCALE * 0.26, -2.2, 2.2)
		smoothed_lead_x = lerpf(
			smoothed_lead_x,
			raw_lead,
			_camera_smoothing_factor(CAMERA_LEAD_SMOOTH_SPEED, delta),
		)

		var set_piece_pan := 0.0
		if (
			match_node.set_piece_active
			and match_node.set_piece_kind != "PENALTI"
			and match_node.set_piece_seconds_remaining > 0.0
		):
			var restart_progress := 1.0 - clampf(
				float(match_node.set_piece_seconds_remaining) / SET_PIECE_CAMERA_PAN_SECONDS,
				0.0,
				1.0,
			)
			var attacking_sign := 1.0 if int(match_node.set_piece_team_id) == 0 else -1.0
			set_piece_pan = (
				attacking_sign
				* smoothstep(0.0, 1.0, restart_progress)
				* SET_PIECE_CAMERA_PAN_DISTANCE
			)

		wanted_position = Vector3(
			smoothed_focus_x + smoothed_lead_x + set_piece_pan,
			BROADCAST_HEIGHT,
			broadcast_corner_camera_depth(
				bool(match_node.set_piece_active),
				int(match_node.set_piece_team_id),
				String(match_node.set_piece_kind),
				match_node.set_piece_spot,
				match_node.match_pitch,
			),
		)
		var camera_x_limit: float = field_width * (
			XI_BROADCAST_X_LIMIT_RATIO if match_node.match_team_size == 11
			else broadcast_live_corner_x_limit_ratio(easing_corner_release)
		)
		wanted_position.x = xi_corner_stadium_camera_x(
			wanted_position.x, match_node.match_team_size == 11,
			bool(match_node.set_piece_active), int(match_node.set_piece_team_id),
			String(match_node.set_piece_kind), match_node.set_piece_spot,
			match_node.match_pitch
		)
		wanted_position.x = clampf(wanted_position.x, -camera_x_limit, camera_x_limit)
		wanted_position.x = xi_penalty_camera_x(
			wanted_position.x, match_node.match_team_size == 11,
			bool(match_node.set_piece_active), String(match_node.set_piece_kind),
			int(match_node.set_piece_team_id)
		)
		if match_node.match_team_size == 11:
			wanted_position.y *= XI_BROADCAST_HEIGHT_SCALE
			wanted_position.z *= XI_BROADCAST_DEPTH_SCALE
		wanted_fov = (
			xi_broadcast_live_fov(
				get_viewport().get_visible_rect().size,
				match_node.ball.global_position, match_node.match_pitch,
				bool(match_node.set_piece_active) or easing_corner_release,
			) if match_node.match_team_size == 11 else 37.5
		)
		# Apply the optional live angle BEFORE the existing near-line guard.
		# Restarts, penalty cinematics and corner release keep their proven poses.
		if (
			match_node.match_team_size == 11
			and bool(match_node.get("retro_hd_camera"))
			and not match_node.set_piece_active
			and not easing_corner_release and penalty_camera_mix < 0.01
		):
			wanted_position.y *= XI_RETRO_HD_HEIGHT_MULTIPLIER
			wanted_fov += XI_RETRO_HD_EXTRA_FOV
			# During the real goal celebration, ease toward the scored-on end.
			# This is a live presentation shot, not a replay: no clock extension,
			# state rewind, input change, or new simulation event. Release the
			# composition before the next kickoff and keep the near-line guard.
			if match_node.goal_restart_active and absf(focus.x) > field_width * 0.40:
				var remaining: float = float(match_node.goal_restart_seconds_remaining)
				var duration: float = float(match_node.GOAL_CELEBRATION_SECONDS)
				var goal_mix: float = smoothstep(0.0, 0.35, remaining) * smoothstep(0.0, 0.30, duration - remaining)
				var goal_x: float = clampf(focus.x, -camera_x_limit, camera_x_limit)
				wanted_position.x = lerpf(wanted_position.x, goal_x, goal_mix)
				wanted_position.y *= lerpf(1.0, 0.94, goal_mix)
				wanted_fov += 1.5 * goal_mix
		var restart_look_z := broadcast_restart_look_z(
			bool(match_node.set_piece_active),
			int(match_node.set_piece_team_id),
			String(match_node.set_piece_kind),
			match_node.set_piece_spot,
			match_node.match_pitch,
		)
		if match_node.match_team_size == 11:
			# Track the vertical ball lane as well as the horizontal one. Keep
			# stronger authored set-piece framing at the extreme edges.
			var lane_z: float = xi_broadcast_lane_look_z(
				match_node.ball.global_position, match_node.match_pitch
			)
			restart_look_z = xi_broadcast_target_look_z(lane_z, restart_look_z)
			# A ball near the goal can leave a selected human winger at the
			# camera-side touchline while the white line drops below the view.
			# Honor that actual line only when play (or the human) is nearby.
			# The ordinary camera and genuine corner/throw framing are intact.
			if not match_node.set_piece_active and not easing_corner_release and penalty_camera_mix < 0.01:
				var near_interest_y: float = match_node.ball.global_position.y
				var human: Footballer = match_node.controlled
				# If the ball is on the OPPOSITE far touchline, keep the
				# ball in frame instead of panning down to a remote selected
				# teammate. A near-side selected winger can share the shot
				# with the goalmouth only while the ball is not far upfield.
				var ball_fraction: float = (
					(match_node.ball.global_position.y - match_node.match_pitch.position.y)
					/ match_node.match_pitch.size.y
				)
				if (
					human != null and human.team_id == 0 and not human.sent_off
					and ball_fraction >= 0.30
				):
					near_interest_y = maxf(near_interest_y, human.global_position.y)
				var near_fraction: float = (
					(near_interest_y - match_node.match_pitch.position.y)
					/ match_node.match_pitch.size.y
				)
				near_line_guard_weight = smoothstep(
					XI_BROADCAST_NEAR_GUARD_START, XI_BROADCAST_NEAR_GUARD_FULL,
					near_fraction
				)
				if near_line_guard_weight > 0.0:
					var line_z: float = (
						match_node.match_pitch.end.y - match_node.match_pitch.get_center().y
					) * WORLD_SCALE
					var minimum_look_z: float = xi_broadcast_near_line_safe_look_z(
						wanted_position, wanted_fov, get_viewport().get_visible_rect().size.y,
						line_z, restart_look_z, XI_BROADCAST_NEAR_LINE_MARGIN_PX
					)
					restart_look_z = lerpf(
						restart_look_z, maxf(restart_look_z, minimum_look_z),
						near_line_guard_weight
					)
		if easing_corner_release:
			restart_look_z = maxf(
				restart_look_z,
				broadcast_live_corner_pitch_floor(
					match_node.ball.global_position, match_node.match_pitch
				),
			)
		var pitch_speed := (
			CAMERA_CORNER_RELEASE_SPEED if easing_corner_release
			else CAMERA_FOCUS_SMOOTH_SPEED
		)
		smoothed_restart_look_z = lerpf(
			smoothed_restart_look_z,
			restart_look_z,
			_camera_smoothing_factor(pitch_speed, delta),
		)
		wanted_look = Vector3(wanted_position.x, 0.0, smoothed_restart_look_z)
		wanted_position = wanted_position.lerp(
			penalty_camera_position, penalty_camera_mix
		)
		wanted_fov = lerpf(
			wanted_fov, XI_PENALTY_CAMERA_FOV, penalty_camera_mix
		)

	var t := _camera_smoothing_factor(CAMERA_LERP_SPEED, delta)
	var previous_depth := camera.position.z
	camera.position = camera.position.lerp(wanted_position, t)
	if (
		xi_returning_from_tactical and mode == "broadcast"
		and camera.position.z <= (
			BROADCAST_DEPTH * XI_BROADCAST_DEPTH_SCALE
			+ CAMERA_CORNER_RELEASE_DEPTH_EPSILON
		)
	):
		xi_returning_from_tactical = false
	if easing_corner_release:
		# Preserve the existing fast follow in X/Y. A slower, matched
		# depth/pitch recovery avoids whipping the shot at ball release.
		camera.position.z = lerpf(
			previous_depth, wanted_position.z,
			_camera_smoothing_factor(CAMERA_CORNER_RELEASE_SPEED, delta),
		)
	camera.fov = lerpf(camera.fov, wanted_fov, t)
	if (
		mode == "broadcast" and match_node.match_team_size == 11
		and near_line_guard_weight > 0.65
	):
		# The target can be perfect while the ACTUAL camera still lags.
		# Ease into the full white-line margin using the interpolated pose.
		# Full safety remains in force at weight >= 0.98; earlier correction
		# avoids the discontinuous pitch jump at that threshold.
		# No snap on camera changes, restarts, far/midfield or the 5v5.
		var near_white_z: float = (
			match_node.match_pitch.end.y - match_node.match_pitch.get_center().y
		) * WORLD_SCALE
		var safe_live_look_z: float = xi_broadcast_near_line_safe_look_z(
			camera.position, camera.fov, get_viewport().get_visible_rect().size.y,
			near_white_z, smoothed_restart_look_z, XI_BROADCAST_NEAR_LINE_MARGIN_PX
		)
		smoothed_restart_look_z = xi_near_line_live_correction(smoothed_restart_look_z, safe_live_look_z, near_line_guard_weight)
	var look_target := wanted_look
	if mode == "broadcast":
		# Follow the smoothed body in normal play; blend yaw and pitch smoothly
		# for the dedicated penalty angle and its return after ball release.
		look_target = Vector3(
			camera.position.x, 0.0, smoothed_restart_look_z
		).lerp(penalty_camera_target, penalty_camera_mix)
	camera.look_at(look_target, Vector3.UP)

func screen_position_for_world(world: Vector2, height: float = PLAYER_BASE_Y) -> Vector2:
	if camera == null:
		return Vector2(-10000.0, -10000.0)
	var stage_position := world_to_stage(world, height)
	if camera.is_position_behind(stage_position):
		return Vector2(-10000.0, -10000.0)
	return camera.unproject_position(stage_position)

func world_position_for_screen(screen_position: Vector2) -> Vector2:
	if camera == null:
		return Vector2(-10000.0, -10000.0)
	var ray_origin := camera.project_ray_origin(screen_position)
	var ray_direction := camera.project_ray_normal(screen_position)
	if absf(ray_direction.y) < 0.0001:
		return Vector2(-10000.0, -10000.0)
	var distance := -ray_origin.y / ray_direction.y
	if distance <= 0.0:
		return Vector2(-10000.0, -10000.0)
	var stage_position := ray_origin + ray_direction * distance
	var center := ChessFootballMath.PITCH_RECT.get_center()
	return ChessFootballMath.clamp_to_pitch(
		Vector2(
			stage_position.x / WORLD_SCALE + center.x,
			stage_position.z / WORLD_SCALE + center.y,
		)
	)

func screen_position_for_player(player: Footballer) -> Vector2:
	if player == null or player.sent_off:
		return Vector2(-10000.0, -10000.0)
	return screen_position_for_world(player.global_position, PLAYER_BASE_Y)

func attack_goal_screen_position(team_id: int) -> Vector2:
	return screen_position_for_world(ChessFootballMath.goal_center(team_id), 0.62)

func debug_camera_smoothed_focus_x() -> float:
	return smoothed_focus_x

func debug_camera_x() -> float:
	return camera.position.x if camera != null else 0.0

func debug_camera_is_3d() -> bool:
	return camera != null and camera is Camera3D

func debug_animated_players() -> int:
	return player_sprites.size()

func debug_visible_players() -> int:
	var visible_count := 0
	for proxy in player_nodes.values():
		if proxy != null and proxy.visible:
			visible_count += 1
	return visible_count

func debug_penalty_aim_visible() -> bool:
	return penalty_aim_marker != null and penalty_aim_marker.visible

func debug_ball_render_height() -> float:
	return ball_node.position.y if ball_node != null else -1.0
