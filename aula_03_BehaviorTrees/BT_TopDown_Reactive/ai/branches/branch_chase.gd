class_name BranchChase
extends BTNode

@export var chase_range := 420.0

func get_score(actor: Node, bb: Blackboard2D) -> float:
	if not is_instance_valid(bb.target):
		return 0.0

	var d :float= actor.global_position.distance_to(bb.target.global_position)
	if d > chase_range:
		return 0.0

	# Chase more when threat/anger are higher and target is not yet in attack range.
	var proximity :float= 1.0 - clamp(d / chase_range, 0.0, 1.0)
	var s :float= proximity * (0.4 + 0.6 * bb.anger) * (0.6 + 0.4 * (1.0 - bb.threat))
	#print("Anger: ", bb.anger, " thread: ", bb.threat)
	return clamp(s,0,0.5)
	
func see_target(actor: Node, bb: Blackboard2D) -> bool:
	if not is_instance_valid(bb.target):
		bb.debug_state += "see_[no_target]\n"
		return false

	var d :float= actor.global_position.distance_to(bb.target.global_position)
	if d > chase_range:
		bb.debug_state += "see_target: false\n"
		return false

	# Chase more when threat/anger are higher and target is not yet in attack range.
	#var proximity :float= 1.0 - clamp(d / chase_range, 0.0, 1.0)
	bb.debug_state += "see_target: true\n"
	return true

func tick(actor, bb, dt) -> int:

	if not see_target(actor, bb):
		return Status.FAILURE
		
	for c in get_children():
		var child := c as BTNode
		if child == null: continue
		var r := child.tick(actor, bb, dt)
		if r != Status.SUCCESS:
			return r
	return Status.SUCCESS
