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

var max_speed := 78.0
var max_force := 160.0
var radius := 10.0
var neighbor_radius := 42.0
var separation_radius := 24.0
var corridor_cone_cos := 0.45
var debug_draw := false

var body_color := Color(0.25, 0.45, 0.85)
var queued_speed_factor := 1.0
var last_desired_dir := Vector2.RIGHT

func setup(id_num: int, maze_ref: Maze, root_ref: Node, start_pos: Vector2) -> void:
	agent_id = id_num
	maze = maze_ref
	main_ref = root_ref
	global_position = start_pos
	velocity = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(10.0, 30.0)
	body_color = Color.from_hsv(0.55 + randf() * 0.08, 0.22 + randf() * 0.12, 0.88)
	request_repath()

func request_repath() -> void:
	repath_requested = true

func _physics_process(delta: float) -> void:
	if maze == null or main_ref == null:
		return

	repath_timer -= delta
	if repath_requested or repath_timer <= 0.0:
		_recompute_path()
		repath_timer = 0.65 + randf() * 0.25
		repath_requested = false

	var desired_follow := _path_follow_force()
	var separate := _separation_force()
	var wall_push := maze.get_wall_repulsion(global_position, 18.0) * 2.4
	var leader := _follow_leader_force()
	var reciprocal := _reciprocal_avoidance_force()
	var queue_force := _queue_braking_force()
	var congestion_force := _congestion_avoidance_force()

	var steer := Vector2.ZERO
	steer += desired_follow * 1.35
	steer += separate * 1.55
	steer += wall_push
	steer += leader * 1.1
	steer += reciprocal * 1.25
	steer += congestion_force * 1.0
	steer += queue_force

	if steer.length() > max_force:
		steer = steer.normalized() * max_force

	velocity += steer * delta

	var speed_limit := max_speed * queued_speed_factor
	var speed := velocity.length()
	if speed > speed_limit:
		velocity = velocity.normalized() * speed_limit

	velocity *= 0.975

	global_position += velocity * delta

	if velocity.length() > 6.0:
		rotation = velocity.angle()

	queue_redraw()

func _recompute_path() -> void:
	path = maze.find_path(global_position, main_ref.goal_position)
	path_index = 0

func _path_follow_force() -> Vector2:
	queued_speed_factor = 1.0
	if path.is_empty():
		return Vector2.ZERO

	while path_index < path.size() - 1 and global_position.distance_to(path[path_index]) < 10.0:
		path_index += 1

	var target := path[path_index]
	var cell := maze.world_to_cell(global_position)
	var target_cell := maze.world_to_cell(target)

	if cell == target_cell:
		target = maze.cell_to_world(target_cell)

	var desired := target - global_position
	if desired.length() < 0.001:
		return Vector2.ZERO

	last_desired_dir = desired.normalized()
	var desired_velocity := last_desired_dir * max_speed
	return desired_velocity - velocity

func _neighbors(max_dist: float) -> Array:
	var out := []
	for other in all_agents:
		if other == self or not is_instance_valid(other):
			continue
		var d := global_position.distance_to(other.global_position)
		if d < max_dist:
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
	return force.normalized() * max_speed - velocity

func _find_leader_ahead() -> HumanAgent:
	var best: HumanAgent = null
	var best_proj := 1e18
	var desired_dir := last_desired_dir if last_desired_dir.length() > 0.001 else Vector2.RIGHT
	for other in _neighbors(neighbor_radius):
		var rel :Vector2= other.global_position - global_position
		var dist :float = rel.length()
		if dist < 0.001:
			continue
		var proj := rel.dot(desired_dir)
		if proj <= 0.0:
			continue
		var side :float= abs(rel.cross(desired_dir))
		if side > 16.0:
			continue
		var other_dir :Vector2= other.last_desired_dir if other.last_desired_dir.length() > 0.001 else desired_dir
		if desired_dir.dot(other_dir) < corridor_cone_cos:
			continue
		if proj < best_proj:
			best_proj = proj
			best = other
	return best

