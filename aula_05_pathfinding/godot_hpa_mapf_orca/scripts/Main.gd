extends Node2D

const CELL_SIZE := 48
const GRID_W := 20
const GRID_H := 12
const CLUSTER_W := 5
const CLUSTER_H := 4
const MAX_TIME := 96
const AGENT_SPEED := 150.0
const WAYPOINT_RADIUS := 5.0
const AVOID_RADIUS := 44.0
const AVOID_GAIN := 120.0
const EPS := 0.001

const FREE_COLOR := Color(0.14, 0.14, 0.18)
const BLOCKED_COLOR := Color(0.40, 0.18, 0.18)
const GRID_COLOR := Color(0.26, 0.26, 0.32)
const CLUSTER_COLOR := Color(0.25, 0.85, 0.95, 0.35)
const ABSTRACT_COLOR := Color(0.95, 0.45, 1.0, 0.95)
const TEXT_COLOR := Color(0.92, 0.92, 0.95)
const SELECT_COLOR := Color(1.0, 1.0, 1.0)
const GOAL_ALPHA := 0.22
const AVOID_COLOR := Color(1.0, 0.8, 0.2, 0.55)
const AGENT_COLORS := [
	Color(0.95, 0.55, 0.35),
	Color(0.35, 0.85, 0.95),
	Color(0.90, 0.82, 0.30)
]

@onready var info_label: Label = $HUD/InfoLabel
@onready var legend_label: Label = $HUD/LegendLabel

var blocked := {}
var agents := []
var selected_agent := 0
var sim_running := false
var status_text := ""

var cluster_cols := int(GRID_W / CLUSTER_W)
var cluster_rows := int(GRID_H / CLUSTER_H)
var cluster_centers := {}
var cluster_adjacency := {}

func _ready() -> void:
	_build_demo_obstacles()
	_build_clusters()
	_build_demo_agents()
	_compute_hpa_mapf_paths()
	queue_redraw()


