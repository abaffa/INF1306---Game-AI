class_name BTUpdateVision
extends BTNode

@export var vision_range := 420.0
@export var require_los := false
@export var collision_mask := 1

func tick(actor, bb, dt) -> int:
	if not is_instance_valid(bb.target):
		bb.has_last_seen = false
		return Status.FAILURE

	var from :Vector2= actor.global_position
	var to :Vector2= bb.target.global_position

	if from.distance_to(to) > vision_range:
		bb.has_last_seen = false
		return Status.FAILURE

	if require_los:
		var space :PhysicsDirectSpaceState2D = actor.get_world_2d().direct_space_state
		var q := PhysicsRayQueryParameters2D.create(from, to, collision_mask)
		q.exclude = [actor]
		var hit :Dictionary = space.intersect_ray(q)
		if not hit.is_empty() and hit.get("collider", null) != bb.target:
			bb.has_last_seen = false
			return Status.FAILURE

	bb.last_seen_pos = to
	bb.has_last_seen = true
	return Status.SUCCESS
