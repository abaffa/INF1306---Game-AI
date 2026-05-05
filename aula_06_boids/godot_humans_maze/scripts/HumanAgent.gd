extends Node2D
class_name HumanAgent

var agent_id := 0
var maze: Maze
var main_ref: Node
var all_agents: Array = []

var velocity := Vector2.ZERO
var path: PackedVector2Array = PackedVector2Array()
var path_index := 0
var repath_timer := 0.0
var repath_requested := true

var max_speed := 70.0
var max_force := 140.0
var radius := 10.0
var neighbor_radius := 36.0
var separation_radius := 20.0
var debug_draw := false
var last_path_dir := Vector2.RIGHT
var queue_factor := 1.0

func setup(id_num: int, maze_ref: Maze, root_ref: Node, start_pos: Vector2) -> void:
	agent_id = id_num
	maze = maze_ref
	main_ref = root_ref
	global_position = start_pos
	velocity = Vector2.ZERO
	request_repath()

func request_repath() -> void:
	repath_requested = true

func _physics_process(delta: float) -> void:
	if maze == null or main_ref == null:
		return

	repath_timer -= delta
	if repath_requested or repath_timer <= 0.0:
		_recompute_path()
		repath_timer = 0.75 + randf() * 0.20
		repath_requested = false

	var path_force := _path_follow_force()
	var sep_force := _separation_force()
	var avoid_force := _reciprocal_side_step_force()
	var wall_force := maze.get_wall_repulsion(global_position, 16.0) * 1.9
	var congestion_force := _congestion_force()
	var brake_force := _queue_brake_force()

	# Hierarquia estável:
	# 1) seguir caminho
	# 2) desviar lateralmente
	# 3) reduzir velocidade atrás de outro agente
	var steer := Vector2.ZERO
	steer += path_force * 1.9
	steer += sep_force * 1.2
	steer += avoid_force * 1.15
	steer += wall_force
	steer += congestion_force * 0.55
	steer += brake_force

	if steer.length() > max_force:
		steer = steer.normalized() * max_force

	velocity += steer * delta

	var speed_limit := max_speed * queue_factor
	if velocity.length() > speed_limit:
		velocity = velocity.normalized() * speed_limit

	# Nunca andar para trás no corredor por causa do avoidance.
	if velocity.length() > 0.001 and last_path_dir.length() > 0.001:
		var fwd := velocity.dot(last_path_dir)
		if fwd < -4.0:
			var lateral := velocity - last_path_dir * fwd
			velocity = lateral + last_path_dir * 0.0

	velocity *= 0.965
	global_position += velocity * delta

	if velocity.length() > 4.0:
		rotation = velocity.angle()

	queue_redraw()

func _recompute_path() -> void:
	path = maze.find_path(global_position, main_ref.goal_position)
	path_index = 0

func _current_waypoint() -> Vector2:
	if path.is_empty():
		return global_position

	while path_index < path.size() - 1 and global_position.distance_to(path[path_index]) < 12.0:
		path_index += 1

	# look-ahead para evitar ficar indo e voltando em torno do centro da célula
	var idx :int= min(path_index + 1, path.size() - 1)
	return path[idx]

func _path_follow_force() -> Vector2:
	queue_factor = 1.0
	if path.is_empty():
		return Vector2.ZERO

	var target := _current_waypoint()
	var desired := target - global_position
	if desired.length() < 0.001:
		return Vector2.ZERO

	last_path_dir = desired.normalized()
	var desired_velocity := last_path_dir * max_speed
	return desired_velocity - velocity

func _neighbors(max_dist: float) -> Array:
	var out := []
	for other in all_agents:
		if other == self or not is_instance_valid(other):
			continue
		if global_position.distance_to(other.global_position) < max_dist:
			out.append(other)
	return out

func _separation_force() -> Vector2:
	var force := Vector2.ZERO
	var count := 0
	for other in _neighbors(separation_radius):
		var diff :Vector2= global_position - other.global_position
		var d :float= max(diff.length(), 0.001)
		force += diff.normalized() * ((separation_radius - d) / separation_radius)
		count += 1
	if count == 0:
		return Vector2.ZERO
	force /= float(count)
	if force.length() < 0.001:
		return Vector2.ZERO

	# Projeta separação no plano lateral ao caminho para não empurrar para trás.
	var lateral := force - last_path_dir * force.dot(last_path_dir)
	if lateral.length() < 0.001:
		return Vector2.ZERO
	return lateral.normalized() * max_speed - velocity

