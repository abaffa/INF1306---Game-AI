extends Node2D

const CELL_SIZE := 48
const GRID_WIDTH := 20
const GRID_HEIGHT := 12
const AGENT_SPEED := 220.0
const NODE_SELECT_RADIUS := 26.0
const CLUSTER_W := 5
const CLUSTER_H := 4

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
const CLUSTER_LINE_COLOR := Color(0.30, 0.80, 0.90, 0.45)
const HPA_ABSTRACT_COLOR := Color(0.85, 0.45, 1.0, 0.85)

@onready var info_label: Label = $HUD/InfoLabel
@onready var legend_label: Label = $HUD/LegendLabel

var astar_grid := AStarGrid2D.new()
var blocked := {}
var path_world: PackedVector2Array = PackedVector2Array()
var path_cells: Array[Vector2i] = []

var graph_astar := AStar2D.new()
var graph_positions: Dictionary = {}
var graph_disabled_nodes := {}
var graph_disabled_edges := {}
var graph_node_ids: Array[int] = []
var graph_start_id := 0
var graph_goal_id := 8
var current_graph_agent_id := 0

var nav_regions: Array[NavigationRegion2D] = []
var nav_start_position := Vector2(90, 680)
var nav_goal_position := Vector2(930, 140)

var agent_cell := Vector2i(1, 1)
var goal_cell := Vector2i(12, 7)
var agent_position_world := Vector2.ZERO
var current_path_index := 0
var reached_goal := true

# HPA*
var hpa_cluster_path: Array[int] = []
var hpa_portals: Array[Vector2i] = []
var hpa_abstract_edges: Array = []

# 0=GRID 1=GRAPH 2=NAVMESH 3=HPA*
enum DemoMode { GRID, GRAPH, NAVMESH, HPA }
var demo_mode: int = DemoMode.GRID

func _ready() -> void:
	_setup_grid_astar()
	_build_demo_obstacles()
	_build_navigation_graph()
	_build_navmesh_demo()
	agent_position_world = _cell_center(agent_cell)
	_rebuild_grid_graph()
	_request_current_path()
	_update_labels()
	queue_redraw()


