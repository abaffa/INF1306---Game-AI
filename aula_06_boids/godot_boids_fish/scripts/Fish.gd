extends Node2D

@export var max_speed := 140.0
@export var min_speed := 60.0
@export var max_force := 140.0
@export var neighbor_radius := 85.0
@export var separation_radius := 32.0
@export var separation_weight := 10.9
@export var alignment_weight := 1.1
@export var cohesion_weight := 0#0.75
@export var boundary_weight := 0.9
@export var body_length := 18.0
@export var body_width := 10.0

var velocity := Vector2.ZERO
var school: Array = []
var world_size := Vector2(1280.0, 720.0)

var paused_sim := false

func _ready() -> void:
	z_index = 1
	queue_redraw()

func _physics_process(delta: float) -> void:
	
	if not paused_sim:
		var acceleration := Vector2.ZERO
		acceleration += _separation() * separation_weight
		acceleration += _alignment() * alignment_weight
		acceleration += _cohesion() * cohesion_weight
		acceleration += _soft_boundary() * boundary_weight
		
		if acceleration.length() > max_force:
			acceleration = acceleration.normalized() * max_force
		
		velocity += acceleration * delta
		var speed := velocity.length()
		if speed > max_speed:
			velocity = velocity.normalized() * max_speed
		elif speed < min_speed:
			if speed == 0.0:
				velocity = Vector2.RIGHT.rotated(randf() * TAU) * min_speed
			else:
				velocity = velocity.normalized() * min_speed
		
		position += velocity * delta
		rotation = velocity.angle()
		_wrap_world()
		queue_redraw()

func _separation() -> Vector2:
	var steer := Vector2.ZERO
	var count := 0
	for other in school:
		if other == self:
			continue
		var d := global_position.distance_to(other.global_position)
		if d > 0.0 and d < separation_radius:
			var push :Vector2 = (global_position - other.global_position).normalized()
			steer += push / max(d, 0.001)
			count += 1
	if count > 0:
		steer /= count
	return _steer_to(steer)

func _alignment() -> Vector2:
	var avg_vel := Vector2.ZERO
	var count := 0
	for other in school:
		if other == self:
			continue
		var d := global_position.distance_to(other.global_position)
		if d < neighbor_radius:
			avg_vel += other.velocity
			count += 1
	if count == 0:
		return Vector2.ZERO
	avg_vel /= count
	if avg_vel.length() == 0.0:
		return Vector2.ZERO
	var desired := avg_vel.normalized() * max_speed
	return _steer_to(desired)

func _cohesion() -> Vector2:
	var center := Vector2.ZERO
	var count := 0
	for other in school:
		if other == self:
			continue
		var d := global_position.distance_to(other.global_position)
		if d < neighbor_radius:
			center += other.global_position
			count += 1
	if count == 0:
		return Vector2.ZERO
	center /= count
	var desired := (center - global_position)
	if desired.length() == 0.0:
		return Vector2.ZERO
	desired = desired.normalized() * max_speed
	return _steer_to(desired)

func _soft_boundary() -> Vector2:
	var margin := 120.0
	var desired := Vector2.ZERO
	if position.x < margin:
		desired.x = max_speed
	elif position.x > world_size.x - margin:
		desired.x = -max_speed
	if position.y < margin:
		desired.y = max_speed
	elif position.y > world_size.y - margin:
		desired.y = -max_speed
	if desired == Vector2.ZERO:
		return Vector2.ZERO
	return _steer_to(desired)

func _steer_to(desired: Vector2) -> Vector2:
	if desired == Vector2.ZERO:
		return Vector2.ZERO
	var steer := desired - velocity
	if steer.length() > max_force:
		steer = steer.normalized() * max_force
	return steer

func _wrap_world() -> void:
	if position.x < 0.0:
		position.x += world_size.x
	elif position.x > world_size.x:
		position.x -= world_size.x
	if position.y < 0.0:
		position.y += world_size.y
	elif position.y > world_size.y:
		position.y -= world_size.y

func _draw() -> void:
	# Corpo do peixe (triângulo alongado)
	var p1 := Vector2(body_length * 0.6, 0)
	var p2 := Vector2(-body_length * 0.5, -body_width * 0.5)
	var p3 := Vector2(-body_length * 0.15, 0)
	var p4 := Vector2(-body_length * 0.5, body_width * 0.5)
	draw_colored_polygon(PackedVector2Array([p1, p2, p3, p4]), Color(0.35, 0.75, 0.95, 1.0))
	# Cauda
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-body_length * 0.55, 0),
			Vector2(-body_length * 0.9, -body_width * 0.55),
			Vector2(-body_length * 0.82, 0),
			Vector2(-body_length * 0.9, body_width * 0.55)
		]),
		Color(0.2, 0.55, 0.8, 1.0)
	)
	# Olho
	draw_circle(Vector2(body_length * 0.18, -1.5), 1.8, Color.BLACK)
