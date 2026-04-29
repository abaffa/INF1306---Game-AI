extends Node3D

@export var manager_path: NodePath
@export var max_speed := 10.0
@export var max_force := 18.0
@export var neighbor_radius := 12.0
@export var separation_radius := 5.0
@export var obstacle_avoid_radius := 10.0
@export var debug_enabled := false

@export var weight_separation := 2.3
@export var weight_alignment := 1.1
@export var weight_cohesion := 0.8
@export var weight_target := 1.4
@export var weight_avoid := 2.4
@export var weight_bounds := 0.9
@export var weight_altitude := 0.5

var velocity := Vector3.ZERO
var acceleration := Vector3.ZERO
var vertical_wave_phase := 0.0
var body_mesh: MeshInstance3D
var debug_mesh: MeshInstance3D
var manager: Node3D

func _ready() -> void:
	manager = get_node(manager_path)
	velocity = Vector3(randf_range(-1,1), randf_range(-0.4,0.4), randf_range(-1,1)).normalized() * randf_range(4.0, max_speed)
	vertical_wave_phase = randf_range(0.0, TAU)
	_build_visuals()

func _physics_process(delta: float) -> void:
	if manager == null:
		return
	var neighbors: Array = manager.call("get_neighbors", self, neighbor_radius)
	var desired := Vector3.ZERO
	desired += _separation(neighbors) * weight_separation
	desired += _alignment(neighbors) * weight_alignment
	desired += _cohesion(neighbors) * weight_cohesion
	desired += _seek(manager.get("target_position")) * weight_target
	desired += _avoid_obstacles() * weight_avoid
	desired += _bounds_force() * weight_bounds
	desired += _altitude_force() * weight_altitude

	acceleration = desired.limit_length(max_force)
	velocity += acceleration * delta
	velocity = velocity.limit_length(max_speed)
	global_position += velocity * delta
	global_position = manager.call("clamp_to_world", global_position)
	_orient_visual(delta)
	_update_debug(neighbors)

func _separation(neighbors: Array) -> Vector3:
	var steer := Vector3.ZERO
	var count := 0
	for n in neighbors:
		var offset :Vector3= global_position - n.global_position
		var dist := offset.length()
		if dist > 0.001 and dist < separation_radius:
			steer += offset.normalized() / max(dist, 0.15)
			count += 1
	if count == 0:
		return Vector3.ZERO
	steer /= float(count)
	return _steer_towards(steer.normalized() * max_speed)

func _alignment(neighbors: Array) -> Vector3:
	if neighbors.is_empty():
		return Vector3.ZERO
	var avg := Vector3.ZERO
	for n in neighbors:
		avg += n.velocity
	avg /= float(neighbors.size())
	return _steer_towards(avg.normalized() * max_speed)

func _cohesion(neighbors: Array) -> Vector3:
	if neighbors.is_empty():
		return Vector3.ZERO
	var center := Vector3.ZERO
	for n in neighbors:
		center += n.global_position
	center /= float(neighbors.size())
	return _seek(center)

func _seek(target: Vector3) -> Vector3:
	var desired := target - global_position
	if desired.length_squared() < 0.0001:
		return Vector3.ZERO
	return _steer_towards(desired.normalized() * max_speed)

func _avoid_obstacles() -> Vector3:
	var steer := Vector3.ZERO
	for item in manager.call("get_obstacles"):
		var obstacle: Node3D = item.node
		var radius: float = item.radius
		var delta_pos := global_position - obstacle.global_position
		var horizontal := Vector3(delta_pos.x, 0, delta_pos.z)
		var dist_h := horizontal.length()
		var vertical_gap :float= abs(global_position.y - obstacle.global_position.y)
		if dist_h < radius + obstacle_avoid_radius and vertical_gap < 14.0:
			var away := horizontal.normalized() if dist_h > 0.001 else Vector3.RIGHT
			var strength :float = 1.0 - clamp((dist_h - radius) / obstacle_avoid_radius, 0.0, 1.0)
			steer += away * max_speed * strength
			if global_position.y < obstacle.global_position.y + 8.0:
				steer += Vector3.UP * max_speed * 0.5 * strength
	return _steer_towards(steer)