func _process(delta: float) -> void:
	if sim_running:
		_update_agent_motion(delta)
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_handle_mouse(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_TAB:
				selected_agent = (selected_agent + 1) % max(agents.size(), 1)
				_update_labels(status_text)
				queue_redraw()
			KEY_R:
				_build_demo_obstacles()
				_build_clusters()
				_build_demo_agents()
				_compute_hpa_mapf_paths()
			KEY_C:
				blocked.clear()
				_build_clusters()
				_compute_hpa_mapf_paths()
			KEY_SPACE:
				sim_running = not sim_running
				status_text = "Simulação em execução" if sim_running else "Simulação pausada"
				_update_labels(status_text)


func _handle_mouse(event: InputEventMouseButton) -> void:
	var cell := _mouse_to_cell(event.position)
	if not _is_inside(cell):
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if blocked.has(cell):
			return
		agents[selected_agent]["goal"] = cell
		_compute_hpa_mapf_paths()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		for agent in agents:
			if cell == agent["start"] or cell == agent["goal"]:
				return
		if blocked.has(cell):
			blocked.erase(cell)
		else:
			blocked[cell] = true
		_build_clusters()
		_compute_hpa_mapf_paths()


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


func _build_demo_agents() -> void:
	agents.clear()
	var starts := [Vector2i(1, 1), Vector2i(18, 1), Vector2i(1, 10)]
	var goals := [Vector2i(18, 10), Vector2i(1, 10), Vector2i(18, 1)]
	for i in range(starts.size()):
		agents.append({
			"id": i,
			"start": starts[i],
			"goal": goals[i],
			"cell": starts[i],
			"world": _cell_center(starts[i]),
			"path_cells": [],
			"path_world": PackedVector2Array(),
			"cluster_path": [],
			"abstract_segments": [],
			"waypoint_index": 0,
			"reached": false,
			"avoid_vec": Vector2.ZERO
		})
	selected_agent = 0
	sim_running = false


func _build_clusters() -> void:
	cluster_centers.clear()
	cluster_adjacency.clear()
	for cy in range(cluster_rows):
		for cx in range(cluster_cols):
			var cid := _cluster_id(cx, cy)
			cluster_centers[cid] = Vector2((cx * CLUSTER_W + CLUSTER_W * 0.5) * CELL_SIZE, (cy * CLUSTER_H + CLUSTER_H * 0.5) * CELL_SIZE)
			cluster_adjacency[cid] = []
	for cy in range(cluster_rows):
		for cx in range(cluster_cols):
			var cid := _cluster_id(cx, cy)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx :int = cx + d.x
				var ny :int = cy + d.y
				if nx < 0 or ny < 0 or nx >= cluster_cols or ny >= cluster_rows:
					continue
				var nid := _cluster_id(nx, ny)
				if _has_cluster_border_connection(cid, nid):
					cluster_adjacency[cid].append(nid)


func _compute_hpa_mapf_paths() -> void:
	sim_running = false
	for agent in agents:
		agent["cell"] = agent["start"]
		agent["world"] = _cell_center(agent["start"])
		agent["waypoint_index"] = 0
		agent["reached"] = false
		agent["avoid_vec"] = Vector2.ZERO
		agent["path_cells"] = []
		agent["path_world"] = PackedVector2Array()
		agent["cluster_path"] = []
		agent["abstract_segments"] = []

	var vertex_res := {}
	var edge_res := {}
	var solved := true

	for agent in agents:
		var start: Vector2i = agent["start"]
		var goal: Vector2i = agent["goal"]
		if blocked.has(start) or blocked.has(goal):
			solved = false
			break
		var cpath := _abstract_cluster_path(start, goal)
		if cpath.is_empty():
			solved = false
			break
		var allowed := _allowed_cells_from_cluster_path(cpath)
		var cells := _space_time_a_star_restricted(start, goal, allowed, vertex_res, edge_res)
		if cells.is_empty():
			solved = false
			break
		agent["cluster_path"] = cpath
		agent["abstract_segments"] = _cluster_segments(cpath)
		agent["path_cells"] = cells
		var world_path := PackedVector2Array()
		for c in cells:
			world_path.append(_cell_center(c))
		agent["path_world"] = world_path
		for t in range(cells.size()):
			vertex_res[_vkey(cells[t], t)] = agent["id"]
			if t > 0:
				edge_res[_ekey(cells[t - 1], cells[t], t - 1)] = agent["id"]
		var hold: Vector2i = cells[cells.size() - 1]
		for t in range(cells.size(), MAX_TIME + 1):
			vertex_res[_vkey(hold, t)] = agent["id"]

	if solved:
		status_text = "HPA* + MAPF + local avoidance: clusters + A* espaço-tempo + correção reativa"
	else:
		for agent in agents:
			agent["reached"] = true
		status_text = "Sem solução com a decomposição e a ordem atual"
	_update_labels(status_text)
	queue_redraw()


func _abstract_cluster_path(start: Vector2i, goal: Vector2i) -> Array:
	var start_c := _cluster_from_cell(start)
	var goal_c := _cluster_from_cell(goal)
	var open := [{"c": start_c, "f": _cluster_distance(start_c, goal_c)}]
	var came := {}
	var g := {}
	g[start_c] = 0
	while not open.is_empty():
		open.sort_custom(func(a, b): return int(a["f"]) < int(b["f"]))
		var current = open.pop_front()
		var cid: int = current["c"]
		if cid == goal_c:
			return _reconstruct_cluster_path(came, cid)
		for nid in cluster_adjacency.get(cid, []):
			var tentative := int(g.get(cid, 1_000_000)) + 1
			if tentative < int(g.get(nid, 1_000_000)):
				came[nid] = cid
				g[nid] = tentative
				open.append({"c": nid, "f": tentative + _cluster_distance(nid, goal_c)})
	return []


func _space_time_a_star_restricted(start: Vector2i, goal: Vector2i, allowed: Dictionary, vertex_res: Dictionary, edge_res: Dictionary) -> Array:
	var open := []
	var came_from := {}
	var g_score := {}
	var start_key := _skey(start, 0)
	open.append({"cell": start, "t": 0, "f": _manhattan(start, goal)})
	g_score[start_key] = 0
	while not open.is_empty():
		open.sort_custom(func(a, b): return int(a["f"]) < int(b["f"]))
		var current = open.pop_front()
		var cell: Vector2i = current["cell"]
		var t: int = current["t"]
		var current_key := _skey(cell, t)
		if cell == goal:
			return _reconstruct_path(came_from, cell, t)
		if t >= MAX_TIME:
			continue
		for move in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cell + move
			var nt := t + 1
			if not _is_walkable(nxt):
				continue
			if not allowed.has(nxt):
				continue
			if vertex_res.has(_vkey(nxt, nt)):
				continue
			if edge_res.has(_ekey(nxt, cell, t)):
				continue
			var nkey := _skey(nxt, nt)
			var tentative := int(g_score.get(current_key, 1_000_000)) + 1
			if tentative < int(g_score.get(nkey, 1_000_000)):
				came_from[nkey] = {"cell": cell, "t": t}
				g_score[nkey] = tentative
				open.append({"cell": nxt, "t": nt, "f": tentative + _manhattan(nxt, goal)})
	return []


func _allowed_cells_from_cluster_path(cpath: Array) -> Dictionary:
	var allowed := {}
	for cid in cpath:
		var rect := _cluster_rect(cid)
		for y in range(rect.position.y, rect.position.y + rect.size.y):
			for x in range(rect.position.x, rect.position.x + rect.size.x):
				var c := Vector2i(x, y)
				if _is_walkable(c):
					allowed[c] = true
	return allowed


func _update_agent_motion(delta: float) -> void:
	var all_reached := true
	for agent in agents:
		var path: PackedVector2Array = agent["path_world"]
		var idx: int = agent["waypoint_index"]
		if path.is_empty() or idx >= path.size():
			agent["reached"] = true
			continue
		all_reached = false
		var pos: Vector2 = agent["world"]
		var target: Vector2 = path[idx]
		if pos.distance_to(target) <= WAYPOINT_RADIUS:
			agent["world"] = target
			agent["cell"] = _world_to_cell(target)
			agent["waypoint_index"] = idx + 1
			if agent["waypoint_index"] >= path.size():
				agent["reached"] = true
				continue
			target = path[agent["waypoint_index"]]
			pos = agent["world"]
		var desired := (target - pos)
		if desired.length() > EPS:
			desired = desired.normalized() * AGENT_SPEED
		var avoid := _compute_reciprocal_avoidance(agent)
		agent["avoid_vec"] = avoid
		var velocity := desired + avoid
		if velocity.length() > AGENT_SPEED:
			velocity = velocity.normalized() * AGENT_SPEED
		agent["world"] = pos + velocity * delta
		agent["cell"] = _world_to_cell(agent["world"])
	if all_reached:
		sim_running = false
		status_text = "Todos os agentes alcançaram suas metas"
		_update_labels(status_text)


func _compute_reciprocal_avoidance(agent: Dictionary) -> Vector2:
	var pos: Vector2 = agent["world"]
	var repulse := Vector2.ZERO
	for other in agents:
		if other["id"] == agent["id"]:
			continue
		var delta_pos: Vector2 = pos - other["world"]
		var dist := delta_pos.length()
		if dist < EPS or dist > AVOID_RADIUS:
			continue
		var strength := (AVOID_RADIUS - dist) / AVOID_RADIUS
		repulse += delta_pos.normalized() * strength * AVOID_GAIN * 0.5
	return repulse


func _reconstruct_path(came_from: Dictionary, cell: Vector2i, t: int) -> Array:
	var out := [cell]
	var key := _skey(cell, t)
	while came_from.has(key):
		var prev = came_from[key]
		cell = prev["cell"]
		t = prev["t"]
		key = _skey(cell, t)
		out.push_front(cell)
	return out


func _reconstruct_cluster_path(came: Dictionary, cid: int) -> Array:
	var out := [cid]
	while came.has(cid):
		cid = came[cid]
		out.push_front(cid)
	return out


func _cluster_segments(cpath: Array) -> Array:
	var segs := []
	for i in range(cpath.size() - 1):
		segs.append([cluster_centers[cpath[i]], cluster_centers[cpath[i + 1]]])
	return segs


func _cluster_from_cell(cell: Vector2i) -> int:
	return _cluster_id(int(cell.x / CLUSTER_W), int(cell.y / CLUSTER_H))


func _cluster_id(cx: int, cy: int) -> int:
	return cy * cluster_cols + cx


func _cluster_rect(cid: int) -> Rect2i:
	var cx := cid % cluster_cols
	var cy := int(cid / cluster_cols)
	return Rect2i(cx * CLUSTER_W, cy * CLUSTER_H, CLUSTER_W, CLUSTER_H)


func _has_cluster_border_connection(a: int, b: int) -> bool:
	var ra := _cluster_rect(a)
	var rb := _cluster_rect(b)
	if ra.position.x + ra.size.x == rb.position.x or rb.position.x + rb.size.x == ra.position.x:
		var x1 := ra.position.x + ra.size.x - 1
		var x2 := rb.position.x
		if rb.position.x < ra.position.x:
			x1 = ra.position.x
			x2 = rb.position.x + rb.size.x - 1
		for y in range(max(ra.position.y, rb.position.y), min(ra.position.y + ra.size.y, rb.position.y + rb.size.y)):
			var ca := Vector2i(x1, y)
			var cb := Vector2i(x2, y)
			if _is_walkable(ca) and _is_walkable(cb):
				return true
	elif ra.position.y + ra.size.y == rb.position.y or rb.position.y + rb.size.y == ra.position.y:
		var y1 := ra.position.y + ra.size.y - 1
		var y2 := rb.position.y
		if rb.position.y < ra.position.y:
			y1 = ra.position.y
			y2 = rb.position.y + rb.size.y - 1
		for x in range(max(ra.position.x, rb.position.x), min(ra.position.x + ra.size.x, rb.position.x + rb.size.x)):
			var ca := Vector2i(x, y1)
			var cb := Vector2i(x, y2)
			if _is_walkable(ca) and _is_walkable(cb):
				return true
	return false


func _cluster_distance(a: int, b: int) -> int:
	var ax := a % cluster_cols
	var ay := int(a / cluster_cols)
	var bx := b % cluster_cols
	var by := int(b / cluster_cols)
	return abs(ax - bx) + abs(ay - by)


func _mouse_to_cell(mouse_pos: Vector2) -> Vector2i:
	return Vector2i(floor(mouse_pos.x / CELL_SIZE), floor(mouse_pos.y / CELL_SIZE))


func _world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(clamp(int(floor(pos.x / CELL_SIZE)), 0, GRID_W - 1), clamp(int(floor(pos.y / CELL_SIZE)), 0, GRID_H - 1))


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * CELL_SIZE, (cell.y + 0.5) * CELL_SIZE)


