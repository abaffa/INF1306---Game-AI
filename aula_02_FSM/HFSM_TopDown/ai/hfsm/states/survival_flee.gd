extends HFSMStateBase
class_name HFSMSurvivalFlee

@export var speed := 190.0
@export var flee_distance := 320.0

func tick(ctx: HFSMContext, _dt: float) -> void:
	if ctx.actor == null or ctx.nav == null or ctx.target == null:
		return

	var away := (ctx.actor.global_position - ctx.target.global_position)
	if away.length() < 0.001:
		away = Vector2.RIGHT
	away = away.normalized()

	ctx.nav.target_position = ctx.actor.global_position + away * flee_distance
	_move_nav(ctx, speed)

static func _move_nav(ctx: HFSMContext, spd: float) -> void:
	var next_pos := ctx.nav.get_next_path_position()
	var dir := (next_pos - ctx.actor.global_position)
	if dir.length() > 0.001:
		dir = dir.normalized()
	ctx.actor.velocity = dir * spd
	ctx.actor.move_and_slide()