func _process(delta: float) -> void:
	_follow_path(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match demo_mode:
			DemoMode.GRID:
				_handle_grid_click(event)
			DemoMode.GRAPH:
				_handle_graph_click(event)
			DemoMode.NAVMESH:
				_handle_navmesh_click(event)
			DemoMode.HPA:
				_handle_hpa_click(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				_reset_current_mode()
			KEY_C:
				_clear_current_mode()
			KEY_G:
				_toggle_mode()
		_update_labels()
		queue_redraw()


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
		0: Vector2(96, 96), 1: Vector2(288, 96), 2: Vector2(528, 96), 3: Vector2(816, 96),
		4: Vector2(144, 264), 5: Vector2(384, 264), 6: Vector2(624, 264), 7: Vector2(864, 264),
		8: Vector2(96, 456), 9: Vector2(336, 456), 10: Vector2(624, 456), 11: Vector2(864, 456)
	}
	for id in nodes.keys():
		graph_positions[id] = nodes[id]
		graph_astar.add_point(id, nodes[id])

	var edges := [
		[0,1],[1,2],[2,3],[0,4],[1,4],[1,5],[2,5],[2,6],[3,7],
		[4,5],[5,6],[6,7],[4,8],[5,9],[6,10],[7,11],[8,9],[9,10],[10,11],[5,8],[6,9]
	]
	for e in edges:
		graph_astar.connect_points(e[0], e[1], true)

	graph_astar.set_point_weight_scale(1, 1.1)
	graph_astar.set_point_weight_scale(5, 1.25)
	graph_astar.set_point_weight_scale(6, 1.25)
	graph_astar.set_point_weight_scale(10, 1.15)
	_disable_graph_edge(2, 6)
	_disable_graph_edge(5, 6)


func _build_navmesh_demo() -> void:
	for region in nav_regions:
		if is_instance_valid(region):
			region.queue_free()
	nav_regions.clear()

	var polygons: Array = [
		PackedVector2Array([Vector2(40, 560), Vector2(500, 560), Vector2(500, 760), Vector2(40, 760)]),
		PackedVector2Array([Vector2(500, 620), Vector2(760, 620), Vector2(760, 700), Vector2(500, 700)]),
		PackedVector2Array([Vector2(760, 80), Vector2(980, 80), Vector2(980, 720), Vector2(760, 720)]),
		PackedVector2Array([Vector2(500, 80), Vector2(760, 80), Vector2(760, 160), Vector2(500, 160)]),
		PackedVector2Array([Vector2(240, 80), Vector2(500, 80), Vector2(500, 160), Vector2(240, 160)]),
		PackedVector2Array([Vector2(40, 80), Vector2(240, 80), Vector2(240, 520), Vector2(40, 520)])
	]

	for poly_points in polygons:
		var region := NavigationRegion2D.new()
		var nav_poly := NavigationPolygon.new()
		nav_poly.add_outline(poly_points)
		nav_poly.make_polygons_from_outlines()
		region.navigation_polygon = nav_poly
		add_child(region)
		nav_regions.append(region)


func _disable_graph_edge(a: int, b: int) -> void:
	graph_disabled_edges[_edge_key(a, b)] = true
	graph_astar.disconnect_points(a, b)


func _request_current_path() -> void:
	match demo_mode:
		DemoMode.GRID:
			_request_grid_path(goal_cell)
		DemoMode.GRAPH:
			_request_graph_path(graph_goal_id)
		DemoMode.NAVMESH:
			_request_navmesh_path(nav_goal_position)
		DemoMode.HPA:
			_request_hpa_path(goal_cell)


func _request_grid_path(target_cell: Vector2i) -> void:
	_reset_non_grid_artifacts()
	if blocked.has(target_cell):
		_set_no_path("Destino bloqueado no grid.")
		return
	path_cells = astar_grid.get_id_path(agent_cell, target_cell)
	_path_cells_to_world(path_cells)
	if path_world.is_empty():
		_update_labels("Sem caminho disponível no grid.")
	else:
		_update_labels()
	queue_redraw()


func _request_graph_path(target_id: int) -> void:
	_reset_non_grid_artifacts()
	if graph_astar.is_point_disabled(target_id):
		_set_no_path("Nó de destino desabilitado no grafo.")
		return
	var ids: PackedInt64Array = graph_astar.get_id_path(current_graph_agent_id, target_id)
	graph_node_ids.clear()
	for id in ids:
		graph_node_ids.append(int(id))
	path_world = PackedVector2Array()
	for id in graph_node_ids:
		path_world.append(graph_positions[id])
	current_path_index = 1 if path_world.size() > 1 else 0
	reached_goal = path_world.size() <= 1
	if path_world.is_empty():
		_update_labels("Sem caminho disponível no grafo.")
	else:
		_update_labels()
	queue_redraw()


func _request_navmesh_path(target_pos: Vector2) -> void:
	_reset_non_grid_artifacts()
	var nav_map := get_world_2d().navigation_map
	path_world = NavigationServer2D.map_get_path(nav_map, nav_start_position, target_pos, true)
	current_path_index = 1 if path_world.size() > 1 else 0
	reached_goal = path_world.size() <= 1
	if path_world.is_empty():
		_update_labels("Sem caminho disponível no NavMesh. Clique dentro das áreas navegáveis.")
	else:
		_update_labels()
	queue_redraw()


func _request_hpa_path(target_cell: Vector2i) -> void:
	_reset_non_grid_artifacts()
	if blocked.has(target_cell):
		_set_no_path("Destino bloqueado no HPA*.")
		return
	hpa_cluster_path.clear()
	hpa_portals.clear()
	hpa_abstract_edges.clear()
	var cluster_path: Array[int] = _compute_hpa_cluster_path(agent_cell, target_cell)
	hpa_cluster_path = cluster_path
	if cluster_path.is_empty():
		_set_no_path("Sem caminho abstrato entre clusters no HPA*.")
		return
	var current := agent_cell
	var full_cells: Array[Vector2i] = [current]
	for i in range(cluster_path.size() - 1):
		var a := cluster_path[i]
		var b := cluster_path[i + 1]
		var portal_pair: Array = _find_portal_between_clusters(a, b)
		if portal_pair.is_empty():
			_set_no_path("HPA*: falha ao encontrar portal entre clusters.")
			return
		var entry: Vector2i = portal_pair[0]
		var exit: Vector2i = portal_pair[1]
		hpa_portals.append(entry)
		hpa_portals.append(exit)
		hpa_abstract_edges.append([a, b])
		var segment: Array[Vector2i] = astar_grid.get_id_path(current, entry)
		if segment.is_empty():
			_set_no_path("HPA*: falha no refinamento local até o portal.")
			return
		full_cells = _append_segment(full_cells, segment)
		current = exit
		if full_cells.back() != current:
			full_cells.append(current)
	var final_segment: Array[Vector2i] = astar_grid.get_id_path(current, target_cell)
	if final_segment.is_empty():
		_set_no_path("HPA*: falha no refinamento final.")
		return
	full_cells = _append_segment(full_cells, final_segment)
	path_cells = full_cells
	_path_cells_to_world(path_cells)
	_update_labels()
	queue_redraw()


func _compute_hpa_cluster_path(start_cell: Vector2i, target_cell: Vector2i) -> Array[int]:
	var start_cluster := _cluster_id_from_cell(start_cell)
	var goal_cluster := _cluster_id_from_cell(target_cell)
	if start_cluster == goal_cluster:
		return [start_cluster]
	var open: Array[int] = [start_cluster]
	var came_from := {}
	var g_score := {start_cluster: 0.0}
	var f_score := {start_cluster: _cluster_heuristic(start_cluster, goal_cluster)}
	while not open.is_empty():
		open.sort_custom(func(a, b): return float(f_score.get(a, INF)) < float(f_score.get(b, INF)))
		var current: int = open.pop_front()
		if current == goal_cluster:
			return _reconstruct_cluster_path(came_from, current)
		for neighbor in _cluster_neighbors(current):
			var tentative := float(g_score.get(current, INF)) + _cluster_transition_cost(current, neighbor)
			if tentative < float(g_score.get(neighbor, INF)):
				came_from[neighbor] = current
				g_score[neighbor] = tentative
				f_score[neighbor] = tentative + _cluster_heuristic(neighbor, goal_cluster)
				if not open.has(neighbor):
					open.append(neighbor)
	return []


func _cluster_neighbors(cluster_id: int) -> Array[int]:
	var result: Array[int] = []
	var cx := cluster_id % _cluster_cols()
	var cy := cluster_id / _cluster_cols()
	var dirs := [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]
	for d in dirs:
		var nx :int= cx + d.x
		var ny :int= cy + d.y
		if nx < 0 or ny < 0 or nx >= _cluster_cols() or ny >= _cluster_rows():
			continue
		var nid :int= ny * _cluster_cols() + nx
		if not _find_portal_between_clusters(cluster_id, nid).is_empty():
			result.append(nid)
	return result


func _find_portal_between_clusters(a: int, b: int) -> Array:
	var ac := _cluster_coord(a)
	var bc := _cluster_coord(b)
	var ax0 := ac.x * CLUSTER_W
	var ay0 := ac.y * CLUSTER_H
	var bx0 := bc.x * CLUSTER_W
	var by0 := bc.y * CLUSTER_H
	# Horizontal neighbors
	if ac.y == bc.y and abs(ac.x - bc.x) == 1:
		var x_left :int= max(ax0, bx0) - 1
		var x_right :int= x_left + 1
		var y_start := ay0
		var y_end := ay0 + CLUSTER_H
		for y in range(y_start, y_end):
			var c1 := Vector2i(x_left, y)
			var c2 := Vector2i(x_right, y)
			if _is_cell_walkable(c1) and _is_cell_walkable(c2):
				return [c1, c2] if ac.x < bc.x else [c2, c1]
	# Vertical neighbors
	if ac.x == bc.x and abs(ac.y - bc.y) == 1:
		var y_top :int= max(ay0, by0) - 1
		var y_bottom :int= y_top + 1
		var x_start := ax0
		var x_end := ax0 + CLUSTER_W
		for x in range(x_start, x_end):
			var c1 := Vector2i(x, y_top)
			var c2 := Vector2i(x, y_bottom)
			if _is_cell_walkable(c1) and _is_cell_walkable(c2):
				return [c1, c2] if ac.y < bc.y else [c2, c1]
	return []


func _cluster_transition_cost(a: int, b: int) -> float:
	var pair: Array = _find_portal_between_clusters(a, b)
	if pair.is_empty():
		return INF
	return 1.0


func _cluster_heuristic(a: int, b: int) -> float:
	var ca := _cluster_coord(a)
	var cb := _cluster_coord(b)
	return abs(ca.x - cb.x) + abs(ca.y - cb.y)


func _reconstruct_cluster_path(came_from: Dictionary, current: int) -> Array[int]:
	var out: Array[int] = [current]
	while came_from.has(current):
		current = came_from[current]
		out.push_front(current)
	return out


func _cluster_id_from_cell(cell: Vector2i) -> int:
	var cx := int(cell.x / CLUSTER_W)
	var cy := int(cell.y / CLUSTER_H)
	return cy * _cluster_cols() + cx


func _cluster_coord(cluster_id: int) -> Vector2i:
	return Vector2i(cluster_id % _cluster_cols(), cluster_id / _cluster_cols())


func _cluster_cols() -> int:
	return int(ceil(float(GRID_WIDTH) / float(CLUSTER_W)))


func _cluster_rows() -> int:
	return int(ceil(float(GRID_HEIGHT) / float(CLUSTER_H)))


func _append_segment(base: Array[Vector2i], segment: Array[Vector2i]) -> Array[Vector2i]:
	if base.is_empty():
		return segment.duplicate()
	var out := base.duplicate()
	for i in range(segment.size()):
		if i == 0 and out.back() == segment[i]:
			continue
		out.append(segment[i])
	return out


func _path_cells_to_world(cells: Array[Vector2i]) -> void:
	path_world = PackedVector2Array()
	for c in cells:
		path_world.append(_cell_center(c))
	current_path_index = 1 if path_world.size() > 1 else 0
	reached_goal = path_world.size() <= 1


func _reset_non_grid_artifacts() -> void:
	path_cells.clear()
	graph_node_ids.clear()
	hpa_cluster_path.clear()
	hpa_portals.clear()
	hpa_abstract_edges.clear()


func _set_no_path(msg: String) -> void:
	path_world = PackedVector2Array()
	current_path_index = 0
	reached_goal = true
	_update_labels(msg)
	queue_redraw()


func _follow_path(delta: float) -> void:
	if reached_goal or path_world.is_empty() or current_path_index >= path_world.size():
		return
	var target := path_world[current_path_index]
	var to_target := target - agent_position_world
	var distance := to_target.length()
	if distance < 1.5:
		agent_position_world = target
		current_path_index += 1
		if current_path_index >= path_world.size():
			reached_goal = true
			match demo_mode:
				DemoMode.GRID, DemoMode.HPA:
					agent_cell = goal_cell
				DemoMode.GRAPH:
					current_graph_agent_id = graph_goal_id
				DemoMode.NAVMESH:
					nav_start_position = nav_goal_position
			_update_labels("Destino alcançado.")
		else:
			if demo_mode == DemoMode.GRID or demo_mode == DemoMode.HPA:
				agent_cell = _world_to_cell(agent_position_world)
			elif demo_mode == DemoMode.GRAPH and current_path_index - 1 < graph_node_ids.size():
				current_graph_agent_id = graph_node_ids[current_path_index - 1]
		queue_redraw()
		return
	var step :float= min(distance, AGENT_SPEED * delta)
	agent_position_world += to_target.normalized() * step
	if demo_mode == DemoMode.GRID or demo_mode == DemoMode.HPA:
		agent_cell = _world_to_cell(agent_position_world)
	queue_redraw()


func _handle_grid_click(event: InputEventMouseButton) -> void:
	var cell := _mouse_to_cell(event.position)
	if not _is_inside(cell):
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if blocked.has(cell):
			return
		goal_cell = cell
		_request_current_path()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		if cell == agent_cell or cell == goal_cell:
			return
		_toggle_obstacle(cell)
		_rebuild_grid_graph()
		_request_current_path()


func _handle_hpa_click(event: InputEventMouseButton) -> void:
	_handle_grid_click(event)


func _handle_graph_click(event: InputEventMouseButton) -> void:
	var node_id := _nearest_graph_node(event.position)
	if node_id == -1:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if graph_astar.is_point_disabled(node_id):
			return
		graph_goal_id = node_id
		_request_current_path()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		if node_id == current_graph_agent_id or node_id == graph_goal_id:
			return
		_toggle_graph_node(node_id)
		_request_current_path()


func _handle_navmesh_click(event: InputEventMouseButton) -> void:
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	nav_goal_position = event.position
	_request_current_path()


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


func _toggle_mode() -> void:
	demo_mode = (demo_mode + 1) % 4
	match demo_mode:
		DemoMode.GRID:
			agent_position_world = _cell_center(agent_cell)
		DemoMode.GRAPH:
			agent_position_world = graph_positions[current_graph_agent_id]
		DemoMode.NAVMESH:
			agent_position_world = nav_start_position
		DemoMode.HPA:
			agent_position_world = _cell_center(agent_cell)
	_request_current_path()


func _reset_current_mode() -> void:
	match demo_mode:
		DemoMode.GRID, DemoMode.HPA:
			agent_cell = Vector2i(1, 1)
			goal_cell = Vector2i(12, 7)
			_build_demo_obstacles()
			_rebuild_grid_graph()
			agent_position_world = _cell_center(agent_cell)
		DemoMode.GRAPH:
			graph_start_id = 0
			graph_goal_id = 8
			current_graph_agent_id = graph_start_id
			_build_navigation_graph()
			agent_position_world = graph_positions[current_graph_agent_id]
		DemoMode.NAVMESH:
			nav_start_position = Vector2(90, 680)
			nav_goal_position = Vector2(930, 140)
			agent_position_world = nav_start_position
	_request_current_path()


func _clear_current_mode() -> void:
	match demo_mode:
		DemoMode.GRID, DemoMode.HPA:
			blocked.clear()
			_rebuild_grid_graph()
		DemoMode.GRAPH:
			for id in graph_positions.keys():
				graph_astar.set_point_disabled(id, false)
			graph_disabled_nodes.clear()
		DemoMode.NAVMESH:
			pass
	_request_current_path()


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
	return Vector2i(floor(pos.x / CELL_SIZE), floor(pos.y / CELL_SIZE))


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * CELL_SIZE, (cell.y + 0.5) * CELL_SIZE)


