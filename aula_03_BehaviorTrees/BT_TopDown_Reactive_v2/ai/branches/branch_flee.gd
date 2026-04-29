class_name BranchFlee
extends BTNode

@export_range(0.0, 1.0, 0.01) var threat_threshold := 0.75
@export var flee_when_stamina_below := 0.25

func get_score(actor: Node, bb: Blackboard2D) -> float:
	if not is_instance_valid(bb.target):
		return 0.0

	# flee if threat high OR stamina low
	var threat_term :float = clamp((bb.threat - threat_threshold) / max(0.001, 1.0 - threat_threshold), 0.0, 1.0)
	var stamina_term :float = clamp((flee_when_stamina_below - bb.stamina) / max(0.001, flee_when_stamina_below), 0.0, 1.0)

	# if neither triggers, score 0
	var s :float = max(threat_term, stamina_term)
	#s *= (1.0 - 0.7 * bb.anger)
	return s

func tick(actor, bb, dt) -> int:
	# mini-sequence
	for c in get_children():
		var child := c as BTNode
		if child == null: continue
		var r := child.tick(actor, bb, dt)
		if r != Status.SUCCESS:
			return r
	return Status.SUCCESS
