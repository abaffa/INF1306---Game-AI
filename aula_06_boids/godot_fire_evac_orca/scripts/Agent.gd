extends RefCounted
class_name EvacAgent

var id: int = 0
var position: Vector2
var velocity: Vector2 = Vector2.ZERO
var radius: float = 8.0
var max_speed: float = 100.0
var pref_velocity: Vector2 = Vector2.ZERO
var goal_index: int = -1
var path: Array[Vector2i] = []
var path_cursor: int = 0
var evacuated: bool = false
var panic: float = 0.0
var color: Color = Color.WHITE

func _init(p_id: int, p_pos: Vector2):
	id = p_id
	position = p_pos
	color = Color.from_hsv(randf(), 0.35, 0.95)
