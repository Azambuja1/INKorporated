class_name State
extends Node3D

var enemy: Enemy
@onready var player: Player = get_tree().get_first_node_in_group("Player")

@export var idle_state: State
@export var chase_state: State

func enter() -> void: pass
func exit() -> void: pass
func process_physics(delta: float) -> State: return null
func process_frame(delta: float) -> State: return null
func process_input(event: InputEvent) -> State: return null
