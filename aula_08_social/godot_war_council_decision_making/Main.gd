extends Control

const ACTIONS := ["ATACAR", "RECUAR", "NEGOCIAR", "DEFENDER"]
const ACTION_COLORS := {
	"ATACAR": Color(0.95, 0.25, 0.20),
	"RECUAR": Color(0.95, 0.75, 0.20),
	"NEGOCIAR": Color(0.25, 0.75, 1.0),
	"DEFENDER": Color(0.35, 0.90, 0.45)
}
const ROLE_COLORS := {
	"Líder": Color(1.0, 0.82, 0.25),
	"Seguidor": Color(0.55, 0.75, 1.0),
	"Mediador": Color(0.55, 1.0, 0.72),
	"Opositor": Color(1.0, 0.45, 0.45),
	"Especialista": Color(0.8, 0.6, 1.0)
}

var rng := RandomNumberGenerator.new()
var agents: Array = []
var round_id := 0
var current_rule := "Maioria"
var threat := 0.55
var casualties := 0.25
var resources := 0.55
var morale := 0.55
var leader_pressure := 0.25
var panic := 0.15
var manipulation_enabled := false
var last_winner := ""

var council_area: Control
var agent_layer: Control
var relation_layer: Control
var detail_panel: RichTextLabel
var log_panel: RichTextLabel
var score_panel: RichTextLabel
var stats_panel: RichTextLabel
var rule_label: Label
var selected_agent := -1

func _ready() -> void:
	rng.randomize()
	_build_ui()
	_create_agents()
	_update_all_visuals("Projeto iniciado. Clique em Rodada de Debate.")

func _build_ui() -> void:
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(855, 0)
	root.add_child(left)

	var header := Label.new()
	header.text = "Conselho de Guerra / Decisão Coletiva"
	header.add_theme_font_size_override("font_size", 24)
	left.add_child(header)

	var subtitle := Label.new()
	subtitle.text = "NPCs votam entre ATACAR, RECUAR, NEGOCIAR e DEFENDER. Papéis, emoções, liderança e manipulação alteram preferências."
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(subtitle)

	council_area = Control.new()
	council_area.custom_minimum_size = Vector2(850, 470)
	left.add_child(council_area)

	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.10, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	council_area.add_child(bg)

	relation_layer = Control.new()
	relation_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	council_area.add_child(relation_layer)

	agent_layer = Control.new()
	agent_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	council_area.add_child(agent_layer)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	left.add_child(buttons)

	_add_button(buttons, "Rodada de Debate", Callable(self, "run_round"))
	_add_button(buttons, "Alternar Regra", Callable(self, "cycle_rule"))
	_add_button(buttons, "Ameaça +", Callable(self, "increase_threat"))
	_add_button(buttons, "Recursos -", Callable(self, "scarcity_event"))
	_add_button(buttons, "Discurso do Líder", Callable(self, "leader_speech"))
	_add_button(buttons, "Dissidência", Callable(self, "dissent_event"))
	_add_button(buttons, "Manipulação", Callable(self, "toggle_manipulation"))
	_add_button(buttons, "Reset", Callable(self, "reset_sim"))

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(405, 0)
	root.add_child(right)

	rule_label = Label.new()
	rule_label.text = "Regra: Maioria"
	rule_label.add_theme_font_size_override("font_size", 18)
	right.add_child(rule_label)

	stats_panel = RichTextLabel.new()
	stats_panel.custom_minimum_size = Vector2(390, 95)
	stats_panel.bbcode_enabled = true
	stats_panel.fit_content = false
	right.add_child(stats_panel)

	score_panel = RichTextLabel.new()
	score_panel.custom_minimum_size = Vector2(390, 155)
	score_panel.bbcode_enabled = true
	right.add_child(score_panel)

	detail_panel = RichTextLabel.new()
	detail_panel.custom_minimum_size = Vector2(390, 190)
	detail_panel.bbcode_enabled = true
	right.add_child(detail_panel)

	log_panel = RichTextLabel.new()
	log_panel.custom_minimum_size = Vector2(390, 250)
	log_panel.bbcode_enabled = true
	right.add_child(log_panel)

