extends Node2D

@export var max_speed := 160.0
@export var min_speed := 80.0
@export var max_force := 70.0
@export var neighbor_radius := 95.0
@export var separation_radius := 30.0
@export var separation_weight := 1.8
@export var alignment_weight := 1.0
@export var cohesion_weight := 0.9
@export var border_weight := 1.2
@export var border_margin := 70.0
@export var wander_weight := 0.22

var velocity := Vector2.RIGHT * 120.0
var all_birds: Array = []
var world_rect := Rect2(0, 0, 1280, 720)
var wing_time := 0.0
var paused := false

@onready var wing_top: Line2D = $WingTop
@onready var wing_bottom: Line2D = $WingBottom
@onready var debug_node: Node2D = $Debug

func _process(delta: float) -> void:
	if not paused:
		var accel = _compute_boids_force()
		velocity += accel * delta
		var speed = velocity.length()
		if speed > max_speed:
			velocity = velocity.normalized() * max_speed
		elif speed < min_speed:
			velocity = velocity.normalized() * min_speed
		position += velocity * delta
		rotation = velocity.angle()
		_apply_soft_bounds(delta)
		_animate_wings(delta)
		queue_redraw()

func _compute_boids_force() -> Vector2:
	var separation = Vector2.ZERO
	var alignment = Vector2.ZERO
	var cohesion_center = Vector2.ZERO
	var count_neighbors := 0
	var count_separation := 0

	for other in all_birds:
		if other == self or not is_instance_valid(other):
			continue
		var offset = other.position - position
		var d = offset.length()
		if d <= 0.001:
			continue
		if d < neighbor_radius:
			alignment += other.velocity
			cohesion_center += other.position
			count_neighbors += 1
		if d < separation_radius:
			separation -= offset.normalized() / max(d, 1.0)
			count_separation += 1

	var steer = Vector2.ZERO

	if count_separation > 0:
		separation /= float(count_separation)
		separation = _steer_towards(separation.normalized() * max_speed)
		steer += separation * separation_weight

	if count_neighbors > 0:
		alignment /= float(count_neighbors)
		alignment = _steer_towards(alignment.normalized() * max_speed)
		var cohesion_target = (cohesion_center / float(count_neighbors)) - position
		var cohesion = _steer_towards(cohesion_target.normalized() * max_speed)
		steer += alignment * alignment_weight
		steer += cohesion * cohesion_weight

	steer += _border_force() * border_weight
	steer += _wander_force() * wander_weight

	if steer.length() > max_force:
		steer = steer.normalized() * max_force
	return steer

func _steer_towards(desired: Vector2) -> Vector2:
	if desired.length() < 0.001:
		return Vector2.ZERO
	var steer = desired - velocity
	if steer.length() > max_force:
		steer = steer.normalized() * max_force
	return steer

func _border_force() -> Vector2:
	var desired = Vector2.ZERO
	if position.x < world_rect.position.x + border_margin:
		desired.x = max_speed
	elif position.x > world_rect.end.x - border_margin:
		desired.x = -max_speed
	if position.y < world_rect.position.y + border_margin:
		desired.y = max_speed
	elif position.y > world_rect.end.y - border_margin:
		desired.y = -max_speed
	return _steer_towards(desired)

func _wander_force() -> Vector2:
	var t = Time.get_ticks_msec() * 0.001
	var phase = sin(t * 0.8 + get_instance_id() * 0.013)
	return Vector2.from_angle(velocity.angle() + phase * 0.8) * max_force * 0.35

func _apply_soft_bounds(_delta: float) -> void:
	position.x = clamp(position.x, world_rect.position.x - 10.0, world_rect.end.x + 10.0)
	position.y = clamp(position.y, world_rect.position.y - 10.0, world_rect.end.y + 10.0)

func _animate_wings(delta: float) -> void:
	wing_time += delta * (7.5 + velocity.length() / 60.0)
	var flap = sin(wing_time) * 10.0
	wing_top.points[1] = Vector2(-16, -8 - flap)
	wing_bottom.points[1] = Vector2(-16, 8 + flap)

func set_debug_visible(v: bool) -> void:
	debug_node.visible = v
	queue_redraw()

func _draw() -> void:
	if not debug_node.visible:
		return
	draw_arc(Vector2.ZERO, neighbor_radius, 0.0, TAU, 48, Color(0.2, 0.6, 1.0, 0.35), 1.5)
	draw_arc(Vector2.ZERO, separation_radius, 0.0, TAU, 36, Color(1.0, 0.2, 0.2, 0.35), 1.2)
	draw_line(Vector2.ZERO, velocity.normalized() * 26.0, Color(0.1, 0.8, 0.1, 0.9), 2.0)
