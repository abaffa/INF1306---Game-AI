class_name BTSucceeder
extends BTNode

func tick(actor, bb, dt) -> int:
	for child in get_children():
		if child is BTNode:
			child.tick(actor, bb, dt)
	return Status.SUCCESS
