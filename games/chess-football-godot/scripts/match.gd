extends Node2D

const Presenter3D = preload("res://scripts/football_3d_presenter.gd")
const FootballAudio = preload("res://scripts/football_audio.gd")
const QuickDifficulty = preload("res://scripts/football_quick_difficulty.gd")
const Formation = preload("res://scripts/football_match_formation.gd")
const SlideContact = preload("res://scripts/football_slide_contact.gd")
# Initial gameplay geometry, independent of atlas pixels; tune against real XI captures.
const XI_SLIDE_FOOT_LEAD := 24.0
const XI_SLIDE_BALL_RADIUS := 12.0
const XI_SLIDE_BODY_RADIUS := 24.0
# Keep 5v5 as a legacy HEADLESS test fixture for old match contracts.
# The public authenticated staging frontend now always launches 11v11 through
# the pinned CDN release fragment. Do not expose 5v5 as a user-facing option.
# A trusted staging referrer (or loopback Playwright probe) is required for XI;
# no production launch or manager integration is enabled here.
const TEAM_SIZE := 5
var match_team_size: int = TEAM_SIZE
var match_pitch: Rect2 = ChessFootballMath.PITCH_RECT
const TEAM_COLORS := [Color(0.12, 0.42, 0.92), Color(0.86, 0.18, 0.2)]

const CAMERA_MODE_BROADCAST := "broadcast"
const CAMERA_MODE_TACTICAL := "tactical"

const TACKLE_ATTEMPT_RANGE := 94.0
# Standing XI tackles need nearby bodies as well as a legal boot/ball cone.
# Separate input/approach range from actual contact; never steal at a distance.
const XI_STANDING_TACKLE_BODY_RANGE := 64.0
const TACKLE_HITBOX_FORWARD := 48.0
const TACKLE_HITBOX_FORWARD_BONUS := 16.0
const TACKLE_HITBOX_BACK := 12.0
const TACKLE_HITBOX_HALF_WIDTH := 27.0
const TACKLE_CONTACT_FORWARD_BONUS := 8.0
const TACKLE_FOUL_BACK := 28.0
const TACKLE_FOUL_HALF_WIDTH := 34.0
const TACKLE_RECKLESS_SPEED_RATIO := 1.15
const TACKLE_CLEAN_FORWARD := 40.0
const TACKLE_CLEAN_HALF_WIDTH := 22.0
const TACKLE_STEAL_DELAY := 0.20
const TACKLE_STEAL_POKE_POWER := 220.0
const TACKLE_LOOSE_POKE_POWER := 310.0
# A glancing poke leaves a loose ball; neither an instant free steal nor a
# general post-tackle invulnerability. Every other player can contest it.
const TACKLE_GLANCING_RECLAIM_DELAY := 0.12
# A slightly early E/F press while closing is remembered briefly. The
# actual tackle still requires the ORIGINAL range and a live legal hitbox.
# No magnetic pursuit, extended reach, extra speed or hidden auto-steal.
const XI_HUMAN_TACKLE_BUFFER_SECONDS := 0.16
const XI_HUMAN_TACKLE_BUFFER_EXTRA_RANGE := 42.0
const XI_HUMAN_TACKLE_BUFFER_APPROACH_DOT := 0.50
# XI-only physical E contact: body centre distance, not the ball's anchor.
# Below normal running separation and outside any tackle-hitbox shortcuts.
const XI_DRIBBLE_BODY_CONTACT_RADIUS := 48.0
# Edge-of-body contact is a stumble, not a full knockdown. No tackle immunity.
const XI_DRIBBLE_BODY_FALL_RADIUS := 36.0
const XI_DRIBBLE_BRUSH_CARRIER_SPEED_FACTOR := 0.82
const XI_DRIBBLE_BODY_CARRIER_FALL_CLOSING_SPEED := 320.0
const XI_DRIBBLE_BODY_MIN_CLOSING_SPEED := 115.0
const XI_DRIBBLE_BODY_FALL_CLOSING_SPEED := 255.0
const XI_DRIBBLE_BODY_DOUBLE_FALL_CLOSING_SPEED := 385.0
const XI_DRIBBLE_BODY_POKE_POWER := 270.0
const SLIDE_TACKLE_FORWARD_BONUS := 26.0
const SLIDE_TACKLE_HALF_WIDTH_BONUS := 4.0
const PENALTY_SHOT_POWER := 930.0
const PENALTY_SHOT_LIFT := 150.0
const PENALTY_KEEPER_MOVE_SPEED := 310.0
const PENALTY_TARGET_MARGIN := 22.0
# CPU XI penalties commit before the keeper's final movement. Each side has
# a 40% chance, the middle 20%; slight continuous variation avoids three
# mechanical identical targets without reading the goalkeeper position.
const RED_CARD_BEHIND_THRESHOLD := -10.0

const KEEPER_LINE_OFFSET := 96.0
const KEEPER_PRESS_MAX_OFFSET := 150.0
const KEEPER_PRESS_TRIGGER_DISTANCE := 300.0
const KEEPER_TRACK_Y_RATIO := 0.82
const KEEPER_TRACK_MAX_Y := 155.0
const KEEPER_TRACK_INTENSITY := 0.86
const KEEPER_SHOT_READ_DISTANCE := 900.0
const KEEPER_SHOT_READ_MIN_SPEED := 350.0
const KEEPER_GOAL_COVER_MARGIN := 18.0
const KEEPER_SAVE_RANGE := 58.0
const KEEPER_SAVE_MIN_SPEED := 280.0
const KEEPER_SAVE_Y_MARGIN := 36.0
const KEEPER_SAVE_MAX_HEIGHT := 44.0
# Sound-only thresholds. No effect on keeper reach, shot trajectory or goals.
const KEEPER_SPECTACULAR_MIN_GOALWARD_SPEED := 790.0
const KEEPER_SPECTACULAR_MIN_DIVE_OFFSET := 32.0
const KEEPER_HOLD_SECONDS := 0.72
const KEEPER_DISTRIBUTION_WAIT_SECONDS := 2.20
# Presentation-only anticipation horizon; never a new gameplay delay.
const XI_KEEPER_PREPARATION_SECONDS := 0.14
const KEEPER_DISTRIBUTION_PRESSURE_RADIUS := 185.0
const KEEPER_SHORT_PASS_MAX_DISTANCE := 430.0
const KEEPER_SHORT_PASS_MIN_SEPARATION := 128.0
const KEEPER_SHORT_PASS_LANE_CLEARANCE := 72.0
const KEEPER_SHORT_PASS_POWER := 520.0
const KEEPER_CLEAR_POWER := 840.0
const KEEPER_CLEAR_LIFT := 210.0
# XI sweeper-keeper only pursues a claimable loose ball in a bounded
# corridor near its own area; shots and closer field players take priority.
const KEEPER_SWEEP_EXTRA_DEPTH := 130.0
const KEEPER_SWEEP_SIDE_MARGIN := 100.0
const KEEPER_SWEEP_MAX_BALL_SPEED := 360.0
const KEEPER_SWEEP_LEAD_SECONDS := 0.18
const KEEPER_SWEEP_RIVAL_MARGIN := 40.0
const KEEPER_SWEEP_TEAMMATE_MARGIN := 70.0

const AI_DECISION_INTERVAL := 0.28
const AI_SHOOT_DISTANCE := 650.0
# CPU XI avoids speculative byline shots when the real mouth is too narrow.
# Angle depends on actual player/post positions; no aim or physics buffs.
const AI_XI_SHOT_MIN_MOUTH_ANGLE_DEGREES := 18.0
# Approximate a defender standing in a *current* shot corridor. This is
# deliberately imperfect perception, NOT a prediction of future movement.
const AI_XI_SHOT_LANE_BLOCK_RADIUS := 62.0
const AI_PRESSURE_RADIUS := 180.0
const AI_FORWARD_PASS_GAIN := 145.0
# XI possession: real ground balls lose speed to friction. Avoid 700-unit
# 'passes' that physically stop in midfield, and use existing charge power
# limits (the same 560..1180 range available to a human).
const AI_XI_PASS_MIN_DISTANCE := 110.0
# A real XI player occasionally prefers a nearly equal *safe* second lane.
# Bad, backwards, unreachable and marked alternatives remain excluded.
const AI_XI_PASS_SECOND_SCORE_MARGIN := 95.0
const AI_XI_PASS_SECOND_PROGRESS_MARGIN := 110.0
const AI_XI_PASS_SECOND_MIN_FORWARD := 35.0
const AI_XI_PASS_MAX_DISTANCE := 445.0
const AI_XI_PASS_LANE_CLEARANCE := 74.0
const AI_XI_PASS_RECEIVER_CLEARANCE := 105.0
# Only a short forecast of real defender momentum; no speculative AI sprint.
const AI_XI_PASS_PREDICTION_MAX_SECONDS := 0.40
# Pass into a runner's actual momentum, capped well below one sprint stride.
# Aim is decided at kick time; ball and players obey normal physics afterward.
const AI_XI_PASS_RUN_MIN_SPEED := 90.0
const AI_XI_PASS_RUN_LEAD_MAX_SECONDS := 0.38
const AI_XI_PASS_RUN_LEAD_MAX_DISTANCE := 90.0
const AI_XI_PASS_FORWARD_GAIN := 85.0
const AI_XI_PASS_PRESSURE_RADIUS := 230.0
const AI_XI_PASS_RECEIVER_SECONDS := 2.0
# The carrier may give an unmarked lead runner a moment to reach the
# intended lane, but never waits indefinitely or ignores urgent pressure.
const AI_XI_SUPPORT_RUN_WAIT_MAX_SECONDS := 0.88
const AI_XI_SUPPORT_RUN_WAIT_DISTANCE := 115.0
const AI_XI_SUPPORT_RUN_ALIGN_MIN := 0.35
# Thinking stays quick for positioning and defence; the BALL-CARRIER
# needs a real first-touch/build-up window before most XI passes.
# A close press permits a quicker escape, while unmarked recycling takes
# time to control and look up. Physical ball pace is unchanged.
const AI_XI_PASS_EMERGENCY_RADIUS := 95.0
const AI_XI_PASS_CLOSE_PRESS_RADIUS := 170.0
# Imperfect perception is not enough if every pressured kick leaves the
# boot with mathematically perfect aim. Calm passes have only tiny variance.
const AI_XI_PASS_CALM_ERROR_MULTIPLIER := 0.22
const AI_XI_PASS_DANGER_DELAY := 0.10
const AI_XI_PASS_CLOSE_DELAY := 0.26
const AI_XI_PASS_GOOD_FORWARD_DELAY := 0.60
const AI_XI_PASS_BUILDUP_DELAY := 0.85
# CPU opponents receive, control and choose before passing. Difficulty
# may improve choices, not eliminate physical first-touch time.
const CPU_XI_PASS_DANGER_DELAY := 0.42
const CPU_XI_PASS_CLOSE_DELAY := 0.65
const CPU_XI_PASS_GOOD_FORWARD_DELAY := 1.10
const CPU_XI_PASS_BUILDUP_DELAY := 1.35
const AI_DRIBBLE_LOOKAHEAD := 290.0
# When every real ground pass is blocked, the XI CPU carrier may steer
# around one forward defender via a short, physically reachable diagonal.
# Keep its chosen side through small marker movements, without speed buffs.
const AI_XI_NO_PASS_ESCAPE_FORWARD := 195.0
const AI_XI_NO_PASS_ESCAPE_LATERAL := 170.0
const AI_XI_NO_PASS_FORWARD_CLEARANCE := 145.0
const AI_XI_NO_PASS_MIN_LANE_CLEARANCE := 78.0
const AI_XI_NO_PASS_ESCAPE_IMPROVEMENT := 48.0
const AI_XI_NO_PASS_HOLD_CLEARANCE := 68.0
const AI_XI_NO_PASS_SWITCH_GAIN := 55.0
const AI_SUPPORT_FORWARD := 225.0
const AI_TEAMMATE_SEPARATION_RADIUS := 130.0
const AI_TEAMMATE_SEPARATION_MAX_CORRECTION := 110.0
# Primary XI CPU triangle support may sidestep a marked reception point.
# It changes positioning only, never acceleration, stamina or ball flight.
const AI_XI_SUPPORT_MARKED_RADIUS := 150.0
const AI_XI_SUPPORT_SAFE_RADIUS := 130.0
const AI_XI_SUPPORT_CLEARANCE_GAIN := 60.0
const AI_XI_SUPPORT_DIAGONAL_FORWARD := 55.0
const AI_XI_SUPPORT_DIAGONAL_WIDTH := 135.0
# A chosen XI support lane persists through small defensive shifts. Release
# once the original triangle is clearly open; abandon a truly unsafe lane.
const AI_XI_SUPPORT_UNMARKED_RELEASE_RADIUS := 175.0
const AI_XI_SUPPORT_HOLD_SAFE_RADIUS := 115.0
const AI_XI_SUPPORT_SWITCH_ADVANTAGE := 45.0
# Nearby XI support ranks persist through small distance changes. A runner
# clearly closer by more than this bound may replace the incumbent.
const AI_XI_SUPPORT_ROLE_HOLD_DISTANCE := 55.0
# The human XI receives two nearby moving outlets without dragging the
# distant 4-3-3 toward the carrier. No extra pace or automatic first touch.
const AI_XI_HUMAN_SUPPORT_REACH := 700.0
const AI_XI_HUMAN_SUPPORT_ROLE_HOLD := 55.0
const AI_XI_HUMAN_SUPPORT_FORWARD := 195.0
const AI_XI_HUMAN_SUPPORT_RECYCLE := 150.0
const AI_XI_HUMAN_SUPPORT_WIDTH := 185.0
const AI_XI_HUMAN_LANE_MARKED := 145.0
const AI_XI_HUMAN_LANE_SAFE := 110.0
const AI_XI_HUMAN_LANE_GAIN := 38.0
const AI_XI_HUMAN_LANE_HOLD := 98.0
const AI_XI_HUMAN_LANE_SWITCH := 36.0
const AI_XI_HUMAN_LANE_READ_SECONDS := 0.30
const AI_XI_HUMAN_LANE_READ_MAX_DISTANCE := 80.0
const AI_XI_HUMAN_LANE_READ_MIN_SPEED := 80.0
const AI_XI_HUMAN_RECYCLE_LATERAL_STEP := 140.0
const AI_XI_HUMAN_RECYCLE_MIN_WIDTH := 40.0
const AI_XI_HUMAN_RECYCLE_MIN_DEPTH := 80.0
# XI human byline attacks: one existing outlet attacks the penalty spot,
# the second offers a genuine cutback at the edge of the area. Both must
# RUN into place with real stamina; no auto pass, catch or scoring boost.
const XI_BYLINE_ATTACK_DEPTH := 720.0
const XI_BYLINE_ATTACK_WIDE := 540.0
const XI_BYLINE_SUPPORT_REACH := 1060.0
const XI_BYLINE_SPOT_DEPTH := 500.0
const XI_BYLINE_EDGE_DEPTH := 760.0
const XI_BYLINE_SPOT_CENTRE_OFFSET := 90.0
const XI_BYLINE_EDGE_CENTRE_OFFSET := 150.0
const XI_BYLINE_PASS_MAX_DISTANCE := 1080.0
# Only a physically won XI E cut can unlock a timed forward run. The
# defender must have been directly ahead at the plant AND be passed later
# with real lateral separation, while the same human still has the ball.
const XI_CUT_DUEL_FORWARD_MIN := 32.0
const XI_CUT_DUEL_FORWARD_MAX := 165.0
const XI_CUT_DUEL_LATERAL_MAX := 112.0
const XI_CUT_WIN_FORWARD_GAIN := 85.0
const XI_CUT_WIN_BEYOND_DEFENDER := 42.0
const XI_CUT_WIN_LATERAL_CLEARANCE := 32.0
const XI_CUT_WIN_MAX_SECONDS := 1.25
const XI_CUT_BREAKAWAY_RUN_SECONDS := 2.20
const XI_CUT_BREAKAWAY_FORWARD := 325.0
const XI_CUT_BREAKAWAY_WIDTH := 190.0
const XI_CUT_BREAKAWAY_CLEARANCE := 108.0
const AI_COVER_DISTANCE := 150.0
# XI human-team AI: the first off-ball defender closes directly and the
# second supports at genuine challenge distance from the goal side.
# No movement speed increase or automatic tackle/steal permission.
const AI_XI_HUMAN_CLOSE_COVER_DISTANCE := 62.0
# Human XI off-ball press reads only current carrier velocity. A short,
# bounded lead helps intercept a distant diagonal run; tackle range still
# targets the actual body. Never alter sprint, acceleration or hitboxes.
const AI_XI_HUMAN_PRESS_LEAD_START := 140.0
# Fade the observed lead continuously as the defender reaches E/F range.
# With a hard cut at 140, the AI target jumps a body-width each time the
# carrier or defender crosses that radius during a close duel.
const AI_XI_HUMAN_PRESS_LEAD_BLEND_RANGE := 240.0
const AI_XI_HUMAN_PRESS_LEAD_MIN_VELOCITY := 85.0
const AI_XI_HUMAN_PRESS_LEAD_SPEED_BLEND_RANGE := 110.0
const AI_XI_HUMAN_PRESS_LEAD_MAX_SECONDS := 0.24
const AI_XI_HUMAN_PRESS_LEAD_MAX_DISTANCE := 76.0
# Only hand over control when a healthy teammate is physically within the
# usual tackle approach radius and clearly better placed than the current
# outfielder. Keep the selected defender when already engaged.
const AI_XI_HUMAN_AUTO_SWITCH_RADIUS := 92.0
const AI_XI_HUMAN_AUTO_SWITCH_MIN_GAIN := 48.0
const AI_XI_HUMAN_AUTO_SWITCH_KEEP_RADIUS := 78.0
const AI_XI_HUMAN_AUTO_SWITCH_COOLDOWN := 0.90
const AI_XI_HUMAN_MANUAL_SWITCH_GRACE := 1.25
# Once the arriving defender becomes human-controlled, let the SAME real
# runner finish their approach for a fraction of a second if no input is
# given. Otherwise the first input-free frame brakes them outside E range.
const AI_XI_HUMAN_HANDOFF_CHASE_SECONDS := 0.36
const AI_XI_HUMAN_HANDOFF_CHASE_STOP_RADIUS := 54.0
# The CPU's second defender contests only on Hard/Expert XI; in Normal
# it holds goal-side cover. Legacy 5v5 and human teammates stay unchanged.
const AI_CPU_SECOND_PRESS_ACTIVATION := 240.0
# XI Normal is a contest, not a continuous two-man ambush: the primary
# defender needs a short observed first-touch reaction before NEW tackles.
# This never protects against an already active real tackle/contact.
const AI_XI_NORMAL_FIRST_TOUCH_REACTION := 0.38
# Hard/Expert must watch the *first* part of an actual touch instead of
# punching the ball loose on frame 2 while the attacker is still planted.
# Shorter than Normal's first-touch read; no new state or physical buffs.
const AI_XI_HARD_FIRST_TOUCH_READ := 0.22
# Three 60 Hz frames from a CPU standing-tackle launch to first possible contact.
const AI_XI_HARD_TACKLE_WINDUP_SECONDS := 0.045
const AI_XI_EXPERT_FIRST_TOUCH_READ := 0.12
# A NEW human E touch must be read even during an older possession.
# This is CPU decision latency, not immunity: already-launched tackle
# hitboxes and physical collisions still resolve on every physics frame.
const AI_XI_CUT_READ_NORMAL := 0.32
# Normal must not commit a precisely timed tackle on the same 0.45s frame
# in every diagonal cut. Previously launched tackles remain physical.
const AI_XI_CUT_TACKLE_READ_NORMAL := 0.50
const AI_XI_CUT_READ_HARD := 0.16
const AI_XI_CUT_READ_EXPERT := 0.09
const AI_XI_SECOND_PRESS_ACTIVATION := 320.0
# XI Normal+ second defender reads an actual goalward diagonal dribble.
# Maximum lead is well below one running stride; movement still obeys
# Footballer.move_ai(), without expanding tackle reach or changing pace.
const AI_XI_DIAGONAL_COVER_READ_DISTANCE := 260.0
const AI_XI_DIAGONAL_COVER_MIN_FORWARD_SPEED := 90.0
const AI_XI_DIAGONAL_COVER_MIN_LATERAL_SPEED := 75.0
const AI_XI_DIAGONAL_COVER_LEAD_SECONDS := 0.24
const AI_XI_DIAGONAL_COVER_MAX_LEAD := 72.0
# At most one *reachable* normal+ CPU defender guards a plausible forward
# passing lane. This is positioning, not a larger tackle hitbox or speed buff.
const AI_XI_LANE_MIN_FORWARD := 85.0
const AI_XI_LANE_MAX_PASS_LENGTH := 620.0
const AI_XI_LANE_MAX_ARRIVAL := 390.0
const AI_XI_LANE_MAX_HOME_DRIFT := 650.0
const AI_XI_LANE_PRESS_SEPARATION := 125.0
const AI_CPU_SECOND_PRESS_GOAL_SIDE := 58.0
# Forecast only a short, bounded stretch of a *ground* rebound. Keep the
# presser and second defender in their existing roles; nobody teleports.
const AI_LOOSE_BALL_LEAD_SECONDS := 0.14
const AI_LOOSE_BALL_LEAD_MAX_DISTANCE := 95.0
const AI_LOOSE_BALL_MAX_HEIGHT := 24.0
# Avoid flipping presser/cover assignments for tiny ball movements. Once an
# opponent can actually tackle, let a clearly closer defender take over.
const AI_PRESS_ROLE_SWITCH_MARGIN := 48.0
const AI_PRESS_ROLE_CLOSE_SWITCH_MARGIN := 14.0
# During XI CPU defence of a human carrier, preserve first/second roles
# through small lateral feints. A clearly closer challenger can take over,
# especially at legal tackle distance; never retain an unreachable chaser.
const AI_XI_DEFENSIVE_ROLE_HOLD_MARGIN := 55.0
const AI_XI_DEFENSIVE_ROLE_MAX_DISTANCE := 360.0
const AI_DEFENSIVE_SHIFT_RATIO := 0.16
# XI outfielders follow possession as a block, even before the carrier
# reaches their home lane. The two pressers still own the direct challenge.
const AI_XI_BLOCK_LOCAL_SHIFT_BONUS := 0.08
const AI_XI_BLOCK_VISION_SHIFT_PER_POINT := 0.0015
const AI_XI_BLOCK_LATERAL_SHIFT_RATIO := 0.22
const AI_XI_HUMAN_COMPACT_NEAR_HOME_DISTANCE := 330.0
const AI_XI_HUMAN_COMPACT_FAR_HOME_DISTANCE := 920.0
const AI_XI_HUMAN_COMPACT_FULL_THREAT_X := -100.0
const AI_XI_HUMAN_COMPACT_NO_THREAT_X := 260.0
const AI_COVER_INTENSITY := 0.86
const AI_TEAM_PRESS_INTENSITY := 0.75
const AI_ADAPT_SAMPLE_SECONDS := 1.0
const AI_ADAPT_EVAL_SECONDS := 24.0
const AI_ADAPT_DOMINANCE_THRESHOLD := 5.0
const AI_ADAPT_SETTLE_THRESHOLD := 2.0
const AI_ADAPT_DECISION_STEP := 0.12
const AI_ADAPT_PRESSURE_STEP := 0.06
const AI_ADAPT_SUPPORT_STEP := 22.0
const AI_ADAPT_PASS_GAIN_STEP := 18.0

const DRIBBLE_AUTO_EVADE_RADIUS := 190.0
const DRIBBLE_AUTO_LOOKAHEAD := 132.0
const DRIBBLE_AUTO_SIDELINE_WEIGHT := 0.34

const KICKOFF_FREEZE_SECONDS := 1.10
# Use the end of the existing kickoff wait for the authored wind-up.
const XI_KICKOFF_WINDUP_SECONDS := 0.18
const KICKOFF_AI_PASS_POWER := 430.0
const KICKOFF_RECEIVER_INDEX := 3
const KICKOFF_TEAM_HALF_GAP := 120.0
const KICKOFF_RIVAL_HALF_GAP := 250.0
const GOAL_CELEBRATION_SECONDS := 1.35
const RESTART_FREEZE_SECONDS := 0.38
# Human set-pieces remain visible and playable; automatic fallback prevents stalls.
const RESTART_HUMAN_DECISION_SECONDS := 8.0
const RESTART_OUT_MARGIN := 10.0
const RESTART_TOUCHLINE_INSET := 28.0
const RESTART_GOAL_LINE_INSET := 34.0
const RESTART_THROW_POWER := 500.0
const XI_THROW_COLLECT_SPEED := 300.0
const XI_THROW_STANCE_OUTSIDE := 18.0
const XI_THROW_PICKUP_SECONDS := 0.20
const XI_THROW_WINDUP_SECONDS := 0.24
const XI_THROW_HOLD_HEIGHT := 75.0
const XI_THROW_RELEASE_HEIGHT := 125.0
const XI_THROW_LIFT := 100.0
const XI_THROW_MIN_POWER := 160.0
const XI_THROW_MAX_POWER := 780.0
const RESTART_GOAL_KICK_POWER := 620.0
const RESTART_CORNER_POWER := 650.0
const RESTART_CORNER_LIFT := 230.0
const GOAL_FRAME_REBOUND_OFFSET := 20.0
const GOAL_POST_RESTITUTION := 0.76
const GOAL_CROSSBAR_RESTITUTION := 0.68
const GOAL_CROSSBAR_DROP_SPEED := 125.0

const PASS_CHARGE_SECONDS := 0.90
# Aiming assist only locks onto teammates in the intended forward cone.
const PASS_MIN_TARGET_ALIGNMENT := 0.35
# XI desktop passing: short taps prefer nearby runs; held passes look farther
# down the aimed corridor. Hysteresis stops the receiver flickering on charge.
# These tune TARGET CHOICE only; ball physics, passing power and the release
# cone remain authoritative, without homing or auto-catches.
const XI_HUMAN_PASS_SHORT_TARGET_DISTANCE := 260.0
const XI_HUMAN_PASS_LONG_TARGET_DISTANCE := 860.0
const XI_HUMAN_PASS_DISTANCE_WEIGHT := 0.42
const XI_HUMAN_PASS_SWITCH_MARGIN := 85.0
# Normal control stays forgiving. A rapid *ground* pass can be trapped only
# with closer foot contact; driven/lofted shots still pass through.
const FIRST_TOUCH_SLOW_MAX_SPEED := 560.0
const FIRST_TOUCH_SLOW_RADIUS := 31.0
const FIRST_TOUCH_SLOW_MAX_HEIGHT := 24.0
const FIRST_TOUCH_FAST_MAX_SPEED := 920.0
const FIRST_TOUCH_FAST_RADIUS := 22.0
const FIRST_TOUCH_FAST_MAX_HEIGHT := 12.0
# A heavily pressed, driven ground pass needs closer boot contact; neither
# team receives an automatic tackle or a random bad first touch.
const FIRST_TOUCH_PRESSURE_MIN_SPEED := 750.0
const FIRST_TOUCH_PRESSURE_RADIUS := 105.0
const FIRST_TOUCH_PRESSURED_RADIUS := 15.0
# Only nearly simultaneous *opposing-team* foot contacts become a duel.
# Outside this narrow gap, pure proximity still decides possession.
const LOOSE_BALL_DUEL_DISTANCE_MARGIN := 5.0
const LOOSE_BALL_DUEL_APPROACH_BONUS := 3.5
const LOOSE_BALL_DUEL_SCORE_TIE_EPSILON := 0.01
# Keep the passer under manual control until a directed receiver can play the
# ball; do not snap across the pitch as soon as Space is released.
const PASS_RECEIVER_HANDOFF_RADIUS := 120.0
const PASS_RECEIVER_LEAD_SECONDS := 0.12
const XI_PASS_HANDOFF_CHASE_SECONDS := 0.45
# Conservative XI-only human passing lead: moving teammates receive into
# their run, without magnetism, automatic catches or altered CPU passes.
const XI_HUMAN_PASS_LEAD_SECONDS := 0.30
const XI_HUMAN_PASS_LEAD_DISTANCE := 72.0
const XI_HUMAN_PASS_LEAD_MIN_SPEED := 80.0
# Deliberate XI one-two: a second Space AFTER release requests a return.
# The pass must be physically caught first and remains interceptable both ways.
const XI_ONE_TWO_REQUEST_SECONDS := 0.90
const XI_ONE_TWO_FINISH_SECONDS := 3.20
const XI_ONE_TWO_RETURN_MAX_DISTANCE := 900.0
const XI_ONE_TWO_RETURN_POWER := 670.0
const XI_ONE_TWO_RUN_SECONDS := 0.55
const XI_ONE_TWO_RUN_FORWARD := 120.0
const XI_ONE_TWO_RUN_WIDTH := 110.0
const PASS_MIN_POWER := 560.0
const PASS_MAX_POWER := 1180.0
const PASS_SHORT_MAX_RATIO := 0.24
const PASS_LONG_MIN_RATIO := 0.72

const SHOT_CHARGE_SECONDS := 0.90
const SHOT_MIN_POWER := 430.0
const SHOT_MAX_POWER := 1260.0
const SHOT_DRIVE_MAX_RATIO := 0.24
const SHOT_BLAST_MIN_RATIO := 0.72
const SHOT_DRIVE_MIN_LIFT := 24.0
const SHOT_DRIVE_MAX_LIFT := 70.0
const SHOT_NORMAL_MIN_LIFT := 150.0
const SHOT_NORMAL_MAX_LIFT := 280.0
const SHOT_BLAST_MIN_LIFT := 320.0
const SHOT_BLAST_MAX_LIFT := 460.0
const SHOT_GOAL_POST_MARGIN := 26.0
const SHOT_SAFE_CROSSBAR_HEIGHT := 50.0
const SHOT_KEEPER_AVOID_RATIO := 0.72
const SHOT_TRAVEL_SPEED_FACTOR := 0.90
const AI_SHOT_MIN_POWER := 720.0
const AI_SHOT_MAX_POWER := 1100.0

var teams: Array[Array] = [[], []]
var ball: FootballBall
var controlled: Footballer
var xi_manual_keeper_selection: bool = false
var score := [0, 0]
var match_seconds: float = 0.0
# Internal AI/cooldown time stays monotonic across menu restarts.
var match_started_at: float = 0.0
# Quick XI matches: real simulation seconds, zero opts out for a sandbox.
@export var match_duration_seconds: float = 600.0
const FOOTBALL_REGULATION_SECONDS := 90.0 * 60.0
var match_finished: bool = false
# Controlled possession during open play only; loose-ball time is separate.
var possession_seconds_by_team: Array[float] = [0.0, 0.0]
var open_play_loose_seconds: float = 0.0
var halftime_active: bool = false
var match_half: int = 1
var opening_kickoff_team: int = 0
var camera_mode: String = CAMERA_MODE_BROADCAST
# Optional presentation-only broadcast angle. V retains its two-view cycle.
var retro_hd_camera: bool = false
var last_goal_text: String = ""
var camera_hint_seconds: float = 4.5
# Brief confirmation of successful local actions in the existing camera-hint slot.
# Presentation only: neither ball physics nor CPU actions consume these fields.
var action_feedback_text: String = ""
var action_feedback_seconds: float = 0.0
var presentation_3d: ChessFootball3DPresenter
var audio_fx: ChessFootballAudio
var ai_next_decision: Dictionary = {}
var ai_intended_pass_receiver: Footballer = null
var ai_intended_pass_until: float = 0.0
# Set only by the existing XI CPU pass decision tick. The movement tick
# then follows a short escape corridor until a safe pass becomes available.
var ai_xi_no_safe_pass_owner: Footballer = null
var ai_xi_no_pass_escape_side: float = 0.0
# Per-runner {owner: instance_id, side: -1/1} for the CPU's primary XI
# triangle. Never survives a lost possession or a changed support role.
var ai_xi_support_lane_memory: Dictionary = {}
# Both short-triangle roles are retained for the *current* CPU carrier.
# Recompute from actual player positions; the hold margin only breaks near
# ties and never grants speed or permanent ownership of a passing lane.
var ai_xi_support_rank_owner: Footballer = null
var ai_xi_support_rank_slots: Array = [null, null]
# Separate from CPU triangle memory: human off-ball runners offer deliberate
# passing lanes with short hysteresis, valid only for the current carrier.
var ai_xi_human_support_owner: Footballer = null
var ai_xi_human_support_slots: Array = [null, null]
var ai_xi_human_lane_memory: Dictionary = {}
var ai_xi_human_recycle_memory: Dictionary = {}
# One bounded commitment for the active possession's leading deep runner.
var ai_xi_vision_run_memory: Dictionary = {}
# Real cut -> physical outplay -> one forward runner, possession-scoped.
# Never a speed/ball buff: its target is fixed from real pitch geometry,
# and the runner uses the ordinary stamina-draining AI sprint.
var xi_cut_duel_owner: Footballer = null
var xi_cut_duel_defender: Footballer = null
var xi_cut_duel_origin: Vector2 = Vector2.ZERO
var xi_cut_duel_started_at: float = 0.0
var xi_breakaway_owner: Footballer = null
var xi_breakaway_runner: Footballer = null
var xi_breakaway_target: Vector2 = Vector2.ZERO
var xi_breakaway_until: float = 0.0
# Independent caches for both teams, including loose-ball pursuit.
var ai_primary_presser_cache: Array = [null, null]
var ai_secondary_presser_cache: Array = [null, null]
# XI Normal+ defensive roles persist only for the same opposing carrier.
var ai_xi_defensive_role_owner: Footballer = null
var ai_xi_human_defensive_role_owner: Footballer = null
# Match-clock based to stay paused during overlays and never drift across F5.
# A manual Q is authoritative for its grace window.
var xi_human_auto_switch_block_until: float = 0.0
var xi_buffered_tackle_actor: Footballer = null
var xi_buffered_tackle_victim: Footballer = null
var xi_buffered_tackle_until: float = 0.0
var xi_buffered_tackle_aggressive: bool = false
var xi_human_handoff_chase_actor: Footballer = null
# The handoff belongs to the exact CPU carrier who triggered it. Do not
# retarget an already-selected human to a DIFFERENT rival after a CPU pass.
var xi_human_handoff_chase_owner: Footballer = null
var xi_human_handoff_chase_until: float = 0.0
var keeper_distribution_started_at: Dictionary = {}
var quick_difficulty: String = "normal"
var quick_difficulty_profile: Dictionary = {"decision":1.0,"pressure":1.0,"effort":1.0,"shoot":1.0,"shot_read":0.50,"pass_error":0.24,"pass_error_degrees":9.0,"pass_power_error":0.18,"pass_power_error_ratio":0.16,"pass_second_choice":0.22}
var ai_adaptive_level: int = 0
var ai_adapt_human_pressure: float = 0.0
var ai_adapt_cpu_pressure: float = 0.0
var ai_adapt_next_sample: float = AI_ADAPT_SAMPLE_SECONDS
var ai_adapt_next_eval: float = AI_ADAPT_EVAL_SECONDS
# Real-browser E2E probe, never active outside local 127.0.0.1 CI.
var ci_web_keyboard_probe: bool = false
# Localhost-only Playwright receipts. These never run in the public match or
# alter any movement, possession, selection or tackle decision.
var ci_web_keys_q: int = 0
var ci_web_keys_e: int = 0
var ci_web_keys_f: int = 0
var ci_web_keys_pass: int = 0
var pause_menu_open: bool = false
var kickoff_team_id: int = 0
var kickoff_active: bool = false
var kickoff_seconds_remaining: float = 0.0
var goal_restart_active: bool = false
var goal_restart_seconds_remaining: float = 0.0
var pending_restart_team_id: int = 0
var set_piece_active: bool = false
var set_piece_seconds_remaining: float = 0.0
var set_piece_team_id: int = 0
var set_piece_kind: String = ""
var set_piece_spot: Vector2 = Vector2.ZERO
var set_piece_player: Footballer = null
var set_piece_human_seconds_remaining: float = 0.0
var set_piece_human_aim: Vector2 = Vector2.ZERO
var set_piece_touch_target: Footballer = null
# XI throw-ins have a distinct dead-ball collection/hand-release lifecycle.
var xi_throw_phase: String = ""
var xi_throw_line := Vector2.ZERO
var xi_throw_inward := Vector2.ZERO
var xi_throw_elapsed: float = 0.0
var xi_throw_direction := Vector2.ZERO
var xi_throw_power: float = RESTART_THROW_POWER
var xi_throw_receiver: Footballer = null
# Monotonic presentation receipt emitted only by a real completed throw.
var xi_throw_release_serial: int = 0
var xi_throw_released_player: Footballer = null
var xi_throw_released_inward := Vector2.ZERO
var penalty_human_ready: bool = false
var penalty_aim_y: float = 0.0
var penalty_ai_committed_aim_y: float = 0.0
var card_notice: String = ""
var shot_charging: bool = false
var shot_charge_seconds: float = 0.0
var shot_aim_y_input: float = 0.0
var xi_shot_style: String = "auto"
var pass_charging: bool = false
var pass_charge_seconds: float = 0.0
var pass_target: Footballer = null
var pass_aim_direction: Vector2 = Vector2.RIGHT
var pass_directional_charge: bool = false
var pass_select_receiver_on_release: bool = true
var pending_human_pass_receiver: Footballer = null
var xi_pass_handoff_actor: Footballer = null
var xi_pass_handoff_until: float = 0.0
var desktop_pass_input_active: bool = false
var xi_one_two_passer: Footballer = null
var xi_one_two_receiver: Footballer = null
var xi_one_two_request_until: float = 0.0
var xi_one_two_finish_until: float = 0.0
var xi_one_two_armed: bool = false
var xi_one_two_run_target := Vector2.ZERO
var xi_one_two_run_until: float = 0.0
var pending_tackle_player: Footballer = null
var pending_tackle_seconds: float = 0.0

# Opt-in only, no per-frame overlay work while hidden.
var performance_label: Label
var performance_refresh_seconds: float = 0.0
# F2-only monotonic interval between process callbacks, not GPU timings.
var performance_frame_previous_usec: int = -1
var performance_frame_max_ms: float = 0.0
var performance_frame_slow_count: int = 0
var performance_frame_samples: int = 0
# Context from both endpoints of the sampled process interval, not a
# claim about the cause of the hitch or all intervening physics ticks.
var performance_frame_previous_phase: String = ""
var performance_frame_peak_phase: String = ""
var performance_frame_open_max_ms: float = 0.0
var performance_frame_restart_max_ms: float = 0.0
var performance_frame_transition_max_ms: float = 0.0
# Same process-callback interval as the frame sampler, not a second clock.
var performance_frame_previous_physics: int = -1
var performance_frame_peak_physics: int = -1
var performance_frame_max_physics: int = 0
var performance_frame_multi_physics: int = 0
var performance_frame_physics_samples: int = 0
const PERFORMANCE_SLOW_FRAME_USEC := 33333
# Opt-in worst open-play script tick; all parts are from the same sample.
var performance_tick_peak_usec: int = 0
var performance_tick_peak_parts := Vector3i.ZERO
var performance_tick_peak_lane: String = ""
var performance_tick_samples: int = 0
# F2-only local continuity diagnostic. A change of controlled actor must
# never be counted as movement of the same physical footballer.
var performance_motion_id: int = 0
var performance_motion_position := Vector2.ZERO
var performance_motion_max_step: float = 0.0
var performance_motion_switches: int = 0
var performance_motion_last_switch_distance: float = 0.0
# Local, opt-in debug readings. Track physical identity, not selection.
var performance_actor_positions: Dictionary = {}
var performance_actor_max_step: float = 0.0
var performance_actor_max_identity: String = ""
var performance_actor_large_steps: int = 0
## Open-play displacement threshold shared with the endurance regression gate.
## Normal tackle contact includes a 24-unit separation plus physical movement.
const PERFORMANCE_ACTOR_LARGE_STEP := 80.0
var score_label: Label
var match_clock_label: Label
var help_label: Label
var view_label: Label
var goal_label: Label
var shot_meter: ProgressBar
var shot_meter_label: Label
var pause_overlay: ColorRect
var pause_exit_button: Button
var pause_continue_button: Button
var pause_subtitle: Label
var pause_possession_label: Label
var pause_menu_button: Button
var pause_sfx_button: Button
var pause_menu_center: CenterContainer
var pause_lineup_panel: VBoxContainer
var pause_lineup_list: VBoxContainer
var pause_lineup_tabs: Array[Button] = []
var pause_lineup_heading: Label

func _ready() -> void:
	# CI keeps the loopback-only probe. The staging preview additionally
	# requires the dedicated CDN release path and the authenticated staging
	# parent as referrer: a fragment alone cannot enable XI in production.
	var xi_from_browser := false
	if OS.has_feature("web"):
		xi_from_browser = bool(JavaScriptBridge.eval(
			"(location.hostname === '127.0.0.1' && window.__chessFootballInputProbe === true && location.hash === '#football-ci-eleven=1') || (location.hostname === 'assets.chess-studio.shadowops.dpdns.org' && location.pathname.startsWith('/football-of-matthias/staging/releases/') && location.pathname.endsWith('/index.html') && document.referrer.startsWith('https://staging.football.shadowops.dpdns.org/') && new URLSearchParams(location.hash.slice(1)).get('football-team-size') === '11')",
			true
		))
	if xi_from_browser:
		match_team_size = 11
		match_duration_seconds = QuickDifficulty.read_browser_duration_seconds()
	assert(match_team_size == 5 or match_team_size == 11)
	match_pitch = Formation.ELEVEN_PITCH_RECT if match_team_size == 11 else ChessFootballMath.PITCH_RECT
	_set_quick_difficulty(QuickDifficulty.read_browser())
	_spawn_match()
	_create_audio()
	opening_kickoff_team = randi_range(0, 1)
	_prepare_kickoff(opening_kickoff_team, true)
	_create_3d_presentation()
	_create_hud()
	_refresh_hud()
	if OS.has_feature("web"):
		ci_web_keyboard_probe = bool(JavaScriptBridge.eval(
			"location.hostname === '127.0.0.1' && window.__chessFootballInputProbe === true",
			true
		))
		JavaScriptBridge.eval("window.parent.postMessage({source:'chess-football-godot', type:'ready', team_size:%d}, '*');" % match_team_size)

func _set_quick_difficulty(level: String) -> void:
	quick_difficulty = QuickDifficulty.normalize(level)
	quick_difficulty_profile = QuickDifficulty.profile(quick_difficulty)
	ai_next_decision.clear()

func _ai_cpu_intensity(base: float) -> float:
	return clampf(base * float(quick_difficulty_profile["effort"]), 0.35, 1.0)

func _process(_delta: float) -> void:
	if performance_label == null or not performance_label.visible:
		return
	# A suspended/unfocused browser tab or a pause is not a gameplay hitch.
	if pause_menu_open or not get_window().has_focus():
		performance_frame_previous_usec = -1
		performance_frame_previous_physics = -1
		return
	_sample_performance_frame(Time.get_ticks_usec(), Engine.get_physics_frames())


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		performance_frame_previous_usec = -1
		performance_frame_previous_physics = -1


func _performance_frame_phase() -> String:
	if match_finished:
		return "final"
	if halftime_active:
		return "descanso"
	if goal_restart_active:
		return "tras gol"
	if kickoff_active:
		return "saque inicial"
	if set_piece_active:
		return set_piece_kind.to_lower()
	return "juego abierto"


func _sample_performance_frame(now_usec: int, physics_frame: int = -1) -> void:
	if performance_label == null or not performance_label.visible:
		return
	var previous := performance_frame_previous_usec
	var previous_physics := performance_frame_previous_physics
	var previous_phase := performance_frame_previous_phase
	var phase := _performance_frame_phase()
	performance_frame_previous_usec = now_usec
	performance_frame_previous_physics = physics_frame
	performance_frame_previous_phase = phase
	if previous < 0 or now_usec <= previous:
		return
	var elapsed := now_usec - previous
	var ticks := -1
	if previous_physics >= 0 and physics_frame >= previous_physics:
		ticks = physics_frame - previous_physics
		performance_frame_physics_samples += 1
		performance_frame_max_physics = maxi(performance_frame_max_physics, ticks)
		if ticks > 1:
			performance_frame_multi_physics += 1
	performance_frame_samples += 1
	var elapsed_ms := float(elapsed) / 1000.0
	if previous_phase != phase:
		performance_frame_transition_max_ms = maxf(performance_frame_transition_max_ms, elapsed_ms)
	elif phase == "juego abierto":
		performance_frame_open_max_ms = maxf(performance_frame_open_max_ms, elapsed_ms)
	elif phase not in ["final", "descanso"]:
		performance_frame_restart_max_ms = maxf(performance_frame_restart_max_ms, elapsed_ms)
	if elapsed_ms > performance_frame_max_ms:
		performance_frame_max_ms = elapsed_ms
		performance_frame_peak_physics = ticks
		performance_frame_peak_phase = phase if previous_phase == phase else "%s → %s" % [previous_phase, phase]
	if elapsed > PERFORMANCE_SLOW_FRAME_USEC:
		performance_frame_slow_count += 1


func _physics_process(delta: float) -> void:
	_update_performance_overlay(delta)
	if ci_web_keyboard_probe:
		if Input.is_action_just_pressed("change_player"):
			ci_web_keys_q += 1
		if Input.is_action_just_pressed("tackle"):
			ci_web_keys_e += 1
		if Input.is_action_just_pressed("special_move"):
			ci_web_keys_f += 1
		if Input.is_action_just_pressed("pass_ball"):
			ci_web_keys_pass += 1
		if Engine.get_physics_frames() % 6 == 0:
			_emit_ci_web_keyboard_sample()
	if pause_menu_open:
		_update_3d_presentation(0.0)
		return
	if match_team_size == 11 and match_duration_seconds > 0.0:
		var deadline := match_duration_seconds * 0.5 if match_half == 1 else match_duration_seconds
		var remaining := maxf(0.0, deadline - elapsed_match_seconds())
		if delta >= remaining:
			match_seconds += remaining
			if match_half == 1:
				_begin_halftime()
			else:
				_finish_match()
			return
	match_seconds += delta
	_expire_one_two_if_invalid()
	camera_hint_seconds = maxf(0.0, camera_hint_seconds - delta)
	action_feedback_seconds = maxf(0.0, action_feedback_seconds - delta)
	if goal_restart_active or kickoff_active or set_piece_active:
		xi_pass_handoff_actor = null
	if goal_restart_active:
		_update_goal_restart(delta)
		_update_3d_presentation(delta)
		_refresh_hud()
		return
	if kickoff_active:
		_update_kickoff(delta)
		ball.tick_ball(delta)
		_update_3d_presentation(delta)
		_refresh_hud()
		return
	if set_piece_active:
		_update_set_piece(delta)
		_update_3d_presentation(delta)
		_refresh_hud()
		return
	var profile_tick := performance_label != null and performance_label.visible and get_window().has_focus()
	var tick_start := Time.get_ticks_usec() if profile_tick else 0
	var slide_samples := _capture_xi_slide_contacts()
	_record_open_play_possession(delta)
	_update_ai_adaptation()
	_handle_human(delta)
	# The human's Q / E / F input wins this frame. After that, a nearby
	# AI teammate may inherit control before AI tackle commitments are read.
	_maybe_auto_select_xi_human_defender()
	_update_xi_human_tackle_buffer()
	_update_ai(delta)
	var decision_end := Time.get_ticks_usec() if profile_tick else 0
	_update_active_tackle_contacts()
	_update_xi_dribble_body_contacts()
	_update_xi_cut_duel_followthrough()
	var previous_ball_position: Vector2 = ball.global_position
	var previous_ball_height: float = ball.flight_height
	ball.tick_ball(delta)
	if _resolve_xi_slide_contacts(slide_samples) and set_piece_active:
		_update_3d_presentation(delta)
		_refresh_hud()
		return
	_resolve_goal_frame_collision(previous_ball_position, previous_ball_height)
	_update_keeper_saves()
	_update_pending_tackle_claim(delta)
	_try_claim_loose_ball()
	_maybe_select_pass_receiver()
	_check_goal()
	_check_ball_out()
	var contact_end := Time.get_ticks_usec() if profile_tick else 0
	_update_3d_presentation(delta)
	_refresh_hud()
	if profile_tick:
		_record_performance_tick(tick_start, decision_end, contact_end, Time.get_ticks_usec(), ball.global_position.y)

# Playwright presses real browser keys and receives the actual game action
# and player position. Test-only: no input injection or browser telemetry
# runs in staging/production.
func _emit_ci_web_keyboard_sample() -> void:
	if not is_instance_valid(controlled):
		return
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var sample := {
		"source": "chess-football-godot",
		"type": "ci-keyboard-sample",
		"player_id": controlled.get_instance_id(),
		"x": controlled.global_position.x,
		"y": controlled.global_position.y,
		"dx": direction.x,
		"dy": direction.y,
		"playable": not (kickoff_active or goal_restart_active or set_piece_active or pause_menu_open),
		"team_size": match_team_size,
		"team_players": teams[0].size() + teams[1].size(),
		"pitch_width": match_pitch.size.x,
		"pitch_height": match_pitch.size.y,
		# CI-only sample of actual Godot match state and browser key receipts.
		# Do not add this to session presence, analytics or staging telemetry.
		"match_clock": match_seconds,
		"ball_x": ball.global_position.x,
		"ball_y": ball.global_position.y,
		"carrier_team": ball.carrier.team_id if ball.carrier != null else -1,
		"sprinting": Input.is_action_pressed("sprint"),
		"key_q": ci_web_keys_q,
		"key_e": ci_web_keys_e,
		"key_f": ci_web_keys_f,
		"key_pass": ci_web_keys_pass,
	}
	JavaScriptBridge.eval("window.parent.postMessage(%s, '*')" % JSON.stringify(sample))


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	# F2 remains available when Firefox reserves F3 for Find Next.
	if event.keycode in [KEY_F2, KEY_F3] and match_team_size == 11:
		_toggle_performance_overlay()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_B and match_team_size == 11 and not pause_menu_open:
		retro_hd_camera = not retro_hd_camera
		camera_mode = CAMERA_MODE_BROADCAST
		camera_hint_seconds = 4.5
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE:
		_toggle_pause_menu()
		get_viewport().set_input_as_handled()


# Diagnostic only. This never changes match physics, rendering resolution,
# AI, clocks or input. Defaults OFF so normal gameplay has no extra labels.
func _toggle_performance_overlay() -> void:
	if performance_label == null:
		return
	performance_label.visible = not performance_label.visible
	performance_refresh_seconds = 0.0
	performance_frame_previous_usec = -1
	performance_frame_max_ms = 0.0
	performance_frame_slow_count = 0
	performance_frame_samples = 0
	performance_frame_previous_phase = ""
	performance_frame_peak_phase = ""
	performance_frame_open_max_ms = 0.0
	performance_frame_restart_max_ms = 0.0
	performance_frame_transition_max_ms = 0.0
	performance_frame_previous_physics = -1
	performance_frame_peak_physics = -1
	performance_frame_max_physics = 0
	performance_frame_multi_physics = 0
	performance_frame_physics_samples = 0
	performance_tick_peak_usec = 0
	performance_tick_peak_parts = Vector3i.ZERO
	performance_tick_peak_lane = ""
	performance_tick_samples = 0
	performance_motion_id = 0
	performance_motion_max_step = 0.0
	performance_motion_switches = 0
	performance_motion_last_switch_distance = 0.0
	performance_actor_positions.clear()
	performance_actor_max_step = 0.0
	performance_actor_max_identity = ""
	performance_actor_large_steps = 0
	if performance_label.visible:
		_update_performance_overlay(0.0)


# Sample once per physics tick while the overlay is visible, not merely
# when the text refreshes. Restart formations are legitimate relocations.
func _sample_performance_motion() -> void:
	if (
		not is_instance_valid(controlled) or kickoff_active or goal_restart_active
		or set_piece_active or pause_menu_open
	):
		performance_motion_id = 0
		performance_actor_positions.clear()
		return
	var id: int = controlled.get_instance_id()
	var position: Vector2 = controlled.global_position
	if performance_motion_id != 0:
		var distance: float = position.distance_to(performance_motion_position)
		if performance_motion_id == id:
			performance_motion_max_step = maxf(performance_motion_max_step, distance)
		else:
			performance_motion_switches += 1
			performance_motion_last_switch_distance = distance
	performance_motion_id = id
	performance_motion_position = position
	# Sample each athlete once per physics tick. The control ring can jump
	# between actors without either body moving; dead-ball placement breaks
	# the sample history above, so it cannot inflate this open-play reading.
	for team in teams:
		for athlete: Footballer in team:
			var athlete_id: int = athlete.get_instance_id()
			if athlete.sent_off:
				performance_actor_positions.erase(athlete_id)
				continue
			var now: Vector2 = athlete.global_position
			if performance_actor_positions.has(athlete_id):
				var old: Vector2 = performance_actor_positions[athlete_id]
				var step: float = old.distance_to(now)
				if step > performance_actor_max_step:
					performance_actor_max_step = step
					performance_actor_max_identity = "%s %d" % ["TU" if athlete.team_id == 0 else "RIV", athlete.shirt_number]
				if step > PERFORMANCE_ACTOR_LARGE_STEP:
					performance_actor_large_steps += 1
			performance_actor_positions[athlete_id] = now


# Record the slowest complete open-play script tick, not separate maxima
# from unrelated frames. Exclude pauses and interrupted restart paths.
# These are local CPU wall times, not GPU timings or browser telemetry.
func _record_performance_tick(start_usec: int, decision_end: int, contact_end: int, end_usec: int, ball_y: float) -> void:
	if performance_label == null or not performance_label.visible:
		return
	if kickoff_active or goal_restart_active or set_piece_active or pause_menu_open:
		return
	if start_usec > decision_end or decision_end > contact_end or contact_end > end_usec:
		return
	performance_tick_samples += 1
	var total := end_usec - start_usec
	if total <= performance_tick_peak_usec:
		return
	performance_tick_peak_usec = total
	performance_tick_peak_parts = Vector3i(decision_end - start_usec, contact_end - decision_end, end_usec - contact_end)
	var lane := clampf((ball_y - match_pitch.position.y) / match_pitch.size.y, 0.0, 1.0)
	performance_tick_peak_lane = "banda inferior" if lane >= 0.72 else "banda superior" if lane <= 0.28 else "centro"


func _update_performance_overlay(delta: float) -> void:
	if performance_label == null or not performance_label.visible:
		return
	_sample_performance_motion()
	performance_refresh_seconds -= maxf(delta, 0.0)
	if performance_refresh_seconds > 0.0:
		return
	performance_refresh_seconds = 0.50
	var physics_ms: float = float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	var process_ms: float = float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
	performance_label.text = "FPS %d  ·  Física %.1f ms  ·  Proceso %.1f ms" % [
		Engine.get_frames_per_second(), physics_ms, process_ms
	]
	performance_label.text += "\nCambios %d · Salto selección %.0f px · Paso máx. %.1f px" % [
		performance_motion_switches, performance_motion_last_switch_distance,
		performance_motion_max_step
	]
	performance_label.text += "\nXI paso máx. %.1f (%s) · Saltos >%.0f: %d" % [
		performance_actor_max_step, performance_actor_max_identity if not performance_actor_max_identity.is_empty() else "—",
		PERFORMANCE_ACTOR_LARGE_STEP, performance_actor_large_steps
	]
	performance_label.text += "\nIntervalo máx. %.1f ms · >33,3 ms: %d/%d" % [
		performance_frame_max_ms, performance_frame_slow_count, performance_frame_samples
	]
	performance_label.text += "\nTicks físicos/intervalo: pico %s · máx %d · múltiples %d/%d" % [
		str(performance_frame_peak_physics) if performance_frame_peak_physics >= 0 else "—",
		performance_frame_max_physics, performance_frame_multi_physics, performance_frame_physics_samples
	]
	performance_label.text += "\nContexto pico: %s · Juego %.1f · Saques %.1f · Transición %.1f ms" % [
		performance_frame_peak_phase if not performance_frame_peak_phase.is_empty() else "—",
		performance_frame_open_max_ms, performance_frame_restart_max_ms,
		performance_frame_transition_max_ms
	]
	performance_label.text += "\nPico tick %.1f ms (%s) · IA/entrada %.1f · balón %.1f · 3D/HUD %.1f" % [
		float(performance_tick_peak_usec) / 1000.0,
		performance_tick_peak_lane if not performance_tick_peak_lane.is_empty() else "—",
		float(performance_tick_peak_parts.x) / 1000.0,
		float(performance_tick_peak_parts.y) / 1000.0,
		float(performance_tick_peak_parts.z) / 1000.0
	]

func _create_audio() -> void:
	audio_fx = FootballAudio.new()
	audio_fx.recorded_crowd_enabled = match_team_size == 11
	add_child(audio_fx)

func _create_3d_presentation() -> void:
	presentation_3d = Presenter3D.new()
	add_child(presentation_3d)
	presentation_3d.setup(self)

func _create_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "MatchHud"
	hud.layer = 20
	add_child(hud)

	# Match broadcast overlay: readable without a full-width opaque top bar.
	var score_panel := Panel.new()
	score_panel.name = "ScoreboardPanel"
	score_panel.position = Vector2(16, 12)
	score_panel.size = Vector2(622, 48)
	score_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var score_style := StyleBoxFlat.new()
	score_style.bg_color = Color(0.014, 0.027, 0.048, 0.92)
	score_style.border_color = Color(0.16, 0.49, 0.85, 0.86)
	score_style.set_border_width_all(1)
	score_style.border_width_left = 4
	score_style.corner_radius_top_left = 8
	score_style.corner_radius_top_right = 8
	score_style.corner_radius_bottom_left = 8
	score_style.corner_radius_bottom_right = 8
	score_style.shadow_color = Color(0.0, 0.008, 0.016, 0.48)
	score_style.shadow_size = 6
	score_panel.add_theme_stylebox_override("panel", score_style)
	hud.add_child(score_panel)

	score_label = Label.new()
	score_label.position = Vector2(18, 7)
	score_label.name = "MatchScore"
	score_label.size = Vector2(455, 34)
	score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_label.add_theme_font_size_override("font_size", 24)
	score_label.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	score_panel.add_child(score_label)

	# Separate high-contrast clock inside the always-visible scoreboard.
	# Use actual simulation time, not an invented 90-minute match schedule.
	match_clock_label = Label.new()
	match_clock_label.name = "MatchClock"
	match_clock_label.position = Vector2(477, 5)
	match_clock_label.size = Vector2(132, 38)
	match_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	match_clock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	match_clock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match_clock_label.add_theme_font_size_override("font_size", 24)
	match_clock_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.57))
	var clock_style := StyleBoxFlat.new()
	clock_style.bg_color = Color(0.10, 0.17, 0.24, 0.98)
	clock_style.set_corner_radius_all(5)
	match_clock_label.add_theme_stylebox_override("normal", clock_style)
	score_panel.add_child(match_clock_label)

	pause_menu_button = Button.new()
	pause_menu_button.text = "MENÚ"
	pause_menu_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pause_menu_button.position = Vector2(-164, 12)
	pause_menu_button.size = Vector2(148, 48)
	pause_menu_button.focus_mode = Control.FOCUS_NONE
	pause_menu_button.add_theme_font_size_override("font_size", 18)
	pause_menu_button.add_theme_color_override("font_color", Color(0.93, 0.97, 1.0))
	var menu_style := StyleBoxFlat.new()
	menu_style.bg_color = Color(0.025, 0.044, 0.072, 0.94)
	menu_style.border_color = Color(0.35, 0.58, 0.79, 0.76)
	menu_style.set_border_width_all(1)
	menu_style.corner_radius_top_left = 7
	menu_style.corner_radius_top_right = 7
	menu_style.corner_radius_bottom_left = 7
	menu_style.corner_radius_bottom_right = 7
	pause_menu_button.add_theme_stylebox_override("normal", menu_style)
	var menu_hover := menu_style.duplicate() as StyleBoxFlat
	menu_hover.bg_color = Color(0.075, 0.17, 0.26, 0.96)
	pause_menu_button.add_theme_stylebox_override("hover", menu_hover)
	var menu_pressed := menu_style.duplicate() as StyleBoxFlat
	menu_pressed.bg_color = Color(0.035, 0.13, 0.22, 0.96)
	pause_menu_button.add_theme_stylebox_override("pressed", menu_pressed)
	pause_menu_button.pressed.connect(_toggle_pause_menu)
	hud.add_child(pause_menu_button)

	var controls_panel := Panel.new()
	controls_panel.name = "MatchControlsPanel"
	controls_panel.position = Vector2(16, 66)
	controls_panel.size = Vector2(1248, 29)
	controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var controls_style := StyleBoxFlat.new()
	controls_style.bg_color = Color(0.007, 0.013, 0.024, 0.79)
	controls_style.corner_radius_top_left = 4
	controls_style.corner_radius_top_right = 4
	controls_style.corner_radius_bottom_left = 4
	controls_style.corner_radius_bottom_right = 4
	controls_panel.add_theme_stylebox_override("panel", controls_style)
	hud.add_child(controls_panel)
	# Apply spanning anchors AFTER parenting; otherwise Godot recalculates
	# the width on _ready and breaks the 1280x720 HUD baseline.
	controls_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	controls_panel.offset_left = 16.0
	controls_panel.offset_right = -16.0
	controls_panel.offset_top = 66.0
	controls_panel.offset_bottom = 95.0

	help_label = Label.new()
	help_label.position = Vector2(12, 3)
	help_label.size = Vector2(1224, 24)
	help_label.add_theme_font_size_override("font_size", 13)
	help_label.add_theme_color_override("font_color", Color(0.84, 0.89, 0.96, 0.96))
	controls_panel.add_child(help_label)

	view_label = Label.new()
	view_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	view_label.position = Vector2(-250, 100)
	view_label.size = Vector2(230, 23)
	view_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	view_label.add_theme_font_size_override("font_size", 13)
	view_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	hud.add_child(view_label)

	# Compact broadcast event chyron. The old full-width yellow headline
	# obscured the grandstand whenever a kick-off or penalty was announced.
	goal_label = Label.new()
	goal_label.name = "MatchEventChyron"
	goal_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	goal_label.position = Vector2(-260, 105)
	goal_label.size = Vector2(520, 36)
	goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	goal_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_label.add_theme_font_size_override("font_size", 18)
	goal_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.57))
	var event_style := StyleBoxFlat.new()
	event_style.bg_color = Color(0.012, 0.025, 0.047, 0.91)
	event_style.border_color = Color(0.70, 0.52, 0.25, 0.79)
	event_style.set_border_width_all(1)
	event_style.corner_radius_top_left = 6
	event_style.corner_radius_top_right = 6
	event_style.corner_radius_bottom_left = 6
	event_style.corner_radius_bottom_right = 6
	goal_label.add_theme_stylebox_override("normal", event_style)
	goal_label.visible = false
	hud.add_child(goal_label)

	shot_meter_label = Label.new()
	shot_meter_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	shot_meter_label.position = Vector2(-170, -85)
	shot_meter_label.size = Vector2(340, 24)
	shot_meter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shot_meter_label.text = "POTENCIA DE TIRO"
	shot_meter_label.add_theme_font_size_override("font_size", 13)
	shot_meter_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28, 0.92))
	shot_meter_label.visible = false
	hud.add_child(shot_meter_label)

	shot_meter = ProgressBar.new()
	shot_meter.position = Vector2(470, 662)
	shot_meter.size = Vector2(340, 16)
	shot_meter.min_value = 0.0
	shot_meter.max_value = 1.0
	shot_meter.show_percentage = false
	var meter_bg := StyleBoxFlat.new()
	meter_bg.bg_color = Color(0.01, 0.02, 0.03, 0.82)
	meter_bg.border_color = Color(0.78, 0.64, 0.28, 0.72)
	meter_bg.set_border_width_all(1)
	meter_bg.corner_radius_top_left = 4
	meter_bg.corner_radius_top_right = 4
	meter_bg.corner_radius_bottom_left = 4
	meter_bg.corner_radius_bottom_right = 4
	var meter_fill := StyleBoxFlat.new()
	meter_fill.bg_color = Color(0.96, 0.66, 0.16, 0.96)
	meter_fill.corner_radius_top_left = 3
	meter_fill.corner_radius_top_right = 3
	meter_fill.corner_radius_bottom_left = 3
	meter_fill.corner_radius_bottom_right = 3
	shot_meter.add_theme_stylebox_override("background", meter_bg)
	shot_meter.add_theme_stylebox_override("fill", meter_fill)
	shot_meter.visible = false
	hud.add_child(shot_meter)
	# F3-only performance readout: compact, touch-safe, never shown in
	# baseline screenshots, never disables collisions or changes render scale.
	performance_label = Label.new()
	performance_label.name = "MatchPerformanceOverlay"
	performance_label.visible = false
	performance_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	performance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	performance_label.add_theme_font_size_override("font_size", 14)
	performance_label.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0, 0.96))
	performance_label.add_theme_color_override("font_shadow_color", Color(0.01, 0.02, 0.04, 0.95))
	performance_label.add_theme_constant_override("shadow_offset_x", 1)
	performance_label.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(performance_label)
	performance_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	performance_label.offset_left = -660.0
	performance_label.offset_right = -16.0
	performance_label.offset_top = -186.0
	performance_label.offset_bottom = -12.0
	_create_pause_menu(hud)

func _create_pause_menu(hud: CanvasLayer) -> void:
	pause_overlay = ColorRect.new()
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.color = Color(0.008, 0.012, 0.020, 0.88)
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.visible = false
	hud.add_child(pause_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.add_child(center)
	pause_menu_center = center

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(390.0, 360.0)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var title := Label.new()
	title.text = "CHESS FOOTBALL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)

	var subtitle := Label.new()
	pause_subtitle = subtitle
	subtitle.text = "PARTIDO EN PAUSA · " + quick_difficulty.to_upper()
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", Color(1.0, 0.82, 0.28))
	box.add_child(subtitle)

	pause_possession_label = Label.new()
	pause_possession_label.name = "FinalPossession"
	pause_possession_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_possession_label.add_theme_font_size_override("font_size", 14)
	pause_possession_label.hide()
	box.add_child(pause_possession_label)

	pause_exit_button = _menu_button("SALIR")
	pause_exit_button.pressed.connect(_exit_to_host)
	box.add_child(pause_exit_button)

	var continue_button := _menu_button("CONTINUAR")
	pause_continue_button = continue_button
	continue_button.pressed.connect(_toggle_pause_menu)
	box.add_child(continue_button)

	# Keep two controls in the existing row: the pause panel still fits
	# the constrained landscape phone viewport without vertical scrolling.
	var settings_row := HBoxContainer.new()
	settings_row.add_theme_constant_override("separation", 8)
	box.add_child(settings_row)
	var view_button := _menu_button("CAMBIAR VISTA")
	view_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view_button.pressed.connect(_menu_change_view)
	if match_team_size == 11:
		view_button.tooltip_text = "Broadcast → Táctica → Retro HD → Broadcast"
	settings_row.add_child(view_button)
	pause_sfx_button = _menu_button("SFX: SÍ")
	pause_sfx_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_sfx_button.pressed.connect(_toggle_match_sfx)
	settings_row.add_child(pause_sfx_button)

	var actions_row := HBoxContainer.new()
	actions_row.add_theme_constant_override("separation", 8)
	box.add_child(actions_row)
	var restart_button := _menu_button("REINICIAR")
	restart_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restart_button.pressed.connect(_restart_match)
	actions_row.add_child(restart_button)
	var lineup_button := _menu_button("ALINEACIONES")
	lineup_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lineup_button.pressed.connect(_open_pause_lineups)
	actions_row.add_child(lineup_button)

	var hint := Label.new()
	hint.text = "Vistas: Broadcast / Táctica / Retro HD · ESC" if match_team_size == 11 else "ESC · cerrar menú"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.62))
	box.add_child(hint)

	# A full-height secondary pause screen with scrolling, not extra menu
	# height. The match remains paused while inspecting either lineup.
	pause_lineup_panel = VBoxContainer.new()
	pause_lineup_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_lineup_panel.offset_left = 16.0
	pause_lineup_panel.offset_top = 12.0
	pause_lineup_panel.offset_right = -16.0
	pause_lineup_panel.offset_bottom = -12.0
	pause_lineup_panel.hide()
	pause_overlay.add_child(pause_lineup_panel)
	var toolbar := HBoxContainer.new()
	pause_lineup_panel.add_child(toolbar)
	var back := _menu_button("VOLVER")
	back.pressed.connect(_close_pause_lineups)
	toolbar.add_child(back)
	for team_id in range(2):
		var tab := _menu_button("TU EQUIPO" if team_id == 0 else "RIVAL")
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.toggle_mode = true
		tab.pressed.connect(_show_pause_lineup.bind(team_id))
		pause_lineup_tabs.append(tab)
		toolbar.add_child(tab)
	pause_lineup_heading = Label.new()
	pause_lineup_heading.add_theme_font_size_override("font_size", 18)
	pause_lineup_heading.add_theme_color_override("font_color", Color(1.0, 0.82, 0.28))
	pause_lineup_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pause_lineup_panel.add_child(pause_lineup_heading)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pause_lineup_panel.add_child(scroll)
	pause_lineup_list = VBoxContainer.new()
	pause_lineup_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_lineup_list.add_theme_constant_override("separation", 6)
	scroll.add_child(pause_lineup_list)


func _pause_lineup_rows(team_id: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if team_id not in [0, 1]:
		return rows
	for player: Footballer in teams[team_id]:
		var row := {"name": player.scouting_player_name}
		# The rival UI gets names ONLY: no hidden stat labels, tooltips
		# or values in its presentation model.
		if team_id == 0:
			row["number"] = player.shirt_number
			row["role"] = player.role
			row["controlled"] = player == controlled
			row["sent_off"] = player.sent_off
			row["stats"] = {"VEL": player.scouting_pace, "RES": player.scouting_endurance,
				"TEC": player.scouting_technique, "PAS": player.scouting_passing,
				"TIR": player.scouting_shooting, "ENT": player.scouting_tackling,
				"POR": player.scouting_keeping, "VIS": player.scouting_vision}
		rows.append(row)
	return rows


func _show_pause_lineup(team_id: int) -> void:
	if team_id not in [0, 1]:
		return
	for i in range(pause_lineup_tabs.size()):
		pause_lineup_tabs[i].set_pressed_no_signal(i == team_id)
	pause_lineup_heading.text = ("TU EQUIPO" if team_id == 0 else "RIVAL") + " · %d TITULARES" % teams[team_id].size()
	for child in pause_lineup_list.get_children():
		pause_lineup_list.remove_child(child)
		child.queue_free()
	for row in _pause_lineup_rows(team_id):
		var name_label := Label.new()
		name_label.add_theme_font_size_override("font_size", 20)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.text = String(row["name"])
		if team_id == 0:
			var role_names := {"keeper": "POR", "defender": "DEF", "midfielder": "MED", "wing": "EXT", "forward": "DEL"}
			name_label.text = "%d · %s · %s%s" % [row["number"], row["name"], role_names.get(row["role"], row["role"]), " · CONTROLADO" if row["controlled"] else ""]
			if row["sent_off"]:
				name_label.text += " · EXPULSADO"
		pause_lineup_list.add_child(name_label)
		if team_id == 0:
			var stats_label := Label.new()
			stats_label.add_theme_font_size_override("font_size", 16)
			stats_label.add_theme_color_override("font_color", Color(0.72, 0.83, 0.92))
			stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var parts := PackedStringArray()
			for stat in row["stats"]:
				parts.append("%s %d" % [stat, row["stats"][stat]])
			stats_label.text = "   ".join(parts)
			pause_lineup_list.add_child(stats_label)
		pause_lineup_list.add_child(HSeparator.new())


func _open_pause_lineups() -> void:
	pause_menu_center.hide()
	pause_overlay.color = Color(0.025, 0.044, 0.067, 1.0)
	pause_lineup_panel.show()
	_show_pause_lineup(0)


func _close_pause_lineups() -> void:
	pause_lineup_panel.hide()
	pause_overlay.color = Color(0.008, 0.012, 0.020, 0.88)
	pause_menu_center.show()
	pause_exit_button.grab_focus()


func _menu_button(text_value: String) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(0.0, 52.0)
	button.add_theme_font_size_override("font_size", 18)
	return button

func _toggle_pause_menu() -> void:
	if pause_menu_open and pause_lineup_panel != null and pause_lineup_panel.visible:
		_close_pause_lineups()
		return
	if match_finished:
		return
	if halftime_active:
		_resume_second_half()
		return
	pause_menu_open = not pause_menu_open
	pause_overlay.visible = pause_menu_open
	if audio_fx != null:
		audio_fx.set_match_paused(pause_menu_open)
	if pause_menu_open:
		pause_exit_button.grab_focus()
	else:
		pause_exit_button.release_focus()

func _toggle_match_sfx() -> void:
	if audio_fx == null:
		return
	audio_fx.set_sfx_enabled(not audio_fx.sfx_enabled)
	pause_sfx_button.text = "SFX: SÍ" if audio_fx.sfx_enabled else "SFX: NO"

func _menu_change_view() -> void:
	# Touch-friendly cycle using the existing pause-menu control. Preserve
	# V's two-view toggle and B's opt-in behavior for keyboard players.
	if match_team_size == 11:
		if camera_mode == CAMERA_MODE_TACTICAL:
			retro_hd_camera = true
			camera_mode = CAMERA_MODE_BROADCAST
		elif retro_hd_camera:
			retro_hd_camera = false
			camera_mode = CAMERA_MODE_BROADCAST
		else:
			camera_mode = CAMERA_MODE_TACTICAL
		camera_hint_seconds = 4.5
	else:
		_toggle_camera_mode()
	if not halftime_active:
		_toggle_pause_menu()

func _cancel_committed_slides() -> void:
	for team in teams:
		for player: Footballer in team:
			player.cancel_xi_slide()


func _freeze_match_interval() -> void:
	ai_xi_vision_run_memory.clear()
	_reset_xi_throw()
	_cancel_committed_slides()
	_cancel_shot_charge()
	_cancel_pass_charge()
	set_piece_active = false
	set_piece_player = null
	set_piece_touch_target = null
	kickoff_active = false
	goal_restart_active = false
	pending_tackle_player = null
	for team in teams:
		for player in team:
			player.velocity = Vector2.ZERO
	ball.velocity = Vector2.ZERO
	ball.vertical_velocity = 0.0
	action_feedback_seconds = 0.0
	pause_menu_open = true
	pause_overlay.show()
	if audio_fx != null:
		audio_fx.play_whistle()
		audio_fx.set_match_paused(true)


func _begin_halftime() -> void:
	if halftime_active or match_finished or match_half != 1:
		return
	halftime_active = true
	_freeze_match_interval()
	last_goal_text = "DESCANSO"
	pause_continue_button.text = "SEGUNDA PARTE"
	pause_subtitle.text = "DESCANSO · FC Matthias %d - %d Real Enroque" % [score[0], score[1]]
	pause_continue_button.grab_focus()
	_update_3d_presentation(0.0)
	_refresh_hud()


func _resume_second_half() -> void:
	if not halftime_active or match_finished:
		return
	halftime_active = false
	match_half = 2
	pause_continue_button.text = "CONTINUAR"
	pause_subtitle.text = "PARTIDO EN PAUSA · " + quick_difficulty.to_upper()
	_prepare_kickoff(1 - opening_kickoff_team, false)
	_toggle_pause_menu()
	_refresh_hud()


func _finish_match() -> void:
	if match_finished:
		return
	match_finished = true
	_freeze_match_interval()
	last_goal_text = "FINAL DEL PARTIDO"
	pause_continue_button.disabled = true
	pause_subtitle.text = "FINAL · FC Matthias %d - %d Real Enroque" % [score[0], score[1]]
	pause_exit_button.grab_focus()
	_update_3d_presentation(0.0)
	_refresh_hud()


func _restart_match() -> void:
	match_finished = false
	halftime_active = false
	match_half = 1
	pause_continue_button.text = "CONTINUAR"
	pause_continue_button.disabled = false
	pause_subtitle.text = "PARTIDO EN PAUSA · " + quick_difficulty.to_upper()
	match_started_at = match_seconds
	possession_seconds_by_team = [0.0, 0.0]
	open_play_loose_seconds = 0.0
	score = [0, 0]
	last_goal_text = ""
	ball.reset_shot_statistics()
	_reset_ai_adaptation()
	opening_kickoff_team = randi_range(0, 1)
	_prepare_kickoff(opening_kickoff_team, true)
	_refresh_hud()
	_toggle_pause_menu()

func _exit_to_host() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.parent.postMessage({source:'chess-football-godot', type:'exit'}, '*');")
		return
	get_tree().quit()

func _restart_help_text(touch: bool = false) -> String:
	var help_text := ""
	if match_finished:
		help_text = "FINAL · reinicia o sal del partido"
	elif halftime_active:
		help_text = "DESCANSO · continúa para empezar la segunda parte"
	elif human_set_piece_available():
		help_text = ("%s · TOCA un compañero para sacar" % set_piece_kind) if touch else ("%s · WASD/Flechas orienta · ESPACIO saca · en móvil toca compañero" % set_piece_kind)
	elif set_piece_active and match_team_size == 11 and set_piece_kind == "SAQUE DE BANDA" and not xi_throw_phase.is_empty():
		# The authoritative throw sequence owns input availability.
		# Never advertise dribbling, shooting or another throw mid-action.
		var throw_label := "SAQUE DE BANDA" if set_piece_team_id == 0 else "SAQUE DE BANDA RIVAL"
		match xi_throw_phase:
			"collect":
				help_text = throw_label + " · buscando el balón"
			"pickup":
				help_text = throw_label + " · recogiendo el balón"
			"carry":
				help_text = throw_label + " · volviendo a la línea"
			"windup":
				help_text = throw_label + " · lanzando"
			_:
				help_text = throw_label + " · espera la reanudación"
	elif set_piece_active and set_piece_kind == "PENALTI":
		if set_piece_team_id == 0:
			help_text = "PENALTI · toca y arrastra en portería para tirar" if touch else "PENALTI · W/S apunta · mantén Enter para cargar y suelta para tirar"
		else:
			help_text = "PENALTI RIVAL · mueve al portero con joystick" if touch else "PENALTI RIVAL · W/S mueve al portero antes del disparo"
	elif set_piece_active and match_team_size == 11:
		# Dead-ball countdowns have no open-play input. Preserve the
		# explicit human-ready and penalty controls above.
		var restart_label := set_piece_kind if set_piece_team_id == 0 else set_piece_kind + " RIVAL"
		help_text = restart_label + " · espera la reanudación"
	return help_text


# State-aware instructions: never announce an attack action while the rival
# holds the ball. The 5v5 historical test fixture retains its old strip.
func contextual_help_text(touch: bool = false) -> String:
	if match_team_size != 11:
		return "WASD/Flechas · Shift sprint · Space pase · Enter tiro · E regate/entrada · Shift+E segada · Q/Tab jugador cercano · V vista · ESC menú"
	var restart_help := _restart_help_text(touch)
	if not restart_help.is_empty():
		return restart_help
	if kickoff_active or goal_restart_active:
		return "REANUDACIÓN · espera al saque" if touch else "REANUDACIÓN · espera al saque · V vista · ESC menú"
	if controlled != null and controlled.role == "keeper":
		if controlled.keeper_dive_recovery_active():
			return "PORTERO · recuperándose de la parada"
		if ball != null and ball.carrier == controlled:
			if not touch and pass_charging and pass_directional_charge:
				return "PORTERO · WASD apunta · suelta Space para pasar"
			return "PORTERO · joystick mueve · compañero: pase · portería: despeje" if touch else "PORTERO · WASD mueve · Space pase · Enter despeja · Q/Tab cambia"
		return "PORTERO · joystick mueve · toca compañero para cambiar" if touch else "PORTERO · WASD mueve · Q/Tab vuelve al campo"
	if ball == null or ball.carrier == null:
		if not touch and xi_one_two_armed:
			return "PARED PEDIDA · corre al hueco · la devolución puede ser interceptada"
		if not touch and _one_two_can_request():
			return "PASE EN VUELO · pulsa Space otra vez para pedir pared"
		return "BALÓN SUELTO · joystick persigue · toca compañero para cambiar" if touch else "BALÓN SUELTO · WASD persigue · Shift sprint · Q/Tab cambia · K portero"
	if ball.carrier == controlled:
		# Show the next deliberate input while the actual E gesture remains
		# relevant. No promise that the lane is safe or the defender fooled.
		if not touch and pass_charging and pass_directional_charge:
			return "PASE · WASD apunta al compañero · suelta Space para pasar"
		if (
			not touch and action_feedback_seconds > 0.0
			and action_feedback_text in ["AMAGO", "RECORTE"]
		):
			return "REGATE · orienta la salida con WASD · Space para pasar"
		return (
			"ATACAS · compañero: pase · portería: tiro · césped libre: regate"
			if touch else
			"ATACAS · Space pase · Enter tiro (Shift potente / Ctrl raso / C vaselina / X colocado) · E quieto: amago · E en marcha: recorte · F toque largo"
		)
	if ball.carrier.team_id == 0:
		return "ATACAMOS · toca un compañero para controlarlo" if touch else "ATACAMOS · Q/Tab cambia · K portero · WASD mueve · Shift sprint"
	return (
		"DEFIENDES · rival: entrada · mantén para segada · compañero: cambia"
		if touch else
		"DEFIENDES · E entrada · Shift+E segada · Q/Tab cambia · K portero"
	)

func _show_action_feedback(cue: String) -> void:
	if match_team_size != 11:
		return
	action_feedback_text = cue
	action_feedback_seconds = 0.70

# Single, read-only source of truth for the live XI charging recipient.
# Both the caption and the 3D foot ring must indicate the SAME actor the
# normal release would target. Never hint at a receiver outside the legal aim
# cone or during a restart, paused game, lost ball or touch-target pass.
func _xi_pass_charge_receiver() -> Footballer:
	if (
		match_team_size != 11 or not pass_charging
		or not pass_directional_charge or pause_menu_open
		or kickoff_active or goal_restart_active or set_piece_active
		or controlled == null or ball == null or ball.carrier != controlled
		or controlled.team_id != 0
	):
		return null
	var target: Footballer = pass_target
	if (
		target == null or not is_instance_valid(target)
		or target.sent_off or target == controlled
		or target.xi_collision_down_seconds > 0.0
		or target.team_id != controlled.team_id
	):
		return null
	var to_target: Vector2 = target.global_position - _xi_directional_pass_origin(controlled)
	if (
		to_target.length_squared() < 0.001
		or pass_aim_direction.normalized().dot(to_target.normalized())
			< PASS_MIN_TARGET_ALIGNMENT
	):
		return null
	return target


# The charge meter communicates the ACTUAL currently selected recipient.
# It never predicts that a pass is safe, or awards an imaginary completion.
func _xi_pass_charge_label() -> String:
	var profile: String = _pass_profile_name(_pass_charge_ratio())
	if match_team_size != 11 or not pass_directional_charge:
		return profile
	var target: Footballer = _xi_pass_charge_receiver()
	if target == null:
		return profile + " · LIBRE"
	var receiver_name: String = target.scouting_player_name.strip_edges()
	return profile + " · " + (
		receiver_name.left(18) if not receiver_name.is_empty() else "COMPAÑERO"
	)

func elapsed_match_seconds() -> float:
	return maxf(0.0, match_seconds - match_started_at)

# Display only. Never feed this scaled time into AI, movement or cooldowns.
func football_clock_seconds() -> float:
	var elapsed := elapsed_match_seconds()
	if match_team_size != 11 or match_duration_seconds <= 0.0:
		return elapsed
	if match_finished:
		return FOOTBALL_REGULATION_SECONDS
	if halftime_active:
		return FOOTBALL_REGULATION_SECONDS * 0.5
	return clampf(elapsed / match_duration_seconds, 0.0, 1.0) * FOOTBALL_REGULATION_SECONDS


static func format_match_clock(seconds: float) -> String:
	# Presentation only: show completed football minutes, not ticking seconds.
	return "%d′" % floori(maxf(0.0, seconds) / 60.0)

func _record_open_play_possession(delta: float) -> void:
	if match_team_size != 11 or delta <= 0.0:
		return
	if ball.carrier == null:
		open_play_loose_seconds += delta
	else:
		var team_id: int = ball.carrier.team_id
		if team_id in [0, 1]:
			possession_seconds_by_team[team_id] += delta


func final_possession_text() -> String:
	var controlled_seconds := possession_seconds_by_team[0] + possession_seconds_by_team[1]
	if controlled_seconds <= 0.0:
		return "Posesión controlada · sin datos"
	var home_percent := clampi(roundi(100.0 * possession_seconds_by_team[0] / controlled_seconds), 0, 100)
	return "Posesión controlada · %d%% - %d%%" % [home_percent, 100 - home_percent]


func _refresh_hud() -> void:
	if pause_possession_label != null:
		var possession_visible := match_finished and match_team_size == 11
		if pause_possession_label.visible != possession_visible:
			pause_possession_label.visible = possession_visible
		if possession_visible:
			var possession_text := final_possession_text()
			if pause_possession_label.text != possession_text:
				pause_possession_label.text = possession_text
	var score_text := "FC Matthias %d - %d Real Enroque" % [score[0], score[1]]
	if score_label.text != score_text:
		score_label.text = score_text
	var clock_text := format_match_clock(football_clock_seconds())
	if match_clock_label.text != clock_text:
		match_clock_label.text = clock_text
	var help_text := contextual_help_text() if match_team_size == 11 else _restart_help_text()
	if help_text.is_empty():
		help_text = contextual_help_text()
	if help_label.text != help_text:
		help_label.text = help_text
	var charge_visible := shot_charging or pass_charging
	# These Controls are presentation only. Avoid repeated property writes
	# during every 60 Hz tick; charge remains responsive on every change.
	var charge_ratio := 0.0
	if charge_visible:
		charge_ratio = _pass_charge_ratio() if pass_charging else _shot_charge_ratio()
	if shot_meter != null:
		if shot_meter.visible != charge_visible:
			shot_meter.visible = charge_visible
		if shot_meter.value != charge_ratio:
			shot_meter.value = charge_ratio
	if shot_meter_label != null:
		if shot_meter_label.visible != charge_visible:
			shot_meter_label.visible = charge_visible
		var charge_text := "POTENCIA"
		if pass_charging:
			charge_text = _xi_pass_charge_label()
		elif shot_charging:
			charge_text = _xi_shot_style_label(charge_ratio)
		if shot_meter_label.text != charge_text:
			shot_meter_label.text = charge_text
	var view_text := ""
	if action_feedback_seconds > 0.0 and last_goal_text.is_empty():
		view_text = action_feedback_text
	elif camera_hint_seconds > 0.0:
		if camera_mode == CAMERA_MODE_BROADCAST:
			view_text = "VISTA · RETRO HD" if retro_hd_camera else "VISTA · BROADCAST 3D"
		else:
			view_text = "VISTA · TÁCTICA AÉREA"
	if view_label.text != view_text:
		view_label.text = view_text
	if goal_label.text != last_goal_text:
		goal_label.text = last_goal_text
	var goal_visible := not last_goal_text.is_empty()
	if goal_label.visible != goal_visible:
		goal_label.visible = goal_visible

# Never move the player for them after an intentional button press. This
# tiny continuation uses ordinary human movement/stamina (not AI buffs)
# and stops upon tackle range, timeout, a manual movement/Q/E/F input,
# loss or TRANSFER of the original ball-carrier, or a changed selected actor.
func _xi_human_handoff_chase_direction(input_direction: Vector2) -> Vector2:
	if xi_human_handoff_chase_actor == null:
		return input_direction
	if (
		match_team_size != 11
		or controlled != xi_human_handoff_chase_actor
		or controlled.sent_off or controlled.xi_collision_down_seconds > 0.0
		or match_seconds >= xi_human_handoff_chase_until
		or ball.carrier != xi_human_handoff_chase_owner
		or ball.carrier == null or ball.carrier.team_id != 1
		or input_direction.length_squared() > 0.01
		or Input.is_action_just_pressed("change_player")
		or Input.is_action_just_pressed("tackle")
		or Input.is_action_just_pressed("special_move")
	):
		xi_human_handoff_chase_actor = null
		xi_human_handoff_chase_owner = null
		return input_direction
	var to_owner: Vector2 = ball.carrier.global_position - controlled.global_position
	if to_owner.length() <= AI_XI_HUMAN_HANDOFF_CHASE_STOP_RADIUS:
		xi_human_handoff_chase_actor = null
		xi_human_handoff_chase_owner = null
		return input_direction
	return to_owner.normalized()


func _xi_pass_handoff_direction(input_direction: Vector2) -> Vector2:
	if xi_pass_handoff_actor == null:
		return input_direction
	if (
		match_team_size != 11 or controlled != xi_pass_handoff_actor
		or controlled.sent_off or controlled.xi_collision_down_seconds > 0.0
		or match_seconds >= xi_pass_handoff_until or ball.carrier != null
		or ball.airborne() or kickoff_active or goal_restart_active or set_piece_active
		or input_direction.length_squared() > 0.01
		or Input.is_action_just_pressed("change_player")
		or Input.is_action_just_pressed("tackle")
		or Input.is_action_just_pressed("special_move")
		or Input.is_action_pressed("pass_ball") or Input.is_action_pressed("shoot_ball")
	):
		xi_pass_handoff_actor = null
		return input_direction
	var target: Vector2 = ChessFootballMath.clamp_to_pitch(
		ball.global_position + ball.velocity * PASS_RECEIVER_LEAD_SECONDS, match_pitch
	)
	return controlled.global_position.direction_to(target)


func _handle_human(delta: float) -> void:
	if Input.is_action_just_pressed("toggle_view"):
		_toggle_camera_mode()
	# Keep deliberate K/touch selection persistent. A keeper selected by
	# possession hands control back after distribution, as in legacy 5v5.
	_restore_outfield_control_after_keeper_release()
	if match_team_size == 11 and Input.is_action_just_pressed("select_keeper"):
		for teammate: Footballer in teams[0]:
			if teammate.role != "keeper" or teammate.sent_off:
				continue
			_cancel_shot_charge()
			_cancel_pass_charge()
			_clear_one_two()
			_clear_xi_human_tackle_buffer()
			_select_player(teammate, true)
			if controlled == teammate:
				_show_action_feedback("CONTROL DEL PORTERO")
			break
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var chase_direction: Vector2 = _xi_human_handoff_chase_direction(direction)
	chase_direction = _xi_pass_handoff_direction(chase_direction)
	chase_direction = _xi_one_two_run_direction(chase_direction)
	var finishing_handoff: bool = (
		xi_human_handoff_chase_actor == controlled or xi_pass_handoff_actor == controlled
	)
	# Keep the existing runner's real sprint momentum only during the short
	# handoff, and stop as soon as the player supplies their own direction.
	controlled.move_human(
		delta, chase_direction,
		Input.is_action_pressed("sprint") or (finishing_handoff and controlled.last_sprinting)
	)

	if ball.carrier != controlled:
		_cancel_shot_charge()
		_cancel_pass_charge()

	if Input.is_action_just_pressed("change_player"):
		# Q (and legacy Tab) immediately chooses the nearest eligible
		# outfielder while defending, overriding delayed automatic handoffs.
		pending_human_pass_receiver = null
		_cancel_shot_charge()
		_cancel_pass_charge()
		_clear_one_two()
		_clear_xi_human_tackle_buffer()
		var previous_controlled: Footballer = controlled
		_select_player(_best_switch_candidate())
		if match_team_size == 11:
			xi_human_auto_switch_block_until = match_seconds + AI_XI_HUMAN_MANUAL_SWITCH_GRACE
		if controlled != previous_controlled:
			_show_action_feedback("CAMBIO DE JUGADOR")
	# F is a deliberate XI special action, independent of Shift (sprint).
	# If E and F land together, the explicit special takes priority.
	if match_team_size == 11 and Input.is_action_just_pressed("special_move"):
		_handle_contextual_special(direction)
	elif Input.is_action_just_pressed("tackle"):
		_handle_contextual_e(direction, Input.is_action_pressed("sprint"))
	var pass_pressed := Input.is_action_pressed("pass_ball")
	if pass_pressed and not desktop_pass_input_active:
		desktop_pass_input_active = true
		if ball.carrier == controlled:
			_begin_directional_pass_charge(direction)
		else:
			_try_arm_one_two()
	elif not pass_pressed and desktop_pass_input_active:
		desktop_pass_input_active = false
		if pass_charging and pass_directional_charge:
			_release_charged_pass()

	if Input.is_action_just_pressed("shoot_ball") and ball.carrier == controlled:
		_cancel_pass_charge()
		_begin_desktop_shot_charge(direction.y)
	if shot_charging:
		shot_charge_seconds = minf(SHOT_CHARGE_SECONDS, shot_charge_seconds + delta)
		if absf(direction.y) > 0.18:
			shot_aim_y_input = clampf(direction.y, -1.0, 1.0)
		if Input.is_action_just_released("shoot_ball"):
			_release_charged_shot()

	if pass_charging:
		if ball.carrier != controlled:
			_cancel_pass_charge()
		else:
			if pass_directional_charge and direction.length_squared() > 0.0324:
				pass_aim_direction = direction.normalized()
				pass_target = _best_directional_pass_target(
					controlled, direction, _pass_charge_ratio(), pass_target
				)
			if (
				pass_target != null
				and (not is_instance_valid(pass_target) or pass_target.sent_off)
			):
				pass_target = null
			pass_charge_seconds = minf(PASS_CHARGE_SECONDS, pass_charge_seconds + delta)

func _begin_shot_charge(initial_aim_y: float = 0.0, style: String = "auto") -> void:
	if controlled != null and controlled.keeper_dive_recovery_active():
		return
	_cancel_pass_charge()
	xi_shot_style = style if match_team_size == 11 and not set_piece_active and style in ["ground", "chip", "power", "finesse"] else "auto"
	shot_charging = true
	shot_charge_seconds = 0.0
	shot_aim_y_input = clampf(initial_aim_y, -1.0, 1.0)

func _cancel_shot_charge() -> void:
	xi_shot_style = "auto"
	shot_charging = false
	shot_charge_seconds = 0.0
	shot_aim_y_input = 0.0

func _shot_charge_ratio() -> float:
	if not shot_charging:
		return 0.0
	return clampf(shot_charge_seconds / SHOT_CHARGE_SECONDS, 0.0, 1.0)

func _shot_power_from_ratio(ratio: float) -> float:
	var shaped := pow(clampf(ratio, 0.0, 1.0), 1.25)
	return lerpf(SHOT_MIN_POWER, SHOT_MAX_POWER, shaped)

func _shot_lift_from_ratio(ratio: float) -> float:
	var r := clampf(ratio, 0.0, 1.0)
	if r < SHOT_DRIVE_MAX_RATIO:
		return lerpf(SHOT_DRIVE_MIN_LIFT, SHOT_DRIVE_MAX_LIFT, r / SHOT_DRIVE_MAX_RATIO)
	if r < SHOT_BLAST_MIN_RATIO:
		var normal_ratio := (r - SHOT_DRIVE_MAX_RATIO) / (SHOT_BLAST_MIN_RATIO - SHOT_DRIVE_MAX_RATIO)
		return lerpf(SHOT_NORMAL_MIN_LIFT, SHOT_NORMAL_MAX_LIFT, normal_ratio)
	var blast_ratio := (r - SHOT_BLAST_MIN_RATIO) / (1.0 - SHOT_BLAST_MIN_RATIO)
	return lerpf(SHOT_BLAST_MIN_LIFT, SHOT_BLAST_MAX_LIFT, blast_ratio)

func _shot_profile_name(ratio: float) -> String:
	var r := clampf(ratio, 0.0, 1.0)
	if r < SHOT_DRIVE_MAX_RATIO:
		return "TIRO RASO"
	if r < SHOT_BLAST_MIN_RATIO:
		return "TIRO"
	return "PEPINAZO"

# Explicit shot technique is independent of the existing charge curve.
# The default and all five-a-side/penalty mechanics remain unchanged.
# Capture the modifier when Enter starts charging, not when it is released.
# A player may let go of Shift while aiming without changing the technique.
func _begin_desktop_shot_charge(initial_aim_y: float) -> void:
	var style := "auto"
	if match_team_size == 11 and not set_piece_active and controlled != null and controlled.role != "keeper":
		# Explicit finesse takes priority, then loft, ground and power.
		if Input.is_action_pressed("shot_finesse_modifier"):
			style = "finesse"
		elif Input.is_action_pressed("shot_chip_modifier"):
			style = "chip"
		elif Input.is_action_pressed("shot_ground_modifier"):
			style = "ground"
		elif Input.is_action_pressed("sprint"):
			style = "power"
	_begin_shot_charge(initial_aim_y, style)


func _xi_shot_style_label(ratio: float) -> String:
	if match_team_size == 11 and not set_piece_active:
		if xi_shot_style == "ground":
			return "RASO"
		if xi_shot_style == "chip":
			return "VASELINA"
		if xi_shot_style == "power":
			return "PEPINAZO DIRECTO"
		if xi_shot_style == "finesse":
			return "TIRO COLOCADO"
	return _shot_profile_name(ratio)


func _xi_shot_parameters(style: String, ratio: float) -> Vector2:
	var r := clampf(ratio, 0.0, 1.0)
	var power := _shot_power_from_ratio(r)
	var lift := _shot_lift_from_ratio(r)
	if match_team_size == 11:
		if style == "ground":
			lift = 0.0
		elif style == "chip":
			power = lerpf(400.0, 780.0, r)
			lift = lerpf(350.0, 590.0, r)
		elif style == "power":
			power = lerpf(1050.0, SHOT_MAX_POWER, r)
			lift = lerpf(80.0, 140.0, r)
		elif style == "finesse":
			power = lerpf(650.0, 950.0, r)
			lift = lerpf(230.0, 390.0, r)
	return Vector2(power, lift)


func _begin_pass_charge(target: Footballer) -> bool:
	if controlled != null and controlled.keeper_dive_recovery_active():
		return false
	if (
		target == null
		or target.sent_off
		or (match_team_size == 11 and target.xi_collision_down_seconds > 0.0)
		or target.team_id != 0
		or target == controlled
		or controlled == null
		or ball.carrier != controlled
	):
		return false
	_cancel_shot_charge()
	pass_charging = true
	pass_charge_seconds = 0.0
	pass_target = target
	pass_aim_direction = (target.global_position - controlled.global_position).normalized()
	pass_directional_charge = false
	pass_select_receiver_on_release = true
	return true

func _begin_directional_pass_charge(input_direction: Vector2) -> bool:
	if controlled == null or ball.carrier != controlled or controlled.keeper_dive_recovery_active():
		return false
	_cancel_shot_charge()
	var wanted := input_direction
	if wanted.length_squared() < 0.001:
		wanted = Vector2.RIGHT if controlled.team_id == 0 else Vector2.LEFT
	pass_charging = true
	pass_charge_seconds = 0.0
	pass_aim_direction = wanted.normalized()
	pass_target = _best_directional_pass_target(controlled, pass_aim_direction, 0.0)
	pass_directional_charge = true
	pass_select_receiver_on_release = false
	return true

func _cancel_pass_charge() -> void:
	pass_charging = false
	pass_charge_seconds = 0.0
	pass_target = null
	pass_aim_direction = Vector2.RIGHT
	pass_directional_charge = false
	pass_select_receiver_on_release = true

func _clear_one_two() -> void:
	xi_one_two_passer = null
	xi_one_two_receiver = null
	xi_one_two_request_until = 0.0
	xi_one_two_finish_until = 0.0
	xi_one_two_armed = false
	xi_one_two_run_until = 0.0
	xi_one_two_run_target = Vector2.ZERO


func _one_two_actors_available() -> bool:
	return (
		is_instance_valid(xi_one_two_passer)
		and is_instance_valid(xi_one_two_receiver)
		and xi_one_two_passer != xi_one_two_receiver
		and xi_one_two_passer.team_id == 0 and xi_one_two_receiver.team_id == 0
		and not xi_one_two_passer.sent_off and not xi_one_two_receiver.sent_off
		and xi_one_two_passer.xi_collision_down_seconds <= 0.0
		and xi_one_two_receiver.xi_collision_down_seconds <= 0.0
	)


func _expire_one_two_if_invalid() -> void:
	if xi_one_two_passer != null and (
		match_team_size != 11 or not _one_two_actors_available()
		or controlled != xi_one_two_passer
		or match_seconds > xi_one_two_finish_until
		or kickoff_active or goal_restart_active or set_piece_active
		or (ball.carrier != null and ball.carrier != xi_one_two_receiver)
	):
		_clear_one_two()


func _one_two_can_request() -> bool:
	return (
		match_team_size == 11
		and not xi_one_two_armed
		and _one_two_actors_available()
		and controlled == xi_one_two_passer
		and xi_one_two_passer.role != "keeper"
		and ball != null and ball.carrier == null
		and not kickoff_active and not goal_restart_active and not set_piece_active
		and match_seconds <= xi_one_two_request_until
	)


func _try_arm_one_two() -> bool:
	if not _one_two_can_request():
		return false
	xi_one_two_armed = true
	# Plan a bounded forward diagonal from real positions. If neither
	# diagonal is a viable return lane, do not invent a safe run.
	var origin: Vector2 = xi_one_two_receiver.global_position
	var start: Vector2 = xi_one_two_passer.global_position
	var best_gap: float = -1.0
	for side: float in [-1.0, 1.0]:
		var candidate: Vector2 = ChessFootballMath.clamp_to_pitch(
			start + Vector2(XI_ONE_TWO_RUN_FORWARD, side * XI_ONE_TWO_RUN_WIDTH),
			match_pitch
		)
		if candidate.x - start.x < 40.0 or candidate.distance_to(origin) < 100.0:
			continue
		var gap: float = _ai_xi_human_lane_clearance_from(origin, candidate, true)
		if gap >= AI_XI_HUMAN_LANE_SAFE and gap > best_gap:
			best_gap = gap
			xi_one_two_run_target = candidate
	if best_gap >= 0.0:
		xi_one_two_run_until = match_seconds + XI_ONE_TWO_RUN_SECONDS
	_show_action_feedback("PARED PEDIDA")
	return true


func _xi_one_two_run_direction(input_direction: Vector2) -> Vector2:
	if xi_one_two_run_until <= 0.0:
		return input_direction
	if (
		not xi_one_two_armed or controlled != xi_one_two_passer
		or controlled == null or controlled.sent_off
		or controlled.xi_collision_down_seconds > 0.0
		or not is_instance_valid(xi_one_two_receiver)
		or xi_one_two_receiver.sent_off or xi_one_two_receiver.xi_collision_down_seconds > 0.0
		or match_seconds >= xi_one_two_run_until or ball.carrier != null
		or kickoff_active or goal_restart_active or set_piece_active
		or input_direction.length_squared() > 0.01
		or Input.is_action_just_pressed("change_player")
		or Input.is_action_just_pressed("tackle")
		or Input.is_action_just_pressed("special_move")
		or Input.is_action_pressed("shoot_ball")
	):
		xi_one_two_run_until = 0.0
		return input_direction
	if controlled.global_position.distance_to(xi_one_two_run_target) <= 12.0:
		xi_one_two_run_until = 0.0
		return input_direction
	# Stop assistance if the planned corridor becomes genuinely blocked.
	if _ai_xi_human_lane_clearance_from(
		xi_one_two_receiver.global_position, xi_one_two_run_target, true
	) < AI_XI_HUMAN_LANE_HOLD:
		xi_one_two_run_until = 0.0
		return input_direction
	return controlled.global_position.direction_to(xi_one_two_run_target)


func _maybe_complete_one_two(receiver: Footballer) -> bool:
	# Only a real first touch by the intended teammate triggers a return.
	# Interceptions, changed control, invalid players, dead balls, or a
	# failed pickup all retain the original physical possession rules.
	var passer: Footballer = xi_one_two_passer
	var valid := (
		xi_one_two_armed
		and match_team_size == 11
		and _one_two_actors_available()
		and receiver == xi_one_two_receiver
		and controlled == passer
		and ball.carrier == receiver
		and not kickoff_active and not goal_restart_active and not set_piece_active
		and match_seconds <= xi_one_two_finish_until
		and passer.global_position.distance_to(receiver.global_position)
			<= XI_ONE_TWO_RETURN_MAX_DISTANCE
	)
	if not valid:
		_clear_one_two()
		return false
	var return_point: Vector2 = _human_pass_aim_point(
		receiver, passer, XI_ONE_TWO_RETURN_POWER
	)
	# A first-touch return starts at the actual contact, not the torso.
	var direction: Vector2 = return_point - ball.global_position
	if direction.length_squared() < 1.0:
		_clear_one_two()
		return false
	_clear_one_two()
	receiver.play_action("pass", 0.58)
	if audio_fx != null:
		audio_fx.play_pass()
	# A second ordinary, interceptable ground pass; no instant possession,
	# fake catch, teleport, extra speed, or changes to the other team's AI.
	ball.release(direction, XI_ONE_TWO_RETURN_POWER * receiver.pass_power_multiplier())
	pending_human_pass_receiver = passer
	_show_action_feedback("PARED")
	return true


func _pass_charge_ratio() -> float:
	if not pass_charging:
		return 0.0
	return clampf(pass_charge_seconds / PASS_CHARGE_SECONDS, 0.0, 1.0)

func _pass_power_from_ratio(ratio: float) -> float:
	var shaped := pow(clampf(ratio, 0.0, 1.0), 1.15)
	return lerpf(PASS_MIN_POWER, PASS_MAX_POWER, shaped)

func _pass_profile_name(ratio: float) -> String:
	var r := clampf(ratio, 0.0, 1.0)
	if r < PASS_SHORT_MAX_RATIO:
		return "PASE CORTO"
	if r < PASS_LONG_MIN_RATIO:
		return "PASE"
	return "PASE LARGO"

func _release_charged_pass() -> bool:
	if not pass_charging:
		return false
	var passer := controlled
	var target := pass_target
	var aim_direction := pass_aim_direction
	var select_receiver := pass_select_receiver_on_release
	var directional := pass_directional_charge
	var ratio := _pass_charge_ratio()
	var power := _pass_power_from_ratio(ratio)
	_cancel_pass_charge()
	if passer == null or ball.carrier != passer or passer.keeper_dive_recovery_active():
		return false
	_clear_one_two()
	var release_direction := aim_direction
	var valid_target := (
		target != null
		and is_instance_valid(target)
		and not target.sent_off
		and (match_team_size != 11 or target.xi_collision_down_seconds <= 0.0)
		and target.team_id == passer.team_id
		and target != passer
	)
	# A directional Space pass obeys the input even if a teammate crosses
	# behind the passer during the charge; direct touch-target passes are unchanged.
	if valid_target and directional:
		var offset: Vector2 = target.global_position - _xi_directional_pass_origin(passer)
		valid_target = (
			(match_team_size != 11 or target.xi_collision_down_seconds <= 0.0)
			and offset.length_squared() > 0.001
			and aim_direction.normalized().dot(offset.normalized()) >= PASS_MIN_TARGET_ALIGNMENT
		)
	if valid_target:
		var origin: Vector2 = ball.global_position if match_team_size == 11 else passer.global_position
		release_direction = _human_pass_aim_point(passer, target, power) - origin
		# Forecasting a run may not override the player's directional intent.
		# Use the real ball contact for both predicted and direct rays.
		if match_team_size == 11 and directional and release_direction.normalized().dot(aim_direction.normalized()) < PASS_MIN_TARGET_ALIGNMENT:
			release_direction = target.global_position - origin
			if release_direction.normalized().dot(aim_direction.normalized()) < PASS_MIN_TARGET_ALIGNMENT:
				valid_target = false
				release_direction = aim_direction
	if release_direction.length_squared() < 0.001:
		release_direction = Vector2.RIGHT if passer.team_id == 0 else Vector2.LEFT
	passer.play_action("pass", lerpf(0.58, 0.80, ratio))
	if audio_fx != null:
		audio_fx.play_pass()
	ball.release(release_direction, power * passer.pass_power_multiplier(), 0.0, false, 0.0, not set_piece_active and not kickoff_active and not goal_restart_active)
	var is_cutback_pass: bool = (
		valid_target and match_team_size == 11 and directional
		and passer.team_id == 0
		and passer.global_position.x >= match_pitch.end.x - XI_BYLINE_ATTACK_DEPTH
		and absf(passer.global_position.y - match_pitch.get_center().y)
			>= XI_BYLINE_ATTACK_WIDE
		and target.global_position.x < passer.global_position.x - 75.0
		and absf(target.global_position.y - match_pitch.get_center().y) < 430.0
	)
	_show_action_feedback("PASE ATRÁS" if is_cutback_pass else "PASE")
	# Desktop directional passes retain the passer at release. The intended
	# receiver moves toward the flight path and inherits control near arrival.
	# Explicit touch-target passes keep their existing immediate selection.
	pending_human_pass_receiver = (
		target if directional and valid_target and passer.team_id == 0 else null
	)
	if (
		match_team_size == 11 and directional and valid_target
		and passer.team_id == 0 and passer.role != "keeper" and target.role != "keeper"
	):
		xi_one_two_passer = passer
		xi_one_two_receiver = target
		xi_one_two_request_until = match_seconds + XI_ONE_TWO_REQUEST_SECONDS
		xi_one_two_finish_until = match_seconds + XI_ONE_TWO_FINISH_SECONDS
	if select_receiver and valid_target:
		_select_player(target)
	return true

func _assisted_shot_target(player: Footballer, aim_y: float) -> Vector2:
	var goal := ChessFootballMath.goal_center(player.team_id, match_pitch)
	var safe_half_span := maxf(
		12.0,
		ChessFootballMath.goal_half_width(match_pitch)
			- ChessFootballMath.goal_post_contact_radius(match_pitch)
			- SHOT_GOAL_POST_MARGIN
	)
	var wanted_y := clampf(aim_y, -1.0, 1.0)
	if absf(wanted_y) <= 0.18:
		var keeper: Footballer = teams[1 - player.team_id][0]
		var keeper_side := signf(keeper.global_position.y - goal.y)
		if absf(keeper.global_position.y - goal.y) < 8.0:
			keeper_side = signf(player.global_position.y - goal.y)
			if keeper_side == 0.0:
				keeper_side = 1.0
		wanted_y = -keeper_side * SHOT_KEEPER_AVOID_RATIO
	return Vector2(goal.x, goal.y + wanted_y * safe_half_span)

func _safe_shot_lift(
	player: Footballer,
	target: Vector2,
	power: float,
	requested_lift: float,
) -> float:
	return _safe_shot_lift_from_origin(player.global_position, target, power, requested_lift)


func _safe_shot_lift_from_origin(
	origin: Vector2,
	target: Vector2,
	power: float,
	requested_lift: float,
) -> float:
	var offset := target - origin
	var direction := offset.normalized() if offset.length_squared() > 0.001 else Vector2.RIGHT
	var horizontal_speed := maxf(1.0, power * absf(direction.x) * SHOT_TRAVEL_SPEED_FACTOR)
	var travel_seconds := clampf(absf(offset.x) / horizontal_speed, 0.08, 1.60)
	var max_safe_lift := (
		SHOT_SAFE_CROSSBAR_HEIGHT
		+ 0.5 * FootballBall.BALL_GRAVITY * travel_seconds * travel_seconds
	) / travel_seconds
	return minf(requested_lift, max_safe_lift)

func _predicted_shot_height_at_goal(
	player: Footballer,
	target: Vector2,
	power: float,
	lift: float,
) -> float:
	var offset := target - player.global_position
	var direction := offset.normalized() if offset.length_squared() > 0.001 else Vector2.RIGHT
	var horizontal_speed := maxf(1.0, power * absf(direction.x) * SHOT_TRAVEL_SPEED_FACTOR)
	var travel_seconds := clampf(absf(offset.x) / horizontal_speed, 0.08, 1.60)
	return maxf(
		0.0,
		lift * travel_seconds
			- 0.5 * FootballBall.BALL_GRAVITY * travel_seconds * travel_seconds
	)

# Approximate initial aim compensation only. The physical ball never
# corrects toward the target after release. Better shooting ratings
# can generate stronger controlled spin without increasing shot speed.
func _xi_finesse_curve(player: Footballer, target: Vector2) -> float:
	var side := signf(target.y - match_pitch.get_center().y)
	if side == 0.0:
		side = 1.0 if player.team_id == 0 else -1.0
	var forward := 1.0 if player.team_id == 0 else -1.0
	return side * forward * lerpf(0.40, 0.70, clampf(float(player.scouting_shooting) / 100.0, 0.0, 1.0))


func _xi_finesse_launch_direction(origin: Vector2, target: Vector2, power: float, lift: float, curve: float) -> Vector2:
	var offset := target - origin
	var travel := clampf(offset.length() / maxf(1.0, power * SHOT_TRAVEL_SPEED_FACTOR), 0.08, 1.60)
	var air_time := minf(travel, 2.0 * lift / FootballBall.BALL_GRAVITY)
	var decay := FootballBall.XI_SHOT_CURVE_DECAY
	# Average angular deflection during flight and subsequent ground travel.
	var total_turn := curve * (1.0 - exp(-decay * air_time)) / decay
	var air_integral := curve / decay * (air_time - (1.0 - exp(-decay * air_time)) / decay)
	var average_turn := (air_integral + total_turn * (travel - air_time)) / travel
	return offset.rotated(-average_turn)


func _release_charged_shot() -> void:
	if not shot_charging:
		return
	var ratio := _shot_charge_ratio()
	var aim_y := shot_aim_y_input
	var style := xi_shot_style if match_team_size == 11 and not set_piece_active else "auto"
	var feedback := _xi_shot_style_label(ratio) if style != "auto" else "TIRO"
	_cancel_shot_charge()
	if ball.carrier != controlled or controlled == null or controlled.keeper_dive_recovery_active():
		return
	var target := _assisted_shot_target(controlled, aim_y)
	var parameters := _xi_shot_parameters(style, ratio)
	var power := parameters.x * controlled.shot_power_multiplier()
	# XI carry has its own moving boot/ball anchor. Aim and lift from
	# that actual kick origin rather than the player's torso. Do not
	# move the ball to a convenient origin or modify legacy/keeper play.
	var origin := controlled.global_position
	var physical_origin := match_team_size == 11 and not set_piece_active and controlled.role != "keeper"
	if physical_origin:
		origin = ball.global_position
	var lift := _safe_shot_lift_from_origin(origin, target, minf(power, ball.max_speed) if physical_origin else power, parameters.y)
	# Latch the committed technique on the actor before releasing possession.
	# The old shoot bank and physical lock remain the fallback.
	controlled.play_action("shoot", lerpf(0.58, 0.82, ratio), style)
	if audio_fx != null:
		audio_fx.play_shot(ratio)
	_record_ai_pressure(0, 2.0)
	var launch := target - origin
	var curve := 0.0
	if style == "finesse":
		curve = _xi_finesse_curve(controlled, target)
		launch = _xi_finesse_launch_direction(origin, target, minf(power, ball.max_speed), lift, curve)
	ball.release(launch, power, lift, true, curve, not set_piece_active and not kickoff_active and not goal_restart_active)
	_show_action_feedback(feedback)

func _update_ai(delta: float) -> void:
	if match_team_size != 11 or ball.carrier == null or ai_xi_vision_run_memory.get("owner") != ball.carrier or kickoff_active or set_piece_active or goal_restart_active:
		ai_xi_vision_run_memory.clear()
	if (
		match_team_size != 11
		or ball.carrier == null
		or ball.carrier == controlled
		or ai_xi_no_safe_pass_owner != ball.carrier
	):
		ai_xi_no_safe_pass_owner = null
		ai_xi_no_pass_escape_side = 0.0
	if match_team_size != 11 or ball.carrier == null or ball.carrier.team_id != 1:
		ai_xi_support_lane_memory.clear()
		ai_xi_support_rank_owner = null
		ai_xi_support_rank_slots = [null, null]
	if match_team_size != 11 or ball.carrier == null or ball.carrier.team_id != 0:
		ai_xi_human_support_owner = null
		ai_xi_human_support_slots = [null, null]
		ai_xi_human_lane_memory.clear()
		ai_xi_human_recycle_memory.clear()
	# The human-controlled carrier does not move inside this AI pass.
	# Assign the two outlets before moving any teammate, rather than
	# reranking the squad after each earlier teammate has already moved.
	# Standalone tactical/debug queries still refresh from live positions.
	var reuse_human_support: bool = (
		match_team_size == 11 and ball.carrier != null
		and ball.carrier.team_id == 0 and ball.carrier == controlled
	)
	if reuse_human_support:
		_ai_xi_refresh_human_support_assignment()
	for team_id in range(2):
		var team_has_ball: bool = ball.carrier != null and ball.carrier.team_id == team_id
		var loose_target: Vector2 = _ai_loose_ball_pursuit_point()
		var presser: Footballer = _ai_primary_presser(team_id)
		var cover: Footballer = _ai_secondary_presser(team_id, presser)
		var lane_assignment: Dictionary = _ai_xi_lane_assignment(presser, cover, team_id)
		var lane_marker: Footballer = lane_assignment.get("marker")
		var pass_receiver: Footballer = _ai_live_pass_receiver()
		if pass_receiver != null and pass_receiver.team_id != team_id:
			pass_receiver = null
		for player in teams[team_id]:
			if player.sent_off:
				continue
			if player == controlled:
				player.reset_xi_vision_read()
				continue
			if player.role == "keeper":
				_update_keeper_ai(player, delta)
				continue

			var target: Vector2 = player.home_position
			var intensity: float = 0.66
			var contesting_cover := false
			var human_close_cover := false
			if ball.carrier == null:
				if player == pending_human_pass_receiver and player.team_id == 0:
					# A pass aimed at this teammate should be received by *this*
					# runner, not accidentally by whoever was closest at release.
					target = ChessFootballMath.clamp_to_pitch(
						ball.global_position + ball.velocity * PASS_RECEIVER_LEAD_SECONDS,
						match_pitch
					)
					intensity = 1.0
				elif player == pass_receiver:
					# The chosen receiver meets the physical ground ball, but
					# still has to reach it and win the normal first-touch duel.
					target = loose_target
					intensity = _ai_adaptive_intensity(1.0)
				elif player == presser:
					target = loose_target
					intensity = _ai_adaptive_intensity(1.0)
				elif player == cover:
					target = _ai_cover_target(player, loose_target)
					intensity = _ai_adaptive_intensity(AI_COVER_INTENSITY)
				elif match_team_size == 11:
					# Keep a shared transition shape while possession is
					# undecided; the rest of the team follows the play
					# without turning into extra ball-chasing pressers.
					target = _ai_xi_loose_support_target(player, loose_target)
			elif team_has_ball:
				if ball.carrier == player:
					target = _ai_dribble_target(player)
					intensity = _ai_adaptive_intensity(0.98)
				else:
					target = _ai_support_target(player, reuse_human_support and team_id == 0)
					intensity = (
						1.0 if match_team_size == 11 and team_id == 0
						and (
							(player == xi_breakaway_runner and ball.carrier == xi_breakaway_owner)
							or (
								_xi_human_byline_attack()
								and player in ai_xi_human_support_slots
							)
						)
						else _ai_adaptive_intensity(0.83)
					)
			else:
				if player == presser:
					target = _ai_press_target(player, ball.carrier)
					intensity = _ai_adaptive_intensity(1.0)
				elif player == cover:
					human_close_cover = match_team_size == 11 and team_id == 0
					contesting_cover = _ai_cpu_second_press_active(player, ball.carrier.global_position)
					target = (
						_ai_xi_human_close_cover_target(player, ball.carrier)
						if human_close_cover else _ai_cover_target(player, ball.carrier.global_position)
					)
					# Human XI support is allowed to run to an actual challenge
					# position; CPU Normal/Easy retain their existing cover rules.
					intensity = _ai_adaptive_intensity(
						0.98 if contesting_cover or human_close_cover else AI_COVER_INTENSITY
					)
				elif player == lane_marker:
					# Intercept a forward pass, not the carrier. No extra sprint,
					# tackling privilege or extra player leaves the defensive line.
					target = lane_assignment["target"]
					intensity = _ai_adaptive_intensity(AI_TEAM_PRESS_INTENSITY)
				else:
					target = _ai_xi_human_compact_target(player, ball.carrier)
					intensity = _ai_adaptive_intensity(AI_TEAM_PRESS_INTENSITY)

			# Keep supporting teammates apart. A nearby CPU second presser
			# must NOT be repelled away from the very duel it is contesting.
			if (
				ball.carrier != player
				and player != pending_human_pass_receiver
				and not (team_id == 0 and player == pass_receiver)
				and player != lane_marker
				and (team_has_ball or (player != presser and not contesting_cover and not human_close_cover))
			):
				var preserve_outlet_lane: bool = (
					match_team_size == 11 and team_id == 0 and team_has_ball
					and player in ai_xi_human_support_slots
					and player != xi_breakaway_runner and not _xi_human_byline_attack()
				)
				target = _ai_spaced_target(player, target, preserve_outlet_lane)
			# One existing leading outlet can recognize an earned forward
			# run, rather than always jogging into a marked short triangle.
			# Evaluate the final spaced target; neither team gains extra
			# runners, speed multipliers, or automatic receiving privileges.
			if team_has_ball and player != ball.carrier:
				target = _ai_xi_vision_run_destination(player, target)
				if _ai_xi_vision_support_run(player, target):
					intensity = maxf(intensity, 1.0)
			# Difficulty may sharpen a real press or an earned run. Ordinary
			# positioning should not become an all-match sprint on Expert.
			var ordinary_cpu_run: bool = (
				match_team_size == 11 and team_id == 1
				and player != ball.carrier and player != presser
				and player != cover and player != pass_receiver
				and intensity < Footballer.AI_SPRINT_INTENSITY
			)
			if team_id == 1:
				intensity = _ai_cpu_intensity(intensity)
				if ordinary_cpu_run:
					intensity = minf(intensity, 0.90)
				elif match_team_size == 11 and ball.carrier == player:
					# The carrier controls the ball at cruising pace in space;
					# a nearby challenger still earns the original sprint burst.
					var challenger: Footballer = _nearest_opponent_to(player)
					if challenger == null or player.global_position.distance_to(challenger.global_position) > AI_XI_PASS_CLOSE_PRESS_RADIUS:
						intensity = minf(intensity, 0.82)
			# Positional support/shape players on either team should arrive
			# without overshooting and repeatedly reversing their gait.
			# Preserve pursuit, receiver, carrier, cover and committed runs.
			var settle_at_position: bool = (
				match_team_size == 11 and player != ball.carrier
				and player != pending_human_pass_receiver and player != pass_receiver
				and player != xi_breakaway_runner
				and (
					(team_has_ball and not (
						team_id == 0 and _xi_human_byline_attack()
						and player in ai_xi_human_support_slots
					))
					or (not team_has_ball and player != presser
						and player != cover and player != lane_marker)
				)
			)
			var vision_context: int = int(ball.carrier.get_instance_id()) if ball.carrier != null else 0
			target = player.xi_vision_read_target(target, delta, settle_at_position, vision_context)
			player.move_ai(delta, target, intensity, settle_at_position)

			if (
				not team_has_ball
				and ball.carrier != null
				and ball.carrier.team_id != team_id
			):
				if player == presser:
					if (
						_ai_xi_normal_tackle_read_due(ball.carrier, delta)
						and _ai_xi_tackle_commit_ready(player, ball.carrier, false)
					):
						_try_tackle(player, false, true)
				elif (
					player == cover
					and contesting_cover
					and player.global_position.distance_to(ball.carrier.global_position)
						< TACKLE_ATTEMPT_RANGE * 0.72
					and _ai_xi_tackle_commit_ready(player, ball.carrier, true)
				):
					_try_tackle(player, false, true)

			if ball.carrier == player and _ai_outfield_attack_allowed(player) and _ai_decision_ready(player):
				_ai_attack(player)


func _ai_outfield_attack_allowed(player: Footballer) -> bool:
	if player == controlled or player.sent_off or player.role == "keeper":
		return false
	if player.team_id == 1:
		return true
	# Normal claims hand control to the human receiver. If the user
	# deliberately selects another footballer, the unselected carrier
	# can play autonomously after a brief physical first-touch window.
	# Never kick during the requested wall or a dead-ball transition.
	return (
		match_team_size == 11
		and ball.carrier == player
		and player.xi_collision_down_seconds <= 0.0
		and not kickoff_active and not goal_restart_active and not set_piece_active
		and not pause_menu_open and not xi_one_two_armed
		and ball.possession_seconds >= AI_XI_PASS_CLOSE_DELAY
	)

# One reachable *off-ball* defender guards the most plausible forward
# pass; the presser and cover retain their existing jobs. Nothing is added
# on Easy, 5v5, loose balls or a defence with no credible marker.
# Both teams use the same mirrored geometry. The controlled player
# is never assigned; movement remains ordinary CharacterBody2D physics.
func _ai_xi_lane_assignment(
	presser: Footballer, cover: Footballer, defending_team: int = 1
) -> Dictionary:
	if (
		match_team_size != 11
		or quick_difficulty == "easy"
		or ball.carrier == null
		or ball.carrier.team_id == defending_team
	):
		return {}
	var owner: Footballer = ball.carrier
	var forward: float = 1.0 if owner.team_id == 0 else -1.0
	var byline: bool = (
		_xi_human_byline_attack() if owner.team_id == 0 else (
			owner.global_position.x <= match_pitch.position.x + XI_BYLINE_ATTACK_DEPTH
			and absf(owner.global_position.y - match_pitch.get_center().y) >= XI_BYLINE_ATTACK_WIDE
		)
	)
	var best_marker: Footballer = null
	var best_target := Vector2.ZERO
	var best_receiver: Footballer = null
	var best_score := INF
	for receiver in teams[owner.team_id]:
		if (
			receiver == owner
			or receiver.sent_off
			or receiver.role == "keeper"
			or receiver.xi_collision_down_seconds > 0.0
		):
			continue
		var offset: Vector2 = receiver.global_position - owner.global_position
		# A wide attacker at the byline may pass BACK toward the penalty
		# spot. Read that actual receiver/corridor too, instead of letting
		# all defenders ignore a perfectly visible dangerous cutback.
		var cutback_lane: bool = (
			byline
			and offset.x * forward < -75.0
			and absf(receiver.global_position.y - match_pitch.get_center().y) < 430.0
			and offset.length() <= XI_BYLINE_PASS_MAX_DISTANCE
		)
		if not cutback_lane and (
			offset.x * forward < AI_XI_LANE_MIN_FORWARD
			or offset.length() > AI_XI_LANE_MAX_PASS_LENGTH
		):
			continue
		# Block the actual ball-to-receiver corridor from its goal side,
		# rather than marking the ball again or chasing a distant winger.
		var point: Vector2 = ChessFootballMath.clamp_to_pitch(
			owner.global_position.lerp(receiver.global_position, 0.64)
			+ Vector2(18.0 * forward, 0.0), match_pitch
		)
		if (
			(presser != null and point.distance_to(presser.global_position)
				< AI_XI_LANE_PRESS_SEPARATION)
			or (cover != null and point.distance_to(cover.global_position)
				< AI_XI_LANE_PRESS_SEPARATION)
		):
			continue
		for defender in teams[defending_team]:
			if (
				defender.sent_off
				or defender.role == "keeper"
				or defender == controlled
				or defender.xi_collision_down_seconds > 0.0
				or defender == presser
				or defender == cover
			):
				continue
			var arrival: float = defender.global_position.distance_to(point)
			var home_drift: float = defender.home_position.distance_to(point)
			if (
				arrival > AI_XI_LANE_MAX_ARRIVAL
				or home_drift > AI_XI_LANE_MAX_HOME_DRIFT
			):
				continue
			# Prefer reachable lanes near assigned positions. Dangerous
			# forward options win ties without sending the whole line chasing.
			var score_value: float = (
				arrival + home_drift * 0.18 - offset.x * forward * 0.12
			)
			if score_value < best_score:
				best_score = score_value
				best_marker = defender
				best_target = point
				best_receiver = receiver
	if best_marker == null:
		return {}
	return {
		"marker": best_marker,
		"target": best_target,
		"receiver": best_receiver,
	}


# A real XI E/F action changes the carrier's velocity on the SAME
# physics frame as its input. CPU defenders can observe the carrier's current
# position immediately, but cannot extrapolate that brand-new direction as
# though the cut had already been running for several frames. The readable
# 0.24s feint is never a reliable travel forecast; moving cuts/long touches
# become readable after about 0.1s of real action, not a random dice roll.
# This changes only AI positioning, not tackling, collision or player speed.
func _ai_xi_observed_carrier_velocity(owner: Footballer) -> Vector2:
	var observed: Vector2 = owner.velocity
	if (
		match_team_size != 11
		or quick_difficulty == "easy"
		or owner.team_id != 0
		or ball.carrier != owner
		or not owner.dribble_active()
	):
		return observed
	if owner.dribble_mode == "feint":
		return Vector2.ZERO
	if owner.dribble_mode not in ["cut", "burst"]:
		return observed
	var progress: float = 1.0 - clampf(
		owner.dribble_burst_seconds / maxf(owner.dribble_duration_seconds, 0.001),
		0.0, 1.0
	)
	return Vector2.ZERO if progress < 0.48 else observed


# XI's nearest CPU defender runs toward a reachable interception point
# once motion is observable. It always pursues the carrier's REAL position;
# no false tackle protection, teleport, frozen player or speed advantage.
# On XI Normal, the first shoulder/boot plant of a stationary E feint is a
# misleading lateral cue. The primary defender briefly reads that side, then
# corrects as the second plant becomes visible. It still pursues a real point,
# moves through normal CharacterBody2D physics and can make a legal tackle.
# Never fake an observation for Hard/Expert/Easy, 5v5 or an ordinary run/cut.
# CPU cannot know the human's new cut direction from the same 60 Hz frame
# as the planted foot. For a short difficulty-scaled observation window it
# chases the PRE-CUT running lane, then blends to the actual current body.
# No defender is frozen, teleported, slowed or prevented from physical contact.
func _ai_xi_cut_read_target(presser: Footballer, owner: Footballer) -> Vector2:
	if (
		match_team_size != 11 or quick_difficulty == "easy"
		or presser.team_id != 1 or owner.team_id != 0
		or ball.carrier != owner or not owner.dribble_active()
		or owner.dribble_mode != "cut"
	):
		return Vector2.ZERO
	var window: float = _ai_xi_cut_read_seconds()
	var elapsed: float = owner.dribble_duration_seconds - owner.dribble_burst_seconds
	if elapsed >= window:
		return Vector2.ZERO
	var original_line: Vector2 = owner.dribble_entry_direction.normalized()
	var progress: float = maxf(
		0.0, (owner.global_position - owner.dribble_origin_position).dot(original_line)
	)
	var old_lane: Vector2 = owner.dribble_origin_position + original_line * (progress + 38.0)
	var caught_up: float = smoothstep(window * 0.45, window, maxf(elapsed, 0.0))
	return ChessFootballMath.clamp_to_pitch(
		old_lane.lerp(owner.global_position, caught_up), match_pitch
	)


func _ai_xi_cut_read_seconds() -> float:
	return (
		AI_XI_CUT_READ_NORMAL if quick_difficulty == "normal"
		else AI_XI_CUT_READ_HARD if quick_difficulty == "hard"
		else AI_XI_CUT_READ_EXPERT
	)


# A NEW E creates its own decision window even after an established
# possession. Normal's read extends briefly beyond the planted animation
# so the defender cannot reclaim at the same fixed physics frame every
# time. An already active real tackle still hits on the normal path.
func _ai_xi_dribble_tackle_read_ready(victim: Footballer) -> bool:
	if (
		match_team_size != 11 or quick_difficulty == "easy"
		or victim.team_id != 0 or ball.carrier != victim
		or victim.dribble_mode == "burst"
	):
		return true
	if victim.dribble_mode == "cut" and victim.xi_cut_exit_run_seconds > 0.0:
		var elapsed: float = (
			victim.dribble_duration_seconds + victim.xi_cut_exit_duration()
			- victim.xi_cut_exit_run_seconds
		)
		var required: float = (
			AI_XI_CUT_TACKLE_READ_NORMAL if quick_difficulty == "normal"
			else _ai_xi_cut_read_seconds()
		)
		return elapsed >= required
	if not victim.dribble_active():
		return true
	return (
		victim.dribble_duration_seconds - victim.dribble_burst_seconds
		>= _ai_xi_cut_read_seconds()
	)


func _ai_xi_normal_feint_read_offset(presser: Footballer, owner: Footballer) -> Vector2:
	if (
		match_team_size != 11
		or quick_difficulty != "normal"
		or presser.team_id != 1
		or owner.team_id != 0
		or ball.carrier != owner
		or not owner.dribble_active()
		or owner.dribble_mode != "feint"
		or absf(owner.dribble_direction.y) < 0.20
	):
		return Vector2.ZERO
	var progress: float = 1.0 - clampf(
		owner.dribble_burst_seconds / maxf(owner.dribble_duration_seconds, 0.001),
		0.0, 1.0
	)
	if progress >= 0.50:
		return Vector2.ZERO
	# A short wrong-footed read, not an AI freeze or a tackle miss roll.
	# The cue fades continuously through the first of the two real plants.
	var sideways: float = -signf(owner.dribble_direction.y) * (
		minf(absf(owner.dribble_direction.y) * 95.0, 62.0) * (1.0 - progress * 2.0)
	)
	return Vector2(0.0, sideways)


# The first HUMAN teammate anticipates only the real velocity observed
# this frame, never a predicted input. Inside tackle approach, close on the
# carrier's real centre; with a loose ball, ordinary pursuit takes over.
func _ai_xi_human_press_target(presser: Footballer, owner: Footballer) -> Vector2:
	if (
		match_team_size != 11
		or presser.team_id != 0 or owner.team_id != 1
		or ball.carrier != owner
	):
		return owner.global_position
	var distance: float = presser.global_position.distance_to(owner.global_position)
	var observed: Vector2 = owner.velocity
	if distance <= AI_XI_HUMAN_PRESS_LEAD_START or observed.length() <= AI_XI_HUMAN_PRESS_LEAD_MIN_VELOCITY:
		return owner.global_position
	# Smoothstep has a zero slope at both limits: no 20–30 unit target snap
	# on crossing the body-to-body boundary and no twitch as a carrier starts
	# or stops moving. The far-field ceiling remains unchanged at 0.24 s.
	var distance_weight: float = smoothstep(
		AI_XI_HUMAN_PRESS_LEAD_START,
		AI_XI_HUMAN_PRESS_LEAD_START + AI_XI_HUMAN_PRESS_LEAD_BLEND_RANGE,
		distance
	)
	var speed_weight: float = smoothstep(
		AI_XI_HUMAN_PRESS_LEAD_MIN_VELOCITY,
		AI_XI_HUMAN_PRESS_LEAD_MIN_VELOCITY + AI_XI_HUMAN_PRESS_LEAD_SPEED_BLEND_RANGE,
		observed.length()
	)
	var lead: Vector2 = (
		observed * (AI_XI_HUMAN_PRESS_LEAD_MAX_SECONDS * distance_weight * speed_weight)
	).limit_length(AI_XI_HUMAN_PRESS_LEAD_MAX_DISTANCE)
	return ChessFootballMath.clamp_to_pitch(owner.global_position + lead, match_pitch)


func _ai_press_target(presser: Footballer, owner: Footballer) -> Vector2:
	if match_team_size == 11 and presser.team_id == 0 and owner.team_id == 1:
		return _ai_xi_human_press_target(presser, owner)
	var cut_target: Vector2 = _ai_xi_cut_read_target(presser, owner)
	if cut_target != Vector2.ZERO:
		return cut_target
	var feint_offset: Vector2 = _ai_xi_normal_feint_read_offset(presser, owner)
	if feint_offset.length_squared() > 0.001:
		return ChessFootballMath.clamp_to_pitch(
			owner.global_position + feint_offset, match_pitch
		)
	var observed_velocity: Vector2 = _ai_xi_observed_carrier_velocity(owner)
	if (
		match_team_size != 11
		or presser.team_id != 1
		or owner.team_id != 0
		or observed_velocity.length() < 30.0
	):
		return owner.global_position
	var separation := presser.global_position.distance_to(owner.global_position)
	var horizon := clampf(
		separation / maxf(presser.base_speed, 1.0) * 0.20,
		0.08,
		0.40,
	)
	var lead: Vector2 = (observed_velocity * horizon).limit_length(130.0)
	return ChessFootballMath.clamp_to_pitch(owner.global_position + lead, match_pitch)


func _ai_loose_ball_pursuit_point() -> Vector2:
	if ball.carrier != null:
		return ball.carrier.global_position
	if ball.flight_height > AI_LOOSE_BALL_MAX_HEIGHT or ball.vertical_velocity > 1.0:
		return ball.global_position
	# Short deterministic lead for a rolling loose ball, capped so a driven
	# shot cannot pull the defensive line across the whole pitch in one tick.
	var lead: Vector2 = (
		ball.velocity * AI_LOOSE_BALL_LEAD_SECONDS
	).limit_length(AI_LOOSE_BALL_LEAD_MAX_DISTANCE)
	return ChessFootballMath.clamp_to_pitch(ball.global_position + lead, match_pitch)


# Same bounded transition shape for both XI sides. A loose pass does
# not send eight supporting players back to static kickoff positions.
# Anchoring the offset at the formation slot prevents cumulative drift.
func _ai_xi_loose_support_target(player: Footballer, pursuit_point: Vector2) -> Vector2:
	if match_team_size != 11 or player.role == "keeper" or ball.carrier != null:
		return player.home_position
	var shift: Vector2 = ((pursuit_point - player.home_position) * 0.18).limit_length(180.0)
	return ChessFootballMath.clamp_to_pitch(player.home_position + shift, match_pitch)


func _ai_press_role_margin(nearest_distance: float) -> float:
	# Do not defend a stale assignment when the ball is within tackle range.
	return (
		AI_PRESS_ROLE_CLOSE_SWITCH_MARGIN
		if nearest_distance <= TACKLE_ATTEMPT_RANGE
		else AI_PRESS_ROLE_SWITCH_MARGIN
	)


func _ai_stable_press_role(
	team_id: int,
	point: Vector2,
	excluded: Footballer,
	cache: Array,
) -> Footballer:
	var keep_xi_defensive_roles := (
		match_team_size == 11
		and quick_difficulty != "easy"
		and ball.carrier != null
		and ball.carrier.team_id != team_id
	)
	# Both sides use the same possession-scoped role stability. Expire
	# only this team's slots when its opponent changes or possession ends.
	var owner_for_roles: Footballer = ball.carrier if keep_xi_defensive_roles else null
	var previous_owner: Footballer = (
		ai_xi_defensive_role_owner if team_id == 1 else ai_xi_human_defensive_role_owner
	)
	if previous_owner != owner_for_roles:
		ai_primary_presser_cache[team_id] = null
		ai_secondary_presser_cache[team_id] = null
		if team_id == 1:
			ai_xi_defensive_role_owner = owner_for_roles
		else:
			ai_xi_human_defensive_role_owner = owner_for_roles
	var closest: Footballer = null
	var closest_distance := INF
	for player in teams[team_id]:
		if (
			player.sent_off
			or player == controlled
			or player.role == "keeper"
			or player == excluded
			# A fallen XI player cannot move_ai() until recovery, so assigning
			# that body as first/second presser strands the real defending team.
			or (match_team_size == 11 and player.xi_collision_down_seconds > 0.0)
		):
			continue
		var distance: float = player.global_position.distance_to(point)
		if distance < closest_distance:
			closest_distance = distance
			closest = player

	# Easy, 5v5 and own possession retain the nearest-player behavior.
	# Only two available XI defenders keep their jobs for the same rival.
	if ball.carrier != null and not keep_xi_defensive_roles:
		cache[team_id] = null
		return closest

	var previous: Footballer = cache[team_id]
	var margin: float = _ai_press_role_margin(closest_distance)
	if keep_xi_defensive_roles and closest_distance > TACKLE_ATTEMPT_RANGE:
		margin = AI_XI_DEFENSIVE_ROLE_HOLD_MARGIN
	if (
		previous != null
		and is_instance_valid(previous)
		and previous.team_id == team_id
		and not previous.sent_off
		and previous != controlled
		and previous.role != "keeper"
		and previous != excluded
		and (match_team_size != 11 or previous.xi_collision_down_seconds <= 0.0)
		and (
			not keep_xi_defensive_roles
			or previous.global_position.distance_to(point)
				<= AI_XI_DEFENSIVE_ROLE_MAX_DISTANCE
		)
		and previous.global_position.distance_to(point)
			<= closest_distance + margin
	):
		closest = previous
	cache[team_id] = closest
	return closest


func _ai_primary_presser(team_id: int) -> Footballer:
	return _ai_stable_press_role(
		team_id, _ai_loose_ball_pursuit_point(), null, ai_primary_presser_cache
	)


func _ai_secondary_presser(team_id: int, primary: Footballer) -> Footballer:
	return _ai_stable_press_role(
		team_id, _ai_loose_ball_pursuit_point(), primary, ai_secondary_presser_cache
	)

# Soft tactical spacing, not a collision force: no player teleportation,
# no repulsion from opponents during intentional dribbles or tackles.
# A stable role/index tie-break resolves truly coincident destinations.
func _ai_spaced_target(
	player: Footballer, target: Vector2, preserve_outlet_lane: bool = false
) -> Vector2:
	if player.role == "keeper" or player.has_ball:
		return target
	var correction := Vector2.ZERO
	for teammate in teams[player.team_id]:
		if teammate == player or teammate.sent_off or teammate.role == "keeper":
			continue
		var away: Vector2 = target - teammate.global_position
		var distance := away.length()
		if distance >= AI_TEAMMATE_SEPARATION_RADIUS:
			continue
		var direction := (
			away / distance
			if distance > 1.0
			else Vector2(0.0, 1.0 if player.squad_index > teammate.squad_index else -1.0)
		)
		correction += direction * (AI_TEAMMATE_SEPARATION_RADIUS - distance)
	var spaced: Vector2 = ChessFootballMath.clamp_to_pitch(
		target + correction.limit_length(AI_TEAMMATE_SEPARATION_MAX_CORRECTION),
		match_pitch
	)
	if (
		not preserve_outlet_lane or spaced.is_equal_approx(target)
		or ball.carrier == null or ball.carrier.team_id != 0
	):
		return spaced
	# The generic spacing pass runs AFTER lane selection. Do not let it
	# send an otherwise safe receiving runner straight into a marker.
	# Prefer the full correction, then progressively smaller corrections.
	# A retained lane can legitimately be below the acquisition threshold.
	# Preserve its hysteresis floor too; otherwise spacing would undo it.
	# For an already contested lead lane, keep ordinary spacing.
	var protect_clearance: bool = _ai_xi_human_lane_clearance(target, true) >= AI_XI_HUMAN_LANE_HOLD
	var is_recycle: bool = ai_xi_human_support_slots[1] == player
	if not protect_clearance and not is_recycle:
		return spaced
	var origin: Vector2 = ball.carrier.global_position
	var flank: float = signf(target.y - origin.y)
	var min_depth: float = minf(maxf(origin.x - target.x, 0.0), AI_XI_HUMAN_RECYCLE_MIN_DEPTH)
	var min_width: float = minf(absf(target.y - origin.y), AI_XI_HUMAN_RECYCLE_MIN_WIDTH)
	for fraction: float in [1.0, 0.5, 0.25]:
		var candidate: Vector2 = target.lerp(spaced, fraction)
		if is_recycle and (
			origin.x - candidate.x < min_depth
			or (not is_zero_approx(flank) and (candidate.y - origin.y) * flank < min_width)
		):
			continue
		if not protect_clearance or _ai_xi_human_lane_clearance(candidate, true) >= AI_XI_HUMAN_LANE_HOLD:
			return candidate
	return target


func _ai_cpu_second_press_active(player: Footballer, threat_position: Vector2) -> bool:
	return (
		(match_team_size == 11 or player.team_id == 1)
		and quick_difficulty != "easy"
		and (
			match_team_size != 11
			or quick_difficulty == "hard"
			or quick_difficulty == "expert"
		)
		and ball.carrier != null
		and ball.carrier.team_id != player.team_id
		and player.global_position.distance_to(threat_position) <= (
			AI_XI_SECOND_PRESS_ACTIVATION if match_team_size == 11
			else AI_CPU_SECOND_PRESS_ACTIVATION
		)
	)


# Use only the human carrier's *observed* diagonal velocity when the
# second XI defender is genuinely close. Straight, sideways or retreating
# runs do not predict a lane; Easy, 5v5 and off-ball states stay unchanged.
func _ai_xi_diagonal_cover_lead(player: Footballer, threat_position: Vector2) -> Vector2:
	if (
		match_team_size != 11
		or player.team_id != 1
		or player.sent_off
		or not _ai_cpu_second_press_active(player, threat_position)
		or player.global_position.distance_to(threat_position)
			> AI_XI_DIAGONAL_COVER_READ_DISTANCE
		or threat_position.distance_to(ball.carrier.global_position) > 1.0
	):
		return Vector2.ZERO
	var carrier_velocity: Vector2 = _ai_xi_observed_carrier_velocity(ball.carrier)
	if (
		carrier_velocity.x < AI_XI_DIAGONAL_COVER_MIN_FORWARD_SPEED
		or absf(carrier_velocity.y) < AI_XI_DIAGONAL_COVER_MIN_LATERAL_SPEED
	):
		return Vector2.ZERO
	return (carrier_velocity * AI_XI_DIAGONAL_COVER_LEAD_SECONDS).limit_length(
		AI_XI_DIAGONAL_COVER_MAX_LEAD
	)


# Human-side backup defender closes to a real reachable goal-side position.
# Unlike the CPU's strategic cover, do not drift back toward a distant home
# lane or get pushed away by teammate separation at the final challenge.
# Every XI outfielder tracks the play from their own formation slot. Role
# determines how far the line shifts; vision changes when/how far a player
# reads that shift, while normal movement and stamina determine arrival.
# Local danger adds cover without assigning another direct presser.
func _ai_xi_human_compact_target(player: Footballer, owner: Footballer) -> Vector2:
	var ratio: float = AI_DEFENSIVE_SHIFT_RATIO
	if (
		match_team_size == 11
		and owner != null and owner.team_id != player.team_id
		and ball.carrier == owner
	):
		# Reflect the same danger coordinate in the defending team's
		# direction. Existing home-team geometry remains unchanged.
		match player.role:
			"defender":
				ratio = 0.34
			"midfielder":
				ratio = 0.40
			"wing":
				ratio = 0.42
			"forward":
				ratio = 0.46
		ratio += clampf(
			(float(player.scouting_vision) - 75.0) * AI_XI_BLOCK_VISION_SHIFT_PER_POINT,
			-0.06, 0.04
		)
		var centre_x: float = match_pitch.get_center().x
		var defending_forward: float = 1.0 if player.team_id == 0 else -1.0
		var relative_threat_x: float = (owner.global_position.x - centre_x) * defending_forward
		var threat_weight: float = 1.0 - smoothstep(
			AI_XI_HUMAN_COMPACT_FULL_THREAT_X,
			AI_XI_HUMAN_COMPACT_NO_THREAT_X,
			relative_threat_x
		)
		var home_distance: float = player.home_position.distance_to(owner.global_position)
		var proximity_weight: float = 1.0 - smoothstep(
			AI_XI_HUMAN_COMPACT_NEAR_HOME_DISTANCE,
			AI_XI_HUMAN_COMPACT_FAR_HOME_DISTANCE,
			home_distance
		)
		ratio += AI_XI_BLOCK_LOCAL_SHIFT_BONUS * threat_weight * proximity_weight
		var target := Vector2(
			lerpf(player.home_position.x, owner.global_position.x, ratio),
			lerpf(player.home_position.y, owner.global_position.y,
				AI_XI_BLOCK_LATERAL_SHIFT_RATIO + (ratio - 0.34) * 0.12)
		)
		return ChessFootballMath.clamp_to_pitch(target, match_pitch)
	return ChessFootballMath.clamp_to_pitch(
		player.home_position.lerp(owner.global_position, ratio), match_pitch
	)


func _ai_xi_human_close_cover_target(player: Footballer, owner: Footballer) -> Vector2:
	if match_team_size != 11 or player.team_id != 0 or owner.team_id != 1:
		return _ai_cover_target(player, owner.global_position)
	var own_goal: Vector2 = ChessFootballMath.goal_center(1, match_pitch)
	var goal_side: Vector2 = own_goal - owner.global_position
	if goal_side.length_squared() <= 1.0:
		goal_side = Vector2.LEFT
	return ChessFootballMath.clamp_to_pitch(
		owner.global_position + goal_side.normalized() * AI_XI_HUMAN_CLOSE_COVER_DISTANCE,
		match_pitch
	)


func _ai_cover_target(player: Footballer, threat_position: Vector2) -> Vector2:
	var own_goal: Vector2 = ChessFootballMath.goal_center(1 - player.team_id, match_pitch)
	var goal_side: Vector2 = own_goal - threat_position
	if goal_side.length_squared() < 1.0:
		goal_side = Vector2.RIGHT if player.team_id == 1 else Vector2.LEFT
	else:
		goal_side = goal_side.normalized()
	var contesting := _ai_cpu_second_press_active(player, threat_position)
	var cover_distance := AI_CPU_SECOND_PRESS_GOAL_SIDE if contesting else AI_COVER_DISTANCE
	var target: Vector2 = threat_position + goal_side * cover_distance
	# Shade ONE close second defender into the runner's real diagonal
	# while retaining the original goal-side cover and tackle rules.
	target += _ai_xi_diagonal_cover_lead(player, threat_position)
	# The previous 32% drift toward the home lane left a local cover runner
	# several body lengths away from the ball even after stepping forward.
	# Keep almost all lane discipline when NOT contesting, including Easy.
	target.y = lerpf(target.y, player.home_position.y, 0.08 if contesting else 0.32)
	return ChessFootballMath.clamp_to_pitch(target, match_pitch)

func _reset_ai_adaptation() -> void:
	ai_adaptive_level = 0
	ai_adapt_human_pressure = 0.0
	ai_adapt_cpu_pressure = 0.0
	ai_adapt_next_sample = match_seconds + AI_ADAPT_SAMPLE_SECONDS
	ai_adapt_next_eval = match_seconds + AI_ADAPT_EVAL_SECONDS

func _record_ai_pressure(team_id: int, amount: float = 1.0) -> void:
	if team_id == 0:
		ai_adapt_human_pressure += maxf(amount, 0.0)
	elif team_id == 1:
		ai_adapt_cpu_pressure += maxf(amount, 0.0)

func _sample_ai_adaptation() -> void:
	if ball.carrier == null:
		return
	var pitch := match_pitch
	var center_x := pitch.get_center().x
	var danger_offset := pitch.size.x * 0.15
	if ball.carrier.team_id == 0 and ball.global_position.x > center_x + danger_offset:
		_record_ai_pressure(0, 1.0)
	elif ball.carrier.team_id == 1 and ball.global_position.x < center_x - danger_offset:
		_record_ai_pressure(1, 1.0)

func _evaluate_ai_adaptation() -> void:
	var score_dominance := float(score[0] - score[1]) * 4.0
	var dominance := ai_adapt_human_pressure - ai_adapt_cpu_pressure + score_dominance
	if dominance >= AI_ADAPT_DOMINANCE_THRESHOLD:
		ai_adaptive_level = mini(1, ai_adaptive_level + 1)
	elif dominance <= -AI_ADAPT_DOMINANCE_THRESHOLD:
		ai_adaptive_level = maxi(-1, ai_adaptive_level - 1)
	elif absf(dominance) <= AI_ADAPT_SETTLE_THRESHOLD:
		if ai_adaptive_level > 0:
			ai_adaptive_level -= 1
		elif ai_adaptive_level < 0:
			ai_adaptive_level += 1
	ai_adapt_human_pressure = 0.0
	ai_adapt_cpu_pressure = 0.0

func _update_ai_adaptation() -> void:
	if match_seconds >= ai_adapt_next_sample:
		_sample_ai_adaptation()
		ai_adapt_next_sample = match_seconds + AI_ADAPT_SAMPLE_SECONDS
	if match_seconds >= ai_adapt_next_eval:
		_evaluate_ai_adaptation()
		ai_adapt_next_eval = match_seconds + AI_ADAPT_EVAL_SECONDS

func _ai_adaptive_decision_interval() -> float:
	return AI_DECISION_INTERVAL * (1.0 - float(ai_adaptive_level) * AI_ADAPT_DECISION_STEP) * float(quick_difficulty_profile["decision"])

func _ai_adaptive_pressure_radius(team_id: int = 1) -> float:
	var radius := AI_PRESSURE_RADIUS * (1.0 + float(ai_adaptive_level) * AI_ADAPT_PRESSURE_STEP)
	return radius * float(quick_difficulty_profile["pressure"]) if team_id == 1 else radius

func _ai_adaptive_support_forward() -> float:
	return AI_SUPPORT_FORWARD + float(ai_adaptive_level) * AI_ADAPT_SUPPORT_STEP

func _ai_adaptive_forward_pass_gain() -> float:
	return AI_FORWARD_PASS_GAIN - float(ai_adaptive_level) * AI_ADAPT_PASS_GAIN_STEP

func _ai_adaptive_intensity(base: float) -> float:
	return clampf(
		base * (1.0 + float(ai_adaptive_level) * AI_ADAPT_PRESSURE_STEP),
		0.58,
		1.0,
	)

func _ai_decision_ready(player: Footballer) -> bool:
	var key: int = int(player.get_instance_id())
	var next_time := float(ai_next_decision.get(key, 0.0))
	if match_seconds < next_time:
		return false
	var interval := _ai_adaptive_decision_interval()
	if match_team_size == 11 and player != controlled and player.role != "keeper":
		interval *= player.vision_decision_multiplier()
	ai_next_decision[key] = match_seconds + interval
	return true

func _ai_dribble_target(player: Footballer) -> Vector2:
	var goal := ChessFootballMath.goal_center(player.team_id, match_pitch)
	var direction := (goal - player.global_position).normalized()
	var target := player.global_position + direction * AI_DRIBBLE_LOOKAHEAD
	var threat := _nearest_opponent_to(player)
	if threat != null:
		var distance := player.global_position.distance_to(threat.global_position)
		var pressure_radius := _ai_adaptive_pressure_radius(player.team_id)
		if distance < pressure_radius:
			var escape := (player.global_position - threat.global_position).normalized()
			target += escape * (pressure_radius - distance) * 0.9
	var ordinary_target: Vector2 = ChessFootballMath.clamp_to_pitch(target, match_pitch)
	if (
		match_team_size == 11
		and player != controlled
		and ball.carrier == player
		and ai_xi_no_safe_pass_owner == player
	):
		return _ai_xi_no_pass_escape_target(player, ordinary_target)
	return ordinary_target


# Clearance is measured over the FUTURE run corridor, not from a rival
# standing behind the dribbler. Every candidate remains a normal AI target
# moved toward with Footballer.move_ai(), acceleration and stamina intact.
func _ai_xi_no_pass_lane_clearance(player: Footballer, target: Vector2) -> float:
	var segment: Vector2 = target - player.global_position
	var squared: float = segment.length_squared()
	if squared < 1.0:
		return 0.0
	var nearest: float = INF
	for rival in teams[1 - player.team_id]:
		if rival.sent_off:
			continue
		var offset: Vector2 = rival.global_position - player.global_position
		var projection: float = offset.dot(segment) / squared
		if projection < 0.1:
			continue
		var closest: Vector2 = player.global_position + segment * clampf(projection, 0.25, 1.0)
		nearest = minf(nearest, rival.global_position.distance_to(closest))
	return nearest


func _ai_xi_no_pass_escape_target(player: Footballer, ordinary_target: Vector2) -> Vector2:
	var origin: Vector2 = player.global_position
	var forward: float = 1.0 if player.team_id == 0 else -1.0
	var forward_target: Vector2 = ChessFootballMath.clamp_to_pitch(
		origin + Vector2(forward * AI_XI_NO_PASS_ESCAPE_FORWARD, 0.0), match_pitch
	)
	var forward_clearance: float = _ai_xi_no_pass_lane_clearance(player, forward_target)
	if forward_clearance >= AI_XI_NO_PASS_FORWARD_CLEARANCE:
		ai_xi_no_pass_escape_side = 0.0
		return ordinary_target
	var best: Vector2 = ordinary_target
	var best_side: float = 0.0
	var best_clearance: float = -INF
	var retained: Vector2 = ordinary_target
	var retained_clearance: float = -INF
	for side in [-1.0, 1.0]:
		var candidate: Vector2 = origin + Vector2(
			forward * AI_XI_NO_PASS_ESCAPE_FORWARD, side * AI_XI_NO_PASS_ESCAPE_LATERAL
		)
		# Reject a diagonal across the touchline instead of clamping it
		# into a stall on the boundary. Both options still advance upfield.
		if not match_pitch.has_point(candidate):
			continue
		var clearance: float = _ai_xi_no_pass_lane_clearance(player, candidate)
		if (
			side == ai_xi_no_pass_escape_side
			and clearance >= AI_XI_NO_PASS_HOLD_CLEARANCE
		):
			retained = candidate
			retained_clearance = clearance
		if (
			clearance >= AI_XI_NO_PASS_MIN_LANE_CLEARANCE
			and clearance - forward_clearance >= AI_XI_NO_PASS_ESCAPE_IMPROVEMENT
			and clearance > best_clearance
		):
			best = candidate
			best_side = side
			best_clearance = clearance
	# Hysteresis prevents zigzags when defenders drift a few pixels.
	# A truly blocked remembered corridor does not earn a free escape.
	if (
		retained_clearance > -INF
		and (best_side == 0.0 or best_clearance <= retained_clearance + AI_XI_NO_PASS_SWITCH_GAIN)
	):
		return retained
	if best_side != 0.0:
		ai_xi_no_pass_escape_side = best_side
		return best
	ai_xi_no_pass_escape_side = 0.0
	return ordinary_target

func _ai_xi_support_rank(player: Footballer) -> int:
	if (
		match_team_size != 11
		or player.team_id != 1
		or ball.carrier == null
		or ball.carrier.team_id != 1
	):
		ai_xi_support_rank_owner = null
		ai_xi_support_rank_slots = [null, null]
		return -1
	# A new ball carrier starts fresh; no historical runner can hold a
	# privileged role after the ball changes feet or the match restarts.
	if ai_xi_support_rank_owner != ball.carrier:
		ai_xi_support_rank_owner = ball.carrier
		ai_xi_support_rank_slots = [null, null]
	var chosen: Array = []
	for slot in range(2):
		var incumbent: Footballer = ai_xi_support_rank_slots[slot]
		var best: Footballer = null
		var best_adjusted: float = INF
		for teammate in teams[1]:
			if (
				teammate == ball.carrier
				or teammate.sent_off
				or teammate.xi_collision_down_seconds > 0.0
				or teammate.role == "keeper"
				or teammate in chosen
			):
				continue
			var actual_distance: float = teammate.global_position.distance_to(ball.carrier.global_position)
			# Retain the current role unless a challenger is at least 55
			# units better placed. This preference changes no physical
			# distances, movement effort or legal passing range.
			var adjusted: float = (
				actual_distance - AI_XI_SUPPORT_ROLE_HOLD_DISTANCE
				if teammate == incumbent else actual_distance
			)
			if (
				best == null
				or adjusted < best_adjusted - 0.01
				or (
					absf(adjusted - best_adjusted) <= 0.01
					and teammate.squad_index < best.squad_index
				)
			):
				best = teammate
				best_adjusted = adjusted
		chosen.append(best)
	ai_xi_support_rank_slots = chosen
	for slot in range(chosen.size()):
		if chosen[slot] == player and not player.sent_off:
			return slot
	return -1



# Exactly the leading short-triangle CPU runner may choose a genuinely
# open diagonal receiving lane. Do not drag the rest of the 4-3-3 out of shape.
func _ai_xi_project_defender(defender: Footballer) -> Vector2:
	# Shared short-horizon observed-motion read, never an interception buff.
	if (
		defender.xi_collision_down_seconds > 0.0
		or defender.velocity.length_squared() < AI_XI_HUMAN_LANE_READ_MIN_SPEED * AI_XI_HUMAN_LANE_READ_MIN_SPEED
	):
		return defender.global_position
	return ChessFootballMath.clamp_to_pitch(
		defender.global_position + (defender.velocity * AI_XI_HUMAN_LANE_READ_SECONDS).limit_length(
			AI_XI_HUMAN_LANE_READ_MAX_DISTANCE
		), match_pitch
	)


func _ai_xi_support_clearance(point: Vector2) -> float:
	var nearest := INF
	for defender in teams[0]:
		if defender.sent_off:
			continue
		nearest = minf(nearest, defender.global_position.distance_to(point))
		# Assess receiving space now AND shortly ahead. A marker moving
		# away cannot magically clear an already occupied receiving spot.
		var projected: Vector2 = _ai_xi_project_defender(defender)
		if projected != defender.global_position:
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(
				point, defender.global_position, projected
			)
			nearest = minf(nearest, closest.distance_to(point))
	return nearest


func _ai_xi_open_lane_support_target(player: Footballer, base_target: Vector2) -> Vector2:
	var key: int = int(player.get_instance_id())
	if (
		match_team_size != 11
		or player.team_id != 1
		or ball.carrier == null
		or ball.carrier.team_id != 1
		or not (player.role in ["midfielder", "wing", "forward"])
	):
		ai_xi_support_lane_memory.erase(key)
		return base_target
	var owner_id: int = int(ball.carrier.get_instance_id())
	var remembered: Dictionary = ai_xi_support_lane_memory.get(key, {})
	var has_lane: bool = int(remembered.get("owner", -1)) == owner_id
	var remembered_side: float = float(remembered.get("side", 0.0))
	var baseline_clearance: float = _ai_xi_support_clearance(base_target)
	# The opening threshold is lower than the release threshold so a
	# marker wobbling at 150 does not reverse the runner every physics tick.
	if (
		(not has_lane and baseline_clearance >= AI_XI_SUPPORT_MARKED_RADIUS)
		or baseline_clearance >= AI_XI_SUPPORT_UNMARKED_RELEASE_RADIUS
	):
		ai_xi_support_lane_memory.erase(key)
		return base_target
	var best_target: Vector2 = base_target
	var best_side: float = 0.0
	var best_score: float = -INF
	var retained_target: Vector2 = base_target
	var retained_score: float = -INF
	for side in [-1.0, 1.0]:
		var candidate: Vector2 = base_target + Vector2(
			-AI_XI_SUPPORT_DIAGONAL_FORWARD,
			side * AI_XI_SUPPORT_DIAGONAL_WIDTH,
		)
		# Both new and remembered lanes must remain physically reachable.
		if not match_pitch.has_point(candidate):
			continue
		var pass_distance: float = ball.carrier.global_position.distance_to(candidate)
		if pass_distance < AI_XI_PASS_MIN_DISTANCE or pass_distance > AI_XI_PASS_MAX_DISTANCE:
			continue
		var clearance: float = _ai_xi_support_clearance(candidate)
		var score: float = clearance - absf(
			candidate.y - player.home_position.y
		) * 0.04
		if (
			has_lane
			and is_equal_approx(side, remembered_side)
			and clearance >= AI_XI_SUPPORT_HOLD_SAFE_RADIUS
		):
			retained_target = candidate
			retained_score = score
		if (
			clearance < AI_XI_SUPPORT_SAFE_RADIUS
			or clearance - baseline_clearance < AI_XI_SUPPORT_CLEARANCE_GAIN
		):
			continue
		if score > best_score:
			best_score = score
			best_side = side
			best_target = candidate
	# Keep the current run through minor score changes, but never protect a
	# dangerous path: a blocked/invalid remembered lane must be replaced.
	if (
		retained_score > -INF
		and (best_side == 0.0 or best_score <= retained_score + AI_XI_SUPPORT_SWITCH_ADVANTAGE)
	):
		return retained_target
	if best_side != 0.0:
		ai_xi_support_lane_memory[key] = {"owner": owner_id, "side": best_side}
		return best_target
	ai_xi_support_lane_memory.erase(key)
	return base_target


# A genuine wide run close to the opponent's byline changes the value of
# the existing two outlets. No activation in midfield, on the CPU side,
# during a saved breakaway, or without actual human possession.
func _xi_human_byline_attack() -> bool:
	if (
		match_team_size != 11 or ball == null
		or ball.carrier == null or ball.carrier.team_id != 0
		or controlled != ball.carrier
		or xi_breakaway_runner != null
		or kickoff_active or goal_restart_active or set_piece_active
	):
		return false
	return (
		ball.carrier.global_position.x >= match_pitch.end.x - XI_BYLINE_ATTACK_DEPTH
		and absf(ball.carrier.global_position.y - match_pitch.get_center().y)
			>= XI_BYLINE_ATTACK_WIDE
	)


# Human XI: choose only TWO nearby, healthy attacking outfielders. The
# stable role hold avoids an entire 4-3-3 swapping lanes every frame.
# No one is teleported, no player with the ball is selected as support.
func _ai_xi_human_support_rank(player: Footballer, reuse_assignment: bool = false) -> int:
	if (
		match_team_size != 11
		or player.team_id != 0
		or ball.carrier == null or ball.carrier.team_id != 0
	):
		return -1
	# The caller can reuse only this AI pass's snapshot. Never preserve
	# an outlet which became unavailable or belongs to a previous carrier.
	if (
		reuse_assignment and ai_xi_human_support_owner == ball.carrier
		and controlled == ball.carrier
	):
		var valid := true
		for outlet: Footballer in ai_xi_human_support_slots:
			if outlet != null and (
				outlet.sent_off or outlet.xi_collision_down_seconds > 0.0
				or outlet == controlled
			):
				valid = false
				break
		if valid:
			return ai_xi_human_support_slots.find(player)
	_ai_xi_refresh_human_support_assignment()
	return ai_xi_human_support_slots.find(player)


# The caller has verified live human XI possession. Keep the complete
# assignment and its memory lifecycle in one explicit operation.
func _ai_xi_refresh_human_support_assignment() -> void:
	if ai_xi_human_support_owner != ball.carrier:
		ai_xi_human_support_owner = ball.carrier
		ai_xi_human_support_slots = [null, null]
		ai_xi_human_lane_memory.clear()
		ai_xi_human_recycle_memory.clear()
	var selected: Array = []
	var byline: bool = _xi_human_byline_attack()
	for slot in range(2):
		# A genuine breakaway retains the lead outlet instead of silently
		# recruiting a THIRD attacker from the unchanged 4-3-3.
		if (
			slot == 0 and xi_breakaway_runner != null
			and xi_breakaway_owner == ball.carrier
			and not xi_breakaway_runner.sent_off
			and xi_breakaway_runner.xi_collision_down_seconds <= 0.0
			and xi_breakaway_runner != controlled
		):
			selected.append(xi_breakaway_runner)
			continue
		var incumbent: Footballer = ai_xi_human_support_slots[slot]
		var best: Footballer = null
		var best_score: float = INF
		for teammate in teams[0]:
			if (
				teammate == ball.carrier or teammate == controlled
				or teammate.sent_off or teammate.xi_collision_down_seconds > 0.0
				or not (teammate.role in ["midfielder", "wing", "forward"])
				or teammate in selected
			):
				continue
			var distance: float = teammate.global_position.distance_to(
				ball.carrier.global_position
			)
			if distance > (XI_BYLINE_SUPPORT_REACH if byline else AI_XI_HUMAN_SUPPORT_REACH):
				continue
			var score: float = (
				distance - AI_XI_HUMAN_SUPPORT_ROLE_HOLD
				if teammate == incumbent else distance
			)
			# In the final third, a real striker is more useful entering
			# the central receiving area than the closest recycling winger.
			# The second outlet prefers a midfielder behind the ball.
			if byline:
				if slot == 0 and teammate.role == "forward":
					score -= 570.0
				elif slot == 1 and teammate.role == "midfielder":
					score -= 760.0
			if (
				best == null or score < best_score - 0.01
				or (
					absf(score - best_score) <= 0.01
					and teammate.squad_index < best.squad_index
				)
			):
				best = teammate
				best_score = score
		if best != null:
			selected.append(best)
	ai_xi_human_support_slots = [selected[0] if selected.size() > 0 else null,
		selected[1] if selected.size() > 1 else null]
	# A replacement or a byline phase must not inherit a former recycle lane.
	if byline or ai_xi_human_support_slots[1] == null or (
		int(ai_xi_human_recycle_memory.get("actor", -1)) != int(ai_xi_human_support_slots[1].get_instance_id())
	):
		ai_xi_human_recycle_memory.clear()
	# Retired first outlets cannot resurrect an old side-run when they
	# become the recycle runner later in the same possession.
	for stored_key in ai_xi_human_lane_memory.keys():
		if (
			ai_xi_human_support_slots[0] == null
			or int(ai_xi_human_support_slots[0].get_instance_id()) != int(stored_key)
		):
			ai_xi_human_lane_memory.erase(stored_key)


# Score both space at the receiving boot and the ACTUAL passing corridor.
# A clear receiver behind a defender is not a free, safe triangle.
func _ai_xi_human_lane_clearance(destination: Vector2, anticipate: bool = false) -> float:
	return _ai_xi_human_lane_clearance_from(ball.carrier.global_position, destination, anticipate)


func _ai_xi_human_lane_clearance_from(
	origin: Vector2, destination: Vector2, anticipate: bool = false
) -> float:
	var corridor: Vector2 = destination - origin
	var length_sq: float = corridor.length_squared()
	var clearance: float = 500.0
	for rival in teams[1]:
		if rival.sent_off:
			continue
		var position_now: Vector2 = rival.global_position
		clearance = minf(clearance, _ai_xi_lane_point_gap(position_now, origin, corridor, length_sq, destination))
		# Forecast only observed movement over a short bounded horizon.
		# This is a positioning choice, never an interception or pickup buff.
		if (
			anticipate and rival.xi_collision_down_seconds <= 0.0
			and rival.velocity.length_squared() >= AI_XI_HUMAN_LANE_READ_MIN_SPEED * AI_XI_HUMAN_LANE_READ_MIN_SPEED
		):
			var projected: Vector2 = _ai_xi_project_defender(rival)
			clearance = minf(clearance, _ai_xi_lane_point_gap(projected, origin, corridor, length_sq, destination))
			# The defender can cross the corridor BETWEEN the two observed
			# endpoints. Check the bounded swept segment, excluding the same
			# initial carrier-pressure zone as the point-gap calculation.
			if clearance > 0.0 and length_sq >= 1.0:
				var crossing = Geometry2D.segment_intersects_segment(
					position_now, projected, origin + corridor * 0.16, destination
				)
				if crossing != null:
					clearance = 0.0
	return clearance


# Vision converts an existing leading outlet into a genuine sprint only
# when its observed marker is close, its forward path and the receiving
# lane are open, and the runner has enough stamina. Shared by both clubs.
# The recycler, defenders and manually controlled actor are never promoted.
# Preserve a viable short support. An advanced reader may instead seek
# a deeper receiving point when the ordinary outlet is too shallow or
# blocked. Only the existing lead runner can do this; the recycling
# outlet, byline cutback and explicit breakaway remain unchanged.
func _ai_xi_vision_run_destination(player: Footballer, base_target: Vector2) -> Vector2:
	if ai_xi_vision_run_memory.get("owner") != ball.carrier or ball.carrier == null:
		ai_xi_vision_run_memory.clear()
	if (
		match_team_size != 11 or ball.carrier == null or ball.carrier.team_id != player.team_id
		or player == controlled or player == ball.carrier or player.sent_off
		or player.scouting_vision < 85 or player.stamina < 25.0
		or not player.role in ["midfielder", "wing", "forward"]
		or player == xi_breakaway_runner or kickoff_active or set_piece_active or goal_restart_active
		or (player.team_id == 0 and _xi_human_byline_attack())
		or (player.team_id == 1 and _ai_xi_away_cutback_available(player))
	):
		if ai_xi_vision_run_memory.get("actor") == player:
			ai_xi_vision_run_memory.clear()
		return base_target
	var slots: Array = ai_xi_human_support_slots if player.team_id == 0 else ai_xi_support_rank_slots
	if slots.is_empty() or slots[0] != player:
		if ai_xi_vision_run_memory.get("actor") == player:
			ai_xi_vision_run_memory.clear()
		return base_target
	# Hold the chosen space while the support shape remains nearby. The
	# normal sprint gate still decides pace every tick, but nearing the
	# target or escaping the marker must not send the runner backwards.
	if ai_xi_vision_run_memory.get("actor") == player:
		var old_base: Vector2 = ai_xi_vision_run_memory["base"]
		var old_target: Vector2 = ai_xi_vision_run_memory["target"]
		if old_base.distance_to(base_target) <= 80.0 and _ai_xi_vision_support_run(player, old_target, true):
			return old_target
	ai_xi_vision_run_memory.clear()
	if _ai_xi_vision_support_run(player, base_target):
		return base_target
	# Try the smallest tactical change first, then either diagonal.
	# Each candidate is checked against the exact existing live sprint
	# gate, including opponent projection, stamina, lane and pitch.
	var forward := 1.0 if player.team_id == 0 else -1.0
	var side := 1.0 if player.home_position.y >= base_target.y else -1.0
	for offset: Vector2 in [Vector2(120.0 * forward, 0), Vector2(100.0 * forward, 90.0 * side), Vector2(100.0 * forward, -90.0 * side)]:
		var candidate := base_target + offset
		if _ai_xi_vision_support_run(player, candidate):
			ai_xi_vision_run_memory = {"owner": ball.carrier, "actor": player, "base": base_target, "target": candidate}
			return candidate
	return base_target


func _ai_xi_vision_support_run(player: Footballer, target: Vector2, continuing: bool = false) -> bool:
	if (
		match_team_size != 11 or ball.carrier == null or ball.carrier.team_id != player.team_id
		or player == ball.carrier or player == controlled or player.sent_off
		or player.xi_collision_down_seconds > 0.0 or player.contact_stun_seconds > 0.0
		or player.xi_slide_recovery_active() or player.action_lock_seconds > 0.0
		or player.scouting_vision < 80 or player.stamina < 25.0 or player.sprint_exhausted
		or not player.role in ["midfielder", "wing", "forward"]
		or kickoff_active or goal_restart_active or set_piece_active
	):
		return false
	var slots: Array = ai_xi_human_support_slots if player.team_id == 0 else ai_xi_support_rank_slots
	if slots.is_empty() or slots[0] != player:
		return false
	var origin: Vector2 = ball.carrier.global_position
	var travel: Vector2 = target - player.global_position
	var forward := 1.0 if player.team_id == 0 else -1.0
	var vision := clampf((float(player.scouting_vision) - 80.0) / 19.0, 0.0, 1.0)
	if travel.length() > 380.0 + 100.0 * vision or (not continuing and travel.length() < 90.0):
		return false
	if travel.x * forward < (-35.0 if continuing else 65.0) or (target.x - origin.x) * forward < 60.0:
		return false
	var travel_sq: float = maxf(1.0, travel.length_squared())
	if not match_pitch.has_point(target):
		return false
	# The deeper target is chosen AFTER the normal spacing pass. Reject
	# a teammate's occupied destination or crossing path before allowing
	# the sprint; otherwise a clever run could bunch up our own attackers.
	for teammate: Footballer in teams[player.team_id]:
		if teammate == player or teammate == ball.carrier or teammate.sent_off:
			continue
		for point: Vector2 in [teammate.global_position, _ai_xi_project_defender(teammate)]:
			if point.distance_to(target) < 82.0:
				return false
			var progress := (point - player.global_position).dot(travel) / travel_sq
			if progress > 0.18 and progress <= 1.0 and point.distance_to(player.global_position + travel * progress) < 46.0:
				return false
	var nearest_marker := INF
	var corridor: Vector2 = target - origin
	var corridor_sq := corridor.length_squared()
	for rival: Footballer in teams[1 - player.team_id]:
		if rival.sent_off:
			continue
		nearest_marker = minf(nearest_marker, rival.global_position.distance_to(player.global_position))
		# Current and observed projected positions must leave BOTH the
		# running lane and the pass corridor clear. No future inputs.
		var projected := _ai_xi_project_defender(rival)
		for point: Vector2 in [rival.global_position, projected]:
			if point.distance_to(target) < 110.0:
				return false
			# A marker already behind the runner is not an obstacle.
			var progress := (point - player.global_position).dot(travel) / travel_sq
			if progress > 0.12 and progress <= 1.0 and point.distance_to(player.global_position + travel * progress) < 55.0:
				return false
			if _ai_xi_lane_point_gap(point, origin, corridor, corridor_sq, target) < 70.0:
				return false
	return continuing or nearest_marker <= 140.0 + 40.0 * vision


func _ai_xi_lane_point_gap(
	point: Vector2, origin: Vector2, corridor: Vector2, length_sq: float, destination: Vector2
) -> float:
	var endpoint: float = point.distance_to(destination)
	if length_sq < 1.0:
		return endpoint
	var progress: float = clampf((point - origin).dot(corridor) / length_sq, 0.0, 1.0)
	# A defender pressing the carrier is not blocking every receiving
	# corridor. From 16% onward, however, the lane is truly contested.
	if progress <= 0.16:
		return endpoint
	return minf(endpoint, point.distance_to(origin + corridor * progress))


func _ai_xi_human_open_support_target(
	player: Footballer, base_target: Vector2
) -> Vector2:
	var key: int = int(player.get_instance_id())
	var remembered: Dictionary = ai_xi_human_lane_memory.get(key, {})
	var owner_id: int = int(ball.carrier.get_instance_id())
	var has_lane: bool = int(remembered.get("owner", -1)) == owner_id
	var baseline: float = _ai_xi_human_lane_clearance(base_target, true)
	if baseline >= AI_XI_HUMAN_LANE_MARKED:
		ai_xi_human_lane_memory.erase(key)
		return base_target
	var best: Vector2 = base_target
	var best_score: float = -INF
	var best_side: float = 0.0
	var retained: Vector2 = base_target
	var retained_score: float = -INF
	for side in [-1.0, 1.0]:
		var candidate: Vector2 = base_target + Vector2(
			AI_XI_SUPPORT_DIAGONAL_FORWARD,
			side * AI_XI_SUPPORT_DIAGONAL_WIDTH
		)
		if not match_pitch.has_point(candidate):
			continue
		var clearance: float = _ai_xi_human_lane_clearance(candidate, true)
		var score: float = clearance - absf(
			candidate.y - player.home_position.y
		) * 0.035
		if (
			has_lane and is_equal_approx(side, float(remembered.get("side", 0.0)))
			and clearance >= AI_XI_HUMAN_LANE_HOLD
		):
			retained = candidate
			retained_score = score
		if (
			clearance < AI_XI_HUMAN_LANE_SAFE
			or clearance - baseline < AI_XI_HUMAN_LANE_GAIN
		):
			continue
		if score > best_score:
			best = candidate
			best_score = score
			best_side = side
	if (
		retained_score > -INF
		and (best_side == 0.0 or best_score <= retained_score + AI_XI_HUMAN_LANE_SWITCH)
	):
		return retained
	if best_side != 0.0:
		ai_xi_human_lane_memory[key] = {"owner": owner_id, "side": best_side}
		return best
	ai_xi_human_lane_memory.erase(key)
	return base_target


# The second outlet is a safety valve, not another forward run. If its
# normal triangle is marked, try the shorter inward pass first, then a
# wider option on the SAME flank. Retain the original depth and never
# recruit a third player or manufacture an available receiving lane.
func _ai_xi_human_open_recycle_target(player: Footballer, base_target: Vector2) -> Vector2:
	var baseline: float = _ai_xi_human_lane_clearance(base_target, true)
	var origin: Vector2 = ball.carrier.global_position
	var flank: float = signf(base_target.y - origin.y)
	if baseline >= AI_XI_HUMAN_LANE_MARKED or is_zero_approx(flank):
		ai_xi_human_recycle_memory.clear()
		return base_target
	var actor_id: int = int(player.get_instance_id())
	var remembered_direction: float = 0.0
	if (
		int(ai_xi_human_recycle_memory.get("actor", -1)) == actor_id
		and is_equal_approx(float(ai_xi_human_recycle_memory.get("flank", 0.0)), flank)
	):
		remembered_direction = float(ai_xi_human_recycle_memory.get("direction", 0.0))
	# A small marker wobble must not undo an otherwise useful lateral run.
	# Retain only a viable, materially clearer corridor; a blocked lane
	# loses its protection immediately. The base opens at the marked threshold.
	for direction: float in [remembered_direction, -flank, flank]:
		if is_zero_approx(direction):
			continue
		var candidate: Vector2 = base_target + Vector2(
			0.0, direction * AI_XI_HUMAN_RECYCLE_LATERAL_STEP
		)
		if not match_pitch.has_point(candidate):
			continue
		if (candidate.y - origin.y) * flank < AI_XI_HUMAN_RECYCLE_MIN_WIDTH:
			continue
		var clearance: float = _ai_xi_human_lane_clearance(candidate, true)
		var minimum: float = (
			AI_XI_HUMAN_LANE_HOLD if is_equal_approx(direction, remembered_direction)
			else AI_XI_HUMAN_LANE_SAFE
		)
		if clearance >= minimum and clearance - baseline >= AI_XI_HUMAN_LANE_GAIN:
			ai_xi_human_recycle_memory = {
				"actor": actor_id, "flank": flank, "direction": direction
			}
			return candidate
	ai_xi_human_recycle_memory.clear()
	return base_target


# A shared flank contract keeps the base passing triangle open.
# The leading runner may still adjust its path to avoid actual markers.
func _ai_xi_triangle_side(lead_home_y: float, carrier_y: float, rank: int) -> float:
	var lead_side: float = 1.0 if lead_home_y >= carrier_y else -1.0
	return lead_side if rank == 0 else -lead_side


# Identical receiving geometry for a wide attack toward either goal.
func _ai_xi_cutback_target(owner: Footballer, rank: int) -> Vector2:
	var flank: float = 1.0 if owner.global_position.y >= match_pitch.get_center().y else -1.0
	var depth: float = XI_BYLINE_SPOT_DEPTH if rank == 0 else XI_BYLINE_EDGE_DEPTH
	return Vector2(
		match_pitch.end.x - depth if owner.team_id == 0 else match_pitch.position.x + depth,
		match_pitch.get_center().y + flank * (
			XI_BYLINE_SPOT_CENTRE_OFFSET if rank == 0 else -XI_BYLINE_EDGE_CENTRE_OFFSET
		)
	)


func _ai_xi_away_cutback_available(player: Footballer) -> bool:
	return (
		match_team_size == 11 and ball.carrier != null
		and ball.carrier.team_id == 1 and player.team_id == 1
		and not kickoff_active and not goal_restart_active and not set_piece_active
		and player.role in ["midfielder", "wing", "forward"]
		and player.global_position.distance_to(ball.carrier.global_position) <= XI_BYLINE_SUPPORT_REACH
		and ball.carrier.global_position.x <= match_pitch.position.x + XI_BYLINE_ATTACK_DEPTH
		and absf(ball.carrier.global_position.y - match_pitch.get_center().y) >= XI_BYLINE_ATTACK_WIDE
	)


func _ai_support_target(player: Footballer, reuse_human_assignment: bool = false):
	if ball.carrier == null:
		return player.home_position
	var forward: float = 1.0 if player.team_id == 0 else -1.0
	if match_team_size == 11 and player.team_id == 0:
		var human_rank: int = _ai_xi_human_support_rank(player, reuse_human_assignment)
		if human_rank >= 0:
			if player == xi_breakaway_runner and ball.carrier == xi_breakaway_owner:
				return xi_breakaway_target
			if _xi_human_byline_attack():
				var cutback: Vector2 = _ai_xi_cutback_target(ball.carrier, human_rank)
				return (
					_ai_xi_human_open_support_target(player, cutback)
					if human_rank == 0 else cutback
				)
			var lead_outlet: Footballer = ai_xi_human_support_slots[0]
			var lead_home_y: float = (
				lead_outlet.home_position.y if lead_outlet != null
				else player.home_position.y
			)
			var side: float = _ai_xi_triangle_side(lead_home_y, ball.carrier.global_position.y, human_rank)
			var triangle: Vector2 = ChessFootballMath.clamp_to_pitch(
				ball.carrier.global_position + Vector2(
					AI_XI_HUMAN_SUPPORT_FORWARD if human_rank == 0
					else -AI_XI_HUMAN_SUPPORT_RECYCLE,
					side * AI_XI_HUMAN_SUPPORT_WIDTH
				),
				match_pitch
			)
			# The lead runner seeks a passable open channel; the second
			# provides the safe recycle. Other teammates keep their lanes.
			return (
				_ai_xi_human_open_support_target(player, triangle)
				if human_rank == 0 else _ai_xi_human_open_recycle_target(player, triangle)
			)
	# Exactly two nearby XI CPU teammates create actual short passing
	# triangles (one ahead and one recycling behind). Everyone else keeps
	# the existing 4-3-3 lanes; they must run, never teleport, into support.
	var rank := _ai_xi_support_rank(player)
	if rank >= 0:
		if _ai_xi_away_cutback_available(player):
			ai_xi_support_lane_memory.erase(int(player.get_instance_id()))
			return _ai_xi_cutback_target(ball.carrier, rank)
		# Use the leading outlet's flank for BOTH slots, not the
		# recycling player's own home lane. Opposite homes used to
		# produce two targets on the same side of the carrier.
		var lead: Footballer = ai_xi_support_rank_slots[0]
		var lead_home_y: float = lead.home_position.y if lead != null else player.home_position.y
		var side: float = _ai_xi_triangle_side(lead_home_y, ball.carrier.global_position.y, rank)
		var triangle_target: Vector2 = ChessFootballMath.clamp_to_pitch(
			ball.carrier.global_position + Vector2(
				forward * (175.0 if rank == 0 else -145.0),
				side * 175.0,
			),
			match_pitch,
		)
		if rank == 1 and player.team_id == 1:
			# A former first support cannot resume an old diagonal if
			# it has been reassigned to the recycling outlet.
			ai_xi_support_lane_memory.erase(int(player.get_instance_id()))
		return (
			_ai_xi_open_lane_support_target(player, triangle_target)
			if rank == 0 else triangle_target
		)
	# The second outlet and other positions must not inherit stale run plans.
	if player.team_id == 1:
		ai_xi_support_lane_memory.erase(int(player.get_instance_id()))
	# Use distinct positional lanes rather than dragging all supporters into
	# the dribbler's path. A wider field is only useful when the AI exploits it.
	var lane_offset := 0.0
	match player.role:
		"defender":
			lane_offset = -190.0
		"midfielder":
			lane_offset = 40.0
		"wing":
			lane_offset = 240.0
		"forward":
			lane_offset = -110.0
	var role_push: float = 0.0
	if player.role == "defender":
		role_push = -55.0
	elif player.role == "wing":
		role_push = 65.0
	elif player.role == "forward":
		role_push = 95.0
	var target := Vector2(
		ball.carrier.global_position.x
			+ forward * (_ai_adaptive_support_forward() + role_push + absf(lane_offset) * 0.18),
		lerpf(player.home_position.y, ball.carrier.global_position.y + lane_offset, 0.26)
	)
	if match_team_size == 11:
		# Preserve the XI's genuine 4-3-3 rows and wide lanes while moving
		# support toward the ball. Never funnel ten teammates into one
		# narrow column, and do not alter the existing 5v5 support plan.
		# The two short outlets are not the whole attack. Move the other
		# rows with the actual ball carrier rather than anchoring midfield
		# and defenders to their kick-off positions. Shared by BOTH teams.
		# Defenders retain a deeper line; wide players preserve their lanes.
		var weight := xi_attacking_block_follow_weight(player.role)
		target.x = lerpf(player.home_position.x, target.x, weight)
		target.y = lerpf(player.home_position.y, ball.carrier.global_position.y, 0.18)
	return ChessFootballMath.clamp_to_pitch(target, match_pitch)

static func xi_attacking_block_follow_weight(role: String) -> float:
	match role:
		"defender":
			return 0.46
		"midfielder":
			return 0.58
		"wing", "forward":
			return 0.64
	return 0.36


func _nearest_opponent_to(player: Footballer) -> Footballer:
	var opponents: Array = teams[1 - player.team_id]
	var best: Footballer = null
	var best_distance := INF
	for opponent in opponents:
		if opponent.sent_off:
			continue
		var distance := player.global_position.distance_squared_to(opponent.global_position)
		if distance < best_distance:
			best_distance = distance
			best = opponent
	return best

func _update_keeper_ai(player: Footballer, delta: float) -> void:
	var away_from_goal := Vector2.RIGHT if player.team_id == 0 else Vector2.LEFT
	var keeper_key: int = int(player.get_instance_id())

	if ball.carrier == player:
		player.move_ai(delta, player.global_position, 0.5)
		if player.keeper_hold_active():
			keeper_distribution_started_at.erase(keeper_key)
			return
		if not keeper_distribution_started_at.has(keeper_key):
			keeper_distribution_started_at[keeper_key] = match_seconds
		var distribution_age := maxf(
			0.0,
			match_seconds - float(keeper_distribution_started_at.get(keeper_key, match_seconds)),
		)
		var plan := _keeper_distribution_plan(player, distribution_age)
		var kind := String(plan.get("kind", "hold"))
		if kind == "hold":
			return
		var outside_area := match_team_size == 11 and not _in_penalty_area(1 - player.team_id, player.global_position)
		player.play_action("shoot" if outside_area and kind == "clear" else "pass", 0.72)
		if audio_fx != null:
			if outside_area and kind == "clear":
				audio_fx.play_shot(0.9)
			else:
				audio_fx.play_pass()
		if kind == "short":
			var outlet: Footballer = plan.get("target")
			if outlet != null:
				ball.release(
					outlet.global_position - player.global_position,
					KEEPER_SHORT_PASS_POWER * player.pass_power_multiplier(),
					0.0, false, 0.0, true,
				)
		else:
			ball.release(
				Vector2(
					away_from_goal.x,
					float(plan.get("clear_y", 0.0)),
				),
				KEEPER_CLEAR_POWER,
				KEEPER_CLEAR_LIFT, false, 0.0, true,
			)
		keeper_distribution_started_at.erase(keeper_key)
		return

	keeper_distribution_started_at.erase(keeper_key)
	var sweep: Variant = _keeper_sweep_target(player)
	if sweep is Vector2:
		player.move_ai(delta, sweep, 1.0)
		return
	var threat_target := _keeper_defensive_target(player)
	var emergency := _keeper_reading_shot(player, threat_target.x)
	player.move_ai(delta, threat_target, 1.0 if emergency else KEEPER_TRACK_INTENSITY)


func _keeper_sweep_target(player: Footballer) -> Variant:
	if (
		match_team_size != 11 or ball.carrier != null or player.role != "keeper"
		or player.keeper_save_active() or player.keeper_hold_active()
		or kickoff_active or goal_restart_active or set_piece_active
		or ball.flight_height > FIRST_TOUCH_SLOW_MAX_HEIGHT
		or ball.velocity.length() > KEEPER_SWEEP_MAX_BALL_SPEED
	):
		return null
	var own_goal := ChessFootballMath.goal_center(1 - player.team_id, match_pitch)
	var forward := 1.0 if player.team_id == 0 else -1.0
	var target := ChessFootballMath.clamp_to_pitch(
		ball.global_position + ball.velocity * KEEPER_SWEEP_LEAD_SECONDS, match_pitch
	)
	var depth := (target.x - own_goal.x) * forward
	if depth < KEEPER_LINE_OFFSET or depth > ChessFootballMath.penalty_area_depth(match_pitch) + KEEPER_SWEEP_EXTRA_DEPTH:
		return null
	if absf(target.y - own_goal.y) > ChessFootballMath.penalty_area_half_width(match_pitch) + KEEPER_SWEEP_SIDE_MARGIN:
		return null
	var keeper_distance := player.global_position.distance_to(target)
	var vision_reach := clampf(680.0 + float(player.scouting_vision - 75) * 2.0, 620.0, 730.0)
	if keeper_distance > vision_reach:
		return null
	for rival in teams[1 - player.team_id]:
		if not rival.sent_off and rival.global_position.distance_to(target) + KEEPER_SWEEP_RIVAL_MARGIN < keeper_distance:
			return null
	for teammate in teams[player.team_id]:
		if teammate != player and not teammate.sent_off and teammate.global_position.distance_to(target) + KEEPER_SWEEP_TEAMMATE_MARGIN < keeper_distance:
			return null
	return target


# Positioning uses a modest near-post shuffle for distant play; close danger
# gets the full goal mouth. Incoming shots are read on the actual trajectory
# rather than by blindly following the current position of the ball.
func _keeper_defensive_target(player: Footballer) -> Vector2:
	var own_goal := ChessFootballMath.goal_center(1 - player.team_id, match_pitch)
	var facing_x := 1.0 if player.team_id == 0 else -1.0
	var reference := ball.carrier.global_position if ball.carrier != null else ball.global_position
	var danger_distance := absf(reference.x - own_goal.x)
	var mouth_limit := minf(
		ChessFootballMath.goal_half_width(match_pitch) * KEEPER_TRACK_Y_RATIO,
		KEEPER_TRACK_MAX_Y,
	)
	var coverage := clampf(1.0 - danger_distance / 1500.0, 0.23, 1.0)
	var tracked_y := own_goal.y + clampf(reference.y - own_goal.y, -mouth_limit, mouth_limit) * coverage
	var line_offset := KEEPER_LINE_OFFSET
	if ball.carrier != null and ball.carrier.team_id != player.team_id and danger_distance < KEEPER_PRESS_TRIGGER_DISTANCE:
		var pressure := 1.0 - danger_distance / KEEPER_PRESS_TRIGGER_DISTANCE
		line_offset = lerpf(KEEPER_LINE_OFFSET, KEEPER_PRESS_MAX_OFFSET, clampf(pressure, 0.0, 1.0))
	var line_x := own_goal.x + facing_x * line_offset
	if _keeper_reading_shot(player, line_x):
		var intercept_y := ball.global_position.y + (
			(line_x - ball.global_position.x) * ball.velocity.y / ball.velocity.x
		)
		# An obviously wide shot should not bait the goalkeeper out of position.
		if absf(intercept_y - own_goal.y) <= ChessFootballMath.goal_half_width(match_pitch) + KEEPER_GOAL_COVER_MARGIN:
			tracked_y = clampf(intercept_y, own_goal.y - mouth_limit, own_goal.y + mouth_limit)
	return Vector2(line_x, tracked_y)


func _keeper_reading_shot(player: Footballer, line_x: float) -> bool:
	if ball.carrier != null or ball.flight_height > KEEPER_SAVE_MAX_HEIGHT:
		return false
	var goal := ChessFootballMath.goal_center(1 - player.team_id, match_pitch)
	var facing_x := 1.0 if player.team_id == 0 else -1.0
	var shot_speed := -ball.velocity.x * facing_x
	return (
		shot_speed >= KEEPER_SHOT_READ_MIN_SPEED
		and (ball.global_position.x - line_x) * facing_x > 0.0
		and absf(ball.global_position.x - goal.x) <= KEEPER_SHOT_READ_DISTANCE * player.keeper_reflex_multiplier()
	)

func _keeper_pass_lane_clear(player: Footballer, teammate: Footballer) -> bool:
	var segment: Vector2 = teammate.global_position - player.global_position
	var segment_len_sq: float = segment.length_squared()
	if segment_len_sq <= 1.0:
		return false
	for opponent in teams[1 - player.team_id]:
		if opponent.sent_off:
			continue
		var relative: Vector2 = opponent.global_position - player.global_position
		var t: float = clampf(relative.dot(segment) / segment_len_sq, 0.0, 1.0)
		var closest: Vector2 = player.global_position + segment * t
		if opponent.global_position.distance_to(closest) < KEEPER_SHORT_PASS_LANE_CLEARANCE:
			return false
	return true

func _keeper_safe_outlet(player: Footballer) -> Footballer:
	var forward := 1.0 if player.team_id == 0 else -1.0
	var best: Footballer = null
	var best_score: float = -INF
	for teammate in teams[player.team_id]:
		if teammate == player or teammate.sent_off or teammate.role == "keeper":
			continue
		# A fallen XI teammate cannot receive or move to the ball yet.
		# Do not choose them as a safe outlet solely because the lane is open.
		if match_team_size == 11 and teammate.xi_collision_down_seconds > 0.0:
			continue
		var offset: Vector2 = teammate.global_position - player.global_position
		var distance: float = offset.length()
		if distance < 85.0 or distance > KEEPER_SHORT_PASS_MAX_DISTANCE:
			continue
		var nearest_opponent: Footballer = _nearest_opponent_to(teammate)
		var separation: float = INF
		if nearest_opponent != null:
			separation = teammate.global_position.distance_to(nearest_opponent.global_position)
		if separation < KEEPER_SHORT_PASS_MIN_SEPARATION:
			continue
		if not _keeper_pass_lane_clear(player, teammate):
			continue
		var progress: float = offset.x * forward
		var score: float = separation * 1.35 + progress * 0.55 - distance * 0.28 - absf(offset.y) * 0.10
		if score > best_score:
			best_score = score
			best = teammate
	return best

func _keeper_under_pressure(player: Footballer) -> bool:
	for opponent in teams[1 - player.team_id]:
		if opponent.sent_off:
			continue
		if player.global_position.distance_to(opponent.global_position) <= KEEPER_DISTRIBUTION_PRESSURE_RADIUS:
			return true
	return false

func _keeper_clear_y_bias(player: Footballer) -> float:
	var safest_y: float = 0.0
	var safest_score: float = -INF
	for teammate in teams[player.team_id]:
		if teammate == player or teammate.sent_off or teammate.role == "keeper":
			continue
		# As with short distribution, do not aim at an unavailable XI receiver.
		# If nobody is standing, retain the neutral forward clearance.
		if match_team_size == 11 and teammate.xi_collision_down_seconds > 0.0:
			continue
		var nearest_opponent := _nearest_opponent_to(teammate)
		var separation := 180.0
		if nearest_opponent != null:
			separation = teammate.global_position.distance_to(nearest_opponent.global_position)
		var vertical: float = teammate.global_position.y - player.global_position.y
		var score: float = separation - absf(vertical) * 0.08
		if score > safest_score:
			safest_score = score
			safest_y = clampf(vertical / 520.0, -0.48, 0.48)
	return safest_y

# Advisory, read-only snapshot for future authored keeper art. A plan
# can change before commitment; only ball.keeper_distribution_for proves
# release. Never latch a target, advance clocks or delay a human command.
func xi_keeper_distribution_preparation(player: Footballer) -> Dictionary:
	if (
		match_team_size != 11 or player == null or player.role != "keeper"
		or player.sent_off or player == controlled or ball.carrier != player
		or player.keeper_save_active() or player.xi_collision_down_seconds > 0.0
		or kickoff_active or set_piece_active or goal_restart_active or pause_menu_open
		or not _in_penalty_area(1 - player.team_id, player.global_position)
	):
		return {}
	var remaining := player.keeper_hold_seconds
	if remaining > 0.0:
		if remaining > XI_KEEPER_PREPARATION_SECONDS + 0.00001:
			return {}
		var plan := _keeper_distribution_plan(player, 0.0)
		var kind := String(plan.get("kind", "hold"))
		if kind == "hold":
			return {}
		return {"kind": "ground" if kind == "short" else "lifted",
			"phase": "hold", "remaining_seconds": remaining}
	var key := int(player.get_instance_id())
	if not keeper_distribution_started_at.has(key):
		return {}
	var age := maxf(0.0, match_seconds - float(keeper_distribution_started_at[key]))
	remaining = KEEPER_DISTRIBUTION_WAIT_SECONDS - age
	if remaining <= 0.0 or remaining > XI_KEEPER_PREPARATION_SECONDS + 0.00001:
		return {}
	# If an outlet appears or pressure triggers a release right now,
	# the existing AI must act immediately. Do not invent a wind-up.
	if _keeper_distribution_plan(player, age).get("kind") != "hold":
		return {}
	return {"kind": "lifted", "phase": "deadline", "remaining_seconds": remaining}


func _keeper_distribution_plan(player: Footballer, distribution_age: float) -> Dictionary:
	var outlet: Footballer = _keeper_safe_outlet(player)
	if outlet != null:
		return {"kind": "short", "target": outlet}
	if (match_team_size == 11 and not _in_penalty_area(1 - player.team_id, player.global_position)) or _keeper_under_pressure(player) or distribution_age >= KEEPER_DISTRIBUTION_WAIT_SECONDS:
		return {"kind": "clear", "clear_y": _keeper_clear_y_bias(player)}
	return {"kind": "hold"}

func _update_keeper_saves() -> void:
	if ball.carrier != null:
		return
	for team_id in range(2):
		var keeper: Footballer = teams[team_id][0]
		if _keeper_try_save(keeper):
			return

# A saved shot is spectacular only when the real ball arrives fast and
# substantially off the keeper's body. A fast pass or a lingering loose ball
# must never earn the larger crowd cheer.
func _is_spectacular_keeper_save(keeper: Footballer) -> bool:
	# A fast ball sweeping *across* the area is not a driven shot at goal.
	var goalward_speed := ball.velocity.x if keeper.team_id == 1 else -ball.velocity.x
	return (
		ball.last_release_was_shot
		and ball.shot_flight_seconds <= 3.0
		and goalward_speed >= KEEPER_SPECTACULAR_MIN_GOALWARD_SPEED
		and absf(ball.global_position.y - keeper.global_position.y)
			>= KEEPER_SPECTACULAR_MIN_DIVE_OFFSET
	)

func _keeper_try_save(keeper: Footballer) -> bool:
	if keeper.sent_off or keeper.role != "keeper" or ball.carrier != null:
		return false
	if keeper.keeper_dive_recovery_active():
		return false
	if match_team_size == 11 and not _in_penalty_area(1 - keeper.team_id, ball.global_position):
		return false
	if ball.velocity.length() < KEEPER_SAVE_MIN_SPEED:
		return false

	var pitch := match_pitch
	if ball.global_position.x < pitch.position.x or ball.global_position.x > pitch.end.x:
		return false

	var moving_toward_goal := ball.velocity.x < -60.0 if keeper.team_id == 0 else ball.velocity.x > 60.0
	if not moving_toward_goal:
		return false

	var own_goal := ChessFootballMath.goal_center(1 - keeper.team_id, match_pitch)
	if absf(ball.global_position.y - own_goal.y) > ChessFootballMath.goal_half_width(match_pitch) + KEEPER_SAVE_Y_MARGIN:
		return false
	if ball.flight_height > KEEPER_SAVE_MAX_HEIGHT:
		return false
	if keeper.global_position.distance_to(ball.global_position) > KEEPER_SAVE_RANGE * keeper.keeper_reflex_multiplier():
		return false

	var dive_direction := signf(ball.global_position.y - keeper.global_position.y)
	if absf(dive_direction) < 0.01:
		dive_direction = 1.0
	var spectacular_save := _is_spectacular_keeper_save(keeper)
	var legal_reach := KEEPER_SAVE_RANGE * keeper.keeper_reflex_multiplier()
	var lateral_extension := clampf(absf(ball.global_position.y - keeper.global_position.y) / legal_reach, 0.0, 1.0)
	keeper.begin_keeper_save(dive_direction, 0.58, lateral_extension)
	if audio_fx != null:
		audio_fx.play_keeper_save(spectacular_save)
	var hold_duration := KEEPER_HOLD_SECONDS
	if keeper.keeper_dive_recovery_active():
		hold_duration = maxf(hold_duration, keeper.keeper_save_total + 0.14)
	keeper.begin_keeper_hold(hold_duration)
	ball.record_keeper_shot_stop(keeper)
	ball.attach_to(keeper)
	# A human team's real save transfers input ownership before the next
	# AI tick. An already manually selected keeper retains that selection.
	if keeper.team_id == 0 and controlled != keeper:
		_select_player(keeper)
	return true

func _ai_live_pass_receiver() -> Footballer:
	if (
		ai_intended_pass_receiver == null
		or not is_instance_valid(ai_intended_pass_receiver)
		or ai_intended_pass_receiver.sent_off
		or (match_team_size == 11 and ai_intended_pass_receiver.xi_collision_down_seconds > 0.0)
		or match_seconds > ai_intended_pass_until
		or ball.carrier != null
	):
		ai_intended_pass_receiver = null
		return null
	return ai_intended_pass_receiver


# A ground pass should spend time crossing a real XI triangle. This is
# used by release, receiver lead and lane prediction, so all three see the
# same physical pace. Manual charged passes and 5v5 retain their power.
func _ai_xi_pass_power(distance: float, team_id: int = 1) -> float:
	# Short combinations should look like controlled ground passes, not
	# shots. Keep enough power for the far end of the legal ground range.
	# Prediction and release must use the SAME distance-scaled curve.
	if team_id == 1:
		return clampf(220.0 + distance * 1.40, 350.0, 900.0)
	return clampf(300.0 + distance * 1.30, 430.0, 1000.0)


func _ai_xi_pass_aim_point(passer: Footballer, receiver: Footballer) -> Vector2:
	if receiver.velocity.length() < AI_XI_PASS_RUN_MIN_SPEED:
		return receiver.global_position
	var separation: float = passer.global_position.distance_to(receiver.global_position)
	var launch_power: float = _ai_xi_pass_power(separation, passer.team_id) * passer.pass_power_multiplier()
	# A bounded first estimate of ground-ball travel time. Only the
	# receiver's current velocity is used: no speed buffs or future steering.
	var horizon: float = minf(
		separation / maxf(launch_power * 0.85, 1.0),
		AI_XI_PASS_RUN_LEAD_MAX_SECONDS
	)
	var lead: Vector2 = (
		receiver.velocity * horizon
	).limit_length(AI_XI_PASS_RUN_LEAD_MAX_DISTANCE)
	return ChessFootballMath.clamp_to_pitch(receiver.global_position + lead, match_pitch)


func _ai_xi_pass_lane_clear(passer: Footballer, receiver: Footballer) -> bool:
	var destination: Vector2 = _ai_xi_pass_aim_point(passer, receiver)
	var segment: Vector2 = destination - passer.global_position
	var length_sq: float = segment.length_squared()
	if length_sq < 1.0:
		return false
	for opponent in teams[1 - passer.team_id]:
		if opponent.sent_off:
			continue
		# Never pass straight into a closely marked receiver, even when
		# the defender stands just beyond the nominal pass endpoint.
		if (
			opponent.global_position.distance_to(receiver.global_position) < AI_XI_PASS_RECEIVER_CLEARANCE
			or opponent.global_position.distance_to(destination) < AI_XI_PASS_RECEIVER_CLEARANCE
		):
			return false
		var relative: Vector2 = opponent.global_position - passer.global_position
		var t: float = clampf(relative.dot(segment) / length_sq, 0.0, 1.0)
		# A marker *behind* the passer is pressure, not an interception.
		if t < 0.12:
			continue
		var closest: Vector2 = passer.global_position + segment * t
		if opponent.global_position.distance_to(closest) < AI_XI_PASS_LANE_CLEARANCE:
			return false
		if opponent.velocity.length_squared() < 1.0:
			continue
		# A defender crossing the corridor may reach it before this ground
		# pass does. Predict only from the real movement already underway,
		# over a short horizon; this never alters anyone's physical reach.
		var pass_speed: float = _ai_xi_pass_power(sqrt(length_sq), passer.team_id) * passer.pass_power_multiplier()
		var flight_seconds: float = minf(
			sqrt(length_sq) * t / maxf(pass_speed * 0.85, 1.0),
			AI_XI_PASS_PREDICTION_MAX_SECONDS
		)
		var predicted: Vector2 = opponent.global_position + opponent.velocity * flight_seconds
		var predicted_t: float = clampf(
			(predicted - passer.global_position).dot(segment) / length_sq, 0.0, 1.0
		)
		if predicted_t < 0.12:
			continue
		var crossing: Vector2 = passer.global_position + segment * predicted_t
		if predicted.distance_to(crossing) < AI_XI_PASS_LANE_CLEARANCE:
			return false
	return true


# This gate is deliberately separate from the 0.28s CPU decision tick.
# Defensive thinking can remain agile without every first touch turning
# into an instant pass. Deterministic, pressure-aware, no RNG or speed buffs.
func _ai_xi_pass_setup_seconds(
	player: Footballer, pressure_distance: float, forward_gain: float
) -> float:
	var cpu_opponent := match_team_size == 11 and player.team_id == 1
	if pressure_distance <= AI_XI_PASS_EMERGENCY_RADIUS:
		return CPU_XI_PASS_DANGER_DELAY if cpu_opponent else AI_XI_PASS_DANGER_DELAY
	if pressure_distance <= AI_XI_PASS_CLOSE_PRESS_RADIUS:
		return CPU_XI_PASS_CLOSE_DELAY if cpu_opponent else AI_XI_PASS_CLOSE_DELAY
	var settle: float = (
		(CPU_XI_PASS_GOOD_FORWARD_DELAY if forward_gain >= 180.0 else CPU_XI_PASS_BUILDUP_DELAY)
		if cpu_opponent else
		(AI_XI_PASS_GOOD_FORWARD_DELAY if forward_gain >= 180.0 else AI_XI_PASS_BUILDUP_DELAY)
	)
	# Central defenders take an extra look before recycling possession;
	# wide players have a shorter window for a promising forward ball.
	if player.role == "defender":
		settle += 0.12
	elif player.role == "midfielder":
		settle += 0.05
	return settle


# Only a genuine runner closing on a reachable triangle lane earns a
# brief extra read. Existing possession time is the timeout; no new timers
# or stopped dribbles. Defensive pressure always cancels the hesitation.
func _ai_xi_should_wait_for_support(
	player: Footballer, receiver: Footballer, pressure_distance: float
) -> bool:
	if (
		match_team_size != 11
		or ball.carrier != player
		or player == controlled
		or receiver == null or receiver == controlled
		or receiver.team_id != player.team_id
		or receiver.sent_off or receiver.xi_collision_down_seconds > 0.0
		or pressure_distance < AI_XI_PASS_PRESSURE_RADIUS
		or ball.possession_seconds >= AI_XI_SUPPORT_RUN_WAIT_MAX_SECONDS
	):
		return false
	# Both autonomous carriers can read their actual lead outlet.
	# Manual passes never enter this decision path.
	var rank: int = (
		_ai_xi_support_rank(receiver) if player.team_id == 1
		else _ai_xi_human_support_rank(receiver)
	)
	if rank != 0:
		return false
	var target: Vector2 = _ai_support_target(receiver)
	var remaining: Vector2 = target - receiver.global_position
	if (
		remaining.length() < AI_XI_SUPPORT_RUN_WAIT_DISTANCE
		or receiver.velocity.length() < AI_XI_PASS_RUN_MIN_SPEED
	):
		return false
	return receiver.velocity.normalized().dot(remaining.normalized()) > AI_XI_SUPPORT_RUN_ALIGN_MIN


# Check the real aperture between BOTH goalposts from the ball carrier.
# A narrow byline angle should favor the existing pass/carry path, while a
# central chance keeps the same shot power, direction, and keeper mechanics.
# A CPU pass can miss its intended foot by a few degrees, especially
# when rushed by a real defender. This influences release direction only:
# no teleport, ball magnetism, hidden speed boost or AI foresight.
# Rolls are explicit so realistic error bounds can be smoke-tested.
func _ai_xi_pass_aim_error_degrees(
	player: Footballer, pressure_distance: float,
	chance_roll: float, direction_roll: float
) -> float:
	if match_team_size != 11 or player.team_id != 1:
		return 0.0
	var stress: float = (
		1.0 if pressure_distance <= AI_XI_PASS_CLOSE_PRESS_RADIUS
		else AI_XI_PASS_CALM_ERROR_MULTIPLIER
	)
	# Individual passing ability matters a little, but never makes a
	# footballer infallible, even in Expert or with top scouting stats.
	var skill_factor: float = clampf(
		1.0 - float(player.scouting_passing - 75) * 0.003, 0.90, 1.12
	)
	if chance_roll >= float(quick_difficulty_profile["pass_error"]) * stress * skill_factor:
		return 0.0
	return float(quick_difficulty_profile["pass_error_degrees"]) * stress * clampf(
		direction_roll, -1.0, 1.0
	)


# Some XI CPU passes arrive short or too strong even when the aim is good.
# Pressure magnifies a single release-time mis-hit; calm balls usually retain
# nominal pace. Only the physical launch speed changes, never ball friction,
# flight, player movement, interception rules or the chosen receiver.
func _ai_xi_pass_power_error_ratio(
	player: Footballer, pressure_distance: float,
	chance_roll: float, power_roll: float
) -> float:
	if match_team_size != 11 or player.team_id != 1:
		return 0.0
	var stress: float = (
		1.0 if pressure_distance <= AI_XI_PASS_CLOSE_PRESS_RADIUS
		else AI_XI_PASS_CALM_ERROR_MULTIPLIER
	)
	var skill_factor: float = clampf(
		1.0 - float(player.scouting_passing - 75) * 0.003, 0.90, 1.12
	)
	if chance_roll >= float(quick_difficulty_profile["pass_power_error"]) * stress * skill_factor:
		return 0.0
	return float(quick_difficulty_profile["pass_power_error_ratio"]) * stress * clampf(
		power_roll, -1.0, 1.0
	)


func _ai_xi_has_shot_angle(player: Footballer, goal: Vector2) -> bool:
	var goalward: float = 1.0 if player.team_id == 0 else -1.0
	if (goal.x - player.global_position.x) * goalward <= 0.0:
		return false
	var upper: Vector2 = Vector2(
		goal.x, goal.y - ChessFootballMath.goal_half_width(match_pitch)
	) - player.global_position
	var lower: Vector2 = Vector2(
		goal.x, goal.y + ChessFootballMath.goal_half_width(match_pitch)
	) - player.global_position
	return absf(rad_to_deg(upper.angle_to(lower))) >= AI_XI_SHOT_MIN_MOUTH_ANGLE_DEGREES


# An outfielder directly in today's shot corridor is a risk, not a
# guaranteed save: loft and movement are left to normal ball physics.
# Never read a defender's future input, nor count the keeper as a blocker.
func _ai_xi_shot_lane_blocked(player: Footballer, shot_target: Vector2) -> bool:
	var segment: Vector2 = shot_target - player.global_position
	var squared_length: float = segment.length_squared()
	if squared_length < 1.0:
		return false
	for defender in teams[1 - player.team_id]:
		if defender.sent_off or defender.role == "keeper":
			continue
		var offset: Vector2 = defender.global_position - player.global_position
		var fraction: float = offset.dot(segment) / squared_length
		# Do not count opponents behind the ball or beyond the goal.
		if fraction <= 0.12 or fraction >= 0.92:
			continue
		var nearest: Vector2 = player.global_position + segment * fraction
		if defender.global_position.distance_squared_to(nearest) <= (
			AI_XI_SHOT_LANE_BLOCK_RADIUS * AI_XI_SHOT_LANE_BLOCK_RADIUS
		):
			return true
	return false


# Explicit roll keeps the perception contract testable without flaky RNG
# tests. Gameplay supplies a fresh random value ONLY for a blocked lane.
# Even Expert can misjudge; no difficulty receives perfect pitch vision.
func _ai_xi_reads_shot_blocker(roll: float) -> bool:
	return roll < float(quick_difficulty_profile["shot_read"])


func _ai_attack(player: Footballer) -> void:
	if ball.carrier != player:
		return
	var goal := ChessFootballMath.goal_center(player.team_id, match_pitch)
	var goal_distance := player.global_position.distance_to(goal)
	var shot_available: bool = (
		goal_distance < AI_SHOOT_DISTANCE * float(quick_difficulty_profile["shoot"])
		and (match_team_size != 11 or _ai_xi_has_shot_angle(player, goal))
	)
	var defending_keeper: Footballer = teams[1 - player.team_id][0]
	var aim_y := goal.y + (-70.0 if defending_keeper.global_position.y > goal.y else 70.0)
	var shot_target := Vector2(goal.x, aim_y)
	if (
		shot_available
		and match_team_size == 11
		and _ai_xi_shot_lane_blocked(player, shot_target)
	):
		# A footballer can overlook an obvious defender. Difficulty changes
		# the chance of SEEING the obstacle, not accuracy or ball physics.
		shot_available = not _ai_xi_reads_shot_blocker(randf())
	if shot_available:
		player.play_action("shoot", 0.78)
		var distance_ratio := clampf(goal_distance / AI_SHOOT_DISTANCE, 0.0, 1.0)
		var shot_power := lerpf(AI_SHOT_MIN_POWER, AI_SHOT_MAX_POWER, distance_ratio) * player.shot_power_multiplier()
		var profile_ratio := lerpf(0.18, 0.82, distance_ratio)
		var shot_lift := _shot_lift_from_ratio(profile_ratio)
		if audio_fx != null:
			audio_fx.play_shot(profile_ratio)
		_record_ai_pressure(player.team_id, 2.0)
		ball.release(shot_target - player.global_position, shot_power, shot_lift, true)
		return

	var threat := _nearest_opponent_to(player)
	var pressure_distance: float = INF
	if threat != null:
		pressure_distance = player.global_position.distance_to(threat.global_position)

	var target := _best_ai_pass_target(player)
	if target == null:
		if match_team_size == 11 and player != controlled:
			if ai_xi_no_safe_pass_owner != player:
				ai_xi_no_pass_escape_side = 0.0
			ai_xi_no_safe_pass_owner = player
		return
	if match_team_size == 11:
		ai_xi_no_safe_pass_owner = null
		ai_xi_no_pass_escape_side = 0.0
	var pass_destination: Vector2 = target.global_position
	if match_team_size == 11:
		pass_destination = _ai_xi_pass_aim_point(player, target)
	var forward := 1.0 if player.team_id == 0 else -1.0
	var forward_gain := (pass_destination.x - player.global_position.x) * forward
	# A defender 200 units away is a reason to carry and read the play,
	# not to dump the ball backwards. Only a close XI challenge forces
	# an otherwise unproductive sideways/recycling pass.
	var pressured := pressure_distance < (
		AI_XI_PASS_CLOSE_PRESS_RADIUS
		if match_team_size == 11 else _ai_adaptive_pressure_radius()
	)
	var useful_gain := forward_gain > (
		AI_XI_PASS_FORWARD_GAIN if match_team_size == 11 else _ai_adaptive_forward_pass_gain()
	)
	if pressured or useful_gain:
		if match_team_size == 11:
			var setup_seconds: float = _ai_xi_pass_setup_seconds(
				player, pressure_distance, forward_gain
			)
			if (
				ball.possession_seconds < setup_seconds
				or _ai_xi_should_wait_for_support(player, target, pressure_distance)
			):
				# Carry at normal physical speed while the support run
				# develops. Pressure or elapsed time always releases it.
				return
		# Decide between two similarly good *legal* lanes only at kick
		# time. The earlier setup/support decision remains stable, not a
		# fresh lottery on every movement frame. One real ball, one target.
		if match_team_size == 11 and player.team_id == 1:
			var chosen: Footballer = _best_ai_pass_target(player, randf())
			if chosen != null:
				target = chosen
				pass_destination = _ai_xi_pass_aim_point(player, chosen)
		player.play_action("pass", 0.72)
		if audio_fx != null:
			audio_fx.play_pass()
		var pass_power := 540.0
		if match_team_size == 11:
			# Reach depends on the real distance and the same pace used
			# by the receiver and lane forecasts.
			var distance: float = player.global_position.distance_to(pass_destination)
			pass_power = _ai_xi_pass_power(distance, player.team_id)
			ai_intended_pass_receiver = target
			ai_intended_pass_until = match_seconds + AI_XI_PASS_RECEIVER_SECONDS
		# XI releases from the actual first-touch ball position, just as
		# the manual charged pass does. Keep 5v5 and release errors intact.
		var kick_origin: Vector2 = ball.global_position if match_team_size == 11 else player.global_position
		var kick_direction: Vector2 = pass_destination - kick_origin
		if kick_direction.length_squared() < 0.001:
			kick_direction = Vector2.RIGHT if player.team_id == 0 else Vector2.LEFT
		if match_team_size == 11 and player.team_id == 1:
			# One release-time error: once kicked, the physical ball keeps
			# its real trajectory. Do not modify target selection or teammates.
			var error_degrees: float = _ai_xi_pass_aim_error_degrees(
				player, pressure_distance, randf(), randf_range(-1.0, 1.0)
			)
			kick_direction = kick_direction.rotated(deg_to_rad(error_degrees))
			# An independent bounded first-touch power error may underhit or
			# overhit this physical pass. Never adjust the ball in flight.
			var power_error_ratio: float = _ai_xi_pass_power_error_ratio(
				player, pressure_distance, randf(), randf_range(-1.0, 1.0)
			)
			pass_power *= 1.0 + power_error_ratio
		ball.release(kick_direction, pass_power * player.pass_power_multiplier())

# Passing is imperfect in DECISION as well as direction and power.
# A lower-ranked receiver is eligible only when the physical pass lane is
# clear and its current quality/progress are close to the first choice.
# A provided roll is explicit for deterministic tests; -1 means keep the
# historical best receiver for callers merely inspecting the formation.
func _ai_xi_prefers_second_pass(
	player: Footballer, score_gap: float, best_progress: float,
	second_progress: float, roll: float
) -> bool:
	return (
		match_team_size == 11
		and player.team_id == 1
		and roll >= 0.0
		and score_gap >= 0.0
		and score_gap <= AI_XI_PASS_SECOND_SCORE_MARGIN
		and second_progress >= AI_XI_PASS_SECOND_MIN_FORWARD
		and best_progress - second_progress <= AI_XI_PASS_SECOND_PROGRESS_MARGIN
		and roll < float(quick_difficulty_profile["pass_second_choice"])
	)


func _best_ai_pass_target(
	player: Footballer, choice_roll: float = -1.0
) -> Footballer:
	var forward: float = 1.0 if player.team_id == 0 else -1.0
	var best: Footballer = null
	var best_score: float = -INF
	var best_progress: float = 0.0
	var second: Footballer = null
	var second_score: float = -INF
	var second_progress: float = 0.0
	for teammate in teams[player.team_id]:
		if teammate == player or teammate.sent_off or teammate.role == "keeper":
			continue
		if match_team_size == 11 and teammate.xi_collision_down_seconds > 0.0:
			continue
		var destination: Vector2 = teammate.global_position
		if match_team_size == 11:
			destination = _ai_xi_pass_aim_point(player, teammate)
		var offset: Vector2 = destination - player.global_position
		var distance: float = offset.length()
		if match_team_size == 11:
			# A real ground ball at legal charge power cannot bridge the
			# entire 4-3-3 in one kick. Prefer reachable triangles.
			if (
				distance < AI_XI_PASS_MIN_DISTANCE
				or distance > AI_XI_PASS_MAX_DISTANCE
				or not _ai_xi_pass_lane_clear(player, teammate)
			):
				continue
		else:
			if distance < 90.0 or distance > 560.0:
				continue
		var progress: float = offset.x * forward
		var nearest_opponent: Footballer = _nearest_opponent_to(teammate)
		var separation: float = 240.0
		if nearest_opponent != null:
			separation = teammate.global_position.distance_to(nearest_opponent.global_position)
		var score_value: float = progress * 1.8 + separation * 0.55 - absf(offset.y) * 0.18 - distance * 0.12
		if match_team_size == 11:
			# Preserve width without mistaking a very long, risky pass
			# for superior collective play.
			score_value = progress * 1.25 + minf(separation, 260.0) * 0.45 - absf(offset.y) * 0.07 - distance * 0.15
		if score_value > best_score:
			second = best
			second_score = best_score
			second_progress = best_progress
			best_score = score_value
			best_progress = progress
			best = teammate
		elif score_value > second_score:
			second = teammate
			second_score = score_value
			second_progress = progress
	if second != null and _ai_xi_prefers_second_pass(
		player, best_score - second_score, best_progress,
		second_progress, choice_roll
	):
		return second
	return best

func _pass_from(player: Footballer, input_direction: Vector2) -> void:
	player.play_action("pass", 0.72)
	if audio_fx != null:
		audio_fx.play_pass()
	var target := _best_pass_target(player, input_direction)
	if target == null:
		var fallback := input_direction if input_direction.length_squared() > 0.001 else Vector2.RIGHT
		ball.release(fallback, 470.0 * player.pass_power_multiplier(), 0.0, false, 0.0, not set_piece_active and not kickoff_active and not goal_restart_active)
		return
	ball.release(target.global_position - player.global_position, 540.0 * player.pass_power_multiplier(), 0.0, false, 0.0, not set_piece_active and not kickoff_active and not goal_restart_active)

func _human_pass_aim_point(passer: Footballer, receiver: Footballer, power: float) -> Vector2:
	var destination: Vector2 = receiver.global_position
	if (
		match_team_size != 11 or receiver.role == "keeper"
		or receiver.velocity.length_squared() < XI_HUMAN_PASS_LEAD_MIN_SPEED * XI_HUMAN_PASS_LEAD_MIN_SPEED
	):
		return destination
	# Match the ground-ball release speed and 60 Hz friction. Forecast a
	# conservative fraction of travel time, not a magical intercept. The
	# existing 300ms / 72-unit limits remain unchanged.
	var origin: Vector2 = ball.global_position if ball.carrier == passer else passer.global_position
	var speed: float = maxf(minf(power * passer.pass_power_multiplier(), ball.max_speed), 0.0)
	var travelled: float = 0.0
	var elapsed: float = 0.0
	const STEP := 1.0 / 60.0
	const LEAD_FRACTION := 0.55
	while elapsed * LEAD_FRACTION < XI_HUMAN_PASS_LEAD_SECONDS:
		elapsed += STEP
		travelled += speed * STEP
		var horizon: float = minf(XI_HUMAN_PASS_LEAD_SECONDS, elapsed * LEAD_FRACTION)
		var projected: Vector2 = ChessFootballMath.clamp_to_pitch(
			destination + (receiver.velocity * horizon).limit_length(XI_HUMAN_PASS_LEAD_DISTANCE), match_pitch)
		if travelled >= origin.distance_to(projected):
			return projected
		speed *= ball.fast_ball_friction if speed >= FootballBall.FAST_BALL_THRESHOLD else ball.friction
		if speed < 4.0:
			speed = 0.0
	return ChessFootballMath.clamp_to_pitch(
		destination + (receiver.velocity * XI_HUMAN_PASS_LEAD_SECONDS).limit_length(XI_HUMAN_PASS_LEAD_DISTANCE), match_pitch)


# Only a live XI carrier has an authoritative foot contact. Legacy
# directional callers and other actors retain their centre-based origin.
func _xi_directional_pass_origin(player: Footballer) -> Vector2:
	if match_team_size == 11 and ball != null and ball.carrier == player:
		return ball.global_position
	return player.global_position


func _best_directional_pass_target(
	player: Footballer, input_direction: Vector2,
	charge_ratio: float = -1.0, current_target: Footballer = null
) -> Footballer:
	# Never curve a manually aimed pass toward a teammate outside the cone.
	# Preserve the legacy directional scoring for 5v5 and restarts.
	# Only a deliberate XI Space charge gets distance intent.
	var wanted := input_direction.normalized()
	if wanted.length_squared() < 0.001:
		wanted = Vector2.RIGHT if player.team_id == 0 else Vector2.LEFT
	var xi_charged := match_team_size == 11 and charge_ratio >= 0.0
	var origin: Vector2 = _xi_directional_pass_origin(player) if xi_charged else player.global_position
	var preferred_distance := lerpf(
		XI_HUMAN_PASS_SHORT_TARGET_DISTANCE,
		XI_HUMAN_PASS_LONG_TARGET_DISTANCE,
		clampf(charge_ratio, 0.0, 1.0)
	)
	var best: Footballer = null
	var best_score := -INF
	var incumbent_score := -INF
	for teammate in teams[player.team_id]:
		if teammate.sent_off or teammate == player:
			continue
		# Receiver availability is independent of charged-distance scoring.
		# XI directional restarts must also ignore fallen teammates.
		if match_team_size == 11 and teammate.xi_collision_down_seconds > 0.0:
			continue
		var offset: Vector2 = teammate.global_position - origin
		var distance := offset.length()
		if distance < 1.0:
			continue
		var alignment := wanted.dot(offset / distance)
		if alignment < PASS_MIN_TARGET_ALIGNMENT:
			continue
		var score_value := alignment * 800.0 - distance * 0.35
		if xi_charged:
			score_value = (
				alignment * 800.0
				- absf(distance - preferred_distance) * XI_HUMAN_PASS_DISTANCE_WEIGHT
			)
		if teammate == current_target:
			incumbent_score = score_value
		if score_value > best_score:
			best_score = score_value
			best = teammate
	# Preserve the player's choice under small positional jitter. A decisive
	# charge/aim change still switches; a target outside the cone never sticks.
	if xi_charged and incumbent_score > -INF and (
		best_score - incumbent_score < XI_HUMAN_PASS_SWITCH_MARGIN
	):
		return current_target
	return best


func _best_pass_target(player: Footballer, input_direction: Vector2) -> Footballer:
	var wanted := input_direction.normalized()
	if wanted.length_squared() < 0.001:
		wanted = Vector2.RIGHT if player.team_id == 0 else Vector2.LEFT
	var best: Footballer = null
	var best_score := -99999.0
	for teammate in teams[player.team_id]:
		if teammate.sent_off or teammate == player:
			continue
		var offset: Vector2 = teammate.global_position - player.global_position
		var distance: float = maxf(offset.length(), 1.0)
		var alignment := wanted.dot(offset / distance)
		var score_value := alignment * 800.0 - distance * 0.35
		if score_value > best_score:
			best_score = score_value
			best = teammate
	return best

func _best_teammate_ahead(player: Footballer) -> Footballer:
	var direction := Vector2.RIGHT if player.team_id == 0 else Vector2.LEFT
	return _best_pass_target(player, direction)

func _tackle_forward(tackler: Footballer) -> Vector2:
	# Once an XI boot commits, its active hitbox keeps that real launch
	# heading. Otherwise a defender's AI velocity can curve the contact
	# cone behind an attacker who has already cut to the other side.
	if (
		match_team_size == 11 and tackler.tackle_active()
		and tackler.xi_tackle_launch_heading.length_squared() > 0.5
	):
		return tackler.xi_tackle_launch_heading
	if tackler.velocity.length_squared() > 64.0:
		return tackler.velocity.normalized()
	var facing_x := -1.0 if tackler.visual != null and tackler.visual.flip_h else 1.0
	return Vector2(facing_x, 0.0)

# The live XI ball is physically at the foot, not at the torso.
# The moving E cut (and real sprint exit) already use that authoritative
# point. A planted E feint also moves the actual ball across the planted
# boot, so a CPU poke THROUGH the stationary torso must not teleport it.
# Keep F's risky long touch, keeper hands, running and legacy 5v5 unchanged.
# Normal body contacts/fouls and legitimate tackles still resolve normally.
func _tackle_contact_target(victim: Footballer) -> Vector2:
	if (
		match_team_size == 11 and ball.carrier == victim
		and victim.match_pitch == Formation.ELEVEN_PITCH_RECT
		and victim.role != "keeper"
		and (
			(
				victim.dribble_mode == "cut"
				and (victim.dribble_active() or victim.xi_cut_exit_run_seconds > 0.0)
			)
			or (
				victim.dribble_mode == "feint"
				and (victim.dribble_active() or victim.xi_feint_exit_run_seconds > 0.0)
			)
		)
	):
		return ball.global_position
	return victim.global_position


func _tackle_hitbox(
	tackler: Footballer,
	target_position: Vector2,
	aggressive_override: bool = false,
) -> Dictionary:
	var forward := _tackle_forward(tackler)
	var lateral_axis := Vector2(-forward.y, forward.x)
	var offset := target_position - tackler.global_position
	var forward_distance := offset.dot(forward)
	var lateral_distance := absf(offset.dot(lateral_axis))
	var aggressive := aggressive_override or tackler.tackle_aggressive_active()
	var speed_ratio := maxf(
		clampf(tackler.velocity.length() / maxf(tackler.base_speed, 1.0), 0.0, 1.35),
		tackler.tackle_momentum_ratio(),
	)
	var forward_reach := (
		TACKLE_HITBOX_FORWARD
		+ TACKLE_HITBOX_FORWARD_BONUS * speed_ratio
		+ (SLIDE_TACKLE_FORWARD_BONUS if aggressive else 0.0)
	)
	var legal_half_width := TACKLE_HITBOX_HALF_WIDTH + (SLIDE_TACKLE_HALF_WIDTH_BONUS if aggressive else 0.0)
	var inside := (
		forward_distance >= -TACKLE_HITBOX_BACK
		and forward_distance <= forward_reach
		and lateral_distance <= legal_half_width
	)
	var contact := (
		forward_distance >= -TACKLE_FOUL_BACK
		and forward_distance <= forward_reach + TACKLE_CONTACT_FORWARD_BONUS
		and lateral_distance <= TACKLE_FOUL_HALF_WIDTH + (SLIDE_TACKLE_HALF_WIDTH_BONUS if aggressive else 0.0)
	)
	# Keep the physical inside/contact/foul limits unchanged. Better
	# defenders convert a slightly larger *front-on* part to a clean poke.
	var clean_factor := tackler.clean_tackle_multiplier()
	var clean := (
		inside
		and forward_distance >= -4.0
		and forward_distance <= (TACKLE_CLEAN_FORWARD + TACKLE_HITBOX_FORWARD_BONUS * speed_ratio * 0.5) * clean_factor
		and lateral_distance <= TACKLE_CLEAN_HALF_WIDTH * clean_factor
	)
	# Normal standing tackles are deliberately forgiving: a glancing side contact
	# becomes a loose-ball duel instead of a whistle. Fouls are reserved for a
	# genuinely late/rear hit, a reckless high-speed side hit, or an aggressive slide
	# that fails to make a clean front-on challenge.
	var late_from_behind := forward_distance < -12.0
	var reckless_side_contact := (
		not clean
		and speed_ratio >= TACKLE_RECKLESS_SPEED_RATIO
		and lateral_distance > TACKLE_CLEAN_HALF_WIDTH + 2.0
	)
	var aggressive_miss := (
		aggressive
		and not clean
		and (
			forward_distance < 2.0
			or lateral_distance > TACKLE_CLEAN_HALF_WIDTH
			or forward_distance > TACKLE_CLEAN_FORWARD
		)
	)
	var foul := contact and (late_from_behind or reckless_side_contact or aggressive_miss)
	return {
		"aggressive": aggressive,
		"contact": contact,
		"inside": inside,
		"clean": clean,
		"foul": foul,
		"forward_distance": forward_distance,
		"lateral_distance": lateral_distance,
		"forward_reach": forward_reach,
	}

func _standing_tackle_body_reachable(tackler: Footballer, victim: Footballer, aggressive: bool = false) -> bool:
	if match_team_size != 11 or aggressive or tackler.tackle_aggressive_active():
		return true
	# Retain the proven 64-unit standing limit for ordinary challenges.
	# E cut/feint uses the actual displaced ball, but must obey that same
	# finite limit rather than bypassing reach altogether.
	var target := _tackle_contact_target(victim)
	return tackler.global_position.distance_squared_to(target) <= XI_STANDING_TACKLE_BODY_RANGE * XI_STANDING_TACKLE_BODY_RANGE


func _tackle_attempt_range(tackler: Footballer, aggressive_override: bool = false) -> float:
	var aggressive := aggressive_override or tackler.tackle_aggressive_active()
	return TACKLE_ATTEMPT_RANGE + (SLIDE_TACKLE_FORWARD_BONUS if aggressive else 0.0)


# On Normal, a defender must choose when to ATTEMPT a tackle instead of
# exploiting 60 perfect hitbox opportunities per second. Use the current
# possession's physical clock and the existing AI decision interval: no RNG,
# new timers or owner-leaking state. A clean contact remains legal between
# reads if a tackle was already launched. Hard/Expert/Easy, human tackles,
# loose-ball claims and legacy 5v5 keep their historical timing.
func _ai_xi_normal_tackle_read_due(victim: Footballer, delta: float) -> bool:
	if (
		match_team_size != 11
		or quick_difficulty != "normal"
		or victim.team_id != 0
		or ball.carrier != victim
	):
		return true
	var age: float = ball.possession_seconds
	if age < AI_XI_NORMAL_FIRST_TOUCH_REACTION:
		return false
	# Nearby tackle opportunities close quickly: read at 80% of the
	# general AI tactical interval, still far slower than a 60 Hz oracle.
	var interval: float = maxf(_ai_adaptive_decision_interval() * 0.80, 0.08)
	var previous: float = maxf(age - maxf(delta, 0.0), 0.0)
	return floori(age / interval) > floori(previous / interval)


# CPU XI Normal+ should KEEP CONTAINING until the defender has a real legal
# frontal contact. The old 94-unit approach radius could launch a tackle
# animation well before the narrow hitbox could reach the ball, applying
# 0.38s recovery and 1.1s cooldown without touching the attacker.
# Only the second cover insists on a clean poke: its job is to stay goal-side.
# Easy, 5v5 and manual tackles keep their established controls/rules.
func _ai_xi_tackle_commit_ready(
	tackler: Footballer, victim: Footballer, is_cover: bool
) -> bool:
	if tackler.team_id == 1 and not _ai_xi_dribble_tackle_read_ready(victim):
		return false
	if (
		match_team_size == 11
		and tackler.team_id == 1
		and victim.team_id == 0
		and quick_difficulty == "normal"
	):
		# The second defender covers instead of repeatedly attacking the
		# same fresh human touch. The first can still commit after a short,
		# possession-scoped reaction using the ordinary real hitbox.
		if is_cover or (
			ball.carrier == victim
			and ball.possession_seconds < AI_XI_NORMAL_FIRST_TOUCH_REACTION
		):
			return false
	# Both XI teams' autonomous defenders must see actual legal contact
	# before committing. Manual tackles do not call this decision gate.
	# Easy and legacy 5v5 keep their original timing/behavior.
	if match_team_size != 11 or quick_difficulty == "easy":
		return true
	if tackler.team_id == 0 and is_cover and not _ai_cpu_second_press_active(tackler, victim.global_position):
		return false
	# Hard used to commit at 2-3 physical frames into the touch; the human
	# could reclaim the glancing deflection well before a duel was over.
	# See the dribbler's actual first plant before choosing a real hitbox,
	# then challenge normally, including the second presser on Hard/Expert.
	if ball.carrier == victim and victim.team_id == 0:
		var first_touch_read := (
			AI_XI_HARD_FIRST_TOUCH_READ if quick_difficulty == "hard"
			else AI_XI_EXPERT_FIRST_TOUCH_READ if quick_difficulty == "expert"
			else 0.0
		)
		if ball.possession_seconds < first_touch_read:
			return false
	if (
		ball.carrier != victim
		or victim.team_id == tackler.team_id
		or tackler.sent_off
		or not tackler.can_tackle()
		or tackler.global_position.distance_to(victim.global_position)
			> _tackle_attempt_range(tackler)
	):
		return false
	if not _standing_tackle_body_reachable(tackler, victim):
		return false
	var hitbox: Dictionary = _tackle_hitbox(tackler, _tackle_contact_target(victim))
	return (
		bool(hitbox.get("inside", false))
		and not bool(hitbox.get("foul", false))
		and (not is_cover or bool(hitbox.get("clean", false)))
	)


func _auto_dribble_direction(player: Footballer) -> Vector2:
	var forward := Vector2.RIGHT if player.team_id == 0 else Vector2.LEFT
	var pressure_nearby := false
	for opponent in teams[1 - player.team_id]:
		if opponent.sent_off:
			continue
		if opponent.global_position.distance_to(player.global_position) <= DRIBBLE_AUTO_EVADE_RADIUS:
			pressure_nearby = true
			break
	if not pressure_nearby:
		return forward

	var pitch := match_pitch
	var candidates: Array[Vector2] = [
		(forward * 0.72 + Vector2.UP * 0.69).normalized(),
		(forward * 0.72 + Vector2.DOWN * 0.69).normalized(),
	]
	var best_direction := forward
	var best_score := -INF
	for candidate in candidates:
		var raw_target := player.global_position + candidate * DRIBBLE_AUTO_LOOKAHEAD
		var target := ChessFootballMath.clamp_to_pitch(raw_target, match_pitch)
		var unclamped_ratio := (
			target.distance_to(player.global_position)
			/ maxf(DRIBBLE_AUTO_LOOKAHEAD, 1.0)
		)
		var nearest_rival := INF
		for opponent in teams[1 - player.team_id]:
			if opponent.sent_off:
				continue
			nearest_rival = minf(
				nearest_rival,
				target.distance_to(opponent.global_position),
			)
		var sideline_clearance := minf(
			target.y - pitch.position.y,
			pitch.end.y - target.y,
		)
		var score := (
			minf(nearest_rival, 320.0)
			+ minf(sideline_clearance, 220.0) * DRIBBLE_AUTO_SIDELINE_WEIGHT
			+ unclamped_ratio * 80.0
		)
		if score > best_score:
			best_score = score
			best_direction = candidate
	return best_direction


# A straight E press must have a real SIDE step. A deliberate diagonal
# preserves the player's chosen line; an axial input selects the safer flank
# using only CURRENT rival positions and pitch bounds (no predicted AI moves).
# The actual footballer subsequently runs, pivots and accelerates in physics.
func _xi_contextual_cut_direction(player: Footballer, requested: Vector2) -> Vector2:
	if match_team_size != 11 or player.role == "keeper" or requested.length_squared() < 0.01:
		return requested
	var forward: Vector2 = requested.normalized()
	if minf(absf(forward.x), absf(forward.y)) > 0.22:
		return requested
	var lateral := Vector2(-forward.y, forward.x)
	var best := forward
	var best_score := -INF
	for side in [-1.0, 1.0]:
		# About 42 degrees: a football sidestep, not a tiny turn or 90°
		# teleport. It still uses the same live rival/field clearance.
		var candidate: Vector2 = (forward * 0.74 + lateral * side * 0.67).normalized()
		var aim: Vector2 = player.global_position + candidate * 140.0
		if not match_pitch.has_point(aim):
			continue
		var clearance := 300.0
		for rival in teams[1 - player.team_id]:
			if rival.sent_off:
				continue
			# A free destination does not make a cut safe if the runner
			# must cross a defender on the way there. Sample the planted
			# entry and lateral exit, including observed rival movement.
			for progress: float in [0.35, 0.65, 1.0]:
				var point: Vector2 = player.global_position.lerp(aim, progress)
				var rival_position: Vector2 = rival.global_position
				clearance = minf(clearance, point.distance_to(rival_position))
				if rival.xi_collision_down_seconds <= 0.0:
					var forecast: Vector2 = rival_position + (
						rival.velocity * (0.30 * progress)
					).limit_length(80.0)
					clearance = minf(clearance, point.distance_to(forecast))
		# If both lanes are equally clear, make the natural inward cut.
		var score: float = clearance - absf(aim.y - match_pitch.get_center().y) * 0.08
		if score > best_score:
			best_score = score
			best = candidate
	return best


# Recognize a real duel at the first planted E, not a scripted successful
# dribble. A defender ahead within one challenge distance is the witness.
func _arm_xi_cut_duel(owner: Footballer) -> void:
	xi_cut_duel_owner = null
	xi_cut_duel_defender = null
	if (
		match_team_size != 11 or owner.team_id != 0
		or ball.carrier != owner or owner.dribble_mode != "cut"
		or owner.dribble_direction.x <= 0.25
		or xi_breakaway_runner != null
	):
		return
	var closest: Footballer = null
	var closest_distance: float = INF
	for defender in teams[1]:
		if defender.sent_off or defender.role == "keeper":
			continue
		var relative: Vector2 = defender.global_position - owner.global_position
		if (
			relative.x < XI_CUT_DUEL_FORWARD_MIN
			or relative.x > XI_CUT_DUEL_FORWARD_MAX
			or absf(relative.y) > XI_CUT_DUEL_LATERAL_MAX
		):
			continue
		var distance: float = relative.length()
		if distance < closest_distance:
			closest = defender
			closest_distance = distance
	if closest == null:
		return
	xi_cut_duel_owner = owner
	xi_cut_duel_defender = closest
	xi_cut_duel_origin = owner.global_position
	xi_cut_duel_started_at = match_seconds


func _clear_xi_cut_duel() -> void:
	xi_cut_duel_owner = null
	xi_cut_duel_defender = null


func _clear_xi_breakaway() -> void:
	xi_breakaway_owner = null
	xi_breakaway_runner = null
	xi_breakaway_target = Vector2.ZERO
	xi_breakaway_until = 0.0


func _update_xi_cut_duel_followthrough() -> void:
	if xi_breakaway_runner != null and (
		match_team_size != 11 or ball.carrier != xi_breakaway_owner
		or controlled != xi_breakaway_owner
		or xi_breakaway_runner.sent_off
		or xi_breakaway_runner.xi_collision_down_seconds > 0.0
		or match_seconds > xi_breakaway_until
		or kickoff_active or goal_restart_active or set_piece_active
	):
		_clear_xi_breakaway()
	var owner: Footballer = xi_cut_duel_owner
	var defender: Footballer = xi_cut_duel_defender
	if owner == null:
		return
	if (
		match_team_size != 11 or defender == null
		or ball.carrier != owner or controlled != owner
		or owner.sent_off or defender.sent_off
		or owner.contact_stun_seconds > 0.0
		or owner.xi_collision_down_seconds > 0.0
		or match_seconds - xi_cut_duel_started_at > XI_CUT_WIN_MAX_SECONDS
		or kickoff_active or goal_restart_active or set_piece_active
	):
		_clear_xi_cut_duel()
		return
	var advanced: float = owner.global_position.x - xi_cut_duel_origin.x
	var passed: float = owner.global_position.x - defender.global_position.x
	var gap: float = absf(owner.global_position.y - defender.global_position.y)
	if (
		advanced < XI_CUT_WIN_FORWARD_GAIN
		or passed < XI_CUT_WIN_BEYOND_DEFENDER
		or gap < XI_CUT_WIN_LATERAL_CLEARANCE
	):
		return
	_clear_xi_cut_duel()
	# Winning a real duel is independent of whether a teammate can overlap.
	_show_action_feedback("¡REGATE GANADO!")
	# Only the CURRENT lead outlet can convert a won duel into an overlap.
	# If no reachable teammate or safe passing corridor exists, no prize.
	var lead: Footballer = null
	if _ai_xi_human_support_rank(owner) == -1:
		lead = ai_xi_human_support_slots[0]
	if (
		lead == null or lead.sent_off or lead == owner
		or lead.xi_collision_down_seconds > 0.0
	):
		return
	var selected: Vector2 = Vector2.ZERO
	var best_score: float = -INF
	var preferred_side: float = (
		1.0 if lead.home_position.y >= owner.global_position.y else -1.0
	)
	for side in [preferred_side, -preferred_side]:
		var candidate: Vector2 = owner.global_position + Vector2(
			XI_CUT_BREAKAWAY_FORWARD, side * XI_CUT_BREAKAWAY_WIDTH
		)
		if not match_pitch.has_point(candidate):
			continue
		var clearance: float = _ai_xi_human_lane_clearance(candidate)
		if clearance < XI_CUT_BREAKAWAY_CLEARANCE:
			continue
		var score: float = clearance - lead.global_position.distance_to(candidate) * 0.13
		if score > best_score:
			best_score = score
			selected = candidate
	if best_score == -INF:
		return
	xi_breakaway_owner = owner
	xi_breakaway_runner = lead
	xi_breakaway_target = selected
	xi_breakaway_until = match_seconds + XI_CUT_BREAKAWAY_RUN_SECONDS
	_show_action_feedback("¡REGATE GANADO! · DESMARQUE")


func _try_dribble(direction: Vector2, sprinting: bool = false) -> bool:
	if controlled == null or ball.carrier != controlled or controlled.keeper_dive_recovery_active():
		return false
	# On XI, a rejected E (cooldown/stun) must not eat an already-held
	# Space pass. An ACCEPTED E still overrides/cancels that pass normally.
	# Legacy 5v5 keeps its historical pre-attempt cancellation contract.
	if match_team_size != 11:
		_cancel_shot_charge()
		_cancel_pass_charge()
	var stationary: bool = (
		direction.length_squared() < 0.0324
		and controlled.velocity.length() < controlled.base_speed * 0.35
	)
	var kind := "burst" if sprinting else "feint" if stationary else "cut"
	var wanted := direction
	if wanted.length_squared() < 0.0324:
		wanted = _auto_dribble_direction(controlled)
	if kind == "cut" and match_team_size == 11:
		wanted = _xi_contextual_cut_direction(controlled, wanted)
	var started := controlled.start_dribble(wanted, kind)
	if started and match_team_size == 11:
		_cancel_shot_charge()
		_cancel_pass_charge()
		_arm_xi_cut_duel(controlled)
		_show_action_feedback(
			"AMAGO" if kind == "feint" else "TOQUE LARGO" if kind == "burst" else "RECORTE"
		)
	elif (
		match_team_size == 11 and not controlled.dribble_active()
		and controlled.dribble_cooldown_seconds > 0.0
		and controlled.contact_stun_seconds <= 0.0
		and controlled.xi_collision_down_seconds <= 0.0
		and controlled.action_lock_seconds <= 0.0
		and controlled.tackle_recovery_seconds <= 0.0
		and not controlled.sent_off
	):
		# Report a real rejected repeat, not a fictional failed duel.
		_show_action_feedback("REGATE · RECUPERANDO")
	return started


func _clear_xi_human_tackle_buffer() -> void:
	xi_buffered_tackle_actor = null
	xi_buffered_tackle_victim = null
	xi_buffered_tackle_until = 0.0
	xi_buffered_tackle_aggressive = false


func _queue_xi_human_tackle(
	tackler: Footballer, direction: Vector2, aggressive: bool
) -> bool:
	if (
		match_team_size != 11 or tackler != controlled
		or tackler.role == "keeper" or not tackler.can_tackle()
		or ball.carrier == null or ball.carrier.team_id == tackler.team_id
		or kickoff_active or goal_restart_active or set_piece_active
	):
		return false
	var offset: Vector2 = ball.carrier.global_position - tackler.global_position
	var distance: float = offset.length()
	var reach: float = _tackle_attempt_range(tackler, aggressive)
	# Only a genuinely EARLY button at the edge of a closing duel qualifies.
	# The original inside/contact hitbox is unchanged on execution.
	if distance <= reach or distance > reach + XI_HUMAN_TACKLE_BUFFER_EXTRA_RANGE:
		return false
	var intent: Vector2 = (
		direction if direction.length_squared() > 0.04 else tackler.velocity
	)
	if (
		intent.length_squared() < 0.04
		or intent.normalized().dot(offset / distance)
			< XI_HUMAN_TACKLE_BUFFER_APPROACH_DOT
	):
		return false
	xi_buffered_tackle_actor = tackler
	xi_buffered_tackle_victim = ball.carrier
	xi_buffered_tackle_until = match_seconds + XI_HUMAN_TACKLE_BUFFER_SECONDS
	xi_buffered_tackle_aggressive = aggressive
	return true


func _update_xi_human_tackle_buffer() -> void:
	var tackler: Footballer = xi_buffered_tackle_actor
	if tackler == null:
		return
	var victim: Footballer = xi_buffered_tackle_victim
	if (
		match_team_size != 11 or not is_instance_valid(tackler)
		or victim == null or not is_instance_valid(victim)
		or controlled != tackler or ball.carrier != victim
		or tackler.sent_off or victim.sent_off or not tackler.can_tackle()
		or kickoff_active or goal_restart_active or set_piece_active
		or match_seconds > xi_buffered_tackle_until
	):
		_clear_xi_human_tackle_buffer()
		return
	var aggressive: bool = xi_buffered_tackle_aggressive
	var distance: float = tackler.global_position.distance_to(victim.global_position)
	if distance > _tackle_attempt_range(tackler, aggressive):
		return
	# No queued tackle is allowed to consume a cooldown from a physically
	# impossible sideways contact. Once the real hitbox reaches, commit
	# using the EXACT same foul/clean/loose-ball logic as pressing E now.
	var hit: Dictionary = _tackle_hitbox(tackler, victim.global_position, aggressive)
	if not bool(hit.get("contact", false)) or not _standing_tackle_body_reachable(tackler, victim, aggressive):
		return
	_clear_xi_human_tackle_buffer()
	_try_tackle(tackler, aggressive)


# XI: Shift+E commits a physical slide only without possession.
# With the ball, E remains the normal contextual dribble. Legacy 5v5 unchanged.
func _handle_contextual_e(direction: Vector2, sprinting: bool) -> void:
	if controlled == null or controlled.sent_off:
		return
	var special := sprinting and match_team_size != 11
	_clear_xi_human_tackle_buffer()
	if controlled.has_ball:
		_try_dribble(direction, special)
	elif match_team_size == 11 and sprinting:
		if not (kickoff_active or goal_restart_active or set_piece_active or pause_menu_open) and (ball.carrier == null or ball.carrier.team_id != controlled.team_id):
			if controlled.start_xi_slide(direction):
				_show_action_feedback("SEGADA")
	else:
		if not _try_tackle(controlled, special):
			_queue_xi_human_tackle(controlled, direction, special)


# XI: F alone triggers the deliberate special, whether sprinting or not.
func _handle_contextual_special(direction: Vector2) -> void:
	if match_team_size != 11 or controlled == null or controlled.sent_off:
		return
	_clear_xi_human_tackle_buffer()
	if controlled.has_ball:
		_try_dribble(direction, true)
	else:
		if not _try_tackle(controlled, true):
			_queue_xi_human_tackle(controlled, direction, true)


func _try_tackle(tackler: Footballer, aggressive: bool = false, automatic: bool = false) -> bool:
	if ball.carrier == null or ball.carrier == tackler:
		return false
	var victim: Footballer = ball.carrier
	if victim.team_id == tackler.team_id or not tackler.can_tackle():
		return false

	var offset: Vector2 = victim.global_position - tackler.global_position
	if offset.length() > _tackle_attempt_range(tackler, aggressive):
		return false

	var hitbox := _tackle_hitbox(tackler, _tackle_contact_target(victim), aggressive)
	# Scope the experimental preparation beat to the moving cut/exit.
	# A planted feint already has a separate read/response contract.
	# Preserve that contract, ordinary running, F and manual tackles.
	var windup: float = (
		AI_XI_HARD_TACKLE_WINDUP_SECONDS
		if automatic and match_team_size == 11 and quick_difficulty == "hard"
		and tackler.team_id == 1 and victim.team_id == 0 and not aggressive
		and victim.dribble_mode == "cut"
		and (victim.dribble_active() or victim.xi_cut_exit_run_seconds > 0.0)
		else 0.0
	)
	if not tackler.start_tackle(aggressive, windup):
		return false
	if tackler == controlled and match_team_size == 11:
		_show_action_feedback("SEGADA" if aggressive else "ENTRADA")
	if not bool(hitbox.get("contact", hitbox.get("inside", false))):
		return false
	return _resolve_tackle_contact(tackler, victim, hitbox)

func _resolve_tackle_contact(
	tackler: Footballer,
	victim: Footballer,
	hitbox: Dictionary = {},
) -> bool:
	if not tackler.tackle_active() or ball.carrier != victim or tackler.xi_slide_committed:
		return false
	# Do not resolve the launch-frame hitbox: after the preparation beat
	# _update_active_tackle_contacts samples the LIVE geometry again.
	if tackler.tackle_contact_delay_seconds > 0.0:
		return false
	if victim.team_id == tackler.team_id:
		return false

	var offset: Vector2 = victim.global_position - tackler.global_position
	if offset.length() > _tackle_attempt_range(tackler):
		return false
	# Recheck live body distance even on launch or a delayed active tackle.
	# Applies equally to CPU, teammates and manual E; slide and legacy stay intact.
	if not _standing_tackle_body_reachable(tackler, victim):
		return false
	var resolved_hitbox := hitbox if not hitbox.is_empty() else _tackle_hitbox(tackler, _tackle_contact_target(victim))
	if not bool(resolved_hitbox.get("contact", resolved_hitbox.get("inside", false))):
		return false

	var push_direction := offset.normalized() if offset.length_squared() > 0.001 else _tackle_forward(tackler)
	var foul_spot := victim.global_position
	victim.receive_tackle_contact(push_direction)
	if audio_fx != null:
		audio_fx.play_tackle(bool(resolved_hitbox.get("foul", false)))

	if bool(resolved_hitbox.get("foul", false)):
		tackler.tackle_recovery_seconds = maxf(tackler.tackle_recovery_seconds, 0.85)
		_apply_foul_card(tackler, resolved_hitbox)
		pending_tackle_player = null
		pending_tackle_seconds = 0.0
		if audio_fx != null:
			audio_fx.play_whistle()
		var restart_kind := "PENALTI" if _in_penalty_area(victim.team_id, foul_spot) else "FALTA"
		var restart_spot := _penalty_spot(victim.team_id) if restart_kind == "PENALTI" else foul_spot
		_prepare_set_piece(restart_kind, victim.team_id, restart_spot)
		return true

	if bool(resolved_hitbox.get("clean", false)):
		# Deflect the ball out of the collision instead of straight underneath
		# the tackler. The short diagonal loose-ball beat makes a clean steal
		# readable before possession is consolidated.
		var lateral_sign := 1.0 if tackler.team_id == 0 else -1.0
		var lateral := Vector2(-push_direction.y, push_direction.x) * lateral_sign
		var steal_direction := (-push_direction * 0.72 + lateral * 0.69).normalized()
		ball.release(steal_direction, TACKLE_STEAL_POKE_POWER)
		pending_tackle_player = tackler
		pending_tackle_seconds = TACKLE_STEAL_DELAY
		return true

	var lateral := Vector2(-push_direction.y, push_direction.x)
	if tackler.velocity.length_squared() > 16.0:
		lateral = (tackler.velocity.normalized() * 0.70 + lateral * 0.30).normalized()
	ball.release(lateral, TACKLE_LOOSE_POKE_POWER)
	ball.block_glancing_reclaim(tackler, TACKLE_GLANCING_RECLAIM_DELAY)
	return true

func _foul_card_for(hitbox: Dictionary) -> String:
	if not bool(hitbox.get("aggressive", false)):
		return ""
	if float(hitbox.get("forward_distance", 0.0)) < RED_CARD_BEHIND_THRESHOLD:
		return "ROJA"
	return "AMARILLA"

func _apply_foul_card(tackler: Footballer, hitbox: Dictionary) -> String:
	var card := _foul_card_for(hitbox)
	if card == "":
		return ""
	if card == "ROJA":
		tackler.receive_red_card()
		card_notice = "ROJA · %s" % _team_name(tackler.team_id)
	else:
		var dismissed := tackler.receive_yellow_card()
		card_notice = (
			"SEGUNDA AMARILLA · ROJA · %s" % _team_name(tackler.team_id)
			if dismissed
			else "AMARILLA · %s" % _team_name(tackler.team_id)
		)
	if tackler.sent_off and tackler == controlled:
		_select_player(_nearest_player_to_ball(tackler.team_id))
	return card_notice

# Capture the start of the actual open-play physics interval, only if a
# committed slide can contact. Newly launched slides wait for real motion.
func _capture_xi_slide_contacts() -> Dictionary:
	if match_team_size != 11 or kickoff_active or set_piece_active or goal_restart_active:
		return {}
	var slides: Array[Footballer] = []
	for team in teams:
		for actor: Footballer in team:
			if actor.xi_slide_motion_active() and actor.tackle_contact_delay_seconds <= 0.0:
				slides.append(actor)
	if slides.is_empty():
		return {}
	var positions := {}
	for team in teams:
		for actor: Footballer in team:
			if not actor.sent_off:
				positions[actor] = actor.global_position
	return {"slides": slides, "positions": positions, "ball": ball.global_position,
		"carrier": ball.carrier, "height": ball.flight_height}


# Resolve the earliest eligible contact across the actual tick. A possession
# transition during this tick invalidates the ball segment (it may be a pass
# or a new attach). Bodies can still be struck off the ball. A completed
# contact consumes the slide, so a later tick cannot issue another card.
func _resolve_xi_slide_contacts(samples: Dictionary) -> bool:
	if samples.is_empty() or match_team_size != 11 or kickoff_active or goal_restart_active or set_piece_active:
		return false
	var positions: Dictionary = samples["positions"]
	var best_fraction := INF
	var best_slide: Footballer = null
	var best_victim: Footballer = null
	var best_kind := "none"
	var best_heading := Vector2.ZERO
	for slider: Footballer in samples["slides"]:
		if not slider.xi_slide_motion_active() or not positions.has(slider):
			continue
		var heading: Vector2 = slider.xi_tackle_launch_heading
		var start: Vector2 = positions[slider]
		var foot_start := start + heading * XI_SLIDE_FOOT_LEAD
		var foot_end := slider.global_position + heading * XI_SLIDE_FOOT_LEAD
		var ball_hit := INF
		if (
			ball.carrier == samples["carrier"] and float(samples["height"]) <= 12.0
			and ball.flight_height <= 12.0
			and (ball.carrier == null or (ball.carrier.team_id != slider.team_id and ball.carrier.role != "keeper"))
		):
			ball_hit = SlideContact.first_contact_fraction(foot_start, foot_end, samples["ball"],
				ball.global_position, XI_SLIDE_BALL_RADIUS)
		var body_hit := INF
		var body: Footballer = null
		for rival: Footballer in teams[1 - slider.team_id]:
			if rival.sent_off or not positions.has(rival):
				continue
			var fraction := SlideContact.first_contact_fraction(foot_start, foot_end, positions[rival],
				rival.global_position, XI_SLIDE_BODY_RADIUS)
			if fraction < body_hit:
				body_hit = fraction
				body = rival
		var kind := SlideContact.classify(ball_hit, body_hit)
		if kind == "none":
			continue
		var fraction := ball_hit if kind == "ball_first" else body_hit
		if fraction < best_fraction:
			best_fraction = fraction
			best_slide = slider
			best_victim = body if kind == "body_first" else null
			best_kind = kind
			best_heading = heading
	if best_slide == null:
		return false
	# Stop at contact; the existing recovery action remains locked.
	var impact_speed: float = best_slide.velocity.length()
	best_slide.tackle_active_seconds = 0.0
	best_slide.xi_slide_committed = false
	best_slide.xi_slide_launch_speed = 0.0
	best_slide.velocity = Vector2.ZERO
	if best_kind == "ball_first":
		ball.release(best_heading, TACKLE_STEAL_POKE_POWER)
		ball.last_touch_team_id = best_slide.team_id
		pending_tackle_player = best_slide
		pending_tackle_seconds = TACKLE_STEAL_DELAY
		if audio_fx != null:
			audio_fx.play_tackle(false)
		return true
	# Body first: foul even without possession. A fast rear challenge is
	# red; other committed body-first impacts are yellow, using the existing
	# second-yellow/dismissal and penalty/free-kick infrastructure.
	var foul_spot: Vector2 = best_victim.global_position
	var victim_heading: Vector2 = best_victim.velocity.normalized()
	if victim_heading.length_squared() < 0.5:
		victim_heading = Vector2.LEFT if best_victim.visual != null and best_victim.visual.flip_h else Vector2.RIGHT
	var slide_start: Vector2 = positions[best_slide]
	var victim_start: Vector2 = positions[best_victim]
	var behind := (slide_start - victim_start).normalized().dot(victim_heading) < -0.5
	var dangerous := behind and impact_speed >= best_slide.base_speed * 0.9
	best_victim.xi_collision_fall(best_heading, 0.65)
	_apply_foul_card(best_slide, {"aggressive": true, "forward_distance": -20.0 if dangerous else 20.0})
	pending_tackle_player = null
	pending_tackle_seconds = 0.0
	if audio_fx != null:
		audio_fx.play_tackle(true)
		audio_fx.play_whistle()
	var restart_kind := "PENALTI" if _in_penalty_area(best_victim.team_id, foul_spot) else "FALTA"
	_prepare_set_piece(restart_kind, best_victim.team_id,
		_penalty_spot(best_victim.team_id) if restart_kind == "PENALTI" else foul_spot)
	return true


func _update_active_tackle_contacts() -> void:
	if ball.carrier == null:
		return
	var victim: Footballer = ball.carrier
	for team in teams:
		for tackler in team:
			if tackler.sent_off:
				continue
			if tackler == victim or not tackler.tackle_active():
				continue
			if tackler.team_id == victim.team_id:
				continue
			if _resolve_tackle_contact(tackler, victim):
				return


# Deterministic contact only when the actively dribbling XI carrier runs
# INTO a real nearby opponent. Standing players, opposite-way pass-bys,
# tackles (including their referee path), F, 5v5 and keepers are excluded.
# No RNG, no expanded hitbox and no scripted defender teleport.
static func xi_dribble_body_outcome(distance: float, closing: float, rival_speed: float) -> String:
	if distance > XI_DRIBBLE_BODY_CONTACT_RADIUS or closing < XI_DRIBBLE_BODY_MIN_CLOSING_SPEED:
		return ""
	if distance > XI_DRIBBLE_BODY_FALL_RADIUS:
		return "brush"
	if closing >= XI_DRIBBLE_BODY_DOUBLE_FALL_CLOSING_SPEED and rival_speed >= 115.0:
		return "both_down"
	if closing >= XI_DRIBBLE_BODY_CARRIER_FALL_CLOSING_SPEED and rival_speed >= 165.0:
		return "carrier_down"
	if closing >= XI_DRIBBLE_BODY_FALL_CLOSING_SPEED and rival_speed < 165.0:
		return "defender_down"
	return "stumble"


func _update_xi_dribble_body_contacts() -> String:
	if match_team_size != 11 or ball.carrier == null:
		return ""
	var carrier: Footballer = ball.carrier
	if (
		carrier.sent_off or carrier.role == "keeper"
		or not carrier.dribble_active() or carrier.dribble_mode != "cut"
		or carrier.xi_collision_down_seconds > 0.0
		or carrier.xi_collision_guard_seconds > 0.0
	):
		return ""
	var progress := 1.0 - carrier.dribble_burst_seconds / maxf(carrier.dribble_duration_seconds, 0.001)
	if progress < 0.22 or progress > 0.83:
		return ""
	# Closest valid human-sized opponent wins the contact, exactly once.
	var victim: Footballer = null
	var best_distance := XI_DRIBBLE_BODY_CONTACT_RADIUS + 1.0
	var outcome := ""
	for rival in teams[1 - carrier.team_id]:
		if (
			rival.sent_off or rival.role == "keeper"
			or rival.tackle_active() or rival.xi_collision_guard_seconds > 0.0
			or rival.xi_collision_down_seconds > 0.0
		):
			continue
		var separation: Vector2 = rival.global_position - carrier.global_position
		var distance: float = separation.length()
		if distance >= best_distance or distance <= 0.001:
			continue
		var closing: float = (carrier.velocity - rival.velocity).dot(separation / distance)
		var kind := xi_dribble_body_outcome(distance, closing, rival.velocity.length())
		if kind == "":
			continue
		victim = rival
		best_distance = distance
		outcome = kind
	if victim == null:
		return ""
	var impact: Vector2 = (victim.global_position - carrier.global_position).normalized()
	# Both actors pay a contact cooldown, so the overlap cannot farm falls.
	carrier.xi_collision_guard_seconds = 0.90
	victim.xi_collision_guard_seconds = 0.90
	if audio_fx != null:
		audio_fx.play_tackle(false)
	if outcome == "brush":
		# Peripheral shoulder contact costs momentum, but must not
		# cancel the planted cut or expose the ball via an artificial stun.
		# Actual tackles still execute first and remain fully effective.
		carrier.velocity *= XI_DRIBBLE_BRUSH_CARRIER_SPEED_FACTOR
		victim.xi_collision_stumble(0.16)
		_show_action_feedback("ROCE")
	elif outcome == "stumble":
		carrier.xi_collision_stumble(0.20)
		victim.xi_collision_stumble(0.26)
		_show_action_feedback("CHOQUE")
	elif outcome == "defender_down":
		victim.xi_collision_fall(impact, 0.80)
		carrier.xi_collision_stumble(0.16)
		_show_action_feedback("¡AL SUELO!")
	else:
		if outcome == "both_down":
			victim.xi_collision_fall(impact, 0.82)
		else:
			victim.xi_collision_stumble(0.30)
		carrier.xi_collision_fall(-impact, 0.88)
		ball.release(impact.rotated(0.45), XI_DRIBBLE_BODY_POKE_POWER)
		ball.block_glancing_reclaim(victim, 0.24)
		_show_action_feedback("BALÓN SUELTO")
		# The fallen human cannot contest this ball for almost a second.
		# Hand the chase to the nearest available teammate, never to the
		# prone actor or the opponent, without altering ball physics.
		if carrier == controlled:
			_select_player(_best_switch_candidate())
	return outcome


func _update_pending_tackle_claim(delta: float) -> void:
	if pending_tackle_player == null:
		return
	if ball.carrier != null:
		pending_tackle_player = null
		pending_tackle_seconds = 0.0
		return
	# A pending clean-tackle claim is not guaranteed possession: a player
	# who falls or is dismissed loses that claim immediately, not only when
	# its countdown expires. Others may contest the ball on this same tick.
	if (
		not is_instance_valid(pending_tackle_player)
		or pending_tackle_player.sent_off
		or pending_tackle_player.xi_collision_down_seconds > 0.0
	):
		pending_tackle_player = null
		pending_tackle_seconds = 0.0
		return
	pending_tackle_seconds = maxf(0.0, pending_tackle_seconds - delta)
	# Keep a short visible deflection beat, but do not force a defender
	# to wait the full 200 ms when the loose ball is already reachable.
	# Legacy 5v5 keeps the original fixed delay.
	var expired := pending_tackle_seconds <= 0.0
	if not expired and (match_team_size != 11 or pending_tackle_seconds > TACKLE_STEAL_DELAY - 0.08):
		return
	var winner := pending_tackle_player
	if expired:
		pending_tackle_player = null
	# XI must consolidate a clean tackle at actual first-touch distance.
	# The old 72-unit reward radius could magnetically attach the deflected
	# ball after the attacker had escaped. The delayed claim is an opportunity,
	# not an exception to physical speed, height, reach or reclaim rules.
	var reach := 72.0
	if match_team_size == 11:
		var speed: float = ball.velocity.length()
		var max_height := FIRST_TOUCH_FAST_MAX_HEIGHT if speed > FIRST_TOUCH_SLOW_MAX_SPEED else FIRST_TOUCH_SLOW_MAX_HEIGHT
		if speed > FIRST_TOUCH_FAST_MAX_SPEED or ball.flight_height > max_height or ball.reclaim_blocked_for(winner):
			return
		reach = _first_touch_reach(winner, speed)
	var distance: float = winner.global_position.distance_to(ball.global_position)
	var in_reach := distance < reach if match_team_size == 11 else distance <= reach
	if in_reach:
		pending_tackle_player = null
		pending_tackle_seconds = 0.0
		ball.attach_to(winner, match_team_size == 11)
		if winner.team_id == 0:
			if not _maybe_complete_one_two(winner):
				_select_player(winner)
		else:
			_clear_one_two()

func _try_claim_loose_ball() -> void:
	if pending_tackle_player != null or ball.carrier != null:
		return
	var speed := ball.velocity.length()
	var fast_touch := speed > FIRST_TOUCH_SLOW_MAX_SPEED
	if fast_touch:
		if speed > FIRST_TOUCH_FAST_MAX_SPEED or ball.flight_height > FIRST_TOUCH_FAST_MAX_HEIGHT:
			return
	elif ball.flight_height > FIRST_TOUCH_SLOW_MAX_HEIGHT:
		return
	# Existing speed/height/reclaim limits remain authoritative. Find the
	# closest eligible foot for each team, then resolve only genuinely tight
	# opposing-team duels by whether the player is moving toward the ball.
	var nearest: Array = [null, null]
	var distances: Array[float] = [INF, INF]
	for team in teams:
		for player in team:
			if player.sent_off or player.xi_collision_down_seconds > 0.0 or ball.reclaim_blocked_for(player):
				continue
			# Committed slides must win the ball through their swept boot contact,
			# not the ordinary proximity pickup (including the launch windup).
			if match_team_size == 11 and (player.xi_slide_committed or player.xi_slide_recovery_active()):
				continue
			var distance: float = player.global_position.distance_to(ball.global_position)
			if distance < _first_touch_reach(player, speed) and distance < distances[player.team_id]:
				distances[player.team_id] = distance
				nearest[player.team_id] = player
	var home: Footballer = nearest[0]
	var away: Footballer = nearest[1]
	var best: Footballer = home if distances[0] <= distances[1] else away
	if home != null and away != null and absf(distances[0] - distances[1]) <= LOOSE_BALL_DUEL_DISTANCE_MARGIN:
		var home_score := distances[0] - LOOSE_BALL_DUEL_APPROACH_BONUS * _loose_ball_approach(home)
		var away_score := distances[1] - LOOSE_BALL_DUEL_APPROACH_BONUS * _loose_ball_approach(away)
		# An exact neutral contest stays loose; roster iteration order
		# must never silently grant the home team possession.
		if absf(home_score - away_score) <= LOOSE_BALL_DUEL_SCORE_TIE_EPSILON:
			return
		best = home if home_score < away_score else away
	if best != null:
		ball.attach_to(best, match_team_size == 11)
		if best.team_id == 0:
			if match_team_size == 11 and best.role == "keeper":
				# Foot reception is possession too. Do not let AI distribute
				# a human-owned ball without a deliberate control handback.
				_clear_one_two()
				if controlled != best:
					_select_player(best)
			elif not _maybe_complete_one_two(best):
				_select_player(best)
		else:
			_clear_one_two()

func _loose_ball_approach(player: Footballer) -> float:
	var to_ball: Vector2 = ball.global_position - player.global_position
	if to_ball.length_squared() < 0.001:
		return 0.0
	return clampf(
		player.velocity.dot(to_ball.normalized()) / maxf(player.base_speed, 1.0),
		-1.0, 1.0,
	)


func _first_touch_reach(player: Footballer, speed: float) -> float:
	if speed <= FIRST_TOUCH_SLOW_MAX_SPEED:
		return FIRST_TOUCH_SLOW_RADIUS
	if speed <= FIRST_TOUCH_PRESSURE_MIN_SPEED:
		return FIRST_TOUCH_FAST_RADIUS
	for opponent in teams[1 - player.team_id]:
		if opponent.sent_off:
			continue
		if opponent.global_position.distance_squared_to(player.global_position) < (
			FIRST_TOUCH_PRESSURE_RADIUS * FIRST_TOUCH_PRESSURE_RADIUS
		):
			return FIRST_TOUCH_PRESSURED_RADIUS
	return FIRST_TOUCH_FAST_RADIUS


# Reassign control only when the opponent CARRIES the ball and a healthy
# off-ball human teammate has truly approached tackle distance. A manual Q,
# an active tackle and a nearby current selection take priority. Unlike
# automatic tackles, this grants only input ownership, never possession.
func _maybe_auto_select_xi_human_defender() -> bool:
	if (
		match_team_size != 11
		or ball.carrier == null or ball.carrier.team_id != 1
		or controlled == null or controlled.sent_off
		or controlled.role == "keeper"
		or controlled.tackle_active()
		or match_seconds < xi_human_auto_switch_block_until
	):
		return false
	var owner: Footballer = ball.carrier
	# A grounded selection cannot defend even if physically closest. Only
	# an eligible teammate may inherit control; Q grace still wins above.
	var current_downed: bool = controlled.xi_collision_down_seconds > 0.0
	var current_distance: float = controlled.global_position.distance_to(owner.global_position)
	if not current_downed and current_distance <= AI_XI_HUMAN_AUTO_SWITCH_KEEP_RADIUS:
		return false
	var nearest: Footballer = null
	var nearest_distance := AI_XI_HUMAN_AUTO_SWITCH_RADIUS
	for candidate in teams[0]:
		if (
			candidate == controlled or candidate.role == "keeper"
			or not candidate.can_tackle()
			or candidate.tackle_recovery_seconds > 0.0
			or candidate.contact_stun_seconds > 0.0
		):
			continue
		var distance: float = candidate.global_position.distance_to(owner.global_position)
		if distance < nearest_distance:
			nearest = candidate
			nearest_distance = distance
	if nearest == null:
		return false
	if not current_downed and current_distance - nearest_distance < AI_XI_HUMAN_AUTO_SWITCH_MIN_GAIN:
		return false
	_select_player(nearest)
	xi_human_auto_switch_block_until = match_seconds + AI_XI_HUMAN_AUTO_SWITCH_COOLDOWN
	# Only this automated handoff may inherit the AI approach momentum.
	# Manual Q, keeper release and ordinary possession never arm the chase.
	xi_human_handoff_chase_actor = nearest
	xi_human_handoff_chase_owner = owner
	xi_human_handoff_chase_until = match_seconds + AI_XI_HUMAN_HANDOFF_CHASE_SECONDS
	return true


func _maybe_select_pass_receiver() -> void:
	_expire_one_two_if_invalid()
	var receiver := pending_human_pass_receiver
	if receiver == null:
		return
	# Do not seize control after an interception, restart, red card, or when
	# the player has deliberately switched. A catch already selects the
	# actual human ball carrier through _try_claim_loose_ball.
	if (
		not is_instance_valid(receiver)
		or receiver.sent_off or receiver.xi_collision_down_seconds > 0.0
		or ball.carrier != null
		or controlled == null
		or controlled.team_id != 0
	):
		pending_human_pass_receiver = null
		return
	# An explicitly requested wall needs the original passer to retain
	# control until the intended receiver earns a real first touch.
	if (
		xi_one_two_armed and receiver == xi_one_two_receiver
		and controlled == xi_one_two_passer
		and match_seconds <= xi_one_two_finish_until
		and not controlled.sent_off and controlled.xi_collision_down_seconds <= 0.0
		and receiver.xi_collision_down_seconds <= 0.0
	):
		return
	if ball.flight_height > 24.0:
		return
	if receiver.global_position.distance_squared_to(ball.global_position) <= (
		PASS_RECEIVER_HANDOFF_RADIUS * PASS_RECEIVER_HANDOFF_RADIUS
	):
		pending_human_pass_receiver = null
		_select_player(receiver)
		if match_team_size == 11 and receiver.role != "keeper" and controlled == receiver:
			xi_pass_handoff_actor = receiver
			xi_pass_handoff_until = match_seconds + XI_PASS_HANDOFF_CHASE_SECONDS


func _restore_outfield_control_after_keeper_release() -> void:
	if controlled == null or controlled.role != "keeper" or ball.carrier == controlled:
		return
	if match_team_size == 11:
		if xi_manual_keeper_selection or pending_human_pass_receiver != null:
			return
		_select_player(_nearest_outfield_player_to_point(0, ball.global_position, true))
		return
	var best: Footballer = null
	var best_distance := INF
	for player in teams[0]:
		if player.sent_off or player.role == "keeper":
			continue
		var distance: float = player.global_position.distance_squared_to(ball.global_position)
		if distance < best_distance:
			best_distance = distance
			best = player
	if best != null:
		_select_player(best)


func _best_switch_candidate() -> Footballer:
	if (
		ball.carrier != null
		and ball.carrier.team_id == 0
		and not ball.carrier.sent_off
		and ball.carrier.role != "keeper"
		and (match_team_size != 11 or ball.carrier.xi_collision_down_seconds <= 0.0)
	):
		return ball.carrier
	# Q must offer a DIFFERENT defender even if the current outfielder is
	# already nearest to the ball. Otherwise the key looks unresponsive.
	# Keep the established nearest-to-ball ordering and exclude keepers,
	# red-carded players and the currently controlled outfielder.
	var next_best: Footballer = null
	var best_distance := INF
	for player in teams[0]:
		if player.sent_off or player.role == "keeper" or player == controlled or player.xi_collision_down_seconds > 0.0:
			continue
		var distance: float = player.global_position.distance_squared_to(ball.global_position)
		if distance < best_distance:
			best_distance = distance
			next_best = player
	if next_best != null:
		return next_best
	# All other outfielders may be sent off or down. Keep the only
	# eligible outfielder selected, or return null if none can take over.
	return _nearest_outfield_player_to_point(0, ball.global_position, match_team_size == 11)

func _nearest_player_to_ball(team_id: int) -> Footballer:
	var best: Footballer = null
	var best_distance := INF
	for player in teams[team_id]:
		if player.sent_off or player.xi_collision_down_seconds > 0.0:
			continue
		var distance: float = player.global_position.distance_squared_to(ball.global_position)
		if distance < best_distance:
			best_distance = distance
			best = player
	return best

func _select_player(player: Footballer, manual_keeper: bool = false) -> void:
	if player == null or player.sent_off or player.xi_collision_down_seconds > 0.0:
		return
	xi_manual_keeper_selection = match_team_size == 11 and manual_keeper and player.role == "keeper"
	if player.role == "keeper":
		keeper_distribution_started_at.erase(int(player.get_instance_id()))
	xi_pass_handoff_actor = null
	# Explicit/manual or possession-driven selection overrides a queued pass.
	if pending_human_pass_receiver != null and player != pending_human_pass_receiver:
		pending_human_pass_receiver = null
	if controlled != null:
		controlled.set_active(false)
	controlled = player
	controlled.set_active(true)
	if ai_xi_no_safe_pass_owner == controlled:
		ai_xi_no_safe_pass_owner = null
		ai_xi_no_pass_escape_side = 0.0

func _resolve_goal_frame_collision(
	previous_position: Vector2,
	previous_height: float,
) -> String:
	if ball.carrier != null:
		return ""
	var hit := ChessFootballMath.goal_frame_collision(
		previous_position,
		ball.global_position,
		previous_height,
		ball.flight_height,
		match_pitch,
	)
	if hit.is_empty():
		return ""

	var kind := String(hit["kind"])
	var goal_x := float(hit["goal_x"])
	var incoming := ball.velocity
	var travel_sign := signf(incoming.x)
	if absf(travel_sign) < 0.01:
		travel_sign = signf(ball.global_position.x - previous_position.x)
	if absf(travel_sign) < 0.01:
		travel_sign = 1.0

	var impact_speed := incoming.length()
	ball.global_position.x = goal_x - travel_sign * GOAL_FRAME_REBOUND_OFFSET
	if kind == "post":
		var center_y := match_pitch.get_center().y
		var post_y := center_y + (
			ChessFootballMath.goal_post_center_half_width(match_pitch)
			if float(hit["contact_y"]) >= center_y
			else -ChessFootballMath.goal_post_center_half_width(match_pitch)
		)
		var glancing_sign := signf(float(hit["contact_y"]) - post_y)
		if absf(glancing_sign) < 0.01:
			glancing_sign = signf(incoming.y)
		ball.velocity = Vector2(
			-incoming.x * GOAL_POST_RESTITUTION,
			incoming.y * 0.72 + glancing_sign * 70.0,
		)
	elif kind == "crossbar":
		ball.velocity = Vector2(
			-incoming.x * GOAL_CROSSBAR_RESTITUTION,
			incoming.y * 0.82,
		)
		ball.flight_height = minf(
			ball.flight_height,
			ChessFootballMath.goal_crossbar_flight_height(match_pitch)
			- ChessFootballMath.goal_crossbar_contact_radius(match_pitch)
			- 1.0,
		)
		ball.vertical_velocity = -maxf(
			absf(ball.vertical_velocity) * 0.55,
			GOAL_CROSSBAR_DROP_SPEED,
		)

	# The woodwork already caused the moment; no second gasp on rebound.
	ball.shot_curve_rate = 0.0
	ball.last_release_was_shot = false
	if audio_fx != null:
		audio_fx.play_goal_frame(impact_speed, kind)
	return kind

func _check_goal() -> void:
	if not ChessFootballMath.in_goal_mouth(ball.global_position, match_pitch):
		return
	if not ChessFootballMath.ball_fits_under_crossbar(ball.flight_height, match_pitch):
		return
	# Do not score as soon as the ball crosses the old 5v5 line while
	# travelling toward the expanded XI goal. Same path for both pitches.
	if ball.global_position.x > match_pitch.end.x + 8.0:
		_score_goal(0)
	elif ball.global_position.x < match_pitch.position.x - 8.0:
		_score_goal(1)

func _score_goal(team_id: int) -> void:
	ai_xi_vision_run_memory.clear()
	if goal_restart_active or kickoff_active or set_piece_active:
		return
	_cancel_committed_slides()
	score[team_id] += 1
	last_goal_text = "GOAL · FC Matthias" if team_id == 0 else "GOAL · Real Enroque"
	if audio_fx != null:
		audio_fx.play_goal()
	for player in teams[team_id]:
		player.velocity = Vector2.ZERO
		player.play_action("celebrate", GOAL_CELEBRATION_SECONDS)
	for player in teams[1 - team_id]:
		player.velocity = Vector2.ZERO
	if ball.carrier != null:
		ball.release(Vector2.ZERO, 0.0)
	ball.velocity = Vector2.ZERO
	ball.vertical_velocity = 0.0
	ball.flight_height = 0.0
	goal_restart_active = true
	goal_restart_seconds_remaining = GOAL_CELEBRATION_SECONDS
	pending_restart_team_id = 1 - team_id

func _update_goal_restart(delta: float) -> void:
	goal_restart_seconds_remaining = maxf(0.0, goal_restart_seconds_remaining - delta)
	for id in range(2):
		for player in teams[id]:
			player.velocity = Vector2.ZERO
	if goal_restart_seconds_remaining > 0.0:
		return
	goal_restart_active = false
	_prepare_kickoff(pending_restart_team_id, false)

func _team_name(team_id: int) -> String:
	return "FC Matthias" if team_id == 0 else "Real Enroque"

func _in_penalty_area(attacking_team_id: int, point: Vector2) -> bool:
	var pitch := match_pitch
	var center_y := pitch.get_center().y
	var inside_depth := (
		point.x >= pitch.end.x - ChessFootballMath.penalty_area_depth(match_pitch)
		if attacking_team_id == 0
		else point.x <= pitch.position.x + ChessFootballMath.penalty_area_depth(match_pitch)
	)
	return inside_depth and absf(point.y - center_y) <= ChessFootballMath.penalty_area_half_width(match_pitch)

func _penalty_spot(attacking_team_id: int) -> Vector2:
	var pitch := match_pitch
	var x := (
		pitch.end.x - ChessFootballMath.penalty_spot_depth(match_pitch)
		if attacking_team_id == 0
		else pitch.position.x + ChessFootballMath.penalty_spot_depth(match_pitch)
	)
	return Vector2(x, pitch.get_center().y)

func _nearest_outfield_player_to_point(
	team_id: int, point: Vector2, standing_only: bool = false
) -> Footballer:
	var best: Footballer = null
	var best_distance := INF
	for player in teams[team_id]:
		if player.sent_off or player.role == "keeper":
			continue
		if standing_only and player.xi_collision_down_seconds > 0.0:
			continue
		var distance: float = player.global_position.distance_squared_to(point)
		if distance < best_distance:
			best_distance = distance
			best = player
	return best

func _restart_receiver(team_id: int, restarter: Footballer, kind: String) -> Footballer:
	var best: Footballer = null
	var best_score := INF
	var target_goal := ChessFootballMath.goal_center(team_id, match_pitch)
	for teammate in teams[team_id]:
		if teammate.sent_off or teammate == restarter:
			continue
		if match_team_size == 11 and teammate.xi_collision_down_seconds > 0.0:
			continue
		var score_value: float = teammate.global_position.distance_squared_to(set_piece_spot)
		if kind == "CÓRNER":
			score_value = teammate.global_position.distance_squared_to(target_goal)
		elif kind == "SAQUE DE PUERTA":
			score_value = teammate.global_position.distance_squared_to(match_pitch.get_center())
		if score_value < best_score:
			best_score = score_value
			best = teammate
	return best

func _place_restart_player(player: Footballer, position: Vector2) -> void:
	if player == null or player.sent_off:
		return
	player.global_position = ChessFootballMath.clamp_to_pitch(position, match_pitch)
	player.velocity = Vector2.ZERO

# The XI has ten outfielders, not four. Its restarts must use distinct
# full-pitch lanes instead of recycling the 5v5's three/four-slot formations.
# Keep this behind the preview-only match_team_size switch.
func _arrange_xi_restart_formation(kind: String) -> void:
	var center: Vector2 = match_pitch.get_center()
	var direction := 1.0 if set_piece_team_id == 0 else -1.0
	var opponent_id := 1 - set_piece_team_id
	if kind == "CÓRNER":
		var target_goal: Vector2 = ChessFootballMath.goal_center(set_piece_team_id, match_pitch)
		var attack_number := 0
		for player in teams[set_piece_team_id]:
			if player == set_piece_player:
				continue
			if player.role == "keeper":
				_place_restart_player(player, player.home_position)
				continue
			var lane := attack_number % 5
			var row := floori(float(attack_number) / 5.0)
			var offset_y := float([-260.0, -130.0, 0.0, 130.0, 260.0][lane])
			var depth := 190.0 + float(row) * 245.0 + float(lane) * 13.0
			_place_restart_player(player, Vector2(
				target_goal.x - direction * depth, target_goal.y + offset_y
			))
			attack_number += 1
		var defense_number := 0
		for defender in teams[opponent_id]:
			if defender.role == "keeper":
				_place_restart_player(defender, Vector2(
					target_goal.x - direction * 65.0, target_goal.y
				))
				continue
			var lane := defense_number % 5
			var row := floori(float(defense_number) / 5.0)
			var offset_y := float([-290.0, -145.0, 0.0, 145.0, 290.0][lane])
			var depth := 105.0 + float(row) * 220.0 + float(lane) * 16.0
			_place_restart_player(defender, Vector2(
					target_goal.x - direction * depth, target_goal.y + offset_y
			))
			defense_number += 1
		return
	if kind == "SAQUE DE PUERTA":
		# The large 4-3-3 starts from real persistent home coordinates,
		# keeping distribution wide instead of stacking ten receivers.
		for team in teams:
			for player in team:
				if player != set_piece_player:
					_place_restart_player(player, player.home_position)
		return
	# Touchline: preserve the real team spread; create only three
	# nearby passing options, with opposing players outside the buffer.
	var candidates: Array[Footballer] = []
	for teammate in teams[set_piece_team_id]:
		if teammate != set_piece_player:
			_place_restart_player(teammate, teammate.home_position)
		# Do not reserve a nearby outlet for a player who cannot receive.
		# Fallen players retain their ordinary home placement and timer.
		if teammate != set_piece_player and teammate.role != "keeper" and not teammate.sent_off and teammate.xi_collision_down_seconds <= 0.0:
			candidates.append(teammate)
	var inward_y := 1.0 if set_piece_spot.y < center.y else -1.0
	var slots: Array[Vector2] = [
		Vector2(-130.0 * direction, 155.0 * inward_y),
		Vector2(140.0 * direction, 215.0 * inward_y),
		Vector2(330.0 * direction, 95.0 * inward_y),
	]
	for offset in slots:
		var best: Footballer = null
		var best_distance := INF
		for candidate in candidates:
			var distance: float = candidate.home_position.distance_squared_to(set_piece_spot + offset)
			if distance < best_distance:
				best_distance = distance
				best = candidate
		if best == null:
			break
		_place_restart_player(best, set_piece_spot + offset)
		candidates.erase(best)
	for opponent in teams[opponent_id]:
		if opponent.role == "keeper":
			_place_restart_player(opponent, opponent.home_position)
			continue
		var home: Vector2 = opponent.home_position
		var offset: Vector2 = home - set_piece_spot
		if offset.length() < 160.0:
			var away: Vector2 = offset.normalized() if offset.length_squared() > 0.001 else Vector2(0.0, inward_y)
			home = set_piece_spot + away * 160.0
		_place_restart_player(opponent, home)


# 11v11 penalties cannot reuse the four outfield slots of the old arcade
# pitch. Place the defending keeper on the ACTUAL XI goal line, and keep all
# other outfielders outside the area and penalty arc. Two staggered rows give
# 19 separate, readable positions while preserving who takes the kick.
func _arrange_xi_penalty_formation() -> void:
	var goal: Vector2 = ChessFootballMath.goal_center(set_piece_team_id, match_pitch)
	var direction: float = 1.0 if set_piece_team_id == 0 else -1.0
	var defending_team_id: int = 1 - set_piece_team_id
	var keeper: Footballer = teams[defending_team_id][0]
	_place_restart_player(keeper, Vector2(goal.x - direction * 42.0, goal.y))
	var outside_depth: float = ChessFootballMath.penalty_area_depth(match_pitch) + 170.0
	var attacking_lanes: Array[float] = [-660.0, -330.0, 0.0, 330.0, 660.0]
	var defending_lanes: Array[float] = [-810.0, -480.0, -150.0, 180.0, 510.0]
	var attack_index := 0
	for teammate in teams[set_piece_team_id]:
		if teammate == set_piece_player or teammate.sent_off:
			continue
		if teammate.role == "keeper":
			_place_restart_player(teammate, teammate.home_position)
			continue
		var lane: int = attack_index % attacking_lanes.size()
		var row: int = attack_index / attacking_lanes.size()
		_place_restart_player(teammate, Vector2(
			goal.x - direction * (outside_depth + float(row) * 260.0),
			goal.y + attacking_lanes[lane]
		))
		attack_index += 1
	var defender_index := 0
	for defender in teams[defending_team_id]:
		if defender == keeper or defender.sent_off:
			continue
		var lane: int = defender_index % defending_lanes.size()
		var row: int = defender_index / defending_lanes.size()
		_place_restart_player(defender, Vector2(
			goal.x - direction * (outside_depth + 130.0 + float(row) * 260.0),
			goal.y + defending_lanes[lane]
		))
		defender_index += 1


func _arrange_set_piece_formation(kind: String) -> void:
	if match_team_size == 11 and kind == "PENALTI":
		_arrange_xi_penalty_formation()
		return
	if match_team_size == 11 and kind in ["SAQUE DE BANDA", "CÓRNER", "SAQUE DE PUERTA"]:
		_arrange_xi_restart_formation(kind)
		return
	var pitch := ChessFootballMath.PITCH_RECT
	var center := pitch.get_center()
	var direction := 1.0 if set_piece_team_id == 0 else -1.0
	var opponent_id := 1 - set_piece_team_id

	if kind == "PENALTI":
		var target_goal := ChessFootballMath.goal_center(set_piece_team_id, match_pitch)
		var defending_keeper: Footballer = teams[opponent_id][0]
		_place_restart_player(
			defending_keeper,
			Vector2(target_goal.x - direction * 42.0, target_goal.y),
		)
		var outside_x := target_goal.x - direction * (ChessFootballMath.penalty_area_depth(match_pitch) + 145.0)
		var attack_slots: Array[Vector2] = [
			Vector2(outside_x - direction * 45.0, center.y - 260.0),
			Vector2(outside_x - direction * 95.0, center.y),
			Vector2(outside_x - direction * 45.0, center.y + 260.0),
		]
		var defend_slots: Array[Vector2] = [
			Vector2(outside_x + direction * 25.0, center.y - 285.0),
			Vector2(outside_x - direction * 15.0, center.y - 90.0),
			Vector2(outside_x - direction * 15.0, center.y + 90.0),
			Vector2(outside_x + direction * 25.0, center.y + 285.0),
		]
		var attack_slot_index := 0
		for teammate in teams[set_piece_team_id]:
			if teammate == set_piece_player:
				continue
			if teammate.role == "keeper":
				_place_restart_player(teammate, teammate.home_position)
				continue
			var attack_slot: Vector2 = attack_slots[mini(attack_slot_index, attack_slots.size() - 1)]
			_place_restart_player(teammate, attack_slot)
			attack_slot_index += 1
		var defend_slot_index := 0
		for opponent in teams[opponent_id]:
			if opponent == defending_keeper:
				continue
			var defend_slot: Vector2 = defend_slots[mini(defend_slot_index, defend_slots.size() - 1)]
			_place_restart_player(opponent, defend_slot)
			defend_slot_index += 1
		return

	if kind == "CÓRNER":
		var target_goal := ChessFootballMath.goal_center(set_piece_team_id)
		for player in teams[set_piece_team_id]:
			if player == set_piece_player:
				continue
			if player.role == "keeper":
				_place_restart_player(player, player.home_position)
				continue
			var offset_y: float = float([-150.0, -70.0, 70.0, 145.0][clampi(player.squad_index - 1, 0, 3)])
			var depth: float = float([330.0, 190.0, 120.0, 90.0][clampi(player.squad_index - 1, 0, 3)])
			_place_restart_player(
				player,
				Vector2(target_goal.x - direction * depth, target_goal.y + offset_y)
			)
		for defender in teams[opponent_id]:
			if defender.role == "keeper":
				_place_restart_player(
					defender,
					Vector2(target_goal.x - direction * 72.0, target_goal.y)
				)
				continue
			var mark_y: float = float([-125.0, -45.0, 50.0, 130.0][clampi(defender.squad_index - 1, 0, 3)])
			var mark_depth: float = float([115.0, 135.0, 150.0, 205.0][clampi(defender.squad_index - 1, 0, 3)])
			_place_restart_player(
				defender,
				Vector2(target_goal.x - direction * mark_depth, target_goal.y + mark_y)
			)
		return

	if kind == "FALTA":
		# Keep the free kick close to the real foul spot. Teammates only clear
		# enough room for the taker while opponents must retreat from the ball.
		for teammate in teams[set_piece_team_id]:
			if teammate == set_piece_player or teammate.role == "keeper":
				continue
			var teammate_offset: Vector2 = teammate.global_position - set_piece_spot
			if teammate_offset.length() < 105.0:
				var teammate_away: Vector2 = teammate_offset.normalized() if teammate_offset.length_squared() > 0.001 else Vector2(-direction, 0.0)
				_place_restart_player(teammate, set_piece_spot + teammate_away * 105.0)
		for opponent in teams[opponent_id]:
			if opponent.role == "keeper":
				continue
			var opponent_offset: Vector2 = opponent.global_position - set_piece_spot
			if opponent_offset.length() < 165.0:
				var opponent_away: Vector2 = opponent_offset.normalized() if opponent_offset.length_squared() > 0.001 else Vector2(-direction, 0.0)
				_place_restart_player(opponent, set_piece_spot + opponent_away * 165.0)
		return

	if kind == "SAQUE DE PUERTA":
		var own_goal := ChessFootballMath.goal_center(opponent_id)
		for player in teams[set_piece_team_id]:
			if player == set_piece_player:
				continue
			var lane_y: float = float([-190.0, -70.0, 90.0, 190.0][clampi(player.squad_index - 1, 0, 3)])
			var advance: float = float([250.0, 390.0, 520.0, 650.0][clampi(player.squad_index - 1, 0, 3)])
			_place_restart_player(
				player,
				Vector2(own_goal.x + direction * advance, center.y + lane_y)
			)
		for opponent in teams[opponent_id]:
			if opponent.role == "keeper":
				_place_restart_player(opponent, opponent.home_position)
				continue
			var opponent_y: float = float([-180.0, -60.0, 70.0, 175.0][clampi(opponent.squad_index - 1, 0, 3)])
			_place_restart_player(
				opponent,
				Vector2(center.x + direction * 90.0, center.y + opponent_y)
			)
		return

	# Throw-ins keep the broad match shape but create nearby passing options and
	# a small defending buffer so the restart reads instead of becoming a scrum.
	var inward_y := 1.0 if set_piece_spot.y < center.y else -1.0
	var receiver_slots: Array[Vector2] = [
		Vector2(-120.0 * direction, 115.0 * inward_y),
		Vector2(115.0 * direction, 145.0 * inward_y),
		Vector2(250.0 * direction, 80.0 * inward_y),
	]
	var receiver_index := 0
	for player in teams[set_piece_team_id]:
		if player == set_piece_player or player.role == "keeper":
			continue
		var slot: Vector2 = receiver_slots[mini(receiver_index, receiver_slots.size() - 1)]
		_place_restart_player(player, set_piece_spot + slot)
		receiver_index += 1
	for opponent in teams[opponent_id]:
		if opponent.role == "keeper":
			continue
		var offset: Vector2 = opponent.global_position - set_piece_spot
		if offset.length() < 130.0:
			var away: Vector2 = offset.normalized() if offset.length_squared() > 0.001 else Vector2(0.0, inward_y)
			_place_restart_player(opponent, set_piece_spot + away * 130.0)

# Pure mapping from one roll to a shot lane. No goalkeeper input.
# 0-40%: left; 40-60%: centre; 60-100%: right.
static func ai_penalty_aim_from_roll(roll: float) -> float:
	var pick: float = clampf(roll, 0.0, 1.0)
	if pick < 0.4:
		return lerpf(-0.90, -0.52, pick / 0.4)
	if pick < 0.6:
		return lerpf(-0.18, 0.18, (pick - 0.4) / 0.2)
	return lerpf(0.52, 0.90, (pick - 0.6) / 0.4)


func _prepare_set_piece(kind: String, team_id: int, spot: Vector2, out_position: Vector2 = Vector2.INF) -> void:
	ai_xi_vision_run_memory.clear()
	_reset_xi_throw()
	_cancel_committed_slides()
	_cancel_shot_charge()
	_cancel_pass_charge()
	set_piece_touch_target = null
	set_piece_human_aim = Vector2.ZERO
	set_piece_human_seconds_remaining = RESTART_HUMAN_DECISION_SECONDS
	penalty_human_ready = false
	penalty_aim_y = 0.0
	pending_tackle_player = null
	pending_tackle_seconds = 0.0
	set_piece_active = true
	set_piece_seconds_remaining = RESTART_FREEZE_SECONDS
	set_piece_team_id = clampi(team_id, 0, 1)
	set_piece_kind = kind
	set_piece_spot = ChessFootballMath.clamp_to_pitch(spot, match_pitch)
	# Decide before the keeper can move; do not recalculate at shot release.
	# Preserve the legacy 5v5 behaviour until its own gameplay review.
	penalty_ai_committed_aim_y = (
		ai_penalty_aim_from_roll(randf())
		if kind == "PENALTI" and set_piece_team_id == 1 and match_team_size == 11
		else 0.0
	)

	for id in range(2):
		for player in teams[id]:
			player.velocity = Vector2.ZERO

	if kind == "SAQUE DE PUERTA":
		set_piece_player = teams[set_piece_team_id][0]
	else:
		# Prefer a standing XI taker, but retain the existing fallback if
		# every eligible outfielder is down. Never stall a dead ball.
		set_piece_player = _nearest_outfield_player_to_point(
			set_piece_team_id, set_piece_spot, match_team_size == 11
		)
		if set_piece_player == null:
			set_piece_player = _nearest_outfield_player_to_point(set_piece_team_id, set_piece_spot)
	_arrange_set_piece_formation(kind)
	if match_team_size == 11 and kind == "SAQUE DE BANDA":
		_begin_xi_throw_collection(out_position)
	else:
		set_piece_player.global_position = set_piece_spot - set_piece_player.ball_anchor()
		if match_team_size == 11 and kind == "CÓRNER":
			# The inherited facing can put a 37-unit XI boot anchor
			# beyond a corner inset of 34. Keep the actual taker in bounds
			# and the stationary ball on the restart mark, independently.
			set_piece_player.global_position = ChessFootballMath.clamp_to_pitch(set_piece_player.global_position, match_pitch)
		set_piece_player.velocity = Vector2.ZERO
		ball.attach_to(set_piece_player)
		if match_team_size == 11 and kind == "CÓRNER":
			ball.global_position = set_piece_spot
	var restart_notice := "%s · %s" % [kind, _team_name(set_piece_team_id)]
	last_goal_text = (
		"%s · %s" % [card_notice, restart_notice]
		if card_notice != ""
		else restart_notice
	)
	card_notice = ""

	if set_piece_team_id == 0:
		_select_player(set_piece_player)
	elif kind == "PENALTI":
		_select_player(teams[0][0])
	else:
		_select_player(_nearest_player_to_ball(0))

func _reset_xi_throw() -> void:
	xi_throw_phase = ""
	xi_throw_elapsed = 0.0
	xi_throw_direction = Vector2.ZERO
	xi_throw_power = RESTART_THROW_POWER
	xi_throw_receiver = null


func _begin_xi_throw_collection(out_position: Vector2) -> void:
	xi_throw_inward = Vector2.DOWN if set_piece_spot.y < match_pitch.get_center().y else Vector2.UP
	xi_throw_line = Vector2(set_piece_spot.x, match_pitch.position.y if xi_throw_inward.y > 0.0 else match_pitch.end.y)
	# Keep the ball at the actual observed exit point. No possession
	# until the awarded outfielder physically reaches it.
	var exit_point := out_position if out_position.is_finite() else xi_throw_line - xi_throw_inward * 24.0
	if ball.carrier != null:
		ball.release(Vector2.ZERO, 0.0)
	ball.global_position = exit_point
	ball.velocity = Vector2.ZERO
	ball.flight_height = 0.0
	ball.vertical_velocity = 0.0
	ball.shot_curve_rate = 0.0
	set_piece_player.action_lock_seconds = 0.0
	set_piece_player.action_visual_duration_seconds = 0.0
	set_piece_player.dribble_burst_seconds = 0.0
	set_piece_player.xi_cut_exit_run_seconds = 0.0
	set_piece_player.xi_feint_exit_run_seconds = 0.0
	set_piece_player._sync_locomotion(false)
	xi_throw_phase = "collect"
	xi_throw_elapsed = 0.0


func _xi_throw_walk_to(target: Vector2, delta: float) -> bool:
	var taker := set_piece_player
	var before: Vector2 = taker.global_position
	# Only dead-ball retrieval may cross the white line.
	taker.global_position = before.move_toward(target, XI_THROW_COLLECT_SPEED * maxf(delta, 0.0))
	taker.velocity = (taker.global_position - before) / delta if delta > 0.0 else Vector2.ZERO
	taker._sync_facing()
	taker._sync_locomotion(false)
	return taker.global_position.distance_squared_to(target) <= 0.01


func _update_xi_throw_sequence(delta: float) -> bool:
	if xi_throw_phase.is_empty() or xi_throw_phase == "ready":
		return false
	if xi_throw_phase == "collect":
		if _xi_throw_walk_to(ball.global_position, delta):
			# Stop at the actual ball before lifting it. Collection and
			# return are separate poses, never a sliding pickup.
			set_piece_player.velocity = Vector2.ZERO
			set_piece_player._sync_locomotion(false)
			ball.attach_to(set_piece_player, true)
			xi_throw_phase = "pickup"
			xi_throw_elapsed = 0.0
		return true
	if xi_throw_phase == "pickup":
		xi_throw_elapsed += maxf(delta, 0.0)
		var pickup := clampf(xi_throw_elapsed / XI_THROW_PICKUP_SECONDS, 0.0, 1.0)
		var lift_progress := smoothstep(0.0, 1.0, pickup)
		ball.global_position = set_piece_player.global_position + xi_throw_inward * (14.0 * lift_progress)
		ball.flight_height = XI_THROW_HOLD_HEIGHT * lift_progress
		if pickup >= 1.0:
			xi_throw_phase = "carry"
			xi_throw_elapsed = 0.0
		return true
	if xi_throw_phase == "carry":
		var stance := xi_throw_line - xi_throw_inward * XI_THROW_STANCE_OUTSIDE
		var arrived := _xi_throw_walk_to(stance, delta)
		ball.global_position = set_piece_player.global_position + xi_throw_inward * 14.0
		ball.flight_height = XI_THROW_HOLD_HEIGHT
		if arrived:
			set_piece_player.velocity = Vector2.ZERO
			set_piece_player._sync_locomotion(false)
			xi_throw_phase = "ready"
			xi_throw_elapsed = 0.0
			set_piece_seconds_remaining = RESTART_FREEZE_SECONDS
		return true
	if xi_throw_phase == "windup":
		xi_throw_elapsed += maxf(delta, 0.0)
		var windup := clampf(xi_throw_elapsed / XI_THROW_WINDUP_SECONDS, 0.0, 1.0)
		ball.global_position = (set_piece_player.global_position + xi_throw_inward * 14.0).lerp(xi_throw_line, windup)
		ball.flight_height = lerpf(XI_THROW_HOLD_HEIGHT, XI_THROW_RELEASE_HEIGHT, windup)
		if windup >= 1.0:
			_finish_xi_throw()
		return true
	return false


# Approximate airborne horizontal travel from the real release height
# with the existing gravity and exponential air friction. This is a
# one-time power choice, not a homing trajectory or guaranteed reception.
static func xi_throw_power_for_distance(distance: float) -> float:
	var gravity := FootballBall.BALL_GRAVITY
	var flight := (XI_THROW_LIFT + sqrt(XI_THROW_LIFT * XI_THROW_LIFT + 2.0 * gravity * XI_THROW_RELEASE_HEIGHT)) / gravity
	var decay := -60.0 * log(FootballBall.AIR_FRICTION)
	var travel_per_speed := (1.0 - exp(-decay * flight)) / decay
	return clampf(distance / maxf(0.01, travel_per_speed), XI_THROW_MIN_POWER, XI_THROW_MAX_POWER)


func _finish_xi_throw() -> void:
	var receiver := xi_throw_receiver
	ball.global_position = xi_throw_line
	ball.release(xi_throw_direction, xi_throw_power, XI_THROW_LIFT)
	ball.flight_height = XI_THROW_RELEASE_HEIGHT
	xi_throw_released_player = set_piece_player
	xi_throw_released_inward = xi_throw_inward
	xi_throw_release_serial += 1
	set_piece_active = false
	last_goal_text = ""
	if set_piece_team_id == 0 and is_instance_valid(receiver) and not receiver.sent_off:
		_select_player(receiver)
	set_piece_player = null
	set_piece_touch_target = null
	set_piece_human_aim = Vector2.ZERO
	set_piece_human_seconds_remaining = 0.0
	_reset_xi_throw()


func _update_set_piece(delta: float) -> void:
	set_piece_seconds_remaining = maxf(0.0, set_piece_seconds_remaining - delta)
	for id in range(2):
		for player in teams[id]:
			player.velocity = Vector2.ZERO

	if _update_xi_throw_sequence(delta):
		return

	if set_piece_kind == "PENALTI" and set_piece_team_id == 1:
		var keeper_axis := Input.get_axis("move_up", "move_down")
		_move_human_penalty_keeper(keeper_axis, delta)

	if set_piece_seconds_remaining > 0.0:
		return

	if set_piece_kind == "PENALTI":
		if set_piece_team_id == 0:
			penalty_human_ready = true
			last_goal_text = "PENALTI · W/S APUNTA · ENTER CARGA"
			_update_human_penalty_input(delta)
			return
		set_piece_active = false
		last_goal_text = ""
		if audio_fx != null:
			audio_fx.play_whistle()
		_release_ai_penalty()
		return

	if human_set_piece_available():
		set_piece_human_seconds_remaining = maxf(
			0.0, set_piece_human_seconds_remaining - maxf(0.0, delta)
		)
		var input_aim := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if input_aim.length_squared() > 0.0324:
			set_piece_human_aim = input_aim.normalized()
		if (
			Input.is_action_just_pressed("pass_ball")
			or Input.is_action_just_pressed("shoot_ball")
			or set_piece_human_seconds_remaining <= 0.0
		):
			_release_outfield_set_piece(null, set_piece_human_aim)
		return
	_release_outfield_set_piece()


func human_set_piece_available() -> bool:
	return (
		set_piece_active
		and set_piece_team_id == 0
		and (set_piece_kind in ["SAQUE DE BANDA", "CÓRNER"]
			or (match_team_size == 11 and set_piece_kind == "SAQUE DE PUERTA"))
		and (xi_throw_phase.is_empty() or xi_throw_phase == "ready")
		and set_piece_seconds_remaining <= 0.0
	)


func _release_outfield_set_piece(
	explicit_target: Footballer = null, directional_aim: Vector2 = Vector2.ZERO
) -> bool:
	if not set_piece_active or set_piece_player == null or set_piece_kind == "PENALTI":
		return false
	var restarter := set_piece_player
	if explicit_target != null and (
		not is_instance_valid(explicit_target)
		or explicit_target.sent_off
		or explicit_target.team_id != set_piece_team_id
		or explicit_target == restarter
		or (match_team_size == 11 and explicit_target.xi_collision_down_seconds > 0.0)
	):
		return false
	var xi_throw := match_team_size == 11 and set_piece_kind == "SAQUE DE BANDA"
	if xi_throw and xi_throw_phase != "ready":
		return false
	# The infringement already produced the referee cue. Corners, throws, goal kicks
	# and ordinary free-kick restarts should not whistle again and pepper the match
	# with duplicate beeps.
	var receiver := _restart_receiver(set_piece_team_id, restarter, set_piece_kind)
	var direction := match_pitch.get_center() - restarter.global_position
	var power := RESTART_THROW_POWER
	var lift := 0.0
	if explicit_target != null:
		receiver = explicit_target
		direction = explicit_target.global_position - restarter.global_position
	elif directional_aim.length_squared() > 0.0324:
		# A manual direction wins over the auto target and stays straight.
		direction = directional_aim.normalized()
		receiver = _best_directional_pass_target(restarter, direction)
	elif receiver != null:
		direction = receiver.global_position - restarter.global_position
	if set_piece_kind == "CÓRNER":
		power = RESTART_CORNER_POWER
		lift = RESTART_CORNER_LIFT
	elif set_piece_kind == "SAQUE DE PUERTA":
		power = RESTART_GOAL_KICK_POWER
		lift = 70.0
	if xi_throw:
		# Targeted throws aim from the real overhead release projection,
		# not from the thrower standing outside the line. Manual directional
		# input stays unassisted with the existing fixed throw speed.
		if receiver != null and (explicit_target != null or directional_aim.length_squared() <= 0.0324):
			direction = receiver.global_position - xi_throw_line
			power = xi_throw_power_for_distance(direction.length())
		# Commit once, correcting even outward aim to enter the field.
		if direction.normalized().dot(xi_throw_inward) < 0.20:
			direction = Vector2(direction.normalized().x, xi_throw_inward.y * 0.35)
		xi_throw_direction = direction.normalized()
		xi_throw_power = power
		xi_throw_receiver = receiver
		xi_throw_phase = "windup"
		xi_throw_elapsed = 0.0
		return true
	set_piece_active = false
	last_goal_text = ""
	restarter.play_action("pass", 0.66)
	if audio_fx != null:
		audio_fx.play_pass()
	ball.release(direction, power, lift)
	if set_piece_team_id == 0 and receiver != null:
		_select_player(receiver)
	set_piece_player = null
	set_piece_touch_target = null
	set_piece_human_aim = Vector2.ZERO
	set_piece_human_seconds_remaining = 0.0
	return true


func _penalty_target(team_id: int, aim_y: float) -> Vector2:
	var goal := ChessFootballMath.goal_center(team_id, match_pitch)
	var safe_half_span := maxf(
		12.0,
		ChessFootballMath.goal_half_width(match_pitch)
			- ChessFootballMath.goal_post_contact_radius(match_pitch)
			- PENALTY_TARGET_MARGIN
	)
	return Vector2(
		goal.x,
		goal.y + clampf(aim_y, -1.0, 1.0) * safe_half_span,
	)

func _update_human_penalty_input(delta: float) -> void:
	var aim_axis := Input.get_axis("move_up", "move_down")
	if absf(aim_axis) > 0.05:
		penalty_aim_y = clampf(penalty_aim_y + aim_axis * delta * 1.45, -1.0, 1.0)
	if Input.is_action_just_pressed("shoot_ball") and not shot_charging:
		_begin_shot_charge(penalty_aim_y)
	if shot_charging:
		shot_charge_seconds = minf(SHOT_CHARGE_SECONDS, shot_charge_seconds + delta)
		shot_aim_y_input = penalty_aim_y
		if Input.is_action_just_released("shoot_ball"):
			_release_human_penalty()

func _release_human_penalty() -> void:
	if not set_piece_active or set_piece_kind != "PENALTI" or set_piece_team_id != 0:
		return
	if not penalty_human_ready or set_piece_player == null:
		return
	var ratio := _shot_charge_ratio()
	var restarter := set_piece_player
	var target := _penalty_target(0, penalty_aim_y)
	var power := _shot_power_from_ratio(ratio)
	var lift := _safe_shot_lift(
		restarter,
		target,
		power,
		_shot_lift_from_ratio(ratio),
	)
	shot_charging = false
	shot_charge_seconds = 0.0
	shot_aim_y_input = 0.0
	penalty_human_ready = false
	set_piece_active = false
	last_goal_text = ""
	restarter.play_action("shoot", lerpf(0.58, 0.82, ratio))
	if audio_fx != null:
		audio_fx.play_whistle()
		audio_fx.play_shot(ratio)
	ball.release(target - restarter.global_position, power, lift, true)
	set_piece_player = null

func _release_ai_penalty() -> void:
	var restarter := set_piece_player
	if restarter == null:
		return
	var aim_y: float = penalty_ai_committed_aim_y
	if match_team_size != 11:
		# Legacy 5v5 contract is intentionally unchanged.
		var penalty_goal := ChessFootballMath.goal_center(set_piece_team_id, match_pitch)
		var defending_keeper: Footballer = teams[1 - set_piece_team_id][0]
		var keeper_side := signf(defending_keeper.global_position.y - penalty_goal.y)
		if absf(keeper_side) < 0.01:
			keeper_side = 1.0
		aim_y = -keeper_side * 0.78
	var penalty_target := _penalty_target(set_piece_team_id, aim_y)
	var penalty_lift := _safe_shot_lift(
		restarter,
		penalty_target,
		PENALTY_SHOT_POWER,
		PENALTY_SHOT_LIFT,
	)
	restarter.play_action("shoot", 0.78)
	if audio_fx != null:
		audio_fx.play_shot(0.68)
	ball.release(penalty_target - restarter.global_position, PENALTY_SHOT_POWER, penalty_lift, true)
	set_piece_player = null

func _move_human_penalty_keeper(axis: float, delta: float) -> void:
	var keeper: Footballer = teams[0][0]
	if keeper == null or keeper.sent_off:
		return
	var goal := ChessFootballMath.goal_center(1, match_pitch)
	var y_limit := ChessFootballMath.goal_half_width(match_pitch) - 14.0
	var old_y := keeper.global_position.y
	keeper.global_position.y = clampf(
		old_y + clampf(axis, -1.0, 1.0) * PENALTY_KEEPER_MOVE_SPEED * delta,
		goal.y - y_limit,
		goal.y + y_limit,
	)
	# The manual penalty shuffle used to teleport visually with ZERO velocity,
	# so even a moving keeper looked like an idle cardboard cutout.
	keeper.velocity = Vector2(0.0, (keeper.global_position.y - old_y) / maxf(delta, 0.001))
	keeper._sync_locomotion(false)

func penalty_preview_visible() -> bool:
	return (
		set_piece_active
		and set_piece_kind == "PENALTI"
		and set_piece_team_id == 0
		and penalty_human_ready
	)

func penalty_preview_target() -> Vector2:
	return _penalty_target(0, penalty_aim_y)

func mobile_attack_goal_screen_position() -> Vector2:
	if presentation_3d == null:
		return Vector2(-10000.0, -10000.0)
	return presentation_3d.attack_goal_screen_position(0)

func mobile_activate_dribble(screen_position: Vector2) -> bool:
	if match_finished or halftime_active:
		return false
	if (
		presentation_3d == null
		or controlled == null
		or ball.carrier != controlled
		or set_piece_active
		or kickoff_active
		or goal_restart_active
	):
		return false
	var target_world := presentation_3d.world_position_for_screen(screen_position)
	if target_world.x < -9000.0:
		return false
	var direction := target_world - controlled.global_position
	if direction.length() < 32.0:
		return false
	return _try_dribble(direction)

func mobile_player_screen_position(player: Footballer) -> Vector2:
	if presentation_3d == null or player == null:
		return Vector2(-10000.0, -10000.0)
	return presentation_3d.screen_position_for_player(player)

func mobile_touch_target(
	screen_position: Vector2,
	player_radius: float = 76.0,
	goal_half_width: float = 118.0,
	goal_half_height: float = 150.0,
) -> Dictionary:
	if presentation_3d == null or pause_menu_open:
		return {}

	var can_shoot := (
		ball.carrier == controlled
		or (
			set_piece_active
			and set_piece_kind == "PENALTI"
			and set_piece_team_id == 0
			and penalty_human_ready
		)
	)
	if can_shoot:
		var goal_position := mobile_attack_goal_screen_position()
		if (
			absf(screen_position.x - goal_position.x) <= goal_half_width
			and absf(screen_position.y - goal_position.y) <= goal_half_height
		):
			return {"kind": "goal"}

	var best_player: Footballer = null
	# The rival ball carrier has an enlarged touch magnet. Starting the
	# comparison at player_radius silently cancelled that larger reach.
	# Still choose the nearest eligible player when touch areas overlap.
	var best_distance := INF
	for team in teams:
		for player in team:
			if player.sent_off:
				continue
			var player_screen := mobile_player_screen_position(player)
			var distance := screen_position.distance_to(player_screen)
			var magnet_radius := player_radius
			if player == ball.carrier and player.team_id == 1:
				magnet_radius *= 1.24
			if distance <= magnet_radius and distance < best_distance:
				best_distance = distance
				best_player = player

	if best_player == null:
		return {}
	return {
		"kind": "teammate" if best_player.team_id == 0 else "opponent",
		"player": best_player,
	}

func mobile_begin_context_pass(player: Footballer) -> bool:
	if match_finished or halftime_active:
		return false
	if set_piece_active:
		if not human_set_piece_available():
			return false
		if (
			player == null or player.sent_off or player.team_id != 0
			or player == set_piece_player
			or (match_team_size == 11 and player.xi_collision_down_seconds > 0.0)
		):
			return false
		set_piece_touch_target = player
		return true
	return _begin_pass_charge(player)

func mobile_release_context_pass() -> bool:
	if match_finished or halftime_active:
		return false
	if set_piece_active:
		var target := set_piece_touch_target
		set_piece_touch_target = null
		return _release_outfield_set_piece(target) if human_set_piece_available() and target != null else false
	return _release_charged_pass()

func mobile_cancel_context_pass() -> void:
	if set_piece_active:
		set_piece_touch_target = null
		return
	_cancel_pass_charge()

func mobile_activate_teammate(player: Footballer) -> bool:
	if match_finished or halftime_active:
		return false
	if set_piece_active or player == null or player.sent_off or player.team_id != 0:
		return false
	_cancel_shot_charge()
	_cancel_pass_charge()
	var previous_controlled: Footballer = controlled
	_select_player(player, true)
	if controlled != previous_controlled:
		_show_action_feedback("CAMBIO DE JUGADOR")
	return controlled == player

func mobile_activate_opponent(player: Footballer, aggressive: bool = false) -> bool:
	if match_finished or halftime_active:
		return false
	if set_piece_active or player == null or player.sent_off or player.team_id != 1:
		return false
	# An opponent tap cannot be a defensive action while our selected
	# keeper owns the ball. Do not cancel distribution or transfer
	# control to a defender and let the keeper AI release it instead.
	if match_team_size == 11 and controlled != null and controlled.role == "keeper" and ball.carrier == controlled:
		return false
	_cancel_shot_charge()
	var nearest := _nearest_player_to_ball(0)
	if nearest != null and (
		controlled == null
		or controlled.sent_off
		or controlled.global_position.distance_to(player.global_position)
			> nearest.global_position.distance_to(player.global_position) + 18.0
	):
		_select_player(nearest)
	if player != ball.carrier:
		return false
	return _try_tackle(controlled, aggressive)

func mobile_begin_context_shot(aim_y: float = 0.0) -> bool:
	if match_finished or halftime_active:
		return false
	if controlled != null and controlled.keeper_dive_recovery_active():
		return false
	var wanted_aim := clampf(aim_y, -1.0, 1.0)
	if (
		set_piece_active
		and set_piece_kind == "PENALTI"
		and set_piece_team_id == 0
		and penalty_human_ready
	):
		penalty_aim_y = wanted_aim
		_begin_shot_charge(wanted_aim)
		return true
	if set_piece_active or ball.carrier != controlled or controlled == null:
		return false
	_begin_shot_charge(wanted_aim)
	return true

func mobile_update_context_shot(aim_y: float) -> void:
	var wanted_aim := clampf(aim_y, -1.0, 1.0)
	if (
		set_piece_active
		and set_piece_kind == "PENALTI"
		and set_piece_team_id == 0
		and penalty_human_ready
	):
		penalty_aim_y = wanted_aim
	shot_aim_y_input = wanted_aim

func mobile_release_context_shot() -> bool:
	if match_finished or halftime_active:
		return false
	if not shot_charging:
		return false
	if (
		set_piece_active
		and set_piece_kind == "PENALTI"
		and set_piece_team_id == 0
		and penalty_human_ready
	):
		_release_human_penalty()
		return true
	_release_charged_shot()
	return true

func mobile_cancel_context_shot() -> void:
	_cancel_shot_charge()

func _check_ball_out() -> void:
	if goal_restart_active or kickoff_active or set_piece_active or ball.carrier != null:
		return
	var pitch := match_pitch
	var point := ball.global_position
	var last_touch := ball.last_touch_team_id

	if point.y < pitch.position.y - RESTART_OUT_MARGIN or point.y > pitch.end.y + RESTART_OUT_MARGIN:
		var restart_team := 1 - last_touch if last_touch in [0, 1] else 0
		var restart_y := pitch.position.y + RESTART_TOUCHLINE_INSET if point.y < pitch.position.y else pitch.end.y - RESTART_TOUCHLINE_INSET
		var restart_x := clampf(point.x, pitch.position.x + 90.0, pitch.end.x - 90.0)
		_prepare_set_piece("SAQUE DE BANDA", restart_team, Vector2(restart_x, restart_y), point)
		return

	var beyond_right := point.x > pitch.end.x + RESTART_OUT_MARGIN
	var beyond_left := point.x < pitch.position.x - RESTART_OUT_MARGIN
	if not beyond_right and not beyond_left:
		return
	if ChessFootballMath.in_goal_mouth(point, match_pitch) and ChessFootballMath.ball_fits_under_crossbar(ball.flight_height, match_pitch):
		return

	var attacking_team := 0 if beyond_right else 1
	var defending_team := 1 - attacking_team
	# Never label an ordinary clearance, pass, keeper deflection or stale loose
	# ball as a narrowly missed shot. This does not influence the restart.
	if (
		ball.last_release_was_shot
		and ball.shot_flight_seconds <= 3.0
		and last_touch == attacking_team
		and ChessFootballMath.close_shot_miss_at_goal_line(
			point, ball.flight_height, attacking_team, match_pitch
		)
		and audio_fx != null
	):
		audio_fx.play_close_miss()
	if last_touch == defending_team:
		var corner_y := pitch.position.y + RESTART_GOAL_LINE_INSET if point.y < pitch.get_center().y else pitch.end.y - RESTART_GOAL_LINE_INSET
		var corner_x := pitch.end.x - RESTART_GOAL_LINE_INSET if beyond_right else pitch.position.x + RESTART_GOAL_LINE_INSET
		_prepare_set_piece("CÓRNER", attacking_team, Vector2(corner_x, corner_y))
	else:
		var goal_kick_depth := ChessFootballMath.goal_area_depth(pitch) if match_team_size == 11 else 120.0
		var goal_kick_x := pitch.end.x - goal_kick_depth if beyond_right else pitch.position.x + goal_kick_depth
		_prepare_set_piece("SAQUE DE PUERTA", defending_team, Vector2(goal_kick_x, pitch.get_center().y))

func _kickoff_position(team_id: int, player: Footballer) -> Vector2:
	if match_team_size == 11:
		return Formation.eleven_kickoff_position(team_id, player.squad_index, match_pitch, kickoff_team_id)
	var center := ChessFootballMath.PITCH_RECT.get_center()
	var side := -1.0 if team_id == 0 else 1.0
	var gap := KICKOFF_TEAM_HALF_GAP if team_id == kickoff_team_id else KICKOFF_RIVAL_HALF_GAP
	match player.squad_index:
		0:
			return player.home_position
		1:
			return Vector2(center.x + side * 390.0, center.y - 205.0)
		2:
			return Vector2(center.x + side * (gap + 80.0), center.y)
		3:
			return Vector2(center.x + side * (gap + 230.0), center.y + 215.0)
		4:
			return Vector2(center.x + side * gap, center.y - 185.0)
	return player.home_position

func _prepare_kickoff(team_id: int, is_initial: bool) -> void:
	ai_xi_vision_run_memory.clear()
	_reset_xi_throw()
	_cancel_committed_slides()
	_cancel_shot_charge()
	_cancel_pass_charge()
	penalty_human_ready = false
	penalty_aim_y = 0.0
	pending_tackle_player = null
	pending_tackle_seconds = 0.0
	goal_restart_active = false
	goal_restart_seconds_remaining = 0.0
	set_piece_active = false
	set_piece_player = null
	kickoff_team_id = clampi(team_id, 0, 1)
	kickoff_active = true
	kickoff_seconds_remaining = KICKOFF_FREEZE_SECONDS

	for id in range(2):
		for player in teams[id]:
			if player.keeper_dive_landing != "none":
				player.keeper_dive_landing = "none"
				player.keeper_dive_extension = 0.0
				player.keeper_save_seconds = 0.0
				player.keeper_hold_seconds = 0.0
			player.global_position = _kickoff_position(id, player)
			player.velocity = Vector2.ZERO
			# A previous goal's shot/pass follow-through must not appear
			# while the next taker waits at the centre spot.
			player.action_lock_seconds = 0.0
			player.action_visual_duration_seconds = 0.0
			player._sync_locomotion(false)

	var center: Vector2 = match_pitch.get_center()
	var starter_index := 10 if match_team_size == 11 else 2
	var starter: Footballer = teams[kickoff_team_id][starter_index]
	if match_team_size == 11 and (starter.sent_off or starter.xi_collision_down_seconds > 0.0):
		var standing := _nearest_outfield_player_to_point(kickoff_team_id, center, true)
		if standing != null:
			starter = standing
		elif starter.sent_off:
			starter = _nearest_outfield_player_to_point(kickoff_team_id, center)
	elif starter.sent_off:
		starter = _nearest_outfield_player_to_point(kickoff_team_id, center)
	starter.global_position = center - starter.ball_anchor()
	starter.velocity = Vector2.ZERO
	ball.attach_to(starter)
	ball.velocity = Vector2.ZERO

	if kickoff_team_id == 0:
		_select_player(starter)
	else:
		_select_player(_nearest_player_to_ball(0))

	var team_name := "FC Matthias" if kickoff_team_id == 0 else "Real Enroque"
	last_goal_text = ("SACA · " if is_initial else "REANUDA · ") + team_name

func _update_kickoff(delta: float) -> void:
	kickoff_seconds_remaining = maxf(0.0, kickoff_seconds_remaining - delta)
	for id in range(2):
		for player in teams[id]:
			player.velocity = Vector2.ZERO
	if kickoff_seconds_remaining > 0.0:
		return

	kickoff_active = false
	last_goal_text = ""
	if audio_fx != null:
		audio_fx.play_whistle()
	var starter_index := 10 if match_team_size == 11 else 2
	var receiver_index := 6 if match_team_size == 11 else KICKOFF_RECEIVER_INDEX
	var starter: Footballer = teams[kickoff_team_id][starter_index]
	var receiver: Footballer = teams[kickoff_team_id][receiver_index]
	if match_team_size == 11:
		# Preparation may choose a replacement taker. The attached ball is
		# authoritative, not the original centre-forward roster index.
		if ball.carrier != null and ball.carrier.team_id == kickoff_team_id:
			starter = ball.carrier
		if receiver == starter or receiver.sent_off or receiver.xi_collision_down_seconds > 0.0:
			receiver = null
			var best_distance := INF
			for teammate: Footballer in teams[kickoff_team_id]:
				if teammate == starter or teammate.sent_off or teammate.role == "keeper" or teammate.xi_collision_down_seconds > 0.0:
					continue
				var distance: float = teammate.global_position.distance_squared_to(ball.global_position)
				if distance < best_distance:
					best_distance = distance
					receiver = teammate
	var direction: Vector2 = Vector2.RIGHT if kickoff_team_id == 0 else Vector2.LEFT
	if receiver != null:
		direction = receiver.global_position - starter.global_position
	starter.play_action("pass", 0.60)
	if audio_fx != null:
		audio_fx.play_pass()
	ball.release(direction, KICKOFF_AI_PASS_POWER)
	if kickoff_team_id == 0 and receiver != null:
		_select_player(receiver)

func _toggle_camera_mode() -> void:
	camera_mode = CAMERA_MODE_TACTICAL if camera_mode == CAMERA_MODE_BROADCAST else CAMERA_MODE_BROADCAST
	camera_hint_seconds = 4.5

func _update_3d_presentation(delta: float) -> void:
	if presentation_3d != null:
		presentation_3d.sync_presentation(delta, camera_mode)

func _spawn_match() -> void:
	var pitch: Rect2 = match_pitch
	for team_id in range(2):
		for index in range(match_team_size):
			var position: Vector2 = Formation.home_position(match_team_size, team_id, index, pitch)
			var player := Footballer.new()
			add_child(player)
			player.configure(
				team_id, index, Formation.role_for(match_team_size, index),
				position, TEAM_COLORS[team_id], match_team_size
			)
			player.visible = false
			teams[team_id].append(player)
	ball = FootballBall.new()
	ball.global_position = match_pitch.get_center()
	add_child(ball)
	ball.visible = false

func debug_team_counts() -> Array[int]:
	return [teams[0].size(), teams[1].size()]

func debug_ball_exists() -> bool:
	return is_instance_valid(ball)

func debug_pitch_exists() -> bool:
	return presentation_3d != null

func debug_camera_mode() -> String:
	return camera_mode

func debug_toggle_camera_mode() -> void:
	_toggle_camera_mode()

func debug_3d_ready() -> bool:
	return presentation_3d != null and presentation_3d.debug_camera_is_3d()

func debug_audio_ready() -> bool:
	return audio_fx != null

func debug_match_sfx_enabled() -> bool:
	return audio_fx != null and audio_fx.sfx_enabled

func debug_toggle_match_sfx() -> void:
	_toggle_match_sfx()

func debug_match_sfx_button_text() -> String:
	return pause_sfx_button.text if pause_sfx_button != null else ""

func debug_audio_stream_names() -> Array[String]:
	return audio_fx.debug_stream_names() if audio_fx != null else []

func debug_3d_animated_players() -> int:
	return presentation_3d.debug_animated_players() if presentation_3d != null else 0

func debug_3d_visible_players() -> int:
	return presentation_3d.debug_visible_players() if presentation_3d != null else 0

func debug_penalty_aim_visible() -> bool:
	return presentation_3d.debug_penalty_aim_visible() if presentation_3d != null else false

func debug_3d_ball_height() -> float:
	return presentation_3d.debug_ball_render_height() if presentation_3d != null else -1.0

func debug_sync_presentation() -> void:
	_update_3d_presentation(0.0)

func debug_focus_presentation() -> void:
	_update_3d_presentation(1.0)

func debug_refresh_hud() -> void:
	_refresh_hud()

func debug_try_tackle(player: Footballer, aggressive: bool = false) -> bool:
	return _try_tackle(player, aggressive)

func debug_try_dribble(direction: Vector2) -> bool:
	return _try_dribble(direction)

func debug_keeper_track_y_limit() -> float:
	return minf(
		ChessFootballMath.goal_half_width(match_pitch) * KEEPER_TRACK_Y_RATIO,
		KEEPER_TRACK_MAX_Y,
	)

func debug_auto_dribble_direction(player: Footballer) -> Vector2:
	return _auto_dribble_direction(player)

func debug_penalty_area_contains(attacking_team_id: int, point: Vector2) -> bool:
	return _in_penalty_area(attacking_team_id, point)

func debug_penalty_spot(attacking_team_id: int) -> Vector2:
	return _penalty_spot(attacking_team_id)

func debug_set_piece_spot() -> Vector2:
	return set_piece_spot

func debug_prepare_penalty(team_id: int) -> void:
	_prepare_set_piece("PENALTI", team_id, _penalty_spot(team_id))

func debug_human_penalty_ready() -> bool:
	return penalty_human_ready

func debug_penalty_target(aim_y: float) -> Vector2:
	return _penalty_target(0, aim_y)

func debug_set_penalty_aim(aim_y: float) -> void:
	penalty_aim_y = clampf(aim_y, -1.0, 1.0)

func debug_force_human_penalty_shot(ratio: float, aim_y: float) -> void:
	penalty_human_ready = true
	penalty_aim_y = clampf(aim_y, -1.0, 1.0)
	_begin_shot_charge(penalty_aim_y)
	shot_charge_seconds = SHOT_CHARGE_SECONDS * clampf(ratio, 0.0, 1.0)
	_release_human_penalty()

func debug_move_penalty_keeper(axis: float, delta: float) -> void:
	_move_human_penalty_keeper(axis, delta)

func debug_apply_foul_card(
	player: Footballer,
	aggressive: bool = true,
	forward_distance: float = 20.0,
) -> String:
	return _apply_foul_card(
		player,
		{
			"aggressive": aggressive,
			"forward_distance": forward_distance,
		},
	)

func debug_try_keeper_save(player: Footballer) -> bool:
	return _keeper_try_save(player)

func debug_keeper_distribution_plan(player: Footballer, distribution_age: float) -> Dictionary:
	return _keeper_distribution_plan(player, distribution_age)

func debug_try_claim_loose_ball() -> void:
	_try_claim_loose_ball()

func debug_ai_dribble_target(player: Footballer) -> Vector2:
	return _ai_dribble_target(player)

func debug_ai_adaptive_level() -> int:
	return ai_adaptive_level

func debug_ai_adaptive_decision_interval() -> float:
	return _ai_adaptive_decision_interval()

func debug_set_ai_adaptation_window(human_pressure: float, cpu_pressure: float) -> void:
	ai_adapt_human_pressure = human_pressure
	ai_adapt_cpu_pressure = cpu_pressure

func debug_evaluate_ai_adaptation() -> void:
	_evaluate_ai_adaptation()

func debug_ai_primary_presser(team_id: int) -> Footballer:
	return _ai_primary_presser(team_id)

func debug_ai_secondary_presser(team_id: int) -> Footballer:
	return _ai_secondary_presser(team_id, _ai_primary_presser(team_id))

func debug_ai_cover_target(player: Footballer, threat_position: Vector2) -> Vector2:
	return _ai_cover_target(player, threat_position)

func debug_ai_support_target(player: Footballer) -> Vector2:
	return _ai_support_target(player)

func debug_force_ai_attack(player: Footballer) -> void:
	_ai_attack(player)

func debug_step_ai(delta: float) -> void:
	_update_ai(delta)

func debug_kickoff_team() -> int:
	return kickoff_team_id

func debug_kickoff_active() -> bool:
	return kickoff_active

func debug_goal_restart_active() -> bool:
	return goal_restart_active

func debug_set_piece_active() -> bool:
	return set_piece_active

func debug_set_piece_kind() -> String:
	return set_piece_kind

func debug_set_piece_team() -> int:
	return set_piece_team_id

func debug_check_ball_out() -> void:
	_check_ball_out()

func debug_force_set_piece_ready() -> void:
	if set_piece_active and not xi_throw_phase.is_empty():
		# Advance the real sequence, not a teleport to ready.
		for step in range(600):
			if not set_piece_active or human_set_piece_available():
				break
			_update_set_piece(0.05)
		return
	if set_piece_active:
		for team in teams:
			for player in team:
				player._process(RESTART_FREEZE_SECONDS)
		_update_set_piece(RESTART_FREEZE_SECONDS)

func debug_force_goal_restart_ready() -> void:
	if goal_restart_active:
		for team in teams:
			for player in team:
				player._process(GOAL_CELEBRATION_SECONDS)
		_update_goal_restart(GOAL_CELEBRATION_SECONDS)

func debug_prepare_kickoff(team_id: int) -> void:
	_prepare_kickoff(team_id, true)

func debug_force_kickoff_ready() -> void:
	if kickoff_active:
		for team in teams:
			for player in team:
				player._process(KICKOFF_FREEZE_SECONDS)
		_update_kickoff(KICKOFF_FREEZE_SECONDS)

func debug_score_goal(team_id: int) -> void:
	_score_goal(team_id)

func debug_check_goal() -> void:
	_check_goal()

func debug_resolve_goal_frame_collision(
	previous_position: Vector2,
	previous_height: float,
) -> String:
	return _resolve_goal_frame_collision(previous_position, previous_height)

func debug_shot_power_for_ratio(ratio: float) -> float:
	return _shot_power_from_ratio(ratio)

func debug_shot_lift_for_ratio(ratio: float) -> float:
	return _shot_lift_from_ratio(ratio)

func debug_shot_profile_for_ratio(ratio: float) -> String:
	return _shot_profile_name(ratio)

func debug_assisted_shot_target(player: Footballer, aim_y: float) -> Vector2:
	return _assisted_shot_target(player, aim_y)

func debug_safe_shot_lift(
	player: Footballer,
	target: Vector2,
	power: float,
	requested_lift: float,
) -> float:
	return _safe_shot_lift(player, target, power, requested_lift)

func debug_predicted_shot_height_at_goal(
	player: Footballer,
	target: Vector2,
	power: float,
	lift: float,
) -> float:
	return _predicted_shot_height_at_goal(player, target, power, lift)

func debug_tackle_hitbox(player: Footballer, target_position: Vector2) -> Dictionary:
	return _tackle_hitbox(player, target_position)

func debug_update_active_tackle_contacts() -> void:
	_update_active_tackle_contacts()

func debug_step_pending_tackle(delta: float) -> void:
	_update_pending_tackle_claim(delta)

func debug_force_shot_charge(ratio: float, aim_y: float = 0.0) -> void:
	shot_charging = true
	shot_charge_seconds = SHOT_CHARGE_SECONDS * clampf(ratio, 0.0, 1.0)
	shot_aim_y_input = clampf(aim_y, -1.0, 1.0)

func debug_release_charged_shot() -> void:
	_release_charged_shot()

func debug_shot_charge_ratio() -> float:
	return _shot_charge_ratio()

func debug_pass_charge_ratio() -> float:
	return _pass_charge_ratio()

func debug_pass_power_for_ratio(ratio: float) -> float:
	return _pass_power_from_ratio(ratio)

func debug_begin_directional_pass_charge(direction: Vector2) -> bool:
	return _begin_directional_pass_charge(direction)

func debug_release_charged_pass() -> bool:
	return _release_charged_pass()

func debug_pass_target() -> Footballer:
	return pass_target

func debug_pause_menu_open() -> bool:
	return pause_menu_open

func debug_toggle_pause_menu() -> void:
	_toggle_pause_menu()

func debug_pause_first_option() -> String:
	return pause_exit_button.text if pause_exit_button != null else ""

func debug_pause_button_text() -> String:
	return pause_menu_button.text if pause_menu_button != null else ""