extends HFSMStateBase
class_name HFSMIdlePatrol

@export var arrive_distance := 10.0
@export var wait_at_point := 0.25
@export var speed := 150.0

var _idx := 0
var _waiting := false
var _wait_t := 0.0

func enter(ctx: HFSMContext) -> void:
	# opcional: resetar patrulha ao entrar
	# _idx = 0
	pass

func tick(ctx: HFSMContext, dt: float) -> void:
	if ctx.actor == null or ctx.nav == null or ctx.patrol_points == null:
		return
	if ctx.patrol_points.get_child_count() == 0:
		return

	if _waiting:
		_wait_t -= dt
		ctx.actor.velocity = Vector2.ZERO
		ctx.actor.move_and_slide()
		if _wait_t <= 0.0:
			_waiting = false
		return

	var pnode := ctx.patrol_points.get_child(_idx) as Node2D
	if pnode == null:
		return

	ctx.nav.target_position = pnode.global_position

	if ctx.actor.global_position.distance_to(ctx.nav.target_position) <= arrive_distance:
		_idx = (_idx + 1) % ctx.patrol_points.get_child_count()
		_waiting = true
		_wait_t = wait_at_point
		return

	_move_nav(ctx, speed)

static func _move_nav(ctx: HFSMContext, spd: float) -> void:
	var next_pos := ctx.nav.get_next_path_position()
	var dir := (next_pos - ctx.actor.global_position)
	if dir.length() > 0.001:
		dir = dir.normalized()
	ctx.actor.velocity = dir * spd
	ctx.actor.move_and_slide()
