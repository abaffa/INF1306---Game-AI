extends CharacterBody2D

@export var speed: float = 80.0
@export var arrival_radius: float = 10.0
@export var wait_at_tree_time: float = 1.5
@export var chase_lose_time: float = 2.5

@export var vision_radius: float = 160.0
@export var attack_radius: float = 26.0
@export var fire_avoid_radius: float = 180.0
@export var village_flee_margin: float = 90.0
@export var fire_safe_hysteresis: float = 28.0

var world_ref = null
var npc_ref = null

enum BearState {
	WANDER_TREES,
	CHASE,
	RETREAT_FIRE
}
var state := BearState.WANDER_TREES

var target_position := Vector2.ZERO
var current_tree_index := -1
var wait_timer := 0.0
var lose_timer := 0.0

func configure(world_node, npc_node) -> void:
	world_ref = world_node
	npc_ref = npc_node
	_choose_next_tree(false)

func _physics_process(delta: float) -> void:
	if world_ref == null or npc_ref == null:
		return

	var sees_npc := _can_see_npc()
	var fire_lit: bool = world_ref.is_fire_lit()
	var too_close_to_fire := _too_close_to_fire()

	# Enquanto a fogueira estiver acesa, o urso não persegue o NPC e evita a zona da aldeia.
	# A fuga não é infinita: ele recua até uma área segura e depois volta a passear,
	# escolhendo apenas destinos afastados da fogueira.
	if fire_lit:
		if too_close_to_fire:
			if state != BearState.RETREAT_FIRE:
				state = BearState.RETREAT_FIRE
				_choose_away_from_fire()
			_leave_village(delta)
			return

		if state == BearState.RETREAT_FIRE:
			if global_position.distance_to(target_position) <= arrival_radius:
				state = BearState.WANDER_TREES
				wait_timer = 0.0
				_choose_next_tree(true)
			else:
				_leave_village(delta)
				return

		#if state == BearState.CHASE:
		#	state = BearState.RETREAT_FIRE
		#	_choose_away_from_fire()

	#	_wander_between_trees(delta, true)
	#	return
	
	# Com a fogueira apagada, o urso retoma o comportamento normal.
	elif state == BearState.RETREAT_FIRE:
		state = BearState.WANDER_TREES
		_choose_next_tree(false)


	match state:
		BearState.WANDER_TREES:
			if sees_npc and not _npc_safe_in_cabin():
				state = BearState.CHASE
				lose_timer = 0.0
				return

			_wander_between_trees(delta, false)

		BearState.CHASE:
			if _npc_safe_in_cabin():
				state = BearState.WANDER_TREES
				_choose_next_tree(false)
				return

			if sees_npc:
				lose_timer = 0.0
				_chase_npc(delta)
			else:
				lose_timer += delta
				if lose_timer >= chase_lose_time:
					state = BearState.WANDER_TREES
					_choose_next_tree(false)
				else:
					_chase_last_known(delta)

		BearState.RETREAT_FIRE:
			_leave_village(delta)

func _leave_village(delta: float) -> void:
	if global_position.distance_to(target_position) <= arrival_radius:
		wait_timer += delta
		velocity = Vector2.ZERO
		move_and_slide()
		if wait_timer >= 0.2:
			wait_timer = 0.0
			_choose_away_from_fire()
		return

	wait_timer = 0.0
	_move_to(target_position, true)

func _wander_between_trees(delta: float, avoid_fire: bool) -> void:
	if target_position == Vector2.ZERO:
		_choose_next_tree(avoid_fire)

	_move_to(target_position, avoid_fire)

	if global_position.distance_to(target_position) < arrival_radius:
		velocity = Vector2.ZERO
		move_and_slide()

		wait_timer += delta
		if wait_timer >= wait_at_tree_time:
			wait_timer = 0.0
			_choose_next_tree(avoid_fire)

func _choose_next_tree(avoid_fire: bool) -> void:
	if world_ref == null:
		return

	var trees: Array = world_ref.get_tree_points() + world_ref.get_wander_points()
	if trees.is_empty():
		target_position = global_position
		return

	var candidates: Array = []
	for i in range(trees.size()):
		if i == current_tree_index:
			continue
		var point: Vector2 = trees[i]
		if avoid_fire and _is_point_near_fire(point):
			continue
		candidates.append({"index": i, "point": point})

	if candidates.is_empty():
		var point :Vector2 = world_ref.get_random_wander_point()
		if avoid_fire and _is_point_near_fire(point):
			_choose_away_from_fire()
		else:
			target_position = point
			current_tree_index = -1
		return

	var pick: Dictionary = candidates[randi() % candidates.size()]
	current_tree_index = int(pick["index"])
	target_position = pick["point"]

func _chase_npc(_delta: float) -> void:
	target_position = npc_ref.global_position
	_move_to(target_position, false)

