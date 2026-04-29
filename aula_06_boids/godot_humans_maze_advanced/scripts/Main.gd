extends Node2D

const AGENT_SCENE := preload("res://scenes/HumanAgent.tscn")
const AGENT_COUNT := 30

@onready var maze = $Maze
@onready var agents_node: Node2D = $Agents
@onready var info_label: Label = $UI/Info

var goal_position := Vector2.ZERO
var paused_sim := false
var debug_enabled := false
var agents: Array = []

func _ready() -> void:
	randomize()
	maze.generate()
	goal_position = maze.cell_to_world(Vector2i(maze.COLS - 1, maze.ROWS - 1))
	maze.goal_position = goal_position
	_spawn_agents()
	_update_label()

func _spawn_agents() -> void:
	for child in agents_node.get_children():
		child.queue_free()
	agents.clear()
	await get_tree().process_frame

	var spawn_cells := []
	for y in range(min(maze.ROWS, 4)):
		for x in range(min(maze.COLS, 4)):
			spawn_cells.append(Vector2i(x, y))
	spawn_cells.shuffle()

	for i in range(AGENT_COUNT):
		var a = AGENT_SCENE.instantiate()
		agents_node.add_child(a)
		agents.append(a)

		var cell :Vector2i = spawn_cells[i % spawn_cells.size()]
		var start_pos :Vector2= maze.cell_to_world(cell) + Vector2(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
		a.setup(i, maze, self, start_pos)
		a.debug_draw = debug_enabled

	_refresh_agent_neighbors()

func _refresh_agent_neighbors() -> void:
	for a in agents:
		if is_instance_valid(a):
			a.all_agents = agents

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				reset_simulation()
			KEY_SPACE, KEY_P:
				paused_sim = !paused_sim
				get_tree().paused = paused_sim
				_update_label()
			KEY_V:
				debug_enabled = !debug_enabled
				for a in agents:
					if is_instance_valid(a):
						a.debug_draw = debug_enabled
						a.queue_redraw()
				_update_label()
			KEY_G:
				goal_position = maze.cell_to_world(Vector2i(maze.COLS - 1, maze.ROWS - 1))
				maze.goal_position = goal_position
				_repath_all()
			KEY_W:
				_move_goal_by_cell(Vector2i(0, -1))
			KEY_S:
				_move_goal_by_cell(Vector2i(0, 1))
			KEY_A:
				_move_goal_by_cell(Vector2i(-1, 0))
			KEY_D:
				_move_goal_by_cell(Vector2i(1, 0))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var cell :Vector2i= maze.world_to_cell(event.position)
		goal_position = maze.cell_to_world(cell)
		maze.goal_position = goal_position
		_repath_all()

func _move_goal_by_cell(delta_cell: Vector2i) -> void:
	var cell :Vector2i= maze.world_to_cell(goal_position) + delta_cell
	cell.x = clamp(cell.x, 0, maze.COLS - 1)
	cell.y = clamp(cell.y, 0, maze.ROWS - 1)
	goal_position = maze.cell_to_world(cell)
	maze.goal_position = goal_position
	_repath_all()

func _repath_all() -> void:
	for a in agents:
		if is_instance_valid(a):
			a.request_repath()
	maze.queue_redraw()

func reset_simulation() -> void:
	get_tree().paused = false
	paused_sim = false
	maze.generate()
	goal_position = maze.cell_to_world(Vector2i(maze.COLS - 1, maze.ROWS - 1))
	maze.goal_position = goal_position
	_spawn_agents()
	_update_label()

func _process(_delta: float) -> void:
	_update_label()

func _update_label() -> void:
	info_label.text = "Humans in Maze Advanced\n" + \
		"30 agentes | A* global + fila em corredores + congestion avoidance + follow-the-leader + RVO/ORCA simplificado\n" + \
		"Mouse: alvo | WASD: mover alvo por célula | R: novo labirinto | Espaço/P: pausa | V: debug | G: saída\n" + \
		("PAUSADO | " if paused_sim else "") + ("DEBUG ON" if debug_enabled else "DEBUG OFF")
