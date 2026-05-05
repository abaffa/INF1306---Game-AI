extends Node2D

# Facções em Conflito e Negociação
# Projeto didático para INF2691 - Agentes Sociais e Decisão Coletiva
# Godot 4.x

const ACTIONS := ["NEGOCIAR", "ATACAR", "ALIAR", "MEDIAR", "COOPERAR"]
const MAP_RECT := Rect2(30, 80, 790, 640)
const RESOURCE_SPOTS := [
	{"name":"Mina", "pos":Vector2(360, 230), "value":34},
	{"name":"Bosque", "pos":Vector2(245, 525), "value":26},
	{"name":"Fortaleza", "pos":Vector2(620, 430), "value":40},
]

var factions: Array = []
var turn := 0
var auto_run := false
var scarcity := 0.0
var mediator_enabled := true
var selected := 0
var log_lines: Array[String] = []
var last_event := ""
var treaties: Array = []
var rng := RandomNumberGenerator.new()

var ui := {}

func _ready() -> void:
	rng.randomize()
	_setup_ui()
	reset_simulation()
	set_process(true)

func reset_simulation() -> void:
	turn = 0
	auto_run = false
	scarcity = 0.15
	mediator_enabled = true
	selected = 0
	treaties.clear()
	factions = [
		_make_faction("Norte", Vector2(180, 190), Color(0.35, 0.63, 1.0), "expansionista", 54, 58, 0.22),
		_make_faction("Sul", Vector2(230, 610), Color(0.35, 0.9, 0.52), "mercantil", 68, 42, 0.52),
		_make_faction("Leste", Vector2(710, 220), Color(1.0, 0.55, 0.35), "militarista", 42, 76, 0.18),
		_make_faction("Oeste", Vector2(670, 610), Color(0.88, 0.70, 1.0), "diplomatica", 60, 38, 0.82),
	]
	for i in range(factions.size()):
		for j in range(factions.size()):
			if i != j:
				factions[i].trust[j] = 0.45 + rng.randf_range(-0.13, 0.13)
	_log("Simulação iniciada. Clique em Rodada para observar conflito, negociação e alianças.")
	_update_ui()
	queue_redraw()

func _make_faction(n:String, p:Vector2, c:Color, role:String, res:float, mil:float, coop:float) -> Dictionary:
	return {
		"name": n, "pos": p, "color": c, "role": role,
		"resources": res, "military": mil, "cooperation": coop,
		"reputation": 0.55 + coop * 0.25, "anger": 0.15 + (1.0 - coop) * 0.35,
		"stability": 0.65, "last_action":"-", "trust": {}, "isolated": false,
		"payoff": 0.0, "allies": []
	}

func _setup_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(850, 20)
	panel.size = Vector2(400, 710)
	layer.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Facções em Conflito e Negociação"
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)

	var desc := RichTextLabel.new()
	desc.fit_content = true
	desc.bbcode_enabled = true
	desc.text = "[b]Objetivo:[/b] observar quando facções escolhem atacar, negociar, formar coalizões ou aceitar mediação."
	box.add_child(desc)

	var h := HBoxContainer.new()
	box.add_child(h)
	_add_button(h, "Rodada", _on_step)
	_add_button(h, "Auto", _on_auto)
	_add_button(h, "Reset", _on_reset)

	var h2 := HBoxContainer.new()
	box.add_child(h2)
	_add_button(h2, "Escassez +", _on_scarcity)
	_add_button(h2, "Mediador ON/OFF", _on_mediator)

	ui.summary = RichTextLabel.new()
	ui.summary.fit_content = true
	ui.summary.bbcode_enabled = true
	box.add_child(ui.summary)

	var sep := HSeparator.new()
	box.add_child(sep)

	ui.faction_box = VBoxContainer.new()
	box.add_child(ui.faction_box)

	ui.selected = RichTextLabel.new()
	ui.selected.fit_content = true
	ui.selected.bbcode_enabled = true
	box.add_child(ui.selected)

	var log_title := Label.new()
	log_title.text = "Log de eventos"
	log_title.add_theme_font_size_override("font_size", 17)
	box.add_child(log_title)

	ui.log = RichTextLabel.new()
	ui.log.bbcode_enabled = true
	ui.log.fit_content = false
	ui.log.custom_minimum_size = Vector2(360, 205)
	box.add_child(ui.log)

