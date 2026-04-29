extends Node2D

const FISH_COUNT := 30
const WORLD_SIZE := Vector2(1280.0, 720.0)
const FISH_SCENE := preload("res://scripts/Fish.gd")

@onready var fish_container: Node2D = $FishContainer
@onready var info_label: Label = $HUD/Info

var fishes: Array = []
var paused_sim := false

func _ready() -> void:
	randomize()
	_spawn_school()
	_update_info()

func _spawn_school() -> void:
	for i in range(FISH_COUNT):
		var fish := Node2D.new()
		fish.set_script(FISH_SCENE)
		fish.global_position = Vector2(
			randf_range(WORLD_SIZE.x * 0.2, WORLD_SIZE.x * 0.8),
			randf_range(WORLD_SIZE.y * 0.2, WORLD_SIZE.y * 0.8)
		)
		fish.velocity = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(70.0, 130.0)
		fish.world_size = WORLD_SIZE
		fish.school = fishes
		fish_container.add_child(fish)
		fishes.append(fish)

func _process(_delta: float) -> void:
	for fish in fishes:
		fish.school = fishes
		fish.paused_sim = paused_sim
	_update_info()

func _update_info() -> void:
	info_label.text = "Boids - Fish Schooling\n" + \
		"Agentes: %d\n" % fishes.size() + \
		"Regras: separação, alinhamento, coesão + borda suave\n" + \
		"Teclas: [R] respawn  [Espaço] pausar"

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		paused_sim = !paused_sim
		#get_tree().paused = paused_sim
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R:
		for fish in fishes:
			fish.queue_free()
		fishes.clear()
		_spawn_school()
