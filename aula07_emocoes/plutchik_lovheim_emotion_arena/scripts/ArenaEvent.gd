extends Node2D

@export var event_type := "threat"
@export var label_text := "EVENTO"
@export var radius := 115.0
var pulse := 0.0

func _process(delta: float) -> void:
    pulse += delta
    for n in get_tree().get_nodes_in_group("affective_npc"):
        var d := global_position.distance_to(n.global_position)
        if d < radius:
            var intensity := (1.0 - d / radius) * delta * 0.95
            n.receive_event(event_type, intensity, global_position)
    queue_redraw()

func _draw() -> void:
    var c := Color(1,1,1)
    if event_type == "threat": c = Color(1,0.25,0.12)
    if event_type == "reward": c = Color(0.2,1,0.45)
    var r := radius + sin(pulse * 4.0) * 5.0
    draw_circle(Vector2.ZERO, 22, c)
    draw_arc(Vector2.ZERO, r, 0, TAU, 64, Color(c.r,c.g,c.b,0.35), 3)
    draw_string(ThemeDB.fallback_font, Vector2(-50, -34), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
