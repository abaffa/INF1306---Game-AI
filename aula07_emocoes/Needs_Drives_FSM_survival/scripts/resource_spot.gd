extends Node2D
class_name ResourceSpot

var title := "Spot"
var kind := "FOOD"
var base_color := Color.WHITE
var radius := 34.0

func _ready() -> void:
	var label := Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(-55, 38)
	label.size = Vector2(110, 24)
	add_child(label)

func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, base_color)
	draw_circle(Vector2.ZERO, radius + 4, Color(1,1,1,0.15))
	match kind:
		"FOOD":
			draw_circle(Vector2(-10,-3), 8, Color(0.95,0.15,0.12))
			draw_line(Vector2(-7,-12), Vector2(0,-22), Color(0.1,0.45,0.12), 3)
		"SLEEP":
			draw_rect(Rect2(Vector2(-20,-9), Vector2(40,18)), Color(0.8,0.9,1.0))
			draw_rect(Rect2(Vector2(-20,-19), Vector2(16,10)), Color(1,1,1))
		"SOCIAL":
			draw_circle(Vector2(-10,-5), 8, Color(1,0.95,0.75))
			draw_circle(Vector2(10,-5), 8, Color(1,0.95,0.75))
			draw_arc(Vector2.ZERO, 16, 0.2, 2.9, 24, Color(0.1,0.1,0.1), 3)
