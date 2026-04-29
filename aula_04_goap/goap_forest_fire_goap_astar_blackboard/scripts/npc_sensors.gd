extends Node

const ARRIVAL_RADIUS := 12.0
const FLEE_ENTER_RADIUS := 70.0
const FLEE_EXIT_RADIUS := 115.0
const FLEE_MIN_TIME := 0.9

var agent: CharacterBody2D = null
var blackboard: Node = null
var afraid := false
var flee_mode := false
var flee_timer := 0.0

func configure(agent_node: CharacterBody2D, world_blackboard: Node) -> void:
	agent = agent_node
	blackboard = world_blackboard
	reset()

func reset() -> void:
	afraid = false
	flee_mode = false
	flee_timer = 0.0

func update(delta: float) -> Dictionary:
	if blackboard != null:
		blackboard.sync()
	var state := compose_state()
	if bool(state.get("bear_visible", false)):
		afraid = true
	_update_flee_state(delta, state)
	state["afraid"] = afraid
	state["flee_mode"] = flee_mode
	state["safe"] = agent.is_safe()
	return state

func compose_state() -> Dictionary:
	var s :Dictionary= {} if blackboard == null else blackboard.get_state_snapshot()
	s["wood_level"] = agent.carried_wood
	s["has_wood"] = agent.carried_wood > 0
	s["carried_full"] = agent.carried_wood >= agent.max_carried_wood
	s["carried_empty"] = agent.carried_wood <= 0
	s["location"] = agent.current_location
	s["at_fire"] = agent.current_location == "fire"
	s["at_cabin"] = agent.current_location == "cabin"
	s["at_tree1"] = agent.current_location == "tree1"
	s["at_tree2"] = agent.current_location == "tree2"
	s["at_tree3"] = agent.current_location == "tree3"
	s["safe"] = agent.is_safe()
	s["bear_visible"] = bool(s.get("bear_visible", false)) or _can_see_bear()
	s["bear_near"] = bool(s.get("bear_near", false)) or _is_bear_too_close()
	s["afraid"] = afraid
	s["flee_mode"] = flee_mode
	return s

func _can_see_bear() -> bool:
	var bear = agent.get_bear_ref()
	if bear == null:
		return false
	return agent.global_position.distance_to(bear.global_position) <= agent.vision_radius and not agent.is_safe()

func _is_bear_too_close() -> bool:
	var bear = agent.get_bear_ref()
	if bear == null:
		return false
	if not _can_see_bear():
		return false
	return agent.global_position.distance_to(bear.global_position) <= FLEE_ENTER_RADIUS

func _update_flee_state(delta: float, state: Dictionary) -> void:
	var bear = agent.get_bear_ref()
	if bear == null:
		flee_mode = false
		flee_timer = 0.0
		return

	var d := agent.global_position.distance_to(bear.global_position)
	if not flee_mode:
		if bool(state.get("bear_visible", false)) and d <= FLEE_ENTER_RADIUS:
			flee_mode = true
			flee_timer = FLEE_MIN_TIME
			agent.last_flee_position = agent.global_position
			agent.flee_side_sign = -1.0 if randf() < 0.5 else 1.0
	else:
		flee_timer = max(0.0, flee_timer - delta)
		var safe_in_cabin :bool = agent.is_safe()
		var far_enough := d >= FLEE_EXIT_RADIUS
		var still_visible := bool(state.get("bear_visible", false))
		if safe_in_cabin:
			flee_mode = false
			flee_timer = 0.0
		elif flee_timer <= 0.0 and (far_enough or not still_visible):
			flee_mode = false
