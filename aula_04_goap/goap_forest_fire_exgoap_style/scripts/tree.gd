extends Node2D

@export var tree_name: String = "Tree"
@export var wood_amount: int = 400
@export var max_wood_amount: int = 400

func take_wood(amount: int) -> int:
	var taken :int= min(amount, wood_amount)
	wood_amount -= taken
	queue_redraw()
	return taken

func _draw() -> void:
	if wood_amount > 0:
		draw_rect(Rect2(Vector2(-8, 8), Vector2(16, 42)), Color(0.45, 0.28, 0.1))
		if max_wood_amount * 0.66 <= wood_amount:
			draw_circle(Vector2.ZERO, 26.0, Color(0.15, 0.55, 0.2))
		if max_wood_amount * 0.33 <=wood_amount:
			draw_circle(Vector2(-15, 8), 18.0, Color(0.1, 0.45, 0.18))
		if max_wood_amount * 0.15 <=wood_amount:
			draw_circle(Vector2(15, 8), 18.0, Color(0.1, 0.45, 0.18))
		draw_string(ThemeDB.fallback_font, Vector2(-34, 66), "%s: %d" % [tree_name, wood_amount], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
