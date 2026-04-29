extends Node2D

const CELL_SIZE := 48
const GRID_WIDTH := 20
const GRID_HEIGHT := 12
const MAP_SIZE := Vector2(GRID_WIDTH * CELL_SIZE, GRID_HEIGHT * CELL_SIZE)
const AGENT_SPEED := 220.0
const NODE_SELECT_RADIUS := 26.0

const GRID_COLOR := Color(0.25, 0.25, 0.32)
const FREE_COLOR := Color(0.14, 0.14, 0.18)
const BLOCKED_COLOR := Color(0.40, 0.18, 0.18)
const START_COLOR := Color(0.15, 0.45, 0.20)
const GOAL_COLOR := Color(0.15, 0.30, 0.55)
const PATH_COLOR := Color(1.0, 0.82, 0.20, 0.95)
const AGENT_COLOR := Color(0.95, 0.95, 1.0)
const TEXT_COLOR := Color(0.92, 0.92, 0.95)
const GRAPH_EDGE_COLOR := Color(0.55, 0.66, 0.82, 0.55)
const GRAPH_NODE_COLOR := Color(0.74, 0.80, 0.92, 0.95)
const GRAPH_DISABLED_EDGE_COLOR := Color(0.42, 0.18, 0.18, 0.65)
const GRAPH_DISABLED_NODE_COLOR := Color(0.55, 0.25, 0.25, 0.9)
const NAV_FILL_COLOR := Color(0.14, 0.22, 0.20, 0.95)
const NAV_EDGE_COLOR := Color(0.30, 0.72, 0.62, 0.95)
const WALL_COLOR := Color(0.32, 0.14, 0.14)
const PANEL_BG_COLOR := Color(0.10, 0.10, 0.12)

@onready var info_label: Label = $HUD/InfoLabel
@onready var legend_label: Label = $HUD/LegendLabel

# Layout
var full_map_rect := Rect2(Vector2(40, 190), MAP_SIZE)
var compare_grid_rect := Rect2(Vector2(20, 250), Vector2(400, 240))
var compare_graph_rect := Rect2(Vector2(440, 250), Vector2(400, 240))
var compare_nav_rect := Rect2(Vector2(860, 250), Vector2(400, 240))

# Shared mode
enum ViewMode { GRID, GRAPH, NAVMESH, COMPARE }
var view_mode: int = ViewMode.GRID

# Grid state
var astar_grid := AStarGrid2D.new()
var blocked := {}
var grid_agent_cell := Vector2i(1, 1)
var grid_goal_cell := Vector2i(12, 7)
var grid_agent_pos := Vector2.ZERO
var grid_path_world: PackedVector2Array = PackedVector2Array()
var grid_path_cells: Array[Vector2i] = []
var grid_path_index := 0
var grid_reached_goal := true

# Graph state
var graph_astar := AStar2D.new()
var graph_positions: Dictionary = {}
var graph_disabled_nodes := {}
var graph_disabled_edges := {}
var graph_current_agent_id := 0
var graph_goal_id := 8
var graph_node_ids: Array[int] = []
var graph_agent_pos := Vector2.ZERO
var graph_path_world: PackedVector2Array = PackedVector2Array()
var graph_path_index := 0
var graph_reached_goal := true

# NavMesh state
var nav_regions: Array[NavigationRegion2D] = []
var nav_polygons: Array[PackedVector2Array] = []
var nav_walls: Array[Rect2] = []
var nav_start_position := Vector2(90, 680)
var nav_goal_position := Vector2(930, 140)
var nav_agent_pos := Vector2.ZERO
var nav_path_world: PackedVector2Array = PackedVector2Array()
var nav_path_index := 0
var nav_reached_goal := true

func _ready() -> void:
	_setup_grid_astar()
	_build_demo_obstacles()
	_rebuild_grid_graph()
	_build_navigation_graph()
	_build_navmesh_demo()
	_reset_all_agents()
	_request_all_paths()
	_update_labels()
	queue_redraw()


