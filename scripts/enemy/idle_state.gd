
class_name IdleState
extends State

@onready var active_sight: Area3D = $ActiveSight

const IDLE_SPEED: float = 2.0
const IDLE_DIR_TIME: float = 1.0

var move_dir: Vector3 = Vector3.FORWARD
var dir_timer: float = 0.0


func enter() -> void:
	enemy.tocar_animacao(idle_anim, true)
	move_dir = get_randomized_dir()
	dir_timer = IDLE_DIR_TIME
	enemy.atualizar_espelhamento_sprite(move_dir)


func exit() -> void:
	enemy.velocity.x = 0.0
	enemy.velocity.z = 0.0
	if enemy.sprite != null:
		enemy.sprite.flip_h = false


func process_physics(delta: float) -> State:
	if not enemy.is_on_floor():
		enemy.velocity += enemy.get_gravity() * delta

	# Verifica se o inimigo ouviu o flash da câmera.
	if enemy.is_flash_alert_active():
		return chase_state

	# Verifica se o jogador entrou no campo de detecção.
	if player and active_sight.overlaps_body(player):
		return chase_state

	# Movimentação aleatória.
	dir_timer -= delta

	if dir_timer <= 0.0:
		move_dir = get_randomized_dir()
		dir_timer = IDLE_DIR_TIME

	enemy.look_at_target(enemy.global_position + move_dir)

	enemy.velocity.x = move_dir.x * IDLE_SPEED
	enemy.velocity.z = move_dir.z * IDLE_SPEED
	enemy.atualizar_espelhamento_sprite(move_dir)

	return null


func get_randomized_dir() -> Vector3:
	var dir: Vector3 = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
	if dir.is_zero_approx():
		return Vector3.FORWARD

	return dir.normalized()
