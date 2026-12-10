extends Node3D
class_name PhotoTarget

signal photographed(is_real_person: bool)

@export var nome_exibicao: String = "Entidade"
@export var is_real_person: bool = true
@export var photo_offset: Vector3 = Vector3(0.0, 1.0, 0.0)
@export var photo_texture: Texture2D
@export var identity_texture: Texture2D

func _ready() -> void:
	add_to_group("photo_targets")

func get_photo_point() -> Vector3:
	return global_position + photo_offset

func registrar_fotografia() -> bool:
	photographed.emit(is_real_person)
	return is_real_person
