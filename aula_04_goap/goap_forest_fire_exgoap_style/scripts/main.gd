extends Node2D

const TREE_NAMES := ["Tree1", "Tree2", "Tree3"]

@onready var firepit :Node2D = $FirePit
@onready var cabin  :Node2D= $Cabin
@onready var npc  :CharacterBody2D = $NPC
@onready var bear :CharacterBody2D = $Bear
@onready var trees_node  :Node2D = $Trees
@onready var hud :RichTextLabel= $CanvasLayer/HUD

func _ready() -> void:
	npc.configure(self)
	bear.configure(self, npc)
	_update_hud()

func _process(_delta: float) -> void:
	_update_hud()

func get_point(_name: String) -> Vector2:
	match _name:
		"fire":
			return  to_local(firepit.global_position)
		"cabin":
			return  to_local(cabin.global_position)
		"tree1":
			return  to_local($Trees/Tree1.global_position)
		"tree2":
			return  to_local($Trees/Tree2.global_position)
		"tree3":
			return  to_local($Trees/Tree3.global_position)
		_:
			return Vector2.ZERO

func get_tree_points() -> Array:

	return [
		get_point("tree1"),
		get_point("tree2"),
		get_point("tree3")
	]

func get_wander_points() -> Array:

	return [
		to_local($WanderPoints/P1.global_position),
		to_local($WanderPoints/P2.global_position),
		to_local($WanderPoints/P3.global_position),		
		to_local($WanderPoints/P4.global_position),
		to_local($WanderPoints/P5.global_position)
	]
	

	
func get_tree_node(tree_name: String):
	if trees_node.has_node(tree_name):
		return trees_node.get_node(tree_name)
	return null

func get_world_state() -> Dictionary:
	var fire_stock :int = firepit.firewood_stock
	return {
		"firewood_stock": fire_stock,
		"fire_lit": firepit.is_lit(),
		"fire_low": fire_stock <= firepit.low_threshold,
		"fire_empty": fire_stock <= 0,
		"bear_visible": can_npc_see_bear(),
		"bear_near": is_bear_near_npc(),
		"bear_chasing": bear.is_chasing(),
		"cabin_safe": true,
		"tree1_has_wood": $Trees/Tree1.wood_amount >= 5,
		"tree2_has_wood": $Trees/Tree2.wood_amount >= 5,
		"tree3_has_wood": $Trees/Tree3.wood_amount >= 5,
		"tree_available": has_any_tree_wood(),
	}

func has_any_tree_wood() -> bool:
	for tree_name in TREE_NAMES:
		var tree = get_tree_node(tree_name)
		if tree and tree.wood_amount >= 5:
			return true
	return false

func consume_tree_wood(tree_name: String, amount: int) -> int:
	var tree = get_tree_node(tree_name)
	if tree == null:
		return 0
	return tree.take_wood(amount)

func add_wood_to_fire(amount: int) -> void:
	firepit.add_wood(amount)

func is_npc_in_cabin() -> bool:
	return npc.global_position.distance_to(cabin.global_position) <= cabin.safe_radius

func can_npc_see_bear() -> bool:
	if is_npc_in_cabin():
		return false
	return npc.global_position.distance_to(bear.global_position) <= npc.vision_radius

func is_bear_near_npc() -> bool:
	return npc.global_position.distance_to(bear.global_position) <= bear.attack_radius

func can_bear_see_npc() -> bool:
	if is_npc_in_cabin():
		return false
	return bear.global_position.distance_to(npc.global_position) <= bear.vision_radius

func is_bear_near_fire() -> bool:
	return bear.global_position.distance_to(firepit.global_position) <= bear.fire_avoid_radius

func get_random_wander_point() -> Vector2:
	var margin := 70.0
	var rect := Rect2(Vector2(margin, margin), Vector2(1280.0 - margin * 2.0, 720.0 - margin * 2.0))
	var point := Vector2(
		randf_range(rect.position.x, rect.position.x + rect.size.x),
		randf_range(rect.position.y, rect.position.y + rect.size.y)
	)

	if firepit.is_lit():
		var tries := 0
		while point.distance_to(firepit.global_position) < bear.fire_avoid_radius and tries < 20:
			point = Vector2(
				randf_range(rect.position.x, rect.position.x + rect.size.x),
				randf_range(rect.position.y, rect.position.y + rect.size.y)
			)
			tries += 1

	return point

func clear_enemy() -> void:
	bear.force_wander()

func _update_hud() -> void:
	var debug = npc.get_debug_state()
	var fire_txt := "ACESA" if firepit.is_lit() else "APAGADA"
	var bear_txt :String = bear.get_state_name()

	var lines: Array[String] = []
	lines.append("[b]GOAP Forest Fire[/b]")
	lines.append("Fogueira: %s | Lenha: %d" % [fire_txt, firepit.firewood_stock])
	lines.append("Árvore 1: %d | Árvore 2: %d | Árvore 3: %d" % [$Trees/Tree1.wood_amount, $Trees/Tree2.wood_amount, $Trees/Tree3.wood_amount])
	lines.append("NPC lenha carregada: %d / %d" % [npc.carried_wood, npc.max_carried_wood])
	lines.append("Goal: %s" % debug["goal"])
	lines.append("Ação atual: %s" % debug["current_action"])
	lines.append("Plano: %s" % debug["plan"])
	lines.append("Medo: %s | Local: %s | Replan CD: %s" % [debug["afraid"], debug["location"], debug.get("cooldown", "0.00")])
	lines.append("Urso: %s" % bear_txt)


	hud.text = "\n".join(lines)


func is_fire_lit()-> bool:
	return firepit.is_lit()
