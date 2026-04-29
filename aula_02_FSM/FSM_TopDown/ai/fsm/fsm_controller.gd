extends Node
class_name FSMController

enum State { PATROL, CHASE, ATTACK, INVESTIGATE, FLEE }
@export var state: State = State.PATROL

# --- anti ping-pong ---
@export var min_state_time := 0.35

@export var atk_enter := 110.0
@export var atk_exit  := 140.0

@export var threat_enter := 0.55
@export var threat_exit  := 0.45
@export var stam_enter := 0.25
@export var stam_exit  := 0.35

@export var sus_investigate := 0.35
@export var memory_seconds := 2.0

# --- refs ---
@onready var nav_path: NodePath = NodePath("/root/Main/NPC/NavigationAgent2D")
@onready var patrol_points_path: NodePath = NodePath("/root/Main/PatrolPoints")
@export var bullet_scene: PackedScene

# --- context / blackboard ---
var target: Node2D = null
var seeing_now := false

var has_last_seen := false
var last_seen_pos := Vector2.ZERO
var last_seen_dir := Vector2.RIGHT
var last_seen_time := -INF

var suspicion := 0.0
var threat := 0.0
var stamina := 1.0

# --- timers ---
var t_in_state := 0.0
var _shoot_cd := 0.0


@onready var points_path := NodePath("/root/Main/PatrolPoints")
@export var arrive_distance := 10.0
@export var wait_at_point := 0.25

var _idx := 0
var _waiting := false
var _wait_t := 0.0


func _physics_process(dt: float) -> void:
	t_in_state += dt
	_shoot_cd = max(0.0, _shoot_cd - dt)

	_update_target()
	_update_perception(dt)  # LOS + last_seen + suspicion
	_update_signals(dt)     # threat/stamina (coloque seu modelo real)

	var desired := _decide_next_state()
	_try_switch(desired)

	_tick_state(dt)

# ---------------------------
# Perception / Memory / Suspicion
# ---------------------------
func _update_target() -> void:
	if target == null or not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player")

func _update_perception(dt: float) -> void:
	seeing_now = false
	if target == null:
		return

	var actor := get_parent() as Node2D
	var from := actor.global_position
	var to := target.global_position
	var v := to - from

	# range gate
	if v.length() <= 420.0:
		# LOS raycast (mask 1) — ajuste se precisar
		var space := actor.get_world_2d().direct_space_state
		var q := PhysicsRayQueryParameters2D.create(from, to, 1)
		q.exclude = [actor]
		var hit := space.intersect_ray(q)
		seeing_now = hit.is_empty() or hit.get("collider", null) == target

	if seeing_now:
		has_last_seen = true
		last_seen_pos = to
		if v.length() > 0.001:
			last_seen_dir = v.normalized()
		last_seen_time = Time.get_ticks_msec() / 1000.0

	# memory expire
	var now := Time.get_ticks_msec() / 1000.0
	if has_last_seen and (now - last_seen_time) > memory_seconds:
		has_last_seen = false

	# suspicion dynamics: rise when seeing, decay w/ half-life
	if seeing_now:
		suspicion = clamp(suspicion + 1.6 * dt, 0.0, 1.0)
	else:
		var half_life := 1.2
		var k :float = log(2.0) / max(0.001, half_life)
		suspicion = clamp(suspicion * exp(-k * dt), 0.0, 1.0)

func _update_signals(_dt: float) -> void:
	# Exemplo: threat sobe quando perto; stamina fixa (troque pelo seu modelo)
	if target:
		var actor := get_parent() as Node2D
		var d := actor.global_position.distance_to(target.global_position)
		threat = clamp(1.0 - (d / 260.0), 0.0, 1.0)
	else:
		threat = 0.0
	stamina = 0.8

# ---------------------------
# Decision (flat FSM)
# ---------------------------
func _decide_next_state() -> State:
	var has_t := target != null and is_instance_valid(target)
	if not has_t:
		return State.PATROL

	var now := Time.get_ticks_msec() / 1000.0
	var mem := has_last_seen and (now - last_seen_time) <= memory_seconds

	var actor := get_parent() as Node2D
	var dist := actor.global_position.distance_to(target.global_position)

	# 1) FLEE (global highest priority) with hysteresis
	var threat_hi := (threat >= threat_enter) if state != State.FLEE else (threat >= threat_exit)
	var stam_low  := (stamina <= stam_enter) if state != State.FLEE else (stamina <= stam_exit)
	
	var in_atk := (dist <= atk_enter) if state != State.ATTACK else (dist <= atk_exit)
	_print_debug(mem, in_atk)
	if threat_hi or stam_low:
		return State.FLEE

	# 2) ATTACK with hysteresis
	#var in_atk := (dist <= atk_enter) if state != State.ATTACK else (dist <= atk_exit)
	if (seeing_now or mem) and in_atk:
		return State.ATTACK

	# 3) CHASE if seeing/memory/suspicion strong
	if seeing_now or mem or suspicion >= 0.5:
		return State.CHASE

	# 4) INVESTIGATE (lost LOS but memory fresh and suspicion)
	if mem and (not seeing_now) and suspicion >= sus_investigate:
		return State.INVESTIGATE

	return State.PATROL

