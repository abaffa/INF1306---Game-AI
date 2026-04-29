class_name GoapGoal
extends RefCounted

var name: String = ""
var priority_callback: Callable = Callable()
var target_callback: Callable = Callable()

func _init(config: Dictionary = {}) -> void:
	name = str(config.get("name", ""))
	priority_callback = config.get("weighting", Callable())
	target_callback = config.get("target_state", Callable())

func get_priority(worldstate: Dictionary) -> float:
	if priority_callback.is_valid():
		return float(priority_callback.call(worldstate))
	return 0.0

func is_satisfied(worldstate: Dictionary) -> bool:
	if target_callback.is_valid():
		return bool(target_callback.call(worldstate))
	return false
