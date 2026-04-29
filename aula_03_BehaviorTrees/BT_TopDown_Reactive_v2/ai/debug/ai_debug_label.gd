extends Label

@export var controller_path: NodePath
@export var max_lines := 10

func _process(_dt):
	var c := get_node_or_null(controller_path)
	if c == null: return
	var bb := c.bb as Blackboard2D
	if bb == null: return

	var lines: Array[String] = []
	lines.append(bb.debug_state)

	var keys := bb.debug_score.keys()
	keys.sort()

	for k in keys:
		lines.append("%s: %.3f" % [str(k), float(bb.debug_score[k])])

	while lines.size() > max_lines:
		lines.pop_back()

	text = "\n".join(lines)