func _is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GRID_W and cell.y < GRID_H


func _is_walkable(cell: Vector2i) -> bool:
	return _is_inside(cell) and not blocked.has(cell)


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return abs(a.x - b.x) + abs(a.y - b.y)


func _skey(cell: Vector2i, t: int) -> String:
	return "%d,%d,%d" % [cell.x, cell.y, t]


func _vkey(cell: Vector2i, t: int) -> String:
	return _skey(cell, t)


func _ekey(a: Vector2i, b: Vector2i, t: int) -> String:
	return "%d,%d>%d,%d@%d" % [a.x, a.y, b.x, b.y, t]


func _update_labels(status: String = "") -> void:
	info_label.modulate = TEXT_COLOR
	legend_label.modulate = TEXT_COLOR
	var selected = agents[selected_agent] if not agents.is_empty() else {}
	var cluster_len := 0
	var low_len := 0
	if not selected.is_empty():
		cluster_len = max(selected["cluster_path"].size() - 1, 0)
		low_len = max(selected["path_cells"].size() - 1, 0)
	info_label.text = "Projeto introdutório HPA* + MAPF + local avoidance\nAgente selecionado: %d | abstrato(clusters): %d | refinado(células): %d\nStatus: %s" % [selected_agent + 1, cluster_len, low_len, status]
	legend_label.text = "Controles: [TAB] seleciona agente | [Clique esquerdo] define meta | [Clique direito] alterna obstáculo | [ESPAÇO] inicia/pausa | [R] restaura demo | [C] limpa obstáculos\nDidática: ciano=clusters, roxo=rota abstrata do agente selecionado, cores=planos MAPF, vetores amarelos=repulsão recíproca local inspirada em ORCA."


