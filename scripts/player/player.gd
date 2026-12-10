
class_name Player
extends CharacterBody3D

const MOUSE_SENS: float = 0.1
const MAX_SPEED: float = 5.0
const DEACCEL: float = 55.0
const MAX_LOOK_ANGLE: float = 85.0

@onready var head: Node3D = $Head

@export var forca_empurrao: float = 0.6

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	add_to_group("player")


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation_degrees.y -= event.relative.x * MOUSE_SENS

		head.rotation_degrees.x = clampf(
			head.rotation_degrees.x - event.relative.y * MOUSE_SENS,
			-MAX_LOOK_ANGLE,
			MAX_LOOK_ANGLE
		)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	var input_direction: Vector2 = Input.get_vector("A", "D", "S", "W")

	var move_direction: Vector3 = (
		transform.basis * Vector3(input_direction.x, 0.0, -input_direction.y)
	).normalized()

	if move_direction.length_squared() > 0.0:
		velocity.x = MAX_SPEED * move_direction.x
		velocity.z = MAX_SPEED * move_direction.z
	else:
		velocity.x = move_toward(velocity.x, 0.0, DEACCEL * delta)
		velocity.z = move_toward(velocity.z, 0.0, DEACCEL * delta)

	# Guarda a velocidade horizontal antes da colisão.
	var vel_horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)

	move_and_slide()

	# Verifica colisões com objetos físicos.
	for i in get_slide_collision_count():
		var colisao: KinematicCollision3D = get_slide_collision(i)
		var objeto: Object = colisao.get_collider()

		if objeto is RigidBody3D:
			# Ignora colisões ao pisar em cima do objeto.
			if colisao.get_normal().y > 0.7:
				continue

			var direcao: Vector3 = -colisao.get_normal()
			direcao.y = 0.0

			if direcao.length_squared() > 0.001:
				direcao = direcao.normalized()

				var velocidade_impacto: float = vel_horizontal.dot(direcao)

				if velocidade_impacto > 0.1:
					var impulso: Vector3 = direcao * velocidade_impacto * forca_empurrao
					(objeto as RigidBody3D).apply_central_impulse(impulso)


func do_damage() -> void:
	print("ouch")