func _process(delta: float) -> void:
	_follow_grid_path(delta)
	_follow_graph_path(delta)
	_follow_nav_path(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_handle_click(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_G:
				view_mode = (view_mode + 1) % 4
			KEY_1:
				view_mode = ViewMode.GRID
			KEY_2:
				view_mode = ViewMode.GRAPH
			KEY_3:
				view_mode = ViewMode.NAVMESH
			KEY_4:
				view_mode = ViewMode.COMPARE
			KEY_R:
				_reset_current_view()
			KEY_C:
				_clear_current_view()
		_update_labels()
		queue_redraw()


func _handle_click(event: InputEventMouseButton) -> void:
	match view_mode:
		ViewMode.GRID:
			var local :Variant= _screen_to_map(event.position, full_map_rect)
			if local != null:
				_handle_grid_click(event.button_index, local)
		ViewMode.GRAPH:
			var local :Variant= _screen_to_map(event.position, full_map_rect)
			if local != null:
				_handle_graph_click(event.button_index, local)
		ViewMode.NAVMESH:
			var local :Variant= _screen_to_map(event.position, full_map_rect)
			if local != null:
				_handle_navmesh_click(event.button_index, local)
		ViewMode.COMPARE:
			var local_grid :Variant= _screen_to_map(event.position, compare_grid_rect)
			var local_graph :Variant= _screen_to_map(event.position, compare_graph_rect)
			var local_nav :Variant= _screen_to_map(event.position, compare_nav_rect)
			if local_grid != null:
				_handle_grid_click(event.button_index, local_grid)
			elif local_graph != null:
				_handle_graph_click(event.button_index, local_graph)
			elif local_nav != null:
				_handle_navmesh_click(event.button_index, local_nav)
	_update_labels()
	queue_redraw()


func _screen_to_map(screen_pos: Vector2, rect: Rect2) -> Variant:
	if not rect.has_point(screen_pos):
		return null
	var _scale := rect.size.x / MAP_SIZE.x
	return (screen_pos - rect.position) / _scale


func _setup_grid_astar() -> void:
	astar_grid.region = Rect2i(0, 0, GRID_WIDTH, GRID_HEIGHT)
	astar_grid.cell_size = Vector2(CELL_SIZE, CELL_SIZE)
	astar_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER


func _build_demo_obstacles() -> void:
	blocked.clear()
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


func _rebuild_grid_graph() -> void:
	astar_grid.update()
	for y in range(GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			var cell := Vector2i(x, y)
			astar_grid.set_point_solid(cell, blocked.has(cell))


func _build_navigation_graph() -> void:
	graph_astar.clear()
	graph_positions.clear()
	graph_disabled_nodes.clear()
	graph_disabled_edges.clear()

	var nodes := {
		0: Vector2(96, 96),
		1: Vector2(288, 96),
		2: Vector2(528, 96),
		3: Vector2(816, 96),
		4: Vector2(144, 264),
		5: Vector2(384, 264),
		6: Vector2(624, 264),
		7: Vector2(864, 264),
		8: Vector2(96, 456),
		9: Vector2(336, 456),
		10: Vector2(624, 456),
		11: Vector2(864, 456)
	}
	for id in nodes.keys():
		var pos: Vector2 = nodes[id]
		graph_positions[id] = pos
		graph_astar.add_point(id, pos)

	var edges := [
		[0, 1], [1, 2], [2, 3],
		[0, 4], [1, 4], [1, 5], [2, 5], [2, 6], [3, 7],
		[4, 5], [5, 6], [6, 7],
		[4, 8], [5, 9], [6, 10], [7, 11],
		[8, 9], [9, 10], [10, 11],
		[5, 8], [6, 9]
	]
	for edge in edges:
		graph_astar.connect_points(edge[0], edge[1], true)

	graph_astar.set_point_weight_scale(1, 1.1)
	graph_astar.set_point_weight_scale(5, 1.25)
	graph_astar.set_point_weight_scale(6, 1.25)
	graph_astar.set_point_weight_scale(10, 1.15)
	_disable_graph_edge(2, 6)
	_disable_graph_edge(5, 6)


func _disable_graph_edge(a: int, b: int) -> void:
	var key := _edge_key(a, b)
	graph_disabled_edges[key] = true
	if graph_astar.are_points_connected(a, b):
		graph_astar.disconnect_points(a, b)


func _build_navmesh_demo() -> void:
	for region in nav_regions:
		if is_instance_valid(region):
			region.queue_free()
	nav_regions.clear()
	nav_polygons = [
		PackedVector2Array([Vector2(40, 560), Vector2(500, 560), Vector2(500, 760), Vector2(40, 760)]),
		PackedVector2Array([Vector2(500, 620), Vector2(760, 620), Vector2(760, 700), Vector2(500, 700)]),
		PackedVector2Array([Vector2(760, 80), Vector2(980, 80), Vector2(980, 720), Vector2(760, 720)]),
		PackedVector2Array([Vector2(500, 80), Vector2(760, 80), Vector2(760, 160), Vector2(500, 160)]),
		PackedVector2Array([Vector2(240, 80), Vector2(500, 80), Vector2(500, 160), Vector2(240, 160)]),
		PackedVector2Array([Vector2(40, 80), Vector2(240, 80), Vector2(240, 520), Vector2(40, 520)])
	]
	nav_walls = [
		Rect2(Vector2(500, 160), Vector2(260, 460)),
		Rect2(Vector2(240, 520), Vector2(260, 40))
	]
	for poly_points in nav_polygons:
		var region := NavigationRegion2D.new()
		var nav_poly := NavigationPolygon.new()
		nav_poly.add_outline(poly_points)
		nav_poly.make_polygons_from_outlines()
		region.navigation_polygon = nav_poly
		add_child(region)
		nav_regions.append(region)


func _reset_all_agents() -> void:
	grid_agent_pos = _cell_center(grid_agent_cell)
	graph_agent_pos = graph_positions[graph_current_agent_id]
	nav_agent_pos = nav_start_position


func _request_all_paths() -> void:
	_request_grid_path(grid_goal_cell)
	_request_graph_path(graph_goal_id)
	_request_navmesh_path(nav_goal_position)


func _request_grid_path(target_cell: Vector2i) -> void:
	if blocked.has(target_cell):
		grid_path_cells.clear()
		grid_path_world = PackedVector2Array()
		grid_path_index = 0
		grid_reached_goal = true
		return
	grid_path_cells = astar_grid.get_id_path(grid_agent_cell, target_cell)
	grid_path_world = PackedVector2Array()
	for cell in grid_path_cells:
		grid_path_world.append(_cell_center(cell))
	grid_path_index = 1 if grid_path_world.size() > 1 else 0
	grid_reached_goal = grid_path_world.size() <= 1


func _request_graph_path(target_id: int) -> void:
	if graph_astar.is_point_disabled(target_id):
		graph_node_ids.clear()
		graph_path_world = PackedVector2Array()
		graph_path_index = 0
		graph_reached_goal = true
		return
	var raw_ids: PackedInt64Array = graph_astar.get_id_path(graph_current_agent_id, target_id)
	graph_node_ids.clear()
	for id in raw_ids:
		graph_node_ids.append(int(id))
	graph_path_world = PackedVector2Array()
	for id in graph_node_ids:
		graph_path_world.append(graph_positions[id])
	graph_path_index = 1 if graph_path_world.size() > 1 else 0
	graph_reached_goal = graph_path_world.size() <= 1


func _request_navmesh_path(target_pos: Vector2) -> void:
	var nav_map := get_world_2d().navigation_map
	nav_path_world = NavigationServer2D.map_get_path(nav_map, nav_start_position, target_pos, true)
	nav_path_index = 1 if nav_path_world.size() > 1 else 0
	nav_reached_goal = nav_path_world.size() <= 1


func _handle_grid_click(button_index: int, local_pos: Vector2) -> void:
	var cell := _mouse_to_cell(local_pos)
	if not _is_inside(cell):
		return
	if button_index == MOUSE_BUTTON_LEFT:
		if blocked.has(cell):
			return
		grid_goal_cell = cell
		_request_grid_path(grid_goal_cell)
	elif button_index == MOUSE_BUTTON_RIGHT:
		if cell == grid_agent_cell or cell == grid_goal_cell:
			return
		_toggle_obstacle(cell)
		_rebuild_grid_graph()
		_request_grid_path(grid_goal_cell)


func _handle_graph_click(button_index: int, local_pos: Vector2) -> void:
	var node_id := _nearest_graph_node(local_pos)
	if node_id == -1:
		return
	if button_index == MOUSE_BUTTON_LEFT:
		if graph_astar.is_point_disabled(node_id):
			return
		graph_goal_id = node_id
		_request_graph_path(graph_goal_id)
	elif button_index == MOUSE_BUTTON_RIGHT:
		if node_id == graph_current_agent_id or node_id == graph_goal_id:
			return
		_toggle_graph_node(node_id)
		_request_graph_path(graph_goal_id)


func _handle_navmesh_click(button_index: int, local_pos: Vector2) -> void:
	if button_index != MOUSE_BUTTON_LEFT:
		return
	nav_goal_position = local_pos
	_request_navmesh_path(nav_goal_position)


func _follow_grid_path(delta: float) -> void:
	var result := _follow_path_state(grid_agent_pos, grid_path_world, grid_path_index, grid_reached_goal, delta)
	grid_agent_pos = result.position
	grid_path_index = result.index
	grid_reached_goal = result.reached
	if grid_reached_goal and grid_path_world.size() > 0:
		grid_agent_cell = _world_to_cell(grid_agent_pos)
	else:
		grid_agent_cell = _world_to_cell(grid_agent_pos)


func _follow_graph_path(delta: float) -> void:
	var result := _follow_path_state(graph_agent_pos, graph_path_world, graph_path_index, graph_reached_goal, delta)
	var prev_index := graph_path_index
	graph_agent_pos = result.position
	graph_path_index = result.index
	graph_reached_goal = result.reached
	if graph_path_index != prev_index and graph_path_index - 1 >= 0 and graph_path_index - 1 < graph_node_ids.size():
		graph_current_agent_id = graph_node_ids[graph_path_index - 1]
	if graph_reached_goal and graph_node_ids.size() > 0:
		graph_current_agent_id = graph_goal_id


func _follow_nav_path(delta: float) -> void:
	var result := _follow_path_state(nav_agent_pos, nav_path_world, nav_path_index, nav_reached_goal, delta)
	nav_agent_pos = result.position
	nav_path_index = result.index
	nav_reached_goal = result.reached
	if nav_reached_goal and nav_path_world.size() > 0:
		nav_start_position = nav_goal_position


func _follow_path_state(agent_pos: Vector2, path: PackedVector2Array, path_index: int, reached: bool, delta: float) -> Dictionary:
	if reached or path.is_empty() or path_index >= path.size():
		return {"position": agent_pos, "index": path_index, "reached": reached}
	var target := path[path_index]
	var to_target := target - agent_pos
	var distance := to_target.length()
	if distance < 1.5:
		agent_pos = target
		path_index += 1
		reached = path_index >= path.size()
		return {"position": agent_pos, "index": path_index, "reached": reached}
	var step :float = min(distance, AGENT_SPEED * delta)
	agent_pos += to_target.normalized() * step
	return {"position": agent_pos, "index": path_index, "reached": reached}


func _toggle_obstacle(cell: Vector2i) -> void:
	if blocked.has(cell):
		blocked.erase(cell)
	else:
		blocked[cell] = true


func _toggle_graph_node(node_id: int) -> void:
	var disabled := not graph_astar.is_point_disabled(node_id)
	graph_astar.set_point_disabled(node_id, disabled)
	if disabled:
		graph_disabled_nodes[node_id] = true
	else:
		graph_disabled_nodes.erase(node_id)


func _reset_current_view() -> void:
	match view_mode:
		ViewMode.GRID:
			grid_agent_cell = Vector2i(1, 1)
			grid_goal_cell = Vector2i(12, 7)
			_build_demo_obstacles()
			_rebuild_grid_graph()
			grid_agent_pos = _cell_center(grid_agent_cell)
			_request_grid_path(grid_goal_cell)
		ViewMode.GRAPH:
			graph_current_agent_id = 0
			graph_goal_id = 8
			_build_navigation_graph()
			graph_agent_pos = graph_positions[graph_current_agent_id]
			_request_graph_path(graph_goal_id)
		ViewMode.NAVMESH:
			nav_start_position = Vector2(90, 680)
			nav_goal_position = Vector2(930, 140)
			nav_agent_pos = nav_start_position
			_request_navmesh_path(nav_goal_position)
		ViewMode.COMPARE:
			_build_demo_obstacles()
			_rebuild_grid_graph()
			grid_agent_cell = Vector2i(1, 1)
			grid_goal_cell = Vector2i(12, 7)
			grid_agent_pos = _cell_center(grid_agent_cell)
			_request_grid_path(grid_goal_cell)
			_build_navigation_graph()
			graph_current_agent_id = 0
			graph_goal_id = 8
			graph_agent_pos = graph_positions[graph_current_agent_id]
			_request_graph_path(graph_goal_id)
			nav_start_position = Vector2(90, 680)
			nav_goal_position = Vector2(930, 140)
			nav_agent_pos = nav_start_position
			_request_navmesh_path(nav_goal_position)


func _clear_current_view() -> void:
	match view_mode:
		ViewMode.GRID:
			blocked.clear()
			_rebuild_grid_graph()
			_request_grid_path(grid_goal_cell)
		ViewMode.GRAPH:
			for id in graph_positions.keys():
				graph_astar.set_point_disabled(id, false)
			graph_disabled_nodes.clear()
			_request_graph_path(graph_goal_id)
		ViewMode.NAVMESH:
			pass
		ViewMode.COMPARE:
			blocked.clear()
			_rebuild_grid_graph()
			_request_grid_path(grid_goal_cell)
			for id in graph_positions.keys():
				graph_astar.set_point_disabled(id, false)
			graph_disabled_nodes.clear()
			_request_graph_path(graph_goal_id)


func _nearest_graph_node(mouse_pos: Vector2) -> int:
	var best_id := -1
	var best_dist := INF
	for id in graph_positions.keys():
		var dist := mouse_pos.distance_to(graph_positions[id])
		if dist < best_dist and dist <= NODE_SELECT_RADIUS:
			best_dist = dist
			best_id = id
	return best_id


func _edge_key(a: int, b: int) -> String:
	return "%d-%d" % [mini(a, b), maxi(a, b)]


func _mouse_to_cell(mouse_pos: Vector2) -> Vector2i:
	return Vector2i(floor(mouse_pos.x / CELL_SIZE), floor(mouse_pos.y / CELL_SIZE))


func _world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(clampi(floor(pos.x / CELL_SIZE), 0, GRID_WIDTH - 1), clampi(floor(pos.y / CELL_SIZE), 0, GRID_HEIGHT - 1))


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * CELL_SIZE, (cell.y + 0.5) * CELL_SIZE)


func _is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GRID_WIDTH and cell.y < GRID_HEIGHT


func _view_name() -> String:
	match view_mode:
		ViewMode.GRID:
			return "Mapa 1 — Grid"
		ViewMode.GRAPH:
			return "Mapa 2 — Grafo"
		ViewMode.NAVMESH:
			return "Mapa 3 — NavMesh"
		ViewMode.COMPARE:
			return "Modo comparativo lado a lado"
	return ""


func _update_labels(status: String = "Clique no mapa para alterar o destino") -> void:
	info_label.modulate = TEXT_COLOR
	legend_label.modulate = TEXT_COLOR
	var summary := "Grid=%d pts | Grafo=%d nós | NavMesh=%d pts" % [max(grid_path_world.size() - 1, 0), max(graph_path_world.size() - 1, 0), max(nav_path_world.size() - 1, 0)]
	info_label.text = "Projeto introdutório de Pathfinding\n%s | %s\nStatus: %s" % [_view_name(), summary, status]
	legend_label.text = "[1] Grid | [2] Grafo | [3] NavMesh | [4] Comparar lado a lado | [G] próximo modo | [R] reset do modo atual | [C] limpar bloqueios\nGrid: clique esquerdo destino, clique direito obstáculo. Grafo: clique esquerdo nó destino, clique direito desabilita nó. NavMesh: clique esquerdo destino contínuo. No modo comparativo, clique dentro de cada painel."


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0.07, 0.07, 0.09), true)
	match view_mode:
		ViewMode.GRID:
			_draw_panel_title(full_map_rect, "Mapa 1 — Grid-based Navigation")
			_draw_grid_map_in_rect(full_map_rect)
		ViewMode.GRAPH:
			_draw_panel_title(full_map_rect, "Mapa 2 — Grafo de Navegação")
			_draw_graph_map_in_rect(full_map_rect)
		ViewMode.NAVMESH:
			_draw_panel_title(full_map_rect, "Mapa 3 — NavMesh")
			_draw_navmesh_map_in_rect(full_map_rect)
		ViewMode.COMPARE:
			_draw_panel_title(compare_grid_rect, "Grid")
			_draw_panel_title(compare_graph_rect, "Grafo")
			_draw_panel_title(compare_nav_rect, "NavMesh")
			_draw_grid_map_in_rect(compare_grid_rect)
			_draw_graph_map_in_rect(compare_graph_rect)
			_draw_navmesh_map_in_rect(compare_nav_rect)


