class_name BTUpdateVision
extends BTNode

@export var vision_range := 420.0
@export var require_los := true
@export var collision_mask := 1

func tick(actor, bb, dt) -> int:
	bb.seeing_now = false
	
	if not is_instance_valid(bb.target):
		return Status.FAILURE

	var from :Vector2= actor.global_position
	var to :Vector2= bb.target.global_position

	var v := (to - from)
	if v.length() > vision_range:
		return Status.FAILURE

	if require_los:
		var space :PhysicsDirectSpaceState2D = actor.get_world_2d().direct_space_state
		var q := PhysicsRayQueryParameters2D.create(from, to, collision_mask)
		q.exclude = [actor]
		var hit :Dictionary = space.intersect_ray(q)
		if not hit.is_empty() and hit.get("collider", null) != bb.target:
			return Status.FAILURE

	bb.last_seen_pos = to
	bb.has_last_seen = true
	bb.last_seen_time = bb.now_time
	bb.seeing_now = true
	return Status.SUCCESS
