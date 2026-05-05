extends Node2D

const FACTION_COLORS := {
	"Solar": Color(0.95, 0.64, 0.18),
	"Lunar": Color(0.45, 0.65, 1.0),
	"Verde": Color(0.35, 0.85, 0.45)
}
const ROLES := ["Lider", "Guarda", "Comerciante", "Curandeiro", "Mediador", "Rebelde"]
const ACTIONS := ["Cooperar", "Negociar", "Atacar", "Recuar"]
const ROLE_WEIGHTS := {
	"Lider": {"Cooperar": 0.15, "Negociar": 0.10, "Atacar": 0.10, "Recuar": -0.05},
	"Guarda": {"Cooperar": 0.05, "Negociar": -0.05, "Atacar": 0.22, "Recuar": -0.10},
	"Comerciante": {"Cooperar": 0.05, "Negociar": 0.28, "Atacar": -0.18, "Recuar": 0.02},
	"Curandeiro": {"Cooperar": 0.30, "Negociar": 0.12, "Atacar": -0.30, "Recuar": 0.05},
	"Mediador": {"Cooperar": 0.12, "Negociar": 0.30, "Atacar": -0.20, "Recuar": 0.00},
	"Rebelde": {"Cooperar": -0.06, "Negociar": -0.05, "Atacar": 0.25, "Recuar": -0.05}
}

const HOFSTEDE_DIMENSIONS := ["PDI", "IDV", "MAS", "UAI", "LTO", "IVR"]
const HOFSTEDE_LABELS := {
	"PDI": "Distância do Poder",
	"IDV": "Individualismo",
	"MAS": "Competitividade",
	"UAI": "Aversão à Incerteza",
	"LTO": "Longo Prazo",
	"IVR": "Indulgência"
}
const CULTURES := {
	"Solar": {"PDI": 0.75, "IDV": 0.35, "MAS": 0.70, "UAI": 0.55, "LTO": 0.45, "IVR": 0.62},
	"Lunar": {"PDI": 0.38, "IDV": 0.72, "MAS": 0.34, "UAI": 0.78, "LTO": 0.64, "IVR": 0.42},
	"Verde": {"PDI": 0.48, "IDV": 0.28, "MAS": 0.40, "UAI": 0.36, "LTO": 0.82, "IVR": 0.70}
}

var agents: Array = []
var factions: Dictionary = {}
var trust: Dictionary = {}
var alliances: Dictionary = {}
var current_day: int = 1
var running: bool = true
var selected_agent: int = -1
var active_panel: String = "stats"
var event_log: Array[Dictionary] = []
var vote_rule: String = "Maioria"
var chaos: float = 0.16
var resource_pressure: float = 0.35
var hofstede_enabled: bool = true
var rng := RandomNumberGenerator.new()
var ui: Dictionary = {}
var panel_buttons: Dictionary = {}
var agent_nodes: Array = []
var bubbles: Array = []
var relation_layer: Node2D
var bubble_layer: Node2D
var map_layer: Node2D
var timer: Timer
var action_line_timer: float = 0.0
var action_lines: Array = []

func _ready() -> void:
	rng.randomize()
	_build_world()
	_build_ui()
	_build_timer()
	_log("Bem-vindo a Polis. Selecione um NPC para filtrar log e facção/cultura.", [], "system")
	_refresh_all()
	timer.start()

func _process(delta: float) -> void:
	_move_agents(delta)
	_update_bubbles(delta)
	action_line_timer -= delta
	if action_line_timer <= 0.0:
		action_lines.clear()
		_update_relations()

