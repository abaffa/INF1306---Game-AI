extends Node2D

const CELL := 32
const GRID_W := 40
const GRID_H := 24
const AGENT_COUNT := 30
const WALL := 1
const EMPTY := 0
const EXIT := 2
const FIRE := 3

const BASE_MAX_SPEED := 82.0
const NEIGHBOR_RADIUS := 44.0
const TIME_HORIZON := 0.9
const AGENT_RADIUS := 8.0
const WALL_MARGIN := 12.0

@onready var hud_label: Label = $HUD/Label

var rng := RandomNumberGenerator.new()
var grid: Array = []
var exits: Array[Vector2i] = []
var fire_cells: Dictionary = {}
var agents: Array = []
var show_debug := false
var paused := false
var elapsed := 0.0
var evacuated_count := 0
var base_fire_timer := 0.0
var distance_field: Dictionary = {}
var last_mouse_cell := Vector2i(-1, -1)

func _ready() -> void:
	rng.randomize()
	generate_world()
	spawn_agents()
	queue_redraw()

func generate_world() -> void:
	elapsed = 0.0
	evacuated_count = 0
	base_fire_timer = 0.0
	fire_cells.clear()
	distance_field.clear()
	grid.clear()
	exits.clear()
	for y in GRID_H:
		var row: Array[int] = []
		for x in GRID_W:
			var is_border := x == 0 or y == 0 or x == GRID_W - 1 or y == GRID_H - 1
			row.append(WALL if is_border else EMPTY)
		grid.append(row)
	# outer exits
	_set_exit(Vector2i(GRID_W / 2, 0))
	_set_exit(Vector2i(GRID_W / 2 - 1, 0))
	_set_exit(Vector2i(0, GRID_H / 2))
	_set_exit(Vector2i(0, GRID_H / 2 - 1))
	_set_exit(Vector2i(GRID_W - 1, GRID_H / 2))
	_set_exit(Vector2i(GRID_W - 1, GRID_H / 2 - 1))
	# vertical walls with doors
	for x in [8, 16, 24, 32]:
		var door_a := 3 + rng.randi_range(0, GRID_H - 7)
		var door_b := 3 + rng.randi_range(0, GRID_H - 7)
		for y in range(1, GRID_H - 1):
			if abs(y - door_a) <= 1 or abs(y - door_b) <= 1:
				continue
			if grid[y][x] != EXIT:
				grid[y][x] = WALL
	# horizontal walls with doors
	for y in [6, 12, 18]:
		var door_a2 := 3 + rng.randi_range(0, GRID_W - 7)
		var door_b2 := 3 + rng.randi_range(0, GRID_W - 7)
		for x in range(1, GRID_W - 1):
			if abs(x - door_a2) <= 1 or abs(x - door_b2) <= 1:
				continue
			if grid[y][x] != EXIT:
				grid[y][x] = WALL
	# internal obstacles / rooms
	for i in 8:
		var rx := rng.randi_range(2, GRID_W - 5)
		var ry := rng.randi_range(2, GRID_H - 5)
		var rw := rng.randi_range(2, 4)
		var rh := rng.randi_range(2, 4)
		for y in range(ry, min(ry + rh, GRID_H - 1)):
			for x in range(rx, min(rx + rw, GRID_W - 1)):
				if grid[y][x] == EMPTY:
					grid[y][x] = WALL
	ignite_random_sources(3)
	compute_distance_field()

func _set_exit(cell: Vector2i) -> void:
	grid[cell.y][cell.x] = EXIT
	exits.append(cell)

func spawn_agents() -> void:
	agents.clear()
	var used: Dictionary = {}
	var spawned := 0
	while spawned < AGENT_COUNT:
		var cell := Vector2i(rng.randi_range(2, GRID_W - 3), rng.randi_range(2, GRID_H - 3))
		if not is_walkable(cell):
			continue
		if fire_cells.has(cell):
			continue
		if used.has(cell):
			continue
		used[cell] = true
		var a := EvacAgent.new(spawned, cell_to_world(cell) + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6)))
		a.radius = AGENT_RADIUS
		a.max_speed = BASE_MAX_SPEED
		a.panic = rng.randf_range(0.05, 0.2)
		assign_path(a)
		agents.append(a)
		spawned += 1

