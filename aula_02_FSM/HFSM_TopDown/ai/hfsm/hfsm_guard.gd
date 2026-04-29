extends RefCounted
class_name HFSMGuard

static func now_sec() -> float:
	return Time.get_ticks_msec() / 1000.0

static func has_target(ctx: HFSMContext) -> bool:
	return ctx.target != null and is_instance_valid(ctx.target)

static func mem_valid(ctx: HFSMContext) -> bool:
	if not ctx.has_last_seen:
		return false
	return (ctx.now - ctx.last_seen_time) <= ctx.memory_seconds

static func should_flee(ctx: HFSMContext, currently_fleeing: bool) -> bool:
	var threat_hi := (ctx.threat >= ctx.threat_enter) if not currently_fleeing else (ctx.threat >= ctx.threat_exit)
	var stam_low  := (ctx.stamina <= ctx.stam_enter) if not currently_fleeing else (ctx.stamina <= ctx.stam_exit)
	return threat_hi or stam_low

static func in_attack_range(ctx: HFSMContext, currently_attacking: bool) -> bool:
	if not has_target(ctx):
		return false
	var d := ctx.actor.global_position.distance_to(ctx.target.global_position)
	return (d <= ctx.atk_enter) if not currently_attacking else (d <= ctx.atk_exit)

static func should_engage(ctx: HFSMContext) -> bool:
	# equivalente ao seu: seeing_now || mem || suspicion >= 0.5
	return ctx.seeing_now or mem_valid(ctx) or ctx.suspicion >= 0.5

static func should_investigate(ctx: HFSMContext) -> bool:
	# equivalente ao seu: mem && !seeing_now && suspicion >= sus_investigate
	return mem_valid(ctx) and (not ctx.seeing_now) and (ctx.suspicion >= ctx.sus_investigate)
