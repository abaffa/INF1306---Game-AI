class_name BTUtilitySelector
extends BTNode

@export var switch_margin := 0.08        # quão melhor precisa ser pra trocar
@export var min_lock_time := 0.15        # tempo mínimo preso no ramo atual (lock local)
@export var min_switch_interval := 0.35  # tempo mínimo entre trocas (anti ping-pong global)
@export var stickiness_bonus := 0.10     # bônus ao último ramo escolhido (histerese)

var _running_child: BTNode = null
var _last_child: BTNode = null

var _lock_t := 0.0
var _since_switch := 999.0

func reset(actor, bb) -> void:
	_running_child = null
	_last_child = null
	_lock_t = 0.0
	_since_switch = 999.0
	for c in get_children():
		if c is BTNode:
			c.reset(actor, bb)

func tick(actor, bb, dt) -> int:
	_lock_t = maxf(0.0, _lock_t - dt)
	_since_switch += dt

	# calcula melhor (com stickiness)
	var best_child: BTNode = null
	var best_score := -INF
	bb.debug_score.clear()

	# guardamos scores por referência (pra comparar com o "last" depois)
	var scores := {}

	for c in get_children():
		var child := c as BTNode
		if child == null: continue
		var score := 0.0
		if child.has_method("get_score"):
			score = float(child.call("get_score", actor, bb))

		# Stickiness: o último escolhido ganha um bônus
		if child == _last_child and score > 0:
			score += stickiness_bonus

		scores[child] = score
		bb.debug_score[child.name] = score

		if score > best_score:
			best_score = score
			best_child = child
			print(child.name)

	if best_child == null or best_score <= 0.0:
		if _running_child != null:
			_running_child.reset(actor, bb)
			_running_child = null
		bb.debug_state = "Utility -> none"
		return Status.FAILURE

	# candidato atual (preferimos o last se a troca for cedo demais)
	var chosen := best_child
	var chosen_score := best_score

	# Se temos um last e queremos trocar rápido demais, mantém last se ele ainda "serve"
	if _last_child != null and chosen != _last_child and _since_switch < min_switch_interval:
		var last_score := float(scores.get(_last_child, 0.0))
		if last_score > 0.0:
			chosen = _last_child
			chosen_score = last_score

	# Agora aplica sua regra de margin + lock (troca só se claramente melhor)
	var cur_score := -INF
	if _last_child != null:
		cur_score = float(scores.get(_last_child, -INF))

	var should_switch := false
	if _last_child == null:
		should_switch = true
	elif chosen != _last_child and _lock_t <= 0.0:
		should_switch = (chosen_score >= cur_score + switch_margin)

	# Executa troca
	if should_switch:
		_last_child = chosen
		_lock_t = min_lock_time
		_since_switch = 0.0

	# Executa o escolhido
	var active := _last_child
	bb.debug_state = "Utility -> %s (%.3f)" % [active.name, float(scores.get(active, chosen_score))]
	print(best_child.name)
	var res := active.tick(actor, bb, dt)
	if res == Status.RUNNING:
		_running_child = active
	return res

	'''
	# Se um ramo está rodando, continue com ele (histerese forte)
	if _running_child != null:
		bb.debug_state = "Utility -> %s (running)" % _running_child.name
		var res := _running_child.tick(actor, bb, dt)
		if res != Status.RUNNING:
			_running_child = null
		return res
	'''
