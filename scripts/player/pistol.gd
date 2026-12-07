extends Node3D
@onready var animation : AnimationPlayer = $AnimationPlayer
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	animation.play("idle")
	

func _input(event) -> void:
	if event is InputEventMouseButton:
		animation.play("shoot", -1, 1)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
