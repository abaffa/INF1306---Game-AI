class_name Blackboard2D
extends Node2D

# --- target & perception memory ---
@export var target: Node2D
@export var seeing_now: bool = false

@export var last_seen_pos: Vector2 = Vector2.ZERO
@export var last_seen_dir: Vector2 = Vector2.RIGHT  # direction from actor -> target at last sight
@export var has_last_seen: bool = false
@export var last_seen_time: float = -INF
@export var memory_seconds: float = 2.0

# --- suspicion meter (0..1) ---
@export_range(0.0, 1.0, 0.01) var suspicion: float = 0.0
@export var suspicion_rise_per_sec: float = 1.6    # when seeing target
@export var suspicion_half_life: float = 1.2       # seconds, when not seeing

# --- utility signals (0..1) ---
@export_range(0.0, 1.0, 0.01) var threat: float = 0.0
@export_range(0.0, 1.0, 0.01) var stamina: float = 1.0
@export_range(0.0, 1.0, 0.01) var anger: float = 0.0

# --- time ---
@export var now_time: float = 0.0

# --- debug ---
@export var debug_state: String = ""
@export var debug_score: Dictionary = {}