func _add_button(parent: Control, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)

func _create_agents() -> void:
	agents.clear()
	var defs := [
		{"name":"Ayla", "role":"Líder", "weight":2.0, "base":{"ATACAR":0.65,"RECUAR":0.25,"NEGOCIAR":0.45,"DEFENDER":0.70}},
		{"name":"Borin", "role":"Seguidor", "weight":1.0, "base":{"ATACAR":0.45,"RECUAR":0.45,"NEGOCIAR":0.45,"DEFENDER":0.55}},
		{"name":"Cora", "role":"Mediador", "weight":1.1, "base":{"ATACAR":0.25,"RECUAR":0.45,"NEGOCIAR":0.80,"DEFENDER":0.55}},
		{"name":"Drax", "role":"Opositor", "weight":1.0, "base":{"ATACAR":0.75,"RECUAR":0.20,"NEGOCIAR":0.25,"DEFENDER":0.45}},
		{"name":"Ena", "role":"Especialista", "weight":1.4, "base":{"ATACAR":0.35,"RECUAR":0.40,"NEGOCIAR":0.55,"DEFENDER":0.75}},
		{"name":"Finn", "role":"Seguidor", "weight":0.9, "base":{"ATACAR":0.40,"RECUAR":0.55,"NEGOCIAR":0.45,"DEFENDER":0.50}},
		{"name":"Garo", "role":"Opositor", "weight":1.0, "base":{"ATACAR":0.62,"RECUAR":0.25,"NEGOCIAR":0.35,"DEFENDER":0.52}},
		{"name":"Hana", "role":"Mediador", "weight":1.1, "base":{"ATACAR":0.22,"RECUAR":0.50,"NEGOCIAR":0.78,"DEFENDER":0.58}}
	]
	for i in defs.size():
		var d: Dictionary = defs[i]
		var angle := TAU * float(i) / float(defs.size()) - PI / 2.0
		var pos := Vector2(425, 235) + Vector2(cos(angle), sin(angle)) * 185.0
		var a := d.duplicate(true)
		a["pos"] = pos
		a["opinion"] = rng.randf_range(-0.35, 0.35)
		a["fear"] = rng.randf_range(0.1, 0.45)
		a["anger"] = rng.randf_range(0.1, 0.45)
		a["trust_leader"] = rng.randf_range(0.35, 0.75)
		a["conformity"] = rng.randf_range(0.15, 0.55)
		a["last_vote"] = ""
		a["ranking"] = []
		a["utilities"] = {}
		a["manipulated"] = false
		agents.append(a)

func run_round() -> void:
	round_id += 1
	_update_internal_states()
	_compute_preferences()
	_apply_social_influence()
	_compute_preferences()
	var result := _aggregate_votes()
	last_winner = result["winner"]
	_apply_outcome_consequences(last_winner)
	var msg := "[b]Rodada %d[/b]: decisão coletiva = [color=#%s]%s[/color] usando %s." % [round_id, ACTION_COLORS[last_winner].to_html(false), last_winner, current_rule]
	_append_log(msg)
	_update_all_visuals(msg)

func _update_internal_states() -> void:
	for i in agents.size():
		var a: Dictionary = agents[i]
		a["fear"] = clamp(a["fear"] * 0.90 + threat * 0.10 + casualties * 0.06 + rng.randf_range(-0.04, 0.04), 0, 1)
		a["anger"] = clamp(a["anger"] * 0.90 + (1.0 - resources) * 0.07 + rng.randf_range(-0.04, 0.04), 0, 1)
		if a["role"] == "Mediador":
			a["anger"] *= 0.85
		if a["role"] == "Opositor":
			a["anger"] = clamp(a["anger"] + 0.08, 0, 1)

