extends Node2D

@export var safe_radius: float = 30.0

func _draw() -> void:
	draw_rect(Rect2(Vector2(-32, -26), Vector2(64, 52)), Color(0.45, 0.28, 0.12))
	draw_polygon(
		PackedVector2Array([Vector2(-38, -26), Vector2(0, -54), Vector2(38, -26)]),
		PackedColorArray([Color(0.35, 0.15, 0.1)])
	)
	draw_rect(Rect2(Vector2(-10, 0), Vector2(20, 26)), Color(0.22, 0.14, 0.08))
	draw_circle(Vector2.ZERO, safe_radius, Color(0.5, 0.7, 1.0, 0.08))
	draw_string(ThemeDB.fallback_font, Vector2(-28, 50), "Cabana", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	
	#draw_arc(Vector2.ZERO, safe_radius, 0, TAU, 64, Color.BLACK, 2, true)
