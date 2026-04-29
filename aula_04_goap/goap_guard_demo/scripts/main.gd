extends Node2D

@onready var npc = $NPC
@onready var enemy = $Enemy
@onready var info_label: Label = $CanvasLayer/UI/PanelContainer/MarginContainer/VBoxContainer/InfoLabel
#@onready var help_label: Label = $CanvasLayer/UI/PanelContainer/MarginContainer/VBoxContainer/HelpLabel
@onready var hunger_timer: Timer = $HungerTimer
@onready var tired_timer: Timer = $TiredTimer

var food_available: bool = true
var food_respawn_time := 15.0
var food_timer := 0.0

func _ready() -> void:
	enemy.visible = false
	hunger_timer.start()
	tired_timer.start()
	npc.configure(self)
	_update_ui()

func _process(_delta: float) -> void:
	_update_ui()
	#queue_redraw()

	if not food_available:
		food_timer -= _delta
		if food_timer <= 0:
			respawn_food()

func consume_food():
	if not food_available:
		return

	food_available = false
	food_timer = food_respawn_time

	var food = get_node_or_null("Food")
	if food:
		food.visible = false
		
func respawn_food():
	food_available = true

	var food = get_node_or_null("Food")
	if food:
		food.visible = true
		
func is_enemy_visible() -> bool:
	return enemy.visible

func get_world_state() -> Dictionary:
	return {
		"enemy_visible": enemy.visible,
		"food_available": food_available,
		"bed_available": true,
		"guard_post_available": true,
	}

func get_point(_name: String) -> Vector2:
	match _name:
		"kitchen":
			return $Points/KitchenPoint.global_position
		"bed":
			return $Points/BedPoint.global_position
		"guard_post":
			return $Points/GuardPoint.global_position
		_:
			return Vector2.ZERO

func toggle_enemy() -> void:
	enemy.visible = !enemy.visible
	npc.request_replan()
	_update_ui()

func force_hunger() -> void:
	npc.set_hungry(true)
	npc.request_replan()
	_update_ui()

func force_tired() -> void:
	npc.set_tired(true)
	npc.request_replan()
	_update_ui()

func reset_world() -> void:
	enemy.visible = false
	npc.reset_npc()
	_update_ui()

func _on_toggle_enemy_pressed() -> void:
	toggle_enemy()

func _on_force_hunger_pressed() -> void:
	force_hunger()

func _on_force_tired_pressed() -> void:
	force_tired()

func _on_reset_pressed() -> void:
	reset_world()

func _on_hunger_timer_timeout() -> void:
	if not npc.is_hungry():
		npc.set_hungry(true)
		npc.request_replan()

func _on_tired_timer_timeout() -> void:
	if not npc.is_tired():
		npc.set_tired(true)
		npc.request_replan()

func _update_ui() -> void:
	var state :Dictionary= npc.get_debug_state()
	
	var enemy_text := "SIM" if enemy.visible else "NÃO"
	info_label.text = "Estado do Mundo\n"
	info_label.text += "- Inimigo visível: %s\n" % enemy_text
	info_label.text += "- Goal atual: %s\n" % state["goal"]
	info_label.text += "- Ação atual: %s\n" % state["current_action"]
	info_label.text += "- Plano: %s\n" % state["plan"]
	info_label.text += "- Fome: %s\n" % state["hungry"]
	info_label.text += "--- Tem Comida? %s\n" % ("SIM" if food_available else "NÃO")
	info_label.text += "- Cansaço: %s\n" % state["tired"]
	info_label.text += "- Local: %s\n" % state["location"]
