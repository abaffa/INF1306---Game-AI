extends CharacterBody2D

@export var bullet_scene: PackedScene
@export var aim_dir: Vector2 = Vector2.RIGHT
@export var thread_distance:float= 900.0 #260.0
# tiny "internal" signals to feed the utility
var _t := 0.0

func _ready():
	# optional: make the NPC look for a player automatically in BB via BT leaf
	pass

func set_aim_dir(d: Vector2) -> void:
	if d.length() > 0.001:
		aim_dir = d.normalized()

func do_attack(target: Node2D) -> void:
	# You can replace this with animation / sound etc.
	if bullet_scene == null:
		return
	# This method is kept for compatibility if you want to call BTAttack instead.
	# Here we spawn a bullet forward.
	var dir := (target.global_position - global_position)
	if dir.length() < 0.001:
		dir = aim_dir
	else:
		dir = dir.normalized()

	var b := bullet_scene.instantiate()
	b.global_position = global_position + dir * 18.0
	if b.has_method("setup"):
		b.call("setup", dir, 420.0, self)
	get_tree().current_scene.add_child(b)

func _physics_process(dt):
	# update fake "emotion/need" signals (demo)
	_t += dt
	var controller := get_node_or_null("AIController")
	if controller and controller.bb:
		var bb = controller.bb
		# anger slowly increases while target exists
		if bb.target:
			bb.anger = clamp(bb.anger + dt * 0.08, 0.0, 1.0)
		else:
			bb.anger = clamp(bb.anger - dt * 0.10, 0.0, 1.0)

		# stamina oscillates a bit just to show effect
		bb.stamina = clamp(0.65 + 0.35 * sin(_t * 0.7), 0.0, 1.0)
		# threat rises when close to player (demo for Flee)
		if bb.target:
			var d := global_position.distance_to(bb.target.global_position)
			bb.threat = clamp(1.0 - (d / thread_distance), 0.0, 1.0)
		else:
			bb.threat = 0.0
