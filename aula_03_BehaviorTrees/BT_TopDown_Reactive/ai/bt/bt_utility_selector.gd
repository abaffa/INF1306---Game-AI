class_name BTUtilitySelector
extends BTNode

var _running_child: BTNode = null

func reset(actor, bb) -> void:
	_running_child = null
	for c in get_children():
		if c is BTNode:
			c.reset(actor, bb)

@export var switch_margin := 0.08   # quão melhor precisa ser pra trocar
@export var min_lock_time := 0.15   # tempo mínimo preso no ramo atual

var _lock_t := 0.0

func tick(actor, bb, dt) -> int:
	_lock_t = maxf(0.0, _lock_t - dt)

	# calcula melhor
	var best_child: BTNode = null
	var best_score := -INF
	bb.debug_score.clear()

	for c in get_children():
		var child := c as BTNode
		if child == null: continue
		var score := 0.0
		if child.has_method("get_score"):
			score = float(child.call("get_score", actor, bb))
		bb.debug_score[child.name] = score
		if score > best_score:
			best_score = score
			best_child = child

	if best_child == null or best_score <= 0.0:
		if _running_child != null:
			_running_child.reset(actor, bb)
			_running_child = null
		bb.debug_state = "Utility -> none"
		return Status.FAILURE

	# score atual (se houver)
	var cur_score := -INF
	if _running_child != null:
		cur_score = float(bb.debug_score.get(_running_child.name, -INF))

	var should_switch := false
	if _running_child == null:
		should_switch = true
	elif best_child != _running_child and _lock_t <= 0.0:
		# troca só se o melhor for claramente melhor
		should_switch = (best_score >= cur_score + switch_margin)

	if should_switch:
		if _running_child != null and _running_child != best_child:
			_running_child.reset(actor, bb)
		_running_child = best_child
		_lock_t = min_lock_time

	bb.debug_state = "Utility -> %s (%.3f)" % [_running_child.name, float(bb.debug_score[_running_child.name])]
	var res := _running_child.tick(actor, bb, dt)
	if res != Status.RUNNING:
		_running_child = null
	return res


'''
func tick(actor, bb, dt) -> int:
	if _running_child != null:
		var s := _running_child.tick(actor, bb, dt)
		if s != Status.RUNNING:
			_running_child = null
		return s

	var best_child: BTNode = null
	var best_score := -INF

	bb.debug_score.clear()

	for c in get_children():
		var child := c as BTNode
		if child == null:
			continue

		var score := 0.0
		if child.has_method("get_score"):
			score = float(child.call("get_score", actor, bb))
		bb.debug_score[child.name] = score

		if score > best_score:
			best_score = score
			best_child = child
		print(c.name)
	if best_child == null or best_score <= 0.0:
		bb.debug_state = "Utility -> none"
		return Status.FAILURE

	bb.debug_state = "Utility -> %s (%.3f)" % [best_child.name, best_score]
	var res := best_child.tick(actor, bb, dt)
	if res == Status.RUNNING:
		_running_child = best_child
	return res
'''
