extends CharacterBody2D

# Emitted when HP hits 0 and can_die is on (the horde arena listens to restart the fight)
signal died

# Unlocked abilities. The tutorial turns them off and unlocks them one by one;
# in the test room everything is on. (Focus Spirit, Onrush, Upstanding Slash and E.G.O.
# have their own has_* switches further down.)
@export_group("Abilities")
@export var has_jump: bool = true
@export var has_dash: bool = true
@export var has_attack: bool = true                # Level Slash and the basic air attack
@export var has_up_attack: bool = true
@export var has_dive: bool = true                  # down + attack in the air (pogo)
@export var has_block: bool = true
@export var has_parry: bool = true
@export var has_spear: bool = true
@export var has_stagger_escape: bool = true        # dash out of a stagger, paying HP
# Upgrades: with these off, each move is its basic version (the one Gebura starts the game with).
@export var has_ground_combo: bool = true          # off = "Ataque básico": single hit, no 3-hit combo (Level Slash)
@export var has_full_spear: bool = true            # off = "Ataque dash": a single thrust instead of 3 (Spear)
@export var has_full_focus_spirit: bool = true     # off = "Aura resistente": short, only reduces damage taken (Focus Spirit)
@export var has_full_onrush: bool = true           # off = "Ataque embestida": one strike, no chain, can clash, not invulnerable (Onrush)
@export var has_emotion_bar: bool = true           # off = the Emotion Bar doesn't exist yet (hidden, doesn't fill)
@export_group("")

# Movement tuning (exported so they can be tweaked from the Inspector while testing)
@export var move_speed: float = 140.0
var frozen: bool = false                              # can't move at all, not even turn (set by the level)
var walk_only: bool = false                           # too hurt to do anything but walk (set by the level)
var is_limping: bool = false                          # hurt: walks with the limping animation (set by the level)
var story_safe: bool = false                          # a scripted moment: nothing can hurt or kill her (no blinking either)
@export var acceleration: float = 1200.0
@export var friction: float = 1400.0

# Jump tuning
@export var jump_velocity: float = -320.0
@export var gravity: float = 900.0
@export var fall_gravity_multiplier: float = 1.5   # falls faster than it rises, feels less floaty
@export var max_fall_speed: float = 400.0
@export var jump_cut_multiplier: float = 0.5       # releasing jump early makes a shorter jump

# Game feel helpers
@export var coyote_time: float = 0.1               # can still jump shortly after leaving a ledge
@export var jump_buffer_time: float = 0.1          # jump pressed slightly before landing still counts

# Level Slash tuning
@export var attack_friction: float = 600.0         # how fast the attack lunge slows down
@export var hitstop_duration: float = 0.05         # tiny freeze when a hit connects
@export var show_attack_debug: bool = true         # draws the hitbox while it is active

# Dash tuning
@export var dash_speed: float = 340.0
@export var dash_duration: float = 0.15
@export var dash_cooldown: float = 0.35
@export var dash_ghost_interval: float = 0.03      # how often an afterimage is left behind

# Spear (attack during a dash): a fast piercing thrust that uses charges
@export var spear_speed: float = 380.0
@export var spear_max_charges: int = 3
@export var spear_recharge_time: float = 5.0      # once all charges are spent, seconds until all of them come back

# Upstanding Slash (air attacks). Unlocked at K Corp. in the story; on for testing.
@export var has_upstanding_slash: bool = true
@export var upstanding_hover_hits: int = 3         # air slashes per jump that keep Gebura floating
@export var upstanding_lift: float = -60.0         # small upward push on each floating slash
@export var upstanding_hover_gravity: float = 0.15 # gravity multiplier while a floating slash is active

# Health and Stagger
@export var max_hp: int = 100
@export var can_die: bool = false          # off = HP refills at 0 (testing); on = emits "died"
@export var max_stagger: float = 100.0
@export var stagger_decay_delay: float = 1.0       # seconds without being hit (and not blocking) before the bar drains
@export var stagger_decay_rate: float = 20.0       # stagger points drained per second
@export var staggered_duration: float = 1.2        # how long Gebura is stunned when the bar breaks
@export var hurt_duration: float = 0.3             # hitstun after an unblocked hit
@export var invulnerability_time: float = 0.6      # i-frames after taking HP damage
@export var hurt_knockback: float = 140.0
@export var block_pushback: float = 70.0
@export var show_debug_stats: bool = false         # old HP / Stagger text above Gebura (the HUD replaces it)

# Parry: press block right before a hit lands
@export var parry_window: float = 0.15             # seconds after pressing block where a hit counts as a parry
@export var parry_lockout: float = 0.15            # extra time before a new press can open the window (stops spamming)
@export var parries_to_clear_stagger: int = 3      # this many parries in a row empty the Stagger bar
@export var parry_hitstop: float = 0.08
# Assist options (accessibility / testing)
@export var auto_parry: bool = false               # every blocked hit from the front counts as a parry

# Focus Spirit: short cast, then a temporary damage buff with a red aura
@export var has_focus_spirit: bool = true          # unlocked through the story; on for testing
@export var focus_cast_time: float = 0.5           # Gebura stands still while focusing
@export var focus_duration: float = 8.0            # how long the buff lasts
@export var focus_cooldown: float = 14.0           # counted from the moment it is cast
@export var focus_damage_multiplier: float = 1.3
# Empowered Focus: winning a clash with Focus Spirit (walking into an attack) gives a stronger buff
@export var focus_empowered_damage_multiplier: float = 1.5
@export var focus_empowered_extra_duration: float = 4.0
@export var focus_empowered_strength: int = 3      # like LoR's "gain 3 Strength": +1 to every clash roll
@export var focus_empowered_cooldown_refund: float = 0.5  # fraction of the cooldown given back
# Basic version ("Aura resistente"): shorter and it only cuts the damage Gebura takes
@export var basic_focus_duration: float = 4.0
@export var basic_focus_damage_reduction: float = 0.3          # takes 30% less damage
@export var basic_focus_empowered_damage_reduction: float = 0.5  # 50% less after winning a clash while casting
@export var basic_focus_empowered_extra_duration: float = 2.0

# Onrush (blunt damage): Gebura drifts forward dragging her blade (you can steer it).
# On contact she strikes, and if the strike connects she drifts again automatically, harder each time.
@export var has_onrush: bool = true                # unlocked through the story; on for testing
@export var onrush_drift_speed: float = 280.0
@export var onrush_drift_time: float = 0.5         # how long a drift lasts if it doesn't touch anyone
@export var onrush_turn_acceleration: float = 2400.0  # how fast you can turn the drift around
@export var onrush_strike_time: float = 0.2
@export var onrush_base_damage: int = 15
@export var onrush_damage_step: float = 0.25       # +25% damage for every chained strike
@export var onrush_max_chain: int = 6
@export var onrush_cooldown: float = 5.0
# Basic version ("Ataque embestida"): its single strike can clash with these dice
@export var basic_onrush_dice: Array = [[7, 13]]

# Stagger escape ("botón de auxilio"): press dash while staggered to break free with a dash, paying HP.
# It needs at least (low-HP Emotion threshold + cost) of max HP, so it never drops you into
# the low-HP zone by itself and never leaves you at 1 HP.
@export var stagger_escape_cost: float = 0.15      # fraction of max HP it costs
@export var stagger_escape_invulnerability: float = 0.4
@export var vulnerable_duration: float = 12.0          # after getting staggered, Gebura takes extra damage this long (even if she escapes)
@export var vulnerable_damage_multiplier: float = 2.0

# Guard-breaking attacks: blocking them breaks the Stagger bar at once (no HP damage).
# A parry still works, and parrying one is risky, so it clears Gebura's whole Stagger bar as a reward.
@export var parry_beats_guard_break: bool = true

# Clashes (like Library of Ruina): if Gebura and an enemy attack at almost the same time and close
# to each other, they clash: each side rolls its attack's dice one by one and the higher roll hits.
# "dice" in every attack is a list of [min, max]. Every 3 points of Strength over the enemy = +1 per roll.
@export var strength: int = 0
@export var clash_window: float = 0.2              # how close in time both attacks must start
@export var clash_distance: float = 90.0           # how close they must be
@export var clash_round_time: float = 0.75         # time per pair of dice

# Focus Spirit can clash while she is focusing, with its LoR dice: a Block die and a Slash die.
# A die with "block" as third value doesn't hit: winning with it staggers the enemy by the difference,
# losing with it only lets the difference through.
const FOCUS_SPIRIT_DICE = [[8, 12, "block"], [5, 7]]

# Down + attack in the air: a diagonal plunging thrust (like Hornet's down attack in Silksong).
# Hitting something bounces Gebura back up (pogo) and gives back the air dash and air attack.
@export var dive_speed: float = 360.0
@export var dive_angle_degrees: float = 50.0       # 0 = straight forward, 90 = straight down
@export var pogo_bounce_speed: float = 300.0
@export var pogo_push_back: float = 20.0

# Tutorial helper: if 0 or more, the Stagger bar can't go above this and never breaks (-1 = off)
var stagger_cap: float = -1.0

# Testing helpers for the Stagger bar
@export var starting_stagger: float = 0.0          # Stagger at the start (and after recovering from a stagger)
@export var stagger_passive_recovery: bool = true  # the bar drains by itself after a moment without hits (off = only parries lower it)

# Emotion Bar: fills while fighting well; when full, R manifests the E.G.O.
@export var max_emotion: float = 100.0
@export var emotion_gain_hit: float = 1.0          # common hits
@export var emotion_gain_strong_hit: float = 3.0   # combo finisher, Onrush strikes
@export var emotion_gain_kill: float = 4.0
@export var emotion_gain_block: float = 2.0
@export var emotion_gain_parry: float = 8.0
@export var emotion_gain_clash: float = 10.0
@export var emotion_no_damage_delay: float = 5.0   # seconds in combat without taking damage before it starts filling
@export var emotion_no_damage_rate: float = 1.0    # per second
@export var emotion_low_hp_threshold: float = 0.25 # fraction of max HP
@export var emotion_low_hp_delay: float = 3.0      # seconds holding on at low HP before it starts filling
@export var emotion_low_hp_rate: float = 1.5       # per second
@export var combat_memory: float = 4.0             # seconds after the last exchange that still count as "in combat"

# E.G.O. (Red Mist)
@export var has_ego: bool = true                   # unlocked in the story; on for testing
@export var ego_duration: float = 15.0             # the Emotion Bar drains over this time
@export var ego_damage_multiplier: float = 1.5     # Gebura's base E.G.O. buff
@export var greater_split_cooldown: float = 6.0    # Vertical and Horizontal, each

# Which sprite set Gebura uses outside of the E.G.O. Later the story will change this.
@export_enum("fixer", "mimicry", "ego") var appearance: String = "mimicry"
# Testing only: F1 cycles appearances, F2 fills the Emotion Bar
@export var debug_ego_controls: bool = true

# Drop-through platforms (one-way platforms live on physics layer 2)
@export var drop_through_time: float = 0.2
@export var climb_speed: float = 75.0              # going up and down ladders

# Placeholder poses taken from Gebura's Library of Ruina sprites, one set per appearance:
#   fixer   = Kali in her suit (start of the game)
#   mimicry = black coat with Mimicry
#   ego     = Red Mist E.G.O.
# The art faces LEFT by default. Each offset puts the feet on the node's origin.
# Textures are 3x the in-game size (Sprite2D is scaled to 1/3) so they stay sharp with canvas_items stretch.
const APPEARANCES = {
	"fixer": {
		"idle": {"texture": preload("res://assets/sprites/gebura/gebura_idle.png"), "offset": Vector2(-48, -159)},
		"move": {"texture": preload("res://assets/sprites/gebura/gebura_move.png"), "offset": Vector2(-83, -135)},
		"slash": {"texture": preload("res://assets/sprites/gebura/gebura_slash.png"), "offset": Vector2(-39, -150)},
		"pierce": {"texture": preload("res://assets/sprites/gebura/gebura_pierce.png"), "offset": Vector2(-207, -140)},
		"blunt": {"texture": preload("res://assets/sprites/gebura/gebura_blunt.png"), "offset": Vector2(-56, -177)},
		"block": {"texture": preload("res://assets/sprites/gebura/gebura_block.png"), "offset": Vector2(-51, -157)},
		"evade": {"texture": preload("res://assets/sprites/gebura/gebura_evade.png"), "offset": Vector2(-137, -151)},
		"damaged": {"texture": preload("res://assets/sprites/gebura/gebura_damaged.png"), "offset": Vector2(-45, -197)},
	},
	"mimicry": {
		"idle": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_idle.png"), "offset": Vector2(-147, -146)},
		"move": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_move.png"), "offset": Vector2(-102, -121)},
		"slash": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_slash.png"), "offset": Vector2(-130, -158)},
		"pierce": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_pierce.png"), "offset": Vector2(-257, -122)},
		"blunt": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_blunt.png"), "offset": Vector2(-65, -188)},
		"block": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_block.png"), "offset": Vector2(-88, -125)},
		"evade": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_evade.png"), "offset": Vector2(-179, -141)},
		"damaged": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_damaged.png"), "offset": Vector2(-153, -148)},
		"vertical_1": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_vertical_1.png"), "offset": Vector2(-50, -261)},
		"vertical_2": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_vertical_2.png"), "offset": Vector2(-203, -148)},
		"vertical_3": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_vertical_3.png"), "offset": Vector2(-210, -150)},
		"vertical_4": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_vertical_4.png"), "offset": Vector2(-214, -148)},
		"vertical_5": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_vertical_5.png"), "offset": Vector2(-151, -148)},
	},
	"ego": {
		"idle": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_idle.png"), "offset": Vector2(-99, -147)},
		"move": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_move.png"), "offset": Vector2(-69, -129)},
		"slash": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_slash.png"), "offset": Vector2(-325, -221)},
		"pierce": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_pierce.png"), "offset": Vector2(-339, -123)},
		"blunt": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_blunt.png"), "offset": Vector2(-120, -177)},
		"block": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_block.png"), "offset": Vector2(-85, -150)},
		"evade": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_evade.png"), "offset": Vector2(-216, -152)},
		"vertical_1": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_vertical_1.png"), "offset": Vector2(-50, -262)},
		"vertical_2": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_vertical_2.png"), "offset": Vector2(-204, -168)},
		"vertical_3": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_vertical_3.png"), "offset": Vector2(-208, -173)},
		"vertical_4": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_vertical_4.png"), "offset": Vector2(-211, -149)},
		"vertical_5": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_vertical_5.png"), "offset": Vector2(-162, -176)},
		"vertical_6": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_vertical_6.png"), "offset": Vector2(-363, -249)},
		"horizontal_1": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_horizontal_1.png"), "offset": Vector2(-80, -244)},
	},
}

# Level Slash: 3-hit ground combo. Times are seconds from the start of each hit.
# windup_pose is shown before active_start (empty = use the main pose from the start).
# Kali as a plain Fixer uses animated sprite sheets instead of single poses.
# Each sheet is one row of frames, all 215x257, drawn at 3x and facing RIGHT,
# with the feet at FIXER_ANCHOR (see assets/sprites/kali_hd/kali_frames.json).
const FIXER_FRAME_SIZE = Vector2(215, 257)
const FIXER_ANCHOR = Vector2(109, 201)
const FIXER_ANIMS = {
	"idle": {"texture": preload("res://assets/sprites/kali_hd/kali_idle.png"), "frames": 6},
	"run": {"texture": preload("res://assets/sprites/kali_hd/kali_run.png"), "frames": 8},
	"jump": {"texture": preload("res://assets/sprites/kali_hd/kali_jump.png"), "frames": 10},
	"fall": {"texture": preload("res://assets/sprites/kali_hd/kali_fall.png"), "frames": 3},
	"block": {"texture": preload("res://assets/sprites/kali_hd/kali_block.png"), "frames": 4},
	"parry": {"texture": preload("res://assets/sprites/kali_hd/kali_parry.png"), "frames": 6},
	"aura": {"texture": preload("res://assets/sprites/kali_hd/kali_aura.png"), "frames": 8},
	"attack": {"texture": preload("res://assets/sprites/kali_hd/kali_attack.png"), "frames": 6},
	"up_attack": {"texture": preload("res://assets/sprites/kali_hd/kali_up_attack.png"), "frames": 10},
	"air_attack": {"texture": preload("res://assets/sprites/kali_hd/kali_air_attack.png"), "frames": 10},
	"dash": {"texture": preload("res://assets/sprites/kali_hd/kali_dash.png"), "frames": 8},
	"dash_move": {"texture": preload("res://assets/sprites/kali_hd/kali_dash_move.png"), "frames": 8},
	"onrush": {"texture": preload("res://assets/sprites/kali_hd/kali_onrush.png"), "frames": 8},
	"hit": {"texture": preload("res://assets/sprites/kali_hd/kali_hit.png"), "frames": 3},
	"staggered": {"texture": preload("res://assets/sprites/kali_hd/kali_staggered.png"), "frames": 6},
	"death": {"texture": preload("res://assets/sprites/kali_hd/kali_death.png"), "frames": 8},
	"climb": {"texture": preload("res://assets/sprites/kali_hd/kali_climb.png"), "frames": 9},
	"hide": {"texture": preload("res://assets/sprites/kali_hd/kali_hide.png"), "frames": 6},
	"hurt_idle": {"texture": preload("res://assets/sprites/kali_hd/kali_hurt_idle.png"), "frames": 8},   # standing still, hurt: panting, holding her arm
	"limp": {"texture": preload("res://assets/sprites/kali_hd/kali_limp.png"), "frames": 12},   # hurt, limping (Mission 1 end)
}
# "ladderclimb3.wav" - freesound.org/s/478053 (CC0): one hand/foot on a rung
const LADDER_STEP_SOUND = preload("res://assets/audio/sfx/ladder_climb.ogg")
const LADDER_STEP_DISTANCE = 14.0     # pixels climbed between rung sounds
# Static frame for each old pose name (the clash sequence still asks for poses by name)
const FIXER_POSE_FRAMES = {
	"idle": ["idle", 0], "move": ["run", 2], "slash": ["attack", 3], "pierce": ["dash", 4], "blunt": ["onrush", 2],
	"block": ["block", 1], "evade": ["parry", 2], "damaged": ["hit", 1],
}
const DEATH_ANIMATION_TIME = 1.6

# hitbox_offset is for facing right; it gets mirrored when facing left.
const GROUND_COMBO = [
	{"page": "Level Slash", "basic_page": "Ataque básico", "upgrade": "has_ground_combo", "damage_type": "slash",
		"dice": [[5, 9], [5, 8]], "windup_pose": "", "pose": "slash", "duration": 0.30, "active_start": 0.06, "active_end": 0.14,
		"damage": 10, "lunge": 80.0, "hitbox_offset": Vector2(24, -4), "hitbox_size": Vector2(40, 34)},
	{"page": "Level Slash", "damage_type": "slash", "dice": [[5, 9], [5, 8]], "windup_pose": "", "pose": "pierce", "duration": 0.30, "active_start": 0.06, "active_end": 0.14,
		"damage": 10, "lunge": 100.0, "hitbox_offset": Vector2(30, -2), "hitbox_size": Vector2(52, 20)},
	{"page": "Level Slash", "damage_type": "slash", "dice": [[5, 9], [5, 8]], "windup_pose": "blunt", "pose": "slash", "duration": 0.45, "active_start": 0.14, "active_end": 0.24,
		"damage": 20, "lunge": 160.0, "hitbox_offset": Vector2(26, -6), "hitbox_size": Vector2(48, 40)},
]

