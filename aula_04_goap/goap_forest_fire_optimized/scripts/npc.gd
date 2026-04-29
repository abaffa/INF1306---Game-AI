extends CharacterBody2D

const SPEED := 120.0
const ACTION_DURATION := 0.55
const ARRIVAL_RADIUS := 12.0

const FLEE_SPEED_MULT := 1.35
const FLEE_ENTER_RADIUS := 70.0
const FLEE_EXIT_RADIUS := 115.0
const FLEE_MIN_TIME := 0.9
const FLEE_CABIN_WEIGHT := 0.90
const FLEE_AWAY_WEIGHT := 1.40
const FLEE_SIDE_WEIGHT := 0.55
const STUCK_EPS := 3.0
const STUCK_TIME := 0.45
const MAX_PLAN_ITERS := 128
const MAX_PLAN_DEPTH := 12

var flee_mode := false
var flee_timer := 0.0
var stuck_timer := 0.0
var last_flee_position := Vector2.ZERO
var flee_side_sign := 1.0

var world_ref = null

var afraid := false
var carried_wood := 0
var max_carried_wood := 25
var current_goal := "Manter Fogo"
var current_action_name := "Nenhuma"
var current_location := "nowhere"
var current_plan: Array = []
var replan_requested := true
var action_timer := 0.0
var target_position := Vector2.ZERO
var vision_radius: float = 170.0

var move_targets := {
	"fire": Vector2.ZERO,
	"cabin": Vector2.ZERO,
	"tree1": Vector2.ZERO,
	"tree2": Vector2.ZERO,
	"tree3": Vector2.ZERO,
}

func _ready() -> void:
	target_position = global_position

func configure(world_node) -> void:
	world_ref = world_node
	_refresh_action_targets()
	reset_npc()

func reset_npc() -> void:
	afraid = false
	carried_wood = 0
	current_goal = "Manter Fogo"
	current_action_name = "Nenhuma"
	current_location = "nowhere"
	current_plan.clear()
	replan_requested = true
	action_timer = 0.0
	flee_mode = false
	flee_timer = 0.0
	stuck_timer = 0.0
	if world_ref != null:
		global_position = world_ref.get_point("fire") + Vector2(60, 0)
		target_position = global_position
	_refresh_action_targets()

func request_replan() -> void:
	replan_requested = true

func get_debug_state() -> Dictionary:
	var plan_names: Array[String] = []
	for step in current_plan:
		plan_names.append(str(step.get("name", "?")))
	return {
		"goal": current_goal,
		"current_action": current_action_name,
		"plan": " -> ".join(plan_names) if plan_names.size() > 0 else "(vazio)",
		"afraid": "SIM" if afraid else "NÃO",
		"location": current_location,
	}

func _physics_process(delta: float) -> void:
	if world_ref == null:
		return

	_update_current_location()
	queue_redraw()

	var live_state := _compose_state()
	if live_state.get("bear_visible", false):
		afraid = true

	_update_flee_state(delta)
	if flee_mode:
		afraid = true
		current_goal = "Fugir"
		current_action_name = "Flee"
		current_plan.clear()
		action_timer = 0.0
		_flee_from_bear(delta)
		return

	if replan_requested or current_plan.is_empty():
		_make_plan()

	if current_plan.is_empty():
		current_action_name = "Nenhuma"
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var step: Dictionary = current_plan[0]
	current_action_name = str(step.get("name", "Nenhuma"))

	if step.get("type", "") == "move":
		var location := str(step.get("location", ""))
		var target: Vector2 = move_targets.get(location, global_position)
		_move_to(target)

		if global_position.distance_to(target) <= ARRIVAL_RADIUS:
			global_position = target
			_update_current_location()
			current_plan.pop_front()
			action_timer = 0.0
	else:
		velocity = Vector2.ZERO
		move_and_slide()

		var now_state := _compose_state()
		if not _action_preconditions_met(now_state, step):
			action_timer = 0.0
			current_plan.clear()
			replan_requested = true
			return

		action_timer += delta
		if action_timer >= float(step.get("duration", ACTION_DURATION)):
			action_timer = 0.0
			_execute_action(step)
			current_plan.pop_front()
			replan_requested = true

func _move_to(target: Vector2) -> void:
	target_position = target
	var dir := target - global_position
	if dir.length() <= 1.0:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var desired := dir.normalized()
	var bear = _get_bear_ref()
	if bear != null and _can_see_bear():
		var from_bear :Vector2 = global_position - bear.global_position
		var d :float = max(1.0, from_bear.length())
		if d < vision_radius:
			var avoid :Vector2 = from_bear.normalized() * clamp((vision_radius - d) / vision_radius, 0.0, 1.0)
			desired = (desired + avoid * 0.85).normalized()

	velocity = desired * SPEED
	move_and_slide()

