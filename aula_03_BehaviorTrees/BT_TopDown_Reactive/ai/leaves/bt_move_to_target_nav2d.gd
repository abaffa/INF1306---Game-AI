class_name BTMoveToTargetNav2D
extends BTNode

@export var speed := 140.0
@export var arrive_distance := 14.0
@onready var agent_path := NodePath("/root/Main/NPC/NavigationAgent2D")

func tick(actor, bb, dt) -> int:
	var body := actor as CharacterBody2D
	if body == null:
		return Status.FAILURE

	var nav := body.get_node_or_null(agent_path) as NavigationAgent2D
	if nav == null:
		return Status.FAILURE

	if not is_instance_valid(bb.target):
		body.velocity = Vector2.ZERO
		body.move_and_slide()
		return Status.FAILURE

	nav.target_position = bb.target.global_position

	if body.global_position.distance_to(nav.target_position) <= arrive_distance:
		body.velocity = Vector2.ZERO
		body.move_and_slide()
		return Status.SUCCESS

	var next_pos := nav.get_next_path_position()
	var dir := (next_pos - body.global_position)
	if dir.length() > 0.001:
		dir = dir.normalized()

	body.velocity = dir * speed
	body.move_and_slide()
	return Status.RUNNING