# Upward slash (hold up + attack), on the ground or in the air
# Wind up low (slash pose), then the blade goes up (blunt pose, or vertical_1 for Mimicry / E.G.O.)
const UP_ATTACK = {"page": "Level Slash", "basic_page": "Ataque básico", "upgrade": "has_ground_combo", "damage_type": "slash", "dice": [[5, 9], [5, 8]], "windup_pose": "slash", "pose": "blunt", "duration": 0.30, "active_start": 0.07, "active_end": 0.17,
	"damage": 10, "lunge": 0.0, "hitbox_offset": Vector2(4, -40), "hitbox_size": Vector2(44, 36),
	"is_up_attack": true}

# Spear: fast thrust forward that ignores gravity and goes through enemies
# Startup (magic circle) -> rush forward -> three consecutive jabs, each one hitting again and harder.
const SPEAR_ATTACK = {"page": "Spear", "damage_type": "pierce", "dice": [[3, 8], [3, 7], [3, 7]], "windup_pose": "move", "pose": "pierce", "duration": 0.55, "active_start": 0.08, "active_end": 0.43,
	"damage": 6, "lunge": 0.0, "hitbox_offset": Vector2(34, -2), "hitbox_size": Vector2(64, 22),
	"is_spear": true, "rush_start": 0.08, "rush_end": 0.2,
	"jab_times": [0.12, 0.24, 0.36], "jab_damage": [6, 7, 8], "jab_active_time": 0.07}

# Basic Spear ("Ataque dash"): same rush, but a single thrust
const BASIC_DASH_ATTACK = {"page": "Ataque dash", "damage_type": "pierce", "dice": [[3, 8]], "windup_pose": "move", "pose": "pierce", "duration": 0.38, "active_start": 0.08, "active_end": 0.22,
	"damage": 10, "lunge": 0.0, "hitbox_offset": Vector2(34, -2), "hitbox_size": Vector2(64, 22),
	"is_spear": true, "rush_start": 0.08, "rush_end": 0.2,
	"jab_times": [0.12], "jab_damage": [10], "jab_active_time": 0.08}

# Upstanding Slash: chainable air slash that keeps Gebura slightly suspended
const UPSTANDING_SLASH = {"page": "Upstanding Slash", "damage_type": "slash", "dice": [[6, 10], [6, 9]], "windup_pose": "", "pose": "slash", "duration": 0.26, "active_start": 0.04, "active_end": 0.14,
	"damage": 10, "lunge": 0.0, "hitbox_offset": Vector2(24, -6), "hitbox_size": Vector2(42, 38),
	"is_upstanding": true}

# Greater Split (E.G.O. pages). The frames come from the current appearance (vertical_1, vertical_2...).
# For now they are triggered with the debug keys; later they will need a full Rage Bar.
# Vertical (based on Archived's "Goodbye"): dark windup with purple afterimages, a flurry of quick cuts,
# then one huge finishing split with a beam across the screen. Hits use the same "jab" system as Spear.
const GREATER_SPLIT_VERTICAL = {"page": "Greater Split: Vertical", "damage_type": "slash", "dice": [[20, 39]], "windup_pose": "", "pose": "idle", "duration": 1.3, "active_start": 0.3, "active_end": 1.0,
	"damage": 6, "lunge": 120.0, "hitbox_offset": Vector2(34, -20), "hitbox_size": Vector2(72, 80),
	"frame_prefix": "vertical", "frame_time": 0.2,
	"jab_times": [0.3, 0.38, 0.46, 0.54, 0.62, 0.85], "jab_damage": [6, 6, 6, 6, 6, 45], "jab_active_time": 0.07,
	"afterimage_color": Color(0.55, 0.2, 0.85, 0.5), "afterimage_until": 0.7}
# Horizontal (based on Archived): a long charge with the blade raised, then ONE enormous spinning cut
# that hits everything around her (both sides) and knocks them down.
const GREATER_SPLIT_HORIZONTAL = {"page": "Greater Split: Horizontal", "damage_type": "slash", "dice": [[28, 42]], "windup_pose": "blunt", "pose": "idle", "duration": 1.1, "active_start": 0.5, "active_end": 0.6,
	"damage": 50, "lunge": 0.0, "hitbox_offset": Vector2(0, -10), "hitbox_size": Vector2(640, 130),
	"frame_prefix": "horizontal", "frame_time": 0.1,
	"afterimage_color": Color(0.55, 0.2, 0.85, 0.45), "afterimage_until": 0.5, "knocks_up": true}

# Diagonal plunge (down + attack in the air). Uses Spear's dice: it's a thrust.
const DIVE_ATTACK = {"page": "Spear", "basic_page": "Picada", "upgrade": "has_full_spear", "damage_type": "pierce", "dice": [[3, 8], [3, 7]], "windup_pose": "move", "pose": "pierce",
	"duration": 0.7, "active_start": 0.07, "active_end": 0.7,
	"damage": 9, "lunge": 0.0, "hitbox_offset": Vector2(16, 18), "hitbox_size": Vector2(28, 28),
	"is_dive": true}

# Basic air attack ("Ataque aéreo"), before Upstanding Slash: one slash per press, no chaining and no floating,
# but you can keep swinging as long as you haven't landed
const AIR_ATTACK = {"page": "Ataque aéreo", "damage_type": "slash", "dice": [[6, 10], [6, 9]], "windup_pose": "", "pose": "slash", "duration": 0.28, "active_start": 0.04, "active_end": 0.14,
	"damage": 10, "lunge": 0.0, "hitbox_offset": Vector2(22, 0), "hitbox_size": Vector2(40, 40)}

@onready var visual: Node2D = $Visual
@onready var sprite: Sprite2D = $Visual/Sprite2D
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var hitbox_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D
@onready var hitbox_debug: ColorRect = $AttackHitbox/DebugRect
@onready var debug_stats_label: Label = $DebugStats
@onready var camera: Camera2D = $Camera2D
@onready var stagger_icon: Sprite2D = $StaggerIcon

var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var facing_direction: int = 1                      # 1 = right, -1 = left
var current_pose: String = ""

# Attack state
var is_attacking: bool = false
var current_attack: Dictionary = {}
var combo_step: int = 0                            # 1..3 during the ground combo, 0 otherwise
var attack_timer: float = 0.0
var attack_queued: bool = false                    # attack pressed during a hit, chains the next one
var air_attack_used: bool = false
var hit_targets: Array = []                        # hurtboxes already hit by the current swing

# Dash state
var is_dashing: bool = false
var dash_direction: int = 1
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_ghost_timer: float = 0.0
var air_dash_used: bool = false

# Spear state
var spear_charges: int = 3
var spear_recharge_timer: float = 0.0

# Upstanding Slash state
var attack_effect_spawned: bool = false            # the swing effect of the current hit was already shown
var spear_jab_index: int = -1                     # which of the three jabs is happening (-1 = none yet)
var air_slash_count: int = 0                       # air slashes done in the current jump
var is_hovering: bool = false                      # current air slash is keeping Gebura up

# Defense state
var hp: int = 100
var stagger: float = 0.0
var time_since_hit: float = 0.0
var is_blocking: bool = false
var is_hurt: bool = false
var hurt_timer: float = 0.0
var is_staggered: bool = false
var staggered_timer: float = 0.0
var vulnerable_timer: float = 0.0   # > 0 while the after-stagger weakness lasts
var invulnerable_timer: float = 0.0

# Parry state
var parry_timer: float = 0.0                       # > 0 while the parry window is open
var parry_lockout_timer: float = 0.0
var parry_pose_timer: float = 0.0                  # shows the parry pose for a moment
var consecutive_parries: int = 0

# Focus Spirit state
var is_focusing: bool = false                      # casting (can't act)
var focus_cast_timer: float = 0.0
var focus_active_timer: float = 0.0                # > 0 while the buff is on
var focus_cooldown_timer: float = 0.0
var focus_empowered: bool = false                  # current buff came from winning a clash

# Focus Spirit effect nodes (built in code, see setup_focus_effects)
var focus_aura_particles: CPUParticles2D
var focus_aura_sprite: Sprite2D                    # copy of Gebura's sprite with the aura shader, behind her
var focus_aura_material: ShaderMaterial
var focus_aura_tween: Tween

# Onrush state
enum OnrushPhase { DRIFT, STRIKE, RECOVERY }
var is_onrushing: bool = false
var onrush_phase: OnrushPhase = OnrushPhase.DRIFT
var onrush_timer: float = 0.0
var onrush_chain: int = 0
var onrush_ignored_targets: Array = []             # just-struck enemies, ignored until the hitbox leaves them
var onrush_cooldown_timer: float = 0.0
var onrush_trail: Line2D = null
var onrush_mist: CPUParticles2D

# Emotion / E.G.O. state
var emotion: float = 0.0
var in_combat_timer: float = 0.0
var time_without_damage: float = 0.0
var time_at_low_hp: float = 0.0
var is_ego_active: bool = false
var appearance_before_ego: String = "mimicry"
var vertical_cooldown_timer: float = 0.0
var horizontal_cooldown_timer: float = 0.0

# Counts of things Gebura has done (the tutorial prompts read these to know when you got it)
var action_counters: Dictionary = {}

# Clash state
var is_clashing: bool = false
var clash_enemy: Node2D = null
var clash_my_page: String = ""
var clash_damage_type: String = "slash"   # damage type of Gebura's page in the current clash
var clash_ui: CanvasLayer = null
var clash_from_focus: bool = false

# Drop-through state
var drop_through_timer: float = 0.0
var is_climbing: bool = false
var climb_ladder: Node2D = null
var climb_distance: float = 0.0
var ladder_sound_player: AudioStreamPlayer
var noise_step_timer: float = 0.0
var noise_was_on_floor: bool = true
var noise_fall_speed: float = 0.0
var is_hidden: bool = false          # crouched behind a crate: enemies that aren't right on top of her lose her
var hide_spot: Node2D = null
var hide_return_x: float = 0.0

# Fixer animations
var fixer_anim: String = ""
var fixer_anim_time: float = 0.0
var is_dying: bool = false
var fixer_state: String = ""          # what Kali is doing, to know when it changed
var fixer_state_time: float = 0.0     # how long she has been doing it
var fixer_was_on_floor: bool = true
var fixer_landing_timer: float = 0.0  # short landing pose after touching the ground
var fixer_after_timer: float = 0.0    # short "after" poses: lowering the guard, parry recovery, dash brake
var fixer_after_kind: String = ""
var fixer_block_hit_timer: float = 0.0


func _ready() -> void:
	GameSettings.ensure_loaded(get_tree())   # options and key bindings, also when starting a level with F6
	add_to_group("player")
	# Every level gets the pause menu (with the map) through Gebura
	var pause_menu = preload("res://ui/pause_menu.gd").new()
	pause_menu.player = self
	get_parent().add_child.call_deferred(pause_menu)
	hp = max_hp
	stagger = starting_stagger
	# Dark outline so she always reads against the background
	var outline_material = ShaderMaterial.new()
	outline_material.shader = preload("res://player/outline.gdshader")
	sprite.material = outline_material
	setup_focus_effects()
	setup_onrush_effects()
	spear_charges = spear_max_charges
	set_pose("idle")
	hitbox_debug.visible = false


func _physics_process(delta: float) -> void:
	# Everything stops while a clash sequence plays (it drives the poses itself)
	if is_clashing:
		velocity = Vector2.ZERO
		visual.scale.x = -facing_direction
		return

	update_timers(delta)
	update_defense(delta)

	if is_staggered and has_dash and has_stagger_escape and action_just_pressed("dash"):
		try_stagger_escape()

	if is_staggered or is_hurt or is_dying:
		# No control while stunned (or falling dead): just fall and slide to a stop
		if is_climbing:
			stop_climb()          # a hit knocks her off the ladder
		if is_hidden:
			stop_hide()
		apply_gravity(delta)
		velocity.x = move_toward(velocity.x, 0, friction * 0.5 * delta)
	elif is_hidden:
		update_hidden()
	elif try_start_hide():
		pass
	elif is_climbing or try_start_climb():
		update_climb(delta)
	else:
		handle_dash_input()
		if is_dashing:
			update_dash(delta)
		elif is_onrushing:
			update_onrush(delta)
		else:
			apply_gravity(delta)
			handle_ego_input()
			handle_block_input()
			handle_focus_input()
			handle_onrush_input()
			if not is_blocking:
				handle_attack_input()
			if is_attacking:
				update_attack(delta)
			handle_horizontal_movement(delta)
			handle_jump(delta)

	move_and_slide()
	update_noise(delta)

	if is_on_floor():
		air_attack_used = false
		air_dash_used = false
		air_slash_count = 0

	update_visuals()


func apply_gravity(delta: float) -> void:
	# Spear floats in place, like the dash, until the jabs are over
	if is_spear_floating():
		velocity.y = 0
		return

	# The plunge flies in a straight diagonal line (a brief hang during its windup)
	if is_attacking and current_attack.get("is_dive", false):
		if attack_timer < current_attack["active_start"]:
			velocity.y = 0
		else:
			velocity.y = sin(deg_to_rad(dive_angle_degrees)) * dive_speed
		return

	if is_on_floor():
		return

	var current_gravity = gravity
	# Stronger gravity while falling
	if velocity.y > 0:
		current_gravity *= fall_gravity_multiplier
	# Upstanding Slash floats Gebura while it swings
	if is_attacking and is_hovering:
		current_gravity *= upstanding_hover_gravity

	velocity.y = min(velocity.y + current_gravity * delta, max_fall_speed)


func handle_horizontal_movement(delta: float) -> void:
	# Standing still while focusing
	if is_focusing:
		velocity.x = move_toward(velocity.x, 0, friction * delta)
		return

	# Blocking plants Gebura in place
	if is_blocking:
		velocity.x = move_toward(velocity.x, 0, friction * delta)
		return

	# Plunge: forward part of the diagonal
	if is_attacking and current_attack.get("is_dive", false):
		if attack_timer < current_attack["active_start"]:
			velocity.x = 0
		else:
			velocity.x = facing_direction * cos(deg_to_rad(dive_angle_degrees)) * dive_speed
		return

	# Spear: brief stop for the startup, full speed during the rush, then it slows down for the jabs
	if is_attacking and current_attack.get("is_spear", false):
		if attack_timer < current_attack["rush_start"]:
			velocity.x = 0
		elif is_spear_active():
			velocity.x = facing_direction * spear_speed
		else:
			velocity.x = move_toward(velocity.x, 0, attack_friction * 2.0 * delta)
		return

	# During a ground attack the lunge just slows down, no steering
	if is_attacking and is_on_floor():
		velocity.x = move_toward(velocity.x, 0, attack_friction * delta)
		return

	var input_direction = Input.get_axis("move_left", "move_right")
	if frozen:
		input_direction = 0.0          # stiff with fear: no moving, no turning

	if input_direction != 0:
		velocity.x = move_toward(velocity.x, input_direction * move_speed, acceleration * delta)
		# Facing is locked while attacking
		if not is_attacking:
			facing_direction = sign(input_direction)
	else:
		velocity.x = move_toward(velocity.x, 0, friction * delta)


func handle_jump(delta: float) -> void:
	# Coyote time: refresh while grounded, count down in the air
	if is_on_floor():
		coyote_timer = coyote_time
	else:
		coyote_timer -= delta

	# Jump buffer: remember a jump press for a short moment
	if action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	else:
		jump_buffer_timer -= delta

	# Can't jump in the middle of a ground attack, while blocking or focusing (the buffer keeps the press)
	if (is_attacking or is_blocking or is_focusing) and is_on_floor():
		return

	# Pressing down while standing on a one-way platform drops through it
	if action_just_pressed("move_down") and is_on_one_way_platform():
		drop_through_platform()
		coyote_timer = 0
		return

	# Jump if a press is buffered and we are (or just were) on the ground
	if has_jump and jump_buffer_timer > 0 and coyote_timer > 0:
		velocity.y = jump_velocity
		jump_buffer_timer = 0
		coyote_timer = 0
		play_jump_sound()

	# Variable jump height: cut the jump when the button is released early
	if Input.is_action_just_released("jump") and velocity.y < 0:
		velocity.y *= jump_cut_multiplier


# Jump sound: a random whoosh each time, with a slightly different pitch so it never sounds repeated.
# Sounds: "swipes and whooshes tshirt fast and short swings" - Soundholder (freesound.org, CC BY 3.0)
const JUMP_SOUNDS = [
	preload("res://assets/audio/sfx/jump_whoosh_1.ogg"),
	preload("res://assets/audio/sfx/jump_whoosh_2.ogg"),
	preload("res://assets/audio/sfx/jump_whoosh_3.ogg"),
	preload("res://assets/audio/sfx/jump_whoosh_4.ogg"),
	preload("res://assets/audio/sfx/jump_whoosh_5.ogg"),
]
@export var jump_sound_volume_db: float = -6.0
var jump_sound_player: AudioStreamPlayer
var last_jump_sound: int = -1


func play_jump_sound() -> void:
	if jump_sound_player == null:
		jump_sound_player = AudioStreamPlayer.new()
		jump_sound_player.bus = "SFX"
		add_child(jump_sound_player)
	# Never the same one twice in a row
	var index = randi() % JUMP_SOUNDS.size()
	if index == last_jump_sound:
		index = (index + 1) % JUMP_SOUNDS.size()
	last_jump_sound = index
	jump_sound_player.stream = JUMP_SOUNDS[index]
	jump_sound_player.pitch_scale = randf_range(0.92, 1.08)
	jump_sound_player.volume_db = jump_sound_volume_db
	jump_sound_player.play()


# Hit sounds, by damage type (used when Gebura hits AND when she gets hit):
#   slash:  "Bloody Blade 2" - Kreastricon62 (freesound.org, CC0)
#   pierce: "knife sharpen 03" - Anthousai (freesound.org, CC0)
#   blunt:  "Custom_yasmoasa_koyama_heaven_feel_heavy_sword_hit" - Artninja (freesound.org, CC BY 4.0), a random one
const HIT_SOUND = preload("res://assets/audio/sfx/attack_hit_blade.ogg")
const PIERCE_HIT_SOUND = preload("res://assets/audio/sfx/hit_pierce_knife.ogg")
const BLUNT_HIT_SOUNDS = [
	preload("res://assets/audio/sfx/hit_blunt_1.ogg"),
	preload("res://assets/audio/sfx/hit_blunt_2.ogg"),
	preload("res://assets/audio/sfx/hit_blunt_3.ogg"),
	preload("res://assets/audio/sfx/hit_blunt_4.ogg"),
	preload("res://assets/audio/sfx/hit_blunt_5.ogg"),
	preload("res://assets/audio/sfx/hit_blunt_6.ogg"),
	preload("res://assets/audio/sfx/hit_blunt_7.ogg"),
	preload("res://assets/audio/sfx/hit_blunt_8.ogg"),
]
@export var hit_sound_volume_db: float = -4.0
var hit_sound_players: Array = []


func play_hit_sound(base_pitch: float = 1.0, damage_type: String = "slash") -> void:
	# A few players so fast hits (Spear's jabs, combos, several enemies) don't cut each other off
	var player: AudioStreamPlayer = null
	for candidate in hit_sound_players:
		if not candidate.playing:
			player = candidate
			break
	if player == null:
		if hit_sound_players.size() >= 4:
			player = hit_sound_players[0]
		else:
			player = AudioStreamPlayer.new()
			player.bus = "SFX"
			add_child(player)
			hit_sound_players.append(player)
	match damage_type:
		"pierce":
			player.stream = PIERCE_HIT_SOUND
		"blunt":
			player.stream = BLUNT_HIT_SOUNDS[randi() % BLUNT_HIT_SOUNDS.size()]
		_:
			player.stream = HIT_SOUND
	player.pitch_scale = base_pitch * randf_range(0.9, 1.1)
	player.volume_db = hit_sound_volume_db
	player.play()