func _bounds_force() -> Vector3:
	var extent: Vector3 = manager.get("world_extent")
	var f := Vector3.ZERO
	if abs(global_position.x) > extent.x * 0.85:
		f.x = -sign(global_position.x) * max_speed
	if abs(global_position.z) > extent.z * 0.85:
		f.z = -sign(global_position.z) * max_speed
	return _steer_towards(f)

func _altitude_force() -> Vector3:
	var desired_y :float= manager.get("target_position").y + sin(Time.get_ticks_msec() * 0.001 * 1.5 + vertical_wave_phase) * 1.8
	var diff :float= desired_y - global_position.y
	return Vector3.UP * clamp(diff * 0.6, -max_speed * 0.5, max_speed * 0.5)

func _steer_towards(desired_velocity: Vector3) -> Vector3:
	if desired_velocity == Vector3.ZERO:
		return Vector3.ZERO
	return (desired_velocity - velocity).limit_length(max_force)

func _orient_visual(delta: float) -> void:
	if velocity.length() < 0.01:
		return
	var forward := velocity.normalized()
	var target_basis := Basis.looking_at(forward, Vector3.UP)
	basis = basis.slerp(target_basis, clamp(delta * 6.0, 0.0, 1.0))
	rotation_degrees.z = -clamp(velocity.cross(forward).y * 5.0, -12.0, 12.0)

func _build_visuals() -> void:
	body_mesh = MeshInstance3D.new()
	var body := BoxMesh.new()
	body.size = Vector3(0.9, 0.25, 1.4)
	body_mesh.mesh = body
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(randf_range(0.25, 0.8), randf_range(0.5, 0.9), randf_range(0.7, 1.0), 1.0)
	mat.metallic = 0.25
	mat.roughness = 0.45
	body_mesh.material_override = mat
	add_child(body_mesh)

	var arm_mesh := MeshInstance3D.new()
	var arm := BoxMesh.new()
	arm.size = Vector3(1.8, 0.07, 0.07)
	arm_mesh.mesh = arm
	arm_mesh.position = Vector3(0, 0.08, 0)
	arm_mesh.material_override = mat
	add_child(arm_mesh)

	var arm_mesh2 := MeshInstance3D.new()
	var arm2 := BoxMesh.new()
	arm2.size = Vector3(0.07, 0.07, 1.8)
	arm_mesh2.mesh = arm2
	arm_mesh2.position = Vector3(0, 0.08, 0)
	arm_mesh2.material_override = mat
	add_child(arm_mesh2)

	for offset in [Vector3(0.8,0.12,0.8), Vector3(-0.8,0.12,0.8), Vector3(0.8,0.12,-0.8), Vector3(-0.8,0.12,-0.8)]:
		var rotor := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.16
		cyl.bottom_radius = 0.16
		cyl.height = 0.05
		rotor.mesh = cyl
		rotor.position = offset
		rotor.material_override = mat
		add_child(rotor)

	debug_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = neighbor_radius
	sphere.height = neighbor_radius * 2.0
	debug_mesh.mesh = sphere
	var dmat := StandardMaterial3D.new()
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.albedo_color = Color(0.2, 0.8, 1.0, 0.05)
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	debug_mesh.material_override = dmat
	debug_mesh.visible = false
	add_child(debug_mesh)

func _update_debug(neighbors: Array) -> void:
	if debug_mesh:
		debug_mesh.visible = debug_enabled
	if debug_enabled and body_mesh:
		var intensity :float = clamp(float(neighbors.size()) / 10.0, 0.0, 1.0)
		(body_mesh.material_override as StandardMaterial3D).emission_enabled = intensity > 0.05
		(body_mesh.material_override as StandardMaterial3D).emission = Color(0.1, 0.8 * intensity, intensity, 1)
	elif body_mesh:
		(body_mesh.material_override as StandardMaterial3D).emission_enabled = false
