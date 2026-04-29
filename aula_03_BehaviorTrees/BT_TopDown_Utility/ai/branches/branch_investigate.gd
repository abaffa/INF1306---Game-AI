class_name BranchInvestigate
extends BTNode

@export var min_time_since_seen := 0.25
@export var max_time_since_seen := 2.0

func get_score(actor: Node, bb: Blackboard2D) -> float:
	if not bb.has_last_seen:
		return 0.0
	if bb.seeing_now:
		return 0.0

	var dt := bb.now_time - bb.last_seen_time
	if dt < min_time_since_seen:
		return 0.0
	if dt > max_time_since_seen:
		return 0.0

	# prefer investigating soon after losing sight
	var freshness :float = 1.0 - clamp(dt / max(0.001, max_time_since_seen), 0.0, 1.0)

	# suspicion strongly modulates investigate (keeps searching if still "hot")
	var sus :float = clamp(bb.suspicion, 0.0, 1.0)

	var s :float = freshness * (0.4 + 0.6 * sus) * (0.7 + 0.3 * bb.anger)
	return s

func tick(actor, bb, dt) -> int:
	for c in get_children():
		var child := c as BTNode
		if child == null: continue
		var r := child.tick(actor, bb, dt)
		if r != Status.SUCCESS and r != Status.RUNNING:
			return r
		if r == Status.RUNNING:
			return Status.RUNNING
	return Status.SUCCESS