func is_walkable(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= GRID_W or cell.y >= GRID_H:
		return false
	return grid[cell.y][cell.x] != WALL

func assign_path(agent) -> void:
	var start := world_to_cell(agent.position)
	var best_exit := find_best_exit(start)
	agent.goal_index = exits.find(best_exit)
	agent.path = astar(start, best_exit)
	agent.path_cursor = 0

func find_best_exit(start: Vector2i) -> Vector2i:
	var best_exit := exits[0]
	var best_cost := INF
	for e in exits:
		if distance_field.has(e) and distance_field[e].has(start):
			var d = distance_field[e][start]
			if d < best_cost:
				best_cost = d
				best_exit = e
		else:
			var h :float= abs(e.x - start.x) + abs(e.y - start.y)
			if h < best_cost:
				best_cost = h
				best_exit = e
	return best_exit

func compute_distance_field() -> void:
	distance_field.clear()
	for e in exits:
		var dist := {}
		var queue: Array[Vector2i] = [e]
		dist[e] = 0
		var head := 0
		while head < queue.size():
			var c: Vector2i = queue[head]
			head += 1
			for n in cell_neighbors(c):
				if not is_walkable(n):
					continue
				if fire_cells.has(n):
					continue
				if not dist.has(n):
					dist[n] = dist[c] + 1
					queue.append(n)
		distance_field[e] = dist

func astar(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	if start == goal:
		return [goal]
	var open: Array[Vector2i] = [start]
	var came := {}
	var g := {start: 0.0}
	var f := {start: heuristic(start, goal)}
	while not open.is_empty():
		var best_i := 0
		for i in range(1, open.size()):
			if f.get(open[i], INF) < f.get(open[best_i], INF):
				best_i = i
		var current: Vector2i = open[best_i]
		open.remove_at(best_i)
		if current == goal:
			return reconstruct_path(came, current)
		for n in cell_neighbors(current):
			if not is_walkable(n):
				continue
			if fire_cells.has(n):
				continue
			var tentative: float = g[current] + 1.0 + fire_cost(n)
			if tentative < g.get(n, INF):
				came[n] = current
				g[n] = tentative
				f[n] = tentative + heuristic(n, goal)
				if not open.has(n):
					open.append(n)
	return []

func reconstruct_path(came: Dictionary, current: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = [current]
	while came.has(current):
		current = came[current]
		path.push_front(current)
	return path

func heuristic(a: Vector2i, b: Vector2i) -> float:
	return abs(a.x - b.x) + abs(a.y - b.y)

func cell_neighbors(cell: Vector2i) -> Array[Vector2i]:
	return [cell + Vector2i(1, 0), cell + Vector2i(-1, 0), cell + Vector2i(0, 1), cell + Vector2i(0, -1)]

func fire_cost(cell: Vector2i) -> float:
	var penalty := 0.0
	for f in fire_cells.keys():
		var d :float= abs(f.x - cell.x) + abs(f.y - cell.y)
		if d <= 3:
			penalty += (4 - d) * 4.0
	return penalty

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		paused = !paused
	elif event.is_action_pressed("reset"):
		generate_world()
		spawn_agents()
	elif event.is_action_pressed("debug_view"):
		show_debug = !show_debug
	elif event.is_action_pressed("ignite"):
		ignite_random_sources(1)
		compute_distance_field()
		for a in agents:
			if not a.evacuated:
				assign_path(a)
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := world_to_cell(event.position)
		if is_inside(cell) and grid[cell.y][cell.x] == EMPTY:
			fire_cells[cell] = 1.0
			compute_distance_field()
			for a in agents:
				if not a.evacuated:
					assign_path(a)
			queue_redraw()

func _process(delta: float) -> void:
	if paused:
		update_hud()
		return
	elapsed += delta
	base_fire_timer += delta
	if base_fire_timer >= 1.6:
		base_fire_timer = 0.0
		spread_fire()
		compute_distance_field()
	for a in agents:
		if a.evacuated:
			continue
		if a.path.is_empty() or a.path_cursor >= a.path.size() or path_blocked(a):
			assign_path(a)
		update_preferred_velocity(a)
	var new_vels := []
	for i in agents.size():
		var a = agents[i]
		if a.evacuated:
			new_vels.append(Vector2.ZERO)
			continue
		new_vels.append(compute_rvo_velocity(i, delta))
	for i in agents.size():
		var a = agents[i]
		if a.evacuated:
			continue
		a.velocity = a.velocity.lerp(new_vels[i], 0.35)
		a.position += a.velocity * delta
		resolve_wall_penetration(a)
		check_agent_status(a)
	update_hud()
	queue_redraw()

func path_blocked(agent) -> bool:
	for i in range(agent.path_cursor, min(agent.path_cursor + 4, agent.path.size())):
		if fire_cells.has(agent.path[i]):
			return true
	return false

func update_preferred_velocity(agent) -> void:
	var cell := world_to_cell(agent.position)
	var fire_pressure := local_fire_pressure(agent.position)
	agent.panic = clamp(agent.panic * 0.98 + fire_pressure * 0.18, 0.0, 0.4) #1
	agent.max_speed = BASE_MAX_SPEED * (1.0 + 0.65 * agent.panic)
	if agent.path.is_empty():
		agent.pref_velocity = Vector2.ZERO
		return
	while agent.path_cursor < agent.path.size() - 1 and agent.position.distance_to(cell_to_world(agent.path[agent.path_cursor])) < 10.0:
		agent.path_cursor += 1
	var target_world := cell_to_world(agent.path[agent.path_cursor])
	var desired :Vector2= (target_world - agent.position)
	if desired.length() > 0.001:
		desired = desired.normalized() * agent.max_speed
	var fire_avoid :Vector2= fire_repulsion(agent.position) * (70.0 + 80.0 * agent.panic)
	agent.pref_velocity = desired + fire_avoid
	if agent.pref_velocity.length() > agent.max_speed:
		agent.pref_velocity = agent.pref_velocity.normalized() * agent.max_speed
	if cell == agent.path.back():
		agent.pref_velocity = (cell_to_world(find_best_exit(cell)) - agent.position).normalized() * agent.max_speed

func compute_rvo_velocity(index: int, delta: float) -> Vector2:
	var a = agents[index]
	var candidate :Vector2= a.pref_velocity
	var correction := Vector2.ZERO
	for j in agents.size():
		if j == index:
			continue
		var b = agents[j]
		if b.evacuated:
			continue
		var offset :Vector2= b.position - a.position
		var dist :float= offset.length()
		if dist <= 0.001 or dist > NEIGHBOR_RADIUS:
			continue
		var combined :float= a.radius + b.radius + 3.0
		var rel_vel :Vector2= candidate - b.velocity
		var future_offset := offset + rel_vel * TIME_HORIZON
		var future_dist := future_offset.length()
		if dist < combined:
			correction += -offset.normalized() * ((combined - dist) / max(delta, 0.001))
		elif future_dist < combined * 1.2:
			var tangent := Vector2(-offset.y, offset.x).normalized()
			var side :int= sign(tangent.dot(rel_vel))
			if side == 0:
				side = -1 if a.id % 2 == 0 else 1
			correction += tangent * side * (combined * 14.0 / TIME_HORIZON)
			correction += -future_offset.normalized() * ((combined * 1.2 - future_dist) * 18.0)
	candidate += correction * 0.5
	candidate += wall_avoidance_velocity(a.position)
	var speed := candidate.length()
	if speed > a.max_speed:
		candidate = candidate / speed * a.max_speed
	return candidate

func wall_avoidance_velocity(pos: Vector2) -> Vector2:
	var result := Vector2.ZERO
	var cell := world_to_cell(pos)
	for y in range(cell.y - 1, cell.y + 2):
		for x in range(cell.x - 1, cell.x + 2):
			var c := Vector2i(x, y)
			if not is_inside(c):
				continue
			if grid[c.y][c.x] == WALL:
				var rect := Rect2(Vector2(c.x * CELL, c.y * CELL), Vector2(CELL, CELL))
				var nearest := pos.clamp(rect.position, rect.position + rect.size)
				var diff := pos - nearest
				var d := diff.length()
				if d < WALL_MARGIN and d > 0.001:
					result += diff.normalized() * ((WALL_MARGIN - d) * 12.0)
	return result

func resolve_wall_penetration(agent) -> void:
	var cell := world_to_cell(agent.position)
	for y in range(cell.y - 1, cell.y + 2):
		for x in range(cell.x - 1, cell.x + 2):
			var c := Vector2i(x, y)
			if not is_inside(c):
				continue
			if grid[c.y][c.x] != WALL:
				continue
			var rect := Rect2(Vector2(c.x * CELL, c.y * CELL), Vector2(CELL, CELL))
			var nearest :Vector2= agent.position.clamp(rect.position, rect.position + rect.size)
			var diff :Vector2= agent.position - nearest
			var d :float = diff.length()
			if d < agent.radius and d > 0.001:
				agent.position += diff.normalized() * (agent.radius - d)
			elif d <= 0.001:
				agent.position += Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * agent.radius

func check_agent_status(agent) -> void:
	var cell := world_to_cell(agent.position)
	if not is_inside(cell):
		agent.evacuated = true
		evacuated_count += 1
		return
	if grid[cell.y][cell.x] == EXIT:
		agent.evacuated = true
		evacuated_count += 1
		return
	if fire_cells.has(cell):
		assign_path(agent)

func local_fire_pressure(pos: Vector2) -> float:
	var pressure := 0.0
	for f in fire_cells.keys():
		var d := pos.distance_to(cell_to_world(f))
		if d < 120.0:
			pressure += (120.0 - d) / 120.0
	return clamp(pressure, 0.0, 1.0)

func fire_repulsion(pos: Vector2) -> Vector2:
	var rep := Vector2.ZERO
	for f in fire_cells.keys():
		var fp := cell_to_world(f)
		var diff := pos - fp
		var d := diff.length()
		if d < 128.0 and d > 0.001:
			rep += diff.normalized() * (1.0 / max(d, 8.0)) * 220.0
	return rep

func ignite_random_sources(count: int) -> void:
	var added := 0
	var tries := 0
	while added < count and tries < 100:
		tries += 1
		var c := Vector2i(rng.randi_range(3, GRID_W - 4), rng.randi_range(3, GRID_H - 4))
		if grid[c.y][c.x] != EMPTY:
			continue
		if near_exit(c):
			continue
		fire_cells[c] = 1.0
		added += 1

func near_exit(c: Vector2i) -> bool:
	for e in exits:
		if abs(e.x - c.x) + abs(e.y - c.y) < 4:
			return true
	return false

func spread_fire() -> void:
	var new_fires: Array[Vector2i] = []
	for c in fire_cells.keys():
		for n in cell_neighbors(c):
			if not is_inside(n):
				continue
			if grid[n.y][n.x] != EMPTY:
				continue
			if near_exit(n):
				continue
			if fire_cells.has(n):
				continue
			var chance := 0.10
			for nn in cell_neighbors(n):
				if fire_cells.has(nn):
					chance += 0.08
			if rng.randf() < chance:
				new_fires.append(n)
	for nf in new_fires:
		fire_cells[nf] = 1.0

func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * CELL + CELL * 0.5, cell.y * CELL + CELL * 0.5)

func world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / CELL), floori(pos.y / CELL))