func _add_button(parent:Control, txt:String, cb:Callable) -> void:
	var b := Button.new()
	b.text = txt
	b.pressed.connect(cb)
	parent.add_child(b)

func _process(_delta: float) -> void:
	if auto_run:
		if Engine.get_process_frames() % 32 == 0:
			step_simulation()

func _on_step() -> void:
	step_simulation()

func _on_auto() -> void:
	auto_run = !auto_run
	_log("Auto = %s" % [str(auto_run)])
	_update_ui()

func _on_reset() -> void:
	reset_simulation()

func _on_scarcity() -> void:
	scarcity = clamp(scarcity + 0.18, 0.0, 1.0)
	for f in factions:
		f.anger = clamp(f.anger + 0.12, 0., 1.)
	_log("Escassez aumentou: recursos ficam mais disputados e conflitos ficam mais prováveis.")
	_update_ui()
	queue_redraw()

func _on_mediator() -> void:
	mediator_enabled = !mediator_enabled
	_log("Mediador ativo = %s" % [str(mediator_enabled)])
	_update_ui()

func step_simulation() -> void:
	turn += 1
	_decay_and_income()
	var pair := _most_tense_pair()
	var i:int = pair[0]
	var j:int = pair[1]
	var decision := _decide_pair(i, j)
	_apply_decision(i, j, decision)
	_update_treaties()
	_update_ui()
	queue_redraw()

func _decay_and_income() -> void:
	for idx in range(factions.size()):
		var f = factions[idx]
		var base_income := 6.0 * (1.0 - scarcity)
		var alliance_bonus :float = f.allies.size() * 1.5
		f.resources += base_income + alliance_bonus
		f.anger = clamp(f.anger * 0.96 + scarcity * 0.02, 0., 1.)
		f.reputation = clamp(lerp(f.reputation, 0.55, 0.012), 0., 1.)
		f.stability = clamp(f.stability + 0.006 - f.anger * 0.004, 0., 1.)
		for k in f.trust.keys():
			f.trust[k] = clamp(lerp(f.trust[k], 0.45, 0.015), 0., 1.)

func _most_tense_pair() -> Array:
	var best := [0, 1]
	var best_score := -999.0
	for i in range(factions.size()):
		for j in range(i + 1, factions.size()):
			var dist :float = factions[i].pos.distance_to(factions[j].pos) / 800.0
			var distrust :float = 1.0 - ((factions[i].trust[j] + factions[j].trust[i]) * 0.5)
			var power_gap :float = abs(factions[i].military - factions[j].military) / 100.0
			var score :float = distrust + scarcity * 0.85 + power_gap * 0.25 - dist * 0.25 + rng.randf_range(-0.12, 0.12)
			if score > best_score:
				best_score = score
				best = [i, j]
	return best

func _decide_pair(i:int, j:int) -> String:
	var a = factions[i]
	var b = factions[j]
	var trust_avg:float = (a.trust[j] + b.trust[i]) * 0.5
	var combined_power:float = a.military + b.military
	var conflict_pressure:float = scarcity + a.anger * 0.35 + b.anger * 0.35 + (1.0 - trust_avg) * 0.55
	var coop_pressure:float = (a.cooperation + b.cooperation) * 0.45 + trust_avg * 0.55

	if _are_allied(i, j):
		return "COOPERAR"
	if mediator_enabled and conflict_pressure > 0.78 and rng.randf() < 0.58:
		return "MEDIAR"
	if coop_pressure > 0.62 and combined_power < 130 and rng.randf() < 0.65:
		return "ALIAR"
	if conflict_pressure > 0.82 and rng.randf() < 0.72:
		return "ATACAR"
	return "NEGOCIAR"

