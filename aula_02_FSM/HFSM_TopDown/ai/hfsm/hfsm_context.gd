extends RefCounted
class_name HFSMContext

# --- refs (injetadas pelo controller) ---
var actor: CharacterBody2D
var nav: NavigationAgent2D
var patrol_points: Node2D
var bullet_scene: PackedScene
var debug_label: Label

# --- target / percepção ---
var target: Node2D = null
var seeing_now: bool = false

var has_last_seen: bool = false
var last_seen_pos: Vector2 = Vector2.ZERO
var last_seen_dir: Vector2 = Vector2.RIGHT
var last_seen_time: float = -INF

# sinais contínuos
var suspicion: float = 0.0
var threat: float = 0.0
var stamina: float = 1.0

# --- thresholds (copiados do seu script) ---
var min_state_time: float = 0.35

var atk_enter: float = 110.0
var atk_exit: float  = 140.0

var threat_enter: float = 0.55
var threat_exit: float  = 0.45
var stam_enter: float = 0.25
var stam_exit: float  = 0.35

var sus_investigate: float = 0.35
var memory_seconds: float = 2.0

# --- timers ---
var t_in_state: float = 0.0
var shoot_cd: float = 0.0

# --- config de percepção (iguais aos seus valores) ---
var vision_range: float = 420.0
var los_mask: int = 1

# Suspicion dynamics
var suspicion_rise_per_sec: float = 1.6
var suspicion_half_life: float = 1.2

# --- HFSM tracking ---
var now: float = 0.0
var macro_state: int = 0
var sub_state: int = 0

# debug helper
func dbg(msg: String) -> void:
	if debug_label:
		debug_label.text = msg
