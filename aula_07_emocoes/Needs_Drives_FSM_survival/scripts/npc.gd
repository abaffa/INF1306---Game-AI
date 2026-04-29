extends Node2D
class_name NPC

var food_spots: Array[Node2D] = []
var beds: Array[Node2D] = []
var social_spots: Array[Node2D] = []
var threat: Node2D
var target: Node2D

var hunger := 0.35
var energy := 0.80
var safety := 0.90
var social := 0.65

var drive_hunger := 0.0
var drive_energy := 0.0
var drive_safety := 0.0
var drive_social := 0.0
var dominant_drive := "None"

var state := "IDLE"
var action_label := "Observando"
var speed := 125.0
var flee_speed := 205.0
var interact_timer := 0.0

func _process(delta: float) -> void:
	_update_needs(delta)
	_update_drives()
	_choose_state()
	_execute_state(delta)
	queue_redraw()

func _update_needs(delta: float) -> void:
	hunger = clamp(hunger + 0.030 * delta, 0.0, 1.0)
	energy = clamp(energy - 0.018 * delta, 0.0, 1.0)
	social = clamp(social - 0.012 * delta, 0.0, 1.0)
	if threat:
		var d := position.distance_to(threat.position)
		var risk :float = clamp(1.0 - d / 260.0, 0.0, 1.0)
		safety = clamp(1.0 - risk, 0.0, 1.0)

func _sigmoid(x: float, k := 12.0, theta := 0.55) -> float:
	return 1.0 / (1.0 + exp(-k * (x - theta)))

func _update_drives() -> void:
	drive_hunger = _sigmoid(hunger, 10.0, 0.58)
	drive_energy = _sigmoid(1.0 - energy, 10.0, 0.55)
	drive_safety = _sigmoid(1.0 - safety, 14.0, 0.35)
	drive_social = _sigmoid(1.0 - social, 9.0, 0.60)

func _choose_state() -> void:
	var drives := {"SAFETY": drive_safety, "HUNGER": drive_hunger, "ENERGY": drive_energy, "SOCIAL": drive_social}
	dominant_drive = "SAFETY"
	var max_v: float = drives[dominant_drive]
	for k in drives.keys():
		if drives[k] > max_v:
			max_v = drives[k]
			dominant_drive = k
	if drive_safety > 0.55:
		state = "FLEE"
	elif max_v < 0.35:
		state = "IDLE"
	else:
		match dominant_drive:
			"HUNGER": state = "SEEK_FOOD"
			"ENERGY": state = "SLEEP"
			"SOCIAL": state = "SOCIALIZE"
			_: state = "IDLE"

func _execute_state(delta: float) -> void:
	match state:
		"FLEE":
			action_label = "Fugindo da ameaça"
			_flee(delta)
		"SEEK_FOOD":
			action_label = "Buscando comida"
			target = _nearest(food_spots)
			_go_to_and_interact(delta, target, "FOOD")
		"SLEEP":
			action_label = "Procurando descanso"
			target = _nearest(beds)
			_go_to_and_interact(delta, target, "SLEEP")
		"SOCIALIZE":
			action_label = "Procurando interação social"
			target = _nearest(social_spots)
			_go_to_and_interact(delta, target, "SOCIAL")
		_:
			action_label = "Patrulhando / esperando"
			_wander(delta)

func _nearest(list: Array[Node2D]) -> Node2D:
	if list.is_empty(): return null
	var best := list[0]
	var best_d := position.distance_squared_to(best.position)
	for n in list:
		var d := position.distance_squared_to(n.position)
		if d < best_d:
			best = n
			best_d = d
	return best

func _go_to_and_interact(delta: float, node: Node2D, effect_kind: String) -> void:
	if node == null: return
	var d := position.distance_to(node.position)
	if d > 45.0:
		interact_timer = 0.0
		_move_towards(node.position, speed, delta)
	else:
		interact_timer += delta
		action_label += " — interagindo"
		if interact_timer > 1.0:
			_apply_effect(effect_kind)
			interact_timer = 0.0

func _apply_effect(effect_kind: String) -> void:
	match effect_kind:
		"FOOD": hunger = clamp(hunger - 0.55, 0.0, 1.0)
		"SLEEP": energy = clamp(energy + 0.60, 0.0, 1.0)
		"SOCIAL": social = clamp(social + 0.55, 0.0, 1.0)

func _flee(delta: float) -> void:
	if threat == null: return
	var away := (position - threat.position).normalized()
	var destination := position + away * 260.0
	destination.x = clamp(destination.x, 55.0, 1225.0)
	destination.y = clamp(destination.y, 55.0, 665.0)
	_move_towards(destination, flee_speed, delta)

func _wander(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var dir := Vector2(cos(t * 0.65), sin(t * 0.43)).normalized()
	position += dir * 35.0 * delta
	position.x = clamp(position.x, 45.0, 1235.0)
	position.y = clamp(position.y, 45.0, 675.0)

func _move_towards(dest: Vector2, spd: float, delta: float) -> void:
	var v := dest - position
	if v.length() > 1.0:
		position += v.normalized() * spd * delta
	position.x = clamp(position.x, 45.0, 1235.0)
	position.y = clamp(position.y, 45.0, 675.0)

func _draw() -> void:
	var body_color := Color(0.95, 0.85, 0.45)
	match state:
		"FLEE": body_color = Color(0.45, 0.75, 1.0)
		"SEEK_FOOD": body_color = Color(0.55, 0.95, 0.45)
		"SLEEP": body_color = Color(0.55, 0.45, 0.95)
		"SOCIALIZE": body_color = Color(1.0, 0.75, 0.35)
		_: body_color = Color(0.95, 0.85, 0.45)
	draw_circle(Vector2.ZERO, 24, body_color)
	draw_circle(Vector2.ZERO, 27, Color(1,1,1,0.18))
	draw_circle(Vector2(-8,-6), 3.5, Color.BLACK)
	draw_circle(Vector2(8,-6), 3.5, Color.BLACK)
	if state == "FLEE":
		draw_line(Vector2(-11,10), Vector2(11,4), Color.BLACK, 3)
	elif state == "SOCIALIZE":
		draw_arc(Vector2(0,2), 12, 0.15, 2.95, 20, Color.BLACK, 3)
	else:
		draw_line(Vector2(-10,8), Vector2(10,8), Color.BLACK, 2)
	_draw_bar(Vector2(-32,-48), hunger, Color(0.3,0.9,0.3))
	_draw_bar(Vector2(-32,-40), energy, Color(0.3,0.55,1.0))
	_draw_bar(Vector2(-32,-32), safety, Color(1.0,0.25,0.25))
	_draw_bar(Vector2(-32,-24), social, Color(1.0,0.75,0.2))

func _draw_bar(pos: Vector2, value: float, color: Color) -> void:
	draw_rect(Rect2(pos, Vector2(64,5)), Color(0,0,0,0.35))
	draw_rect(Rect2(pos, Vector2(64 * clamp(value,0,1),5)), color)
