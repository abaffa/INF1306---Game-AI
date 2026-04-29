extends CharacterBody2D

@export var speed: float = 80.0
@export var arrival_radius: float = 10.0
@export var wait_at_tree_time: float = 1.5
@export var chase_lose_time: float = 2.5

@export var vision_radius: float = 160.0
@export var attack_radius: float = 26.0
@export var fire_avoid_radius: float = 100.0

var world_ref = null
var npc_ref = null


enum BearState {
	WANDER_TREES,
	CHASE,
	AVOID_FIRE
}
var state := BearState.WANDER_TREES

var target_position := Vector2.ZERO
var current_tree_index := -1
var wait_timer := 0.0
var lose_timer := 0.0

func configure(world_node, npc_node) -> void:
	world_ref = world_node
	npc_ref = npc_node
	_choose_next_tree()

func _physics_process(delta: float) -> void:
	if world_ref == null or npc_ref == null:
		return

	var sees_npc := _can_see_npc()
	var fire_lit :bool = world_ref.is_fire_lit()

	match state:
		BearState.WANDER_TREES:
			if fire_lit and _too_close_to_fire():
				state = BearState.AVOID_FIRE
				_choose_away_from_fire()
				#return
				
			if sees_npc and not _npc_safe_in_cabin():
				state = BearState.CHASE
				lose_timer = 0.0
				return

			_wander_between_trees(delta)

		BearState.CHASE:
			if fire_lit and _too_close_to_fire():
				state = BearState.AVOID_FIRE
				_choose_away_from_fire()
				#return


			if _npc_safe_in_cabin():
				state = BearState.WANDER_TREES
				_choose_next_tree()
				return

			if sees_npc:
				lose_timer = 0.0
				_chase_npc(delta)
			else:
				lose_timer += delta
				if lose_timer >= chase_lose_time:
					state = BearState.WANDER_TREES
					_choose_next_tree()
				else:
					_chase_last_known(delta)


		BearState.AVOID_FIRE:
			if sees_npc and not _npc_safe_in_cabin():
				state = BearState.CHASE
				lose_timer = 0.0
				return

			_move_to(target_position)

			if global_position.distance_to(target_position) < arrival_radius:
				state = BearState.WANDER_TREES
				_choose_next_tree()

func _wander_between_trees(delta: float) -> void:
	if target_position == Vector2.ZERO:
		_choose_next_tree()

	_move_to(target_position)

	if global_position.distance_to(target_position) < arrival_radius:
		velocity = Vector2.ZERO
		move_and_slide()

		wait_timer += delta
		if wait_timer >= wait_at_tree_time:
			wait_timer = 0.0
			_choose_next_tree()

func _choose_next_tree() -> void:
	if world_ref == null:
		return

	var trees: Array = world_ref.get_tree_points()
	if trees.is_empty():
		target_position = global_position
		return

	var candidates: Array = []
	for i in range(trees.size()):
		if i != current_tree_index:
			candidates.append(i)

	if candidates.is_empty():
		candidates.append(0)

	current_tree_index = candidates[randi() % candidates.size()]
	target_position = trees[current_tree_index]

func _chase_npc(_delta: float) -> void:
	target_position = npc_ref.global_position
	_move_to(target_position)

func _chase_last_known(_delta: float) -> void:
	_move_to(target_position)

func _choose_away_from_fire() -> void:
	var fire_pos: Vector2 = world_ref.get_point("fire")
	var dir := global_position - fire_pos

	if dir.length() < 0.01:
		dir = Vector2.RIGHT

	target_position = fire_pos + dir.normalized() * (fire_avoid_radius + 50.0)

func _move_to(target: Vector2) -> void:
	var dir := target - global_position

	if dir.length() > 1.0:
		velocity = dir.normalized() * speed
	else:
		velocity = Vector2.ZERO

	move_and_slide()

func _can_see_npc() -> bool:
	if npc_ref == null:
		return false
		
	var can_see_npc : bool = not npc_ref.is_safe() and global_position.distance_to(npc_ref.global_position) <= vision_radius
	#print("Can see npc: ", can_see_npc)
	return can_see_npc

func _npc_safe_in_cabin() -> bool:
	if world_ref == null or npc_ref == null:
		return false

	var cabin_pos: Vector2 = world_ref.get_point("cabin")
	var npc_safe_in_cabin : bool = npc_ref.global_position.distance_to(cabin_pos) < 20.0
	return npc_safe_in_cabin

func _too_close_to_fire() -> bool:
	if world_ref == null:
		return false

	var fire_pos: Vector2 = world_ref.get_point("fire")
	return global_position.distance_to(fire_pos) < fire_avoid_radius


func get_state_name() -> String:
	match state:
		BearState.WANDER_TREES:
			return "Passeando"
		BearState.CHASE:
			return "Perseguindo"
		BearState.AVOID_FIRE:
			return "Evitando fogo"
	return "?"

func is_chasing() -> bool:
	return state == BearState.CHASE


func _draw() -> void:
	draw_circle(Vector2.ZERO, fire_avoid_radius, Color.BLACK)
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
	_choose_next_tree()
