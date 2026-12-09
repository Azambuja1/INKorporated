class_name StateMachine
extends Node3D

@export var starting_state: State
var current_state: State

func init(parent: Enemy) -> void:
	for child in get_children():
		if child is State:
			child.enemy = parent
	if starting_state:
		change_state(starting_state)

func process_physics(delta: float) -> void:
	if not current_state: return
	var new_state: State = current_state.process_physics(delta)
	if new_state:
		change_state(new_state)

func process_frame(delta: float) -> void:
	if not current_state: return
	var new_state: State = current_state.process_frame(delta)
	if new_state:
		change_state(new_state)

func process_input(event: InputEvent) -> void:
	if not current_state: return
	var new_state: State = current_state.process_input(event)
	if new_state:
		change_state(new_state)

func change_state(new_state: State) -> void:
	if current_state:
		current_state.exit()
	current_state = new_state
	current_state.enter()