# Miss sound: a slash that hits nothing cuts the air.
# Sound: "whip" - morgantj (freesound.org, CC BY 4.0), 4 cracks cut from it
const MISS_SOUNDS = [
	preload("res://assets/audio/sfx/slash_miss_1.ogg"),
	preload("res://assets/audio/sfx/slash_miss_2.ogg"),
	preload("res://assets/audio/sfx/slash_miss_3.ogg"),
	preload("res://assets/audio/sfx/slash_miss_4.ogg"),
]
@export var miss_sound_volume_db: float = -10.0
var miss_sound_player: AudioStreamPlayer
var attack_connected: bool = false   # this attack hit something
var miss_checked: bool = false


func play_miss_sound() -> void:
	if miss_sound_player == null:
		miss_sound_player = AudioStreamPlayer.new()
		miss_sound_player.bus = "SFX"
		add_child(miss_sound_player)
	miss_sound_player.stream = MISS_SOUNDS[randi() % MISS_SOUNDS.size()]
	miss_sound_player.pitch_scale = randf_range(0.95, 1.1)
	miss_sound_player.volume_db = miss_sound_volume_db
	miss_sound_player.play()


# Dodge sound: an attack goes through Gebura while she dashes.
# Sound: "WhipStick 21" - Department64 (freesound.org, CC BY 4.0)
const DODGE_SOUND = preload("res://assets/audio/sfx/dodge_whipstick.ogg")
@export var dodge_sound_volume_db: float = -6.0
var dodge_sound_player: AudioStreamPlayer


func play_dodge_sound() -> void:
	if dodge_sound_player == null:
		dodge_sound_player = AudioStreamPlayer.new()
		dodge_sound_player.bus = "SFX"
		dodge_sound_player.stream = DODGE_SOUND
		add_child(dodge_sound_player)
	dodge_sound_player.pitch_scale = randf_range(0.95, 1.08)
	dodge_sound_player.volume_db = dodge_sound_volume_db
	dodge_sound_player.play()


# Ricochet: a hit that does nothing (Gebura mid-charge, an immune or resistant enemy, 0 damage).
# Not used for parries, they have their own sound.
# Sounds: "Metal Bullet Ricochets" - mikiko850 (freesound.org, CC BY 4.0), 4 cut from it
const RICOCHET_SOUNDS = [
	preload("res://assets/audio/sfx/ricochet_1.ogg"),
	preload("res://assets/audio/sfx/ricochet_2.ogg"),
	preload("res://assets/audio/sfx/ricochet_3.ogg"),
	preload("res://assets/audio/sfx/ricochet_4.ogg"),
]


static func play_ricochet_sound(owner_node: Node, volume_db: float = -8.0) -> void:
	var player = AudioStreamPlayer.new()
	player.bus = "SFX"
	player.stream = RICOCHET_SOUNDS[randi() % RICOCHET_SOUNDS.size()]
	player.pitch_scale = randf_range(0.95, 1.1)
	player.volume_db = volume_db
	owner_node.add_child(player)
	player.play()
	player.finished.connect(player.queue_free)


# Normal hit sound, unless the target shrugs off this damage type (then the target plays the ricochet)
func play_hit_or_ricochet(target: Node, damage_type: String) -> void:
	if target.has_method("resists") and target.resists(damage_type):
		return
	play_hit_sound(1.0, damage_type)


# Block sound: steel against steel when an attack is blocked.
# Sound: "Swords Clash - High Quality #3" - Christopherderp (freesound.org, CC0)
const BLOCK_SOUND = preload("res://assets/audio/sfx/block_swords_clash.ogg")
@export var block_sound_volume_db: float = -5.0
var block_sound_player: AudioStreamPlayer


func play_block_sound(base_pitch: float = 1.0) -> void:
	if block_sound_player == null:
		block_sound_player = AudioStreamPlayer.new()
		block_sound_player.bus = "SFX"
		block_sound_player.stream = BLOCK_SOUND
		add_child(block_sound_player)
	block_sound_player.pitch_scale = base_pitch * randf_range(0.94, 1.06)
	block_sound_player.volume_db = block_sound_volume_db
	block_sound_player.play()


# Parry sound: a bright metal hit with a long ring, a different one each time.
# Sounds: "tanjiro or hf inspired silverware sword hits and ringouts" - Artninja (freesound.org)
const PARRY_SOUNDS = [
	preload("res://assets/audio/sfx/parry_ring_1.ogg"),
	preload("res://assets/audio/sfx/parry_ring_2.ogg"),
	preload("res://assets/audio/sfx/parry_ring_3.ogg"),
	preload("res://assets/audio/sfx/parry_ring_4.ogg"),
	preload("res://assets/audio/sfx/parry_ring_5.ogg"),
	preload("res://assets/audio/sfx/parry_ring_6.ogg"),
	preload("res://assets/audio/sfx/parry_ring_7.ogg"),
	preload("res://assets/audio/sfx/parry_ring_8.ogg"),
	preload("res://assets/audio/sfx/parry_ring_9.ogg"),
	preload("res://assets/audio/sfx/parry_ring_10.ogg"),
	preload("res://assets/audio/sfx/parry_ring_11.ogg"),
	preload("res://assets/audio/sfx/parry_ring_12.ogg"),
]
@export var parry_sound_volume_db: float = -5.0
var parry_sound_player: AudioStreamPlayer
var last_parry_sound: int = -1


func play_parry_sound(is_perfect: bool = false) -> void:
	if parry_sound_player == null:
		parry_sound_player = AudioStreamPlayer.new()
		parry_sound_player.bus = "SFX"
		add_child(parry_sound_player)
	var index = randi() % PARRY_SOUNDS.size()
	if index == last_parry_sound:
		index = (index + 1) % PARRY_SOUNDS.size()
	last_parry_sound = index
	parry_sound_player.stream = PARRY_SOUNDS[index]
	# Parrying an unblockable attack rings a little higher and louder
	parry_sound_player.pitch_scale = randf_range(1.12, 1.18) if is_perfect else randf_range(0.96, 1.04)
	parry_sound_player.volume_db = parry_sound_volume_db + (2.0 if is_perfect else 0.0)
	parry_sound_player.play()


# Clash sounds: a die rolling for each pair of dice, then the blades meeting.
# Sounds: "Dice Roll Single Die" - miaopolus (freesound.org, CC BY-NC 4.0)
#         "SwordClash" - amaiguri (freesound.org)
const CLASH_DICE_SOUND = preload("res://assets/audio/sfx/clash_dice_roll.ogg")
const CLASH_SWORDS_SOUND = preload("res://assets/audio/sfx/clash_swords.ogg")
@export var clash_dice_volume_db: float = -4.0
@export var clash_swords_volume_db: float = -6.0
var clash_sound_players: Array = []


func play_clash_sound(stream: AudioStream, volume_db: float) -> void:
	# Each sound gets a free player, so the dice and the blades can overlap
	var player: AudioStreamPlayer = null
	for candidate in clash_sound_players:
		if not candidate.playing:
			player = candidate
			break
	if player == null:
		player = AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		clash_sound_players.append(player)
	player.stream = stream
	player.pitch_scale = randf_range(0.94, 1.06)
	player.volume_db = volume_db
	player.play()


# Stagger sound (Gebura and enemies use the same one).
# Sound: "Staggered" - Limbus Company SFX, Project Moon
const STAGGER_SOUND = preload("res://assets/audio/sfx/staggered_limbus.ogg")


static func play_stagger_sound(owner_node: Node, volume_db: float = -3.0) -> void:
	var player = AudioStreamPlayer.new()
	player.bus = "SFX"
	player.stream = STAGGER_SOUND
	player.volume_db = volume_db
	owner_node.add_child(player)
	player.play()
	player.finished.connect(player.queue_free)


# Dash sound (also plays on the stagger escape, which is a dash too).
# Sound: "Whoosh Short 5" - Mellau (freesound.org, CC BY-NC 4.0)
const DASH_SOUND = preload("res://assets/audio/sfx/dash_whoosh.ogg")
@export var dash_sound_volume_db: float = -6.0
var dash_sound_player: AudioStreamPlayer


func play_dash_sound() -> void:
	if dash_sound_player == null:
		dash_sound_player = AudioStreamPlayer.new()
		dash_sound_player.bus = "SFX"
		dash_sound_player.stream = DASH_SOUND
		add_child(dash_sound_player)
	dash_sound_player.pitch_scale = randf_range(0.95, 1.08)
	dash_sound_player.volume_db = dash_sound_volume_db
	dash_sound_player.play()


# ---------- Level Slash ----------

func _unhandled_input(event: InputEvent) -> void:
	# Testing keys (raw keys, so they don't need actions in the Input Map)
	if not debug_ego_controls:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.physical_keycode == KEY_F1 and not is_ego_active:
		# Cycle fixer -> mimicry -> ego
		var order = ["fixer", "mimicry", "ego"]
		appearance = order[(order.find(appearance) + 1) % order.size()]
		current_pose = ""   # force the sprite to refresh with the new set
	elif event.physical_keycode == KEY_F2:
		emotion = max_emotion


func handle_ego_input() -> void:
	if action_just_pressed("manifest_ego"):
		try_manifest_ego()

	# Greater Split only exists while the E.G.O. is manifested
	if not is_ego_active or is_attacking or not is_on_floor():
		return
	if action_just_pressed("ego_vertical") and vertical_cooldown_timer <= 0 and has_frames("vertical"):
		vertical_cooldown_timer = greater_split_cooldown
		combo_step = 0
		start_attack(GREATER_SPLIT_VERTICAL)
		velocity.x = facing_direction * GREATER_SPLIT_VERTICAL["lunge"]
	elif action_just_pressed("ego_horizontal") and horizontal_cooldown_timer <= 0 and has_frames("horizontal"):
		horizontal_cooldown_timer = greater_split_cooldown
		combo_step = 0
		start_attack(GREATER_SPLIT_HORIZONTAL)
		spawn_blade_glint()
		velocity.x = facing_direction * GREATER_SPLIT_HORIZONTAL["lunge"]


func handle_attack_input() -> void:
	if not has_attack or is_focusing or not action_just_pressed("attack"):
		return

	if is_attacking:
		# Pressing again during a ground hit queues the next hit of the combo
		if has_ground_combo and combo_step > 0 and combo_step < GROUND_COMBO.size():
			attack_queued = true
		# Air slashes can also be chained
		elif current_attack.get("is_upstanding", false):
			attack_queued = true
		return

	var holding_up = action_held("move_up")
	var holding_down = action_held("move_down")

	# Down + attack in the air: diagonal plunge (always available, it's how you pogo)
	if not is_on_floor() and holding_down and has_dive:
		combo_step = 0
		start_attack(DIVE_ATTACK)
		return

	if is_on_floor():
		if holding_up and has_up_attack:
			combo_step = 0
			start_attack(UP_ATTACK)
		else:
			start_ground_step(1)
	elif holding_up and has_up_attack:
		air_attack_used = true
		combo_step = 0
		start_attack(UP_ATTACK)
	elif has_upstanding_slash:
		start_upstanding_slash()
	else:
		air_attack_used = true
		combo_step = 0
		start_attack(AIR_ATTACK)


func start_upstanding_slash() -> void:
	combo_step = 0
	# Alternate poses so consecutive air slashes look different
	var attack_data = UPSTANDING_SLASH.duplicate()
	attack_data["pose"] = "slash" if air_slash_count % 2 == 0 else "pierce"
	start_attack(attack_data)

	# Only the first few slashes of a jump keep Gebura in the air
	air_slash_count += 1
	is_hovering = air_slash_count <= upstanding_hover_hits
	if is_hovering:
		velocity.y = min(velocity.y, upstanding_lift)


func start_ground_step(step: int) -> void:
	combo_step = step
	start_attack(GROUND_COMBO[step - 1])
	# Small forward slide, like the lunges in Library of Ruina
	velocity.x = facing_direction * current_attack["lunge"]


func start_attack(attack_data: Dictionary) -> void:
	is_attacking = true
	current_attack = attack_data
	is_hovering = false
	attack_timer = 0.0
	attack_queued = false
	attack_effect_spawned = false
	spear_jab_index = -1
	hit_targets.clear()
	attack_connected = false
	miss_checked = false

	# Place and size the hitbox in front of Gebura
	var hitbox_size: Vector2 = attack_data["hitbox_size"]
	var hitbox_offset: Vector2 = attack_data["hitbox_offset"]
	hitbox_shape.shape.size = hitbox_size
	attack_hitbox.position = Vector2(hitbox_offset.x * facing_direction, hitbox_offset.y)
	hitbox_debug.size = hitbox_size
	hitbox_debug.position = -hitbox_size / 2

	# An attack started right as an enemy is swinging: clash!
	if attack_data.has("dice") and not is_clashing:
		try_start_clash_on_attack()


func update_attack(delta: float) -> void:
	attack_timer += delta

	# The plunge ends when it reaches the ground
	if current_attack.get("is_dive", false) and attack_timer >= current_attack["active_start"] and is_on_floor():
		land_dive()
		return

	# Red trail while plunging
	if current_attack.get("is_dive", false) and attack_timer >= current_attack["active_start"]:
		dash_ghost_timer -= delta
		if dash_ghost_timer <= 0:
			spawn_dash_ghost()
			dash_ghost_timer = dash_ghost_interval

	# Keep looking for a clash during the windup / rush (Spear closes the distance while rushing)
	if is_clash_ready():
		try_start_clash_on_attack()
		if is_clashing:
			return

	# Dark afterimages during the Vertical's windup and flurry
	if current_attack.has("afterimage_color") and attack_timer <= current_attack["afterimage_until"]:
		dash_ghost_timer -= delta
		if dash_ghost_timer <= 0:
			spawn_dash_ghost(current_attack["afterimage_color"])
			dash_ghost_timer = 0.06

	# Leave afterimages while the Spear is flying
	if is_spear_active():
		dash_ghost_timer -= delta
		if dash_ghost_timer <= 0:
			spawn_dash_ghost()
			dash_ghost_timer = dash_ghost_interval

	# A slash that's over without touching anything: whip swish
	if not miss_checked and attack_timer > current_attack["active_end"]:
		miss_checked = true
		if not attack_connected and current_attack.get("damage_type", "slash") == "slash":
			play_miss_sound()

	var is_active = attack_timer >= current_attack["active_start"] and attack_timer <= current_attack["active_end"]
	if current_attack.has("jab_times"):
		is_active = update_spear_jabs()

	# Show the swing effect the moment the hit comes out
	# (Kali's Fixer sheets already draw their own red slash, so the code one is skipped)
	if appearance == "fixer" and current_attack.get("frame_prefix", "") == "":
		attack_effect_spawned = true
	if not attack_effect_spawned and attack_timer >= current_attack["active_start"]:
		if combo_step > 0:
			attack_effect_spawned = true
			spawn_level_slash_effect(combo_step)
		elif current_attack.get("is_upstanding", false):
			attack_effect_spawned = true
			spawn_upstanding_effect(air_slash_count)
		elif current_attack.get("is_up_attack", false):
			attack_effect_spawned = true
			spawn_up_attack_effect()
		elif current_attack.get("frame_prefix", "") == "horizontal":
			attack_effect_spawned = true
			spawn_horizontal_effects()
	hitbox_debug.visible = is_active and show_attack_debug
	if is_active:
		check_hits()

	if attack_timer >= current_attack["duration"]:
		var can_chain = has_ground_combo and attack_queued and combo_step > 0 and combo_step < GROUND_COMBO.size() and is_on_floor()
		var can_chain_air = attack_queued and current_attack.get("is_upstanding", false) and not is_on_floor()
		if can_chain:
			start_ground_step(combo_step + 1)
		elif can_chain_air:
			start_upstanding_slash()
		else:
			end_attack()


func end_attack() -> void:
	is_attacking = false
	is_hovering = false
	combo_step = 0
	attack_queued = false
	hitbox_debug.visible = false


func check_hits() -> void:
	for area in attack_hitbox.get_overlapping_areas():
		if area in hit_targets:
			continue
		hit_targets.append(area)

		# Hurtboxes are direct children of whatever can be hit
		var target = area.get_parent()
		if target.has_method("take_hit"):
			var base_damage = current_attack["damage"]
			if current_attack.has("jab_times") and spear_jab_index >= 0:
				base_damage = current_attack["jab_damage"][spear_jab_index]
			var damage = int(round(base_damage * get_damage_multiplier()))
			target.take_hit(damage, facing_direction, current_attack.get("damage_type", "slash"))
			play_hit_or_ricochet(target, current_attack.get("damage_type", "slash"))
			attack_connected = true
			spawn_hit_impact(target.global_position + Vector2(0, -24))
			count_action("hit")
			if not is_on_floor():
				count_action("air_hit")
			if current_attack.get("is_up_attack", false):
				count_action("up_hit")
			if combo_step == GROUND_COMBO.size():
				count_action("combo_finisher")
			if current_attack.get("is_spear", false):
				count_action("spear_hit")
			if current_attack.get("is_dive", false):
				pogo_bounce()
				return
			mark_in_combat()
			var is_strong_hit = combo_step == GROUND_COMBO.size()
			add_emotion(emotion_gain_strong_hit if is_strong_hit else emotion_gain_hit)
			# The last hit of Level Slash sweeps the target off its feet
			if current_attack.get("knocks_up", false) and target.has_method("knock_up"):
				target.knock_up()
			if combo_step == GROUND_COMBO.size() and target.has_method("knock_up"):
				target.knock_up()
			# So does the last floating slash of Upstanding Slash
			if current_attack.get("is_upstanding", false) and air_slash_count == upstanding_hover_hits and target.has_method("knock_up"):
				target.knock_up()
			apply_hitstop()


func pogo_bounce() -> void:
	# Bounce up and a little back, and get the air tools back (like a Hollow Knight pogo)
	count_action("pogo")
	end_attack()
	velocity = Vector2(-facing_direction * pogo_push_back, -pogo_bounce_speed)
	air_dash_used = false
	air_attack_used = false
	air_slash_count = 0
	spawn_shock_ring(global_position + Vector2(facing_direction * 14, 20))
	apply_hitstop()


func land_dive() -> void:
	# Thrust into the ground: stop, puff of dust
	end_attack()
	velocity.x = 0
	var dust = Sprite2D.new()
	dust.texture = make_soft_circle_texture(32, Color(0.7, 0.6, 0.6, 0.6), Color(0.5, 0.4, 0.4, 0.0))
	dust.position = global_position + Vector2(facing_direction * 10, 22)
	dust.scale = Vector2(0.6, 0.25)
	get_parent().add_child(dust)
	fade_and_free(dust, 0.3, 2.0)


func apply_hitstop() -> void:
	# Slow time almost to a stop for a moment so the hit feels heavy
	Engine.time_scale = 0.05
	await get_tree().create_timer(hitstop_duration, true, false, true).timeout
	Engine.time_scale = 1.0


# ---------- Dash ----------

