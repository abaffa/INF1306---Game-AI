extends Node2D
class_name HumanAgent
var maze: Maze
var main_ref: Node
var velocity := Vector2.ZERO
var max_speed := 78.0
var max_force := 120.0
var neighbor_radius := 36.0
var separation_radius := 18.0
var path: PackedVector2Array = PackedVector2Array()
var path_index := 0
var repath_timer := 0.0
var debug_draw := false
var body_color := Color(0.25, 0.45, 0.8)
var personal_offset := Vector2.ZERO
func setup(_id_num: int, maze_ref: Maze, root_ref: Node, start_pos: Vector2) -> void:
	maze = maze_ref; main_ref = root_ref; global_position = start_pos
	rotation = randf() * TAU
	body_color = Color.from_hsv(randf() * 0.08 + 0.55, 0.35, 0.9)
	personal_offset = Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
	recompute_path()
func _physics_process(delta: float) -> void:
	if maze == null or main_ref == null: return
	repath_timer -= delta
	if repath_timer <= 0.0:
		recompute_path()
		repath_timer = 1.2 + randf() * 0.4
	var steer := Vector2.ZERO
	steer += _seek_path() * 1.35
	steer += _separate() * 1.9
	steer += maze.get_wall_force(global_position, 16.0) * 2.4
	if steer.length() > max_force: steer = steer.normalized() * max_force
	velocity += steer * delta
	var speed := velocity.length()
	if speed > max_speed:
		velocity = velocity.normalized() * max_speed
	elif speed < 18.0 and path_index < path.size():
		var kick := _path_direction()
		if kick != Vector2.ZERO: velocity += kick * 22.0 * delta
	velocity = velocity.move_toward(Vector2.ZERO, 18.0 * delta)
	global_position += velocity * delta
	if velocity.length() > 4.0: rotation = velocity.angle()
	queue_redraw()
func recompute_path() -> void:
	path = maze.find_path(global_position, main_ref.goal_position)
	path_index = 0
func _path_direction() -> Vector2:
	if path.is_empty() or path_index >= path.size(): return Vector2.ZERO
	var target := path[path_index] + personal_offset
	var desired := target - global_position
	if desired.length() < 0.001: return Vector2.ZERO
	return desired.normalized()
func _seek_path() -> Vector2:
	if path.is_empty(): return Vector2.ZERO
	while path_index < path.size() - 1 and global_position.distance_to(path[path_index]) < 10.0: path_index += 1
	var target := path[path_index] + personal_offset
	if path_index == path.size() - 1: target = path[path_index]
	var desired := target - global_position
	var dist := desired.length()
	if dist < 0.001: return Vector2.ZERO
	var desired_speed := max_speed
	if path_index == path.size() - 1:
		desired_speed = clamp(dist * 2.2, 0.0, max_speed)
	elif dist < 22.0:
		desired_speed = clamp(30.0 + dist * 2.0, 30.0, max_speed)
	desired = desired.normalized() * desired_speed
	return desired - velocity
func _neighbors() -> Array:
	var out := []
	for child in main_ref.agents_node.get_children():
		if child == self: continue
		var d := global_position.distance_to(child.global_position)
		if d < neighbor_radius: out.append(child)
	return out
func _separate() -> Vector2:
	var force := Vector2.ZERO
	var count := 0
	for other in _neighbors():
		var diff :Vector2 = global_position - other.global_position
		var d :float = diff.length()
		if d > 0.001 and d < separation_radius:
			force += diff.normalized() * ((separation_radius - d) / separation_radius)
			count += 1
	if count == 0: return Vector2.ZERO
	force /= float(count)
	if force.length() > 0.001: force = force.normalized() * max_speed - velocity
	return force
func _draw() -> void:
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
