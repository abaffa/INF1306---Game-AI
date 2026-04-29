class_name GoapAction
extends RefCounted

var owner: Node = null
var name: String = ""
var data: Dictionary = {}
var cost_callback: Callable = Callable()
var effect_callback: Callable = Callable()
var precondition_callback: Callable = Callable()

func _init(config: Dictionary = {}) -> void:
	owner = config.get("owner", null)
	name = str(config.get("name", ""))
	data = config.get("data", {}).duplicate(true)
	cost_callback = config.get("cost", Callable())
	effect_callback = config.get("effect", Callable())
	precondition_callback = config.get("precondition", Callable())

func is_achievable(worldstate: Dictionary, agent_state: Dictionary = {}) -> bool:
	if precondition_callback.is_valid():
		return bool(precondition_callback.call(worldstate, agent_state, data))
	return true

func get_cost(worldstate: Dictionary, agent_state: Dictionary = {}) -> float:
	if cost_callback.is_valid():
		return float(cost_callback.call(worldstate, agent_state, data))
	return 1.0

func simulate(worldstate: Dictionary, agent_state: Dictionary = {}) -> Dictionary:
	var next_state: Dictionary = worldstate.duplicate(true)
	if effect_callback.is_valid():
		effect_callback.call(next_state, agent_state, data)
	return next_state
