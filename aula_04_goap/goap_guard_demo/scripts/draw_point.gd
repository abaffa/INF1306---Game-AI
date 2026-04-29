extends Marker2D

@export var _color:Color = Color(0,0,0,0)
@export var _text:String = ""


func _ready() -> void:
	queue_redraw()
	
func _draw() -> void:
	var local_pos = to_local(global_position)
	_draw_point(local_pos, _color, _text)

func _draw_point(pos: Vector2, color: Color, label_text: String) -> void:
	draw_circle(pos, 26.0, color)
	draw_string(ThemeDB.fallback_font, pos + Vector2(-24, -34), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