func update_timers(delta: float) -> void:
	if dash_cooldown_timer > 0:
		dash_cooldown_timer -= delta

	update_focus(delta)
	update_emotion(delta)
	if onrush_cooldown_timer > 0:
		onrush_cooldown_timer -= delta

	# Spear charges only come back after all of them are spent, and then all at once
	if spear_charges <= 0:
		spear_recharge_timer -= delta
		if spear_recharge_timer <= 0:
			spear_charges = spear_max_charges

	# Turn one-way platform collisions back on after dropping through
	if drop_through_timer > 0:
		drop_through_timer -= delta
		if drop_through_timer <= 0:
			set_collision_mask_value(2, true)


func handle_dash_input() -> void:
	if not has_dash or not action_just_pressed("dash"):
		return
	# No dash while attacking or focusing, during another dash, on cooldown, or twice in the air
	if is_dashing or is_attacking or is_focusing or is_onrushing or dash_cooldown_timer > 0:
		return
	if not is_on_floor() and air_dash_used:
		return

	start_dash()


func start_dash() -> void:
	play_dash_sound()
	make_noise(150.0)
	is_blocking = false
	is_dashing = true
	dash_timer = dash_duration
	dash_ghost_timer = 0.0
	if not is_on_floor():
		air_dash_used = true

	# Dash where the player is pushing, or where Gebura is facing
	var input_direction = Input.get_axis("move_left", "move_right")
	if input_direction != 0:
		facing_direction = sign(input_direction)
	dash_direction = facing_direction


func update_dash(delta: float) -> void:
	# Attack during the dash turns it into a Spear (if there are charges left)
	if has_spear and action_just_pressed("attack") and spear_charges > 0:
		start_spear()
		return

	# Straight horizontal burst, gravity ignored
	velocity = Vector2(dash_direction * dash_speed, 0)

	dash_ghost_timer -= delta
	if dash_ghost_timer <= 0:
		spawn_dash_ghost()
		dash_ghost_timer = dash_ghost_interval

	dash_timer -= delta
	if dash_timer <= 0:
		end_dash()


func end_dash() -> void:
	is_dashing = false
	dash_cooldown_timer = dash_cooldown
	# Keep normal running speed so the dash flows into movement
	velocity.x = dash_direction * move_speed


func start_spear() -> void:
	# The dash ends and flows straight into the thrust
	is_dashing = false
	dash_cooldown_timer = dash_cooldown
	spear_charges -= 1
	if spear_charges <= 0:
		spear_recharge_timer = spear_recharge_time
	combo_step = 0
	facing_direction = dash_direction
	start_attack(SPEAR_ATTACK if has_full_spear else BASIC_DASH_ATTACK)
	count_action("spear")
	spear_jab_index = -1
	spawn_spear_circle()


# True during the rush (full speed forward)
func is_spear_active() -> bool:
	if not is_attacking or not current_attack.get("is_spear", false):
		return false
	return attack_timer >= current_attack["rush_start"] and attack_timer <= current_attack["rush_end"]


# True until the last jab is done (no gravity)
func is_spear_floating() -> bool:
	return is_attacking and current_attack.get("is_spear", false) and attack_timer <= current_attack["active_end"]


# Starts each jab on time and tells whether a jab's hitbox is out right now
func update_spear_jabs() -> bool:
	var jab_times: Array = current_attack["jab_times"]
	var next_index = spear_jab_index + 1
	if next_index < jab_times.size() and attack_timer >= jab_times[next_index]:
		spear_jab_index = next_index
		hit_targets.clear()                  # every jab can hit the same enemy again
		if current_attack.get("is_spear", false):
			if spear_jab_index > 0:
				velocity.x = facing_direction * 60.0   # small step into each follow-up jab
			spawn_spear_jab_effects()
		elif current_attack.get("frame_prefix", "") == "vertical":
			var is_last_hit = spear_jab_index == jab_times.size() - 1
			spawn_vertical_hit_effects(is_last_hit)

	if spear_jab_index < 0:
		return false
	return attack_timer <= jab_times[spear_jab_index] + current_attack["jab_active_time"]


# --- Level Slash visuals (based on Archived): a crescent swing, then a sweeping slash, then a big finisher ---

func make_crescent_polygon(radius: float, thickness: float, half_angle_degrees: float, color: Color) -> Polygon2D:
	# Crescent facing right: thick in the middle, thin at the tips, a bit squashed vertically
	var points = PackedVector2Array()
	var half_angle = deg_to_rad(half_angle_degrees)
	var steps = 16
	for i in steps + 1:
		var angle = lerp(-half_angle, half_angle, float(i) / steps)
		points.append(Vector2(cos(angle), sin(angle) * 0.7) * radius)
	for i in range(steps, -1, -1):
		var t = float(i) / steps
		var angle = lerp(-half_angle, half_angle, t)
		var inner_radius = radius - thickness * sin(t * PI)
		points.append(Vector2(cos(angle) * inner_radius - thickness * 0.4 * sin(t * PI), sin(angle) * 0.7 * inner_radius))
	var polygon = Polygon2D.new()
	polygon.polygon = points
	polygon.color = color
	return polygon


func spawn_crescent(radius: float, thickness: float, tilt_degrees: float, duration: float,
		half_angle: float = 75.0, offset: Vector2 = Vector2(6, -2)) -> void:
	# Dark layer under a bright red one, like the layered arcs in the GIF
	var slash = Node2D.new()
	slash.position = global_position + Vector2(facing_direction * offset.x, offset.y)
	slash.scale = Vector2(facing_direction * 0.8, 0.8)
	slash.rotation_degrees = tilt_degrees * facing_direction
	slash.add_child(make_crescent_polygon(radius + 3, thickness + 4, half_angle + 5, Color(0.12, 0.0, 0.02, 0.9)))
	slash.add_child(make_crescent_polygon(radius, thickness, half_angle, Color(1.0, 0.1, 0.08, 0.95)))
	get_parent().add_child(slash)

	var tween = slash.create_tween().set_parallel(true)
	tween.tween_property(slash, "scale", Vector2(facing_direction * 1.1, 1.1), duration).set_ease(Tween.EASE_OUT)
	tween.tween_property(slash, "modulate:a", 0.0, duration).set_delay(duration * 0.3)
	tween.chain().tween_callback(slash.queue_free)


func spawn_sweep_lines() -> void:
	# Long red lines that sweep forward along the ground
	for line_data in [{"y": -8.0, "width": 2.0}, {"y": -1.0, "width": 5.0}, {"y": 6.0, "width": 3.0}]:
		var line = Line2D.new()
		var start = global_position + Vector2(facing_direction * 8, line_data["y"])
		line.points = PackedVector2Array([start, start + Vector2(facing_direction * 90, randf_range(-3, 3))])
		line.width = line_data["width"]
		var taper = Curve.new()
		taper.add_point(Vector2(0, 0.3))
		taper.add_point(Vector2(0.4, 1))
		taper.add_point(Vector2(1, 0.05))
		line.width_curve = taper
		line.default_color = Color(1.0, 0.1, 0.08, 0.95)
		get_parent().add_child(line)
		var tween = line.create_tween().set_parallel(true)
		tween.tween_property(line, "position:x", facing_direction * 12.0, 0.2)
		tween.tween_property(line, "modulate:a", 0.0, 0.2)
		tween.chain().tween_callback(line.queue_free)


func spawn_white_swoosh(center: Vector2, radius: float) -> void:
	var swoosh = Line2D.new()
	var arc_points = PackedVector2Array()
	var arc_start = randf_range(0.0, TAU)
	for i in 10:
		var arc_angle = arc_start + i * 0.3
		arc_points.append(Vector2(cos(arc_angle), sin(arc_angle) * 0.5) * radius)
	swoosh.points = arc_points
	swoosh.position = center
	swoosh.width = 1.5
	swoosh.default_color = Color(1, 1, 1, 0.6)
	get_parent().add_child(swoosh)
	fade_and_free(swoosh, 0.3, 1.3)


func spawn_shock_ring(center: Vector2) -> void:
	var ring = Line2D.new()
	ring.points = make_circle_points(10.0, 32)
	ring.position = center
	ring.width = 1.5
	ring.default_color = Color(1.0, 0.8, 0.8, 0.8)
	get_parent().add_child(ring)
	fade_and_free(ring, 0.3, 3.5)


func spawn_level_slash_effect(step: int) -> void:
	var front = global_position + Vector2(facing_direction * 30, -2)
	match step:
		1:
			# Rapid strike: quick crescent
			spawn_crescent(30.0, 7.0, -10.0, 0.18)
			spawn_mimicry_eye(front + Vector2(randf_range(-6, 6), randf_range(-8, 8)))
		2:
			# Sweeping slash along the ground
			spawn_sweep_lines()
			spawn_white_swoosh(front, 24.0)
			for i in 2:
				spawn_mimicry_eye(global_position + Vector2(facing_direction * randf_range(20, 70), randf_range(-4, 8)))
		3:
			# Finisher: big crescent, shock ring and more eyes
			spawn_crescent(40.0, 11.0, 8.0, 0.25)
			spawn_shock_ring(front)
			spawn_white_swoosh(front, 30.0)
			for i in 3:
				spawn_mimicry_eye(front + Vector2(randf_range(-16, 16), randf_range(-14, 12)))


# --- Upstanding Slash visuals (based on Archived): a wide red whirl, then a huge vertical arc ---

