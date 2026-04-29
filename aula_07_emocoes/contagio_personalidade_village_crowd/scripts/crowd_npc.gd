extends Node2D
class_name CrowdNPC

const WORLD_RECT := Rect2(Vector2(40, 80), Vector2(1200, 580))
const MAX_SPEED := 95.0
const NEIGHBOR_RADIUS := 145.0
const SEPARATION_RADIUS := 32.0

var npc_id: int = 0
var velocity: Vector2 = Vector2.ZERO
var target: Vector2 = Vector2.ZERO
var state: String = "WANDER"
var personality := {
	"aggression": 0.3,
	"sociability": 0.5,
	"calmness": 0.5,
	"extraversion": 0.5
}
var emotions := {
	"fear": 0.15,
	"anger": 0.10,
	"joy": 0.25,
	"trust": 0.30
}
var mood := 0.25
var rng := RandomNumberGenerator.new()

func setup(id_value: int, start_position: Vector2, archetype: String) -> void:
	npc_id = id_value
	position = start_position
	rng.seed = int(Time.get_unix_time_from_system()) + id_value * 971
	target = random_point()
	match archetype:
		"aggressive":
			personality = {"aggression": 0.85, "sociability": 0.35, "calmness": 0.25, "extraversion": 0.45}
			emotions["anger"] = 0.32
		"social":
			personality = {"aggression": 0.20, "sociability": 0.90, "calmness": 0.55, "extraversion": 0.85}
			emotions["joy"] = 0.45
			emotions["trust"] = 0.55
		"cautious":
			personality = {"aggression": 0.15, "sociability": 0.45, "calmness": 0.20, "extraversion": 0.30}
			emotions["fear"] = 0.35
		_:
			personality = {"aggression": 0.35, "sociability": 0.55, "calmness": 0.55, "extraversion": 0.50}
	queue_redraw()

func random_point() -> Vector2:
	return Vector2(rng.randf_range(WORLD_RECT.position.x, WORLD_RECT.end.x), rng.randf_range(WORLD_RECT.position.y, WORLD_RECT.end.y))

func stimulate(kind: String, amount: float) -> void:
	if emotions.has(kind):
		emotions[kind] = clamp(emotions[kind] + amount, 0.0, 1.0)

func dominant_emotion() -> String:
	var best := "joy"
	var value := -1.0
	for k in emotions.keys():
		if emotions[k] > value:
			best = k
			value = emotions[k]
	return best

func update_agent(delta: float, all_agents: Array, events: Dictionary, group_mood: Dictionary) -> void:
	_apply_event_stimuli(delta, events)
	_apply_contagion(delta, all_agents)
	_apply_group_climate(delta, group_mood)
	_apply_decay(delta)
	_select_state(events)
	_move(delta, all_agents, events)
	queue_redraw()

func _apply_event_stimuli(delta: float, events: Dictionary) -> void:
	if events.get("monster_active", false):
		var d := position.distance_to(events["monster_pos"])
		var intensity: float = clamp(1.0 - d / 420.0, 0.0, 1.0)
		emotions["fear"] = clamp(emotions["fear"] + delta * intensity * (1.15 - personality["calmness"]), 0.0, 1.0)
		emotions["anger"] = clamp(emotions["anger"] + delta * intensity * personality["aggression"] * 0.65, 0.0, 1.0)
	if events.get("fire_active", false):
		var fd := position.distance_to(events["fire_pos"])
		var fire_i: float = clamp(1.0 - fd / 350.0, 0.0, 1.0)
		emotions["fear"] = clamp(emotions["fear"] + delta * fire_i * 1.25, 0.0, 1.0)
		emotions["joy"] = clamp(emotions["joy"] - delta * fire_i * 0.35, 0.0, 1.0)
	if events.get("festival_active", false):
		var jd := position.distance_to(events["festival_pos"])
		var joy_i: float = clamp(1.0 - jd / 520.0, 0.0, 1.0)
		emotions["joy"] = clamp(emotions["joy"] + delta * joy_i * (0.6 + personality["extraversion"]), 0.0, 1.0)
		emotions["trust"] = clamp(emotions["trust"] + delta * joy_i * personality["sociability"] * 0.6, 0.0, 1.0)

func _apply_contagion(delta: float, all_agents: Array) -> void:
	var count := 0
	var avg := {"fear": 0.0, "anger": 0.0, "joy": 0.0, "trust": 0.0}
	for other in all_agents:
		if other == self:
			continue
		var d := position.distance_to(other.position)
		if d < NEIGHBOR_RADIUS:
			var w := 1.0 - d / NEIGHBOR_RADIUS
			for k in avg.keys():
				avg[k] += other.emotions[k] * w
			count += 1
	if count > 0:
		var contagion_rate :float = 0.55 + personality["sociability"] * 0.35
		for k in avg.keys():
			avg[k] /= float(count)
			emotions[k] = clamp(emotions[k] + delta * contagion_rate * (avg[k] - emotions[k]), 0.0, 1.0)