func _build_world() -> void:
	var centers := {"Solar": Vector2(255, 230), "Lunar": Vector2(570, 250), "Verde": Vector2(410, 500)}
	var names := ["Ana", "Bento", "Cora", "Dario", "Eva", "Faro", "Gila", "Hugo", "Iris", "Jano", "Lia", "Miro"]
	var idx := 0
	for f in centers.keys():
		factions[f] = {"center": centers[f], "resources": rng.randi_range(45, 70), "territory": rng.randi_range(3, 5), "mood": rng.randf_range(0.35, 0.70), "leader": -1, "last_decision": "-", "culture": CULTURES[f]}
		alliances[f] = {}
		for k in range(4):
			var role: String = ROLES[(idx + k) % ROLES.size()]
			if k == 0:
				role = "Lider"
			var pos: Vector2 = centers[f] + Vector2(cos(float(k) * TAU / 4.0), sin(float(k) * TAU / 4.0)) * 68.0 + Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0))
			agents.append({
				"name": names[idx], "faction": f, "role": role, "pos": pos, "target": pos,
				"emotion": rng.randf_range(-0.25, 0.25), "reputation": rng.randf_range(0.42, 0.72),
				"opinion": rng.randf_range(-0.4, 0.4), "energy": rng.randf_range(0.55, 1.0),
				"isolated": false, "last": "observando", "cooldown": rng.randf_range(0.0, 1.0)
			})
			if role == "Lider":
				factions[f]["leader"] = idx
			idx += 1
	for i in range(agents.size()):
		trust[i] = {}
		for j in range(agents.size()):
			if i == j:
				continue
			var same: bool = agents[i]["faction"] == agents[j]["faction"]
			trust[i][j] = rng.randf_range(0.45, 0.72) if same else rng.randf_range(0.15, 0.42)

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.055, 0.065, 0.085)
	bg.size = Vector2(1280, 720)
	bg.z_index = -10
	add_child(bg)

	map_layer = Node2D.new()
	add_child(map_layer)
	relation_layer = Node2D.new()
	add_child(relation_layer)
	bubble_layer = Node2D.new()
	add_child(bubble_layer)

	_draw_map_static()
	for i in range(agents.size()):
		var n := Button.new()
		n.text = _agent_label(i)
		n.tooltip_text = "Clique para selecionar/deselecionar " + agents[i]["name"]
		n.position = agents[i]["pos"] - Vector2(47, 18)
		n.size = Vector2(94, 38)
		n.mouse_filter = Control.MOUSE_FILTER_STOP
		n.modulate = FACTION_COLORS[agents[i]["faction"]]
		n.pressed.connect(func(idx := i) -> void:
			if selected_agent == idx:
				selected_agent = -1
				_spawn_bubble(idx, "desmarcado", Color.LIGHT_GRAY)
				_log("Filtro removido: todos os logs e facções visíveis.", [], "ui")
			else:
				selected_agent = idx
				_spawn_bubble(idx, "filtro", Color.WHITE)
				_log("Filtro ativo: %s / facção %s." % [agents[idx]["name"], agents[idx]["faction"]], [idx], "ui")
			_refresh_all()
		)
		map_layer.add_child(n)
		agent_nodes.append(n)

	var title := Label.new()
	title.text = "POLIS — Emergent Societies"
	title.position = Vector2(20, 12)
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)
	var subtitle := Label.new()
	subtitle.text = "NPCs sociais + culturas Hofstede"
	subtitle.position = Vector2(22, 44)
	subtitle.add_theme_font_size_override("font_size", 14)
	add_child(subtitle)

	var panel := Panel.new()
	panel.position = Vector2(820, 20)
	panel.size = Vector2(435, 680)
	add_child(panel)
	var y := 35
	ui["day"] = Label.new()
	ui["day"].position = Vector2(840, y)
	ui["day"].add_theme_font_size_override("font_size", 18)
	add_child(ui["day"])
	y += 35
	var buttons := [
		["Rodar/Pausar", Callable(self, "_toggle")], ["1 Dia", Callable(self, "_step_day")], ["Conselho", Callable(self, "_run_council")],
		["Negociação", Callable(self, "_negotiate")], ["Crise", Callable(self, "_crisis")], ["Hofstede ON/OFF", Callable(self, "_toggle_hofstede")], ["Reiniciar", Callable(self, "_restart")]
	]
	var bx := 840
	var by := y
	for b in buttons:
		var btn := Button.new()
		btn.text = b[0]
		btn.position = Vector2(bx, by)
		btn.size = Vector2(125, 32)
		btn.pressed.connect(b[1])
		add_child(btn)
		bx += 135
		if bx > 1110:
			bx = 840
			by += 40
	y = by + 48
	ui["rule"] = OptionButton.new()
	ui["rule"].position = Vector2(840, y)
	ui["rule"].size = Vector2(185, 30)
	ui["rule"].add_item("Maioria")
	ui["rule"].add_item("Borda")
	ui["rule"].add_item("Ponderada")
	ui["rule"].item_selected.connect(func(id: int) -> void:
		vote_rule = ui["rule"].get_item_text(id)
	)
	add_child(ui["rule"])
	var lab := Label.new()
	lab.text = "regra de decisão"
	lab.position = Vector2(1035, y + 6)
	add_child(lab)
	y += 40

	var tab_names := [["stats", "Status"], ["culture", "Cultura"], ["selected", "NPC"], ["log", "Log"]]
	bx = 840
	for tab in tab_names:
		var tb := Button.new()
		tb.text = tab[1]
		tb.position = Vector2(bx, y)
		tb.size = Vector2(92, 30)
		tb.pressed.connect(func(key := String(tab[0])) -> void:
			active_panel = key
			_refresh_panel_visibility()
		)
		add_child(tb)
		panel_buttons[tab[0]] = tb
		bx += 98
	y += 40
	ui["stats"] = _make_rich_panel(y)
	ui["culture"] = _make_rich_panel(y)
	ui["selected"] = _make_rich_panel(y)
	ui["log"] = _make_rich_panel(y)

