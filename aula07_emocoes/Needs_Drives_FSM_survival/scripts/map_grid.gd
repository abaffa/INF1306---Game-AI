extends Node2D

func _draw() -> void:
	for x in range(0, 1281, 64):
		draw_line(Vector2(x, 0), Vector2(x, 720), Color(1,1,1,0.05), 1)
	for y in range(0, 721, 64):
		draw_line(Vector2(0, y), Vector2(1280, y), Color(1,1,1,0.05), 1)
