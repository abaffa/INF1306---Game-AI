class_name BranchChase
extends BTNode

@export var chase_range := 520.0
@export var memory_weight := 0.65
@export var suspicion_weight := 0.35

func get_score(actor: Node, bb: Blackboard2D) -> float:
	if not is_instance_valid(bb.target):
		return 0.0

	var d :float = actor.global_position.distance_to(bb.target.global_position)
	if d > chase_range:
		return 0.0

	var proximity :float = 1.0 - clamp(d / chase_range, 0.0, 1.0)

	# If seeing now, chase stronger. If not, chase with memory (last seen) decaying over time.
	var see_term := 1.0 if bb.seeing_now else 0.0
	var mem_term := 0.0
	if bb.has_last_seen and not bb.seeing_now:
		var dt_seen := bb.now_time - bb.last_seen_time
		mem_term = clamp(1.0 - (dt_seen / max(0.001, bb.memory_seconds)), 0.0, 1.0)

	var sus :float = clamp(bb.suspicion, 0.0, 1.0)
	var intent :float = max(see_term, memory_weight * mem_term, suspicion_weight * sus)

	# Chase more when anger higher and threat not super high (if threat high, flee tends to win)
	var s :float= proximity * intent * (0.4 + 0.6 * bb.anger) * (0.8 - 0.5 * bb.threat)
	return max(0.0, s)

func tick(actor, bb, dt) -> int:
	for c in get_children():
		var child := c as BTNode
		if child == null: continue
		var r := child.tick(actor, bb, dt)
		if r != Status.SUCCESS:
			return r
	return Status.SUCCESS
