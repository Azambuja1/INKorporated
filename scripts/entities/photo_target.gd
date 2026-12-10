
extends CharacterBody3D
class_name PhotoTarget

signal photographed(is_real_person: bool)

@export var nome_exibicao: String = "Entidade"
@export var is_real_person: bool = true
@export var photo_offset: Vector3 = Vector3(0.0, 1.0, 0.0)

@export var sprite_path: NodePath = ^"Sprite3D"
@export var silhouette_color: Color = Color(0.02, 0.02, 0.02, 1.0)

@export_group("Movimentação")
@export var walk_speed: float = 1.5
@export var min_direction_time: float = 2.0
@export var max_direction_time: float = 4.0
@export var wander_radius: float = 8.0

var target_sprite: Sprite3D
var target_mesh: MeshInstance3D

var original_texture: Texture2D
var original_modulate: Color = Color.WHITE
var original_mesh_material: Material

var wander_origin: Vector3
var wander_direction: Vector3 = Vector3.FORWARD
var wander_timer: float = 0.0

var already_photographed: bool = false


func _ready() -> void:
	add_to_group("photo_targets")

	collision_layer = 8
	collision_mask = 2

	wander_origin = global_position

	target_sprite = get_node_or_null(sprite_path) as Sprite3D

	if target_sprite == null:
		target_sprite = find_child("Sprite3D", true, false) as Sprite3D

	if target_sprite:
		original_texture = target_sprite.texture
		original_modulate = target_sprite.modulate

		target_sprite.modulate = silhouette_color
	else:
		target_mesh = find_child("MeshInstance3D", true, false) as MeshInstance3D

		if target_mesh:
			original_mesh_material = target_mesh.material_override

			var silhouette_material := StandardMaterial3D.new()
			silhouette_material.albedo_color = silhouette_color
			silhouette_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

			target_mesh.material_override = silhouette_material

	_choose_wander_direction()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	wander_timer -= delta

	var distance_from_origin: Vector3 = global_position - wander_origin
	distance_from_origin.y = 0.0

	if distance_from_origin.length() >= wander_radius:
		wander_direction = -distance_from_origin.normalized()
		wander_timer = 1.0

	elif wander_timer <= 0.0 or is_on_wall():
		_choose_wander_direction()

	velocity.x = wander_direction.x * walk_speed
	velocity.z = wander_direction.z * walk_speed

	move_and_slide()

	if is_on_wall():
		_choose_wander_direction()


func _choose_wander_direction() -> void:
	var angle: float = randf_range(0.0, TAU)

	wander_direction = Vector3(
		cos(angle),
		0.0,
		sin(angle)
	).normalized()

	wander_timer = randf_range(
		min_direction_time,
		max_direction_time
	)


func get_photo_point() -> Vector3:
	return global_position + photo_offset


func registrar_fotografia() -> bool:
	if already_photographed:
		return is_real_person

	already_photographed = true
	photographed.emit(is_real_person)

	if is_real_person:
		_reveal_person()
		remove_from_group("photo_targets")
		return true

	queue_free()
	return false


func _reveal_person() -> void:
	if is_instance_valid(target_sprite):
		target_sprite.texture = original_texture
		target_sprite.modulate = original_modulate

	if is_instance_valid(target_mesh):
		target_mesh.material_override = original_mesh_material
