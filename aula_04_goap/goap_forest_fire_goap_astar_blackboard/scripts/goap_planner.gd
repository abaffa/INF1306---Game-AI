extends Node

const ACTION_DURATION := 0.55
const GATHER_BATCH := 5
const MAX_SEARCH_ITERS := 256
const MAX_SEARCH_DEPTH := 16

var agent: CharacterBody2D = null
var blackboard: Node = null

func configure(agent_node: CharacterBody2D, world_blackboard: Node) -> void:
	agent = agent_node
	blackboard = world_blackboard

func make_plan(initial_state: Dictionary) -> Dictionary:
	var goal := _select_goal(initial_state)
	var plan := _astar(initial_state, goal)
	return {"goal": goal, "plan": plan}

func _select_goal(state: Dictionary) -> Dictionary:
	var fire_stock := int(state.get("firewood_stock", 0))
	var desired_amount := _target_wood_for_fire_stock(fire_stock)
	var current_amount := int(state.get("wood_level", 0))
	var fire_empty := bool(state.get("fire_empty", false))

	if bool(state.get("bear_visible", false)) or bool(state.get("bear_near", false)):
		return {"name": "Sobreviver", "kind": "safe"}

	if fire_empty:
		if current_amount > 0:
			return {"name": "Acender Fogueira", "kind": "feed"}
		if bool(state.get("tree_available", false)):
			return {"name": "Buscar Lenha para Acender", "kind": "wood", "target_wood": max(GATHER_BATCH, desired_amount)}
		return {"name": "Ir para a Fogueira", "kind": "stay_fire"}

	if bool(state.get("fire_low", false)):
		if current_amount >= desired_amount:
			return {"name": "Alimentar Fogueira", "kind": "feed"}
		if bool(state.get("tree_available", false)):
			return {"name": "Buscar Lenha", "kind": "wood", "target_wood": desired_amount}

	if bool(state.get("afraid", false)):
		return {"name": "Recuperar Calma", "kind": "calm"}

	return {"name": "Esperar Perto do Fogo", "kind": "stay_fire"}

func _target_wood_for_fire_stock(fire_stock: int) -> int:
	if fire_stock <= 10:
		return 25
	if fire_stock <= 20:
		return 20
	if fire_stock <= 30:
		return 15
	if fire_stock <= 40:
		return 10
	return 5

func _astar(initial_state: Dictionary, goal: Dictionary) -> Array:
	if _goal_satisfied(initial_state, goal):
		return []

	var open: Array = [{
		"state": initial_state,
		"plan": [],
		"g": 0.0,
		"f": _heuristic(initial_state, goal)
	}]
	var best_cost: Dictionary = {}
	var iterations := 0

	while not open.is_empty() and iterations < MAX_SEARCH_ITERS:
		iterations += 1
		open.sort_custom(func(a, b): return float(a["f"]) < float(b["f"]))
		var node: Dictionary = open.pop_front()
		var state: Dictionary = node["state"]
		var key := _state_key(state)
		var g := float(node["g"])

		if best_cost.has(key) and float(best_cost[key]) < g:
			continue
		best_cost[key] = g

		if _goal_satisfied(state, goal):
			return node["plan"]

		if node["plan"].size() >= MAX_SEARCH_DEPTH:
			continue

		for action in _applicable_actions(state, goal):
			var next_state := _simulate_action(state, action)
			var next_g := g + float(action.get("cost", 1.0))
			var next_key := _state_key(next_state)
			if best_cost.has(next_key) and float(best_cost[next_key]) <= next_g:
				continue
			var next_plan: Array = node["plan"].duplicate(true)
			next_plan.append(action)
			open.append({
				"state": next_state,
				"plan": next_plan,
				"g": next_g,
				"f": next_g + _heuristic(next_state, goal)
			})

	return []

func _heuristic(state: Dictionary, goal: Dictionary) -> float:
	match str(goal.get("kind", "")):
		"safe":
			return 0.0 if bool(state.get("safe", false)) else 1.0
		"feed":
			var h := 0.0
			if not bool(state.get("at_fire", false)):
				h += blackboard.get_move_cost(str(state.get("location", "nowhere")), "fire", agent.get_move_speed())
			if not bool(state.get("has_wood", false)):
				h += 2.0
			return h
		"wood":
			var target := int(goal.get("target_wood", GATHER_BATCH))
			var missing :int= max(0, target - int(state.get("wood_level", 0)))
			var gathers :float= ceil(float(missing) / float(GATHER_BATCH))
			var nearest := INF
			for loc in ["tree1", "tree2", "tree3"]:
				if bool(state.get("%s_has_wood" % loc, false)):
					nearest = min(nearest, blackboard.get_move_cost(str(state.get("location", "nowhere")), loc, agent.get_move_speed()))
			if nearest == INF:
				nearest = 4.0
			return float(gathers) + nearest
		"calm":
			return 0.0 if not bool(state.get("afraid", false)) else blackboard.get_move_cost(str(state.get("location", "nowhere")), "cabin", agent.get_move_speed()) + 1.0
		"stay_fire":
			return 0.0 if bool(state.get("at_fire", false)) else blackboard.get_move_cost(str(state.get("location", "nowhere")), "fire", agent.get_move_speed())
	return 0.0

func _goal_satisfied(state: Dictionary, goal: Dictionary) -> bool:
	match str(goal.get("kind", "")):
		"safe":
			return bool(state.get("safe", false))
		"feed":
			return not bool(state.get("fire_low", true))
		"wood":
			return int(state.get("wood_level", 0)) >= int(goal.get("target_wood", GATHER_BATCH))
		"calm":
			return not bool(state.get("afraid", false))
		"stay_fire":
			return bool(state.get("at_fire", false))
	return false

