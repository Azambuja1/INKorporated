class_name Player
extends CharacterBody3D


const MOUSE_SENS : float = 0.1 
const MAX_SPEED : float = 5.0
const DEACCEL : float = 55.0

var cur_speed : float = 0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	
func _input(event) -> void:
	if event is InputEventMouseMotion:
		rotation_degrees.y -= event.relative.x * MOUSE_SENS
	
func _physics_process(delta: float) -> void:
	print(velocity)
	if not is_on_floor():
		velocity += get_gravity() * delta
	var input_direction : Vector2 = Input.get_vector("A", "D", "S", "W")
	var move_direction : Vector3 = (transform.basis * Vector3(input_direction.x, 0, -1 * input_direction.y)).normalized()
	
	if move_direction:
		velocity.x = MAX_SPEED * move_direction.x
		velocity.z = MAX_SPEED * move_direction.z
	else:
		cur_speed = 0
		velocity.x = move_toward(velocity.x, cur_speed, DEACCEL * delta)
		velocity.z = move_toward(velocity.z, cur_speed, DEACCEL * delta)
		
	move_and_slide()
		
