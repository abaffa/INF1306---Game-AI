extends RefCounted
class_name HFSMStateBase

func enter(ctx: HFSMContext) -> void:
	pass

func exit(ctx: HFSMContext) -> void:
	pass

func tick(ctx: HFSMContext, dt: float) -> void:
	pass
