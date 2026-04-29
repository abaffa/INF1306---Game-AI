extends CharacterBody2D

const SPEED := 120.0
const ACTION_DURATION := 0.75
const ARRIVAL_RADIUS := 12.0

const FLEE_RADIUS := 70.0
const FLEE_SPEED_MULT := 1.35
const FLEE_ENTER_RADIUS := 70.0
const FLEE_EXIT_RADIUS := 110.0
const FLEE_MIN_TIME := 0.8
const FLEE_CABIN_WEIGHT := 0.65
const FLEE_AWAY_WEIGHT := 1.25
const FLEE_SIDE_WEIGHT := 0.55
const STUCK_EPS := 3.0
const STUCK_TIME := 0.45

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

var actions: Array = []
var vision_radius: float = 170.0

func _ready() -> void:
	_build_actions()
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

	var state := _compose_state()
	if state.get("bear_visible", false):
		afraid = true

	# Camada reativa: se o urso estiver muito perto, fugir imediatamente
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
		if step.has("location"):
			step["target"] = world_ref.get_point(step["location"])
		_move_to(step["target"])

		if global_position.distance_to(step["target"]) <= ARRIVAL_RADIUS:
			global_position = step["target"]
			_update_current_location()
			_apply_effects(step.get("effects", {}))
			current_plan.pop_front()
			action_timer = 0.0
			replan_requested = true
	else:
		velocity = Vector2.ZERO
		move_and_slide()

		var live_state := _compose_state()
		if not _preconditions_met(live_state, step.get("preconditions", {})):
			action_timer = 0.0
			current_plan.clear()
			replan_requested = true
			return

		action_timer += delta
		if action_timer >= float(step.get("duration", ACTION_DURATION)):
			action_timer = 0.0
			_execute_action(str(step.get("id", step.get("name", ""))))
			_apply_effects(step.get("effects", {}))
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
		var from_bear :Vector2= global_position - bear.global_position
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

	var cabin_pos: Vector2 = world_ref.get_point("cabin")
	var fire_pos: Vector2 = world_ref.get_point("fire")

	var to_bear := bear.global_position - global_position
	var dist_to_bear :float = max(0.001, to_bear.length())
	var away_dir := (-to_bear).normalized()

	var to_cabin := cabin_pos - global_position
	var cabin_dir := to_cabin.normalized() if to_cabin.length() > 0.001 else Vector2.ZERO

	# lateral para escapar de bloqueios e não correr "reto" contra o urso
	var side_dir := away_dir.orthogonal() * flee_side_sign

	# se cabana estiver muito alinhada com o urso, reduz atração pela cabana
	var cabin_alignment := 0.0
	if cabin_dir != Vector2.ZERO:
		cabin_alignment = cabin_dir.dot(to_bear.normalized())

	var cabin_weight := FLEE_CABIN_WEIGHT
	if cabin_alignment > 0.45:
		cabin_weight *= 0.25

	# se o fogo estiver aceso, a região perto da fogueira é relativamente melhor
	var fire_bonus := Vector2.ZERO
	if world_ref.has_method("is_fire_lit") and world_ref.is_fire_lit():
		var to_fire := fire_pos - global_position
		if to_fire.length() > 0.001:
			fire_bonus = to_fire.normalized() * 0.18

	var desired :Vector2 =	(away_dir * FLEE_AWAY_WEIGHT)
	desired +=	(cabin_dir * cabin_weight) 
	desired +=	(side_dir * FLEE_SIDE_WEIGHT) + fire_bonus

	if desired.length() < 0.001:
		desired = away_dir

	desired = desired.normalized()

	# detector simples de travamento
	if global_position.distance_to(last_flee_position) < STUCK_EPS:
		stuck_timer += delta
	else:
		stuck_timer = 0.0
		last_flee_position = global_position

	# se travou, troca o lado lateral
	if stuck_timer >= STUCK_TIME:
		stuck_timer = 0.0
		flee_side_sign *= -1.0
		side_dir = away_dir.orthogonal() * flee_side_sign
		desired = away_dir * FLEE_AWAY_WEIGHT 
		desired += cabin_dir * cabin_weight 
		desired += side_dir * (FLEE_SIDE_WEIGHT * 1.4) + fire_bonus

		if desired.length() < 0.001:
			desired = away_dir
		desired = desired.normalized()

	velocity = desired * SPEED * FLEE_SPEED_MULT
	move_and_slide()

	# se já está muito perto da cabana, "cola" nela e encerra fuga
	if global_position.distance_to(cabin_pos) <= ARRIVAL_RADIUS * 1.2:
		global_position = cabin_pos
		_update_current_location()
		flee_mode = false
		flee_timer = 0.0
		velocity = Vector2.ZERO
		