func _chase_last_known(_delta: float) -> void:
	_move_to(target_position, false)

func _choose_away_from_fire() -> void:
	var fire_pos: Vector2 = world_ref.get_point("fire")
	var rect := Rect2(Vector2(village_flee_margin, village_flee_margin), 
	Vector2(1280.0 - village_flee_margin * 2.0, 720.0 - village_flee_margin * 2.0))

	var candidates := [
		rect.position,
		Vector2(rect.position.x + rect.size.x, rect.position.y),
		Vector2(rect.position.x, rect.position.y + rect.size.y),
		rect.position + rect.size,
	]

	var dir := global_position - fire_pos
	if dir.length() < 0.01:
		dir = Vector2.RIGHT
	candidates.append(fire_pos + dir.normalized() * (fire_avoid_radius + 170.0))

	for tree_point in world_ref.get_tree_points():
		if not _is_point_near_fire(tree_point):
			candidates.append(tree_point)

	var best_point := global_position
	var best_score := -INF
	for point in candidates:
		var clamped := Vector2(
			clamp(point.x, rect.position.x, rect.position.x + rect.size.x),
			clamp(point.y, rect.position.y, rect.position.y + rect.size.y)
		)
		var score := clamped.distance_to(fire_pos)
		if npc_ref != null:
			score += clamped.distance_to(npc_ref.global_position) * 0.25
		if score > best_score:
			best_score = score
			best_point = clamped

	target_position = best_point

func _move_to(target: Vector2, avoid_fire: bool) -> void:
	var dir := target - global_position
	if dir.length() <= 1.0:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var desired := dir.normalized()
	if avoid_fire and world_ref != null and world_ref.is_fire_lit():
		var fire_pos: Vector2 = world_ref.get_point("fire")
		var from_fire := global_position - fire_pos
		var d :float= max(1.0, from_fire.length())
		var avoid_band := fire_avoid_radius + fire_safe_hysteresis
		if d < avoid_band:
			var repel :Vector2 = from_fire.normalized() * clamp((avoid_band - d) / avoid_band, 0.0, 1.0)
			desired = (desired + repel * 1.25).normalized()

	velocity = desired * speed
	move_and_slide()

func _can_see_npc() -> bool:
	if npc_ref == null:
		return false
	var dist: float = global_position.distance_to(npc_ref.global_position)
	var is_safe: bool = npc_ref.is_safe()		
	return  not is_safe and dist <= vision_radius

func _npc_safe_in_cabin() -> bool:
	if world_ref == null or npc_ref == null:
		return false

	var cabin_pos: Vector2 = world_ref.get_point("cabin")
	var npc_safe_in_cabin: bool = npc_ref.global_position.distance_to(cabin_pos) < 20.0
	return npc_safe_in_cabin

func _too_close_to_fire() -> bool:
	if world_ref == null or not world_ref.is_fire_lit():
		return false

	var fire_pos: Vector2 = world_ref.get_point("fire")
	return global_position.distance_to(fire_pos) < fire_avoid_radius + fire_safe_hysteresis * 0.35

func _is_point_near_fire(point: Vector2) -> bool:
	if world_ref == null:
		return false
	var fire_pos: Vector2 = world_ref.get_point("fire")
	return point.distance_to(fire_pos) < fire_avoid_radius + fire_safe_hysteresis

func get_state_name() -> String:
	match state:
		BearState.WANDER_TREES:
			return "Passeando"
		BearState.CHASE:
			return "Perseguindo"
		BearState.RETREAT_FIRE:
			return "Recuando da fogueira"
	return "?"

func is_chasing() -> bool:
	return state == BearState.CHASE

func _draw() -> void:

	draw_arc(Vector2.ZERO, fire_avoid_radius, 0, TAU, 64, Color.BLACK, 1, true)
	draw_arc(Vector2.ZERO, vision_radius, 0, TAU, 64, Color.BLACK, 1, true)
	draw_arc(Vector2.ZERO, attack_radius, 0, TAU, 64, Color.BLACK, 1, true)
	
	draw_circle(Vector2.ZERO, 22.0, Color(0.38, 0.22, 0.12))
	draw_circle(Vector2(-12, -16), 8.0, Color(0.38, 0.22, 0.12))
	draw_circle(Vector2(12, -16), 8.0, Color(0.38, 0.22, 0.12))
	draw_circle(Vector2(-7, -3), 3.0, Color.BLACK)
	draw_circle(Vector2(7, -3), 3.0, Color.BLACK)
	draw_string(ThemeDB.fallback_font, Vector2(-18, 42), "Urso", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)

func force_wander() -> void:
	state = BearState.WANDER_TREES
	lose_timer = 0.0
	wait_timer = 0.0
	_choose_next_tree(world_ref != null and world_ref.is_fire_lit())
