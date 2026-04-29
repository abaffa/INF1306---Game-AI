extends Node2D

@onready var npc_a: AffectiveNPC = $Arena/NPC_A
@onready var npc_b: AffectiveNPC = $Arena/NPC_B
@onready var food: Node2D = $Arena/Food
@onready var threat: Node2D = $Arena/Threat

var flash_text := ""
var flash_timer := 0.0

func _ready() -> void:
    randomize()
    queue_redraw()

func _process(delta: float) -> void:
    flash_timer = max(0.0, flash_timer - delta)
    queue_redraw()

func _input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_T:
                _broadcast_event("threat", 0.55, Vector2(640, 360), "Ameaça súbita!")
            KEY_R:
                _broadcast_event("reward", 0.55, Vector2(640, 360), "Recompensa encontrada!")
            KEY_D:
                _broadcast_event("damage", 0.45, Vector2(640, 360), "Dano/Frustração!")
            KEY_SPACE:
                npc_a.global_position = Vector2(360, 360)
                npc_b.global_position = Vector2(900, 360)
                npc_a.target_position = npc_a.global_position
                npc_b.target_position = npc_b.global_position
                _show_flash("NPCs reposicionados")

func _broadcast_event(kind: String, intensity: float, pos: Vector2, text: String) -> void:
    for n in get_tree().get_nodes_in_group("affective_npc"):
        n.receive_event(kind, intensity, pos)
    _show_flash(text)

func _show_flash(text: String) -> void:
    flash_text = text
    flash_timer = 1.3

func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color(0.08, 0.09, 0.12), true)
    draw_rect(Rect2(Vector2(80,80), Vector2(1120,560)), Color(0.14,0.16,0.20), true)
    draw_rect(Rect2(Vector2(80,80), Vector2(1120,560)), Color(0.55,0.55,0.62), false, 4)

    # obstáculo central / zona neutra
    draw_circle(Vector2(640,360), 55, Color(0.23,0.23,0.26))
    draw_arc(Vector2(640,360), 57, 0, TAU, 64, Color(0.65,0.65,0.70), 3)
    draw_string(ThemeDB.fallback_font, Vector2(575, 365), "zona neutra", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.9,0.9,0.9))

    # setas conceituais
    draw_line(Vector2(640, 575), Vector2(640, 445), Color(1,0.25,0.12,0.45), 3)
    draw_line(Vector2(640, 145), Vector2(640, 275), Color(0.2,1,0.45,0.45), 3)

    if flash_timer > 0.0:
        draw_string(ThemeDB.fallback_font, Vector2(520, 48), flash_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1,1,1))
