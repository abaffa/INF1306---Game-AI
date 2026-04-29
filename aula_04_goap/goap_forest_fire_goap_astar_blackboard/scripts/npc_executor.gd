extends Node

const ARRIVAL_RADIUS := 12.0
const ACTION_DURATION := 0.55
const FLEE_SPEED_MULT := 1.35
const FLEE_CABIN_WEIGHT := 0.90
const FLEE_AWAY_WEIGHT := 1.40
const FLEE_SIDE_WEIGHT := 0.55
const STUCK_EPS := 3.0
const STUCK_TIME := 0.45

var agent: CharacterBody2D = null
var blackboard: Node = null
var current_plan: Array = []
var current_action_name := "Nenhuma"
var action_timer := 0.0

func configure(agent_node: CharacterBody2D, world_blackboard: Node) -> void:
	agent = agent_node
	blackboard = world_blackboard
	reset()

func reset() -> void:
	current_plan.clear()
	current_action_name = "Nenhuma"
	action_timer = 0.0

func set_plan(plan: Array) -> void:
	current_plan = plan.duplicate(true)
	current_action_name = "Nenhuma" if current_plan.is_empty() else str(current_plan[0].get("name", "Nenhuma"))
	action_timer = 0.0

func clear_plan() -> void:
	reset()

func step(delta: float, sensed_state: Dictionary) -> bool:
	if current_plan.is_empty():
		current_action_name = "Nenhuma"
		agent.velocity = Vector2.ZERO
		agent.move_and_slide()
		return true

	var step_data: Dictionary = current_plan[0]
	current_action_name = str(step_data.get("name", "Nenhuma"))
	if str(step_data.get("type", "")) == "move":
		var location := str(step_data.get("location", ""))
		var target: Vector2 = blackboard.get_point(location)
		agent.move_to(target)
		if agent.global_position.distance_to(target) <= ARRIVAL_RADIUS:
			agent.global_position = target
			agent.update_current_location()
			current_plan.pop_front()
			action_timer = 0.0
			return current_plan.is_empty()
		return false

	if not action_preconditions_met(sensed_state, step_data):
		clear_plan()
		return true

	agent.velocity = Vector2.ZERO
	agent.move_and_slide()
	action_timer += delta
	if action_timer >= float(step_data.get("duration", ACTION_DURATION)):
		action_timer = 0.0
		execute_action(step_data, sensed_state)
		current_plan.pop_front()
		return current_plan.is_empty()
	return false

func action_preconditions_met(state: Dictionary, action: Dictionary) -> bool:
	if str(action.get("type", "")) == "move":
		var location := str(action.get("location", ""))
		if location.begins_with("tree") and not bool(state.get("%s_has_wood" % location, false)):
			return false
		return true
	match str(action.get("kind", "")):
		"feed":
			return bool(state.get("at_fire", false)) and bool(state.get("has_wood", false))
		"calm":
			return bool(state.get("at_cabin", false))
		"gather":
			var tree_name := str(action.get("tree", ""))
			return str(state.get("location", "")) == tree_name and bool(state.get("%s_has_wood" % tree_name, false)) and int(state.get("wood_level", 0)) < agent.max_carried_wood
	return true

func execute_action(action: Dictionary, sensed_state: Dictionary) -> void:
	match str(action.get("kind", "")):
		"feed":
			agent.feed_fire()
		"calm":
			if not bool(sensed_state.get("bear_visible", false)):
				agent.sensors.afraid = false
		"gather":
			if bool(sensed_state.get("bear_visible", false)) or bool(sensed_state.get("bear_near", false)):
				agent.sensors.afraid = true
				clear_plan()
				return
			var amount := int(action.get("amount", 5))
			agent.gather_from_tree(str(action.get("tree", "")), amount)

func flee_from_bear(delta: float) -> void:
	var bear = agent.get_bear_ref()
	if bear == null:
		agent.velocity = Vector2.ZERO
		agent.move_and_slide()
		return

	var cabin_pos: Vector2 = blackboard.get_point("cabin")
	var fire_pos: Vector2 = blackboard.get_point("fire")
	var to_bear :Vector2= bear.global_position - agent.global_position
	var away_dir := (-to_bear).normalized()
	var to_cabin := cabin_pos - agent.global_position
	var cabin_dir := to_cabin.normalized() if to_cabin.length() > 0.001 else Vector2.ZERO
	var side_dir :Vector2= away_dir.orthogonal() * agent.flee_side_sign

	var cabin_alignment := 0.0
	if cabin_dir != Vector2.ZERO:
		cabin_alignment = cabin_dir.dot(to_bear.normalized())
	var cabin_weight := FLEE_CABIN_WEIGHT
	if cabin_alignment > 0.45:
		cabin_weight *= 0.25

	var fire_bonus := Vector2.ZERO
	if agent.world_ref.has_method("is_fire_lit") and agent.world_ref.is_fire_lit():
		var to_fire := fire_pos - agent.global_position
		if to_fire.length() > 0.001:
			fire_bonus = to_fire.normalized() * 0.18

	var desired := away_dir * FLEE_AWAY_WEIGHT + cabin_dir * cabin_weight + side_dir * FLEE_SIDE_WEIGHT + fire_bonus
	if desired.length() < 0.001:
		desired = away_dir
	else:
		desired = desired.normalized()

	if agent.global_position.distance_to(agent.last_flee_position) < STUCK_EPS:
		agent.stuck_timer += delta
	else:
		agent.stuck_timer = 0.0
		agent.last_flee_position = agent.global_position

	if agent.stuck_timer >= STUCK_TIME:
		agent.stuck_timer = 0.0
		agent.flee_side_sign *= -1.0

	agent.velocity = desired * agent.SPEED * FLEE_SPEED_MULT
	agent.move_and_slide()
	if agent.global_position.distance_to(cabin_pos) <= ARRIVAL_RADIUS * 1.2:
		agent.global_position = cabin_pos
		agent.update_current_location()
		agent.sensors.flee_mode = false
		agent.sensors.flee_timer = 0.0
		agent.velocity = Vector2.ZERO
