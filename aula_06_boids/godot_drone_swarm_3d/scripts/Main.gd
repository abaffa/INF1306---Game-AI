extends Node3D

@onready var swarm: Node3D = $SwarmManager
@onready var cam_rig: Node3D = $CameraRig
@onready var cam: Camera3D = $CameraRig/Camera3D
@onready var target_marker: MeshInstance3D = $TargetMarker
@onready var obstacles_root: Node3D = $Obstacles

var yaw := 0.0
var pitch := -0.62
var distance := 38.0
var rotating := false

func _ready() -> void:
	_setup_materials()
	_update_camera()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			rotating = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			distance = max(12.0, distance - 2.0)
			_update_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			distance = min(90.0, distance + 2.0)
			_update_camera()
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_place_target_from_mouse(event.position)
	elif event is InputEventMouseMotion and rotating:
		yaw -= event.relative.x * 0.01
		pitch = clamp(pitch - event.relative.y * 0.008, -1.2, -0.15)
		_update_camera()

func _process(delta: float) -> void:
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_W):
		move.z -= 1.0
	if Input.is_key_pressed(KEY_S):
		move.z += 1.0
	if Input.is_key_pressed(KEY_A):
		move.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		move.x += 1.0
	if Input.is_key_pressed(KEY_Q):
		move.y += 1.0
	if Input.is_key_pressed(KEY_E):
		move.y -= 1.0
	if move != Vector3.ZERO:
		var _basis := Basis(Vector3.UP, yaw)
		cam_rig.position += (_basis * move.normalized()) * delta * 18.0
		cam_rig.position.y = clamp(cam_rig.position.y, 4.0, 60.0)
		_update_camera()

	if Input.is_action_just_pressed("pause"):
		get_tree().paused = not get_tree().paused
	if Input.is_action_just_pressed("reset"):
		swarm.call("reset_swarm")
	if Input.is_action_just_pressed("debug_toggle"):
		swarm.call("toggle_debug")
	if Input.is_action_just_pressed("spawn_obstacle"):
		_spawn_random_obstacle()

func _update_camera() -> void:
	cam.position = Vector3(0, 0, 0)
	cam.rotation = Vector3(pitch, 0, 0)
	var horiz := Basis(Vector3.UP, yaw)
	var offset := horiz * Vector3(0, 0, distance)
	cam.transform.origin = offset
	cam.look_at(Vector3.ZERO, Vector3.UP)
	cam.global_position += cam_rig.position
	cam.look_at(cam_rig.position, Vector3.UP)

func _place_target_from_mouse(screen_pos: Vector2) -> void:
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	var plane := Plane(Vector3.UP, 10.0)
	var hit :Variant= plane.intersects_ray(origin, dir)
	if hit != null:
		target_marker.global_position = hit
		swarm.set("target_position", hit)

func _spawn_random_obstacle() -> void:
	var obstacle := StaticBody3D.new()
	var mesh := MeshInstance3D.new()
	var collision := CollisionShape3D.new()
	var radius := randf_range(1.8, 4.2)
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius * randf_range(0.8, 1.15)
	cylinder.height = randf_range(5.0, 15.0)
	mesh.mesh = cylinder
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.38, 0.3, 1.0)
	mesh.material_override = mat
	collision.shape = CylinderShape3D.new()
	collision.shape.radius = radius
	collision.shape.height = cylinder.height
	obstacle.add_child(mesh)
	obstacle.add_child(collision)
	obstacle.position = Vector3(randf_range(-45, 45), cylinder.height * 0.5, randf_range(-45, 45))
	obstacles_root.add_child(obstacle)
	swarm.call("register_obstacle", obstacle, max(radius, 2.0))

func _setup_materials() -> void:
	var ground_mesh: MeshInstance3D = $Ground/GroundMesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.16, 0.14, 1)
	mat.roughness = 1.0
	ground_mesh.material_override = mat

	var target_mat := StandardMaterial3D.new()
	target_mat.emission_enabled = true
	target_mat.emission = Color(0.2, 0.9, 1.0, 1)
	target_mat.albedo_color = Color(0.15, 0.5, 0.8, 1)
	target_marker.material_override = target_mat
