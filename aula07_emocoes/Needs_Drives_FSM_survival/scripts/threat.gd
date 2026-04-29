extends Node2D
class_name Threat

var time := 0.0
var center := Vector2(630, 520)

func _process(delta: float) -> void:
	time += delta
	position = center + Vector2(cos(time * 0.7) * 180.0, sin(time * 1.1) * 75.0)
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 72, Color(0.8, 0.1, 0.1, 0.10))
	draw_circle(Vector2.ZERO, 27, Color(0.55, 0.06, 0.06))
	draw_circle(Vector2(-10,-6), 4, Color.WHITE)
	draw_circle(Vector2(10,-6), 4, Color.WHITE)
	draw_circle(Vector2(-9,-6), 2, Color.BLACK)
	draw_circle(Vector2(11,-6), 2, Color.BLACK)
	draw_line(Vector2(-14,11), Vector2(14,11), Color.BLACK, 3)