func _is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GRID_WIDTH and cell.y < GRID_HEIGHT


func _is_cell_walkable(cell: Vector2i) -> bool:
	return _is_inside(cell) and not blocked.has(cell)


func _update_labels(status: String = "Clique esquerdo: novo destino") -> void:
	info_label.modulate = TEXT_COLOR
	legend_label.modulate = TEXT_COLOR
	var mode_text := "Modo: Grid (AStarGrid2D)"
	var detail_text := "Heurística Manhattan (4-direções)"
	if demo_mode == DemoMode.GRAPH:
		mode_text = "Modo: Grafo (AStar2D)"
		detail_text = "Nós + arestas ponderadas"
	elif demo_mode == DemoMode.NAVMESH:
		mode_text = "Modo: NavMesh (NavigationServer2D)"
		detail_text = "Polígonos navegáveis"
	elif demo_mode == DemoMode.HPA:
		mode_text = "Modo: HPA*"
		detail_text = "Busca abstrata entre clusters + refinamento local"
	var cost_text := "Pontos no caminho: %d" % max(path_world.size() - 1, 0)
	info_label.text = "Projeto introdutório de Pathfinding | %s | %s | %s\nStatus: %s" % [mode_text, cost_text, detail_text, status]
	match demo_mode:
		DemoMode.GRID:
			legend_label.text = "[G] alterna Grid → Grafo → NavMesh → HPA* | [Clique esquerdo] destino | [Clique direito] alterna obstáculo | [R] restaura demo | [C] limpa obstáculos"
		DemoMode.GRAPH:
			legend_label.text = "[G] alterna modos | [Clique esquerdo] escolhe nó de destino | [Clique direito] desabilita/habilita nó | [R] restaura demo | [C] limpa bloqueios"
		DemoMode.NAVMESH:
			legend_label.text = "[G] alterna modos | [Clique esquerdo] escolhe destino contínuo dentro das áreas navegáveis | [R] restaura demo"
		DemoMode.HPA:
			legend_label.text = "[G] alterna modos | [Clique esquerdo] destino | [Clique direito] alterna obstáculo | [R] restaura demo | [C] limpa obstáculos\nHPA*: linhas ciano = clusters; roxo = caminho abstrato entre regiões; amarelo = refinamento local."


