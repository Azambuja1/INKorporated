class_name ChaseState
extends State

@onready var sight: Area3D = $Sight

const MOVE_SPEED: float = 10.0
const CHASE_DIR_TIME: float = 3.0

var move_dir: Vector3 = Vector3.FORWARD
var dir_timer: float = 0.0

func enter() -> void:
	move_dir = get_randomized_dir()
	dir_timer = CHASE_DIR_TIME

func exit() -> void:
	enemy.velocity.x = 0.0
	enemy.velocity.z = 0.0

func process_physics(delta: float) -> State:
	if not enemy.is_on_floor():
		enemy.velocity += enemy.get_gravity() * delta

	if not player or not sight.overlaps_body(player):
		return idle_state

	var target_pos := Vector3(player.global_position.x, enemy.global_position.y, player.global_position.z)
	if not enemy.global_position.is_equal_approx(target_pos):
		enemy.look_at(target_pos, Vector3.UP)

	dir_timer -= delta
	if dir_timer <= 0.0:
		move_dir = get_randomized_dir()
		dir_timer = CHASE_DIR_TIME

	var move_velocity: Vector3 = (enemy.global_transform.basis * move_dir) * MOVE_SPEED
	enemy.velocity.x = move_velocity.x
	enemy.velocity.z = move_velocity.z

	return null

func get_randomized_dir() -> Vector3:
	var random_x: float = randf_range(-0.7, 0.7)
	return Vector3(random_x, 0.0, -1.0).normalized()