func _make_rich_panel(y: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.position = Vector2(840, y)
	r.size = Vector2(390, 470)
	r.bbcode_enabled = true
	r.fit_content = false
	add_child(r)
	return r

func _refresh_panel_visibility() -> void:
	for k in ["stats", "culture", "selected", "log"]:
		ui[k].visible = (active_panel == k)
		if panel_buttons.has(k):
			panel_buttons[k].disabled = (active_panel == k)

func _draw_map_static() -> void:
	for f in factions.keys():
		var c: Vector2 = factions[f]["center"]
		var zone := Polygon2D.new()
		zone.polygon = PackedVector2Array([c + Vector2(-115, -90), c + Vector2(110, -85), c + Vector2(130, 70), c + Vector2(-100, 100)])
		zone.color = FACTION_COLORS[f].darkened(0.65)
		zone.color.a = 0.26
		map_layer.add_child(zone)
		var label := Label.new()
		label.text = "Facção " + str(f)
		label.position = c + Vector2(-54, -118)
		label.modulate = FACTION_COLORS[f]
		label.add_theme_font_size_override("font_size", 18)
		map_layer.add_child(label)

func _build_timer() -> void:
	timer = Timer.new()
	timer.wait_time = 1.05
	timer.timeout.connect(_step_day)
	add_child(timer)

func _toggle() -> void:
	running = !running
	if running:
		timer.start()
	else:
		timer.stop()
	_refresh_all()

func _toggle_hofstede() -> void:
	hofstede_enabled = !hofstede_enabled
	_log("Hofstede %s." % ["ligado" if hofstede_enabled else "desligado"], [], "ui")
	_refresh_all()

func _restart() -> void:
	get_tree().reload_current_scene()

func _step_day() -> void:
	current_day += 1
	_update_social_interactions()
	_update_faction_pressure()
	if current_day % 4 == 0:
		_run_council()
	if current_day % 6 == 0:
		_negotiate()
	_refresh_all()

func _move_agents(delta: float) -> void:
	for i in range(agents.size()):
		var a: Dictionary = agents[i]
		a["cooldown"] = float(a["cooldown"]) - delta
		if float(a["cooldown"]) <= 0.0:
			var center: Vector2 = factions[a["faction"]]["center"]
			var radius := 120.0 if !a["isolated"] else 165.0
			if a["isolated"]:
				center += Vector2(0, 145)
			a["target"] = center + Vector2(rng.randf_range(-radius, radius), rng.randf_range(-radius * 0.70, radius * 0.70))
			a["target"].x = clampf(a["target"].x, 40.0, 780.0)
			a["target"].y = clampf(a["target"].y, 85.0, 650.0)
			a["cooldown"] = rng.randf_range(1.2, 3.4)
		var pos: Vector2 = a["pos"]
		var target: Vector2 = a["target"]
		var speed := 30.0 if !a["isolated"] else 18.0
		a["pos"] = pos.move_toward(target, speed * delta)
		agent_nodes[i].position = a["pos"] - Vector2(47, 18)

func _culture(f: String, key: String) -> float:
	if !hofstede_enabled:
		return 0.5
	return float(factions[f]["culture"][key])

func _culture_action_bias(f: String, action: String) -> float:
	if !hofstede_enabled:
		return 0.0
	var pdi := _culture(f, "PDI")
	var idv := _culture(f, "IDV")
	var mas := _culture(f, "MAS")
	var uai := _culture(f, "UAI")
	var lto := _culture(f, "LTO")
	var ivr := _culture(f, "IVR")
	match action:
		"Cooperar": return (1.0 - idv) * 0.18 + lto * 0.10 + ivr * 0.06
		"Negociar": return uai * 0.13 + lto * 0.12 + (1.0 - mas) * 0.08
		"Atacar": return mas * 0.18 + pdi * 0.08 - uai * 0.08
		"Recuar": return uai * 0.11 - mas * 0.05
	return 0.0

func _update_social_interactions() -> void:
	for i in range(agents.size()):
		var j := _choose_partner(i)
		if j < 0:
			continue
		trust[i][j] = clampf(lerpf(float(trust[i][j]), 0.50, 0.015), 0.0, 1.0)
		agents[i]["emotion"] = clampf(lerpf(float(agents[i]["emotion"]), float(agents[j]["emotion"]), 0.04), -1.0, 1.0)
		var action := _social_action(i, j)
		_resolve_social_action(i, j, action)
		_check_isolation(i)

func _choose_partner(i: int) -> int:
	var candidates: Array[int] = []
	for j in range(agents.size()):
		if i == j:
			continue
		if agents[j]["isolated"] and agents[i]["role"] not in ["Curandeiro", "Mediador"] and rng.randf() > 0.10:
			continue
		var same: bool = agents[i]["faction"] == agents[j]["faction"]
		var near: bool = agents[i]["pos"].distance_to(agents[j]["pos"]) < 210.0
		var collectivism_bonus := 0.0
		if same:
			collectivism_bonus = (1.0 - _culture(agents[i]["faction"], "IDV")) * 0.18
		if same or near or rng.randf() < 0.28 + collectivism_bonus:
			candidates.append(j)
	if candidates.is_empty():
		return -1
	return candidates[rng.randi_range(0, candidates.size() - 1)]

func _social_action(i: int, j: int) -> String:
	var role: String = agents[i]["role"]
	var f: String = agents[i]["faction"]
	var t: float = float(trust[i].get(j, 0.4))
	var idv := _culture(f, "IDV")
	var mas := _culture(f, "MAS")
	var uai := _culture(f, "UAI")
	var lto := _culture(f, "LTO")
	if role == "Curandeiro" and (agents[j]["isolated"] or float(agents[j]["energy"]) < 0.58):
		return "help"
	if role == "Mediador" and (float(trust[i][j]) < 0.48 or float(agents[j]["reputation"]) < 0.38):
		return "mediate"
	if role == "Comerciante" and t > 0.36 and float(agents[j]["reputation"]) > 0.30:
		return "trade"
	if role == "Rebelde" and rng.randf() < resource_pressure + chaos + mas * 0.08 + idv * 0.05:
		return "steal"
	if role == "Guarda" and float(agents[j]["reputation"]) < 0.30 + uai * 0.05:
		return "sanction"
	if t > 0.62 - (1.0 - idv) * 0.08 + lto * 0.04:
		return "help"
	if rng.randf() < 0.18 + chaos + mas * 0.05 + idv * 0.04:
		return "steal"
	return "trade"

func _resolve_social_action(i: int, j: int, action: String) -> void:
	var ai: Dictionary = agents[i]
	var aj: Dictionary = agents[j]
	var participants := [i, j]
	if action == "help":
		trust[j][i] = clampf(float(trust[j].get(i, 0.4)) + 0.11, 0.0, 1.0)
		trust[i][j] = clampf(float(trust[i].get(j, 0.4)) + 0.05, 0.0, 1.0)
		agents[i]["reputation"] = clampf(float(agents[i]["reputation"]) + 0.04, 0.0, 1.0)
		agents[j]["energy"] = clampf(float(agents[j]["energy"]) + 0.12, 0.0, 1.0)
		agents[i]["last"] = "ajudou " + str(aj["name"])
		_spawn_bubble(i, "+rep", Color.LIGHT_GREEN)
		_spawn_bubble(j, "+conf", Color.LIGHT_GREEN)
		_log("%s (%s) ajudou %s: confiança em %s aumenta." % [ai["name"], ai["role"], aj["name"], ai["name"]], participants, "help")
	elif action == "trade":
		trust[i][j] = clampf(float(trust[i][j]) + 0.05, 0.0, 1.0)
		trust[j][i] = clampf(float(trust[j].get(i, 0.4)) + 0.05, 0.0, 1.0)
		factions[ai["faction"]]["resources"] += 1
		factions[aj["faction"]]["resources"] += 1
		agents[i]["last"] = "negociou com " + str(aj["name"])
		_spawn_bubble(i, "$", Color.GOLD)
		_spawn_bubble(j, "+conf", Color.GOLD)
		_log("%s negociou com %s: recursos +1 para as facções." % [ai["name"], aj["name"]], participants, "trade")
	elif action == "steal":
		trust[j][i] = clampf(float(trust[j].get(i, 0.4)) - 0.25, 0.0, 1.0)
		agents[i]["reputation"] = clampf(float(agents[i]["reputation"]) - 0.16, 0.0, 1.0)
		factions[ai["faction"]]["resources"] += 2
		factions[aj["faction"]]["resources"] -= 2
		agents[i]["last"] = "roubou " + str(aj["name"])
		_spawn_bubble(i, "roubo", Color.SALMON)
		_spawn_bubble(j, "-conf", Color.SALMON)
		_log("[color=salmon]%s (%s) roubou %s: reputação cai e desconfiança aparece.[/color]" % [ai["name"], ai["role"], aj["name"]], participants, "steal")
	elif action == "mediate":
		trust[i][j] = clampf(float(trust[i][j]) + 0.04, 0.0, 1.0)
		trust[j][i] = clampf(float(trust[j].get(i, 0.4)) + 0.07, 0.0, 1.0)
		agents[j]["reputation"] = clampf(float(agents[j]["reputation"]) + 0.035, 0.0, 1.0)
		agents[i]["last"] = "mediou conflito"
		_spawn_bubble(i, "media", Color.CYAN)
		_spawn_bubble(j, "+rep", Color.CYAN)
		_log("%s (%s) mediou uma disputa envolvendo %s." % [ai["name"], ai["role"], aj["name"]], participants, "mediate")
	elif action == "sanction":
		agents[j]["reputation"] = clampf(float(agents[j]["reputation"]) - 0.07, 0.0, 1.0)
		trust[i][j] = clampf(float(trust[i][j]) - 0.05, 0.0, 1.0)
		agents[i]["last"] = "sancionou " + str(aj["name"])
		_spawn_bubble(i, "lei", Color.ORANGE)
		_spawn_bubble(j, "sanção", Color.ORANGE_RED)
		_log("[color=orange]%s (%s) sancionou %s por reputação baixa.[/color]" % [ai["name"], ai["role"], aj["name"]], participants, "sanction")
	action_lines.append([agents[i]["pos"], agents[j]["pos"], action])
	action_line_timer = 0.8
	_update_relations()

func _check_isolation(i: int) -> void:
	if float(agents[i]["reputation"]) < 0.18 and !agents[i]["isolated"]:
		agents[i]["isolated"] = true
		agents[i]["last"] = "isolado"
		_spawn_bubble(i, "isolado", Color.RED)
		_log("[color=red]%s foi isolado socialmente.[/color]" % agents[i]["name"], [i], "isolation")
	elif agents[i]["isolated"] and float(agents[i]["reputation"]) > 0.34:
		agents[i]["isolated"] = false
		agents[i]["last"] = "reintegrado"
		_spawn_bubble(i, "voltou", Color.LIGHT_GREEN)
		_log("[color=lightgreen]%s foi reintegrado à sociedade.[/color]" % agents[i]["name"], [i], "reintegration")

func _update_faction_pressure() -> void:
	for f in factions.keys():
		factions[f]["resources"] -= rng.randi_range(0, 2)
		if int(factions[f]["resources"]) < 25:
			factions[f]["mood"] = clampf(float(factions[f]["mood"]) - 0.05, 0.0, 1.0)
			resource_pressure = clampf(resource_pressure + 0.02, 0.0, 1.0)
		else:
			factions[f]["mood"] = clampf(float(factions[f]["mood"]) + 0.015, 0.0, 1.0)
			resource_pressure = clampf(resource_pressure - 0.01, 0.0, 1.0)
	for i in range(agents.size()):
		agents[i]["reputation"] = clampf(lerpf(float(agents[i]["reputation"]), 0.50, 0.010), 0.0, 1.0)
		agents[i]["energy"] = clampf(float(agents[i]["energy"]) - 0.015, 0.0, 1.0)
		_check_isolation(i)

func _run_council() -> void:
	for f in factions.keys():
		var voters: Array[int] = []
		for i in range(agents.size()):
			if agents[i]["faction"] == f and !agents[i]["isolated"]:
				voters.append(i)
		var scores := {"Cooperar": 0.0, "Negociar": 0.0, "Atacar": 0.0, "Recuar": 0.0}
		for i in voters:
			var ranking := _rank_actions(i, f)
			if vote_rule == "Maioria":
				scores[ranking[0]] += 1.0
			elif vote_rule == "Borda":
				for r in range(ranking.size()):
					scores[ranking[r]] += float(ACTIONS.size() - r - 1)
			else:
				var w := 1.0
				if agents[i]["role"] == "Lider":
					w = 2.0 + _culture(f, "PDI") * 0.8
				elif agents[i]["role"] in ["Mediador", "Guarda"]:
					w = 1.4
				scores[ranking[0]] += w
		var winner := _argmax(scores)
		factions[f]["last_decision"] = winner
		_apply_decision(f, winner)
		var voters_names: Array[String] = []
		for vi in voters:
			voters_names.append(str(agents[vi]["name"]))
		_log("[color=cyan]Conselho %s (%s): decidiu %s. Votantes: %s. Scores %s[/color]" % [f, vote_rule, winner, ", ".join(voters_names), str(scores)], voters, "council")
	_refresh_all()

func _rank_actions(i: int, f: String) -> Array:
	var vals := {}
	for a in ACTIONS:
		var v: float = float(ROLE_WEIGHTS[agents[i]["role"]][a]) + rng.randf_range(-0.08, 0.08)
		v += _culture_action_bias(f, a)
		if a == "Atacar":
			v += float(agents[i]["emotion"]) * 0.18
		elif a == "Recuar":
			v -= float(agents[i]["emotion"]) * 0.12
		else:
			v += float(agents[i]["emotion"]) * 0.02
		if a in ["Cooperar", "Negociar"]:
			v += float(factions[f]["mood"]) * 0.12
		else:
			v -= float(factions[f]["mood"]) * 0.04
		if a == "Atacar":
			v += resource_pressure * 0.16
		elif a == "Negociar":
			v += resource_pressure * 0.08
		else:
			v -= resource_pressure * 0.03
		vals[a] = v
	var arr := ACTIONS.duplicate()
	arr.sort_custom(func(a, b) -> bool:
		return vals[a] > vals[b]
	)
	return arr

func _apply_decision(f: String, d: String) -> void:
	if d == "Cooperar":
		factions[f]["resources"] += 4
		factions[f]["mood"] = clampf(float(factions[f]["mood"]) + 0.05, 0.0, 1.0)
	elif d == "Negociar":
		factions[f]["mood"] = clampf(float(factions[f]["mood"]) + 0.03, 0.0, 1.0)
	elif d == "Atacar":
		factions[f]["resources"] += rng.randi_range(1, 5)
		factions[f]["mood"] = clampf(float(factions[f]["mood"]) - 0.08, 0.0, 1.0)
		chaos = clampf(chaos + 0.04, 0.0, 1.0)
	elif d == "Recuar":
		factions[f]["resources"] -= 1
		factions[f]["mood"] = clampf(float(factions[f]["mood"]) - 0.02, 0.0, 1.0)
		chaos = clampf(chaos - 0.02, 0.0, 1.0)

func _negotiate() -> void:
	var keys := factions.keys()
	var a: String = keys[rng.randi_range(0, keys.size() - 1)]
	var b: String = keys[rng.randi_range(0, keys.size() - 1)]
	if a == b:
		return
	var willingness: float = (float(factions[a]["mood"]) + float(factions[b]["mood"])) / 2.0 - chaos + rng.randf_range(-0.15, 0.15)
	if hofstede_enabled:
		willingness += (_culture(a, "UAI") + _culture(b, "UAI")) * 0.08
		willingness += (_culture(a, "LTO") + _culture(b, "LTO")) * 0.06
		willingness -= (_culture(a, "MAS") + _culture(b, "MAS")) * 0.07
	if willingness > 0.35:
		alliances[a][b] = 4
		alliances[b][a] = 4
		factions[a]["resources"] += 3
		factions[b]["resources"] += 3
		chaos = clampf(chaos - 0.05, 0.0, 1.0)
		_log("[color=lightgreen]Negociação: %s e %s formaram aliança temporária.[/color]" % [a, b], _agents_from_factions([a, b]), "negotiation")
	else:
		chaos = clampf(chaos + 0.05, 0.0, 1.0)
		factions[a]["mood"] = clampf(float(factions[a]["mood"]) - 0.04, 0.0, 1.0)
		factions[b]["mood"] = clampf(float(factions[b]["mood"]) - 0.04, 0.0, 1.0)
		_log("[color=orange]Negociação falhou entre %s e %s. Instabilidade aumenta.[/color]" % [a, b], _agents_from_factions([a, b]), "negotiation")
	for x in alliances.keys():
		for y in alliances[x].keys():
			alliances[x][y] -= 1
			if int(alliances[x][y]) <= 0:
				alliances[x].erase(y)
	_refresh_all()

func _agents_from_factions(fs: Array) -> Array[int]:
	var out: Array[int] = []
	for i in range(agents.size()):
		if agents[i]["faction"] in fs:
			out.append(i)
	return out

func _crisis() -> void:
	resource_pressure = clampf(resource_pressure + 0.18, 0.0, 1.0)
	chaos = clampf(chaos + 0.12, 0.0, 1.0)
	var affected: Array[int] = []
	for f in factions.keys():
		factions[f]["resources"] -= 8
		factions[f]["mood"] = clampf(float(factions[f]["mood"]) - 0.12, 0.0, 1.0)
		affected.append_array(_agents_from_factions([f]))
	_log("[color=red]Crise: escassez e medo aumentam. Conselhos tendem a conflito.[/color]", affected, "crisis")
	_refresh_all()

func _argmax(d: Dictionary) -> String:
	var best := ""
	var bv := -INF
	for k in d.keys():
		if float(d[k]) > bv:
			bv = float(d[k])
			best = str(k)
	return best

func _agent_label(i: int) -> String:
	var a: Dictionary = agents[i]
	#var icon: String = {"Lider": "★", "Guarda": "⚔", "Comerciante": "$", "Curandeiro": "+", "Mediador": "◊", "Rebelde": "!"}.get(a["role"], "•")
	var icon: String = {"Lider": "L", "Guarda": "G", "Comerciante": "Co", "Curandeiro": "Cu", "Mediador": "M", "Rebelde": "!"}.get(a["role"], "•")
	return "%s %s" % [icon, a["name"]]

func _refresh_all() -> void:
	#var filter_txt := "todos"
	#if selected_agent >= 0:
	#	filter_txt = "%s/%s" % [agents[selected_agent]["name"], agents[selected_agent]["faction"]]
	#ui["day"].text = "Dia %d | caos %.2f | pressão %.2f | Hofstede %s | filtro %s" % [current_day, chaos, resource_pressure, "ON" if hofstede_enabled else "OFF", filter_txt]
	ui["day"].text = "Dia %d | caos %.2f | pressão %.2f | Hofstede %s" % [current_day, chaos, resource_pressure, "ON" if hofstede_enabled else "OFF"]
	_refresh_stats_panel()
	_refresh_culture_panel()
	_refresh_selected_panel()
	_refresh_log_panel()
	for i in range(agent_nodes.size()):
		agent_nodes[i].text = _agent_label(i)
		var c: Color = FACTION_COLORS[agents[i]["faction"]]
		agent_nodes[i].modulate = c.darkened(0.48) if agents[i]["isolated"] else c
		if selected_agent >= 0 and agents[i]["faction"] != agents[selected_agent]["faction"]:
			agent_nodes[i].modulate = agent_nodes[i].modulate.darkened(0.55)
		if i == selected_agent:
			agent_nodes[i].scale = Vector2(1.12, 1.12)
		else:
			agent_nodes[i].scale = Vector2.ONE
	_update_relations()
	_refresh_panel_visibility()

func _selected_faction_filter() -> String:
	if selected_agent < 0:
		return ""
	return str(agents[selected_agent]["faction"])

func _refresh_stats_panel() -> void:
	var selected_faction := _selected_faction_filter()
	var s := "[b]Status das Facções[/b]\n"
	if selected_faction != "":
		s += "[i]Filtrado pela facção do NPC selecionado: %s[/i]\n\n" % selected_faction
	for f in factions.keys():
		if selected_faction != "" and f != selected_faction:
			continue
		var al :Array = alliances[f].keys()
		s += "[color=%s][b]%s[/b][/color]\n" % [FACTION_COLORS[f].to_html(false), f]
		s += "recursos:%d | território:%d | humor:%.2f | decisão:%s\nalianças:%s\n" % [int(factions[f]["resources"]), int(factions[f]["territory"]), float(factions[f]["mood"]), factions[f]["last_decision"], str(al)]
		s += "membros: "
		var members: Array[String] = []
		for i in range(agents.size()):
			if agents[i]["faction"] == f:
				members.append("%s(%s)" % [agents[i]["name"], agents[i]["role"]])
		s += ", ".join(members) + "\n\n"
	ui["stats"].text = s

func _culture_bar(v: float) -> String:
	var filled := int(round(v * 10.0))
	var bar := ""
	for i in range(10):
		#bar += "█" if i < filled else "░"
		bar += "#" if i < filled else "·"
	return bar

func _refresh_culture_panel() -> void:
	var selected_faction := _selected_faction_filter()
	var s := "[b]Dimensões Culturais de Hofstede[/b]\n"
	s += "Estado: [b]%s[/b]\n" % ["ligado" if hofstede_enabled else "desligado"]
	if selected_faction != "":
		s += "[i]Mostrando apenas a cultura da facção de %s: %s[/i]\n\n" % [agents[selected_agent]["name"], selected_faction]
	else:
		s += "[i]Sem NPC selecionado: mostrando todas as facções.[/i]\n\n"
	for f in factions.keys():
		if selected_faction != "" and f != selected_faction:
			continue
		s += "[color=%s][b]%s[/b][/color]\n" % [FACTION_COLORS[f].to_html(false), f]
		for dim in HOFSTEDE_DIMENSIONS:
			var val := float(factions[f]["culture"][dim])
			#s += "%s %-23s %.2f %s\n" % [dim, HOFSTEDE_LABELS[dim], val, _culture_bar(val)]
			s += "%s %-13s %.2f %s\n" % [dim, HOFSTEDE_LABELS[dim], val, _culture_bar(val)]
		s += "\n"
	ui["culture"].text = s

func _refresh_selected_panel() -> void:
	var sel := "[b]NPC selecionado[/b]\n"
	if selected_agent >= 0:
		var a: Dictionary = agents[selected_agent]
		sel += "%s — %s / %s\nRep: %.2f  Emoção: %.2f  Energia: %.2f\nEstado: %s\nÚltimo: %s\n\n[b]Confiança em outros[/b]\n" % [a["name"], a["role"], a["faction"], float(a["reputation"]), float(a["emotion"]), float(a["energy"]), "ISOLADO" if a["isolated"] else "ativo", a["last"]]
		var rels := []
		for j in trust[selected_agent].keys():
			rels.append([j, float(trust[selected_agent][j])])
		rels.sort_custom(func(x, y) -> bool: return x[1] > y[1])
		var shown := 0
		for pair in rels:
			if shown >= 8:
				break
			sel += "%s (%s): %.2f\n" % [agents[pair[0]]["name"], agents[pair[0]]["faction"], pair[1]]
			shown += 1
	else:
		sel += "Clique em um NPC no mapa.\n\nAo selecionar:\n- Status filtra a facção do NPC\n- Cultura filtra a facção do NPC\n- Log mostra só eventos do NPC\n\nClique novamente no mesmo NPC para limpar o filtro.\n"
	ui["selected"].text = sel

func _refresh_log_panel() -> void:
	var entries: Array[Dictionary] = []
	for e in event_log:
		if selected_agent < 0 or selected_agent in e["agents"]:
			entries.append(e)
	var title := "[b]Eventos[/b]"
	if selected_agent >= 0:
		title += " — filtrado por %s" % agents[selected_agent]["name"]
	var text := title + "\n"
	var start := maxi(0, entries.size() - 18)
	for idx in range(start, entries.size()):
		var e: Dictionary = entries[idx]
		text += "Dia %d: %s\n" % [int(e["day"]), String(e["msg"])]
	if entries.is_empty():
		text += "Nenhum evento para o filtro atual ainda.\n"
	ui["log"].text = text

func _update_relations() -> void:
	for c in relation_layer.get_children():
		c.queue_free()
	for item in action_lines:
		var line := Line2D.new()
		line.width = 5.0
		line.points = PackedVector2Array([item[0], item[1]])
		var action: String = item[2]
		line.default_color = Color.WHITE
		if action in ["help", "trade", "mediate"]:
			line.default_color = Color(0.2, 1.0, 0.35, 0.72)
		elif action in ["steal", "sanction"]:
			line.default_color = Color(1.0, 0.15, 0.1, 0.72)
		relation_layer.add_child(line)
	if selected_agent < 0:
		return
	for j in trust[selected_agent].keys():
		var t: float = float(trust[selected_agent][j])
		if t < 0.30 or t > 0.64:
			var line2 := Line2D.new()
			line2.width = 2.5
			line2.points = PackedVector2Array([agents[selected_agent]["pos"], agents[j]["pos"]])
			line2.default_color = Color(0.1, 1.0, 0.3, 0.45) if t > 0.64 else Color(1.0, 0.15, 0.1, 0.50)
			relation_layer.add_child(line2)

func _spawn_bubble(i: int, text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.modulate = color
	label.position = agents[i]["pos"] + Vector2(-20, -50)
	label.add_theme_font_size_override("font_size", 16)
	bubble_layer.add_child(label)
	bubbles.append({"node": label, "life": 1.25})

func _update_bubbles(delta: float) -> void:
	for k in range(bubbles.size() - 1, -1, -1):
		var b: Dictionary = bubbles[k]
		b["life"] = float(b["life"]) - delta
		var node: Label = b["node"]
		node.position.y -= 22.0 * delta
		node.modulate.a = clampf(float(b["life"]), 0.0, 1.0)
		if float(b["life"]) <= 0.0:
			node.queue_free()
			bubbles.remove_at(k)

func _log(msg: String, agent_ids: Array = [], category: String = "general") -> void:
	var normalized: Array[int] = []
	for x in agent_ids:
		var ix := int(x)
		if ix >= 0 and ix < agents.size() and ix not in normalized:
			normalized.append(ix)
	event_log.append({"day": current_day, "msg": msg, "agents": normalized, "category": category})
	if event_log.size() > 160:
		event_log.pop_front()