func _get_bear_ref():
	if world_ref == null:
		return null

	if "bear_ref" in world_ref:
		return world_ref.bear_ref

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

	return global_position.distance_to(bear.global_position) <= vision_radius

func _make_plan() -> void:
	replan_requested = false
	action_timer = 0.0
	_refresh_action_targets()

	var state := _compose_state()
	var selected_goal := _select_goal(state)

	current_goal = str(selected_goal.get("name", "Manter Fogo"))
	current_plan = _plan_for_goal(state, selected_goal.get("desired", {}))
	current_action_name = "Nenhuma" if current_plan.is_empty() else str(current_plan[0].get("name", "Nenhuma"))

func _compose_state() -> Dictionary:
	var s: Dictionary = {}
	if world_ref != null and world_ref.has_method("get_world_state"):
		s = world_ref.get_world_state().duplicate(true)

	s["afraid"] = afraid
	s["has_wood"] = carried_wood > 0
	s["carried_full"] = carried_wood >= max_carried_wood
	s["carried_empty"] = carried_wood <= 0
	s["wood_level"] = carried_wood

	s["desired_wood_5"] = false
	s["desired_wood_10"] = false
	s["desired_wood_15"] = false
	s["desired_wood_20"] = false
	s["desired_wood_25"] = false

	var fire_stock: int = int(s.get("firewood_stock", 0))
	if fire_stock <= 0:
		s["desired_wood_25"] = true
	elif fire_stock <= 10:
		s["desired_wood_25"] = true
	elif fire_stock <= 20:
		s["desired_wood_20"] = true
	elif fire_stock <= 30:
		s["desired_wood_15"] = true
	elif fire_stock <= 40:
		s["desired_wood_10"] = true
	else:
		s["desired_wood_5"] = true
	
	s["at_fire"] = current_location == "fire"
	s["at_cabin"] = current_location == "cabin"
	s["at_tree1"] = current_location == "tree1"
	s["at_tree2"] = current_location == "tree2"
	s["at_tree3"] = current_location == "tree3"
	s["safe"] = current_location == "cabin"
	s["bear_visible"] = s.get("bear_visible", false) or _can_see_bear()
	s["bear_near"] = s.get("bear_near", false) or _is_bear_too_close()
	return s

func _get_desired_wood_target_from_state(state: Dictionary) -> int:
	if state.get("desired_wood_25", false):
		return 25
	if state.get("desired_wood_20", false):
		return 20
	if state.get("desired_wood_15", false):
		return 15
	if state.get("desired_wood_10", false):
		return 10
	return 5

	

func _select_goal(state: Dictionary) -> Dictionary:
	var desired_amount := _get_desired_wood_target_from_state(state)
	var current_amount := int(state.get("wood_level", 0))

	if state.get("bear_visible", false) or state.get("bear_near", false):
		return {"name": "Sobreviver", "desired": {"safe": true}}

	# Se ainda não atingiu a quantidade desejada, continua coletando
	if state.get("fire_low", false) and state.get("tree_available", false) and current_amount < desired_amount:
		return {"name": "Buscar Lenha", "desired": {"wood_level": desired_amount}}

	# Só alimenta a fogueira quando já atingiu a meta desejada
	if state.get("fire_low", false) and current_amount >= desired_amount:
		return {"name": "Alimentar Fogueira", "desired": {"fire_low": false}}

	if state.get("afraid", false):
		return {"name": "Recuperar Calma", "desired": {"afraid": false}}

	return {"name": "Esperar Perto do Fogo", "desired": {"at_fire": true}}