func _compute_preferences() -> void:
	for i in agents.size():
		var a: Dictionary = agents[i]
		var u := {}
		for action in ACTIONS:
			var val: float = a["base"][action]
			if action == "ATACAR":
				val += a["anger"] * 0.45 - a["fear"] * 0.28 + threat * 0.18
			elif action == "RECUAR":
				val += a["fear"] * 0.50 + casualties * 0.22 - morale * 0.16
			elif action == "NEGOCIAR":
				val += (1.0 - resources) * 0.18 + a["fear"] * 0.12 - a["anger"] * 0.22
			elif action == "DEFENDER":
				val += threat * 0.22 + morale * 0.18 - casualties * 0.08
			# papel social explícito
			if a["role"] == "Líder" and action in ["ATACAR", "DEFENDER"]:
				val += 0.12
			if a["role"] == "Mediador" and action == "NEGOCIAR":
				val += 0.28
			if a["role"] == "Opositor":
				val += 0.12 if action != _leader_top_action() else -0.18
			if a["role"] == "Especialista" and action == _expert_recommendation():
				val += 0.22
			u[action] = val + rng.randf_range(-0.03, 0.03)
		a["utilities"] = u
		a["ranking"] = _rank_actions(u)
		a["last_vote"] = a["ranking"][0]
		a["manipulated"] = false
		if manipulation_enabled and a["role"] == "Opositor" and rng.randf() < 0.55:
			var honest: String = a["last_vote"]
			var leader_action := _leader_top_action()
			var fake :String = ACTIONS[rng.randi_range(0, ACTIONS.size()-1)]
			for act in ACTIONS:
				if act != honest and act != leader_action:
					fake = act
					break
			a["last_vote"] = fake
			a["manipulated"] = true

func _apply_social_influence() -> void:
	var leader_action := _leader_top_action()
	var avg_opinion := 0.0
	for a in agents:
		avg_opinion += float(a["opinion"])
	avg_opinion /= max(1, agents.size())
	for i in agents.size():
		var a: Dictionary = agents[i]
		if a["role"] == "Líder":
			continue
		var align := float(a["trust_leader"]) * leader_pressure
		if a["role"] == "Seguidor":
			align += float(a["conformity"]) * 0.45
		if a["role"] == "Mediador":
			a["opinion"] = lerp(float(a["opinion"]), avg_opinion, 0.25)
		if a["role"] == "Opositor":
			a["opinion"] += (float(a["opinion"]) - avg_opinion) * 0.12
		# aproxima utilidade da opção do líder
		if align > 0.0 and a["utilities"].has(leader_action):
			a["utilities"][leader_action] += align
			a["ranking"] = _rank_actions(a["utilities"])
			a["last_vote"] = a["ranking"][0]

func _aggregate_votes() -> Dictionary:
	var scores := {}
	for action in ACTIONS:
		scores[action] = 0.0
	if current_rule == "Maioria":
		for a in agents:
			if a["last_vote"] in scores:
				scores[a["last_vote"]] += 1.0
	elif current_rule == "Borda":
		for a in agents:
			for k in a["ranking"].size():
				scores[a["ranking"][k]] += float(ACTIONS.size() - 1 - k)
	elif current_rule == "Ponderada":
		for a in agents:
			scores[a["last_vote"]] += float(a["weight"])
	var winner := ACTIONS[0]
	var best := -999.0
	for action in ACTIONS:
		if scores[action] > best:
			best = scores[action]
			winner = action
	return {"winner": winner, "scores": scores}

