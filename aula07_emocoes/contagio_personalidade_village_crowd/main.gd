extends Node2D

const CrowdNPC := preload("res://scripts/crowd_npc.gd")
const NPC_COUNT := 20

var agents: Array = []
var rng := RandomNumberGenerator.new()
var events := {
	"monster_active": false,
	"monster_pos": Vector2(1040, 360),
	"monster_timer": 0.0,
	"fire_active": false,
	"fire_pos": Vector2(320, 360),
	"fire_timer": 0.0,
	"festival_active": false,
	"festival_pos": Vector2(640, 360),
	"festival_timer": 0.0
}

var hud: Label
var legend: Label
var monster_angle := 0.0

func _ready() -> void:
	rng.randomize()
	_create_world()
	_create_agents()
	_create_ui()
	set_process(true)
	set_physics_process(true)

func _process(_delta: float) -> void:
	queue_redraw()
	_update_hud()

func _physics_process(delta: float) -> void:
	_handle_shortcuts()
	_update_events(delta)
	var climate := _group_emotional_climate()
	for a in agents:
		a.update_agent(delta, agents, events, climate)

func _handle_shortcuts() -> void:
	if Input.is_action_just_pressed("trigger_monster"):
		trigger_monster()
	if Input.is_action_just_pressed("trigger_fire"):
		trigger_fire()
	if Input.is_action_just_pressed("trigger_festival"):
		trigger_festival()
	if Input.is_action_just_pressed("reset_world"):
		reset_simulation()

func _create_world() -> void:
	# Drawn in _draw. This method exists to keep the setup readable.
	pass

func _create_agents() -> void:
	for a in agents:
		a.queue_free()
	agents.clear()
	var archetypes := ["aggressive", "social", "cautious", "balanced"]
	for i in range(NPC_COUNT):
		var npc := CrowdNPC.new()
		add_child(npc)
		var pos := Vector2(rng.randf_range(180, 1100), rng.randf_range(160, 620))
		npc.setup(i, pos, archetypes[i % archetypes.size()])
		agents.append(npc)

func _create_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	panel.custom_minimum_size = Vector2(370, 214)
	layer.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Village Crowd Dynamics — Contágio Emocional"
	title.add_theme_font_size_override("font_size", 18)
	box.add_child(title)

	legend = Label.new()
	legend.text = "Teclas: M=Monstro, F=Incêndio, J=Festival, R=Reset\nCores: azul=medo, vermelho=raiva, amarelo=alegria, verde=confiança"
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(legend)

	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	_add_button(buttons, "Monstro", Callable(self, "trigger_monster"))
	_add_button(buttons, "Incêndio", Callable(self, "trigger_fire"))
	_add_button(buttons, "Festival", Callable(self, "trigger_festival"))
	_add_button(buttons, "Reset", Callable(self, "reset_simulation"))

	hud = Label.new()
	hud.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hud)

func _add_button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)

func trigger_monster() -> void:
	events["monster_active"] = true
	events["monster_timer"] = 18.0
	events["monster_pos"] = Vector2(rng.randf_range(850, 1120), rng.randf_range(180, 600))
	for a in agents:
		if a.position.distance_to(events["monster_pos"]) < 420:
			a.stimulate("fear", 0.25)
			a.stimulate("anger", 0.08 * a.personality["aggression"])

func trigger_fire() -> void:
	events["fire_active"] = true
	events["fire_timer"] = 20.0
	events["fire_pos"] = Vector2(rng.randf_range(220, 900), rng.randf_range(200, 590))
	for a in agents:
		if a.position.distance_to(events["fire_pos"]) < 360:
			a.stimulate("fear", 0.30)

func trigger_festival() -> void:
	events["festival_active"] = true
	events["festival_timer"] = 22.0
	events["festival_pos"] = Vector2(640, 380)
	for a in agents:
		a.stimulate("joy", 0.18 * a.personality["extraversion"])
		a.stimulate("trust", 0.14 * a.personality["sociability"])

func reset_simulation() -> void:
	events["monster_active"] = false
	events["fire_active"] = false
	events["festival_active"] = false
	events["monster_timer"] = 0.0
	events["fire_timer"] = 0.0
	events["festival_timer"] = 0.0
	_create_agents()

