class_name IdleState
extends State

@onready var active_sight: Area3D = $ActiveSight

func process_physics(delta: float) -> State:
	if not enemy.is_on_floor():
		enemy.velocity += enemy.get_gravity() * delta
	if player and active_sight.overlaps_body(player):
		return chase_state
	return null
