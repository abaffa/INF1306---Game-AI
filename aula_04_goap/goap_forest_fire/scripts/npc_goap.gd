extends CharacterBody2D

const SPEED := 120.0
const ARRIVAL_RADIUS := 12.0
const REPLAN_COOLDOWN := 0.35
const PLANNING_DELAY_TICKS := 1

var world_ref = null
var blackboard: Node = null
var sensors: Node = null
var planner: Node = null
var executor: Node = null

var carried_wood := 0
var max_carried_wood := 25
var current_goal := "Manter Fogo"
var current_location := "nowhere"
var vision_radius: float = 170.0

var replan_cooldown_left := 0.0
var pending_replan := true
var planning_ticks := 0
var planning_enabled := true
var target_position := Vector2.ZERO

var last_flee_position := Vector2.ZERO
var flee_side_sign := 1.0
var stuck_timer := 0.0

var goap_goals: Array = []
var goap_actions: Array = []

func _ready() -> void:
	target_position = global_position
	blackboard = get_node("WorldBlackboard")
	sensors = get_node("Sensors")
	planner = get_node("Planner")
	executor = get_node("Executor")

func configure(world_node) -> void:
	world_ref = world_node
	blackboard.configure(world_ref)
	sensors.configure(self, blackboard)
	planner.configure(self, blackboard)
	executor.configure(self, blackboard)
	_initialize_goap()
	reset_npc()

func _initialize_goap() -> void:
	var action_script = preload("res://scripts/goap_action.gd")
	var goal_script = preload("res://scripts/goap_goal.gd")
	goap_goals = [
		goal_script.new({
			"name": "survive",
			"weighting": Callable(self, "_goal_weight_survive"),
			"target_state": Callable(self, "_goal_target_survive")
		}),
		goal_script.new({
			"name": "ignite_fire",
			"weighting": Callable(self, "_goal_weight_ignite_fire"),
			"target_state": Callable(self, "_goal_target_ignite_fire")
		}),
		goal_script.new({
			"name": "maintain_fire",
			"weighting": Callable(self, "_goal_weight_maintain_fire"),
			"target_state": Callable(self, "_goal_target_maintain_fire")
		}),
		goal_script.new({
			"name": "collect_firewood",
			"weighting": Callable(self, "_goal_weight_collect_firewood"),
			"target_state": Callable(self, "_goal_target_collect_firewood")
		}),
		goal_script.new({
			"name": "calm_down",
			"weighting": Callable(self, "_goal_weight_calm_down"),
			"target_state": Callable(self, "_goal_target_calm_down")
		}),
		goal_script.new({
			"name": "stay_by_fire",
			"weighting": Callable(self, "_goal_weight_stay_by_fire"),
			"target_state": Callable(self, "_goal_target_stay_by_fire")
		}),
	]

	goap_actions.clear()
	for location in ["cabin", "fire", "tree1", "tree2", "tree3"]:
		goap_actions.append(action_script.new({
			"owner": self,
			"name": "Ir para %s" % pretty_location(location),
			"data": {"kind": "move", "location": location},
			"precondition": Callable(self, "_action_precondition_move"),
			"cost": Callable(self, "_action_cost_move"),
			"effect": Callable(self, "_action_effect_move"),
		}))

	for tree_loc in ["tree1", "tree2", "tree3"]:
		goap_actions.append(action_script.new({
			"owner": self,
			"name": "Coletar lenha em %s" % pretty_location(tree_loc),
			"data": {"kind": "gather", "location": tree_loc, "amount": 5, "duration": 0.55},
			"precondition": Callable(self, "_action_precondition_gather"),
			"cost": Callable(self, "_action_cost_default"),
			"effect": Callable(self, "_action_effect_gather"),
		}))

	goap_actions.append(action_script.new({
		"owner": self,
		"name": "Alimentar fogueira",
		"data": {"kind": "feed", "duration": 0.55},
		"precondition": Callable(self, "_action_precondition_feed"),
		"cost": Callable(self, "_action_cost_default"),
		"effect": Callable(self, "_action_effect_feed"),
	}))
	goap_actions.append(action_script.new({
		"owner": self,
		"name": "Esperar na cabana",
		"data": {"kind": "calm", "duration": 5.0},
		"precondition": Callable(self, "_action_precondition_calm"),
		"cost": Callable(self, "_action_cost_default"),
		"effect": Callable(self, "_action_effect_calm"),
	}))

