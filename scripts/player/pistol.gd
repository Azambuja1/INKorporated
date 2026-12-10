
extends Node3D

const RAY_LENGTH = 1000

@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var sprite: AnimatedSprite2D = $CanvasLayer/Control/AnimatedSprite2D
@onready var hit_box: Area3D = $Hit

var camera_mode_active: bool = false
var is_shooting: bool = false


func _ready() -> void:
	animation.play("idle")
	sprite.visible = true


func _physics_process(_delta: float) -> void:
	if camera_mode_active:
		return

	if Input.is_action_just_pressed("shoot") and not is_shooting:
		shoot()

	if not is_shooting and animation.current_animation != "idle":
		animation.play("idle")


func set_camera_mode(active: bool) -> void:
	camera_mode_active = active
	sprite.visible = not active


func shoot() -> void:
	is_shooting = true

	var enemies: Array[Area3D] = hit_box.get_overlapping_areas()

	enemies.sort_custom(
		func(a: Area3D, b: Area3D) -> bool:
			return global_position.distance_to(a.global_position) < global_position.distance_to(b.global_position)
	)

	for enemy: Area3D in enemies:
		var result: Dictionary = check_raycast(enemy.global_position)

		if result.get("collider") == enemy:
			print("TIRO")
			break

	animation.play("shoot")
	await animation.animation_finished

	is_shooting = false


func check_raycast(final_pos: Vector3) -> Dictionary:
	var space_state = get_world_3d().direct_space_state

	var origin = global_position
	var end = final_pos

	var query = PhysicsRayQueryParameters3D.create(origin, end)
	query.collide_with_areas = true
	query.exclude = [hit_box]

	var result: Dictionary = space_state.intersect_ray(query)

	return result