func _apply_decision(i:int, j:int, action:String) -> void:
	var a = factions[i]
	var b = factions[j]
	a.last_action = action
	b.last_action = action
	match action:
		"NEGOCIAR":
			_negotiate(i, j)
		"ATACAR":
			_attack(i, j)
		"ALIAR":
			_ally(i, j)
		"MEDIAR":
			_mediate(i, j)
		"COOPERAR":
			_cooperate(i, j)

func _negotiate(i:int, j:int) -> void:
	var a = factions[i]
	var b = factions[j]
	var pie := 20.0 + (1.0 - scarcity) * 18.0
	var di :float = 8.0 + a.anger * 12.0
	var dj :float = 8.0 + b.anger * 12.0
	var best_x := 0.5
	var best_nash := -1.0
	for step in range(11):
		var x := step / 10.0
		var _ui := pie * x - di
		var _uj := pie * (1.0 - x) - dj
		var nash :float = max(0.0, _ui) * max(0.0, _uj)
		if nash > best_nash:
			best_nash = nash
			best_x = x
	if best_nash > 5.0:
		a.resources += pie * best_x
		b.resources += pie * (1.0 - best_x)
		a.trust[j] = clamp(a.trust[j] + 0.08, 0., 1.)
		b.trust[i] = clamp(b.trust[i] + 0.08, 0., 1.)
		a.reputation = clamp(a.reputation + 0.035, 0., 1.)
		b.reputation = clamp(b.reputation + 0.035, 0., 1.)
		last_event = "Acordo de Nash"
		_log("[color=lightgreen]%s e %s negociaram[/color]: divisão %.0f%% / %.0f%%. Confiança subiu." % [a.name, b.name, best_x*100.0, (1.0-best_x)*100.0])
	else:
		a.trust[j] = clamp(a.trust[j] - 0.05, 0., 1.)
		b.trust[i] = clamp(b.trust[i] - 0.05, 0., 1.)
		a.anger = clamp(a.anger + 0.08, 0., 1.)
		b.anger = clamp(b.anger + 0.08, 0., 1.)
		last_event = "Negociação falhou"
		_log("[color=yellow]%s e %s falharam na negociação[/color]: pontos de desacordo altos demais." % [a.name, b.name])

func _attack(i:int, j:int) -> void:
	var a = factions[i]
	var b = factions[j]
	var a_power:float = a.military * (0.8 + rng.randf() * 0.4) + a.resources * 0.1
	var b_power:float = b.military * (0.8 + rng.randf() * 0.4) + b.resources * 0.1
	var winner = a if a_power >= b_power else b
	var loser = b if a_power >= b_power else a
	var wi:int = i if a_power >= b_power else j
	var li:int = j if a_power >= b_power else i
	var loot :float= min(loser.resources, 16.0 + scarcity * 10.0)
	winner.resources += loot
	loser.resources -= loot
	winner.military = clamp(winner.military - rng.randf_range(3, 8), 10, 100)
	loser.military = clamp(loser.military - rng.randf_range(8, 18), 10, 100)
	winner.reputation = clamp(winner.reputation - 0.12, 0., 1.)
	loser.anger = clamp(loser.anger + 0.24, 0., 1.)
	winner.trust[li] = clamp(winner.trust[li] - 0.20, 0., 1.)
	loser.trust[wi] = clamp(loser.trust[wi] - 0.28, 0., 1.)
	_remove_alliance(i, j)
	last_event = "Conflito armado"
	_log("[color=salmon]%s atacou %s[/color]: saqueou %.0f recursos, mas perdeu reputação." % [winner.name, loser.name, loot])

func _ally(i:int, j:int) -> void:
	var a = factions[i]
	var b = factions[j]
	if not j in a.allies:
		a.allies.append(j)
	if not i in b.allies:
		b.allies.append(i)
	treaties.append({"a":i, "b":j, "ttl":5 + rng.randi_range(0, 4)})
	a.trust[j] = clamp(a.trust[j] + 0.16, 0., 1.)
	b.trust[i] = clamp(b.trust[i] + 0.16, 0., 1.)
	a.reputation = clamp(a.reputation + 0.06, 0., 1.)
	b.reputation = clamp(b.reputation + 0.06, 0., 1.)
	last_event = "Coalizão"
	_log("[color=cyan]%s e %s formaram uma coalizão temporária[/color]. Ganham bônus de recursos enquanto durar." % [a.name, b.name])