func _plan_for_goal(initial_state: Dictionary, goal: Dictionary) -> Array:
	if _goal_satisfied(initial_state, goal):
		return []

	var open: Array = []
	var visited := {}
	open.append({
		"state": initial_state,
		"plan": [],
		"cost": 0
	})

	while not open.is_empty():
		open.sort_custom(func(a, b): return int(a["cost"]) < int(b["cost"]))
		var node: Dictionary = open.pop_front()
		var key := _state_key(node["state"])
		if visited.has(key):
			continue
		visited[key] = true

		if _goal_satisfied(node["state"], goal):
			return node["plan"]

		for action in actions:
			if _preconditions_met(node["state"], action.get("preconditions", {})):
				var next_state: Dictionary = node["state"].duplicate(true)
				for k in action.get("effects", {}).keys():
					next_state[k] = action["effects"][k]
				var next_plan: Array = node["plan"].duplicate(true)
				next_plan.append(action)
				open.append({
					"state": next_state,
					"plan": next_plan,
					"cost": int(node["cost"]) + int(action.get("cost", 1))
				})

	return []

func _goal_satisfied(state: Dictionary, goal: Dictionary) -> bool:
	for k in goal.keys():
		if not state.has(k) or state[k] != goal[k]:
			return false
	return true

func _preconditions_met(state: Dictionary, preconditions: Dictionary) -> bool:
	for k in preconditions.keys():
		if not state.has(k) or state[k] != preconditions[k]:
			return false
	return true

func _state_key(state: Dictionary) -> String:
	var keys := state.keys()
	keys.sort()
	var parts: Array[String] = []
	for k in keys:
		parts.append("%s=%s" % [str(k), str(state[k])])
	return "|".join(parts)

func _apply_effects(effects: Dictionary) -> void:
	for key in effects.keys():
		var value = effects[key]
		match key:
			"afraid":
				afraid = value
			_:
				pass

func _execute_action(action_id: String) -> void:
	match action_id:
		"gather_tree1_0_5", "gather_tree1_5_10", "gather_tree1_10_15", "gather_tree1_15_20", "gather_tree1_20_25":
			_gather_once_from_tree("Tree1")
		"gather_tree2_0_5", "gather_tree2_5_10", "gather_tree2_10_15", "gather_tree2_15_20", "gather_tree2_20_25":
			_gather_once_from_tree("Tree2")
		"gather_tree3_0_5", "gather_tree3_5_10", "gather_tree3_10_15", "gather_tree3_15_20", "gather_tree3_20_25":
			_gather_once_from_tree("Tree3")
			"""
			"gather_tree1":
				_gather_from_tree("Tree1")
			"gather_tree2":
				_gather_from_tree("Tree2")
			"gather_tree3":
				_gather_from_tree("Tree3")
			"""
		"feed_fire":
			_feed_fire()
		"wait_cabin":
			if not world_ref.get_world_state().get("bear_visible", false):
				afraid = false
		_:
			pass
func _gather_once_from_tree(tree_name: String) -> void:
	if world_ref == null:
		return

	if _compose_state().get("bear_visible", false) or _compose_state().get("bear_near", false):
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
	
func _gather_from_tree(tree_name: String) -> void:
	if world_ref == null:
		return

	var state := _compose_state()
	var desired_amount := _get_desired_wood_target_from_state(state)

	while carried_wood < desired_amount and carried_wood < max_carried_wood:
		var live_state := _compose_state()

		if live_state.get("bear_visible", false) or live_state.get("bear_near", false):
			afraid = true
			current_plan.clear()
			replan_requested = true
			current_goal = "Fugir"
			current_action_name = "Flee"
			return

		var taken: int = world_ref.consume_tree_wood(tree_name, 5)
		if taken <= 0:
			break

		carried_wood = min(max_carried_wood, carried_wood + taken)

		if carried_wood >= desired_amount:
			break

	
func _feed_fire() -> void:
	if carried_wood <= 0:
		return
	world_ref.add_wood_to_fire(carried_wood)
	carried_wood = 0
	afraid = false
	replan_requested = true

