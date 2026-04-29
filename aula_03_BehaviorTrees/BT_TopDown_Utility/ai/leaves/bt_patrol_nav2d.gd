class_name BTPatrolNav2D
extends BTNode

@onready var points_path := NodePath("/root/Main/PatrolPoints")
@onready var agent_path := NodePath("/root/Main/NPC/NavigationAgent2D")
@export var speed := 90.0
@export var arrive_distance := 10.0
@export var wait_at_point := 0.25

var _idx := 0
var _waiting := false
var _wait_t := 0.0

func reset(actor, bb) -> void:
	_idx = 0
	_waiting = false
	_wait_t = 0.0

func tick(actor, bb, dt) -> int:
	var body := actor as CharacterBody2D
	if body == null:
		return Status.FAILURE

	var nav := body.get_node_or_null(agent_path) as NavigationAgent2D
	if nav == null:		
		return Status.FAILURE

	var pts := body.get_node_or_null(points_path)
	if pts == null or pts.get_child_count() == 0:
		return Status.FAILURE

	if _waiting:
		_wait_t -= dt
		body.velocity = Vector2.ZERO
		body.move_and_slide()
		if _wait_t <= 0.0:
			_waiting = false
		return Status.RUNNING

	var pnode := pts.get_child(_idx) as Node2D
	if pnode == null:
		return Status.FAILURE

	nav.target_position = pnode.global_position
	if body.global_position.distance_to(nav.target_position) <= arrive_distance:
		_idx = (_idx + 1) % pts.get_child_count()
		_waiting = true
		_wait_t = wait_at_point
		return Status.RUNNING

	var next_pos := nav.get_next_path_position()
	var dir := (next_pos - body.global_position)
	if dir.length() > 0.001:
		dir = dir.normalized()

	body.velocity = dir * speed
	body.move_and_slide()
	return Status.RUNNING
