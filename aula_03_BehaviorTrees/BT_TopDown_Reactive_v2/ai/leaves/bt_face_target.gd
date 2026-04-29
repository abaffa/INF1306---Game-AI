class_name BTFaceTarget
extends BTNode

@export var turn_speed := 20.0 # bigger = snappier

func tick(actor, bb, dt) -> int:
	if not is_instance_valid(bb.target):
		return Status.FAILURE
	# For top-down, we store aim_dir on actor if it has it
	if actor.has_method("set_aim_dir"):
		var dir :Vector2= (bb.target.global_position - actor.global_position)
		if dir.length() > 0.001:
			actor.call("set_aim_dir", dir.normalized())
		return Status.SUCCESS
	return Status.SUCCESS