func make_ellipse_ring(radius_x: float, radius_y: float, thickness: float, color: Color) -> Polygon2D:
	var points = PackedVector2Array()
	var steps = 40
	for i in steps + 1:
		var angle = TAU * i / steps
		points.append(Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	for i in range(steps, -1, -1):
		var angle = TAU * i / steps
		points.append(Vector2(cos(angle) * (radius_x - thickness), sin(angle) * max(radius_y - thickness * 0.4, 1.0)))
	var polygon = Polygon2D.new()
	polygon.polygon = points
	polygon.color = color
	return polygon


func spawn_red_whirl() -> void:
	# Wide flat ring of red around Gebura, like the spinning vortex in the GIF
	var whirl = Node2D.new()
	whirl.position = global_position + Vector2(0, 8)
	whirl.scale = Vector2(0.6, 0.6)
	whirl.add_child(make_ellipse_ring(46.0, 15.0, 12.0, Color(0.12, 0.0, 0.02, 0.85)))
	whirl.add_child(make_ellipse_ring(42.0, 13.0, 9.0, Color(1.0, 0.1, 0.08, 0.95)))
	get_parent().add_child(whirl)

	var tween = whirl.create_tween().set_parallel(true)
	tween.tween_property(whirl, "scale", Vector2(1.15, 1.15), 0.22).set_ease(Tween.EASE_OUT)
	tween.tween_property(whirl, "modulate:a", 0.0, 0.2).set_delay(0.1)
	tween.chain().tween_callback(whirl.queue_free)

	spawn_white_swoosh(global_position + Vector2(0, 8), 40.0)
	for i in 3:
		var angle = randf_range(0.0, TAU)
		spawn_mimicry_eye(global_position + Vector2(cos(angle) * 38.0, 8.0 + sin(angle) * 12.0))


func spawn_upstanding_effect(slash_number: int) -> void:
	var front = global_position + Vector2(facing_direction * 24, -4)
	if slash_number == upstanding_hover_hits:
		# Last floating slash: huge arc going up and over, with a shock ring
		spawn_crescent(44.0, 12.0, -80.0, 0.28)
		spawn_shock_ring(front)
		for i in 2:
			spawn_mimicry_eye(front + Vector2(randf_range(-12, 12), randf_range(-30, 0)))
	elif slash_number % 2 == 1:
		# Side strike: wide red whirl around her
		spawn_red_whirl()
	else:
		# Rising arc
		spawn_crescent(34.0, 8.0, -55.0, 0.2)
		spawn_mimicry_eye(front + Vector2(randf_range(-8, 8), randf_range(-20, 0)))


# --- Upward attack visuals: a narrow, quick crescent over her head and blood flying up ---

func spawn_up_attack_effect() -> void:
	# Narrower and faster than Upstanding Slash's big arc, so they don't look alike
	spawn_crescent(30.0, 5.0, -90.0, 0.14, 45.0, Vector2(2, -14))
	spawn_mimicry_eye(global_position + Vector2(facing_direction * randf_range(-6, 10), randf_range(-52, -40)))

	var blood = CPUParticles2D.new()
	blood.one_shot = true
	blood.explosiveness = 0.85
	blood.amount = 10
	blood.lifetime = 0.5
	blood.texture = make_soft_circle_texture(8, Color.WHITE, Color(1, 1, 1, 0))
	blood.direction = Vector2(0, -1)
	blood.spread = 25.0
	blood.gravity = Vector2(0, 320)
	blood.initial_velocity_min = 90.0
	blood.initial_velocity_max = 150.0
	blood.color = Color(0.85, 0.05, 0.05)
	get_parent().add_child(blood)
	blood.global_position = global_position + Vector2(0, -30)
	blood.emitting = true
	blood.finished.connect(blood.queue_free)


func spawn_hit_impact(world_position: Vector2) -> void:
	# Bright flash and blood where the blade connects
	var flash = Sprite2D.new()
	flash.texture = make_soft_circle_texture(32, Color(1.0, 0.95, 0.7, 1.0), Color(1.0, 0.5, 0.1, 0.0))
	flash.material = make_additive_material()
	flash.position = world_position
	flash.scale = Vector2(0.4, 0.4)
	get_parent().add_child(flash)
	fade_and_free(flash, 0.15, 2.5)
	spawn_sparks(Color(0.85, 0.05, 0.05), 8, world_position)


# --- Greater Split: Vertical visuals (based on Archived's "Goodbye") ---

func spawn_vertical_hit_effects(is_last_hit: bool) -> void:
	var front = global_position + Vector2(facing_direction * 40, -14)
	if not is_last_hit:
		# Flurry: quick purple-black cuts at random angles in front of her
		var cut = Line2D.new()
		var direction = Vector2.RIGHT.rotated(randf_range(-PI, PI))
		cut.points = PackedVector2Array([front - direction * 30.0, front + direction * 30.0])
		cut.width = 4.0
		var taper = Curve.new()
		taper.add_point(Vector2(0, 0.1))
		taper.add_point(Vector2(0.5, 1))
		taper.add_point(Vector2(1, 0.1))
		cut.width_curve = taper
		cut.default_color = Color(0.5, 0.15, 0.8, 0.95)
		get_parent().add_child(cut)
		fade_and_free(cut, 0.15)
		spawn_sparks(Color(0.6, 0.2, 0.9), 5, front)
		return

	# Finisher: the big split
	hitstop(0.18)
	shake_camera(6.0, 0.4)
	flash_screen(Color(1.0, 0.85, 0.85, 0.55), 0.25)

	# Huge diagonal beam across the screen: cyan glow with a white core
	var beam_direction = Vector2(facing_direction, 0.75).normalized()
	for layer in [{"width": 16.0, "color": Color(0.3, 0.85, 1.0, 0.8)}, {"width": 5.0, "color": Color(1, 1, 1, 1)}]:
		var beam = Line2D.new()
		beam.points = PackedVector2Array([front - beam_direction * 260.0, front + beam_direction * 260.0])
		beam.width = layer["width"]
		beam.default_color = layer["color"]
		beam.material = make_additive_material()
		get_parent().add_child(beam)
		var tween = beam.create_tween().set_parallel(true)
		tween.tween_property(beam, "width", 0.0, 0.35).set_ease(Tween.EASE_IN)
		tween.tween_property(beam, "modulate:a", 0.0, 0.35)
		tween.chain().tween_callback(beam.queue_free)

	# Giant red crescents and lots of Mimicry eyes
	spawn_crescent(70.0, 16.0, 35.0, 0.35, 80.0, Vector2(30, -14))
	spawn_crescent(55.0, 10.0, -20.0, 0.3, 70.0, Vector2(36, -10))
	for i in 6:
		spawn_mimicry_eye(front + Vector2(randf_range(-40, 40), randf_range(-30, 25)))

	# Blood explosion with cyan lightning
	spawn_sparks(Color(0.8, 0.02, 0.02), 30, front)
	for i in 7:
		spawn_lightning(front + Vector2(randf_range(-30, 30), randf_range(-25, 20)))

	# Dust and smoke left behind
	var smoke = Sprite2D.new()
	smoke.texture = make_soft_circle_texture(64, Color(0.6, 0.35, 0.35, 0.6), Color(0.4, 0.2, 0.2, 0.0))
	smoke.position = front
	smoke.scale = Vector2(0.8, 0.5)
	get_parent().add_child(smoke)
	var smoke_tween = smoke.create_tween().set_parallel(true)
	smoke_tween.tween_property(smoke, "scale", Vector2(2.6, 1.6), 0.8).set_ease(Tween.EASE_OUT)
	smoke_tween.tween_property(smoke, "modulate:a", 0.0, 0.8)
	smoke_tween.chain().tween_callback(smoke.queue_free)


# --- Greater Split: Horizontal visuals ---

func spawn_blade_glint() -> void:
	# Red star twinkle on the raised blade while she charges
	var glint = Node2D.new()
	glint.position = global_position + Vector2(-facing_direction * 10, -34)
	glint.scale = Vector2.ZERO
	for angle in [0.0, PI / 2.0]:
		var ray = Line2D.new()
		var direction = Vector2.RIGHT.rotated(angle)
		ray.points = PackedVector2Array([-direction * 10.0, direction * 10.0])
		ray.width = 2.0
		var taper = Curve.new()
		taper.add_point(Vector2(0, 0))
		taper.add_point(Vector2(0.5, 1))
		taper.add_point(Vector2(1, 0))
		ray.width_curve = taper
		ray.default_color = Color(1.0, 0.35, 0.3, 1.0)
		ray.material = make_additive_material()
		glint.add_child(ray)
	get_parent().add_child(glint)
	var tween = glint.create_tween()
	tween.tween_interval(0.2)
	tween.tween_property(glint, "scale", Vector2(1.4, 1.4), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(glint, "rotation", 0.6, 0.3)
	tween.tween_property(glint, "scale", Vector2.ZERO, 0.15)
	tween.tween_callback(glint.queue_free)


func spawn_horizontal_effects() -> void:
	var center = global_position + Vector2(0, 4)
	hitstop(0.15)
	shake_camera(8.0, 0.55)
	flash_screen(Color(0.6, 0.0, 0.0, 0.35), 0.3)

	# Enormous flat whirl around her: black outer layer, red inside, a second smaller ring
	var whirl = Node2D.new()
	whirl.position = center
	whirl.scale = Vector2(0.4, 0.4)
	whirl.add_child(make_ellipse_ring(380.0, 115.0, 60.0, Color(0.08, 0.0, 0.02, 0.9)))
	whirl.add_child(make_ellipse_ring(365.0, 108.0, 44.0, Color(1.0, 0.08, 0.06, 0.95)))
	whirl.add_child(make_ellipse_ring(250.0, 74.0, 22.0, Color(0.85, 0.05, 0.05, 0.85)))
	whirl.add_child(make_ellipse_ring(150.0, 44.0, 10.0, Color(0.1, 0.0, 0.02, 0.8)))
	get_parent().add_child(whirl)
	var tween = whirl.create_tween().set_parallel(true)
	tween.tween_property(whirl, "scale", Vector2(1.1, 1.1), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(whirl, "rotation", -0.12 * facing_direction, 0.5)
	tween.tween_property(whirl, "modulate:a", 0.0, 0.45).set_delay(0.25)
	tween.chain().tween_callback(whirl.queue_free)

	# White flash ring at her feet
	var ring = Line2D.new()
	ring.points = make_circle_points(22.0, 32)
	ring.position = center
	ring.width = 3.0
	ring.default_color = Color(1, 0.95, 0.9, 0.9)
	get_parent().add_child(ring)
	fade_and_free(ring, 0.35, 4.0)
	spawn_effect_circle(Color(1.0, 0.9, 0.7, 0.9), 0.4, 2.2, 0.25, false)

	# Eyes along the edge of the whirl
	for i in 16:
		var angle = TAU * i / 16.0 + randf_range(-0.15, 0.15)
		spawn_mimicry_eye(center + Vector2(cos(angle) * randf_range(230, 350), sin(angle) * randf_range(68, 104)))

	spawn_red_petals(center)


func spawn_red_petals(center: Vector2) -> void:
	# Red flakes and black specks that hang in the air and slowly fall afterwards
	for petal_data in [{"color": Color(0.95, 0.1, 0.1, 0.9), "amount": 70}, {"color": Color(0.05, 0.0, 0.0, 0.9), "amount": 35}]:
		var petals = CPUParticles2D.new()
		petals.one_shot = true
		petals.explosiveness = 0.95
		petals.amount = petal_data["amount"]
		petals.lifetime = 1.4
		petals.texture = make_soft_circle_texture(16, Color.WHITE, Color(1, 1, 1, 0.2))
		petals.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		petals.emission_rect_extents = Vector2(340, 90)
		petals.direction = Vector2(0, -1)
		petals.spread = 90.0
		petals.initial_velocity_min = 10.0
		petals.initial_velocity_max = 50.0
		petals.gravity = Vector2(0, 35)
		petals.scale_amount_min = 0.2
		petals.scale_amount_max = 0.45
		petals.angle_min = 0.0
		petals.angle_max = 360.0
		petals.color = petal_data["color"]
		var fade = Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 1))
		fade.set_color(1, Color(1, 1, 1, 0))
		petals.color_ramp = fade
		get_parent().add_child(petals)
		petals.global_position = center
		petals.emitting = true
		petals.finished.connect(petals.queue_free)


func spawn_lightning(center: Vector2) -> void:
	# Short jagged cyan bolt
	var bolt = Line2D.new()
	var points = PackedVector2Array()
	var direction = Vector2.RIGHT.rotated(randf_range(-PI, PI))
	var point = center
	for i in 5:
		points.append(point)
		point += direction * randf_range(5.0, 9.0) + Vector2(randf_range(-4, 4), randf_range(-4, 4))
	bolt.points = points
	bolt.width = 1.5
	bolt.default_color = Color(0.5, 0.95, 1.0, 1.0)
	bolt.material = make_additive_material()
	get_parent().add_child(bolt)
	fade_and_free(bolt, 0.25)


func shake_camera(strength: float, duration: float) -> void:
	# Options: shake strength (0 = off) and controller vibration along with it
	if GameSettings.vibration and Input.get_connected_joypads().size() > 0:
		var power = clamp(strength / 4.0, 0.1, 1.0)
		Input.start_joy_vibration(Input.get_connected_joypads()[0], power * 0.6, power, duration)
	strength *= GameSettings.screen_shake
	if strength <= 0.01:
		return
	var tween = create_tween()
	var steps = int(duration / 0.04)
	for i in steps:
		var falloff = 1.0 - float(i) / steps
		var shake_offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * falloff
		tween.tween_property(camera, "offset", shake_offset, 0.04)
	tween.tween_property(camera, "offset", Vector2.ZERO, 0.04)


func flash_screen(color: Color, duration: float) -> void:
	if not GameSettings.screen_flashes:
		return
	# Full screen color flash on its own layer, above everything
	var layer = CanvasLayer.new()
	layer.layer = 50
	var overlay = ColorRect.new()
	overlay.color = color
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(overlay)
	get_tree().current_scene.add_child(layer)
	var tween = overlay.create_tween()
	tween.tween_property(overlay, "color:a", 0.0, duration)
	tween.tween_callback(layer.queue_free)


# --- Spear visuals: magic circle on startup, then a red streak, a white swoosh, a Mimicry eye and blood per jab ---

func make_circle_points(radius: float, point_count: int) -> PackedVector2Array:
	var points = PackedVector2Array()
	for i in point_count + 1:
		var angle = TAU * i / point_count
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


func fade_and_free(node: CanvasItem, duration: float, end_scale: float = 1.0) -> void:
	var tween = node.create_tween().set_parallel(true)
	tween.tween_property(node, "modulate:a", 0.0, duration)
	if end_scale != 1.0:
		tween.tween_property(node, "scale", node.scale * end_scale, duration)
	tween.chain().tween_callback(node.queue_free)


func spawn_spear_circle() -> void:
	# Two pink-red rings that pop out and spin, left where Gebura started
	var circle = Node2D.new()
	circle.position = global_position + Vector2(0, 2)
	circle.scale = Vector2(0.5, 0.5)
	for ring in [{"radius": 24.0, "width": 1.5}, {"radius": 17.0, "width": 1.0}]:
		var line = Line2D.new()
		line.points = make_circle_points(ring["radius"], 32)
		line.width = ring["width"]
		line.default_color = Color(1.0, 0.3, 0.45, 0.9)
		circle.add_child(line)
	# Spokes between the rings, like a glyph
	for i in 6:
		var spoke = Line2D.new()
		var direction = Vector2.RIGHT.rotated(TAU * i / 6.0)
		spoke.points = PackedVector2Array([direction * 17.0, direction * 24.0])
		spoke.width = 1.0
		spoke.default_color = Color(1.0, 0.3, 0.45, 0.9)
		circle.add_child(spoke)
	get_parent().add_child(circle)

	var tween = circle.create_tween().set_parallel(true)
	tween.tween_property(circle, "scale", Vector2(1.2, 1.2), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(circle, "rotation", 0.8, 0.45)
	tween.tween_property(circle, "modulate:a", 0.0, 0.3).set_delay(0.15)
	tween.chain().tween_callback(circle.queue_free)


func spawn_spear_jab_effects() -> void:
	var tip = global_position + Vector2(facing_direction * 36, -2)

	# Red streak along the thrust, a bit tilted each time
	var streak = Line2D.new()
	var angle = deg_to_rad(randf_range(-10.0, 10.0))
	var direction = Vector2(facing_direction, 0).rotated(angle)
	var start = global_position + direction * 6.0
	streak.points = PackedVector2Array([start, start + direction * 70.0])
	streak.width = 6.0
	var taper = Curve.new()
	taper.add_point(Vector2(0, 1))
	taper.add_point(Vector2(1, 0.1))
	streak.width_curve = taper
	streak.default_color = Color(1.0, 0.12, 0.1, 0.95)
	get_parent().add_child(streak)
	fade_and_free(streak, 0.18)

	# White swoosh arc around the hit point
	var swoosh = Line2D.new()
	var arc_points = PackedVector2Array()
	var arc_start = randf_range(0.0, TAU)
	for i in 9:
		var arc_angle = arc_start + i * 0.28
		arc_points.append(Vector2(cos(arc_angle), sin(arc_angle)) * 20.0)
	swoosh.points = arc_points
	swoosh.position = tip
	swoosh.width = 1.5
	swoosh.default_color = Color(1, 1, 1, 0.7)
	get_parent().add_child(swoosh)
	fade_and_free(swoosh, 0.25, 1.4)

	spawn_mimicry_eye(tip + Vector2(randf_range(-14, 14), randf_range(-16, 12)))
	spawn_sparks(Color(0.85, 0.05, 0.05), 8)


func spawn_mimicry_eye(world_position: Vector2) -> void:
	# A little white eye with a blue iris that pops open and fades (Mimicry's eyes)
	var eye = Node2D.new()
	eye.position = world_position
	eye.scale = Vector2(0.2, 0.2)

	var white = Sprite2D.new()
	white.texture = make_soft_circle_texture(32, Color(1, 1, 1, 1), Color(1, 1, 1, 0))
	white.scale = Vector2(0.45, 0.22)
	white.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	eye.add_child(white)

	var iris = Sprite2D.new()
	iris.texture = make_soft_circle_texture(16, Color(0.15, 0.55, 0.85, 1), Color(0.1, 0.3, 0.6, 0))
	iris.scale = Vector2(0.35, 0.35)
	iris.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	eye.add_child(iris)

	get_parent().add_child(eye)
	var tween = eye.create_tween()
	tween.tween_property(eye, "scale", Vector2.ONE, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(eye, "modulate:a", 0.0, 0.3).set_delay(0.1)
	tween.tween_callback(eye.queue_free)


func spawn_dash_ghost(ghost_color: Color = Color(1.0, 0.25, 0.25, 0.5)) -> void:
	# Fading red copy of the current pose, left in the world behind Gebura
	var ghost = Sprite2D.new()
	ghost.texture = sprite.texture
	ghost.hframes = sprite.hframes
	ghost.frame = sprite.frame
	ghost.flip_h = sprite.flip_h
	ghost.offset = sprite.offset
	ghost.centered = false
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ghost.scale = Vector2(visual.scale.x * sprite.scale.x, sprite.scale.y)
	ghost.modulate = ghost_color
	get_parent().add_child(ghost)
	ghost.global_position = visual.global_position

	var tween = ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.2)
	tween.tween_callback(ghost.queue_free)


# ---------- Drop-through platforms ----------

func is_on_one_way_platform() -> bool:
	if not is_on_floor():
		return false
	# Test a tiny move down (without actually moving) to see what we are standing on.
	# Slide collisions are not reliable here: standing still on the floor may not register any.
	var collision = move_and_collide(Vector2(0, 2), true)
	if collision == null:
		return false
	var collider = collision.get_collider()
	return collider is CollisionObject2D and collider.get_collision_layer_value(2)


# ---------- Noise ----------
# Running, dashing and hard landings make noise: Sweepers that hear it come to check (sweeper.gd hear_noise).

func make_noise(radius: float) -> void:
	get_tree().call_group("noise_listeners", "hear_noise", global_position, radius)


func update_noise(delta: float) -> void:
	var on_floor = is_on_floor()
	if not on_floor:
		noise_fall_speed = max(noise_fall_speed, velocity.y)
	elif not noise_was_on_floor:
		if noise_fall_speed > 380.0:
			make_noise(170.0)        # landing after a long fall
		noise_fall_speed = 0.0
	noise_was_on_floor = on_floor
	# Footsteps while running on the ground
	if on_floor and abs(velocity.x) > 100.0 and not is_hidden and not is_climbing:
		noise_step_timer -= delta
		if noise_step_timer <= 0.0:
			noise_step_timer = 0.35
			make_noise(95.0)
	else:
		noise_step_timer = 0.1


# Her position is the middle of her body; ladders, crates and exits are measured at her feet
func get_feet_y() -> float:
	var body_shape = $CollisionShape2D
	return global_position.y + body_shape.position.y + body_shape.shape.size.y / 2.0


func set_feet_y(y: float) -> void:
	global_position.y += y - get_feet_y()


# ---------- Hiding behind crates ----------
# Crates are in the "hide_spots" group (props/breakable_crate.gd). Down next to one, standing still
# on the ground, crouches behind it. Moving, jumping, attacking or up gets her out.

func find_hide_spot() -> Node2D:
	for spot in get_tree().get_nodes_in_group("hide_spots"):
		if abs(spot.global_position.y - get_feet_y()) > 6.0:
			continue
		if abs(spot.global_position.x - global_position.x) <= spot.size.x / 2.0 + 16.0:
			return spot
	return null


func try_start_hide() -> bool:
	if not action_just_pressed("move_down") or not is_on_floor():
		return false
	if is_attacking or is_dashing or is_onrushing or is_blocking or is_focusing or is_clashing or is_climbing:
		return false
	var spot = find_hide_spot()
	if spot == null:
		return false
	is_hidden = true
	hide_spot = spot
	hide_return_x = global_position.x
	velocity = Vector2.ZERO
	# Behind the crate: its body is turned off while she's there, and it's drawn in front of her
	global_position.x = spot.global_position.x
	spot.set_hiding(true)
	return true


func update_hidden() -> void:
	velocity = Vector2.ZERO
	if hide_spot == null or not is_instance_valid(hide_spot):
		stop_hide()
		return
	var leave = Input.get_axis("move_left", "move_right") != 0 or action_just_pressed("jump") \
		or action_just_pressed("attack") or action_just_pressed("move_up") \
		or action_just_pressed("dash")
	if leave:
		stop_hide()


func stop_hide() -> void:
	if not is_hidden:
		return
	is_hidden = false
	if hide_spot != null and is_instance_valid(hide_spot):
		global_position.x = hide_return_x
		hide_spot.set_hiding(false)
	hide_spot = null


# ---------- Ladders ----------
# Ladders are nodes in the "ladders" group (levels/ladder.gd) with get_top_y() / get_bottom_y().
# Up next to one grabs it (also in the air); down while standing on its top climbs down.

func find_ladder() -> Node2D:
	for ladder in get_tree().get_nodes_in_group("ladders"):
		if abs(global_position.x - ladder.global_position.x) > ladder.grab_half_width:
			continue
		var feet = get_feet_y()
		if feet < ladder.get_top_y() - 6.0 or feet > ladder.get_bottom_y() + 2.0:
			continue
		return ladder
	return null


func try_start_climb() -> bool:
	if is_attacking or is_dashing or is_onrushing or is_blocking or is_focusing or is_clashing:
		return false
	var wants_up = action_held("move_up")
	var wants_down = action_held("move_down")
	if not wants_up and not wants_down:
		return false
	var ladder = find_ladder()
	if ladder == null:
		return false
	var top = ladder.get_top_y()
	var feet = get_feet_y()
	if wants_up and feet > top + 2.0:
		start_climb(ladder)
		return true
	# Standing on top of it: down climbs down through the platform
	if wants_down and is_on_floor() and feet <= top + 4.0:
		start_climb(ladder)
		set_feet_y(top + 3.0)
		return true
	return false


func start_climb(ladder: Node2D) -> void:
	is_climbing = true
	climb_ladder = ladder
	velocity = Vector2.ZERO
	set_collision_mask_value(2, false)   # goes through the one-way platforms the ladder crosses


func play_ladder_step() -> void:
	if ladder_sound_player == null:
		ladder_sound_player = AudioStreamPlayer.new()
		ladder_sound_player.bus = "SFX"
		ladder_sound_player.stream = LADDER_STEP_SOUND
		add_child(ladder_sound_player)
	ladder_sound_player.volume_db = -8.0
	ladder_sound_player.pitch_scale = randf_range(0.9, 1.1)
	ladder_sound_player.play()


func stop_climb() -> void:
	is_climbing = false
	climb_ladder = null
	if drop_through_timer <= 0:
		set_collision_mask_value(2, true)


func update_climb(delta: float) -> void:
	if climb_ladder == null or not is_instance_valid(climb_ladder):
		stop_climb()
		return
	set_collision_mask_value(2, false)
	# Jump lets go of the ladder (with a direction, she jumps off to that side)
	if action_just_pressed("jump"):
		stop_climb()
		var side = Input.get_axis("move_left", "move_right")
		if side != 0:
			facing_direction = int(sign(side))
		velocity = Vector2(side * move_speed, jump_velocity * 0.7)
		play_jump_sound()
		return
	var direction = Input.get_axis("move_up", "move_down")
	velocity = Vector2(0.0, direction * climb_speed)
	# A rung sound every few pixels while she moves
	climb_distance += abs(velocity.y) * delta
	if climb_distance >= LADDER_STEP_DISTANCE:
		climb_distance = 0.0
		play_ladder_step()
	global_position.x = move_toward(global_position.x, climb_ladder.global_position.x, 200.0 * delta)
	var top = climb_ladder.get_top_y()
	var feet = get_feet_y()
	if direction < 0 and feet <= top:
		# Got to the top: step onto the platform up there
		set_feet_y(top - 1.0)
		velocity = Vector2.ZERO
		stop_climb()
	elif direction > 0 and (feet >= climb_ladder.get_bottom_y() or is_on_floor()) and feet > top + 8.0:
		# Down at the bottom: feet on the ground
		stop_climb()


func drop_through_platform() -> void:
	# Ignore layer 2 for a moment and nudge down so we fall off the platform
	set_collision_mask_value(2, false)
	drop_through_timer = drop_through_time
	position.y += 2


# ---------- Focus Spirit ----------

func handle_focus_input() -> void:
	if not has_focus_spirit or not action_just_pressed("focus_spirit"):
		return
	if not is_on_floor() or is_attacking or is_focusing or focus_cooldown_timer > 0:
		return
	start_focus()


func start_focus() -> void:
	is_focusing = true
	is_blocking = false
	focus_cast_timer = focus_cast_time
	play_focus_cast_effect()


func update_focus(delta: float) -> void:
	if focus_cooldown_timer > 0:
		focus_cooldown_timer -= delta

	if is_focusing:
		# An enemy swinging right now clashes with the focus
		try_start_clash_on_attack()
		if is_clashing:
			return
		focus_cast_timer -= delta
		if focus_cast_timer <= 0:
			finish_focus()

	if focus_active_timer > 0:
		focus_active_timer -= delta
		if focus_active_timer <= 0:
			end_focus_buff()


func finish_focus(empowered: bool = false) -> void:
	count_action("focus")
	if empowered:
		count_action("focus_clash_win")
	is_focusing = false
	focus_empowered = empowered
	focus_active_timer = focus_duration if has_full_focus_spirit else basic_focus_duration
	focus_cooldown_timer = focus_cooldown
	if empowered:
		focus_active_timer += focus_empowered_extra_duration if has_full_focus_spirit else basic_focus_empowered_extra_duration
		focus_cooldown_timer *= 1.0 - focus_empowered_cooldown_refund
		spawn_floating_text("¡FOCUS POTENCIADO!" if has_full_focus_spirit else "¡AURA POTENCIADA!", Color(1.0, 0.75, 0.3))
	play_focus_burst_effect()
	start_focus_aura()
	set_aura_empowered(empowered)


func end_focus_buff() -> void:
	focus_active_timer = 0.0
	focus_empowered = false
	stop_focus_aura()


func set_aura_empowered(empowered: bool) -> void:
	# Basic aura ("Aura resistente"): a thin, dull glow hugging her outline. It's meant to look
	# weaker than the real Focus Spirit, so the upgrade feels like a big change.
	if not has_full_focus_spirit:
		focus_aura_material.set_shader_parameter("reach", 20.0)
		focus_aura_material.set_shader_parameter("flame_height", 14.0)
		focus_aura_material.set_shader_parameter("outer_threshold", 0.55)
		focus_aura_material.set_shader_parameter("bright_threshold", 0.9)
		if empowered:
			# Empowered basic aura: a bit thicker, dull amber
			focus_aura_material.set_shader_parameter("reach", 28.0)
			focus_aura_material.set_shader_parameter("bright_color", Color(0.8, 0.5, 0.25, 0.7))
			focus_aura_material.set_shader_parameter("dark_color", Color(0.45, 0.2, 0.08, 0.55))
		else:
			focus_aura_material.set_shader_parameter("bright_color", Color(0.7, 0.3, 0.28, 0.6))
			focus_aura_material.set_shader_parameter("dark_color", Color(0.35, 0.12, 0.12, 0.45))
		return
	# Full Focus Spirit: big flames
	focus_aura_material.set_shader_parameter("reach", 45.0)
	focus_aura_material.set_shader_parameter("flame_height", 40.0)
	focus_aura_material.set_shader_parameter("outer_threshold", 0.42)
	focus_aura_material.set_shader_parameter("bright_threshold", 0.72)
	# Empowered aura burns hotter: orange-gold flames instead of plain red
	if empowered:
		focus_aura_material.set_shader_parameter("bright_color", Color(1.0, 0.55, 0.15, 0.95))
		focus_aura_material.set_shader_parameter("dark_color", Color(0.75, 0.08, 0.04, 0.9))
	else:
		focus_aura_material.set_shader_parameter("bright_color", Color(1.0, 0.1, 0.08, 0.95))
		focus_aura_material.set_shader_parameter("dark_color", Color(0.42, 0.02, 0.03, 0.85))


func get_focus_name() -> String:
	return "Focus Spirit" if has_full_focus_spirit else tr("Aura resistente")


# Fraction of incoming damage that gets through (the basic aura cuts it)
func get_damage_taken_multiplier() -> float:
	if focus_active_timer > 0 and not has_full_focus_spirit:
		return 1.0 - (basic_focus_empowered_damage_reduction if focus_empowered else basic_focus_damage_reduction)
	return 1.0


func get_effective_strength() -> int:
	if has_full_focus_spirit and focus_empowered and focus_active_timer > 0:
		return strength + focus_empowered_strength
	return strength


func get_damage_multiplier() -> float:
	var multiplier = 1.0
	if focus_active_timer > 0 and has_full_focus_spirit:
		multiplier *= focus_empowered_damage_multiplier if focus_empowered else focus_damage_multiplier
	if is_ego_active:
		multiplier *= ego_damage_multiplier
	return multiplier


# --- Focus Spirit visuals: all built in code so the scene stays simple ---

func make_soft_circle_texture(size: int, inner_color: Color, outer_color: Color) -> GradientTexture2D:
	# Radial gradient: solid in the middle, fading out to the edge
	var gradient = Gradient.new()
	gradient.set_color(0, inner_color)
	gradient.set_color(1, outer_color)
	var texture = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = size
	texture.height = size
	return texture


func make_additive_material() -> CanvasItemMaterial:
	var material = CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return material


func setup_focus_effects() -> void:
	var soft_dot = make_soft_circle_texture(32, Color.WHITE, Color(1, 1, 1, 0))

	# Red flames rising around Gebura while the buff is active (drawn behind her)
	focus_aura_particles = CPUParticles2D.new()
	focus_aura_particles.emitting = false
	focus_aura_particles.amount = 24
	focus_aura_particles.lifetime = 0.9
	focus_aura_particles.texture = soft_dot
	focus_aura_particles.material = make_additive_material()
	focus_aura_particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	focus_aura_particles.position = Vector2(0, 14)
	focus_aura_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	focus_aura_particles.emission_rect_extents = Vector2(10, 16)
	focus_aura_particles.direction = Vector2(0, -1)
	focus_aura_particles.spread = 18.0
	focus_aura_particles.gravity = Vector2(0, -60)
	focus_aura_particles.initial_velocity_min = 20.0
	focus_aura_particles.initial_velocity_max = 50.0
	focus_aura_particles.scale_amount_min = 0.25
	focus_aura_particles.scale_amount_max = 0.55
	var flame_colors = Gradient.new()
	flame_colors.set_color(0, Color(1.0, 0.25, 0.15, 0.6))
	flame_colors.set_color(1, Color(0.6, 0.0, 0.0, 0.0))
	focus_aura_particles.color_ramp = flame_colors
	var shrink = Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0.3))
	focus_aura_particles.scale_amount_curve = shrink
	add_child(focus_aura_particles)
	move_child(focus_aura_particles, 0)

	# Aura that hugs her silhouette: a copy of her sprite with a shader, placed right behind her
	var noise = FastNoiseLite.new()
	noise.frequency = 0.04
	var noise_texture = NoiseTexture2D.new()
	noise_texture.noise = noise
	noise_texture.seamless = true
	noise_texture.width = 128
	noise_texture.height = 128

	focus_aura_material = ShaderMaterial.new()
	focus_aura_material.shader = preload("res://player/focus_aura.gdshader")
	focus_aura_material.set_shader_parameter("noise_tex", noise_texture)
	focus_aura_material.set_shader_parameter("intensity", 0.0)

	focus_aura_sprite = Sprite2D.new()
	focus_aura_sprite.material = focus_aura_material
	focus_aura_sprite.centered = false
	focus_aura_sprite.scale = sprite.scale
	focus_aura_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	focus_aura_sprite.visible = false
	visual.add_child(focus_aura_sprite)
	visual.move_child(focus_aura_sprite, sprite.get_index())   # just behind the real sprite


