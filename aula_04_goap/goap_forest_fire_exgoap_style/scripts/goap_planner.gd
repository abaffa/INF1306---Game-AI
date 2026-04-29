extends Node

const MAX_EXPANSIONS := 256
const MAX_OPEN := 256
const MAX_PLAN_LENGTH := 10

var agent: CharacterBody2D = null
var blackboard: Node = null

func configure(agent_node: CharacterBody2D, world_blackboard: Node) -> void:
	agent = agent_node
	blackboard = world_blackboard

func plan(worldstate: Dictionary, goals: Array, actions: Array) -> Dictionary:
	var weighted_goals: Array = []
	for goal in goals:
		var weight :float = goal.get_priority(worldstate)
		if weight > 0.0:
			weighted_goals.append({"goal": goal, "weight": weight})

	weighted_goals.sort_custom(func(a, b): return float(a["weight"]) > float(b["weight"]))

	for entry in weighted_goals:
		var goal: GoapGoal = entry["goal"]
		var goal_plan := _plan_for_goal(worldstate, goal, actions)
		if not goal_plan.is_empty() or goal.is_satisfied(worldstate):
			return {"goal": goal, "plan": goal_plan, "weight": entry["weight"]}

	return {"goal": null, "plan": [], "weight": 0.0}

func _plan_for_goal(worldstate: Dictionary, goal: GoapGoal, actions: Array) -> Array:
	if goal.is_satisfied(worldstate):
		return []

	var start_key := _state_key(worldstate)
	var open: Array = [{
		"state": worldstate.duplicate(true),
		"plan": [],
		"g": 0.0,
		"h": _heuristic(worldstate, goal),
		"f": _heuristic(worldstate, goal),
		"key": start_key,
	}]
	var best_cost: Dictionary = {start_key: 0.0}
	var expansions := 0

	while not open.is_empty() and expansions < MAX_EXPANSIONS:
		open.sort_custom(func(a, b):
			var af := float(a["f"])
			var bf := float(b["f"])
			if is_equal_approx(af, bf):
				return int(a["plan"].size()) < int(b["plan"].size())
			return af < bf
		)
		var current: Dictionary = open.pop_front()
		var current_state: Dictionary = current["state"]
		var current_plan: Array = current["plan"]
		var current_g := float(current["g"])
		var current_key := str(current["key"])

		if best_cost.has(current_key) and current_g > float(best_cost[current_key]) + 0.0001:
			continue

		if goal.is_satisfied(current_state):
			return current_plan

		if current_plan.size() >= MAX_PLAN_LENGTH:
			continue

		expansions += 1

		for action in actions:
			if not action.is_achievable(current_state):
				continue

			var next_state: Dictionary = action.simulate(current_state)
			var next_key := _state_key(next_state)
			if next_key == current_key:
				continue

			var step_cost :float = max(0.001, action.get_cost(current_state))
			var next_g := current_g + step_cost
			if best_cost.has(next_key) and next_g >= float(best_cost[next_key]) - 0.0001:
				continue

			best_cost[next_key] = next_g
			var next_plan := current_plan.duplicate(false)
			next_plan.append(action)
			var next_h := _heuristic(next_state, goal)
			open.append({
				"state": next_state,
				"plan": next_plan,
				"g": next_g,
				"h": next_h,
				"f": next_g + next_h,
				"key": next_key,
			})

		if open.size() > MAX_OPEN:
			open.sort_custom(func(a, b): return float(a["f"]) < float(b["f"]))
			open.resize(MAX_OPEN)

	return []

func _heuristic(worldstate: Dictionary, goal: GoapGoal) -> float:
	var goal_name := goal.name
	match goal_name:
		"survive":
			return 0.0 if bool(worldstate.get("safe", false)) else 1.5
		"ignite_fire", "maintain_fire":
			var h := 0.0
			if not bool(worldstate.get("has_wood", false)):
				h += 2.0
			if not bool(worldstate.get("at_fire", false)):
				h += blackboard.get_move_cost(str(worldstate.get("location", "nowhere")), "fire", agent.get_move_speed())
			if goal_name == "maintain_fire":
				var target_stock := int(worldstate.get("fire_low_threshold", 35)) + 1
				var current_stock := int(worldstate.get("firewood_stock", 0))
				if current_stock < target_stock:
					h += float(target_stock - current_stock) / 10.0
			return h
		"collect_firewood":
			var target := int(worldstate.get("desired_wood_target", 5))
			var missing :int = max(0, target - int(worldstate.get("wood_level", 0)))
			var nearest := INF
			for loc in ["tree1", "tree2", "tree3"]:
				if bool(worldstate.get("%s_has_wood" % loc, false)):
					nearest = min(nearest, blackboard.get_move_cost(str(worldstate.get("location", "nowhere")), loc, agent.get_move_speed()))
			if nearest == INF:
				nearest = 4.0
			return nearest + float(missing) / 5.0
		"calm_down":
			return 0.0 if not bool(worldstate.get("afraid", false)) else blackboard.get_move_cost(str(worldstate.get("location", "nowhere")), "cabin", agent.get_move_speed())
		"stay_by_fire":
			return 0.0 if bool(worldstate.get("at_fire", false)) else blackboard.get_move_cost(str(worldstate.get("location", "nowhere")), "fire", agent.get_move_speed())
	return 0.0

func _state_key(state: Dictionary) -> String:
	var keys := state.keys()
	keys.sort()
	var parts: Array[String] = []
	for key in keys:
		match key:
			"npc_position", "bear_position", "bear_visible", "bear_near", "bear_chasing":
				continue
		parts.append("%s=%s" % [str(key), str(state[key])])
	return "|".join(parts)
