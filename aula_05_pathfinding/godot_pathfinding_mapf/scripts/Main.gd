extends Node2D

const CELL_SIZE := 48
const GRID_W := 20
const GRID_H := 12
const STEP_DURATION := 0.28
const AGENT_RADIUS := 12.0
const MAX_TIME := 96

const FREE_COLOR := Color(0.14, 0.14, 0.18)
const BLOCKED_COLOR := Color(0.40, 0.18, 0.18)
const GRID_COLOR := Color(0.26, 0.26, 0.32)
const SELECT_COLOR := Color(1.0, 1.0, 1.0, 0.95)
const TEXT_COLOR := Color(0.92, 0.92, 0.95)
const GOAL_ALPHA := 0.22
const AGENT_COLORS := [
	Color(0.95, 0.55, 0.35),
	Color(0.35, 0.85, 0.95),
	Color(0.90, 0.82, 0.30)
]

@onready var info_label: Label = $HUD/InfoLabel
@onready var legend_label: Label = $HUD/LegendLabel

var blocked := {}
var agents: Array = []
var selected_agent := 0
var step_timer := 0.0
var sim_step := 0
var sim_running := false
var status_text := ""

func _ready() -> void:
	_build_demo_obstacles()
	_build_demo_agents()
	_compute_mapf_paths()
	queue_redraw()


func _process(delta: float) -> void:
	if not sim_running:
		return
	step_timer += delta
	while step_timer >= STEP_DURATION:
		step_timer -= STEP_DURATION
		_advance_simulation_step()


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
				_build_demo_agents()
				_compute_mapf_paths()
			KEY_C:
				blocked.clear()
				_compute_mapf_paths()
			KEY_SPACE:
				_toggle_simulation()


func _handle_mouse(event: InputEventMouseButton) -> void:
	var cell := _mouse_to_cell(event.position)
	if not _is_inside(cell):
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if blocked.has(cell):
			return
		agents[selected_agent]["goal"] = cell
		_compute_mapf_paths()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		for agent in agents:
			if cell == agent["start"] or cell == agent["goal"]:
				return
		if blocked.has(cell):
			blocked.erase(cell)
		else:
			blocked[cell] = true
		_compute_mapf_paths()


func _toggle_simulation() -> void:
	sim_running = not sim_running
	if sim_running:
		status_text = "Simulação em execução"
	else:
		status_text = "Simulação pausada"
	_update_labels(status_text)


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
		var path_cells: Array[Vector2i] = []
		agents.append({
			"id": i,
			"start": starts[i],
			"goal": goals[i],
			"cell": starts[i],
			"world": _cell_center(starts[i]),
			"path_cells": path_cells,
			"path_world": PackedVector2Array(),
			"step_index": 0,
			"fraction": 0.0,
			"reached": false
		})
	selected_agent = 0
	sim_running = false
	step_timer = 0.0
	sim_step = 0


func _compute_mapf_paths() -> void:
	sim_running = false
	step_timer = 0.0
	sim_step = 0
	for agent in agents:
		agent["cell"] = agent["start"]
		agent["world"] = _cell_center(agent["start"])
		agent["step_index"] = 0
		agent["fraction"] = 0.0
		agent["reached"] = false

	var vertex_res := {}
	var edge_res := {}
	var solved := true
	for agent in agents:
		var start: Vector2i = agent["start"]
		var goal: Vector2i = agent["goal"]
		if blocked.has(start) or blocked.has(goal):
			solved = false
			break
		var cells := _space_time_a_star(start, goal, vertex_res, edge_res)
		if cells.is_empty():
			solved = false
			break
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
		status_text = "MAPF: solução encontrada com reservas de vértice e aresta"
	else:
		for agent in agents:
			agent["path_cells"] = []
			agent["path_world"] = PackedVector2Array()
			agent["reached"] = true
		status_text = "MAPF: sem solução com a ordem de prioridade atual"
	_update_labels(status_text)
	queue_redraw()