func spawn_effect_circle(color: Color, start_scale: float, end_scale: float, duration: float, behind: bool) -> void:
	# One-shot expanding circle that fades out (used for the cast flash and the red burst)
	var circle = Sprite2D.new()
	circle.texture = make_soft_circle_texture(64, color, Color(color.r, color.g, color.b, 0.0))
	circle.material = make_additive_material()
	circle.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	circle.scale = Vector2.ONE * start_scale
	add_child(circle)
	if behind:
		move_child(circle, 0)
	var tween = circle.create_tween().set_parallel(true)
	tween.tween_property(circle, "scale", Vector2.ONE * end_scale, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(circle, "modulate:a", 0.0, duration)
	tween.chain().tween_callback(circle.queue_free)


# Burst of particles. By default on Gebura; pass a world position to leave it somewhere else.
func spawn_sparks(color: Color, count: int, world_position: Variant = null) -> void:
	var sparks = CPUParticles2D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.9
	sparks.amount = count
	sparks.lifetime = 0.5
	sparks.texture = make_soft_circle_texture(8, Color.WHITE, Color(1, 1, 1, 0))
	sparks.material = make_additive_material()
	sparks.position = Vector2(0, -6)
	sparks.spread = 180.0
	sparks.gravity = Vector2(0, 40)
	sparks.initial_velocity_min = 40.0
	sparks.initial_velocity_max = 90.0
	sparks.color = color
	if world_position == null:
		add_child(sparks)
	else:
		get_parent().add_child(sparks)
		sparks.global_position = world_position
	sparks.emitting = true
	sparks.finished.connect(sparks.queue_free)


func play_focus_cast_effect() -> void:
	if not has_full_focus_spirit:
		# Basic aura: a small, faint glow and a few sparks
		spawn_effect_circle(Color(0.8, 0.6, 0.5, 0.5), 0.3, 0.7, focus_cast_time, true)
		spawn_sparks(Color(0.8, 0.5, 0.4), 4)
		return
	# Bright golden flash and sparks while she concentrates
	spawn_effect_circle(Color(1.0, 0.9, 0.6, 0.9), 0.3, 1.1, focus_cast_time, true)
	spawn_sparks(Color(1.0, 0.8, 0.4), 12)


func play_focus_burst_effect() -> void:
	if not has_full_focus_spirit:
		# Basic aura: a small, dim pulse
		spawn_effect_circle(Color(0.7, 0.25, 0.2, 0.5), 0.4, 1.3, 0.3, false)
		return
	# Big red burst when the buff kicks in
	spawn_effect_circle(Color(1.0, 0.1, 0.05, 0.9), 0.6, 3.0, 0.35, false)
	flash_visual(Color(1.0, 0.5, 0.5))


func start_focus_aura() -> void:
	# The basic aura has no rising flames, only the glow around her
	focus_aura_particles.emitting = has_full_focus_spirit
	focus_aura_sprite.visible = true
	sync_aura_sprite()
	if focus_aura_tween:
		focus_aura_tween.kill()
	# Fade in, then breathe a little for as long as the buff lasts (the basic aura is fainter)
	var peak = 1.0 if has_full_focus_spirit else 0.6
	focus_aura_tween = create_tween()
	focus_aura_tween.tween_property(focus_aura_material, "shader_parameter/intensity", peak, 0.2)
	focus_aura_tween.tween_property(focus_aura_material, "shader_parameter/intensity", peak * 0.75, 0.6)
	focus_aura_tween.tween_property(focus_aura_material, "shader_parameter/intensity", peak, 0.6)
	focus_aura_tween.set_loops()


func stop_focus_aura() -> void:
	focus_aura_particles.emitting = false
	if focus_aura_tween:
		focus_aura_tween.kill()
	focus_aura_tween = create_tween()
	focus_aura_tween.tween_property(focus_aura_material, "shader_parameter/intensity", 0.0, 0.4)
	focus_aura_tween.tween_callback(func(): focus_aura_sprite.visible = false)


func sync_aura_sprite() -> void:
	# The aura copy always shows the same pose as Gebura
	if focus_aura_sprite:
		focus_aura_sprite.texture = sprite.texture
		focus_aura_sprite.hframes = sprite.hframes
		focus_aura_sprite.frame = sprite.frame
		# The aura shader must only look at the current frame, not the ones next to it
		var frame_width: float = 1.0 / float(max(sprite.hframes, 1))
		focus_aura_material.set_shader_parameter("region_min", Vector2(sprite.frame * frame_width, 0.0))
		focus_aura_material.set_shader_parameter("region_max", Vector2((sprite.frame + 1) * frame_width, 1.0))
		focus_aura_material.set_shader_parameter("flip_sign", -1.0 if sprite.flip_h else 1.0)
		focus_aura_sprite.flip_h = sprite.flip_h
		focus_aura_sprite.scale = sprite.scale
		focus_aura_sprite.offset = sprite.offset


# ---------- Onrush ----------

func handle_onrush_input() -> void:
	if not has_onrush or not action_just_pressed("onrush"):
		return
	if is_attacking or is_blocking or is_focusing or onrush_cooldown_timer > 0:
		return
	start_onrush()


func start_onrush() -> void:
	is_onrushing = true
	onrush_chain = 0
	onrush_ignored_targets.clear()
	onrush_cooldown_timer = onrush_cooldown
	start_onrush_drift()


func start_onrush_drift() -> void:
	onrush_phase = OnrushPhase.DRIFT
	onrush_timer = onrush_drift_time
	velocity = Vector2(facing_direction * onrush_drift_speed, 0)

	# Contact hitbox right in front of her
	hitbox_shape.shape.size = Vector2(30, 36)
	hitbox_debug.visible = false

	start_onrush_trail()
	onrush_mist.emitting = true


func update_onrush(delta: float) -> void:
	match onrush_phase:
		OnrushPhase.DRIFT:
			update_onrush_drift(delta)
		OnrushPhase.STRIKE:
			velocity.x = move_toward(velocity.x, 0, attack_friction * delta)
			velocity.y = 0
			onrush_timer -= delta
			if onrush_timer <= 0:
				# The strike connected: drift again automatically, until the chain is maxed out
				# (the basic version strikes only once)
				var max_chain = onrush_max_chain if has_full_onrush else 1
				if onrush_chain < max_chain:
					start_onrush_drift()
				else:
					finish_onrush()
		OnrushPhase.RECOVERY:
			velocity = Vector2.ZERO
			onrush_timer -= delta
			if onrush_timer <= 0:
				is_onrushing = false


func update_onrush_drift(delta: float) -> void:
	# The basic version can clash: an enemy swinging right now meets it
	if not has_full_onrush:
		try_start_clash_on_attack()
		if is_clashing:
			return

	# Steer left / right while drifting
	var input_direction = Input.get_axis("move_left", "move_right")
	if input_direction != 0:
		facing_direction = sign(input_direction)
	velocity.x = move_toward(velocity.x, facing_direction * onrush_drift_speed, onrush_turn_acceleration * delta)
	velocity.y = 0
	attack_hitbox.position = Vector2(facing_direction * 16, 0)

	update_onrush_trail()

	# Forget enemies we struck once the hitbox has left them
	var overlapping = attack_hitbox.get_overlapping_areas()
	onrush_ignored_targets = onrush_ignored_targets.filter(func(area): return area in overlapping)

	for area in overlapping:
		if area in onrush_ignored_targets:
			continue
		if area.get_parent().has_method("take_hit"):
			start_onrush_strike(overlapping)
			return

	onrush_timer -= delta
	if onrush_timer <= 0:
		# Touched nobody: the Onrush ends here
		finish_onrush()


func start_onrush_strike(overlapping: Array) -> void:
	onrush_phase = OnrushPhase.STRIKE
	onrush_timer = onrush_strike_time
	onrush_chain += 1
	stop_onrush_trail()
	onrush_mist.emitting = false

	# Every link of the chain hits harder
	var damage = onrush_base_damage * (1.0 + onrush_damage_step * (onrush_chain - 1)) * get_damage_multiplier()
	for area in overlapping:
		if area in onrush_ignored_targets:
			continue
		var target = area.get_parent()
		if target.has_method("take_hit"):
			target.take_hit(int(round(damage)), facing_direction, "blunt")   # Onrush is blunt damage
			play_hit_or_ricochet(target, "blunt")
			mark_in_combat()
			add_emotion(emotion_gain_strong_hit)
			if target.has_method("knock_up"):
				target.knock_up()
			onrush_ignored_targets.append(area)

	# Small step forward with the strike, red burst and sparks where the blade lands
	velocity.x = facing_direction * 90.0
	spawn_effect_circle(Color(1.0, 0.15, 0.08, 0.9), 0.3, 1.4, 0.25, false)
	spawn_sparks(Color(1.0, 0.25, 0.15), 10)
	hitstop(hitstop_duration)


func finish_onrush() -> void:
	stop_onrush_trail()
	onrush_mist.emitting = false
	onrush_phase = OnrushPhase.RECOVERY
	onrush_timer = 0.2


# --- Onrush visuals: red streak along the floor where the blade drags, plus red mist ---

func setup_onrush_effects() -> void:
	onrush_mist = CPUParticles2D.new()
	onrush_mist.emitting = false
	onrush_mist.local_coords = false               # the mist stays where it was left
	onrush_mist.amount = 30
	onrush_mist.lifetime = 0.5
	onrush_mist.texture = make_soft_circle_texture(32, Color.WHITE, Color(1, 1, 1, 0))
	onrush_mist.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	onrush_mist.position = Vector2(0, 14)
	onrush_mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	onrush_mist.emission_rect_extents = Vector2(8, 6)
	onrush_mist.direction = Vector2(0, -1)
	onrush_mist.spread = 60.0
	onrush_mist.gravity = Vector2.ZERO
	onrush_mist.initial_velocity_min = 5.0
	onrush_mist.initial_velocity_max = 20.0
	onrush_mist.scale_amount_min = 0.4
	onrush_mist.scale_amount_max = 0.9
	var mist_colors = Gradient.new()
	mist_colors.set_color(0, Color(0.9, 0.05, 0.05, 0.7))
	mist_colors.set_color(1, Color(0.5, 0.0, 0.0, 0.0))
	onrush_mist.color_ramp = mist_colors
	add_child(onrush_mist)


func start_onrush_trail() -> void:
	stop_onrush_trail()
	onrush_trail = Line2D.new()
	onrush_trail.width = 7.0
	onrush_trail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	onrush_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	onrush_trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	# Thin and faded at the tail, thick and bright at Gebura's blade
	var taper = Curve.new()
	taper.add_point(Vector2(0, 0.1))
	taper.add_point(Vector2(1, 1))
	onrush_trail.width_curve = taper
	var colors = Gradient.new()
	colors.set_color(0, Color(0.6, 0.0, 0.0, 0.0))
	colors.set_color(1, Color(1.0, 0.15, 0.1, 0.95))
	onrush_trail.gradient = colors
	get_parent().add_child(onrush_trail)


func update_onrush_trail() -> void:
	if onrush_trail == null:
		return
	# The blade drags low, near her feet
	onrush_trail.add_point(global_position + Vector2(-facing_direction * 6, 14))
	while onrush_trail.get_point_count() > 24:
		onrush_trail.remove_point(0)


func stop_onrush_trail() -> void:
	if onrush_trail == null:
		return
	var old_trail = onrush_trail
	onrush_trail = null
	var tween = old_trail.create_tween()
	tween.tween_property(old_trail, "modulate:a", 0.0, 0.3)
	tween.tween_callback(old_trail.queue_free)


# ---------- Action counters (for the tutorial) ----------

func count_action(action_name: String) -> void:
	action_counters[action_name] = action_counters.get(action_name, 0) + 1


func get_action_count(action_name: String) -> int:
	return action_counters.get(action_name, 0)


# ---------- Unlocking abilities ----------

# Turns on an ability by its variable name (for example "has_dash") with a little celebration.
func unlock_ability(ability: String, display_name: String = "") -> void:
	if get(ability) == null or get(ability) == true:
		return
	set(ability, true)
	var text = tr("¡Nueva habilidad: %s!") % display_name if display_name != "" else tr("¡Nueva habilidad!")
	spawn_floating_text(text, Color(1.0, 0.85, 0.35))
	spawn_effect_circle(Color(1.0, 0.8, 0.4, 0.8), 0.3, 1.8, 0.35, true)


# ---------- Clashes ----------

func is_facing_and_close(enemy: Node2D) -> bool:
	var to_enemy = enemy.global_position - global_position
	return abs(to_enemy.x) <= clash_distance and abs(to_enemy.y + 23) <= 50 and sign(to_enemy.x) == facing_direction


# Gebura just started an attack: is an enemy about to swing too?
func try_start_clash_on_attack() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_method("can_clash_now") and enemy.can_clash_now(clash_window) and is_facing_and_close(enemy):
			start_clash(enemy)
			return


# An attack can clash from the moment it starts until a little after its blade comes out.
# (Measuring from the start only would leave out attacks with a long windup or a rush,
# like Spear, Vertical and Horizontal.)
func is_clash_ready() -> bool:
	if is_clashing:
		return false
	# Focus Spirit clashes during its whole cast
	if is_focusing:
		return true
	# The basic Onrush clashes while it drifts
	if is_onrushing and not has_full_onrush and onrush_phase == OnrushPhase.DRIFT:
		return true
	if not is_attacking or not current_attack.has("dice"):
		return false
	return attack_timer <= current_attack["active_start"] + clash_window


# An enemy just swung: is Gebura's attack in its clash moment? (called by enemies)
func can_clash_with(enemy: Node2D) -> bool:
	return is_clash_ready() and is_facing_and_close(enemy)


func start_clash(enemy: Node2D) -> void:
	is_clashing = true
	clash_enemy = enemy
	var my_dice: Array
	clash_from_focus = is_focusing
	if clash_from_focus:
		my_dice = FOCUS_SPIRIT_DICE
		clash_my_page = get_focus_name()
		clash_damage_type = "slash"
		is_focusing = false
	elif is_onrushing:
		# Basic Onrush: the drift turns into the clash
		my_dice = basic_onrush_dice
		clash_my_page = tr("Ataque embestida")
		clash_damage_type = "blunt"
		stop_onrush_trail()
		onrush_mist.emitting = false
		is_onrushing = false
	else:
		my_dice = current_attack["dice"]
		clash_my_page = get_page_name(current_attack)
		clash_damage_type = current_attack.get("damage_type", "slash")
	var enemy_dice: Array = enemy.enter_clash()

	# Gebura's own attack is replaced by the clash
	visual.rotation_degrees = 0.0
	is_attacking = false
	is_hovering = false
	is_blocking = false
	hitbox_debug.visible = false
	run_clash(my_dice, enemy_dice, enemy)


# Name of the attack's page: the basic name until that move is upgraded
func get_page_name(attack: Dictionary) -> String:
	if attack.has("upgrade") and not get(attack["upgrade"]):
		return tr(attack.get("basic_page", attack.get("page", "Ataque")))
	return tr(attack.get("page", "Ataque"))


func is_block_die(die: Array) -> bool:
	return die.size() > 2 and die[2] == "block"


func roll_die(die: Array, bonus: int) -> int:
	return randi_range(die[0], die[1]) + bonus


func run_clash(my_dice: Array, enemy_dice: Array, enemy: Node2D) -> void:
	var enemy_strength = enemy.get("strength") if enemy.get("strength") != null else 0
	var my_strength = get_effective_strength()
	var my_bonus = max(0, (my_strength - enemy_strength) / 3)
	var enemy_bonus = max(0, (enemy_strength - my_strength) / 3)

	# Face each other at a fixed distance and zoom in
	facing_direction = 1 if enemy.global_position.x > global_position.x else -1
	var stand_position = Vector2(enemy.global_position.x - facing_direction * 46, global_position.y)
	set_pose("idle")
	var setup = create_tween().set_parallel(true)
	setup.tween_property(self, "global_position", stand_position, 0.12)
	setup.tween_property(camera, "zoom", Vector2(1.35, 1.35), 0.15)
	spawn_floating_text("CLASH!", Color(1.0, 0.85, 0.3))

	# LoR-style panels with each side's page and dice
	clash_ui = preload("res://ui/clash_ui.gd").new()
	get_tree().current_scene.add_child(clash_ui)
	var enemy_page = tr(enemy.get_clash_page_name()) if enemy.has_method("get_clash_page_name") else tr("Ataque")
	clash_ui.setup(clash_my_page, my_dice, enemy_page, enemy_dice, facing_direction > 0)
	await get_tree().create_timer(0.35).timeout

	count_action("clash")

	# Dice are used in order. The loser of each pair breaks that die; the winner KEEPS its die
	# for the next pair. A tie breaks both. Whoever runs out of dice first loses the clash.
	var my_index = 0
	var enemy_index = 0
	var my_wins = 0
	var enemy_wins = 0
	var pair_count = 0
	var enemy_broke = false
	while my_index < my_dice.size() and enemy_index < enemy_dice.size():
		# The enemy broke (died) on an earlier die: the clash is over and Gebura won it
		if is_enemy_gone(enemy):
			enemy_broke = true
			break
		var my_roll = roll_die(my_dice[my_index], my_bonus)
		var enemy_roll = roll_die(enemy_dice[enemy_index], enemy_bonus)
		play_clash_sound(CLASH_DICE_SOUND, clash_dice_volume_db)
		await clash_ui.roll(my_roll, enemy_roll, clash_round_time * 0.5)
		# The dice land: the blades meet
		play_clash_sound(CLASH_SWORDS_SOUND, clash_swords_volume_db)

		if is_enemy_gone(enemy):
			enemy_broke = true
			break
		var my_die_is_block = is_block_die(my_dice[my_index])
		if my_roll > enemy_roll:
			my_wins += 1
			enemy_index += 1          # the enemy's die breaks, Gebura's stays
			if my_die_is_block:
				# Block die wins: no damage, but the enemy is staggered by the difference
				set_pose("block")
				spawn_sparks(Color(0.5, 0.8, 1.0), 12, (global_position + enemy.global_position + Vector2(0, -23)) / 2.0)
				if enemy.has_method("add_clash_stagger"):
					enemy.add_clash_stagger(my_roll - enemy_roll)
			else:
				gebura_clash_hit(enemy, my_roll, pair_count)
			clash_ui.break_die("enemy")
		elif enemy_roll > my_roll:
			enemy_wins += 1
			my_index += 1             # Gebura's die breaks, the enemy's stays
			# A losing block die still soaks up part of the hit
			enemy_clash_hit(enemy, enemy_roll - my_roll if my_die_is_block else enemy_roll)
			clash_ui.break_die("gebura")
		else:
			my_index += 1             # tie: both break
			enemy_index += 1
			clash_ui.break_die("gebura")
			clash_ui.break_die("enemy")
			set_pose("block")
			spawn_sparks(Color(1.0, 0.9, 0.5), 12, (global_position + enemy.global_position + Vector2(0, -23)) / 2.0)
		pair_count += 1
		shake_camera(2.0, 0.12)
		await get_tree().create_timer(clash_round_time * 0.45).timeout
		set_pose("idle")

	# Someone ran out of dice: the clash ends right there. The side that still has dice wins
	# (leftover dice are not used). If both ran out together, whoever won more pairs wins.
	var gebura_won = enemy_broke or my_index < my_dice.size() or (enemy_index >= enemy_dice.size() and my_index >= my_dice.size() and my_wins > enemy_wins)
	await get_tree().create_timer(0.2).timeout

	# Wrap up
	if gebura_won:
		count_action("clash_win")
		add_emotion(emotion_gain_clash)
		spawn_floating_text("¡CLASH GANADO!", Color(1.0, 0.9, 0.4))
	# Focus Spirit: winning the clash completes the focus (buff on); losing it wastes it
	if clash_from_focus:
		if gebura_won:
			finish_focus(true)
		else:
			focus_cooldown_timer = focus_cooldown
		clash_from_focus = false
	clash_ui.close()
	clash_ui = null
	var finish = create_tween()
	finish.tween_property(camera, "zoom", Vector2.ONE, 0.2)
	if not is_enemy_gone(enemy):
		enemy.exit_clash()
	is_clashing = false
	clash_enemy = null
	current_pose = ""
	invulnerable_timer = max(invulnerable_timer, 0.3)
	mark_in_combat()


# True if the enemy died during the clash (or was already freed).
# No type on the argument on purpose: a typed one rejects an already freed enemy and crashes.
func is_enemy_gone(enemy) -> bool:
	return not is_instance_valid(enemy) or enemy.get("is_dead") == true


func gebura_clash_hit(enemy: Node2D, roll: int, pair_number: int) -> void:
	set_pose("slash" if pair_number % 2 == 0 else "pierce")
	var damage = int(round(roll * get_damage_multiplier()))
	enemy.take_hit(damage, facing_direction, clash_damage_type)
	play_hit_or_ricochet(enemy, clash_damage_type)
	spawn_hit_impact(enemy.global_position + Vector2(0, -24))


func enemy_clash_hit(enemy: Node2D, roll: int) -> void:
	set_pose("damaged")
	enemy.clash_strike(-facing_direction)
	play_hit_sound(1.0, enemy.get_damage_type() if enemy.has_method("get_damage_type") else "slash")
	if is_instakill_enemy(enemy):
		hp = 0
		flash_visual(Color(1.0, 0.3, 0.3))
		die()
		return
	take_clash_damage(roll)


func take_clash_damage(value: int) -> void:
	value = int(round(value * get_damage_taken_multiplier()))
	var hp_damage = int(ceil(value / 2.0))
	hp = max(hp - hp_damage, 0)
	time_without_damage = 0.0
	flash_visual(Color(1.0, 0.3, 0.3))
	add_stagger(value - hp_damage)
	check_death()


# ---------- Emotion Bar and E.G.O. ----------

func mark_in_combat() -> void:
	in_combat_timer = combat_memory


func is_in_combat() -> bool:
	return in_combat_timer > 0


func add_emotion(amount: float) -> void:
	# No filling while the E.G.O. is out: it is draining instead (or if the bar isn't unlocked yet)
	if is_ego_active or not has_emotion_bar:
		return
	emotion = min(emotion + amount, max_emotion)


func update_emotion(delta: float) -> void:
	if vertical_cooldown_timer > 0:
		vertical_cooldown_timer -= delta
	if horizontal_cooldown_timer > 0:
		horizontal_cooldown_timer -= delta

	if is_ego_active:
		# The E.G.O. burns the Emotion Bar; when it's empty, Gebura goes back to normal
		emotion -= max_emotion / ego_duration * delta
		if emotion <= 0:
			emotion = 0.0
			end_ego()
		return

	if in_combat_timer > 0:
		in_combat_timer -= delta
	if not is_in_combat():
		time_without_damage = 0.0
		time_at_low_hp = 0.0
		return

	# Fighting a long time without taking damage
	time_without_damage += delta
	if time_without_damage >= emotion_no_damage_delay:
		add_emotion(emotion_no_damage_rate * delta)

	# Holding on at low HP
	if float(hp) / max_hp <= emotion_low_hp_threshold:
		time_at_low_hp += delta
		if time_at_low_hp >= emotion_low_hp_delay:
			add_emotion(emotion_low_hp_rate * delta)
	else:
		time_at_low_hp = 0.0


func is_emotion_full() -> bool:
	return emotion >= max_emotion


func try_manifest_ego() -> void:
	if not has_ego or is_ego_active or not is_emotion_full():
		return
	if is_attacking or is_dashing or is_onrushing or is_focusing:
		return
	start_ego()


func start_ego() -> void:
	is_ego_active = true
	appearance_before_ego = appearance
	appearance = "ego"
	current_pose = ""
	vertical_cooldown_timer = 0.0
	horizontal_cooldown_timer = 0.0
	invulnerable_timer = 0.5
	play_ego_transform_effect()


func end_ego() -> void:
	is_ego_active = false
	appearance = appearance_before_ego
	current_pose = ""
	# Going back is quieter: a dark red puff
	spawn_effect_circle(Color(0.5, 0.0, 0.0, 0.7), 0.5, 1.6, 0.3, true)


func play_ego_transform_effect() -> void:
	# Big red burst, shock ring and a heavy freeze
	spawn_effect_circle(Color(1.0, 0.05, 0.05, 0.95), 0.4, 4.0, 0.45, false)
	spawn_shock_ring(global_position + Vector2(0, -6))
	spawn_sparks(Color(1.0, 0.15, 0.1), 20)
	flash_visual(Color(1.0, 0.4, 0.4))
	hitstop(0.15)


# ---------- Block, Stagger and taking damage ----------

func handle_block_input() -> void:
	if is_focusing:
		is_blocking = false
		return

	# Hold block on the ground, when not in the middle of an attack
	is_blocking = has_block and action_held("block") and is_on_floor() and not is_attacking

	# A fresh press opens the parry window (unless it was pressed too recently)
	if is_blocking and action_just_pressed("block") and parry_lockout_timer <= 0:
		parry_timer = parry_window
		parry_lockout_timer = parry_window + parry_lockout


func update_defense(delta: float) -> void:
	# The recovery countdown only runs while NOT blocking:
	# holding block keeps the Stagger bar where it is
	if is_blocking:
		time_since_hit = 0.0
	else:
		time_since_hit += delta

	# Stagger drains on its own after a moment without being hit or blocking
	if stagger_passive_recovery and time_since_hit >= stagger_decay_delay and stagger > 0:
		stagger = max(stagger - stagger_decay_rate * delta, 0.0)

	if invulnerable_timer > 0:
		invulnerable_timer -= delta
	if parry_timer > 0:
		parry_timer -= delta
	if parry_lockout_timer > 0:
		parry_lockout_timer -= delta
	if parry_pose_timer > 0:
		parry_pose_timer -= delta

	if is_hurt:
		hurt_timer -= delta
		if hurt_timer <= 0:
			is_hurt = false

	if is_staggered:
		staggered_timer -= delta
		if staggered_timer <= 0:
			recover_from_stagger()

	if vulnerable_timer > 0:
		vulnerable_timer -= delta

	update_debug_stats()


# Called by enemy attacks. from_direction: 1 = pushed to the right, -1 = pushed to the left.
# attacker (optional) gets on_parried() called when Gebura parries it.
# guard_break: blocking this attack breaks the Stagger bar no matter how full it is.
# unblockable: projectiles and the like (no block, no parry)
# damage_type: slash, pierce or blunt (picks the hit sound; later also Gebura's resistances)
func take_hit(damage: int, from_direction: int, attacker: Node = null, guard_break: bool = false, unblockable: bool = false, damage_type: String = "slash") -> void:
	if story_safe:
		return
	# The dash and Onrush dodge everything (and nothing hits during a clash)
	# (the basic Onrush is not invulnerable)
	if is_dashing:
		play_dodge_sound()
		spawn_floating_text("¡Esquivado!", Color(0.6, 0.9, 1.0))
		return
	if is_clashing or is_dying or (is_onrushing and has_full_onrush):
		return
	if invulnerable_timer > 0 and not is_blocking:
		return

	time_since_hit = 0.0
	mark_in_combat()

	# Blocking only works against hits coming from the front
	var hit_from_front = from_direction == -facing_direction

	# Enemies far above Gebura's level (the Sweepers): blocking breaks her guard at once,
	# and any hit that lands kills her. There's no parry against them.
	if is_instakill_enemy(attacker):
		if is_blocking and hit_from_front and not unblockable:
			consecutive_parries = 0
			stagger = max_stagger
			velocity.x = from_direction * block_pushback * 1.5
			spawn_floating_text("¡GUARDIA ROTA!", Color(1.0, 0.85, 0.3))
			play_block_sound(0.8)
			shake_camera(3.0, 0.2)
			break_stagger()
		else:
			die_from_instakill(from_direction, damage_type)
		return

	# Parry: block pressed just before the hit (or auto parry is on)
	var can_parry = not guard_break or parry_beats_guard_break
	if has_parry and is_blocking and hit_from_front and can_parry and not unblockable and (parry_timer > 0 or auto_parry):
		parry(damage, attacker, guard_break)
		return

	# Guard break: blocking it shatters the guard at once (still no HP damage)
	if is_blocking and hit_from_front and guard_break and not unblockable:
		consecutive_parries = 0
		stagger = max_stagger
		velocity.x = from_direction * block_pushback * 1.5
		spawn_floating_text("¡GUARDIA ROTA!", Color(1.0, 0.85, 0.3))
		play_block_sound(0.8)   # lower and heavier: the guard gives way
		shake_camera(3.0, 0.2)
		break_stagger()
		return

	consecutive_parries = 0

	# After a stagger Gebura stays vulnerable for a while: hits do double damage
	if vulnerable_timer > 0:
		damage = int(damage * vulnerable_damage_multiplier)
	# Basic aura ("Aura resistente"): less damage
	damage = int(round(damage * get_damage_taken_multiplier()))

	# Ataque embestida: no HP damage while charging, but the hit still fills the Stagger bar
	# (the full Onrush already dodged everything above)
	if is_onrushing:
		count_action("onrush_absorb")
		play_ricochet_sound(self)       # bounces off her: no HP damage
		flash_visual(Color(1.0, 0.85, 0.4))
		spawn_floating_text("Stagger +%d" % damage, Color(1.0, 0.85, 0.3))
		add_stagger(damage)
		return

	if is_blocking and hit_from_front and not unblockable:
		# Blocked: no HP damage, everything goes to the Stagger bar
		count_action("block")
		play_block_sound()
		fixer_block_hit_timer = 0.18
		add_stagger(damage)
		add_emotion(emotion_gain_block)
		velocity.x = from_direction * block_pushback
		flash_visual(Color(0.6, 0.8, 1.0))
		return

	# Unblocked: half to HP, half to Stagger
	var hp_damage = int(ceil(damage / 2.0))
	hp = max(hp - hp_damage, 0)
	time_without_damage = 0.0
	invulnerable_timer = invulnerability_time
	if hp_damage <= 0:
		play_ricochet_sound(self)       # the hit did nothing (for example, fully cut by the aura)
	else:
		play_hit_sound(1.0, damage_type)
	# Show how much HP the hit took (handy to see the aura and the vulnerability at work)
	if GameSettings.damage_numbers:
		spawn_floating_text("-%d" % hp_damage, Color(1.0, 0.35, 0.3))
	if focus_active_timer > 0:
		count_action("aura_hit")
		if vulnerable_timer > 0:
			count_action("aura_vulnerable_hit")
	flash_visual(Color(1.0, 0.3, 0.3))

	# Stop whatever Gebura was doing (a hit also interrupts Focus Spirit before it finishes)
	end_attack()
	is_focusing = false
	is_blocking = false
	is_hurt = true
	hurt_timer = hurt_duration
	velocity = Vector2(from_direction * hurt_knockback, -120)

	add_stagger(damage - hp_damage)

	check_death()


# Projectiles can't be blocked, but a parry (block pressed right on time) knocks them into the floor.
# Returns true if the projectile was parried.
func try_parry_projectile(damage: int, from_direction: int) -> bool:
	if not has_parry or not is_blocking or is_clashing or is_dying:
		return false
	if from_direction != -facing_direction:          # only from the front
		return false
	if parry_timer <= 0 and not auto_parry:
		return false
	time_since_hit = 0.0
	mark_in_combat()
	parry(damage, null)
	return true


func parry(damage: int, attacker: Node, was_guard_break: bool = false) -> void:
	count_action("parry")
	if was_guard_break:
		count_action("guard_break_parry")
	# The damage that would have gone in is taken OFF the Stagger bar instead
	stagger = max(stagger - damage, 0.0)
	# Parrying an attack that breaks guards is the risky play: it wipes the whole bar
	if was_guard_break:
		stagger = 0.0
		spawn_floating_text("¡PARRY PERFECTO!", Color(1.0, 0.95, 0.5))
		shake_camera(2.5, 0.15)
	add_emotion(emotion_gain_parry)
	play_parry_sound(was_guard_break)
	consecutive_parries += 1
	if consecutive_parries >= parries_to_clear_stagger:
		stagger = 0.0

	# Chaining parries is allowed: the next press can open a new window right away
	parry_timer = 0.0
	parry_lockout_timer = 0.0
	parry_pose_timer = 0.2

	flash_visual(Color(1.0, 0.95, 0.6))
	spawn_parry_text()
	hitstop(parry_hitstop)

	if attacker and attacker.has_method("on_parried"):
		attacker.on_parried(facing_direction)   # push the attacker away from Gebura


func spawn_parry_text() -> void:
	var label = Label.new()
	label.text = "PARRY"
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35))
	label.add_theme_color_override("font_outline_color", Color(0.2, 0.05, 0.0))
	label.add_theme_constant_override("outline_size", 4)
	label.position = Vector2(-22, -30)
	label.pivot_offset = Vector2(22, 10)
	label.scale = Vector2(0.4, 0.4)
	add_child(label)

	# Pop in, float up, fade out
	var tween = create_tween()
	tween.tween_property(label, "scale", Vector2(1.15, 1.15), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "scale", Vector2.ONE, 0.06)
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 14, 0.4).set_delay(0.1)
	tween.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.1)
	tween.chain().tween_callback(label.queue_free)