func _build_actions() -> void:
	actions = [
		{
			"id": "go_cabin",
			"name": "Ir para cabana",
			"type": "move",
			"cost": 1,
			"location": "cabin",
			"target": Vector2.ZERO,
			"preconditions": {},
			"effects": {"safe": true}
		},
		{
			"id": "wait_cabin",
			"name": "Esperar na cabana",
			"type": "act",
			"cost": 1,
			"duration": 1.0,
			"preconditions": {"at_cabin": true},
			"effects": {"afraid": false, "safe": true}
		},
		{
			"id": "go_fire",
			"name": "Ir para fogueira",
			"type": "move",
			"cost": 1,
			"location": "fire",
			"target": Vector2.ZERO,
			"preconditions": {},
			"effects": {"at_fire": true}
		},
		{
			"id": "feed_fire",
			"name": "Alimentar fogueira",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_fire": true, "has_wood": true},
			"effects": {"has_wood": false, "fire_low": false, "fire_lit": true}
		},
		{
			"id": "go_tree1",
			"name": "Ir para árvore 1",
			"type": "move",
			"cost": 2,
			"location": "tree1",
			"target": Vector2.ZERO,
			"preconditions": {"tree1_has_wood": true},
			"effects": {"at_tree1": true}
		},
		{
			"id": "go_tree2",
			"name": "Ir para árvore 2",
			"type": "move",
			"cost": 2,
			"location": "tree2",
			"target": Vector2.ZERO,
			"preconditions": {"tree2_has_wood": true},
			"effects": {"at_tree2": true}
		},
		{
			"id": "go_tree3",
			"name": "Ir para árvore 3",
			"type": "move",
			"cost": 2,
			"location": "tree3",
			"target": Vector2.ZERO,
			"preconditions": {"tree3_has_wood": true},
			"effects": {"at_tree3": true}
		},
		{
			"id": "gather_tree1",
			"name": "Coletar lenha árvore 1",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree1": true, "tree1_has_wood": true, "carried_full": false},
			"effects": {"has_wood": true}
		},
		{
			"id": "gather_tree2",
			"name": "Coletar lenha árvore 2",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree2": true, "tree2_has_wood": true, "carried_full": false},
			"effects": {"has_wood": true}
		},
		{
			"id": "gather_tree3",
			"name": "Coletar lenha árvore 3",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree3": true, "tree3_has_wood": true, "carried_full": false},
			"effects": {"has_wood": true}
		},
		{
			"id": "gather_tree1_0_5",
			"name": "Coletar lenha árvore 1 (0->5)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree1": true, "tree1_has_wood": true, "wood_level": 0},
			"effects": {"wood_level": 5, "has_wood": true}
		},
		{
			"id": "gather_tree1_5_10",
			"name": "Coletar lenha árvore 1 (5->10)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree1": true, "tree1_has_wood": true, "wood_level": 5},
			"effects": {"wood_level": 10, "has_wood": true}
		},
		{
			"id": "gather_tree1_10_15",
			"name": "Coletar lenha árvore 1 (10->15)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree1": true, "tree1_has_wood": true, "wood_level": 10},
			"effects": {"wood_level": 15, "has_wood": true}
		},
		{
			"id": "gather_tree1_15_20",
			"name": "Coletar lenha árvore 1 (15->20)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree1": true, "tree1_has_wood": true, "wood_level": 15},
			"effects": {"wood_level": 20, "has_wood": true}
		},
		{
			"id": "gather_tree1_20_25",
			"name": "Coletar lenha árvore 1 (20->25)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree1": true, "tree1_has_wood": true, "wood_level": 20},
			"effects": {"wood_level": 25, "has_wood": true, "carried_full": true}
		},
		{
			"id": "gather_tree2_0_5",
			"name": "Coletar lenha árvore 2 (0->5)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree2": true, "tree2_has_wood": true, "wood_level": 0},
			"effects": {"wood_level": 5, "has_wood": true}
		},
		{
			"id": "gather_tree2_5_10",
			"name": "Coletar lenha árvore 2 (5->10)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree2": true, "tree2_has_wood": true, "wood_level": 5},
			"effects": {"wood_level": 10, "has_wood": true}
		},
		{
			"id": "gather_tree2_10_15",
			"name": "Coletar lenha árvore 2 (10->15)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree2": true, "tree2_has_wood": true, "wood_level": 10},
			"effects": {"wood_level": 15, "has_wood": true}
		},
		{
			"id": "gather_tree2_15_20",
			"name": "Coletar lenha árvore 2 (15->20)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree2": true, "tree2_has_wood": true, "wood_level": 15},
			"effects": {"wood_level": 20, "has_wood": true}
		},
		{
			"id": "gather_tree2_20_25",
			"name": "Coletar lenha árvore 2 (20->25)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree2": true, "tree2_has_wood": true, "wood_level": 20},
			"effects": {"wood_level": 25, "has_wood": true, "carried_full": true}
		},
		{
			"id": "gather_tree3_0_5",
			"name": "Coletar lenha árvore 3 (0->5)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree3": true, "tree3_has_wood": true, "wood_level": 0},
			"effects": {"wood_level": 5, "has_wood": true}
		},
		{
			"id": "gather_tree3_5_10",
			"name": "Coletar lenha árvore 3 (5->10)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree3": true, "tree3_has_wood": true, "wood_level": 5},
			"effects": {"wood_level": 10, "has_wood": true}
		},
		{
			"id": "gather_tree3_10_15",
			"name": "Coletar lenha árvore 3 (10->15)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree3": true, "tree3_has_wood": true, "wood_level": 10},
			"effects": {"wood_level": 15, "has_wood": true}
		},
		{
			"id": "gather_tree3_15_20",
			"name": "Coletar lenha árvore 3 (15->20)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree3": true, "tree3_has_wood": true, "wood_level": 15},
			"effects": {"wood_level": 20, "has_wood": true}
		},
		{
			"id": "gather_tree3_20_25",
			"name": "Coletar lenha árvore 3 (20->25)",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"preconditions": {"at_tree3": true, "tree3_has_wood": true, "wood_level": 20},
			"effects": {"wood_level": 25, "has_wood": true, "carried_full": true}
		}
	]