func _leader_ahead():
	var best = null
	var best_forward := 1e18

	for other in _neighbors(neighbor_radius):
		var rel :Vector2= other.global_position - global_position
		var forward := rel.dot(last_path_dir)
		if forward <= 0.0:
			continue

		var lateral_offset :float= abs(rel.cross(last_path_dir))
		if lateral_offset > 14.0:
			continue

		if forward < best_forward:
			best_forward = forward
			best = other

	return best

func _queue_brake_force() -> Vector2:
	var leader = _leader_ahead()
	if leader == null:
		queue_factor = 1.0
		return Vector2.ZERO

	var rel :Vector2= leader.global_position - global_position
	var forward :float= rel.dot(last_path_dir)

	if forward < 14.0:
		queue_factor = 0.12
		return -last_path_dir * 85.0
	elif forward < 22.0:
		queue_factor = 0.30
		return -last_path_dir * 55.0
	elif forward < 34.0:
		queue_factor = 0.55
		return -last_path_dir * 28.0
	else:
		queue_factor = 0.82
		return Vector2.ZERO

func _congestion_force() -> Vector2:
	var my_cell := maze.world_to_cell(global_position)
	var density_here := maze.cell_density(all_agents, my_cell)
	if density_here <= 2:
		return Vector2.ZERO

	var best_cell := my_cell
	var best_score := 1e18
	for n in maze.get_neighbors(my_cell):
		var density := maze.cell_density(all_agents, n)
		var goal_bias := maze.cell_to_world(n).distance_to(main_ref.goal_position) * 0.001
		var score := float(density) + goal_bias
		if score < best_score:
			best_score = score
			best_cell = n

	if best_cell == my_cell:
		return Vector2.ZERO

	var desired := maze.cell_to_world(best_cell) - global_position
	if desired.length() < 0.001:
		return Vector2.ZERO

	# também só lateraliza um pouco, sem inverter marcha
	var f := desired.normalized()
	var lateral := f - last_path_dir * f.dot(last_path_dir)
	if lateral.length() < 0.001:
		return Vector2.ZERO
	return lateral.normalized() * max_speed - velocity

func _reciprocal_side_step_force() -> Vector2:
	var force := Vector2.ZERO
	var count := 0

	for other in _neighbors(32.0):
		var rel_pos :Vector2= other.global_position - global_position
		var rel_vel :Vector2= other.velocity - velocity
		var dist := rel_pos.length()
		if dist < 0.001:
			continue

		# Só considera possíveis conflitos à frente.
		var forward := rel_pos.dot(last_path_dir)
		if forward < -4.0:
			continue

		var closing_speed :float= -rel_pos.dot(rel_vel) / max(dist, 0.001)
		if closing_speed <= 0.0:
			continue

		var ttc :float= dist / max(closing_speed, 0.001)
		if ttc > 0.65:
			continue

		# side-step puro: desvio só ortogonal à direção do caminho
		var side_sign :float= sign(rel_pos.cross(last_path_dir))
		if side_sign == 0.0:
			side_sign = -1.0 if agent_id % 2 == 0 else 1.0

		var lateral := last_path_dir.orthogonal() * (-side_sign)
		force += lateral * ((0.65 - ttc) / 0.65)
		count += 1

	if count == 0:
		return Vector2.ZERO

	force /= float(count)
	return force.normalized() * max_speed - velocity

func _draw() -> void:
	draw_circle(Vector2(0, -7), 4.0, Color(0.94, 0.83, 0.72))
	draw_line(Vector2(0, -3), Vector2(0, 8), Color(0.12, 0.25, 0.6), 3.0)
	draw_line(Vector2(0, 0), Vector2(-5, 4), Color(0.12, 0.25, 0.6), 2.0)
	draw_line(Vector2(0, 0), Vector2(5, 4), Color(0.12, 0.25, 0.6), 2.0)
	draw_line(Vector2(0, 8), Vector2(-4, 14), Color(0.12, 0.25, 0.6), 2.0)
	draw_line(Vector2(0, 8), Vector2(4, 14), Color(0.12, 0.25, 0.6), 2.0)

	if debug_draw:
		draw_arc(Vector2.ZERO, neighbor_radius, 0.0, TAU, 48, Color(0.2, 0.75, 1.0, 0.28), 1.2)
		draw_arc(Vector2.ZERO, separation_radius, 0.0, TAU, 32, Color(1.0, 0.3, 0.25, 0.28), 1.1)
		draw_line(Vector2.ZERO, last_path_dir * 24.0, Color(0.15, 0.9, 0.25, 0.9), 2.0)
		if path.size() > 1:
			for i in range(path_index, path.size() - 1):
				draw_line(to_local(path[i]), to_local(path[i + 1]), Color(0.15, 0.55, 0.15, 0.45), 1.4)
