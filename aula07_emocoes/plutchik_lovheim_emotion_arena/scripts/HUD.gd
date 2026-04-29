extends CanvasLayer

var label: Label

func _ready() -> void:
    label = Label.new()
    label.position = Vector2(20, 18)
    label.size = Vector2(520, 680)
    label.add_theme_font_size_override("font_size", 17)
    add_child(label)

func _process(_delta: float) -> void:
    var txt := "EMOTION ARENA — Plutchik/Lövheim simplificado\n"
    txt += "Eventos: ameaça aumenta medo/raiva; recompensa aumenta alegria/confiança.\n"
    txt += "Personalidade muda o baseline e os limiares de decisão.\n\n"
    for n in get_tree().get_nodes_in_group("affective_npc"):
        txt += "%s\n" % n.npc_name
        txt += "  Estado: %s | Emoção dominante: %s | Humor: %.2f\n" % [n.state, n.dominant_emotion(), n.mood]
        txt += "  medo %.2f | raiva %.2f | alegria %.2f | confiança %.2f\n" % [n.emotions["fear"], n.emotions["anger"], n.emotions["joy"], n.emotions["trust"]]
        txt += "  personalidade: agressão %.2f | cautela %.2f | curiosidade %.2f\n\n" % [n.personality_aggression, n.personality_caution, n.personality_curiosity]
    txt += "Controles:\n"
    txt += "  T: evento de ameaça no centro\n"
    txt += "  R: recompensa no centro\n"
    txt += "  D: dano emocional nos dois NPCs\n"
    txt += "  Espaço: reposiciona NPCs\n"
    label.text = txt