func _draw() -> void:
	_draw_grid()
	_draw_clusters()
	_draw_selected_abstract_path()
	_draw_agent_goals()
	_draw_agent_paths()
	_draw_avoidance_vectors()
	_draw_agents()


func _draw_grid() -> void:
	for y in range(GRID_H):
		for x in range(GRID_W):
			var cell := Vector2i(x, y)
			var rect := Rect2(Vector2(x * CELL_SIZE, y * CELL_SIZE), Vector2(CELL_SIZE, CELL_SIZE))
			draw_rect(rect, BLOCKED_COLOR if blocked.has(cell) else FREE_COLOR, true)
			draw_rect(rect, GRID_COLOR, false, 1.0)


func _draw_clusters() -> void:
	for cx in range(cluster_cols + 1):
		var x := cx * CLUSTER_W * CELL_SIZE
		draw_line(Vector2(x, 0), Vector2(x, GRID_H * CELL_SIZE), CLUSTER_COLOR, 2.0)
	for cy in range(cluster_rows + 1):
		var y := cy * CLUSTER_H * CELL_SIZE
		draw_line(Vector2(0, y), Vector2(GRID_W * CELL_SIZE, y), CLUSTER_COLOR, 2.0)


func _draw_selected_abstract_path() -> void:
	if agents.is_empty():
		return
	var agent = agents[selected_agent]
	for seg in agent["abstract_segments"]:
		draw_line(seg[0], seg[1], ABSTRACT_COLOR, 7.0)
	for cid in agent["cluster_path"]:
		draw_circle(cluster_centers[cid], 7.0, ABSTRACT_COLOR)