func _applicable_actions(state: Dictionary, goal: Dictionary) -> Array:
	var result: Array = []
	var goal_kind := str(goal.get("kind", ""))

	for location in ["cabin", "fire", "tree1", "tree2", "tree3"]:
		if str(state.get("location", "")) == location:
			continue
		if location.begins_with("tree") and not bool(state.get("%s_has_wood" % location, false)):
			continue
		result.append({
			"id": "go_%s" % location,
			"name": "Ir para %s" % agent.pretty_location(location),
			"type": "move",
			"location": location,
			"cost": blackboard.get_move_cost(str(state.get("location", "nowhere")), location, agent.get_move_speed())
		})

	for tree_name in ["tree1", "tree2", "tree3"]:
		if str(state.get("location", "")) == tree_name and bool(state.get("%s_has_wood" % tree_name, false)) and int(state.get("wood_level", 0)) < agent.max_carried_wood:
			var missing :int = agent.max_carried_wood - int(state.get("wood_level", 0))
			var amount :int = min(GATHER_BATCH, missing)
			result.append({
				"id": "gather_%s" % tree_name,
				"name": "Coletar lenha em %s" % agent.pretty_location(tree_name),
				"type": "act",
				"kind": "gather",
				"tree": tree_name,
				"amount": amount,
				"duration": ACTION_DURATION,
				"cost": 1.0,
			})

	if bool(state.get("at_fire", false)) and bool(state.get("has_wood", false)):
		result.append({
			"id": "feed_fire",
			"name": "Alimentar fogueira",
			"type": "act",
			"kind": "feed",
			"duration": ACTION_DURATION,
			"cost": 1.0,
		})

	if bool(state.get("at_cabin", false)) and bool(state.get("afraid", false)):
		result.append({
			"id": "wait_cabin",
			"name": "Esperar na cabana",
			"type": "act",
			"kind": "calm",
			"duration": 1.0,
			"cost": 1.0,
		})

	match goal_kind:
		"safe":
			return result.filter(func(a): return str(a.get("location", "")) == "cabin" or str(a.get("id", "")) == "wait_cabin")
		"feed":
			return result.filter(func(a):
				var id := str(a.get("id", ""))
				return id.begins_with("go_fire") or id == "feed_fire" or id.begins_with("go_tree") or id.begins_with("gather_tree")
			)
		"wood":
			return result.filter(func(a):
				var id := str(a.get("id", ""))
				return id.begins_with("go_tree") or id.begins_with("gather_tree")
			)
		"calm":
			return result.filter(func(a): return str(a.get("location", "")) == "cabin" or str(a.get("id", "")) == "wait_cabin")
		"stay_fire":
			return result.filter(func(a): return str(a.get("location", "")) == "fire")
	return result

func _simulate_action(state: Dictionary, action: Dictionary) -> Dictionary:
	var next_state: Dictionary = state.duplicate(true)
	if str(action.get("type", "")) == "move":
		var location := str(action.get("location", ""))
		next_state["location"] = location
		next_state["at_fire"] = location == "fire"
		next_state["at_cabin"] = location == "cabin"
		next_state["at_tree1"] = location == "tree1"
		next_state["at_tree2"] = location == "tree2"
		next_state["at_tree3"] = location == "tree3"
		next_state["safe"] = location == "cabin"
		return next_state

	match str(action.get("kind", "")):
		"feed":
			var feed_amount := int(next_state.get("wood_level", 0))
			var stock := int(next_state.get("firewood_stock", 0)) + feed_amount
			next_state["firewood_stock"] = stock
			next_state["wood_level"] = 0
			next_state["has_wood"] = false
			next_state["carried_empty"] = true
			next_state["carried_full"] = false
			next_state["fire_lit"] = stock > 0
			next_state["fire_low"] = stock <= int(next_state.get("fire_low_threshold", 35))
		"calm":
			next_state["afraid"] = false
			next_state["safe"] = true
		"gather":
			var tree_key := "%s_has_wood" % str(action.get("tree", ""))
			var tree_wood_key := "%s_wood_amount" % str(action.get("tree", ""))
			var take_amount := int(action.get("amount", GATHER_BATCH))
			var available := int(next_state.get(tree_wood_key, take_amount))
			available = max(0, available - take_amount)
			next_state[tree_wood_key] = available
			next_state[tree_key] = available >= GATHER_BATCH
			next_state["tree_available"] = bool(next_state.get("tree1_has_wood", false)) or bool(next_state.get("tree2_has_wood", false)) or bool(next_state.get("tree3_has_wood", false))
			next_state["wood_level"] = min(agent.max_carried_wood, int(next_state.get("wood_level", 0)) + take_amount)
			next_state["has_wood"] = int(next_state.get("wood_level", 0)) > 0
			next_state["carried_empty"] = int(next_state.get("wood_level", 0)) <= 0
			next_state["carried_full"] = int(next_state.get("wood_level", 0)) >= agent.max_carried_wood
	return next_state

func _state_key(state: Dictionary) -> String:
	return "%s|%d|%s|%s|%s|%s|%s|%s|%d|%d|%d" % [
		str(state.get("location", "nowhere")),
		int(state.get("wood_level", 0)),
		str(bool(state.get("fire_low", false))),
		str(bool(state.get("afraid", false))),
		str(bool(state.get("tree1_has_wood", false))),
		str(bool(state.get("tree2_has_wood", false))),
		str(bool(state.get("tree3_has_wood", false))),
		str(bool(state.get("safe", false))),
		int(state.get("tree1_wood_amount", 0) / 5),
		int(state.get("tree2_wood_amount", 0) / 5),
		int(state.get("tree3_wood_amount", 0) / 5),
	]
