extends Node

const TREE_NAMES := ["Tree1", "Tree2", "Tree3"]

var world_ref: Node = null
var cache: Dictionary = {}
var points: Dictionary = {}

func configure(world_node: Node) -> void:
	world_ref = world_node
	sync()

func sync() -> void:
	if world_ref == null:
		return
	_refresh_points()
	var firepit = world_ref.firepit
	var bear = world_ref.bear
	var npc = world_ref.npc
	cache = {
		"firewood_stock": int(firepit.firewood_stock),
		"fire_low_threshold": int(firepit.low_threshold),
		"fire_lit": bool(firepit.is_lit()),
		"fire_low": int(firepit.firewood_stock) <= int(firepit.low_threshold),
		"fire_empty": int(firepit.firewood_stock) <= 0,
		"bear_visible": world_ref.can_npc_see_bear(),
		"bear_near": world_ref.is_bear_near_npc(),
		"bear_chasing": bear.is_chasing(),
		"bear_position": bear.global_position,
		"npc_position": npc.global_position,
		"cabin_safe": true,
		"tree_available": world_ref.has_any_tree_wood(),
	}
	for tree_name in TREE_NAMES:
		var tree = world_ref.get_tree_node(tree_name)
		var loc :String = tree_name.to_lower()
		cache["%s_has_wood" % loc] = tree != null and int(tree.wood_amount) >= 5
		cache["%s_wood_amount" % loc] = 0 if tree == null else int(tree.wood_amount)

func _refresh_points() -> void:
	points = {
		"fire": world_ref.get_point("fire"),
		"cabin": world_ref.get_point("cabin"),
		"tree1": world_ref.get_point("tree1"),
		"tree2": world_ref.get_point("tree2"),
		"tree3": world_ref.get_point("tree3"),
	}

func get_point(_name: String) -> Vector2:
	return points.get(_name, Vector2.ZERO)

func get_tree_points() -> Array:
	return [points["tree1"], points["tree2"], points["tree3"]]

func get_state_snapshot() -> Dictionary:
	return cache.duplicate(true)

func get_move_cost(from_location: String, to_location: String, speed: float) -> float:
	if from_location == to_location:
		return 0.0
	var from_point: Vector2 = _location_to_point(from_location)
	var to_point: Vector2 = _location_to_point(to_location)
	var distance := from_point.distance_to(to_point)
	return distance / max(1.0, speed)

func _location_to_point(location: String) -> Vector2:
	if location == "nowhere":
		return cache.get("npc_position", Vector2.ZERO)
	return get_point(location)