func _draw() -> void:
	match demo_mode:
		DemoMode.GRID:
			_draw_grid_map(false)
		DemoMode.GRAPH:
			_draw_graph_map()
		DemoMode.NAVMESH:
			_draw_navmesh_map()
		DemoMode.HPA:
			_draw_grid_map(true)
	_draw_path()
	_draw_agent()


func _draw_grid_map(show_hpa: bool) -> void:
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
	if show_hpa:
		for cx in range(1, _cluster_cols()):
			var xline := cx * CLUSTER_W * CELL_SIZE
			draw_line(Vector2(xline, 0), Vector2(xline, GRID_HEIGHT * CELL_SIZE), CLUSTER_LINE_COLOR, 3.0)
		for cy in range(1, _cluster_rows()):
			var yline := cy * CLUSTER_H * CELL_SIZE
			draw_line(Vector2(0, yline), Vector2(GRID_WIDTH * CELL_SIZE, yline), CLUSTER_LINE_COLOR, 3.0)
		for e in hpa_abstract_edges:
			var ca := _cluster_center_world(e[0])
			var cb := _cluster_center_world(e[1])
			draw_line(ca, cb, HPA_ABSTRACT_COLOR, 5.0)
		for cid in hpa_cluster_path:
			draw_circle(_cluster_center_world(cid), 12.0, HPA_ABSTRACT_COLOR)
		for portal in hpa_portals:
			draw_circle(_cell_center(portal), 8.0, Color(1.0, 0.4, 1.0, 0.95))


