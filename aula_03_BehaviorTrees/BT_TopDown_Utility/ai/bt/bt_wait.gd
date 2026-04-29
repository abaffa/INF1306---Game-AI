class_name BTWait
extends BTNode

@export var seconds := 0.3
var _t := 0.0
var _started := false

func reset(actor, bb) -> void:
	_t = 0.0
	_started = false

func tick(actor, bb, dt) -> int:
	if not _started:
		_started = true
		_t = seconds
	_t -= dt
	if _t <= 0.0:
		_started = false
		return Status.SUCCESS
	return Status.RUNNING
