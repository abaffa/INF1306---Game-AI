extends Node
class_name HFSMController

const T := preload("res://ai/hfsm/hfsm_types.gd")
const Guard := preload("res://ai/hfsm/hfsm_guard.gd")


const StateBase := preload("res://ai/hfsm/states/state_base.gd")
const IdlePatrol := preload("res://ai/hfsm/states/idle_patrol.gd")
const EngageChase := preload("res://ai/hfsm/states/engage_chase.gd")
const EngageAttack := preload("res://ai/hfsm/states/engage_attack.gd")
const SearchInvestigate := preload("res://ai/hfsm/states/search_investigate.gd")
const SurvivalFlee := preload("res://ai/hfsm/states/survival_flee.gd")

@export var bullet_scene: PackedScene

# baseado no seu setup (mas recomendo paths relativos)
@export var nav_path: NodePath = NodePath("../NavigationAgent2D")
@export var patrol_points_path: NodePath = NodePath("/root/Main/PatrolPoints")
@export var debug_label_path: NodePath = NodePath("/root/Main/UI/DebugLabel")

# thresholds (copiados do seu script; você pode editar no inspector)
@export var min_state_time := 0.35
@export var atk_enter := 110.0
@export var atk_exit  := 140.0
@export var threat_enter := 0.55
@export var threat_exit  := 0.45
@export var stam_enter := 0.25
@export var stam_exit  := 0.35
@export var sus_investigate := 0.35
@export var memory_seconds := 2.0

# perception config
@export var vision_range := 420.0
@export var los_mask := 1
@export var suspicion_rise_per_sec := 1.6
@export var suspicion_half_life := 1.2

var ctx := HFSMContext.new()

var _current: HFSMStateBase
var _idle_patrol := IdlePatrol.new()
var _engage_chase := EngageChase.new()
var _engage_attack := EngageAttack.new()
var _search_investigate := SearchInvestigate.new()
var _survival_flee := SurvivalFlee.new()

func _ready() -> void:
	# wire ctx refs
	ctx.actor = get_parent() as CharacterBody2D
	ctx.nav = get_node_or_null(nav_path) as NavigationAgent2D
	ctx.patrol_points = get_node_or_null(patrol_points_path) as Node2D
	ctx.debug_label = get_node_or_null(debug_label_path) as Label
	ctx.bullet_scene = bullet_scene

	# copy thresholds
	ctx.min_state_time = min_state_time
	ctx.atk_enter = atk_enter
	ctx.atk_exit = atk_exit
	ctx.threat_enter = threat_enter
	ctx.threat_exit = threat_exit
	ctx.stam_enter = stam_enter
	ctx.stam_exit = stam_exit
	ctx.sus_investigate = sus_investigate
	ctx.memory_seconds = memory_seconds

	ctx.vision_range = vision_range
	ctx.los_mask = los_mask
	ctx.suspicion_rise_per_sec = suspicion_rise_per_sec
	ctx.suspicion_half_life = suspicion_half_life

	# initial HFSM state
	_set_state(T.Macro.IDLE, T.IdleSub.PATROL, _idle_patrol)

func _physics_process(dt: float) -> void:
	ctx.now = Guard.now_sec()
	ctx.t_in_state += dt
	ctx.shoot_cd = max(0.0, ctx.shoot_cd - dt)

	_update_target()
	_update_perception(dt)
	_update_signals(dt)

	var desired_macro := _decide_macro()
	var desired_sub := _decide_sub(desired_macro)

	_try_switch(desired_macro, desired_sub)

	# tick
	if _current:
		_current.tick(ctx, dt)

	_print_debug(desired_macro, desired_sub)

# ---------------------------
# Perception / Memory / Suspicion (igual ao seu)
# ---------------------------
func _update_target() -> void:
	if ctx.target == null or not is_instance_valid(ctx.target):
		ctx.target = get_tree().get_first_node_in_group("player")

func _update_perception(dt: float) -> void:
	ctx.seeing_now = false
	if ctx.target == null or ctx.actor == null:
		return

	var from := ctx.actor.global_position
	var to := ctx.target.global_position
	var v := to - from

	if v.length() <= ctx.vision_range:
		var space := ctx.actor.get_world_2d().direct_space_state
		var q := PhysicsRayQueryParameters2D.create(from, to, ctx.los_mask)
		q.exclude = [ctx.actor]
		var hit := space.intersect_ray(q)
		ctx.seeing_now = hit.is_empty() or hit.get("collider", null) == ctx.target

	if ctx.seeing_now:
		ctx.has_last_seen = true
		ctx.last_seen_pos = to
		if v.length() > 0.001:
			ctx.last_seen_dir = v.normalized()
		ctx.last_seen_time = ctx.now

	# memory expire
	if ctx.has_last_seen and (ctx.now - ctx.last_seen_time) > ctx.memory_seconds:
		ctx.has_last_seen = false

	# suspicion dynamics (half-life exponencial como no seu)
	if ctx.seeing_now:
		ctx.suspicion = clamp(ctx.suspicion + ctx.suspicion_rise_per_sec * dt, 0.0, 1.0)
	else:
		var k :float= log(2.0) / max(0.001, ctx.suspicion_half_life)
		ctx.suspicion = clamp(ctx.suspicion * exp(-k * dt), 0.0, 1.0)

