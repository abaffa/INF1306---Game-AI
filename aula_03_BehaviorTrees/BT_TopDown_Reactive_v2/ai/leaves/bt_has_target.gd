class_name BTHasTarget
extends BTNode

func tick(actor, bb, dt) -> int:
	return Status.SUCCESS if is_instance_valid(bb.target) else Status.FAILURE
