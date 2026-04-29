class_name Blackboard2D
extends Node2D

@export var target: Node2D
@export var last_seen_pos: Vector2 = Vector2.ZERO
@export var has_last_seen: bool = false

@export_range(0.0, 1.0, 0.01) var threat: float = 0.0
@export_range(0.0, 1.0, 0.01) var stamina: float = 1.0
@export_range(0.0, 1.0, 0.01) var anger: float = 0.0

@export var debug_state: String = ""
@export var debug_score: Dictionary = {}