func _flee_from_bear(delta: float) -> void:
	var bear: CharacterBody2D = _get_bear_ref()
	if bear == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var cabin_pos: Vector2 = move_targets["cabin"]
	var fire_pos: Vector2 = move_targets["fire"]

	var to_bear := bear.global_position - global_position
	var dist_to_bear :float= max(0.001, to_bear.length())
	var away_dir := (-to_bear).normalized()

	var to_cabin := cabin_pos - global_position
	var cabin_dir := to_cabin.normalized() if to_cabin.length() > 0.001 else Vector2.ZERO
	var side_dir := away_dir.orthogonal() * flee_side_sign

	var cabin_alignment := 0.0
	if cabin_dir != Vector2.ZERO:
		cabin_alignment = cabin_dir.dot(to_bear.normalized())

	var cabin_weight := FLEE_CABIN_WEIGHT
	if cabin_alignment > 0.45:
		cabin_weight *= 0.25

	var fire_bonus := Vector2.ZERO
	if world_ref.has_method("is_fire_lit") and world_ref.is_fire_lit():
		var to_fire := fire_pos - global_position
		if to_fire.length() > 0.001:
			fire_bonus = to_fire.normalized() * 0.18

	var desired := away_dir * FLEE_AWAY_WEIGHT
	desired += cabin_dir * cabin_weight
	desired += side_dir * FLEE_SIDE_WEIGHT
	desired += fire_bonus

	if desired.length() < 0.001:
		desired = away_dir
	else:
		desired = desired.normalized()

	if global_position.distance_to(last_flee_position) < STUCK_EPS:
		stuck_timer += delta
	else:
		stuck_timer = 0.0
		last_flee_position = global_position

	if stuck_timer >= STUCK_TIME:
		stuck_timer = 0.0
		flee_side_sign *= -1.0
		side_dir = away_dir.orthogonal() * flee_side_sign
		desired = away_dir * FLEE_AWAY_WEIGHT
		desired += cabin_dir * cabin_weight
		desired += side_dir * (FLEE_SIDE_WEIGHT * 1.4)
		desired += fire_bonus
		if desired.length() < 0.001:
			desired = away_dir
		else:
			desired = desired.normalized()

	velocity = desired * SPEED * FLEE_SPEED_MULT
	move_and_slide()

	if global_position.distance_to(cabin_pos) <= ARRIVAL_RADIUS * 1.2:
		global_position = cabin_pos
		_update_current_location()
		flee_mode = false
		flee_timer = 0.0
		velocity = Vector2.ZERO

func _get_bear_ref():
	if world_ref == null:
		return null
	if world_ref.has_node("Bear"):
		return world_ref.get_node("Bear")
	return null

func _is_bear_too_close() -> bool:
	var bear = _get_bear_ref()
	if bear == null:
		return false
	if not _can_see_bear():
		return false
	return global_position.distance_to(bear.global_position) <= FLEE_ENTER_RADIUS

func _update_flee_state(delta: float) -> void:
	var bear = _get_bear_ref()
	if bear == null:
		flee_mode = false
		flee_timer = 0.0
		return

	var d := global_position.distance_to(bear.global_position)
	if not flee_mode:
		if _can_see_bear() and d <= FLEE_ENTER_RADIUS:
			flee_mode = true
			flee_timer = FLEE_MIN_TIME
			last_flee_position = global_position
			flee_side_sign = -1.0 if randf() < 0.5 else 1.0
	else:
		flee_timer = max(0.0, flee_timer - delta)
		var safe_in_cabin := is_safe()
		var far_enough := d >= FLEE_EXIT_RADIUS
		var still_visible := _can_see_bear()
		if safe_in_cabin:
			flee_mode = false
			flee_timer = 0.0
		elif flee_timer <= 0.0 and (far_enough or not still_visible):
			flee_mode = false

func _can_see_bear() -> bool:
	var bear = _get_bear_ref()
	if bear == null:
		return false
	return global_position.distance_to(bear.global_position) <= vision_radius and not is_safe()

func _make_plan() -> void:
	replan_requested = false
	action_timer = 0.0
	_refresh_action_targets()

	var state := _compose_state()
	var selected_goal := _select_goal(state)
	current_goal = str(selected_goal.get("name", "Manter Fogo"))
	current_plan = _plan_for_goal(state, selected_goal)
	current_action_name = "Nenhuma" if current_plan.is_empty() else str(current_plan[0].get("name", "Nenhuma"))

