extends CharacterBody2D

const SPEED := 130.0
const ACTION_DURATION := 1.4
const ARRIVAL_RADIUS := 6.0

var world_ref = null

var hungry := false
var tired := false
var fed := true
var rested := true

var current_goal := "Patrulhar"
var current_action_name := "Nenhuma"
var current_location := "nowhere"
var current_plan: Array = []
var replan_requested := true
var action_timer := 0.0
var target_position := Vector2.ZERO

var actions: Array = []
var goal_order := ["Defender", "Comer", "Descansar", "Patrulhar"]

func _ready() -> void:
	_build_actions()
	target_position = global_position

func configure(world_node) -> void:
	world_ref = world_node
	_refresh_action_targets()
	reset_npc()

func reset_npc() -> void:
	hungry = false
	tired = false
	fed = true
	rested = true

	current_goal = "Patrulhar"
	current_action_name = "Nenhuma"
	current_location = "nowhere"
	current_plan.clear()
	replan_requested = true
	action_timer = 0.0

	if world_ref != null:
		_refresh_action_targets()
		global_position = world_ref.get_point("guard_post")
		target_position = global_position

	_update_current_location()
	queue_redraw()

func _update_current_location() -> void:
	if world_ref == null or not world_ref.has_method("get_point"):
		current_location = "nowhere"
		return

	var bed_pos: Vector2 = world_ref.get_point("bed")
	var kitchen_pos: Vector2 = world_ref.get_point("kitchen")
	var guard_post_pos: Vector2 = world_ref.get_point("guard_post")

	if global_position.distance_to(bed_pos) < ARRIVAL_RADIUS:
		current_location = "bed"
	elif global_position.distance_to(kitchen_pos) < ARRIVAL_RADIUS:
		current_location = "kitchen"
	elif global_position.distance_to(guard_post_pos) < ARRIVAL_RADIUS:
		current_location = "guard_post"
	else:
		current_location = "nowhere"
		
		
func request_replan() -> void:
	replan_requested = true

func set_hungry(value: bool) -> void:
	hungry = value
	fed = not value
	request_replan()

func set_tired(value: bool) -> void:
	tired = value
	rested = not value
	request_replan()

func is_hungry() -> bool:
	return hungry

func is_tired() -> bool:
	return tired

func get_debug_state() -> Dictionary:
	var plan_names: Array[String] = []
	for step in current_plan:
		plan_names.append(str(step.get("name", "?")))

	return {
		"goal": current_goal,
		"current_action": current_action_name,
		"plan": " -> ".join(plan_names) if plan_names.size() > 0 else "(vazio)",
		"hungry": "SIM" if hungry else "NÃO",
		"tired": "SIM" if tired else "NÃO",
		"location": current_location,
	}

func _physics_process(delta: float) -> void:
	if world_ref == null:
		return
	
	_update_current_location()
	queue_redraw()

	if replan_requested or current_plan.is_empty():
		_make_plan()

	if current_plan.is_empty():
		current_action_name = "Nenhuma"
		velocity = Vector2.ZERO
		move_and_slide()
		_update_current_location()
		return

	var step: Dictionary = current_plan[0]
	current_action_name = str(step.get("name", "Nenhuma"))

	if step.get("type", "") == "move":
		# Atualiza alvo de passos dinâmicos, como comida que pode reaparecer
		if step.get("location", "") != "":
			step["target"] = world_ref.get_point(step["location"])

		_move_to(step["target"], delta)

		if global_position.distance_to(step["target"]) < ARRIVAL_RADIUS:
			global_position = step["target"]
			_update_current_location()
			_apply_effects(step.get("effects", {}))
			current_plan.pop_front()
			action_timer = 0.0
			replan_requested = true
	else:
		velocity = Vector2.ZERO
		move_and_slide()

		# Se as pré-condições deixaram de valer durante a espera, replanejar
		var live_state := _compose_state()
		if not _preconditions_met(live_state, step.get("preconditions", {})):
			action_timer = 0.0
			replan_requested = true
			current_plan.clear()
			return

		action_timer += delta
		if action_timer >= float(step.get("duration", ACTION_DURATION)):
			action_timer = 0.0

			_execute_action(str(step.get("id", step.get("name", ""))))
			_apply_effects(step.get("effects", {}))

			current_plan.pop_front()
			replan_requested = true

func _move_to(target: Vector2, _delta: float) -> void:
	target_position = target
	var dir := target - global_position

	if dir.length() > 1.0:
		velocity = dir.normalized() * SPEED
	else:
		velocity = Vector2.ZERO

	move_and_slide()

