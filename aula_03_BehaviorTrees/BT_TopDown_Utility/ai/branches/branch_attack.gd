class_name BranchAttack
extends BTNode

@export var attack_range := 110.0
@export_range(0.0, 1.0, 0.01) var min_stamina := 0.15
@export var require_seen := true

func get_score(actor: Node, bb: Blackboard2D) -> float:
	if not is_instance_valid(bb.target):
		return 0.0
	if bb.stamina < min_stamina:
		return 0.0
	if require_seen and not bb.has_last_seen:
		return 0.0

	var d :float= actor.global_position.distance_to(bb.target.global_position)
	if d > attack_range:
		return 0.0

	var proximity :float = 1.0 - clamp(d / attack_range, 0.0, 1.0)
	var s :float= proximity * (0.6 + 0.4 * bb.stamina) * (0.6 + 0.4 * bb.anger)
	#dprint("stamina: ", bb.stamina, " anger: ", bb.anger)
	return s

func tick(actor, bb, dt) -> int:
	# mini-sequence
	for c in get_children():
		var child := c as BTNode
		if child == null: continue
		var r := child.tick(actor, bb, dt)
		if r != Status.SUCCESS:
			return r
	return Status.SUCCESS
