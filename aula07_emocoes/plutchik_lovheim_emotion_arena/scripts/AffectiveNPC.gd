extends CharacterBody2D
class_name AffectiveNPC

@export var npc_name := "NPC"
@export var personality_aggression := 0.5
@export var personality_caution := 0.5
@export var personality_curiosity := 0.5
@export var base_color: Color = Color.WHITE

var emotions := {
	"fear": 0.10,
	"anger": 0.10,
	"joy": 0.15,
	"trust": 0.20
}

var mood := 0.0
var state := "IDLE"
var target_position := Vector2.ZERO
var speed := 110.0
var arena_rect := Rect2(Vector2(80, 80), Vector2(1120, 560))
var rng := RandomNumberGenerator.new()
var event_memory := "nenhum"
var last_event_time := 0.0
var decision_timer := 0.0

func _ready() -> void:
	rng.randomize()
	target_position = _random_point()
	add_to_group("affective_npc")

func receive_event(kind: String, intensity: float, source_pos: Vector2) -> void:
	event_memory = kind
	last_event_time = 2.0
	if kind == "threat":
		emotions["fear"] = clamp(emotions["fear"] + intensity * (0.55 + personality_caution), 0.0, 1.0)
		emotions["anger"] = clamp(emotions["anger"] + intensity * personality_aggression * 0.75, 0.0, 1.0)
		emotions["trust"] = clamp(emotions["trust"] - intensity * 0.25, 0.0, 1.0)
		target_position = global_position + (global_position - source_pos).normalized() * 280.0
	elif kind == "damage":
		emotions["anger"] = clamp(emotions["anger"] + intensity * (0.45 + personality_aggression), 0.0, 1.0)
		emotions["fear"] = clamp(emotions["fear"] + intensity * personality_caution * 0.70, 0.0, 1.0)
		emotions["joy"] = clamp(emotions["joy"] - intensity * 0.35, 0.0, 1.0)
	elif kind == "reward":
		emotions["joy"] = clamp(emotions["joy"] + intensity * (0.50 + personality_curiosity), 0.0, 1.0)
		emotions["trust"] = clamp(emotions["trust"] + intensity * 0.45, 0.0, 1.0)
		emotions["fear"] = clamp(emotions["fear"] - intensity * 0.20, 0.0, 1.0)
		target_position = source_pos
	elif kind == "alone":
		emotions["fear"] = clamp(emotions["fear"] + intensity * 0.20, 0.0, 1.0)
		emotions["joy"] = clamp(emotions["joy"] - intensity * 0.15, 0.0, 1.0)

func _physics_process(delta: float) -> void:
	_update_emotions(delta)
	_decide(delta)
	_move(delta)
	queue_redraw()

func _update_emotions(delta: float) -> void:
	# Decaimento e retorno ao baseline. Personalidade altera o equilíbrio emocional.
	var baseline := {
		"fear": 0.08 + personality_caution * 0.12,
		"anger": 0.06 + personality_aggression * 0.12,
		"joy": 0.18 + personality_curiosity * 0.10,
		"trust": 0.20 + (1.0 - personality_caution) * 0.08
	}
	for k in emotions.keys():
		emotions[k] = lerp(emotions[k], baseline[k], delta * 0.18)
		emotions[k] = clamp(emotions[k], 0.0, 1.0)
	mood = lerp(mood, emotions["joy"] + emotions["trust"] - emotions["fear"] - emotions["anger"], delta * 0.08)
	last_event_time = max(0.0, last_event_time - delta)

func _decide(delta: float) -> void:
	decision_timer -= delta
	if decision_timer > 0.0:
		return
	decision_timer = 0.25

	var fear :float= emotions["fear"]
	var anger :float= emotions["anger"]
	var joy :float= emotions["joy"]
	var trust :float= emotions["trust"]

	if fear > 0.62 and fear > anger * (0.85 + personality_aggression * 0.4):
		state = "FLEE"
	elif anger > 0.58 and personality_aggression + anger > personality_caution + fear * 0.55:
		state = "ATTACK"
	elif joy > 0.55 or trust > 0.60:
		state = "APPROACH"
	else:
		state = "EXPLORE"

	if state == "EXPLORE" and global_position.distance_to(target_position) < 35.0:
		target_position = _random_point()

func _move(delta: float) -> void:
	var npcs := get_tree().get_nodes_in_group("affective_npc")
	var other: AffectiveNPC = null
	for n in npcs:
		if n != self:
			other = n
			break

	var desired := Vector2.ZERO
	if state == "FLEE":
		var away := Vector2.ZERO
		if other:
			away += global_position - other.global_position
		away += global_position - Vector2(640, 575)
		desired = away.normalized()
		speed = 185.0
	elif state == "ATTACK" and other:
		desired = (other.global_position - global_position).normalized()
		speed = 150.0
		if global_position.distance_to(other.global_position) < 58.0:
			other.receive_event("damage", 0.12, global_position)
	elif state == "APPROACH" and other:
		desired = (other.global_position - global_position).normalized()
		speed = 95.0
		if global_position.distance_to(other.global_position) < 80.0:
			emotions["trust"] = clamp(emotions["trust"] + delta * 0.10, 0, 1)
			emotions["joy"] = clamp(emotions["joy"] + delta * 0.05, 0, 1)
	else:
		desired = (target_position - global_position).normalized()
		speed = 115.0 + personality_curiosity * 35.0

	velocity = velocity.lerp(desired * speed, delta * 6.0)
	move_and_slide()
	global_position.x = clamp(global_position.x, arena_rect.position.x, arena_rect.end.x)
	global_position.y = clamp(global_position.y, arena_rect.position.y, arena_rect.end.y)

func dominant_emotion() -> String:
	var best := "fear"
	var best_v := -1.0
	for k in emotions.keys():
		if emotions[k] > best_v:
			best = k
			best_v = emotions[k]
	return best

func _random_point() -> Vector2:
	return Vector2(rng.randf_range(arena_rect.position.x, arena_rect.end.x), rng.randf_range(arena_rect.position.y, arena_rect.end.y))

func _draw() -> void:
	var e := dominant_emotion()
	var c := base_color
	if e == "fear":
		c = Color(0.35, 0.55, 1.0)
	elif e == "anger":
		c = Color(1.0, 0.20, 0.12)
	elif e == "joy":
		c = Color(1.0, 0.85, 0.18)
	elif e == "trust":
		c = Color(0.20, 0.95, 0.45)

	draw_circle(Vector2.ZERO, 26, c)
	draw_arc(Vector2.ZERO, 28, 0, TAU, 48, Color(0.08,0.08,0.08), 3)
	draw_circle(Vector2(-9, -7), 3.2, Color.BLACK)
	draw_circle(Vector2(9, -7), 3.2, Color.BLACK)

	if e == "joy" or e == "trust":
		draw_arc(Vector2(0, 2), 12, 0.15, PI - 0.15, 20, Color.BLACK, 3)
	elif e == "anger":
		draw_line(Vector2(-12, 10), Vector2(12, 5), Color.BLACK, 3)
		draw_line(Vector2(-13, -14), Vector2(-4, -10), Color.BLACK, 3)
		draw_line(Vector2(13, -14), Vector2(4, -10), Color.BLACK, 3)
	else:
		draw_line(Vector2(-11, 7), Vector2(11, 7), Color.BLACK, 3)

	draw_string(ThemeDB.fallback_font, Vector2(-42, -38), npc_name + " | " + state, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