func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GRID_W and cell.y < GRID_H

func update_hud() -> void:
	var active_fire := fire_cells.size()
	hud_label.text = "Evacuação de incêndio com A* global + RVO/ORCA simplificado\n"
	hud_label.text += "Agentes: %d   Evacuados: %d/%d   Fogo: %d células   Tempo: %.1fs\n" % [agents.size(), evacuated_count, AGENT_COUNT, active_fire, elapsed]
	hud_label.text += "Controles: P pausa | R reinicia | V debug | F novo foco de fogo | clique esquerdo adiciona fogo\n"
	hud_label.text += "Observação: o desvio local implementa uma aproximação didática inspirada em RVO/ORCA, não um ORCA matematicamente completo."

func _draw() -> void:
	# grid
	for y in GRID_H:
		for x in GRID_W:
			var rect := Rect2(x * CELL, y * CELL, CELL, CELL)
			var value :int= grid[y][x]
			match value:
				WALL:
					draw_rect(rect, Color(0.18, 0.20, 0.24), true)
				EXIT:
					draw_rect(rect, Color(0.16, 0.45, 0.18), true)
				_:
					draw_rect(rect, Color(0.93, 0.93, 0.95), true)
			draw_rect(rect, Color(0.78, 0.78, 0.82, 0.25), false, 1.0)
	for c in fire_cells.keys():
		var rectf := Rect2(c.x * CELL + 3, c.y * CELL + 3, CELL - 6, CELL - 6)
		draw_rect(rectf, Color(1.0, 0.45, 0.1, 0.95), true)
		draw_arc(cell_to_world(c), 9.0, 0.0, TAU, 16, Color(1.0, 0.9, 0.2), 2.0)
	for a in agents:
		if a.evacuated:
			continue
		var heading :Vector2= a.velocity.normalized() if a.velocity.length() > 0.01 else Vector2.RIGHT
		var side := Vector2(-heading.y, heading.x)
		var p1 :Vector2= a.position + heading * 11.0
		var p2 :Vector2= a.position - heading * 9.0 + side * 6.0
		var p3 :Vector2= a.position - heading * 9.0 - side * 6.0
		draw_colored_polygon(PackedVector2Array([p1, p2, p3]), a.color)
		if a.panic > 0.55:
			draw_arc(a.position, 12.0 + 6.0 * a.panic, 0.0, TAU, 24, Color(1.0, 0.1, 0.1, 0.55), 2.0)
		if show_debug:
			draw_circle(a.position, NEIGHBOR_RADIUS, Color(0.1, 0.3, 0.9, 0.08))
			draw_line(a.position, a.position + a.pref_velocity * 0.25, Color(0.1, 0.7, 0.2), 2.0)
			draw_line(a.position, a.position + a.velocity * 0.25, Color(0.0, 0.0, 0.0), 2.0)
			for i in range(a.path_cursor, min(a.path_cursor + 5, a.path.size())):
				draw_circle(cell_to_world(a.path[i]), 4.0, Color(0.15, 0.15, 0.15, 0.7))