func _apply_outcome_consequences(winner: String) -> void:
	if winner == "ATACAR":
		morale = clamp(morale + 0.08, 0, 1)
		casualties = clamp(casualties + 0.12 + threat * 0.06, 0, 1)
		resources = clamp(resources - 0.08, 0, 1)
		panic = clamp(panic + 0.05, 0, 1)
	elif winner == "RECUAR":
		morale = clamp(morale - 0.08, 0, 1)
		casualties = clamp(casualties - 0.06, 0, 1)
		threat = clamp(threat - 0.05, 0, 1)
		panic = clamp(panic + 0.04, 0, 1)
	elif winner == "NEGOCIAR":
		resources = clamp(resources + 0.05, 0, 1)
		threat = clamp(threat - 0.08, 0, 1)
		panic = clamp(panic - 0.08, 0, 1)
	elif winner == "DEFENDER":
		morale = clamp(morale + 0.04, 0, 1)
		casualties = clamp(casualties - 0.03, 0, 1)
		resources = clamp(resources - 0.04, 0, 1)
		panic = clamp(panic - 0.03, 0, 1)
	threat = clamp(threat + rng.randf_range(-0.04, 0.04), 0, 1)
	resources = clamp(resources + rng.randf_range(-0.03, 0.03), 0, 1)
	morale = clamp(morale + rng.randf_range(-0.03, 0.03), 0, 1)

func cycle_rule() -> void:
	var rules := ["Maioria", "Borda", "Ponderada"]
	current_rule = rules[(rules.find(current_rule) + 1) % rules.size()]
	_update_all_visuals("Regra alterada para %s." % current_rule)

func increase_threat() -> void:
	threat = clamp(threat + 0.18, 0, 1)
	panic = clamp(panic + 0.10, 0, 1)
	_append_log("[color=orange]Evento:[/color] batedores relatam avanço inimigo. Ameaça aumentou.")
	_update_all_visuals("Ameaça aumentou.")

func scarcity_event() -> void:
	resources = clamp(resources - 0.22, 0, 1)
	morale = clamp(morale - 0.07, 0, 1)
	_append_log("[color=orange]Evento:[/color] escassez de suprimentos. Negociação e conflito ficam mais prováveis.")
	_update_all_visuals("Escassez de recursos.")

func leader_speech() -> void:
	leader_pressure = clamp(leader_pressure + 0.20, 0, 1)
	morale = clamp(morale + 0.10, 0, 1)
	_append_log("[color=yellow]Liderança:[/color] discurso aumenta conformidade ao líder.")
	_update_all_visuals("Discurso do líder.")

func dissent_event() -> void:
	leader_pressure = clamp(leader_pressure - 0.15, 0, 1)
	for i in agents.size():
		if agents[i]["role"] == "Opositor":
			agents[i]["anger"] = clamp(agents[i]["anger"] + 0.20, 0, 1)
	_append_log("[color=red]Dissidência:[/color] opositores ganham força e se afastam do consenso.")
	_update_all_visuals("Dissidência interna.")

func toggle_manipulation() -> void:
	manipulation_enabled = not manipulation_enabled
	_append_log("Manipulação estratégica: %s." % ("ATIVA" if manipulation_enabled else "INATIVA"))
	_update_all_visuals("Manipulação alternada.")

func reset_sim() -> void:
	round_id = 0
	threat = 0.55; casualties = 0.25; resources = 0.55; morale = 0.55; leader_pressure = 0.25; panic = 0.15
	manipulation_enabled = false; current_rule = "Maioria"; last_winner = ""; selected_agent = -1
	for c in agent_layer.get_children(): c.queue_free()
	_create_agents()
	_update_all_visuals("Simulação reiniciada.")

func _rank_actions(u: Dictionary) -> Array:
	var arr := ACTIONS.duplicate()
	arr.sort_custom(func(a, b): return float(u[a]) > float(u[b]))
	return arr

func _leader_top_action() -> String:
	for a in agents:
		if a["role"] == "Líder":
			if a.has("ranking") and a["ranking"].size() > 0:
				return a["ranking"][0]
			return "DEFENDER"
	return "DEFENDER"

func _expert_recommendation() -> String:
	if threat > 0.72 and resources > 0.35:
		return "DEFENDER"
	if resources < 0.28:
		return "NEGOCIAR"
	if casualties > 0.62:
		return "RECUAR"
	return "DEFENDER"

