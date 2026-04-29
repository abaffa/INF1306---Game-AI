extends HFSMStateBase
class_name HFSMSearchInvestigate

@export var speed := 125.0

func tick(ctx: HFSMContext, _dt: float) -> void:
	if ctx.actor == null or ctx.nav == null:
		return
	if ctx.has_last_seen:
		ctx.nav.target_position = ctx.last_seen_pos
		_move_nav(ctx, speed)

static func _move_nav(ctx: HFSMContext, spd: float) -> void:
	var next_pos := ctx.nav.get_next_path_position()
	var dir := (next_pos - ctx.actor.global_position)
	if dir.length() > 0.001:
		dir = dir.normalized()
	ctx.actor.velocity = dir * spd
	ctx.actor.move_and_slide()
