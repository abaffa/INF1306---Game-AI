extends Node2D

const NPC = preload("res://scripts/npc.gd")
const RESOURCE = preload("res://scripts/resource_spot.gd")
const THREAT = preload("res://scripts/threat.gd")

var npc: NPC
var food_spots: Array[Node2D] = []
var beds: Array[Node2D] = []
var social_spots: Array[Node2D] = []
var threat: Node2D
var hud: CanvasLayer
var info_label: Label
var help_label: Label
var paused := false

func _ready() -> void:
	get_window().title = "Survival NPC Simulator - Needs + Drives + FSM"
	_build_world()
	_build_hud()

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("ui_accept"):
		paused = not paused
		get_tree().paused = paused
	if Input.is_action_just_pressed("ui_cancel"):
		_reset_npc()
	_update_hud()

func _build_world() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.16, 0.28, 0.18)
	bg.size = Vector2(1280, 720)
	add_child(bg)
	_draw_grid()
	
	_make_resource("Food", Vector2(170, 160), Color(0.25, 0.75, 0.25), "FOOD")
	_make_resource("Food", Vector2(1120, 530), Color(0.25, 0.75, 0.25), "FOOD")
	_make_resource("Bed", Vector2(170, 540), Color(0.30, 0.45, 0.95), "SLEEP")
	_make_resource("Camp", Vector2(640, 130), Color(0.95, 0.55, 0.20), "SOCIAL")
	_make_resource("Friend", Vector2(1060, 170), Color(0.90, 0.80, 0.25), "SOCIAL")
	
	threat = THREAT.new()
	threat.position = Vector2(630, 520)
	add_child(threat)
	
	npc = NPC.new()
	npc.position = Vector2(640, 360)
	npc.food_spots = food_spots
	npc.beds = beds
	npc.social_spots = social_spots
	npc.threat = threat
	add_child(npc)

func _draw_grid() -> void:
	var lines := Node2D.new()
	lines.name = "MapGrid"
	lines.set_script(preload("res://scripts/map_grid.gd"))
	add_child(lines)

func _make_resource(label_text: String, pos: Vector2, color: Color, kind: String) -> void:
	var r = RESOURCE.new()
	r.title = label_text
	r.kind = kind
	r.base_color = color
	r.position = pos
	add_child(r)
	match kind:
		"FOOD": food_spots.append(r)
		"SLEEP": beds.append(r)
		"SOCIAL": social_spots.append(r)

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.custom_minimum_size = Vector2(430, 250)
	hud.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	var title := Label.new()
	title.text = "Survival NPC Simulator\nNeeds → Drives → FSM"
	title.add_theme_font_size_override("font_size", 20)
	box.add_child(title)
	info_label = Label.new()
	info_label.text = ""
	info_label.add_theme_font_size_override("font_size", 16)
	box.add_child(info_label)
	help_label = Label.new()
	help_label.text = "ENTER: pausa | ESC: reinicia NPC\nO NPC escolhe a maior urgência: segurança, fome, energia ou social."
	help_label.add_theme_font_size_override("font_size", 13)
	box.add_child(help_label)

func _update_hud() -> void:
	if npc == null: return
	info_label.text = "Estado: %s\nAção: %s\n\nFome: %.0f%%  Drive: %.2f\nEnergia: %.0f%%  Drive: %.2f\nSegurança: %.0f%%  Drive: %.2f\nSocial: %.0f%%  Drive: %.2f\n\nDrive dominante: %s" % [
		npc.state,
		npc.action_label,
		npc.hunger * 100.0, npc.drive_hunger,
		npc.energy * 100.0, npc.drive_energy,
		npc.safety * 100.0, npc.drive_safety,
		npc.social * 100.0, npc.drive_social,
		npc.dominant_drive
	]

func _reset_npc() -> void:
	npc.position = Vector2(640, 360)
	npc.hunger = 0.35
	npc.energy = 0.80
	npc.safety = 0.90
	npc.social = 0.65
	npc.state = "IDLE"
	npc.target = null
