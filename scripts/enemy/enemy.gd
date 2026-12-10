
class_name Enemy
extends CharacterBody3D

@export_range(1.0, 50.0, 0.5) var flash_hearing_range: float = 18.0
@export_range(0.5, 20.0, 0.5) var flash_alert_duration: float = 6.0

@onready var state_machine: StateMachine = $StateMachine
@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var sprite: AnimatedSprite3D = $Sprite3D

@export_group("Combate e Física")
@export var forca_empurrao: float = 1.4
@export var raio_separacao: float = 2.2
@export var abertura_flanco: float = 3.5
@export var vida: int = 3

var is_dead: bool = false
var flank_angle: float = 0.0
var flash_alert_timer: float = 0.0


func _ready() -> void:
	add_to_group("Enemy")

	flank_angle = fmod(float(get_instance_id()) * 2.399963, 2.4) - 1.2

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

	var vel_horizontal: Vector3 = Vector3(
		velocity.x,
		0.0,
		velocity.z
	)

	move_and_slide()
	empurrar_moveis(vel_horizontal)


# ==================================================
# SISTEMA DE AUDIÇÃO
# ==================================================

func hear_camera_flash(flash_position: Vector3) -> void:
	alertar_por_barulho(flash_position)


func hear_gunshot(shoot_position: Vector3) -> void:
	alertar_por_barulho(shoot_position)


func alertar_por_barulho(source_position: Vector3) -> void:
	if is_dead:
		return

	var enemy_position := Vector2(
		global_position.x,
		global_position.z
	)

	var noise_position := Vector2(
		source_position.x,
		source_position.z
	)

	var distance: float = enemy_position.distance_to(noise_position)

	if distance <= flash_hearing_range:
		flash_alert_timer = flash_alert_duration


func is_flash_alert_active() -> bool:
	return flash_alert_timer > 0.0


# ==================================================
# FÍSICA E EMPURRÃO DE OBJETOS
# ==================================================

func empurrar_moveis(vel_horizontal: Vector3) -> void:
	for i: int in get_slide_collision_count():
		var colisao: KinematicCollision3D = get_slide_collision(i)
		var objeto: Object = colisao.get_collider()

		if objeto is RigidBody3D:
			if colisao.get_normal().y > 0.7:
				continue

			var direcao: Vector3 = -colisao.get_normal()
			direcao.y = 0.0

			if direcao.length_squared() > 0.001:
				direcao = direcao.normalized()

				var velocidade_impacto: float = maxf(
					vel_horizontal.dot(direcao),
					2.5
				)

				var impulso: Vector3 = (
					direcao + Vector3.UP * 0.15
				).normalized() * velocidade_impacto * forca_empurrao

				var movel: RigidBody3D = objeto as RigidBody3D
				movel.sleeping = false

				movel.apply_impulse(
					impulso,
					colisao.get_position() - movel.global_position
				)


# ==================================================
# MOVIMENTAÇÃO E IA
# ==================================================

func get_flank_target(player_pos: Vector3) -> Vector3:
	var para_inimigo: Vector3 = global_position - player_pos
	para_inimigo.y = 0.0

	var distancia: float = para_inimigo.length()

	if distancia < 0.01:
		return player_pos

	var peso_flanco: float = clampf(
		(distancia - 2.0) / 5.0,
		0.0,
		1.0
	)

	var dir_flanco: Vector3 = (
		para_inimigo / distancia
	).rotated(Vector3.UP, flank_angle)

	return player_pos + dir_flanco * (abertura_flanco * peso_flanco)


func get_separation_vector() -> Vector3:
	var separacao: Vector3 = Vector3.ZERO
	var raio_sq: float = raio_separacao * raio_separacao

	for outro: Node in get_tree().get_nodes_in_group("Enemy"):
		if outro == self or not (outro is Node3D):
			continue

		var outro_node: Node3D = outro as Node3D
		var diff: Vector3 = global_position - outro_node.global_position

		diff.y = 0.0

		var dist_sq: float = diff.length_squared()

		if dist_sq < raio_sq:
			if dist_sq < 0.0001:
				separacao += Vector3.RIGHT.rotated(
					Vector3.UP,
					flank_angle
				)
			else:
				var dist: float = sqrt(dist_sq)

				var intensidade: float = (
					raio_separacao - dist
				) / raio_separacao

				separacao += (diff / dist) * intensidade

	return separacao


func look_at_target(target_pos: Vector3) -> void:
	var flat_target: Vector3 = Vector3(
		target_pos.x,
		global_position.y,
		target_pos.z
	)

	if not global_position.is_equal_approx(flat_target):
		look_at(flat_target, Vector3.UP)


# ==================================================
# VIDA E MORTE
# ==================================================

func take_damage(dano: int = 1) -> void:
	if is_dead:
		return

	vida -= dano
	piscar_dano()

	if vida <= 0:
		die()


func piscar_dano() -> void:
	if sprite == null:
		return

	sprite.modulate = Color(1.0, 0.25, 0.25)

	await get_tree().create_timer(0.1).timeout

	if is_instance_valid(sprite) and not is_dead:
		sprite.modulate = Color.WHITE


func die() -> void:
	if is_dead:
		return

	is_dead = true

	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)

	if animation != null and animation.has_animation("death"):
		animation.play("death")
		await animation.animation_finished

	queue_free()
