extends Node2D

const CELL_SIZE := 48
const GRID_WIDTH := 20
const GRID_HEIGHT := 12
const AGENT_SPEED := 220.0

const GRID_COLOR := Color(0.25, 0.25, 0.32)
const FREE_COLOR := Color(0.14, 0.14, 0.18)
const BLOCKED_COLOR := Color(0.40, 0.18, 0.18)
const START_COLOR := Color(0.15, 0.45, 0.20)
const GOAL_COLOR := Color(0.15, 0.30, 0.55)
const PATH_COLOR := Color(1.0, 0.82, 0.20, 0.95)
const AGENT_COLOR := Color(0.95, 0.95, 1.0)
const TEXT_COLOR := Color(0.92, 0.92, 0.95)

@onready var info_label: Label = $HUD/InfoLabel
@onready var legend_label: Label = $HUD/LegendLabel

var astar := AStarGrid2D.new()
var blocked := {}
var path_world: PackedVector2Array = PackedVector2Array()
var path_cells: Array[Vector2i] = []
var agent_cell := Vector2i(1, 1)
var goal_cell := Vector2i(12, 7)
var agent_position_world := Vector2.ZERO
var current_path_index := 0
var reached_goal := true

func _ready() -> void:
	_setup_astar()
	_build_demo_obstacles()
	agent_position_world = _cell_center(agent_cell)
	_rebuild_graph()
	_request_path(goal_cell)
	_update_labels()
	queue_redraw()


func _process(delta: float) -> void:
	_follow_path(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var cell := _mouse_to_cell(event.position)
		if not _is_inside(cell):
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if blocked.has(cell):
				return
			goal_cell = cell
			_request_path(goal_cell)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if cell == agent_cell or cell == goal_cell:
				return
			_toggle_obstacle(cell)
			_rebuild_graph()
			_request_path(goal_cell)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				blocked.clear()
				_build_demo_obstacles()
				_rebuild_graph()
				_request_path(goal_cell)
			KEY_C:
				blocked.clear()
				_rebuild_graph()
				_request_path(goal_cell)
		_update_labels()
		queue_redraw()


func _setup_astar() -> void:
	astar.region = Rect2i(0, 0, GRID_WIDTH, GRID_HEIGHT)
	astar.cell_size = Vector2(CELL_SIZE, CELL_SIZE)
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER


func _build_demo_obstacles() -> void:
	for x in range(4, 15):
		if x == 9:
			continue
		blocked[Vector2i(x, 3)] = true
	for y in range(5, 10):
		if y == 7:
			continue
		blocked[Vector2i(6, y)] = true
	for x in range(10, 18):
		if x == 14:
			continue
		blocked[Vector2i(x, 8)] = true
	for y in range(1, 6):
		if y == 2:
			continue
		blocked[Vector2i(15, y)] = true


func _rebuild_graph() -> void:
	astar.update()
	for y in range(GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			var cell := Vector2i(x, y)
			astar.set_point_solid(cell, blocked.has(cell))


func _request_path(target_cell: Vector2i) -> void:
	if blocked.has(target_cell):
		path_cells.clear()
		path_world = PackedVector2Array()
		current_path_index = 0
		reached_goal = true
		_update_labels("Destino bloqueado.")
		queue_redraw()
		return

	path_cells = astar.get_id_path(agent_cell, target_cell)
	path_world = PackedVector2Array()
	for cell in path_cells:
		path_world.append(_cell_center(cell))
	current_path_index = 1 if path_world.size() > 1 else 0
	reached_goal = path_world.size() <= 1
	if path_world.is_empty():
		_update_labels("Sem caminho disponível. Remova um obstáculo ou escolha outro destino.")
	else:
		_update_labels()
	queue_redraw()


func _follow_path(delta: float) -> void:
	if reached_goal or path_world.is_empty() or current_path_index >= path_world.size():
		return

	var target := path_world[current_path_index]
	var to_target := target - agent_position_world
	var distance := to_target.length()
	if distance < 1.5:
		agent_position_world = target
		agent_cell = _world_to_cell(agent_position_world)
		current_path_index += 1
		if current_path_index >= path_world.size():
			reached_goal = true
			agent_cell = goal_cell
			_update_labels("Destino alcançado.")
		queue_redraw()
		return

	var step : float = min(distance, AGENT_SPEED * delta)
	agent_position_world += to_target.normalized() * step
	queue_redraw()


func _toggle_obstacle(cell: Vector2i) -> void:
	if blocked.has(cell):
		blocked.erase(cell)
	else:
		blocked[cell] = true


func _mouse_to_cell(mouse_pos: Vector2) -> Vector2i:
	return Vector2i(floor(mouse_pos.x / CELL_SIZE), floor(mouse_pos.y / CELL_SIZE))


func _world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(floor(pos.x / CELL_SIZE), floor(pos.y / CELL_SIZE))


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * CELL_SIZE, (cell.y + 0.5) * CELL_SIZE)


func _is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GRID_WIDTH and cell.y < GRID_HEIGHT


func _update_labels(status: String = "Clique esquerdo: novo destino") -> void:
	info_label.modulate = TEXT_COLOR
	legend_label.modulate = TEXT_COLOR
	var cost_text := "Custo do caminho: %d" % max(path_cells.size() - 1, 0)
	var heuristic_text := "Heurística: Manhattan (grid 4-direções)"
	var status_text := "Status: %s" % status
	info_label.text = "Projeto introdutório de Pathfinding (A* em grid)\n%s | %s\n%s" % [cost_text, heuristic_text, status_text]
	legend_label.text = "Controles: [Clique esquerdo] destino | [Clique direito] alterna obstáculo | [R] cenário demo | [C] limpa obstáculos\nCores: verde=início, azul=destino, amarelo=caminho, vermelho=obstáculo."


func _draw() -> void:
	_draw_grid()
	_draw_path()
	_draw_agent()


func _draw_grid() -> void:
	for y in range(GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			var cell := Vector2i(x, y)
			var rect := Rect2(Vector2(x * CELL_SIZE, y * CELL_SIZE), Vector2(CELL_SIZE, CELL_SIZE))
			var color := FREE_COLOR
			if blocked.has(cell):
				color = BLOCKED_COLOR
			if cell == goal_cell:
				color = GOAL_COLOR
			if cell == agent_cell:
				color = START_COLOR
			draw_rect(rect, color, true)
			draw_rect(rect, GRID_COLOR, false, 1.0)


func _draw_path() -> void:
	if path_world.size() < 2:
		return
	for i in range(path_world.size() - 1):
		draw_line(path_world[i], path_world[i + 1], PATH_COLOR, 5.0)
	for point in path_world:
		draw_circle(point, 6.0, PATH_COLOR)


func _draw_agent() -> void:
	draw_circle(agent_position_world, CELL_SIZE * 0.22, AGENT_COLOR)
	if not reached_goal and current_path_index < path_world.size():
		draw_line(agent_position_world, path_world[current_path_index], Color(0.7, 0.9, 1.0, 0.7), 2.0)
