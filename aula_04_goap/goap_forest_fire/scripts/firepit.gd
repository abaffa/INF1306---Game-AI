extends Node2D

@export var safe_radius: float = 170.0

@export var firewood_stock: int = 50
@export var low_threshold: int = 35
@export var consume_amount: int = 5
@export var consume_interval: float = 0.7	

var _timer := 0.0

func _process(delta: float) -> void:
	_timer += delta
	if _timer >= consume_interval:
		_timer = 0.0
		firewood_stock = max(0, firewood_stock - consume_amount)
		queue_redraw()

func is_lit() -> bool:
	return firewood_stock > 0

func add_wood(amount: int) -> void:
	firewood_stock += max(0, amount)
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 34.0, Color(0.15, 0.12, 0.08))

	draw_line(Vector2(-18, 22), Vector2(18, 12), Color(0.45, 0.28, 0.12), 4.0)
	draw_line(Vector2(-18, 12), Vector2(18, 22), Color(0.45, 0.28, 0.12), 4.0)
		
	if is_lit():
		draw_circle(Vector2.ZERO, safe_radius, Color(1.0, 0.6, 0.2, 0.17))
		draw_polygon(
			PackedVector2Array([Vector2(-8, 18), Vector2(0, -24), Vector2(8, 18)]),
			PackedColorArray([Color(1.0, 0.35, 0.1)])
		)
		draw_polygon(
			PackedVector2Array([Vector2(-5, 16), Vector2(0, -12), Vector2(5, 16)]),
			PackedColorArray([Color(1.0, 0.8, 0.3)])
		)
	else:
		draw_circle(Vector2.ZERO, safe_radius, Color(0.22, 0.22, 0.22))

	draw_string(ThemeDB.fallback_font, Vector2(-28, 60), "Fogueira",HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color.WHITE)
	
	#draw_arc(Vector2.ZERO, safe_radius, 0, TAU, 64, Color.BLACK, 2, true)
