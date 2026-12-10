extends Node3D

@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var sprite: AnimatedSprite2D = $CanvasLayer/Control/AnimatedSprite2D

var camera_mode_active: bool = false

func _ready() -> void:
	animation.play("idle")
	sprite.visible = true

func _input(event: InputEvent) -> void:
	if camera_mode_active or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			animation.play("shoot", -1, 1.0)

func set_camera_mode(active: bool) -> void:
	camera_mode_active = active
	sprite.visible = not active