func _draw_panel_title(rect: Rect2, title: String) -> void:
	draw_rect(Rect2(rect.position - Vector2(0, 28), Vector2(rect.size.x, 24)), Color(0.12, 0.12, 0.16), true)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(8, -10), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TEXT_COLOR)
	draw_rect(rect, Color(0.18, 0.18, 0.22), false, 2.0)


func _draw_grid_map_in_rect(rect: Rect2) -> void:
	var _scale := rect.size.x / MAP_SIZE.x
	for y in range(GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			var cell := Vector2i(x, y)
			var color := FREE_COLOR
			if blocked.has(cell):
				color = BLOCKED_COLOR
			if cell == grid_goal_cell:
				color = GOAL_COLOR
			if cell == grid_agent_cell:
				color = START_COLOR
			var pos := rect.position + Vector2(x * CELL_SIZE, y * CELL_SIZE) * _scale
			var size := Vector2(CELL_SIZE, CELL_SIZE) * _scale
			draw_rect(Rect2(pos, size), color, true)
			draw_rect(Rect2(pos, size), GRID_COLOR, false, max(1.0, _scale))
	_draw_path_in_rect(grid_path_world, rect, PATH_COLOR)
	_draw_agent_in_rect(grid_agent_pos, rect)


func _draw_graph_map_in_rect(rect: Rect2) -> void:
	var _scale := rect.size.x / MAP_SIZE.x
	draw_rect(rect, FREE_COLOR, true)
	for a in graph_positions.keys():
		for b in graph_astar.get_point_connections(a):
			if a < b:
				draw_line(_map_to_screen(graph_positions[a], rect), _map_to_screen(graph_positions[b], rect), GRAPH_EDGE_COLOR, max(2.0, 4.0 * _scale))
	for key in graph_disabled_edges.keys():
		var parts :Array= key.split("-")
		if parts.size() == 2:
			var a := int(parts[0])
			var b := int(parts[1])
			draw_line(_map_to_screen(graph_positions[a], rect), _map_to_screen(graph_positions[b], rect), GRAPH_DISABLED_EDGE_COLOR, max(3.0, 6.0 * _scale))
			var mid :Vector2= (graph_positions[a] + graph_positions[b]) * 0.5
			draw_circle(_map_to_screen(mid, rect), max(3.0, 5.0 * _scale), GRAPH_DISABLED_EDGE_COLOR)
	for id in graph_positions.keys():
		var color := GRAPH_DISABLED_NODE_COLOR if graph_astar.is_point_disabled(id) else GRAPH_NODE_COLOR
		if id == graph_goal_id:
			color = GOAL_COLOR
		if id == graph_current_agent_id:
			color = START_COLOR
		var screen_pos := _map_to_screen(graph_positions[id], rect)
		draw_circle(screen_pos, max(7.0, 14.0 * _scale), color)
		draw_circle(screen_pos, max(9.0, 18.0 * _scale), GRID_COLOR)
		draw_string(ThemeDB.fallback_font, screen_pos + Vector2(-4, -14), str(id), HORIZONTAL_ALIGNMENT_LEFT, -1, max(10, int(16 * _scale)), TEXT_COLOR)
	_draw_path_in_rect(graph_path_world, rect, PATH_COLOR)
	_draw_agent_in_rect(graph_agent_pos, rect)


func _draw_navmesh_map_in_rect(rect: Rect2) -> void:
	var _scale := rect.size.x / MAP_SIZE.x
	draw_rect(rect, PANEL_BG_COLOR, true)
	for poly in nav_polygons:
		var transformed := PackedVector2Array()
		for p in poly:
			transformed.append(_map_to_screen(p, rect))
		draw_colored_polygon(transformed, NAV_FILL_COLOR)
		for i in range(transformed.size()):
			draw_line(transformed[i], transformed[(i + 1) % transformed.size()], NAV_EDGE_COLOR, max(2.0, 3.0 * _scale))
	for wall in nav_walls:
		draw_rect(Rect2(_map_to_screen(wall.position, rect), wall.size * _scale), WALL_COLOR, true)
	draw_circle(_map_to_screen(nav_goal_position, rect), max(7.0, 14.0 * _scale), GOAL_COLOR)
	draw_circle(_map_to_screen(nav_start_position, rect), max(7.0, 14.0 * _scale), START_COLOR)
	_draw_path_in_rect(nav_path_world, rect, PATH_COLOR)
	_draw_agent_in_rect(nav_agent_pos, rect)


func _draw_path_in_rect(path: PackedVector2Array, rect: Rect2, color: Color) -> void:
	if path.size() < 2:
		return
	var _scale := rect.size.x / MAP_SIZE.x
	for i in range(path.size() - 1):
		draw_line(_map_to_screen(path[i], rect), _map_to_screen(path[i + 1], rect), color, max(2.0, 5.0 * _scale))
	for point in path:
		draw_circle(_map_to_screen(point, rect), max(3.0, 6.0 * _scale), color)


func _draw_agent_in_rect(agent_pos: Vector2, rect: Rect2) -> void:
	var _scale := rect.size.x / MAP_SIZE.x
	draw_circle(_map_to_screen(agent_pos, rect), max(5.0, CELL_SIZE * 0.22 * _scale), AGENT_COLOR)


func _map_to_screen(pos: Vector2, rect: Rect2) -> Vector2:
	var _scale := rect.size.x / MAP_SIZE.x
	return rect.position + pos * _scale
