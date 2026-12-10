
class_name IdleState
extends State

@onready var active_sight: Area3D = $ActiveSight

func process_physics(delta: float) -> State:
	if not enemy.is_on_floor():
		enemy.velocity += enemy.get_gravity() * delta

	enemy.velocity.x = move_toward(enemy.velocity.x, 0.0, 20.0 * delta)
	enemy.velocity.z = move_toward(enemy.velocity.z, 0.0, 20.0 * delta)

	if enemy.is_flash_alert_active():
		return chase_state

	if player and active_sight.overlaps_body(player):
		return chase_state

	return null
