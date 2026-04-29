extends HFSMStateBase
class_name HFSMEngageAttack

@export var burst_count := 3
@export var spread_deg := 8.0
@export var bullet_speed := 420.0
@export var muzzle_dist := 18.0
@export var attack_cooldown := 0.5

func tick(ctx: HFSMContext, _dt: float) -> void:
	if ctx.actor == null or ctx.target == null:
		return

	# para e atira
	ctx.actor.velocity = Vector2.ZERO
	ctx.actor.move_and_slide()

	if ctx.shoot_cd <= 0.0 and ctx.bullet_scene != null:
		_shoot_burst(ctx, burst_count, spread_deg, bullet_speed, muzzle_dist)
		ctx.shoot_cd = attack_cooldown

static func _shoot_burst(ctx: HFSMContext, count: int, spread: float, speed: float, muzzle: float) -> void:
	var base := (ctx.target.global_position - ctx.actor.global_position)
	if base.length() < 0.001:
		base = Vector2.RIGHT
	base = base.normalized()

	for i in range(count):
		var ang := deg_to_rad(randf_range(-spread, spread))
		var d := base.rotated(ang)
		var b := ctx.bullet_scene.instantiate()
		b.global_position = ctx.actor.global_position + d * muzzle
		if b.has_method("setup"):
			b.call("setup", d, speed, ctx.actor)
		ctx.actor.get_tree().current_scene.add_child(b)