func _refresh_action_targets() -> void:
	if world_ref == null:
		return
	for action in actions:
		if action.has("location"):
			action["target"] = world_ref.get_point(action["location"])

func _update_current_location() -> void:
	if world_ref == null:
		current_location = "nowhere"
		return

	if global_position.distance_to(world_ref.get_point("fire")) <= ARRIVAL_RADIUS:
		current_location = "fire"
	elif global_position.distance_to(world_ref.get_point("cabin")) <= ARRIVAL_RADIUS:
		current_location = "cabin"
	elif global_position.distance_to(world_ref.get_point("tree1")) <= ARRIVAL_RADIUS:
		current_location = "tree1"
	elif global_position.distance_to(world_ref.get_point("tree2")) <= ARRIVAL_RADIUS:
		current_location = "tree2"
	elif global_position.distance_to(world_ref.get_point("tree3")) <= ARRIVAL_RADIUS:
		current_location = "tree3"
	else:
		current_location = "nowhere"

func is_safe() -> bool:
	#return current_location == "cabin"
	if world_ref == null:
		return false
	return global_position.distance_to(world_ref.get_point("cabin")) <= ARRIVAL_RADIUS * 1.8	

func _draw() -> void:
	draw_circle(Vector2.ZERO, 16.0, Color(0.95, 0.93, 0.65))
	draw_circle(Vector2(0, -16), 7.0, Color(0.18, 0.18, 0.22))
	draw_circle(Vector2(-4, -18), 1.7, Color.BLACK)
	draw_circle(Vector2(4, -18), 1.7, Color.BLACK)
	if carried_wood > 0:
		draw_rect(Rect2(Vector2(12, -8), Vector2(14, 14)), Color(0.52, 0.34, 0.14))
	draw_string(ThemeDB.fallback_font, Vector2(-20, 34), "NPC", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