func _compose_state() -> Dictionary:
	var s: Dictionary = {}
	if world_ref != null and world_ref.has_method("get_world_state"):
		s = world_ref.get_world_state().duplicate(true)

	s["afraid"] = afraid
	s["wood_level"] = carried_wood
	s["has_wood"] = carried_wood > 0
	s["carried_full"] = carried_wood >= max_carried_wood
	s["carried_empty"] = carried_wood <= 0
	s["location"] = current_location
	s["at_fire"] = current_location == "fire"
	s["at_cabin"] = current_location == "cabin"
	s["at_tree1"] = current_location == "tree1"
	s["at_tree2"] = current_location == "tree2"
	s["at_tree3"] = current_location == "tree3"
	s["safe"] = is_safe()
	s["bear_visible"] = bool(s.get("bear_visible", false)) or _can_see_bear()
	s["bear_near"] = bool(s.get("bear_near", false)) or _is_bear_too_close()
	return s

func _target_wood_for_fire_stock(fire_stock: int) -> int:
	if fire_stock <= 0:
		return 25
	if fire_stock <= 10:
		return 25
	if fire_stock <= 20:
		return 20
	if fire_stock <= 30:
		return 15
	if fire_stock <= 40:
		return 10
	return 5

func _select_goal(state: Dictionary) -> Dictionary:
	var fire_stock := int(state.get("firewood_stock", 0))
	var desired_amount := _target_wood_for_fire_stock(fire_stock)
	var current_amount := int(state.get("wood_level", 0))

	if state.get("bear_visible", false) or state.get("bear_near", false):
		return {"name": "Sobreviver", "kind": "safe"}

	if state.get("fire_low", false):
		if current_amount >= desired_amount:
			return {"name": "Alimentar Fogueira", "kind": "feed"}
		if state.get("tree_available", false):
			return {"name": "Buscar Lenha", "kind": "wood", "target_wood": desired_amount}

	if state.get("afraid", false):
		return {"name": "Recuperar Calma", "kind": "calm"}

	return {"name": "Esperar Perto do Fogo", "kind": "stay_fire"}

func _plan_for_goal(initial_state: Dictionary, goal: Dictionary) -> Array:
	if _goal_satisfied(initial_state, goal):
		return []

	var open: Array = [{"state": initial_state, "plan": [], "g": 0, "f": _heuristic(initial_state, goal)}]
	var best_cost := {}
	var iterations := 0

	while not open.is_empty() and iterations < MAX_PLAN_ITERS:
		iterations += 1
		open.sort_custom(func(a, b): return int(a["f"]) < int(b["f"]))
		var node: Dictionary = open.pop_front()
		var state: Dictionary = node["state"]
		var key := _state_key(state)
		var g := int(node["g"])

		if best_cost.has(key) and int(best_cost[key]) < g:
			continue
		best_cost[key] = g

		if _goal_satisfied(state, goal):
			return node["plan"]

		if node["plan"].size() >= MAX_PLAN_DEPTH:
			continue

		for action in _applicable_actions(state, goal):
			var next_state := _simulate_action(state, action)
			var next_g := g + int(action.get("cost", 1))
			var next_key := _state_key(next_state)
			if best_cost.has(next_key) and int(best_cost[next_key]) <= next_g:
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

func _heuristic(state: Dictionary, goal: Dictionary) -> int:
	var kind := str(goal.get("kind", ""))
	match kind:
		"safe":
			return 0 if bool(state.get("safe", false)) else 1
		"feed":
			var h := 0
			if not bool(state.get("at_fire", false)):
				h += 1
			if not bool(state.get("has_wood", false)):
				h += 2
			return h
		"wood":
			var target := int(goal.get("target_wood", 5))
			var missing :int = max(0, target - int(state.get("wood_level", 0)))
			var steps := int(ceil(float(missing) / 5.0))
			if state.get("location", "") == "nowhere":
				steps += 1
			return steps
		"calm":
			return 0 if not bool(state.get("afraid", false)) else 1
		"stay_fire":
			return 0 if bool(state.get("at_fire", false)) else 1
	return 0

func _goal_satisfied(state: Dictionary, goal: Dictionary) -> bool:
	match str(goal.get("kind", "")):
		"safe":
			return bool(state.get("safe", false))
		"feed":
			return not bool(state.get("fire_low", true))
		"wood":
			return int(state.get("wood_level", 0)) >= int(goal.get("target_wood", 5))
		"calm":
			return not bool(state.get("afraid", false))
		"stay_fire":
			return bool(state.get("at_fire", false))
	return false

