extends Node2D
const AGENT_SCENE := preload("res://scenes/agent.tscn")
@onready var maze: Maze = $Maze
@onready var agents_node: Node2D = $Agents
@onready var info_label: Label = $CanvasLayer/InfoLabel
var goal_position := Vector2.ZERO
var paused_sim := false
var debug_enabled := false
func _ready() -> void:
	randomize()
	goal_position = maze.target_position
	_spawn_agents()
	update_label()
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R: reset_simulation()
			KEY_P, KEY_SPACE:
				paused_sim = not paused_sim
				get_tree().paused = paused_sim
				update_label()
			KEY_V:
				debug_enabled = not debug_enabled
				for a in agents_node.get_children(): a.debug_draw = debug_enabled
				update_label()
			KEY_W: _move_goal(Vector2(0, -maze.CELL))
			KEY_S: _move_goal(Vector2(0, maze.CELL))
			KEY_A: _move_goal(Vector2(-maze.CELL, 0))
			KEY_D: _move_goal(Vector2(maze.CELL, 0))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		goal_position = maze.cell_to_world(maze.world_to_cell(event.position))
		maze.target_position = goal_position
		maze.queue_redraw()
		_repath_all()
func _move_goal(offset: Vector2) -> void:
	goal_position += offset
	goal_position = maze.cell_to_world(maze.world_to_cell(goal_position))
	maze.target_position = goal_position
	maze.queue_redraw()
	_repath_all()
func _spawn_agents() -> void:
	for child in agents_node.get_children(): child.queue_free()
	await get_tree().process_frame
	var spawn_cells: Array[Vector2i] = []
	for y in range(min(maze.ROWS, 4)):
		for x in range(min(maze.COLS, 4)):
			spawn_cells.append(Vector2i(x, y))
	for i in 30:
		var a = AGENT_SCENE.instantiate()
		agents_node.add_child(a)
		var cell: Vector2i = spawn_cells[i % spawn_cells.size()]
		var jitter = Vector2(randf_range(-8, 8), randf_range(-8, 8))
		a.setup(i, maze, self, maze.cell_to_world(cell) + jitter)
		a.debug_draw = debug_enabled
func _repath_all() -> void:
	for a in agents_node.get_children(): a.recompute_path()
func reset_simulation() -> void:
	get_tree().paused = false
	paused_sim = false
	maze.generate()
	goal_position = maze.target_position
	_spawn_agents()
	update_label()
func update_label() -> void:
	info_label.text = "Humans in Maze (corrigido)\n30 agentes com caminho global em grade + separação local\nClique/WASD: mover alvo | R: reset | Espaço/P: pausa | V: debug\nPausa: %s | Debug: %s" % [str(paused_sim), str(debug_enabled)]