func _space_time_a_star(start: Vector2i, goal: Vector2i, vertex_res: Dictionary, edge_res: Dictionary) -> Array[Vector2i]:
	var open: Array = []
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

		var moves := [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		for move in moves:
			var nxt: Vector2i = cell + move
			var nt := t + 1
			if not _is_walkable(nxt):
				continue
			if vertex_res.has(_vkey(nxt, nt)):
				continue
			# evita troca simultânea de posições
			if edge_res.has(_ekey(nxt, cell, t)):
				continue
			var nkey := _skey(nxt, nt)
			var tentative := int(g_score.get(current_key, 1_000_000)) + 1
			if tentative < int(g_score.get(nkey, 1_000_000)):
				came_from[nkey] = {"cell": cell, "t": t}
				g_score[nkey] = tentative
				open.append({"cell": nxt, "t": nt, "f": tentative + _manhattan(nxt, goal)})
	return []


func _reconstruct_path(came_from: Dictionary, cell: Vector2i, t: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = [cell]
	var key := _skey(cell, t)
	while came_from.has(key):
		var prev = came_from[key]
		cell = prev["cell"]
		t = prev["t"]
		key = _skey(cell, t)
		out.push_front(cell)
	return out


func _advance_simulation_step() -> void:
	var all_reached := true
	for agent in agents:
		var cells: Array = agent["path_cells"]
		if cells.is_empty():
			continue
		var idx: int = agent["step_index"]
		if idx >= cells.size() - 1:
			agent["reached"] = true
			agent["cell"] = agent["goal"]
			agent["world"] = _cell_center(agent["goal"])
			continue
		all_reached = false
		agent["step_index"] = idx + 1
		agent["cell"] = cells[idx + 1]
		agent["world"] = _cell_center(cells[idx + 1])
	sim_step += 1
	if all_reached:
		sim_running = false
		status_text = "MAPF: todos os agentes chegaram sem colisões"
	_update_labels(status_text)
	queue_redraw()


func _update_labels(status: String) -> void:
	info_label.modulate = TEXT_COLOR
	legend_label.modulate = TEXT_COLOR
	var costs := []
	for agent in agents:
		var pw: PackedVector2Array = agent["path_world"]
		costs.append(str(max(pw.size() - 1, 0)))
	info_label.text = "Projeto introdutório de MAPF (prioritized planning com A* espaço-tempo)\nCustos por agente: [" + ", ".join(costs) + "] | Passo atual: %d\nStatus: %s" % [sim_step, status]
	legend_label.text = "[TAB] seleciona agente | [Clique esquerdo] define meta do agente selecionado | [Clique direito] alterna obstáculo | [ESPAÇO] inicia/pausa | [R] restaura demo | [C] limpa obstáculos\nConceitos: reserva de vértice, reserva de aresta e planejamento sequencial por prioridade."


func _draw() -> void:
	_draw_grid()
	_draw_goals()
	_draw_paths()
	_draw_agents()


func _draw_grid() -> void:
	for y in range(GRID_H):
		for x in range(GRID_W):
			var cell := Vector2i(x, y)
			var rect := Rect2(Vector2(x * CELL_SIZE, y * CELL_SIZE), Vector2(CELL_SIZE, CELL_SIZE))
			var color := BLOCKED_COLOR if blocked.has(cell) else FREE_COLOR
			draw_rect(rect, color, true)
			draw_rect(rect, GRID_COLOR, false, 1.0)


func _draw_goals() -> void:
	for i in range(agents.size()):
		var agent = agents[i]
		var goal: Vector2i = agent["goal"]
		var color: Color = AGENT_COLORS[i % AGENT_COLORS.size()]
		var rect := Rect2(Vector2(goal.x * CELL_SIZE, goal.y * CELL_SIZE), Vector2(CELL_SIZE, CELL_SIZE))
		draw_rect(rect, Color(color.r, color.g, color.b, GOAL_ALPHA), true)


func _draw_paths() -> void:
	for i in range(agents.size()):
		var agent = agents[i]
		var color: Color = AGENT_COLORS[i % AGENT_COLORS.size()]
		var pw: PackedVector2Array = agent["path_world"]
		if pw.size() < 2:
			continue
		for j in range(pw.size() - 1):
			draw_line(pw[j], pw[j + 1], color, 4.0)
		for p in pw:
			draw_circle(p, 4.0, color)


func _draw_agents() -> void:
	for i in range(agents.size()):
		var agent = agents[i]
		var color: Color = AGENT_COLORS[i % AGENT_COLORS.size()]
		var world: Vector2 = agent["world"]
		draw_circle(world, AGENT_RADIUS, color)
		if i == selected_agent:
			draw_circle(world, AGENT_RADIUS + 5.0, SELECT_COLOR)


func _mouse_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(floor(pos.x / CELL_SIZE), floor(pos.y / CELL_SIZE))


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * CELL_SIZE, (cell.y + 0.5) * CELL_SIZE)


func _is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GRID_W and cell.y < GRID_H


func _is_walkable(cell: Vector2i) -> bool:
	return _is_inside(cell) and not blocked.has(cell)


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return abs(a.x - b.x) + abs(a.y - b.y)


func _skey(cell: Vector2i, t: int) -> String:
	return "%d,%d@%d" % [cell.x, cell.y, t]


func _vkey(cell: Vector2i, t: int) -> String:
	return _skey(cell, t)


func _ekey(a: Vector2i, b: Vector2i, t: int) -> String:
	return "%d,%d>%d,%d@%d" % [a.x, a.y, b.x, b.y, t]