func _apply_group_climate(delta: float, group_mood: Dictionary) -> void:
	for k in emotions.keys():
		emotions[k] = clamp(emotions[k] + delta * 0.08 * (group_mood[k] - emotions[k]), 0.0, 1.0)

func _apply_decay(delta: float) -> void:
	var baseline := {
		"fear": 0.10 + (1.0 - personality["calmness"]) * 0.12,
		"anger": 0.08 + personality["aggression"] * 0.12,
		"joy": 0.22 + personality["extraversion"] * 0.14,
		"trust": 0.22 + personality["sociability"] * 0.20
	}
	for k in emotions.keys():
		emotions[k] = lerp(emotions[k], baseline[k], delta * 0.10)
	mood = lerp(mood, emotions["joy"] + emotions["trust"] - emotions["fear"] - emotions["anger"], delta * 0.15)

func _select_state(events: Dictionary) -> void:
	var dom := dominant_emotion()
	if emotions["fear"] > 0.62:
		state = "FLEE"
	elif emotions["anger"] > 0.70 and events.get("monster_active", false) and personality["aggression"] > 0.55:
		state = "CONFRONT"
	elif emotions["joy"] > 0.55 or emotions["trust"] > 0.60:
		state = "SOCIALIZE"
	elif dom == "anger":
		state = "PATROL"
	else:
		state = "WANDER"

func _move(delta: float, all_agents: Array, events: Dictionary) -> void:
	var desired := Vector2.ZERO
	match state:
		"FLEE":
			var danger := Vector2.ZERO
			if events.get("monster_active", false):
				danger += position - events["monster_pos"]
			if events.get("fire_active", false):
				danger += position - events["fire_pos"]
			if danger.length() < 0.01:
				danger = position - Vector2(640, 360)
			desired = danger.normalized() * MAX_SPEED * 1.45
		"CONFRONT":
			desired = (events["monster_pos"] - position).normalized() * MAX_SPEED * 0.95
		"SOCIALIZE":
			var social_target := _nearest_friendly(all_agents)
			if events.get("festival_active", false):
				social_target = events["festival_pos"]
			desired = (social_target - position).normalized() * MAX_SPEED * 0.75
		"PATROL":
			if position.distance_to(target) < 30.0:
				target = random_point()
			desired = (target - position).normalized() * MAX_SPEED * 0.75
		_:
			if position.distance_to(target) < 35.0:
				target = random_point()
			desired = (target - position).normalized() * MAX_SPEED * 0.55

	desired += _separation(all_agents) * 95.0
	velocity = velocity.lerp(desired, clamp(delta * 4.0, 0.0, 1.0))
	if velocity.length() > MAX_SPEED * 1.55:
		velocity = velocity.normalized() * MAX_SPEED * 1.55
	position += velocity * delta
	position.x = clamp(position.x, WORLD_RECT.position.x, WORLD_RECT.end.x)
	position.y = clamp(position.y, WORLD_RECT.position.y, WORLD_RECT.end.y)

func _nearest_friendly(all_agents: Array) -> Vector2:
	var best_pos := Vector2(640, 360)
	var best_d := INF
	for other in all_agents:
		if other == self:
			continue
		var d := position.distance_to(other.position)
		if d < best_d:
			best_d = d
			best_pos = other.position
	return best_pos

func _separation(all_agents: Array) -> Vector2:
	var force := Vector2.ZERO
	for other in all_agents:
		if other == self:
			continue
		var d := position.distance_to(other.position)
		if d > 0.01 and d < SEPARATION_RADIUS:
			force += (position - other.position).normalized() * (1.0 - d / SEPARATION_RADIUS)
	return force

func _draw() -> void:
	var col := Color(0.9, 0.9, 0.9)
	match dominant_emotion():
		"fear": col = Color(0.35, 0.55, 1.0)
		"anger": col = Color(1.0, 0.22, 0.18)
		"joy": col = Color(1.0, 0.82, 0.22)
		"trust": col = Color(0.25, 0.85, 0.45)
	draw_circle(Vector2.ZERO, 12.0, col)
	draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.20))
	draw_line(Vector2.ZERO, velocity.normalized() * 18.0, Color.WHITE, 2.0)
	var label_color := Color.BLACK if dominant_emotion() == "joy" else Color.WHITE
	# Minimal face: eyes + emotional mouth
	draw_circle(Vector2(-4, -3), 1.5, label_color)
	draw_circle(Vector2(4, -3), 1.5, label_color)
	if state == "FLEE":
		draw_line(Vector2(-5, 5), Vector2(5, 5), label_color, 2.0)
	elif state == "SOCIALIZE":
		draw_arc(Vector2(0, 2), 6, 0.2, PI - 0.2, 12, label_color, 2.0)
	else:
		draw_line(Vector2(-4, 5), Vector2(4, 5), label_color, 2.0)
