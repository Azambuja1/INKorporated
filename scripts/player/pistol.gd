extends Node3D

const RAY_LENGTH = 1000

@onready var animation : AnimationPlayer = $AnimationPlayer
@onready var hit_box : Area3D = $Hit

var is_shooting : bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass
	

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("shoot") and not is_shooting:
		shoot()
	if not is_shooting:
		animation.play("idle")
		
func shoot() -> void:
	is_shooting = true
	var enemies : Array[Area3D] = hit_box.get_overlapping_areas()
	enemies.sort_custom(func(a, b) : return global_position.distance_to(a.global_position) < global_position.distance_to(b.global_position))
	for enemy: Area3D in enemies:
		var res = check_raycast(enemy.global_position)
		if res.get("collider") == enemy:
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