func _draw_agent_goals() -> void:
	for agent in agents:
		var goal: Vector2i = agent["goal"]
		var color: Color = AGENT_COLORS[agent["id"]]
		var rect := Rect2(Vector2(goal.x * CELL_SIZE, goal.y * CELL_SIZE), Vector2(CELL_SIZE, CELL_SIZE))
		draw_rect(rect, Color(color.r, color.g, color.b, GOAL_ALPHA), true)


func _draw_agent_paths() -> void:
	for agent in agents:
		var world_path: PackedVector2Array = agent["path_world"]
		var color: Color = AGENT_COLORS[agent["id"]]
		if world_path.size() < 2:
			continue
		for i in range(world_path.size() - 1):
			draw_line(world_path[i], world_path[i + 1], color, 4.0)
		for p in world_path:
			draw_circle(p, 4.0, color)


func _draw_avoidance_vectors() -> void:
	for agent in agents:
		var pos: Vector2 = agent["world"]
		var avoid: Vector2 = agent["avoid_vec"]
		if avoid.length() > 1.0:
			draw_line(pos, pos + avoid.normalized() * 28.0, AVOID_COLOR, 3.0)


func _draw_agents() -> void:
	for agent in agents:
		var color: Color = AGENT_COLORS[agent["id"]]
		var pos: Vector2 = agent["world"]
		draw_circle(pos, 13.0, color)
		draw_circle(pos, 16.0, SELECT_COLOR if agent["id"] == selected_agent else GRID_COLOR)
