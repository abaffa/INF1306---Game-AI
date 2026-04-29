class_name BTSucceeder
extends BTNode

@export var child: BTNode

func tick(actor, bb, dt) -> int:
	for child in get_children():
		if child is BTNode:
			if child != null:
				var s :int = child.tick(actor, bb, dt)
				if s == Status.FAILURE:
					return Status.SUCCESS
	return Status.SUCCESS