func _update_signals(_dt: float) -> void:
	# Mantém igual ao seu exemplo (troque depois por modelo real)
	if ctx.target and ctx.actor:
		var d := ctx.actor.global_position.distance_to(ctx.target.global_position)
		ctx.threat = clamp(1.0 - (d / 260.0), 0.0, 1.0)
	else:
		ctx.threat = 0.0
	ctx.stamina = 0.8

# ---------------------------
# HFSM decision
# ---------------------------
func _decide_macro() -> int:
	if not Guard.has_target(ctx):
		return T.Macro.IDLE

	# GLOBAL SAFETY: SURVIVAL tem prioridade
	var currently_fleeing := (ctx.macro_state == T.Macro.SURVIVAL)
	if Guard.should_flee(ctx, currently_fleeing):
		return T.Macro.SURVIVAL

	# ENGAGE se vê/mem/suspicion forte
	if Guard.should_engage(ctx):
		return T.Macro.ENGAGE

	# SEARCH se perdeu LOS mas tem memória e suspeita
	if Guard.should_investigate(ctx):
		return T.Macro.SEARCH

	return T.Macro.IDLE

func _decide_sub(macro: int) -> int:
	match macro:
		T.Macro.IDLE:
			return T.IdleSub.PATROL

		T.Macro.SURVIVAL:
			return T.SurvivalSub.FLEE

		T.Macro.SEARCH:
			return T.SearchSub.INVESTIGATE

		T.Macro.ENGAGE:
			var currently_attacking := (ctx.sub_state == T.EngageSub.ATTACK and ctx.macro_state == T.Macro.ENGAGE)
			if Guard.in_attack_range(ctx, currently_attacking) and (ctx.seeing_now or Guard.mem_valid(ctx)):
				return T.EngageSub.ATTACK
			return T.EngageSub.CHASE

	return 0

func _try_switch(macro: int, sub: int) -> void:
	# se não mudou nada, nada a fazer
	if macro == ctx.macro_state and sub == ctx.sub_state:
		return

	# regra acadêmica: safety pode interromper (ignore min_state_time)
	var is_safety := (macro == T.Macro.SURVIVAL)
	if not is_safety and ctx.t_in_state < ctx.min_state_time:
		return

	# escolher estado concreto
	var next_state: HFSMStateBase = null
	if macro == T.Macro.IDLE and sub == T.IdleSub.PATROL:
		next_state = _idle_patrol
	elif macro == T.Macro.ENGAGE and sub == T.EngageSub.CHASE:
		next_state = _engage_chase
	elif macro == T.Macro.ENGAGE and sub == T.EngageSub.ATTACK:
		next_state = _engage_attack
	elif macro == T.Macro.SEARCH and sub == T.SearchSub.INVESTIGATE:
		next_state = _search_investigate
	elif macro == T.Macro.SURVIVAL and sub == T.SurvivalSub.FLEE:
		next_state = _survival_flee

	if next_state == null:
		return

	_set_state(macro, sub, next_state)

func _set_state(macro: int, sub: int, st: HFSMStateBase) -> void:
	if _current:
		_current.exit(ctx)

	ctx.macro_state = macro
	ctx.sub_state = sub
	ctx.t_in_state = 0.0

	_current = st
	_current.enter(ctx)

# ---------------------------
# Debug (similar ao seu)
# ---------------------------
func _print_debug(desired_macro: int, desired_sub: int) -> void:
	if ctx.debug_label == null:
		return

	var mem := Guard.mem_valid(ctx)
	var in_atk := Guard.in_attack_range(ctx, (ctx.macro_state == T.Macro.ENGAGE and ctx.sub_state == T.EngageSub.ATTACK))
	var threat_hi := Guard.should_flee(ctx, (ctx.macro_state == T.Macro.SURVIVAL))

	ctx.debug_label.text = "MACRO: %s\nSUB: %s" % [T.Macro.keys()[ctx.macro_state], _sub_name(ctx.macro_state, ctx.sub_state)]
	ctx.debug_label.text += "\nmem: %s" % str(mem)
	ctx.debug_label.text += "\nthreat/flee: %s" % str(threat_hi)
	ctx.debug_label.text += "\nin_atk: %s" % str(in_atk)
	ctx.debug_label.text += "\nseeing_now: %s" % str(ctx.seeing_now)
	ctx.debug_label.text += "\nsuspicion: %.3f" % ctx.suspicion

func _sub_name(macro: int, sub: int) -> String:
	match macro:
		T.Macro.IDLE:
			return T.IdleSub.keys()[sub]
		T.Macro.ENGAGE:
			return T.EngageSub.keys()[sub]
		T.Macro.SEARCH:
			return T.SearchSub.keys()[sub]
		T.Macro.SURVIVAL:
			return T.SurvivalSub.keys()[sub]
	return str(sub)