func hitstop(duration: float) -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


func add_stagger(amount: float) -> void:
	stagger += amount
	# Tutorial: a cap keeps the bar below the limit so Gebura can never get staggered
	if stagger_cap >= 0:
		stagger = min(stagger, stagger_cap)
		return
	if stagger >= max_stagger:
		stagger = max_stagger
		break_stagger()


func check_death() -> void:
	if hp > 0:
		return
	if can_die:
		die()
	else:
		hp = max_hp   # testing: no death yet, HP refills


# True for enemies that kill Gebura with a single hit (the "kills_in_one_hit" property, e.g. Sweepers)
func is_instakill_enemy(enemy: Node) -> bool:
	return enemy != null and is_instance_valid(enemy) and enemy.get("kills_in_one_hit") == true


# A hit from an enemy way above her level: no HP math, she just goes down
func die_from_instakill(from_direction: int, damage_type: String) -> void:
	if story_safe:
		return
	hp = 0
	play_hit_sound(0.85, damage_type)
	flash_visual(Color(1.0, 0.3, 0.3))
	shake_camera(4.0, 0.25)
	end_attack()
	is_focusing = false
	is_blocking = false
	velocity = Vector2(from_direction * hurt_knockback, -120)
	die()


# Death: if a level listens to "died" (the horde arena) it handles the retry.
# If not, the generic death: she falls, the screen goes black and the level starts again.
func die() -> void:
	if is_dying or story_safe:
		return
	if died.get_connections().size() > 0:
		died.emit()
		return
	var fade_layer = CanvasLayer.new()
	fade_layer.layer = 100
	var fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_layer.add_child(fade)
	get_tree().current_scene.add_child(fade_layer)
	var tween = fade_layer.create_tween()
	tween.tween_interval(DEATH_ANIMATION_TIME * 0.5)
	tween.tween_property(fade, "color:a", 1.0, DEATH_ANIMATION_TIME * 0.5)
	await play_death()
	await get_tree().create_timer(0.3).timeout
	while is_clashing:          # a clash that's still playing out finishes before the reload
		await get_tree().process_frame
	get_tree().reload_current_scene()


