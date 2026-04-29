class_name BTSetTargetFromGroup
extends BTNode

@export var group_name := "player"

func tick(actor, bb, dt) -> int:
	var t :Node= actor.get_tree().get_first_node_in_group(group_name)
	if t == null:
		bb.target = null
		return Status.FAILURE
	bb.target = t
	return Status.SUCCESS
