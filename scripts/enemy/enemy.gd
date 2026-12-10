
class_name Enemy
extends CharacterBody3D

@export_range(1.0, 50.0, 0.5) var flash_hearing_range: float = 18.0
@export_range(0.5, 20.0, 0.5) var flash_alert_duration: float = 6.0

@onready var state_machine: StateMachine = $StateMachine
@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var sprite: Sprite3D = $Sprite3D

var flash_alert_timer: float = 0.0


func _ready() -> void:
	add_to_group("Enemy")
	state_machine.init(self)


func _process(delta: float) -> void:
	state_machine.process_frame(delta)


func _input(event: InputEvent) -> void:
	state_machine.process_input(event)


func _physics_process(delta: float) -> void:
	if flash_alert_timer > 0.0:
		flash_alert_timer = maxf(
			flash_alert_timer - delta,
			0.0
		)

	state_machine.process_physics(delta)

	move_and_slide()


func hear_camera_flash(flash_position: Vector3) -> void:
	var enemy_position := Vector2(
		global_position.x,
		global_position.z
	)

	var source_position := Vector2(
		flash_position.x,
		flash_position.z
	)

	var distance: float = enemy_position.distance_to(source_position)

	if distance <= flash_hearing_range:
		flash_alert_timer = flash_alert_duration


func is_flash_alert_active() -> bool:
	return flash_alert_timer > 0.0