func _mediate(i:int, j:int) -> void:
	var a = factions[i]
	var b = factions[j]
	var peace_gain :float= 0.10 + factions[3].cooperation * 0.04
	a.trust[j] = clamp(a.trust[j] + peace_gain, 0., 1.)
	b.trust[i] = clamp(b.trust[i] + peace_gain, 0., 1.)
	a.anger = clamp(a.anger - 0.18, 0., 1.)
	b.anger = clamp(b.anger - 0.18, 0., 1.)
	a.stability = clamp(a.stability + 0.08, 0., 1.)
	b.stability = clamp(b.stability + 0.08, 0., 1.)
	last_event = "Mediação"
	_log("[color=lightblue]Mediação entre %s e %s[/color]: raiva caiu e confiança subiu." % [a.name, b.name])

func _cooperate(i:int, j:int) -> void:
	var a = factions[i]
	var b = factions[j]
	var gain :float= 10.0 + (a.cooperation + b.cooperation) * 8.0
	a.resources += gain
	b.resources += gain
	a.trust[j] = clamp(a.trust[j] + 0.05, 0., 1.)
	b.trust[i] = clamp(b.trust[i] + 0.05, 0., 1.)
	last_event = "Cooperação"
	_log("[color=lightgreen]%s e %s cooperaram[/color]: ambos ganharam %.0f recursos." % [a.name, b.name, gain])

func _update_treaties() -> void:
	for t in treaties:
		t.ttl -= 1
	var expired := []
	for t in treaties:
		if t.ttl <= 0:
			expired.append(t)
	for t in expired:
		_remove_alliance(t.a, t.b)
		treaties.erase(t)
		_log("Tratado entre %s e %s expirou." % [factions[t.a].name, factions[t.b].name])

func _are_allied(i:int, j:int) -> bool:
	return j in factions[i].allies

func _remove_alliance(i:int, j:int) -> void:
	factions[i].allies.erase(j)
	factions[j].allies.erase(i)

func _social_welfare() -> float:
	var w := 0.0
	for f in factions:
		w += f.resources * 0.45 + f.military * 0.25 + f.reputation * 25.0 + f.stability * 20.0 - f.anger * 20.0
	return w

func _instability() -> float:
	var total := 0.0
	for i in range(factions.size()):
		for j in range(factions.size()):
			if i != j:
				total += 1.0 - factions[i].trust[j]
	return total / 12.0

func _log(s:String) -> void:
	log_lines.push_front("[b]T%d[/b] %s" % [turn, s])
	while log_lines.size() > 9:
		log_lines.pop_back()

func _update_ui() -> void:
	ui.summary.text = "[b]Rodada:[/b] %d   [b]Escassez:[/b] %.2f   [b]Mediador:[/b] %s\n[b]Bem-estar social:[/b] %.1f   [b]Instabilidade:[/b] %.2f\n[b]Último evento:[/b] %s" % [turn, scarcity, "ON" if mediator_enabled else "OFF", _social_welfare(), _instability(), last_event]
	for c in ui.faction_box.get_children():
		c.queue_free()
	for i in range(factions.size()):
		var f = factions[i]
		var b := Button.new()
		b.text = "%s  [%s]  R:%.0f M:%.0f Rep:%.2f" % [f.name, f.role, f.resources, f.military, f.reputation]
		b.pressed.connect(func(): selected = i; _update_ui(); queue_redraw())
		ui.faction_box.add_child(b)
	var sf = factions[selected]
	var trust_text := ""
	for k in sf.trust.keys():
		trust_text += "\n  → %s: %.2f" % [factions[k].name, sf.trust[k]]
	ui.selected.text = "[b]Selecionada:[/b] %s\nPapel: %s\nAção: %s\nRecursos: %.1f | Militar: %.1f\nReputação: %.2f | Raiva: %.2f | Estabilidade: %.2f\nAliados: %s\n[b]Confiança:%s[/b]" % [sf.name, sf.role, sf.last_action, sf.resources, sf.military, sf.reputation, sf.anger, sf.stability, _ally_names(selected), trust_text]
	ui.log.text = "\n".join(log_lines)

