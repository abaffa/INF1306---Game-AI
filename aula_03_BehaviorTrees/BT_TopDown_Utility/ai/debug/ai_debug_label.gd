extends Label

@export var controller_path: NodePath
@export var max_lines := 12

func _process(_dt):
	var c := get_node_or_null(controller_path)
	if c == null: return
	var bb := c.bb as Blackboard2D
	if bb == null: return

	var lines: Array[String] = []
	lines.append("%s" % bb.debug_state)
	lines.append("seeing=%s  mem=%s  suspicion=%.2f" % [str(bb.seeing_now), str(bb.has_last_seen), float(bb.suspicion)])

	var keys := bb.debug_score.keys()
	keys.sort()

	for k in keys:
		lines.append("%s: %.3f" % [str(k), float(bb.debug_score[k])])

	while lines.size() > max_lines:
		lines.pop_back()

	text = "\n".join(lines)
