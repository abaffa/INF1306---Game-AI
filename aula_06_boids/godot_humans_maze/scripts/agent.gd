extends Node2D
class_name HumanAgent

var maze: Maze
var main_ref: Node
var velocity := Vector2.ZERO
var max_speed := 85.0
var max_force := 170.0
var neighbor_radius := 52.0
var separation_radius := 22.0
var path: PackedVector2Array = PackedVector2Array()
var path_index := 0
var repath_timer := 0.0
var debug_draw := false
var body_color := Color(0.25, 0.45, 0.8)
var agent_id := 0

func setup(id_num: int, maze_ref: Maze, root_ref: Node, start_pos: Vector2) -> void:
	agent_id = id_num
	maze = maze_ref
	main_ref = root_ref
	global_position = start_pos
	rotation = randf() * TAU
	body_color = Color.from_hsv(randf() * 0.08 + 0.55, 0.35, 0.9)
	recompute_path()

func _physics_process(delta: float) -> void:
	if maze == null or main_ref == null:
		return
	repath_timer -= delta
	if repath_timer <= 0.0:
		recompute_path()
		path_index = min(path_index, max(path.size() - 1, 0))
		repath_timer = 0.8 + randf() * 0.3

	var steer := Vector2.ZERO
	steer += _seek_path() * 1.15
	steer += _separate() * 1.8
	steer += _align() * 0.55
	steer += _cohesion() * 0.35
	steer += maze.get_wall_force(global_position, 18.0) * 2.8

	if steer.length() > max_force:
		steer = steer.normalized() * max_force
	velocity += steer * delta
	if velocity.length() > max_speed:
		velocity = velocity.normalized() * max_speed
	velocity *= 0.985
	global_position += velocity * delta
	if velocity.length() > 8.0:
		rotation = velocity.angle()
	queue_redraw()

func recompute_path() -> void:
	path = maze.find_path(global_position, main_ref.goal_position)
	path_index = 0

func _seek_path() -> Vector2:
	if path.is_empty():
		return Vector2.ZERO
	while path_index < path.size() - 1 and global_position.distance_to(path[path_index]) < 12.0:
		path_index += 1
	var target := path[path_index]
	var desired := (target - global_position)
	if desired.length() < 0.001:
		return Vector2.ZERO
	desired = desired.normalized() * max_speed
	return desired - velocity

func _neighbors() -> Array:
	var out := []
	for child in main_ref.agents_node.get_children():
		if child == self:
			continue
		var d := global_position.distance_to(child.global_position)
		if d < neighbor_radius:
			out.append(child)
	return out

func _separate() -> Vector2:
	var force := Vector2.ZERO
	var count := 0
	for other in _neighbors():
		var diff :Vector2= global_position - other.global_position
		var d :float = diff.length()
		if d > 0.001 and d < separation_radius:
			force += diff.normalized() / max(d, 1.0)
			count += 1
	if count == 0:
		return Vector2.ZERO
	force /= float(count)
	if force.length() > 0.001:
		force = force.normalized() * max_speed - velocity
	return force

func _align() -> Vector2:
	var avg := Vector2.ZERO
	var count := 0
	for other in _neighbors():
		avg += other.velocity
		count += 1
	if count == 0:
		return Vector2.ZERO
	avg /= float(count)
	if avg.length() < 0.001:
		return Vector2.ZERO
	avg = avg.normalized() * max_speed
	return avg - velocity

func _cohesion() -> Vector2:
	var center := Vector2.ZERO
	var count := 0
	for other in _neighbors():
		center += other.global_position
		count += 1
	if count == 0:
		return Vector2.ZERO
	center /= float(count)
	var desired := center - global_position
	if desired.length() < 0.001:
		return Vector2.ZERO
	desired = desired.normalized() * max_speed
	return desired - velocity

func _draw() -> void:
	# body
	draw_circle(Vector2.ZERO, 8.0, body_color)
	draw_circle(Vector2(0, -9), 4.0, Color(0.95, 0.84, 0.72))
	draw_line(Vector2(0, -2), Vector2(0, 9), Color(0.1, 0.12, 0.16), 2.0)
	draw_line(Vector2(0, 5), Vector2(-5, 12), Color(0.1, 0.12, 0.16), 2.0)
	draw_line(Vector2(0, 5), Vector2(5, 12), Color(0.1, 0.12, 0.16), 2.0)
	draw_line(Vector2(0, 1), Vector2(-6, 6), Color(0.1, 0.12, 0.16), 2.0)
	draw_line(Vector2(0, 1), Vector2(6, 6), Color(0.1, 0.12, 0.16), 2.0)
	if debug_draw:
		draw_arc(Vector2.ZERO, neighbor_radius, 0, TAU, 36, Color(0.2, 0.9, 0.95, 0.18), 1.2)
		draw_arc(Vector2.ZERO, separation_radius, 0, TAU, 24, Color(1, 0.35, 0.3, 0.2), 1.0)
		if path.size() > 1:
			for i in range(path_index, path.size() - 1):
				draw_line(to_local(path[i]), to_local(path[i + 1]), Color(0.15, 0.65, 0.2, 0.5), 1.5)
