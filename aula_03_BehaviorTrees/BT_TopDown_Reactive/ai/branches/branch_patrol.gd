class_name BranchPatrol
extends BTNode

@export var base_score := 0.08

func get_score(actor: Node, bb: Blackboard2D) -> float:
	# Patrol is the fallback
	return base_score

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
