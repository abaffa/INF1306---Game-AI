extends Area2D

@export var speed := 420.0
@export var life := 1.6

var dir := Vector2.RIGHT
var _owner: Node = null

func setup(d: Vector2, spd: float, _own: Node) -> void:
	dir = d.normalized() if d.length() > 0.001 else Vector2.RIGHT
	speed = spd
	_owner = _own
	rotation = dir.angle()

func _physics_process(dt):
	global_position += dir * speed * dt
	life -= dt
	if life <= 0.0:
		queue_free()

func _on_body_entered(body: Node) -> void:
	if body == owner:
		return
	if body.is_in_group("player"):
		print("Player hit!")
	queue_free()
