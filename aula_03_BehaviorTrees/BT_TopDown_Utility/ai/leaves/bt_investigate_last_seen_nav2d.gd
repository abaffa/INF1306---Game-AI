class_name BTInvestigateLastSeenNav2D
extends BTNode

@export var agent_path := NodePath("NavigationAgent2D")
@export var speed := 120.0
@export var arrive_distance := 16.0

@export var radius := 120.0
@export var points := 4
@export var dwell_time := 0.25

var _stage := 0
var _t := 0.0
var _goal := Vector2.ZERO
var _has_goal := false

func reset(actor, bb) -> void:
	_stage = 0
	_t = 0.0
	_has_goal = false

func _pick_goal(bb: Blackboard2D) -> Vector2:
	# deterministic-ish pattern: rotate around last_seen_pos
	var angle :float = float(_stage) / max(1.0, float(points)) * TAU
	var offset :Vector2 = Vector2(cos(angle), sin(angle)) * radius
	# add tiny jitter
	offset += Vector2(randf_range(-12, 12), randf_range(-12, 12))
	return bb.last_seen_pos + offset

func tick(actor, bb, dt) -> int:
	var body := actor as CharacterBody2D
	if body == null:
		return Status.FAILURE

	var nav := body.get_node_or_null(agent_path) as NavigationAgent2D
	if nav == null:
		return Status.FAILURE

	# if saw target again, stop investigating
	if bb.seeing_now:
		reset(actor, bb)
		return Status.SUCCESS

	if not bb.has_last_seen:
		return Status.FAILURE

	if _stage >= points:
		reset(actor, bb)
		return Status.SUCCESS

	if not _has_goal:
		_goal = _pick_goal(bb)
		_has_goal = true
		_t = 0.0

	nav.target_position = _goal

	# reached this investigate point -> dwell a bit then advance stage
	if body.global_position.distance_to(_goal) <= arrive_distance:
		body.velocity = Vector2.ZERO
		body.move_and_slide()
		_t += dt
		if _t >= dwell_time:
			_stage += 1
			_has_goal = false
		return Status.RUNNING

	var next_pos := nav.get_next_path_position()
	var dir := (next_pos - body.global_position)
	if dir.length() > 0.001:
		dir = dir.normalized()

	body.velocity = dir * speed
	body.move_and_slide()
	return Status.RUNNING
