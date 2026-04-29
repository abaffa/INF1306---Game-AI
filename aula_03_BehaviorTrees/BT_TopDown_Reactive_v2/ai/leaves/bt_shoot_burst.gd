class_name BTShootBurst
extends BTNode

@export var projectile_scene: PackedScene
@export var muzzle_distance := 18.0

@export var projectile_speed := 420.0
@export var burst_count := 3
@export var shot_interval := 0.08

@export var spread_degrees := 8.0   # random spread (+/-)
@export var recoil_degrees := 2.0   # aim nudged after each shot

var _shots_left := 0
var _t := 0.0

func reset(actor, bb) -> void:
	_shots_left = 0
	_t = 0.0

func _spawn_one(actor: Node, from_pos: Vector2, dir: Vector2, owner: Node) -> bool:
	if projectile_scene == null:
		return false
	var bullet := projectile_scene.instantiate()
	if bullet == null:
		return false
	bullet.global_position = from_pos
	if bullet.has_method("setup"):
		bullet.call("setup", dir, projectile_speed, owner)
	actor.get_tree().current_scene.add_child(bullet)
	return true

func tick(actor, bb, dt) -> int:
	if projectile_scene == null:
		return Status.FAILURE
	if not is_instance_valid(bb.target):
		return Status.FAILURE

	# start burst
	if _shots_left <= 0:
		_shots_left = max(1, burst_count)
		_t = 0.0

	_t -= dt
	if _t > 0.0:
		return Status.RUNNING

	# compute base aim dir
	var base_dir :Vector2 = (bb.target.global_position - actor.global_position)
	if base_dir.length() < 0.001:
		base_dir = Vector2.RIGHT
	base_dir = base_dir.normalized()

	# apply spread
	var spread :float= deg_to_rad(randf_range(-spread_degrees, spread_degrees))
	var dir :Vector2= base_dir.rotated(spread)

	var spawn_pos :Vector2= actor.global_position + dir * muzzle_distance
	var ok := _spawn_one(actor, spawn_pos, dir, actor)
	if not ok:
		_shots_left = 0
		return Status.FAILURE

	# recoil (nudge actor aim if it supports it)
	if actor.has_method("set_aim_dir"):
		var recoil := deg_to_rad(randf_range(-recoil_degrees, recoil_degrees))
		actor.call("set_aim_dir", base_dir.rotated(recoil))

	_shots_left -= 1
	_t = shot_interval

	if _shots_left <= 0:
		return Status.SUCCESS
	return Status.RUNNING