func _try_switch(desired: State) -> void:
	if desired == state:
		return
	if t_in_state < min_state_time:
		return
	_on_exit(state)
	state = desired
	t_in_state = 0.0
	_on_enter(state)

func _on_enter(_s: State) -> void:
	# opcional: reset timers/anim
	pass

func _on_exit(_s: State) -> void:
	# opcional
	pass

func _print_debug(mem:bool, in_atk:bool):
	
	var threat_hi := (threat >= threat_enter) if state != State.FLEE else (threat >= threat_exit)
	var stam_low  := (stamina <= stam_enter) if state != State.FLEE else (stamina <= stam_exit)	
	
	var label :Label= get_node_or_null(NodePath("/root/Main/UI/DebugLabel"))
	if label != null:
		label.text = State.keys()[state]
		label.text +=  "\nmem: " + str(mem)
		label.text +=  "\nthread_hi: " + str(threat_hi)
		label.text +=  "\nstam_low: " + str(stam_low)
		label.text +=  "\nin_atk: " + str(in_atk)
		label.text +=  "\nseeing_now: " + str(seeing_now)
		label.text +=  "\nsuspicious: " + str(suspicion)


# ---------------------------
# Actions per state (simple)
# ---------------------------
func _tick_state(dt: float) -> void:
				
	match state:
		State.PATROL:
			_tick_patrol(dt)
		State.CHASE:
			_tick_chase(dt)
		State.ATTACK:
			_tick_attack(dt)
		State.INVESTIGATE:
			_tick_investigate(dt)
		State.FLEE:
			_tick_flee(dt)

func _nav() -> NavigationAgent2D:
	return get_node_or_null(nav_path) as NavigationAgent2D

func _body() -> CharacterBody2D:
	return get_parent() as CharacterBody2D

func _tick_patrol(_dt: float) -> void:
	# Simplão: fica parado se não quiser implementar patrol aqui
	var body := _body()
	var nav := _nav()
	if body and nav:

		var pts := body.get_node_or_null(points_path)
		if pts == null or pts.get_child_count() == 0:
			return

		if _waiting:
			_wait_t -= _dt
			body.velocity = Vector2.ZERO
			body.move_and_slide()
			if _wait_t <= 0.0:
				_waiting = false
			return

		var pnode := pts.get_child(_idx) as Node2D
		if pnode == null:
			return

		nav.target_position = pnode.global_position
		if body.global_position.distance_to(nav.target_position) <= arrive_distance:
			_idx = (_idx + 1) % pts.get_child_count()
			_waiting = true
			_wait_t = wait_at_point
			return

		var next_pos := nav.get_next_path_position()
		var dir := (next_pos - body.global_position)
		if dir.length() > 0.001:
			dir = dir.normalized()
		
		_move_nav(body, nav, 150.0)


func _tick_chase(_dt: float) -> void:
	var body := _body()
	var nav := _nav()
	if body == null or nav == null:
		return
	if has_last_seen:
		nav.target_position = last_seen_pos
		_move_nav(body, nav, 150.0)

func _tick_attack(_dt: float) -> void:
	var body := _body()
	if body == null or target == null:
		return

	# face target (opcional)
	var dir := (target.global_position - body.global_position)
	if dir.length() > 0.001:
		# se quiser, guarde aim_dir no NPC
		pass

	# stop moving
	body.velocity = Vector2.ZERO
	body.move_and_slide()

	# shoot burst / cooldown simples
	if _shoot_cd <= 0.0 and bullet_scene != null:
		_shoot_burst(body, target, 3, 8.0, 420.0)
		_shoot_cd = 0.5

func _tick_investigate(_dt: float) -> void:
	# versão simples: vai até last_seen_pos e espera
	var body := _body()
	var nav := _nav()
	if body == null or nav == null:
		return
	if has_last_seen:
		nav.target_position = last_seen_pos
		_move_nav(body, nav, 125.0)

func _tick_flee(_dt: float) -> void:
	var body := _body()
	var nav := _nav()
	if body == null or nav == null or target == null:
		return

	var away := (body.global_position - target.global_position)
	if away.length() < 0.001:
		away = Vector2.RIGHT
	away = away.normalized()

	nav.target_position = body.global_position + away * 320.0
	_move_nav(body, nav, 190.0)

func _move_nav(body: CharacterBody2D, nav: NavigationAgent2D, speed: float) -> void:
	var next_pos := nav.get_next_path_position()
	var dir := (next_pos - body.global_position)
	if dir.length() > 0.001:
		dir = dir.normalized()
	body.velocity = dir * speed
	body.move_and_slide()

func _shoot_burst(body: Node2D, tgt: Node2D, count: int, spread_deg: float, speed: float) -> void:
	var base := (tgt.global_position - body.global_position)
	if base.length() < 0.001:
		base = Vector2.RIGHT
	base = base.normalized()

	for i in range(count):
		var ang := deg_to_rad(randf_range(-spread_deg, spread_deg))
		var d := base.rotated(ang)
		var b := bullet_scene.instantiate()
		b.global_position = body.global_position + d * 18.0
		if b.has_method("setup"):
			b.call("setup", d, speed, body)
		get_tree().current_scene.add_child(b)
