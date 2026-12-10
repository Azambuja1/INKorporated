class_name State
extends Node3D

var enemy: Enemy
@onready var player: Player = get_tree().get_first_node_in_group("Player")

@export var idle_state: State
@export var chase_state: State
@export var attack_state : State

var idle_anim : String = "idle"
var chase_anim : String = "chase"
var attack_anim : String = "attack"

func enter() -> void: pass
func exit() -> void: pass
func process_physics(_delta: float) -> State: return null
func process_frame(_delta: float) -> State: return null
func process_input(_event: InputEvent) -> State: return null