func reset_npc() -> void:
	carried_wood = 0
	current_goal = "Manter Fogo"
	current_location = "nowhere"
	pending_replan = true
	replan_cooldown_left = 0.0
	planning_ticks = 0
	stuck_timer = 0.0
	sensors.reset()
	executor.reset()
	if world_ref != null:
		global_position = world_ref.get_point("fire") + Vector2(60, 0)
		target_position = global_position
	update_current_location()
	blackboard.sync()

func request_replan() -> void:
	pending_replan = true

func start_goap() -> void:
	planning_enabled = true

func stop_goap() -> void:
	planning_enabled = false
	executor.clear_plan()

func _physics_process(delta: float) -> void:
	if world_ref == null:
		return
	update_current_location()
	queue_redraw()
	blackboard.sync()
	var sensed_state: Dictionary = sensors.update(delta)
	sensed_state["desired_wood_target"] = _desired_wood_target(int(sensed_state.get("firewood_stock", 0)))

	if bool(sensed_state.get("flee_mode", false)):
		current_goal = "Fugir"
		executor.current_action_name = "Flee"
		executor.clear_plan()
		executor.flee_from_bear(delta)
		return

	replan_cooldown_left = max(0.0, replan_cooldown_left - delta)
	if planning_enabled and pending_replan and replan_cooldown_left <= 0.0:
		planning_ticks += 1
		if planning_ticks >= PLANNING_DELAY_TICKS:
			_replan(sensed_state)
	else:
		planning_ticks = 0

	var finished :bool= executor.step(delta, sensed_state)
	if finished:
		pending_replan = true

func _replan(sensed_state: Dictionary) -> void:
	pending_replan = false
	planning_ticks = 0
	replan_cooldown_left = REPLAN_COOLDOWN
	blackboard.sync()
	var result: Dictionary = planner.plan(sensed_state, goap_goals, goap_actions)
	var goal = result.get("goal", null)
	current_goal = _goal_display_name(goal.name) if goal != null else "Sem plano"
	print("replan: ", current_goal)
	executor.set_plan(result.get("plan", []))

func move_to(target: Vector2) -> void:
	target_position = target
	var dir := target - global_position
	if dir.length() <= 1.0:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var desired := dir.normalized()
	var bear = get_bear_ref()
	if bear != null and sensors._can_see_bear():
		var from_bear :Vector2= global_position - bear.global_position
		var d :float = max(1.0, from_bear.length())
		if d < vision_radius:
			var avoid :Vector2= from_bear.normalized() * clamp((vision_radius - d) / vision_radius, 0.0, 1.0)
			desired = (desired + avoid * 0.85).normalized()
	velocity = desired * SPEED
	move_and_slide()

func get_move_speed() -> float:
	return SPEED

func gather_from_tree(tree_location: String, amount: int) -> void:
	if world_ref == null or carried_wood >= max_carried_wood:
		return
	var taken: int = world_ref.consume_tree_wood(tree_node_name(tree_location), amount)
	if taken > 0:
		carried_wood = min(max_carried_wood, carried_wood + taken)

func feed_fire() -> void:
	if carried_wood <= 0:
		return
	world_ref.add_wood_to_fire(carried_wood)
	carried_wood = 0
	sensors.afraid = false
	pending_replan = true

func get_bear_ref():
	if world_ref == null:
		return null
	if world_ref.has_node("Bear"):
		return world_ref.get_node("Bear")
	return null

func update_current_location() -> void:
	if blackboard == null:
		current_location = "nowhere"
		return
	if global_position.distance_to(blackboard.get_point("fire")) <= ARRIVAL_RADIUS:
		current_location = "fire"
	elif global_position.distance_to(blackboard.get_point("cabin")) <= ARRIVAL_RADIUS:
		current_location = "cabin"
	elif global_position.distance_to(blackboard.get_point("tree1")) <= ARRIVAL_RADIUS:
		current_location = "tree1"
	elif global_position.distance_to(blackboard.get_point("tree2")) <= ARRIVAL_RADIUS:
		current_location = "tree2"
	elif global_position.distance_to(blackboard.get_point("tree3")) <= ARRIVAL_RADIUS:
		current_location = "tree3"
	else:
		current_location = "nowhere"

