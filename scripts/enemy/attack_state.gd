class_name AttackState
extends State

@onready var sprite: AnimatedSprite3D = $"../../Sprite3D"

const ATTACK_COOLDOWN: float = 1.0

var has_attacked: bool = false
var cooldown_timer: float = 0.0

func enter() -> void:
	super()
	has_attacked = false
	cooldown_timer = ATTACK_COOLDOWN

	if player:
		enemy.look_at_target(player.global_position)

	if not enemy.animation.animation_finished.is_connected(_on_animation_finished):
		enemy.animation.animation_finished.connect(_on_animation_finished)

	enemy.animation.stop()
	enemy.animation.play(attack_anim)

func exit() -> void:
	if enemy.animation.animation_finished.is_connected(_on_animation_finished):
		enemy.animation.animation_finished.disconnect(_on_animation_finished)

func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == attack_anim:
		has_attacked = true
		enemy.animation.play(idle_anim)

func process_frame(delta: float) -> State:
	super(delta)
	if has_attacked:
		cooldown_timer -= delta
		if cooldown_timer <= 0.0:
			return chase_state
	return null

func process_physics(delta: float) -> State:
	super(delta)
	if not enemy.is_on_floor():
		enemy.velocity += enemy.get_gravity() * delta
	return null