func _applicable_actions(state: Dictionary, goal: Dictionary) -> Array:
	var result: Array = []
	var goal_kind := str(goal.get("kind", ""))
	var locations := ["cabin", "fire", "tree1", "tree2", "tree3"]

	for location in locations:
		if state.get("location", "") != location:
			if location.begins_with("tree"):
				if bool(state.get("%s_has_wood" % location, false)):
					result.append({
						"id": "go_%s" % location,
						"name": "Ir para %s" % _pretty_location(location),
						"type": "move",
						"cost": 2 if location.begins_with("tree") else 1,
						"location": location,
					})
			else:
				result.append({
					"id": "go_%s" % location,
					"name": "Ir para %s" % _pretty_location(location),
					"type": "move",
					"cost": 1,
					"location": location,
				})

	for tree_name in ["tree1", "tree2", "tree3"]:
		if state.get("location", "") == tree_name and bool(state.get("%s_has_wood" % tree_name, false)) and int(state.get("wood_level", 0)) < max_carried_wood:
			result.append({
				"id": "gather_%s" % tree_name,
				"name": "Coletar lenha em %s" % _pretty_location(tree_name),
				"type": "act",
				"cost": 1,
				"duration": ACTION_DURATION,
				"tree": tree_name,
			})

	if bool(state.get("at_fire", false)) and bool(state.get("has_wood", false)):
		result.append({
			"id": "feed_fire",
			"name": "Alimentar fogueira",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
		})

	if bool(state.get("at_cabin", false)) and bool(state.get("afraid", false)):
		result.append({
			"id": "wait_cabin",
			"name": "Esperar na cabana",
			"type": "act",
			"cost": 1,
			"duration": 1.0,
		})

	if goal_kind == "safe":
		result = result.filter(func(a): return str(a.get("location", "")) == "cabin" or str(a.get("id", "")) == "wait_cabin")
	elif goal_kind == "feed":
		result = result.filter(func(a):
			var id := str(a.get("id", ""))
			var loc := str(a.get("location", ""))
			return id.begins_with("go_fire") or id == "feed_fire" or id.begins_with("go_tree") or id.begins_with("gather_tree")
		)
	elif goal_kind == "wood":
		result = result.filter(func(a):
			var id := str(a.get("id", ""))
			return id.begins_with("go_tree") or id.begins_with("gather_tree")
		)
	elif goal_kind == "calm":
		result = result.filter(func(a): return str(a.get("location", "")) == "cabin" or str(a.get("id", "")) == "wait_cabin")
	elif goal_kind == "stay_fire":
		result = result.filter(func(a): return str(a.get("location", "")) == "fire")

	return result

func _simulate_action(state: Dictionary, action: Dictionary) -> Dictionary:
	var next_state: Dictionary = state.duplicate(true)
	var id := str(action.get("id", ""))

	if action.get("type", "") == "move":
		var location := str(action.get("location", ""))
		next_state["location"] = location
		next_state["at_fire"] = location == "fire"
		next_state["at_cabin"] = location == "cabin"
		next_state["at_tree1"] = location == "tree1"
		next_state["at_tree2"] = location == "tree2"
		next_state["at_tree3"] = location == "tree3"
		next_state["safe"] = location == "cabin"
		return next_state

	match id:
		"feed_fire":
			var feed_amount := int(next_state.get("wood_level", 0))
			var stock := int(next_state.get("firewood_stock", 0)) + feed_amount
			next_state["firewood_stock"] = stock
			next_state["wood_level"] = 0
			next_state["has_wood"] = false
			next_state["carried_empty"] = true
			next_state["carried_full"] = false
			next_state["fire_lit"] = stock > 0
			next_state["fire_low"] = stock <= int(world_ref.firepit.low_threshold)
			return next_state
		"wait_cabin":
			next_state["afraid"] = false
			next_state["safe"] = true
			return next_state
		_:
			if id.begins_with("gather_tree"):
				var tree_key := "%s_has_wood" % str(action.get("tree", ""))
				next_state["wood_level"] = min(max_carried_wood, int(next_state.get("wood_level", 0)) + 5)
				next_state["has_wood"] = int(next_state.get("wood_level", 0)) > 0
				next_state["carried_empty"] = int(next_state.get("wood_level", 0)) <= 0
				next_state["carried_full"] = int(next_state.get("wood_level", 0)) >= max_carried_wood
				next_state[tree_key] = true
				return next_state

	return next_state

