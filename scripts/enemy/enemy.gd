class_name Enemy
extends CharacterBody3D

@onready var state_machine: StateMachine = $StateMachine
@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var sprite: Sprite3D = $Sprite3D

func _ready() -> void:
	state_machine.init(self)

func _process(delta: float) -> void:
	state_machine.process_frame(delta)

func _input(event : InputEvent) -> void:
	state_machine.process_input(event)

func _physics_process(delta: float) -> void:
	state_machine.process_physics(delta)
	
	
	
	
	move_and_slide()
