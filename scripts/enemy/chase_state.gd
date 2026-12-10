
class_name ChaseState
extends State

@onready var sight: Area3D = $Sight

const MOVE_SPEED: float = 10.0


func enter() -> void:
	pass


func exit() -> void:
	enemy.velocity.x = 0.0
	enemy.velocity.z = 0.0


func process_physics(delta: float) -> State:
	if not enemy.is_on_floor():
		enemy.velocity += enemy.get_gravity() * delta

	if not player:
		return idle_state

	var player_detected: bool = sight.overlaps_body(player)

	if not player_detected and not enemy.is_flash_alert_active():
		return idle_state

	var target_position := Vector3(
		player.global_position.x,
		enemy.global_position.y,
		player.global_position.z
	)

	var direction: Vector3 = target_position - enemy.global_position

	if direction.length_squared() > 0.001:
		direction = direction.normalized()

		enemy.look_at(target_position, Vector3.UP)

		enemy.velocity.x = direction.x * MOVE_SPEED
		enemy.velocity.z = direction.z * MOVE_SPEED
	else:
		enemy.velocity.x = 0.0
		enemy.velocity.z = 0.0

	return null