func _action_preconditions_met(state: Dictionary, action: Dictionary) -> bool:
	if action.get("type", "") == "move":
		var location := str(action.get("location", ""))
		if location.begins_with("tree") and not bool(state.get("%s_has_wood" % location, false)):
			return false
		return true

	var id := str(action.get("id", ""))
	match id:
		"feed_fire":
			return bool(state.get("at_fire", false)) and bool(state.get("has_wood", false))
		"wait_cabin":
			return bool(state.get("at_cabin", false))
		_:
			if id.begins_with("gather_tree"):
				var tree_name := str(action.get("tree", ""))
				return state.get("location", "") == tree_name and bool(state.get("%s_has_wood" % tree_name, false)) and int(state.get("wood_level", 0)) < max_carried_wood
	return true

func _state_key(state: Dictionary) -> String:
	return "%s|%d|%s|%s|%s|%s|%s|%s" % [
		str(state.get("location", "nowhere")),
		int(state.get("wood_level", 0)),
		str(bool(state.get("fire_low", false))),
		str(bool(state.get("afraid", false))),
		str(bool(state.get("tree1_has_wood", false))),
		str(bool(state.get("tree2_has_wood", false))),
		str(bool(state.get("tree3_has_wood", false))),
		str(bool(state.get("safe", false)))
	]

func _execute_action(action: Dictionary) -> void:
	var id := str(action.get("id", ""))
	match id:
		"feed_fire":
			_feed_fire()
		"wait_cabin":
			if not _compose_state().get("bear_visible", false):
				afraid = false
		_:
			if id.begins_with("gather_tree"):
				_gather_once_from_tree(_tree_node_name(str(action.get("tree", ""))))

func _tree_node_name(location_name: String) -> String:
	match location_name:
		"tree1":
			return "Tree1"
		"tree2":
			return "Tree2"
		"tree3":
			return "Tree3"
	return ""

func _gather_once_from_tree(tree_name: String) -> void:
	if world_ref == null:
		return
	var live_state := _compose_state()
	if live_state.get("bear_visible", false) or live_state.get("bear_near", false):
		afraid = true
		current_plan.clear()
		replan_requested = true
		current_goal = "Fugir"
		current_action_name = "Flee"
		return
	if carried_wood >= max_carried_wood:
		return
	var taken: int = world_ref.consume_tree_wood(tree_name, 5)
	if taken <= 0:
		return
	carried_wood = min(max_carried_wood, carried_wood + taken)

func _feed_fire() -> void:
	if carried_wood <= 0:
		return
	world_ref.add_wood_to_fire(carried_wood)
	carried_wood = 0
	afraid = false
	replan_requested = true

func _pretty_location(location: String) -> String:
	match location:
		"fire":
			return "fogueira"
		"cabin":
			return "cabana"
		"tree1":
			return "árvore 1"
		"tree2":
			return "árvore 2"
		"tree3":
			return "árvore 3"
	return location

func _refresh_action_targets() -> void:
	if world_ref == null:
		return
	for key in move_targets.keys():
		move_targets[key] = world_ref.get_point(key)

func _update_current_location() -> void:
	if world_ref == null:
		current_location = "nowhere"
		return
	if global_position.distance_to(move_targets["fire"]) <= ARRIVAL_RADIUS:
		current_location = "fire"
	elif global_position.distance_to(move_targets["cabin"]) <= ARRIVAL_RADIUS:
		current_location = "cabin"
	elif global_position.distance_to(move_targets["tree1"]) <= ARRIVAL_RADIUS:
		current_location = "tree1"
	elif global_position.distance_to(move_targets["tree2"]) <= ARRIVAL_RADIUS:
		current_location = "tree2"
	elif global_position.distance_to(move_targets["tree3"]) <= ARRIVAL_RADIUS:
		current_location = "tree3"
	else:
		current_location = "nowhere"

func is_safe() -> bool:
	if world_ref == null:
		return false
	return global_position.distance_to(move_targets["cabin"]) <= ARRIVAL_RADIUS * 1.8

func _draw() -> void:
	draw_circle(Vector2.ZERO, 16.0, Color(0.95, 0.93, 0.65))
	draw_circle(Vector2(0, -16), 7.0, Color(0.18, 0.18, 0.22))
	draw_circle(Vector2(-4, -18), 1.7, Color.BLACK)
	draw_circle(Vector2(4, -18), 1.7, Color.BLACK)
	if carried_wood > 0:
		draw_rect(Rect2(Vector2(12, -8), Vector2(14, 14)), Color(0.52, 0.34, 0.14))
	draw_string(ThemeDB.fallback_font, Vector2(-20, 34), "NPC", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