func _ally_names(i:int) -> String:
	var names := []
	for a in factions[i].allies:
		names.append(factions[a].name)
	return ", ".join(names) if names.size() > 0 else "nenhum"

func _draw() -> void:
	draw_rect(MAP_RECT, Color(0.10, 0.12, 0.16), true)
	draw_rect(MAP_RECT, Color(0.45, 0.48, 0.58), false, 2.0)
	_draw_resources()
	_draw_relations()
	_draw_factions()
	_draw_legend()

func _draw_resources() -> void:
	for r in RESOURCE_SPOTS:
		draw_circle(r.pos, 22, Color(1.0, 0.86, 0.32, 0.95))
		draw_arc(r.pos, 28, 0, TAU, 32, Color(0.2, 0.17, 0.05), 2)
		draw_string(ThemeDB.fallback_font, r.pos + Vector2(-25, -34), r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

func _draw_relations() -> void:
	for i in range(factions.size()):
		for j in range(i + 1, factions.size()):
			var avg:float = (factions[i].trust[j] + factions[j].trust[i]) * 0.5
			var col := Color(0.9, 0.2, 0.2, 0.55)
			if _are_allied(i, j):
				col = Color(0.2, 0.85, 1.0, 0.9)
			elif avg > 0.58:
				col = Color(0.25, 1.0, 0.35, 0.65)
			elif avg > 0.38:
				col = Color(1.0, 0.9, 0.25, 0.55)
			var width := 2.0 + avg * 4.0
			draw_line(factions[i].pos, factions[j].pos, col, width)
			var mid :Vector2= (factions[i].pos + factions[j].pos) * 0.5
			draw_string(ThemeDB.fallback_font, mid + Vector2(4, -4), "T %.2f" % avg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)

func _draw_factions() -> void:
	for i in range(factions.size()):
		var f = factions[i]
		var radius :float= 34.0 + f.military * 0.12
		var outline := Color.WHITE if i == selected else Color(0.05,0.05,0.05)
		draw_circle(f.pos, radius, f.color)
		draw_arc(f.pos, radius + 2, 0, TAU, 48, outline, 4 if i == selected else 2)
		_draw_bar(f.pos + Vector2(-42, radius + 10), 84, 8, f.resources / 120.0, Color(1.0, 0.8, 0.25), "res")
		_draw_bar(f.pos + Vector2(-42, radius + 24), 84, 8, f.reputation, Color(0.3, 1.0, 0.55), "rep")
		_draw_bar(f.pos + Vector2(-42, radius + 38), 84, 8, f.anger, Color(1.0, 0.25, 0.22), "raiva")
		draw_string(ThemeDB.fallback_font, f.pos + Vector2(-37, -6), f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.BLACK)
		draw_string(ThemeDB.fallback_font, f.pos + Vector2(-45, -radius - 15), f.role, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
		draw_string(ThemeDB.fallback_font, f.pos + Vector2(-45, radius + 64), f.last_action, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

func _draw_bar(pos:Vector2, w:float, h:float, v:float, col:Color, label:String) -> void:
	v = clamp(v, 0, 1)
	draw_rect(Rect2(pos, Vector2(w, h)), Color(0,0,0,0.45), true)
	draw_rect(Rect2(pos, Vector2(w*v, h)), col, true)
	draw_string(ThemeDB.fallback_font, pos + Vector2(w+4, h), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)

func _draw_legend() -> void:
	var p := Vector2(42, 32)
	draw_string(ThemeDB.fallback_font, p, "Linhas: verde=confiança, amarelo=tensão, vermelho=desconfiança, ciano=aliança", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	draw_string(ThemeDB.fallback_font, p + Vector2(0, 24), "Barras sob facção: recursos, reputação, raiva. Tamanho do círculo = poder militar.", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