func _update_events(delta: float) -> void:
	if events["monster_active"]:
		events["monster_timer"] -= delta
		monster_angle += delta * 0.75
		events["monster_pos"] += Vector2(cos(monster_angle), sin(monster_angle * 1.7)) * 20.0 * delta
		if events["monster_timer"] <= 0.0:
			events["monster_active"] = false
	if events["fire_active"]:
		events["fire_timer"] -= delta
		if events["fire_timer"] <= 0.0:
			events["fire_active"] = false
	if events["festival_active"]:
		events["festival_timer"] -= delta
		if events["festival_timer"] <= 0.0:
			events["festival_active"] = false

func _group_emotional_climate() -> Dictionary:
	var avg := {"fear": 0.0, "anger": 0.0, "joy": 0.0, "trust": 0.0}
	if agents.is_empty():
		return avg
	for a in agents:
		for k in avg.keys():
			avg[k] += a.emotions[k]
	for k in avg.keys():
		avg[k] /= float(agents.size())
	return avg

func _state_counts() -> Dictionary:
	var counts := {}
	for a in agents:
		counts[a.state] = counts.get(a.state, 0) + 1
	return counts

func _update_hud() -> void:
	if hud == null:
		return
	var c := _group_emotional_climate()
	var counts := _state_counts()
	var active := []
	if events["monster_active"]:
		active.append("Monstro %.0fs" % events["monster_timer"])
	if events["fire_active"]:
		active.append("Incêndio %.0fs" % events["fire_timer"])
	if events["festival_active"]:
		active.append("Festival %.0fs" % events["festival_timer"])
	if active.is_empty():
		active.append("nenhum")
	hud.text = "Clima emocional médio:\nmedo %.2f | raiva %.2f | alegria %.2f | confiança %.2f\nEstados: %s\nEventos ativos: %s" % [
		c["fear"], c["anger"], c["joy"], c["trust"], str(counts), ", ".join(active)
	]

func _draw() -> void:
	# Background
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color(0.14, 0.19, 0.16))
	# Village ground
	draw_rect(Rect2(Vector2(40, 80), Vector2(1200, 580)), Color(0.22, 0.32, 0.23))
	# Paths
	draw_rect(Rect2(Vector2(40, 340), Vector2(1200, 50)), Color(0.45, 0.36, 0.24))
	draw_rect(Rect2(Vector2(610, 80), Vector2(58, 580)), Color(0.45, 0.36, 0.24))
	# Houses
	_draw_house(Vector2(170, 150))
	_draw_house(Vector2(1030, 140))
	_draw_house(Vector2(200, 535))
	_draw_house(Vector2(1010, 520))
	# Plaza
	draw_circle(Vector2(640, 365), 70, Color(0.40, 0.38, 0.32))
	draw_circle(Vector2(640, 365), 66, Color(0.34, 0.34, 0.29))

	if events["festival_active"]:
		draw_circle(events["festival_pos"], 105, Color(1.0, 0.85, 0.15, 0.16))
		draw_circle(events["festival_pos"], 20, Color(1.0, 0.82, 0.22))
	if events["fire_active"]:
		draw_circle(events["fire_pos"], 100, Color(1.0, 0.30, 0.05, 0.12))
		draw_circle(events["fire_pos"], 22, Color(1.0, 0.22, 0.04))
		draw_circle(events["fire_pos"] + Vector2(5, -6), 12, Color(1.0, 0.82, 0.12))
	if events["monster_active"]:
		draw_circle(events["monster_pos"], 34, Color(0.08, 0.03, 0.10))
		draw_circle(events["monster_pos"] + Vector2(-10, -7), 4, Color(1, 0, 0))
		draw_circle(events["monster_pos"] + Vector2(10, -7), 4, Color(1, 0, 0))
		draw_arc(events["monster_pos"] + Vector2(0, 6), 14, 0.1, PI - 0.1, 16, Color(1, 1, 1), 2.0)

func _draw_house(p: Vector2) -> void:
	draw_rect(Rect2(p, Vector2(90, 62)), Color(0.52, 0.34, 0.20))
	var roof := PackedVector2Array([p + Vector2(-8, 0), p + Vector2(45, -42), p + Vector2(98, 0)])
	draw_colored_polygon(roof, Color(0.36, 0.12, 0.10))
	draw_rect(Rect2(p + Vector2(36, 28), Vector2(18, 34)), Color(0.18, 0.10, 0.06))
