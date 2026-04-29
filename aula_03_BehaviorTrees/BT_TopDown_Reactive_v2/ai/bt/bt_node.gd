class_name BTNode
extends Node

enum Status { SUCCESS, FAILURE, RUNNING }

func tick(actor: Node, bb: Blackboard2D, dt: float) -> int:
	return Status.FAILURE

func reset(actor: Node, bb: Blackboard2D) -> void:
	pass
