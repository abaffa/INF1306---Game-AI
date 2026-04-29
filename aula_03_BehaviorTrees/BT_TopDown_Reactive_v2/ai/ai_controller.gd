class_name AIController
extends Node

@export var root: BTNode
@export var bb: Blackboard2D

func _ready():
	if bb == null:
		bb = Blackboard2D.new()

func _physics_process(dt):
	if root:
		root.tick(get_parent(), bb, dt)
