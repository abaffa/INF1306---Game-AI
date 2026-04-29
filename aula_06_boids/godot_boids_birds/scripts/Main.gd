extends Node2D

@export var bird_scene: PackedScene
@export var bird_count := 30
@export var world_size := Vector2(1280, 720)
@export var margin := 60.0
@export var debug_vision := false

var birds: Array = []
var paused := false

func _ready() -> void:
	randomize()
	_spawn_birds()
	_update_debug_state()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		paused = !paused
		for i in bird_count:
			birds[i].paused = paused
		#get_tree().paused = paused
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				_reset_birds()
			KEY_V:
				debug_vision = !debug_vision
				_update_debug_state()

func _spawn_birds() -> void:
	birds.clear()
	for i in bird_count:
		var bird = bird_scene.instantiate()
		bird.position = Vector2(
			randf_range(margin, world_size.x - margin),
			randf_range(margin, world_size.y - margin)
		)
		var angle = randf_range(0.0, TAU)
		bird.velocity = Vector2.RIGHT.rotated(angle) * randf_range(90.0, 150.0)
		bird.world_rect = Rect2(Vector2.ZERO, world_size)
		add_child(bird)
		birds.append(bird)
	for bird in birds:
		bird.all_birds = birds
		bird.set_debug_visible(debug_vision)

func _reset_birds() -> void:
	for bird in birds:
		bird.queue_free()
	await get_tree().process_frame
	_spawn_birds()

func _update_debug_state() -> void:
	for bird in birds:
		if is_instance_valid(bird):
			bird.set_debug_visible(debug_vision)
