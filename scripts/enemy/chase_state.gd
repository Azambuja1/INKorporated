
class_name ChaseState
extends State

@onready var sight: Area3D = $Sight
@onready var attack_sight: Area3D = $AttackSight

const MOVE_SPEED: float = 5.0
const PESO_SEPARACAO: float = 1.6


func exit() -> void:
	enemy.velocity.x = 0.0
	enemy.velocity.z = 0.0


func process_physics(delta: float) -> State:
	if not enemy.is_on_floor():
		enemy.velocity += enemy.get_gravity() * delta

	if not player:
		return idle_state

	if attack_sight.overlaps_body(player):
		return attack_state

	if not sight.overlaps_body(player) and not enemy.is_flash_alert_active():
		return idle_state

	var alvo_flanco: Vector3 = enemy.get_flank_target(player.global_position)
	var dir_perseguicao: Vector3 = alvo_flanco - enemy.global_position

	dir_perseguicao.y = 0.0

	if dir_perseguicao.length_squared() > 0.001:
		dir_perseguicao = dir_perseguicao.normalized()

	var dir_final: Vector3 = dir_perseguicao + (
		enemy.get_separation_vector() * PESO_SEPARACAO
	)

	dir_final.y = 0.0

	if dir_final.length_squared() > 0.001:
		dir_final = dir_final.normalized()

		enemy.look_at_target(enemy.global_position + dir_final)

		enemy.velocity.x = dir_final.x * MOVE_SPEED
		enemy.velocity.z = dir_final.z * MOVE_SPEED

	return null