func _follow_leader_force() -> Vector2:
	var leader := _find_leader_ahead()
	if leader == null:
		return Vector2.ZERO

	var leader_dir := leader.last_desired_dir if leader.last_desired_dir.length() > 0.001 else last_desired_dir
	var follow_point := leader.global_position - leader_dir * 18.0
	var desired := follow_point - global_position
	if desired.length() < 0.001:
		return Vector2.ZERO
	return desired.normalized() * max_speed - velocity

func _queue_braking_force() -> Vector2:
	var leader := _find_leader_ahead()
	if leader == null:
		queued_speed_factor = 1.0
		return Vector2.ZERO

	var rel := leader.global_position - global_position
	var forward_dist := rel.dot(last_desired_dir)
	if forward_dist < 12.0:
		queued_speed_factor = 0.15
		return -velocity * 2.8
	elif forward_dist < 24.0:
		queued_speed_factor = 0.4
		return -velocity * 1.8
	elif forward_dist < 38.0:
		queued_speed_factor = 0.7
		return -velocity * 0.8

	queued_speed_factor = 0.9
	return Vector2.ZERO

func _congestion_avoidance_force() -> Vector2:
	var my_cell := maze.world_to_cell(global_position)
	var density_here := maze.cell_density(all_agents, my_cell)
	if density_here <= 2:
		return Vector2.ZERO

	# pick the neighboring cell from the current path that is less crowded.
	var best_force := Vector2.ZERO
	var best_score := 1e18
	for n in maze.get_neighbors(my_cell):
		var score := float(maze.cell_density(all_agents, n))
		var center := maze.cell_to_world(n)
		score += center.distance_to(main_ref.goal_position) * 0.001
		if score < best_score:
			best_score = score
			best_force = (center - global_position).normalized() * max_speed - velocity
	return best_force * clamp((density_here - 2) / 3.0, 0.2, 1.0)

func _reciprocal_avoidance_force() -> Vector2:
	var force := Vector2.ZERO
	var count := 0
	for other in _neighbors(34.0):
		var rel_pos :Vector2= other.global_position - global_position
		var rel_vel :Vector2= other.velocity - velocity
		var dist := rel_pos.length()
		if dist < 0.001:
			continue

		var closing := rel_pos.dot(rel_vel)
		if closing >= 0.0:
			continue

		var ttc :float= -rel_pos.dot(rel_vel) / max(rel_vel.length_squared(), 0.001)
		if ttc > 0.0 and ttc < 0.9:
			var side_pref :float= sign(rel_pos.cross(last_desired_dir))
			if side_pref == 0.0:
				side_pref = -1.0 if agent_id % 2 == 0 else 1.0
			var lateral := rel_pos.orthogonal().normalized() * -side_pref
			force += lateral * ((0.9 - ttc) / 0.9)
			count += 1

	if count == 0:
		return Vector2.ZERO

	force /= float(count)
	return force.normalized() * max_speed - velocity

func _draw() -> void:
	# head
	draw_circle(Vector2(0, -7), 4.0, Color(0.94, 0.83, 0.72))
	# torso
	draw_line(Vector2(0, -3), Vector2(0, 8), body_color.darkened(0.35), 3.0)
	# arms
	draw_line(Vector2(0, 0), Vector2(-5, 4), body_color.darkened(0.25), 2.0)
	draw_line(Vector2(0, 0), Vector2(5, 4), body_color.darkened(0.25), 2.0)
	# legs
	draw_line(Vector2(0, 8), Vector2(-4, 14), body_color.darkened(0.25), 2.0)
	draw_line(Vector2(0, 8), Vector2(4, 14), body_color.darkened(0.25), 2.0)

	if debug_draw:
		draw_arc(Vector2.ZERO, neighbor_radius, 0.0, TAU, 48, Color(0.2, 0.75, 1.0, 0.28), 1.2)
		draw_arc(Vector2.ZERO, separation_radius, 0.0, TAU, 32, Color(1.0, 0.3, 0.25, 0.28), 1.1)
		draw_line(Vector2.ZERO, last_desired_dir * 24.0, Color(0.15, 0.9, 0.25, 0.9), 2.0)
		if path.size() > 1:
			for i in range(path_index, path.size() - 1):
				draw_line(to_local(path[i]), to_local(path[i + 1]), Color(0.15, 0.55, 0.15, 0.45), 1.4)