func _make_plan() -> void:
	replan_requested = false
	action_timer = 0.0
	_refresh_action_targets()

	var state := _compose_state()
	var selected_goal := _select_goal(state)

	current_goal = str(selected_goal.get("name", "Patrulhar"))
	current_plan = _plan_for_goal(state, selected_goal.get("desired", {}))
	current_action_name = "Nenhuma" if current_plan.is_empty() else str(current_plan[0].get("name", "Nenhuma"))

func _compose_state() -> Dictionary:
	var s: Dictionary = {}

	if world_ref != null and world_ref.has_method("get_world_state"):
		s = world_ref.get_world_state().duplicate(true)

	s["hungry"] = hungry
	s["tired"] = tired
	s["fed"] = fed
	s["rested"] = rested
	s["at_kitchen"] = current_location == "kitchen"
	s["at_bed"] = current_location == "bed"
	s["at_guard_post"] = current_location == "guard_post"

	return s

func _select_goal(state: Dictionary) -> Dictionary:
	if state.get("enemy_visible", false):
		return {"name": "Defender", "desired": {"enemy_visible": false}}

	if state.get("hungry", false) and state.get("food_available", false):
		return {"name": "Comer", "desired": {"fed": true}}

	if state.get("tired", false):
		return {"name": "Descansar", "desired": {"rested": true}}

	return {"name": "Patrulhar", "desired": {"at_guard_post": true}}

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
			"hungry":
				hungry = value
			"tired":
				tired = value
			"fed":
				fed = value
			"rested":
				rested = value
			_:
				pass

func _execute_action(action_id: String) -> void:
	match action_id:
		"eat":
			eat()
		"sleep":
			sleep_action()
		"defend":
			defend_action()
		_:
			pass

func _build_actions() -> void:
	actions = [
		{
			"id": "go_kitchen",
			"name": "Ir para cozinha",
			"type": "move",
			"cost": 1,
			"duration": 0.0,
			"location": "kitchen",
			"target": Vector2(220, 180),
			"preconditions": {"food_available": true},
			"effects": {"at_kitchen": true, "at_bed": false, "at_guard_post": false}
		},
		{
			"id": "eat",
			"name": "Comer",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"target": Vector2.ZERO,
			"preconditions": {"at_kitchen": true, "hungry": true, "food_available": true},
			"effects": {"hungry": false, "fed": true}
		},
		{
			"id": "go_bed",
			"name": "Ir para cama",
			"type": "move",
			"cost": 1,
			"duration": 0.0,
			"location": "bed",
			"target": Vector2(220, 520),
			"preconditions": {"bed_available": true},
			"effects": {"at_kitchen": false, "at_bed": true, "at_guard_post": false}
		},
		{
			"id": "sleep",
			"name": "Dormir",
			"type": "act",
			"cost": 1,
			"duration": ACTION_DURATION,
			"target": Vector2.ZERO,
			"preconditions": {"at_bed": true, "tired": true},
			"effects": {"tired": false, "rested": true}
		},
		{
			"id": "go_guard_post",
			"name": "Ir para posto",
			"type": "move",
			"cost": 1,
			"duration": 0.0,
			"location": "guard_post",
			"target": Vector2(980, 350),
			"preconditions": {"guard_post_available": true},
			"effects": {"at_kitchen": false, "at_bed": false, "at_guard_post": true}
		},
		{
			"id": "defend",
			"name": "Defender posto",
			"type": "act",
			"cost": 2,
			"duration": ACTION_DURATION,
			"target": Vector2.ZERO,
			"preconditions": {"at_guard_post": true, "enemy_visible": true},
			"effects": {"enemy_visible": false}
		}
	]

func _refresh_action_targets() -> void:
	if world_ref == null:
		return

	for action in actions:
		if action.has("location"):
			action["target"] = world_ref.get_point(action["location"])

func eat() -> void:
	if world_ref != null and world_ref.has_method("consume_food"):
		if world_ref.get_world_state().get("food_available", false):
			world_ref.consume_food()

	fed = true
	hungry = false
	print("Guard ate the food.")

func sleep_action() -> void:
	tired = false
	rested = true
	print("Guard rested.")

func defend_action() -> void:
	if world_ref != null:
		if world_ref.has_method("clear_enemy"):
			world_ref.clear_enemy()
		elif world_ref.has_method("toggle_enemy") and world_ref.has_method("is_enemy_visible") and world_ref.is_enemy_visible():
			world_ref.toggle_enemy()

	print("Guard defended the post.")

func _draw() -> void:
	draw_circle(Vector2.ZERO, 18.0, Color(1.0, 0.9, 0.35))
	draw_circle(Vector2(0, -18), 8.0, Color(0.2, 0.2, 0.25))
	draw_string(
		ThemeDB.fallback_font,
		Vector2(-24, -28),
		"NPC",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		14,
		Color.WHITE
	)