func _update_all_visuals(_message: String) -> void:
	rule_label.text = "Regra: %s | Manipulação: %s" % [current_rule, "ON" if manipulation_enabled else "OFF"]
	_draw_relations()
	_draw_agents()
	_update_panels()

func _draw_relations() -> void:
	for c in relation_layer.get_children(): c.queue_free()
	var center := Vector2(425, 235)
	for i in agents.size():
		var a: Dictionary = agents[i]
		var line := Line2D.new()
		line.width = 2.0
		var col := Color(0.25, 0.35, 0.50, 0.35)
		if a["role"] == "Seguidor": col = Color(0.35, 0.55, 1.0, 0.55)
		if a["role"] == "Opositor": col = Color(1.0, 0.25, 0.25, 0.55)
		if a["role"] == "Mediador": col = Color(0.35, 1.0, 0.6, 0.45)
		line.default_color = col
		line.add_point(a["pos"])
		line.add_point(center)
		relation_layer.add_child(line)

func _draw_agents() -> void:
	for c in agent_layer.get_children(): c.queue_free()
	for i in agents.size():
		var a: Dictionary = agents[i]
		var box := PanelContainer.new()
		box.position = a["pos"] - Vector2(58, 38)
		box.custom_minimum_size = Vector2(116, 76)
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(vb)
		var _name := Label.new()
		_name.text = "%s" % a["name"]
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name.add_theme_font_size_override("font_size", 14)
		vb.add_child(_name)
		var role := Label.new()
		role.text = a["role"]
		role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		role.add_theme_color_override("font_color", ROLE_COLORS[a["role"]])
		vb.add_child(role)
		var vote := Label.new()
		var flag := " ⚠" if a["manipulated"] else ""
		vote.text = "voto: %s%s" % [a["last_vote"] if a["last_vote"] != "" else "?", flag]
		vote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if a["last_vote"] != "": vote.add_theme_color_override("font_color", ACTION_COLORS[a["last_vote"]])
		vb.add_child(vote)
		var btn := Button.new()
		btn.text = "ver"
		btn.pressed.connect(func(): selected_agent = i; _update_panels())
		vb.add_child(btn)
		agent_layer.add_child(box)

func _update_panels() -> void:
	stats_panel.text = "[b]Estado do conflito[/b]\nAmeaça: %.2f  Pânico: %.2f\nRecursos: %.2f  Moral: %.2f\nBaixas: %.2f  Pressão do líder: %.2f" % [threat, panic, resources, morale, casualties, leader_pressure]
	var res := _aggregate_votes()
	var s: Dictionary = res["scores"]
	score_panel.text = "[b]Placar atual (%s)[/b]\n" % current_rule
	for action in ACTIONS:
		score_panel.text += "[color=#%s]%s[/color]: %.2f\n" % [ACTION_COLORS[action].to_html(false), action, float(s[action])]
	score_panel.text += "\nVencedor previsto: [b]%s[/b]" % res["winner"]
	if selected_agent >= 0 and selected_agent < agents.size():
		var a: Dictionary = agents[selected_agent]
		detail_panel.text = "[b]%s — %s[/b]\n" % [a["name"], a["role"]]
		detail_panel.text += "Medo: %.2f | Raiva: %.2f\nConf. no líder: %.2f | Conformidade: %.2f\nPeso social: %.1f\n\n[b]Ranking[/b]\n" % [a["fear"], a["anger"], a["trust_leader"], a["conformity"], a["weight"]]
		for r in a["ranking"]:
			detail_panel.text += "%s: %.2f\n" % [r, float(a["utilities"][r])]
		if a["manipulated"]:
			detail_panel.text += "\n[color=red]Este agente votou estrategicamente.[/color]"
	else:
		detail_panel.text = "[b]Clique em um NPC[/b]\nVeja papel, emoções, peso social, ranking de preferências e voto declarado."

func _append_log(text: String) -> void:
	log_panel.text = text + "\n" + log_panel.text
