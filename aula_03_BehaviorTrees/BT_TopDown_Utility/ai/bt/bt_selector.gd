class_name BTSelector
extends BTNode

var _i := 0

func reset(actor, bb) -> void:
	_i = 0
	for c in get_children():
		if c is BTNode:
			c.reset(actor, bb)

func tick(actor, bb, dt) -> int:
	while _i < get_child_count():
		var child := get_child(_i) as BTNode
		var s := child.tick(actor, bb, dt)
		if s == Status.RUNNING:
			return Status.RUNNING
		if s == Status.SUCCESS:
			_i = 0
			return Status.SUCCESS
		_i += 1
	_i = 0
	return Status.FAILURE
