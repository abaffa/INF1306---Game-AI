class_name BTCooldown
extends BTNode

@export var child: BTNode
@export var seconds := 0.6

var _t := 0.0
var _cooling := false

func reset(actor, bb) -> void:
	_t = 0.0
	_cooling = false
	if child: child.reset(actor, bb)

func tick(actor, bb, dt) -> int:
	if child == null:
		return Status.FAILURE

	if _cooling:
		_t -= dt
		if _t > 0.0:
			return Status.FAILURE
		_cooling = false

	var s := child.tick(actor, bb, dt)
	if s == Status.SUCCESS:
		_cooling = true
		_t = seconds
	return s
