class_name Player
extends CharacterBody3D


const MOUSE_SENS : float = 0.1 
const MAX_SPEED : float = 5.0
const DEACCEL : float = 55.0

@export var forca_empurrao: float = 0.6
var cur_speed : float = 0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	
func _input(event) -> void:
	if event is InputEventMouseMotion:
		rotation_degrees.y -= event.relative.x * MOUSE_SENS
	
func _physics_process(delta: float) -> void:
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
		
	# Guarda a velocidade horizontal antes de colidir
	var vel_horizontal := Vector3(velocity.x, 0.0, velocity.z)

	move_and_slide()

	# Verifica se o jogador encostou em algum RigidBody3D
	for i in get_slide_collision_count():
		var colisao := get_slide_collision(i)
		var objeto := colisao.get_collider()

		if objeto is RigidBody3D:
			# Ignora se o jogador estiver pisando por cima da cadeira
			if colisao.get_normal().y > 0.7:
				continue

			var direcao := -colisao.get_normal()
			direcao.y = 0.0

			if direcao.length_squared() > 0.001:
				direcao = direcao.normalized()
				var velocidade_impacto := vel_horizontal.dot(direcao)

				if velocidade_impacto > 0.1:
					var impulso := direcao * velocidade_impacto * forca_empurrao
					objeto.apply_central_impulse(impulso)
		
		
func do_damage() -> void:
	print("ouch")
