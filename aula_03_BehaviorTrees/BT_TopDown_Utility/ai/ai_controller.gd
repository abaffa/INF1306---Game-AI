class_name AIController
extends Node

@export var root: BTNode
@export var bb: Blackboard2D

func _ready():
	if bb == null:
		bb = Blackboard2D.new()

func _physics_process(dt):
	if bb:
		bb.now_time += dt

		# decay suspicion if not seeing; rise if seeing
		if bb.seeing_now:
			bb.suspicion = clamp(bb.suspicion + bb.suspicion_rise_per_sec * dt, 0.0, 1.0)
		else:
			# exponential decay using half-life
			var k :float = log(2.0) / max(0.001, bb.suspicion_half_life)
			bb.suspicion = clamp(bb.suspicion * exp(-k * dt), 0.0, 1.0)

		# expire perception memory
		if bb.has_last_seen and (bb.now_time - bb.last_seen_time) > bb.memory_seconds:
			bb.has_last_seen = false

	if root:
		root.tick(get_parent(), bb, dt)
