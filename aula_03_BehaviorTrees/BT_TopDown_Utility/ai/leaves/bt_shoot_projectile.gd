class_name BTShootProjectile
extends BTNode

@export var projectile_scene: PackedScene
@export var muzzle_offset := Vector2(18, 0)
@export var projectile_speed := 420.0

func tick(actor, bb, dt) -> int:
	if projectile_scene == null:
		return Status.FAILURE
	if not is_instance_valid(bb.target):
		return Status.FAILURE

	# Need aim dir or compute from positions
	var dir :Vector2= (bb.target.global_position - actor.global_position)
	if dir.length() < 0.001:
		return Status.FAILURE
	dir = dir.normalized()

	var bullet := projectile_scene.instantiate()
	if bullet == null:
		return Status.FAILURE

	var spawn_pos :Vector2= actor.global_position + dir * muzzle_offset.length()
	bullet.global_position = spawn_pos

	if bullet.has_method("setup"):
		bullet.call("setup", dir, projectile_speed, actor)
	actor.get_tree().current_scene.add_child(bullet)
	return Status.SUCCESS
