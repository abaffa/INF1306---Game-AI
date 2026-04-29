extends Node3D

@export var drone_script: Script
@export var drone_count := 30
@export var spawn_radius := 18.0
@export var world_extent := Vector3(85.0, 40.0, 85.0)
@export var target_position := Vector3(0, 12, 0)

var drones: Array = []
var obstacles: Array = []
var debug_enabled := false

func _ready() -> void:
	randomize()
	_create_default_obstacles()
	reset_swarm()

func reset_swarm() -> void:
	for d in drones:
		if is_instance_valid(d):
			d.queue_free()
	drones.clear()
	for i in range(drone_count):
		var drone := Node3D.new()
		drone.set_script(drone_script)
		drone.position = Vector3(randf_range(-spawn_radius, spawn_radius), randf_range(8.0, 22.0), randf_range(-spawn_radius, spawn_radius))
		drone.set("manager_path", get_path())
		drone.set("debug_enabled", debug_enabled)
		add_child(drone)
		drones.append(drone)

func toggle_debug() -> void:
	debug_enabled = not debug_enabled
	for d in drones:
		if is_instance_valid(d):
			d.set("debug_enabled", debug_enabled)

func get_neighbors(requester: Node3D, radius: float) -> Array:
	var result: Array = []
	var r2 := radius * radius
	for d in drones:
		if d == requester or not is_instance_valid(d):
			continue
		if requester.global_position.distance_squared_to(d.global_position) <= r2:
			result.append(d)
	return result

func get_obstacles() -> Array:
	return obstacles

func clamp_to_world(pos: Vector3) -> Vector3:
	return Vector3(
		clamp(pos.x, -world_extent.x, world_extent.x),
		clamp(pos.y, 4.0, world_extent.y),
		clamp(pos.z, -world_extent.z, world_extent.z)
	)

func register_obstacle(node: Node3D, radius: float) -> void:
	obstacles.append({"node": node, "radius": radius})

func _create_default_obstacles() -> void:
	var main := get_parent()
	var root: Node3D = main.get_node("Obstacles")
	for c in root.get_children():
		c.queue_free()
	obstacles.clear()

	var obstacle_specs = [
		{ "pos": Vector3(-18, 6, -12), "r": 3.5, "h": 12.0, "color": Color(0.42,0.34,0.27) },
		{ "pos": Vector3(20, 7, 10), "r": 4.5, "h": 14.0, "color": Color(0.35,0.36,0.4) },
		{ "pos": Vector3(2, 10, -28), "r": 6.0, "h": 20.0, "color": Color(0.3,0.33,0.37) },
		{ "pos": Vector3(-30, 4, 26), "r": 2.8, "h": 8.0, "color": Color(0.5,0.4,0.3) }
	]
	for spec in obstacle_specs:
		var body := StaticBody3D.new()
		var mesh := MeshInstance3D.new()
		var col := CollisionShape3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = spec.r
		cyl.bottom_radius = spec.r
		cyl.height = spec.h
		mesh.mesh = cyl
		var mat := StandardMaterial3D.new()
		mat.albedo_color = spec.color
		mesh.material_override = mat
		var shape := CylinderShape3D.new()
		shape.radius = spec.r
		shape.height = spec.h
		col.shape = shape
		body.position = spec.pos
		body.add_child(mesh)
		body.add_child(col)
		root.add_child(body)
		register_obstacle(body, spec.r)