# Full HP and clean bars (used before the tutorial's final fight)
func heal_fully() -> void:
	if is_staggered:
		recover_from_stagger()
	hp = max_hp
	stagger = 0.0
	vulnerable_timer = 0.0
	spawn_floating_text("¡Vida y Stagger restaurados!", Color(0.5, 1.0, 0.6))
	flash_visual(Color(0.6, 1.0, 0.7))


# Back on her feet for another try: full HP, clean bars, nothing in progress
func reset_for_retry(respawn_position: Vector2) -> void:
	is_dying = false
	fixer_anim = ""
	fixer_state = ""
	hp = max_hp
	stagger = 0.0
	vulnerable_timer = 0.0
	is_staggered = false
	hide_stagger_icon()
	end_attack()
	if is_dashing:
		end_dash()
	if is_onrushing:
		stop_onrush_trail()
		onrush_mist.emitting = false
		is_onrushing = false
	is_focusing = false
	end_focus_buff()
	is_hurt = false
	is_blocking = false
	velocity = Vector2.ZERO
	global_position = respawn_position
	invulnerable_timer = 1.0
	flash_visual(Color(1.0, 1.0, 1.0))


func break_stagger() -> void:
	end_attack()
	# Staggered in the middle of an Ataque embestida: it stops right there
	if is_onrushing:
		stop_onrush_trail()
		onrush_mist.emitting = false
		is_onrushing = false
	is_blocking = false
	is_hurt = false
	is_staggered = true
	staggered_timer = staggered_duration
	vulnerable_timer = vulnerable_duration
	play_stagger_sound(self)
	flash_visual(Color(1.0, 0.9, 0.3))
	show_stagger_icon()


# Tutorial helper: stagger Gebura on purpose, for as long as needed
func force_stagger(duration: float) -> void:
	stagger = max_stagger
	break_stagger()
	staggered_timer = duration


func recover_from_stagger() -> void:
	is_staggered = false
	stagger = starting_stagger
	hide_stagger_icon()


func get_stagger_escape_hp_cost() -> int:
	return int(ceil(max_hp * stagger_escape_cost))


func get_stagger_escape_min_hp() -> int:
	# Low-HP threshold + the cost: paying it can never push Gebura into the low-HP zone
	return int(ceil(max_hp * (emotion_low_hp_threshold + stagger_escape_cost)))


func can_stagger_escape() -> bool:
	return is_staggered and has_stagger_escape and hp >= get_stagger_escape_min_hp()


func try_stagger_escape() -> void:
	if not can_stagger_escape():
		# Not enough HP: a dull grey flash so the player knows it was refused
		flash_visual(Color(0.5, 0.5, 0.5))
		return

	count_action("stagger_escape")
	var cost = get_stagger_escape_hp_cost()
	hp -= cost
	recover_from_stagger()
	invulnerable_timer = stagger_escape_invulnerability

	# Break free: red burst, ring and the HP paid floating up
	spawn_effect_circle(Color(1.0, 0.2, 0.15, 0.9), 0.3, 2.2, 0.3, false)
	spawn_shock_ring(global_position)
	flash_visual(Color(1.0, 0.5, 0.5))
	hitstop(0.06)
	spawn_floating_text("-%d" % cost, Color(1.0, 0.3, 0.3))

	# Get out of there: the escape comes out as a dash (towards the pushed direction, or facing)
	dash_cooldown_timer = 0.0
	start_dash()


func spawn_floating_text(text: String, color: Color) -> void:
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.position = Vector2(-10, -50)
	add_child(label)
	var tween = create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 18, 0.6)
	tween.tween_property(label, "modulate:a", 0.0, 0.6).set_delay(0.2)
	tween.chain().tween_callback(label.queue_free)


const STAGGER_ICON_SCALE = 0.4

var stagger_icon_tween: Tween


func show_stagger_icon() -> void:
	# Pop in on Gebura's torso with a little overshoot and wobble
	if stagger_icon_tween:
		stagger_icon_tween.kill()
	stagger_icon.visible = true
	stagger_icon.modulate.a = 1.0
	stagger_icon.scale = Vector2.ZERO
	stagger_icon.rotation_degrees = -12.0
	var tween = create_tween().set_parallel(true)
	stagger_icon_tween = tween
	tween.tween_property(stagger_icon, "scale", Vector2.ONE * STAGGER_ICON_SCALE * 1.3, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(stagger_icon, "rotation_degrees", 6.0, 0.12)
	tween.chain().tween_property(stagger_icon, "scale", Vector2.ONE * STAGGER_ICON_SCALE, 0.1)
	tween.tween_property(stagger_icon, "rotation_degrees", 0.0, 0.1)


func hide_stagger_icon() -> void:
	# Same pop in reverse: swell a bit, then shrink away with a twist and fade
	if stagger_icon_tween:
		stagger_icon_tween.kill()
	var tween = create_tween().set_parallel(true)
	stagger_icon_tween = tween
	tween.tween_property(stagger_icon, "scale", Vector2.ONE * STAGGER_ICON_SCALE * 1.2, 0.08)
	tween.tween_property(stagger_icon, "rotation_degrees", -6.0, 0.08)
	tween.chain().tween_property(stagger_icon, "scale", Vector2.ZERO, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(stagger_icon, "rotation_degrees", 14.0, 0.14)
	tween.tween_property(stagger_icon, "modulate:a", 0.0, 0.14)
	tween.chain().tween_callback(func(): stagger_icon.visible = false)


func flash_visual(color: Color) -> void:
	visual.modulate = color
	var tween = create_tween()
	tween.tween_property(visual, "modulate", Color.WHITE, 0.25)


func update_debug_stats() -> void:
	debug_stats_label.visible = show_debug_stats
	if not show_debug_stats:
		return
	var state = ""
	if is_staggered:
		state = "  ¡STAGGER!"
	elif is_blocking:
		state = "  (bloqueando)"
	if consecutive_parries > 0:
		state += "  Parrys: %d" % consecutive_parries
	if onrush_chain > 0 and is_onrushing:
		state += "\nOnrush x%d" % onrush_chain
	if focus_active_timer > 0:
		state += "\nFocus: %.1fs" % focus_active_timer
	elif focus_cooldown_timer > 0:
		state += "\nFocus listo en %.1fs" % focus_cooldown_timer
	debug_stats_label.text = "Vida: %d/%d\nStagger: %d/%d%s" % [hp, max_hp, int(stagger), int(max_stagger), state]


# ---------- Visuals ----------

const IDLE_GRACE_TIME = 0.12
var idle_grace_timer: float = 0.0


func update_visuals() -> void:
	# Keep the run pose a little after letting go of the direction
	if Input.get_axis("move_left", "move_right") != 0 and not frozen:
		idle_grace_timer = IDLE_GRACE_TIME
	else:
		idle_grace_timer = max(idle_grace_timer - get_physics_process_delta_time(), 0.0)

	# During a clash the sequence picks the poses
	if is_clashing:
		return

	# Blink while invulnerable after a hit
	sprite.visible = invulnerable_timer <= 0 or int(invulnerable_timer * 20) % 2 == 0

	# The art faces left, so flip the whole Visual node when facing right
	visual.scale.x = -facing_direction
	# Crouched in the shadow of a crate: darker
	sprite.self_modulate = Color(0.7, 0.7, 0.8) if is_hidden else Color.WHITE
	# Tilt the thrust pose down along the plunge
	if is_attacking and current_attack.get("is_dive", false) and attack_timer >= current_attack["active_start"]:
		visual.rotation_degrees = dive_angle_degrees * 0.8 * facing_direction
	else:
		visual.rotation_degrees = 0.0

	if appearance == "fixer":
		update_fixer_animation(get_physics_process_delta_time())
		return

	if is_staggered or is_hurt:
		set_pose("damaged")
		return

	if parry_pose_timer > 0:
		set_pose("evade")
		return

	if is_blocking:
		set_pose("block")
		return

	if is_dashing:
		set_pose("move")
		return

	if is_onrushing:
		set_pose("move" if onrush_phase == OnrushPhase.DRIFT else "slash")
		return

	if is_attacking and current_attack.has("frame_prefix"):
		# Optional windup pose before the frames start (Horizontal raises the blade first)
		if current_attack["windup_pose"] != "" and attack_timer < current_attack["active_start"]:
			set_pose(current_attack["windup_pose"])
			return
		# Multi-frame attack: step through prefix_1, prefix_2... over time
		var frame_count = count_frames(current_attack["frame_prefix"])
		var frame_index = min(int(attack_timer / current_attack["frame_time"]), frame_count - 1)
		set_pose("%s_%d" % [current_attack["frame_prefix"], frame_index + 1])
		return

	if is_attacking:
		var windup_pose: String = current_attack["windup_pose"]
		if windup_pose != "" and attack_timer < current_attack["active_start"]:
			set_pose(windup_pose)
		elif current_attack.get("is_up_attack", false) and APPEARANCES[appearance].has("vertical_1"):
			# Mimicry and E.G.O. have a pose with the blade pointing straight up
			set_pose("vertical_1")
		else:
			set_pose(current_attack["pose"])
		return

	if is_on_floor():
		# Idle only after no direction has been held for a short moment. When turning around,
		# for a frame or two neither key (or the stick's center) is held, and that made her flicker.
		if idle_grace_timer > 0:
			set_pose("move")
		else:
			set_pose("idle")
	else:
		set_pose("move")


func set_pose(pose_name: String) -> void:
	if pose_name == current_pose:
		return
	current_pose = pose_name

	if appearance == "fixer":
		# Single poses (clash sequence): show one fitting frame of an animation
		var pick: Array = FIXER_POSE_FRAMES.get(pose_name, FIXER_POSE_FRAMES["idle"])
		fixer_anim = ""
		show_fixer_frame(pick[0], pick[1])
		return

	# Back to the single-picture sets (3x textures facing left)
	sprite.hframes = 1
	sprite.frame = 0
	sprite.flip_h = false
	sprite.scale = Vector2(1.0 / 3.0, 1.0 / 3.0)
	set_outline_width(5.0)

	# If the current appearance doesn't have this pose, fall back to its idle
	var poses: Dictionary = APPEARANCES[appearance]
	var pose_data: Dictionary = poses.get(pose_name, poses["idle"])
	sprite.texture = pose_data["texture"]
	sprite.offset = pose_data["offset"]
	sync_aura_sprite()


# ---------- Fixer animations ----------

# Picks the animation for what Kali is doing right now and the frame inside it.
# Frame numbers below are 0-based (frame 1 of the sheet = 0).
func update_fixer_animation(delta: float) -> void:
	current_pose = ""   # so a later set_pose() always applies
	fixer_landing_timer = max(fixer_landing_timer - delta, 0.0)
	fixer_after_timer = max(fixer_after_timer - delta, 0.0)
	fixer_block_hit_timer = max(fixer_block_hit_timer - delta, 0.0)

	var on_floor := is_on_floor()
	if on_floor and not fixer_was_on_floor and not is_attacking and not is_dashing:
		fixer_landing_timer = 0.16
	fixer_was_on_floor = on_floor

	var state := get_fixer_state(on_floor)
	if state != fixer_state:
		# Remember the little "after" poses when an action ends
		if fixer_state == "block":
			fixer_after_kind = "unblock"
			fixer_after_timer = 0.1
		elif fixer_state == "parry":
			fixer_after_kind = "parry_end"
			fixer_after_timer = 0.16
		elif fixer_state == "dash":
			fixer_after_kind = "dash_brake"
			fixer_after_timer = 0.14
		fixer_state = state
		fixer_state_time = 0.0
	else:
		fixer_state_time += delta
	var t := fixer_state_time

	match state:
		"death":
			show_fixer_frame("death", frame_by_time(t, 8, 11.0, false))
		"staggered":
			# frame 1 when it hits, then 2-6 wobbling
			if t < 0.18:
				show_fixer_frame("staggered", 0)
			else:
				show_fixer_frame("staggered", 1 + int((t - 0.18) * 6.0) % 5)
		"hit":
			show_fixer_frame("hit", min(int(t * 14.0), 2))
		"parry":
			show_fixer_frame("parry", 1 + min(int(t / 0.2 * 3.0), 2))       # frames 2-4 in the parry window
		"block":
			if fixer_block_hit_timer > 0:
				show_fixer_frame("block", 2)                                  # spark: a hit was blocked
			elif t < 0.07:
				show_fixer_frame("block", 0)                                  # raising the sword
			else:
				show_fixer_frame("block", 1)                                  # holding the guard
		"aura":
			show_fixer_frame("aura", int(t * 12.0) % 8)
		"onrush":
			match onrush_phase:
				OnrushPhase.DRIFT:
					show_fixer_frame("onrush", min(int(t * 8.0), 1))          # run-up, frames 1-2
				OnrushPhase.STRIKE:
					show_fixer_frame("onrush", 2 + int(t * 10.0) % 2)         # the charge, frames 3-4
				_:
					show_fixer_frame("onrush", 4 + min(int(t * 12.0), 3))     # impact and brake, frames 5-8
		"attack":
			show_fixer_frame("attack", attack_frame(6, [1, 3, 5]))
		"up_attack":
			show_fixer_frame("up_attack", attack_frame(10, [1, 4, 9]))
		"air_attack":
			show_fixer_frame("air_attack", attack_frame(10, [1, 4, 6]))
		"dash_attack":
			show_fixer_frame("dash", attack_frame(8, [0, 4, 7]))
		"dash":
			show_fixer_frame("dash_move", 1 + min(int(t * 22.0), 3))         # frames 2-5
		"hidden":
			# Crouches (1-2), covers (3, eyes shut), then now and then peeks (4-5) and keeps watch (6)
			if t < 0.21:
				show_fixer_frame("hide", int(t / 0.07))
			else:
				var cycle = fmod(t - 0.21, 3.2)
				if cycle < 1.4:
					show_fixer_frame("hide", 2)
				elif cycle < 1.55:
					show_fixer_frame("hide", 3)
				elif cycle < 1.7:
					show_fixer_frame("hide", 4)
				else:
					show_fixer_frame("hide", 5)
		"climb":
			# Seen from behind; the frame follows how far she has climbed (stops when she stops)
			show_fixer_frame("climb", int(abs(global_position.y) / 5.0) % 9)
		"air":
			if velocity.y < -120.0:
				show_fixer_frame("jump", 1 + min(int(t * 14.0), 2))          # take-off, frames 2-4
			elif velocity.y < 60.0:
				show_fixer_frame("jump", 4 + int(t * 8.0) % 2)               # top of the jump, frames 5-6
			else:
				show_fixer_frame("fall", min(int(t * 9.0), 2))               # falling, holds frame 3
		_:
			# On the ground and free: short "after" poses first, then run or idle
			if fixer_landing_timer > 0:
				show_fixer_frame("jump", 8 if fixer_landing_timer > 0.08 else 9)
			elif fixer_after_timer > 0 and idle_grace_timer <= 0:
				match fixer_after_kind:
					"unblock":
						show_fixer_frame("block", 3)
					"parry_end":
						show_fixer_frame("parry", 4 if fixer_after_timer > 0.08 else 5)
					_:
						show_fixer_frame("dash_move", 5 + min(int((0.14 - fixer_after_timer) * 21.0), 2))
			elif idle_grace_timer > 0 and is_limping:
				show_fixer_frame("limp", int(t * 9.0) % 12)
			elif idle_grace_timer > 0:
				show_fixer_frame("run", int(t * 13.0) % 8)
			elif is_limping:
				show_fixer_frame("hurt_idle", int(t * 5.0) % 8)     # standing still but still hurt: panting
			else:
				show_fixer_frame("idle", int(t * 6.0) % 6)


func get_fixer_state(on_floor: bool) -> String:
	if is_dying:
		return "death"
	if is_staggered:
		return "staggered"
	if is_hurt:
		return "hit"
	if parry_pose_timer > 0:
		return "parry"
	if is_blocking:
		return "block"
	if is_focusing:
		return "aura"
	if is_onrushing:
		return "onrush"
	if is_climbing:
		return "climb"
	if is_hidden:
		return "hidden"
	if is_attacking:
		if current_attack.get("damage_type", "slash") == "pierce":
			return "dash_attack"
		if current_attack.get("is_up_attack", false) and on_floor:
			return "up_attack"
		if not on_floor:
			return "air_attack"
		return "attack"
	if is_dashing:
		return "dash"
	if not on_floor:
		return "air"
	return "ground"


# Frame of an attack that follows the attack's own timer:
# keys = [first frame of the swing, first frame of the hit, last frame]. The hit frames line up
# with the moment the hitbox is active, so what you see is what hurts.
func attack_frame(frames: int, keys: Array) -> int:
	var start: float = current_attack.get("active_start", 0.08)
	var end: float = current_attack.get("active_end", 0.2)
	var duration: float = max(current_attack.get("duration", 0.3), end + 0.01)
	var t := attack_timer
	var a: float
	if t < start:
		a = lerp(float(keys[0]), float(keys[1]), t / max(start, 0.001))
	elif t < end:
		a = lerp(float(keys[1]), float(keys[1]) + 2.0, (t - start) / max(end - start, 0.001))
	else:
		a = lerp(float(keys[1]) + 2.0, float(keys[2]) + 0.99, (t - end) / max(duration - end, 0.001))
	return clamp(int(a), 0, frames - 1)


func frame_by_time(t: float, frames: int, fps: float, loop: bool) -> int:
	var step := int(t * fps)
	return step % frames if loop else min(step, frames - 1)


func show_fixer_frame(anim: String, index: int) -> void:
	var data: Dictionary = FIXER_ANIMS[anim]
	sprite.texture = data["texture"]
	sprite.hframes = data["frames"]
	sprite.frame = clamp(index, 0, data["frames"] - 1)
	# The sheets face right but the rest of the code expects art facing left (Visual flips it)
	sprite.flip_h = true
	sprite.scale = Vector2(1.0 / 3.0, 1.0 / 3.0)
	sprite.offset = Vector2(-(FIXER_FRAME_SIZE.x - 1.0 - FIXER_ANCHOR.x), -FIXER_ANCHOR.y)
	set_outline_width(4.0)    # dark outline, so she reads on any background
	sync_aura_sprite()


func set_outline_width(value: float) -> void:
	if sprite.material is ShaderMaterial:
		sprite.material.set_shader_parameter("width", value)


# Falls down and stays a moment before the fight restarts (called by the horde arena)
func play_death() -> void:
	if is_dying:
		return
	is_dying = true
	end_attack()
	if is_dashing:
		end_dash()
	await get_tree().create_timer(DEATH_ANIMATION_TIME).timeout


func count_frames(prefix: String) -> int:
	var poses: Dictionary = APPEARANCES[appearance]
	var count = 0
	while poses.has("%s_%d" % [prefix, count + 1]):
		count += 1
	return count


func has_frames(prefix: String) -> bool:
	return count_frames(prefix) > 0


# Every action but walking goes through these, so a level can leave her able to only walk
func action_just_pressed(action: String) -> bool:
	return not walk_only and Input.is_action_just_pressed(action)


func action_held(action: String) -> bool:
	return not walk_only and Input.is_action_pressed(action)