func is_safe() -> bool:
	if blackboard == null:
		return false
	return global_position.distance_to(blackboard.get_point("cabin")) <= ARRIVAL_RADIUS * 1.8

func tree_node_name(location_name: String) -> String:
	match location_name:
		"tree1":
			return "Tree1"
		"tree2":
			return "Tree2"
		"tree3":
			return "Tree3"
	return ""

func pretty_location(location: String) -> String:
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

func get_debug_state() -> Dictionary:
	var plan_names: Array[String] = []
	for step in executor.current_plan:
		plan_names.append(str(step.name))
	return {
		"goal": current_goal,
		"current_action": executor.current_action_name,
		"plan": " -> ".join(plan_names) if plan_names.size() > 0 else "(vazio)",
		"afraid": "SIM" if sensors.afraid else "NÃO",
		"location": current_location,
		"cooldown": "%.2f" % replan_cooldown_left,
	}

func _draw() -> void:
	draw_circle(Vector2.ZERO, 16.0, Color(0.95, 0.93, 0.65))
	draw_circle(Vector2(0, -16), 7.0, Color(0.18, 0.18, 0.22))
	draw_circle(Vector2(-4, -18), 1.7, Color.BLACK)
	draw_circle(Vector2(4, -18), 1.7, Color.BLACK)
	if carried_wood > 0:
		draw_rect(Rect2(Vector2(12, -8), Vector2(14, 14)), Color(0.52, 0.34, 0.14))
	draw_string(ThemeDB.fallback_font, Vector2(-20, 34), "NPC", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

func _desired_wood_target(fire_stock: int) -> int:
	if fire_stock <= 0:
		return 5
	if fire_stock <= 10:
		return 25
	if fire_stock <= 20:
		return 20
	if fire_stock <= 30:
		return 15
	if fire_stock <= 40:
		return 10
	return 5

func _goal_display_name(goal_name: String) -> String:
	match goal_name:
		"survive":
			return "Sobreviver"
		"ignite_fire":
			return "Acender Fogueira"
		"maintain_fire":
			return "Manter Fogueira"
		"collect_firewood":
			return "Buscar Lenha"
		"calm_down":
			return "Recuperar Calma"
		"stay_by_fire":
			return "Esperar Perto do Fogo"
	return goal_name

func _goal_weight_survive(state: Dictionary) -> float:
	return 1.0 if bool(state.get("bear_visible", false)) or bool(state.get("bear_near", false)) else 0.0

func _goal_target_survive(state: Dictionary) -> bool:
	return bool(state.get("safe", false))

func _goal_weight_ignite_fire(state: Dictionary) -> float:
	if bool(state.get("fire_empty", false)):
		return 0.98
	return 0.0

func _goal_target_ignite_fire(state: Dictionary) -> bool:
	return bool(state.get("fire_lit", false))

func _goal_weight_maintain_fire(state: Dictionary) -> float:
	if bool(state.get("fire_empty", false)):
		return 0.0
	if bool(state.get("fire_low", false)):
		return 0.88
	return 0.0

func _goal_target_maintain_fire(state: Dictionary) -> bool:
	return int(state.get("firewood_stock", 0)) > int(state.get("fire_low_threshold", 35))

func _goal_weight_collect_firewood(state: Dictionary) -> float:
	if not bool(state.get("tree_available", false)):
		return 0.0
	var desired := int(state.get("desired_wood_target", 5))
	var wood_level := int(state.get("wood_level", 0))
	if bool(state.get("fire_empty", false)) and wood_level < max(5, desired):
		return 0.95
	if bool(state.get("fire_low", false)) and wood_level < desired:
		return 0.84
	return 0.0

func _goal_target_collect_firewood(state: Dictionary) -> bool:
	return int(state.get("wood_level", 0)) >= int(state.get("desired_wood_target", 5))

func _goal_weight_calm_down(state: Dictionary) -> float:
	return 0.55 if bool(state.get("afraid", false)) else 0.0

func _goal_target_calm_down(state: Dictionary) -> bool:
	return not bool(state.get("afraid", false))

func _goal_weight_stay_by_fire(state: Dictionary) -> float:
	return 0.10 if bool(state.get("fire_lit", false)) else 0.02

func _goal_target_stay_by_fire(state: Dictionary) -> bool:
	return bool(state.get("at_fire", false))

func _action_precondition_move(state: Dictionary, _agent_state: Dictionary, data: Dictionary) -> bool:
	var location := str(data.get("location", ""))
	if str(state.get("location", "")) == location:
		return false
	if location.begins_with("tree") and not bool(state.get("%s_has_wood" % location, false)):
		return false
	if location == "fire" and bool(state.get("bear_near", false)):
		return false
	return true

func _action_cost_move(state: Dictionary, _agent_state: Dictionary, data: Dictionary) -> float:
	return blackboard.get_move_cost(str(state.get("location", "nowhere")), str(data.get("location", "nowhere")), get_move_speed())

func _action_effect_move(state: Dictionary, _agent_state: Dictionary, data: Dictionary) -> void:
	var location := str(data.get("location", ""))
	state["location"] = location
	state["at_fire"] = location == "fire"
	state["at_cabin"] = location == "cabin"
	state["at_tree1"] = location == "tree1"
	state["at_tree2"] = location == "tree2"
	state["at_tree3"] = location == "tree3"
	state["safe"] = location == "cabin"

func _action_precondition_gather(state: Dictionary, _agent_state: Dictionary, data: Dictionary) -> bool:
	var tree_loc := str(data.get("location", ""))
	return str(state.get("location", "")) == tree_loc \
		and bool(state.get("%s_has_wood" % tree_loc, false)) \
		and int(state.get("wood_level", 0)) < max_carried_wood

func _action_effect_gather(state: Dictionary, _agent_state: Dictionary, data: Dictionary) -> void:
	var tree_loc := str(data.get("location", ""))
	var amount := int(data.get("amount", 5))
	var tree_amount_key := "%s_wood_amount" % tree_loc
	var available :int = max(0, int(state.get(tree_amount_key, 0)) - amount)
	state[tree_amount_key] = available
	state["%s_has_wood" % tree_loc] = available >= 5
	state["tree_available"] = bool(state.get("tree1_has_wood", false)) or bool(state.get("tree2_has_wood", false)) or bool(state.get("tree3_has_wood", false))
	state["wood_level"] = min(max_carried_wood, int(state.get("wood_level", 0)) + amount)
	state["has_wood"] = int(state.get("wood_level", 0)) > 0
	state["carried_empty"] = int(state.get("wood_level", 0)) <= 0
	state["carried_full"] = int(state.get("wood_level", 0)) >= max_carried_wood

func _action_precondition_feed(state: Dictionary, _agent_state: Dictionary, _data: Dictionary) -> bool:
	return bool(state.get("at_fire", false)) and bool(state.get("has_wood", false))

func _action_effect_feed(state: Dictionary, _agent_state: Dictionary, _data: Dictionary) -> void:
	var amount := int(state.get("wood_level", 0))
	state["firewood_stock"] = int(state.get("firewood_stock", 0)) + amount
	state["fire_lit"] = int(state.get("firewood_stock", 0)) > 0
	state["fire_empty"] = false
	state["fire_low"] = int(state.get("firewood_stock", 0)) <= int(state.get("fire_low_threshold", 35))
	state["wood_level"] = 0
	state["has_wood"] = false
	state["carried_empty"] = true
	state["carried_full"] = false

func _action_precondition_calm(state: Dictionary, _agent_state: Dictionary, _data: Dictionary) -> bool:
	return bool(state.get("at_cabin", false)) and bool(state.get("afraid", false))

func _action_effect_calm(state: Dictionary, _agent_state: Dictionary, _data: Dictionary) -> void:
	state["afraid"] = false
	state["flee_mode"] = false
	state["safe"] = true

func _action_cost_default(_state: Dictionary, _agent_state: Dictionary, _data: Dictionary) -> float:
	return 1.0
