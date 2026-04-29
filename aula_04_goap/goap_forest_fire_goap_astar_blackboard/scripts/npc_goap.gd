extends CharacterBody2D

const SPEED := 120.0
const ARRIVAL_RADIUS := 12.0
const REPLAN_COOLDOWN := 0.35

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
var target_position := Vector2.ZERO

var last_flee_position := Vector2.ZERO
var flee_side_sign := 1.0
var stuck_timer := 0.0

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
	reset_npc()

func reset_npc() -> void:
	carried_wood = 0
	current_goal = "Manter Fogo"
	current_location = "nowhere"
	pending_replan = true
	replan_cooldown_left = 0.0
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

func _physics_process(delta: float) -> void:
	if world_ref == null:
		return
	update_current_location()
	queue_redraw()
	blackboard.sync()
	var sensed_state: Dictionary = sensors.update(delta)

	if bool(sensed_state.get("flee_mode", false)):
		current_goal = "Fugir"
		executor.current_action_name = "Flee"
		executor.clear_plan()
		executor.flee_from_bear(delta)
		return

	replan_cooldown_left = max(0.0, replan_cooldown_left - delta)
	if pending_replan and replan_cooldown_left <= 0.0:
		_replan(sensed_state)

	var finished :bool= executor.step(delta, sensed_state)
	if finished:
		pending_replan = true

func _replan(sensed_state: Dictionary) -> void:
	pending_replan = false
	replan_cooldown_left = REPLAN_COOLDOWN
	blackboard.sync()
	var result: Dictionary = planner.make_plan(sensed_state)
	var goal: Dictionary = result.get("goal", {})
	current_goal = str(goal.get("name", "Manter Fogo"))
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
		var d :float= max(1.0, from_bear.length())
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
		plan_names.append(str(step.get("name", "?")))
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