func _draw_graph_map() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(GRID_WIDTH * CELL_SIZE, GRID_HEIGHT * CELL_SIZE)), FREE_COLOR, true)
	for a in graph_positions.keys():
		for b in graph_astar.get_point_connections(a):
			if a < b:
				draw_line(graph_positions[a], graph_positions[b], GRAPH_EDGE_COLOR, 4.0)
	for key in graph_disabled_edges.keys():
		var parts :Array= key.split("-")
		if parts.size() == 2:
			var a := int(parts[0])
			var b := int(parts[1])
			draw_line(graph_positions[a], graph_positions[b], GRAPH_DISABLED_EDGE_COLOR, 6.0)
	for id in graph_positions.keys():
		var color := GRAPH_DISABLED_NODE_COLOR if graph_astar.is_point_disabled(id) else GRAPH_NODE_COLOR
		if id == graph_goal_id:
			color = GOAL_COLOR
		if id == current_graph_agent_id:
			color = START_COLOR
		draw_circle(graph_positions[id], 14.0, color)
		draw_circle(graph_positions[id], 18.0, GRID_COLOR)


func _draw_navmesh_map() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(GRID_WIDTH * CELL_SIZE, GRID_HEIGHT * CELL_SIZE)), Color(0.10, 0.10, 0.12), true)
	for region in nav_regions:
		if not is_instance_valid(region) or region.navigation_polygon == null:
			continue
		for outline_idx in range(region.navigation_polygon.get_outline_count()):
			var outline: PackedVector2Array = region.navigation_polygon.get_outline(outline_idx)
			draw_colored_polygon(outline, Color(0.14, 0.22, 0.20, 0.95))
			for i in range(outline.size()):
				draw_line(outline[i], outline[(i + 1) % outline.size()], Color(0.30, 0.72, 0.62, 0.95), 3.0)
	draw_rect(Rect2(Vector2(500, 160), Vector2(260, 460)), Color(0.32, 0.14, 0.14), true)
	draw_rect(Rect2(Vector2(240, 520), Vector2(260, 40)), Color(0.32, 0.14, 0.14), true)
	draw_circle(nav_goal_position, 14.0, GOAL_COLOR)
	draw_circle(nav_start_position, 14.0, START_COLOR)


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


func _cluster_center_world(cluster_id: int) -> Vector2:
	var cc := _cluster_coord(cluster_id)
	var x0 := cc.x * CLUSTER_W
	var y0 := cc.y * CLUSTER_H
	var width :int= min(CLUSTER_W, GRID_WIDTH - x0)
	var height :int= min(CLUSTER_H, GRID_HEIGHT - y0)
	return Vector2((x0 + width * 0.5) * CELL_SIZE, (y0 + height * 0.5) * CELL_SIZE)
