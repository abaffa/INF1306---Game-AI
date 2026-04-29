extends Node2D
class_name Maze

const COLS := 20
const ROWS := 11
const CELL := 56.0
const WALL := 6.0

var walls: Array[Rect2] = []
var horizontal_walls: Array = []
var vertical_walls: Array = []
var visited := []
var target_position := Vector2.ZERO

func _ready() -> void:
	generate()

func generate() -> void:
	horizontal_walls.clear()
	vertical_walls.clear()
	visited.clear()
	walls.clear()
	for y in ROWS + 1:
		horizontal_walls.append([])
		for x in COLS:
			horizontal_walls[y].append(true)
	for y in ROWS:
		vertical_walls.append([])
		visited.append([])
		for x in COLS + 1:
			vertical_walls[y].append(true)
		for x in COLS:
			visited[y].append(false)
	_carve(Vector2i(0, 0))
	# entrance and exit
	vertical_walls[0][0] = false
	vertical_walls[ROWS - 1][COLS] = false
	_rebuild_rects()
	target_position = cell_to_world(Vector2i(COLS - 1, ROWS - 1))
	queue_redraw()

func _carve(c: Vector2i) -> void:
	visited[c.y][c.x] = true
	var dirs = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
	dirs.shuffle()
	for d in dirs:
		var n :Vector2 = c + d
		if n.x < 0 or n.y < 0 or n.x >= COLS or n.y >= ROWS:
			continue
		if visited[n.y][n.x]:
			continue
		if d == Vector2i.RIGHT:
			vertical_walls[c.y][c.x + 1] = false
		elif d == Vector2i.LEFT:
			vertical_walls[c.y][c.x] = false
		elif d == Vector2i.DOWN:
			horizontal_walls[c.y + 1][c.x] = false
		elif d == Vector2i.UP:
			horizontal_walls[c.y][c.x] = false
		_carve(n)

func _rebuild_rects() -> void:
	walls.clear()
	for y in ROWS + 1:
		for x in COLS:
			if horizontal_walls[y][x]:
				walls.append(Rect2(x * CELL, y * CELL - WALL * 0.5, CELL, WALL))
	for y in ROWS:
		for x in COLS + 1:
			if vertical_walls[y][x]:
				walls.append(Rect2(x * CELL - WALL * 0.5, y * CELL, WALL, CELL))

func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * CELL, (cell.y + 0.5) * CELL)

func world_to_cell(pos: Vector2) -> Vector2i:
	var c = Vector2i(floor(pos.x / CELL), floor(pos.y / CELL))
	c.x = clamp(c.x, 0, COLS - 1)
	c.y = clamp(c.y, 0, ROWS - 1)
	return c

func is_open_between(a: Vector2i, b: Vector2i) -> bool:
	var d := b - a
	if abs(d.x) + abs(d.y) != 1:
		return false
	if d == Vector2i.RIGHT:
		return not vertical_walls[a.y][a.x + 1]
	elif d == Vector2i.LEFT:
		return not vertical_walls[a.y][a.x]
	elif d == Vector2i.DOWN:
		return not horizontal_walls[a.y + 1][a.x]
	elif d == Vector2i.UP:
		return not horizontal_walls[a.y][a.x]
	return false

func get_neighbors(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		var n :Vector2i= cell + d
		if n.x < 0 or n.y < 0 or n.x >= COLS or n.y >= ROWS:
			continue
		if is_open_between(cell, n):
			out.append(n)
	return out

func find_path(start_pos: Vector2, end_pos: Vector2) -> PackedVector2Array:
	var start := world_to_cell(start_pos)
	var goal := world_to_cell(end_pos)
	var frontier: Array[Vector2i] = [start]
	var came_from := {}
	var cost_so_far := {}
	came_from[start] = start
	cost_so_far[start] = 0

	while not frontier.is_empty():
		frontier.sort_custom(func(a: Vector2i, b: Vector2i):
			return (cost_so_far[a] + _heuristic(a, goal)) < (cost_so_far[b] + _heuristic(b, goal))
		)
		var current: Vector2i = frontier.pop_front()
		if current == goal:
			break
		for nxt in get_neighbors(current):
			var new_cost: int = cost_so_far[current] + 1
			if not cost_so_far.has(nxt) or new_cost < cost_so_far[nxt]:
				cost_so_far[nxt] = new_cost
				came_from[nxt] = current
				if not frontier.has(nxt):
					frontier.append(nxt)

	var path := PackedVector2Array()
	if not came_from.has(goal):
		path.append(end_pos)
		return path
	var cur: Vector2i = goal
	while cur != start:
		path.insert(0,cell_to_world(cur))
		cur = came_from[cur]
	path.insert(0,cell_to_world(start))
	path[path.size() - 1] = end_pos
	return path

func _heuristic(a: Vector2i, b: Vector2i) -> int:
	return abs(a.x - b.x) + abs(a.y - b.y)

func get_wall_force(pos: Vector2, radius: float) -> Vector2:
	var force := Vector2.ZERO
	for rect in walls:
		var nearest := Vector2(
			clamp(pos.x, rect.position.x, rect.position.x + rect.size.x),
			clamp(pos.y, rect.position.y, rect.position.y + rect.size.y)
		)
		var away := pos - nearest
		var dist := away.length()
		if dist > 0.001 and dist < radius:
			force += away.normalized() * ((radius - dist) / radius)
	return force

func _draw() -> void:
	# floor
	draw_rect(Rect2(Vector2.ZERO, Vector2(COLS * CELL, ROWS * CELL)), Color(0.94, 0.93, 0.89), true)
	# target room marker
	draw_circle(target_position, 12.0, Color(0.2, 0.65, 0.3, 0.9))
	for rect in walls:
		draw_rect(rect, Color(0.18, 0.18, 0.22), true)
