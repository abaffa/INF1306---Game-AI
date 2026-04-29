class_name BTTargetInRange
extends BTNode

@export var range := 90

func tick(actor, bb, dt) -> int:
	if not is_instance_valid(bb.target):
		return Status.FAILURE
	return Status.SUCCESS if actor.global_position.distance_to(bb.target.global_position) <= range else Status.FAILURE
