
extends CharacterBody3D
class_name PhotoTarget

signal photographed(is_real_person: bool)
signal killed(was_real_person: bool)

@export_group("Identificação")
@export var nome_exibicao: String = "Entidade"
@export var is_real_person: bool = true
@export var photo_offset: Vector3 = Vector3(0.0, 1.0, 0.0)

@export_group("Sprites")
@export var sprite_path: NodePath = ^"Sprite3D"
## Silhuetas (uma por civil). O índice precisa ser o mesmo de person_sprite_variations.
@export var silhouette_variations: Array[SpriteFrames] = []
## Versões coloridas (uma por civil), mostradas quando a pessoa é fotografada.
@export var person_sprite_variations: Array[SpriteFrames] = []
## Qual civil usar: -1 sorteia a cada instância; 0, 1, 2... fixa um civil específico.
@export var civil_index: int = -1
## Silhueta única de reserva, usada só se silhouette_variations estiver vazio.
@export var silhouette_sprite_frames: SpriteFrames
@export var silhouette_color: Color = Color.WHITE

@export_group("Transformação")
@export var enemy_scene: PackedScene = preload("res://scenes/enemy/enemy.tscn")
@export var som_transformacao: AudioStream = preload("res://assets/enemy/som_transformacao.mp3")
@export_range(-30.0, 6.0, 0.5) var volume_transformacao_db: float = -4.0

const DEFAULT_SILHOUETTES: Array[SpriteFrames] = [
	preload("res://resources/civis/civil_1_mulher_silhueta.tres"),
	preload("res://resources/civis/civil_2_homem_boina_silhueta.tres"),
	preload("res://resources/civis/civil_3_senhor_oculos_silhueta.tres"),
]
const DEFAULT_PERSONS: Array[SpriteFrames] = [
	preload("res://resources/civis/civil_1_mulher_cor.tres"),
	preload("res://resources/civis/civil_2_homem_boina_cor.tres"),
	preload("res://resources/civis/civil_3_senhor_oculos_cor.tres"),
]

var target_sprite: AnimatedSprite3D
var target_mesh: MeshInstance3D
var original_mesh_material: Material

var already_photographed: bool = false
var is_dead: bool = false
var variation_index: int = -1


func _ready() -> void:
	add_to_group("photo_targets")

	# Camada 3 (valor 4): a mesma dos inimigos, para que o tiro da pistola acerte a entidade.
	collision_layer = 4
	collision_mask = 2

	# A entidade (civil ou inimigo disfarçado) nunca se movimenta.
	velocity = Vector3.ZERO
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	set_physics_process(false)
	set_process(false)

	target_sprite = get_node_or_null(sprite_path) as AnimatedSprite3D
	if target_sprite == null:
		target_sprite = find_child("Sprite3D", true, false) as AnimatedSprite3D

	target_mesh = find_child("MeshInstance3D", true, false) as MeshInstance3D

	_choose_variation()
	_configure_initial_visual()


func _choose_variation() -> void:
	# Se a lista estiver vazia (ex.: sobrescrita na cena), usa as padrões.
	if silhouette_variations.is_empty():
		silhouette_variations = DEFAULT_SILHOUETTES.duplicate()
	if person_sprite_variations.is_empty():
		person_sprite_variations = DEFAULT_PERSONS.duplicate()

	var count: int = maxi(silhouette_variations.size(), person_sprite_variations.size())

	if count <= 0:
		variation_index = -1
	elif civil_index >= 0 and civil_index < count:
		variation_index = civil_index
	else:
		variation_index = randi_range(0, count - 1)


func _get_silhouette_frames() -> SpriteFrames:
	if variation_index >= 0 and variation_index < silhouette_variations.size():
		var frames: SpriteFrames = silhouette_variations[variation_index]
		if frames != null:
			return frames

	return silhouette_sprite_frames


func _get_person_frames() -> SpriteFrames:
	if variation_index >= 0 and variation_index < person_sprite_variations.size():
		return person_sprite_variations[variation_index]

	return null


func _configure_initial_visual() -> void:
	if target_sprite != null:
		var silhouette_frames: SpriteFrames = _get_silhouette_frames()

		if silhouette_frames != null:
			target_sprite.sprite_frames = silhouette_frames

		if target_sprite.sprite_frames != null:
			target_sprite.visible = true
			target_sprite.modulate = silhouette_color

			_play_idle_animation()

			if target_mesh != null:
				target_mesh.visible = false
		else:
			target_sprite.visible = false

	if target_mesh != null and (target_sprite == null or target_sprite.sprite_frames == null):
		target_mesh.visible = true
		original_mesh_material = target_mesh.material_override

		var silhouette_material := StandardMaterial3D.new()
		silhouette_material.albedo_color = Color(0.02, 0.02, 0.02, 1.0)
		silhouette_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		target_mesh.material_override = silhouette_material


func _play_idle_animation() -> void:
	if target_sprite == null or target_sprite.sprite_frames == null:
		return

	var frames: SpriteFrames = target_sprite.sprite_frames
	var animations: PackedStringArray = frames.get_animation_names()

	if animations.is_empty():
		return

	var idle_animation: StringName = &""

	# Procura a animação idle.
	for animation_name in animations:
		if String(animation_name).to_lower() == "idle":
			idle_animation = StringName(animation_name)
			break

	# Se não encontrar idle, utiliza a primeira animação disponível.
	if idle_animation == &"":
		idle_animation = StringName(animations[0])

	# Reproduz a animação sem movimentar a entidade.
	target_sprite.play(idle_animation)


func get_photo_point() -> Vector3:
	return global_position + photo_offset


func registrar_fotografia() -> bool:
	if is_dead:
		return is_real_person

	if already_photographed:
		return is_real_person

	already_photographed = true
	photographed.emit(is_real_person)

	if is_real_person:
		_reveal_person()
		remove_from_group("photo_targets")
		return true

	if _spawn_enemy_replacement():
		queue_free()
		return false

	already_photographed = false
	return false


# ==================================================
# DANO E MORTE
# ==================================================

func take_damage(_dano: int = 1) -> void:
	if is_dead:
		return

	is_dead = true
	remove_from_group("photo_targets")
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)

	killed.emit(is_real_person)

	# Matar um civil é punido com um flash vermelho na tela.
	if is_real_person:
		_flash_screen_red()

	_play_death_effect()


func _flash_screen_red() -> void:
	var hud_node: Node = get_tree().get_first_node_in_group("HUD")

	if hud_node != null and hud_node.has_method("piscar_vermelho"):
		hud_node.call("piscar_vermelho")


func _play_death_effect() -> void:
	if target_sprite != null:
		target_sprite.stop()
		target_sprite.modulate = Color(1.0, 0.15, 0.15)

	if target_mesh != null and target_mesh.visible:
		var red_material := StandardMaterial3D.new()
		red_material.albedo_color = Color(0.8, 0.05, 0.05)
		red_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		target_mesh.material_override = red_material

	var tween: Tween = create_tween()
	tween.tween_interval(0.18)
	tween.tween_callback(queue_free)


func _reveal_person() -> void:
	var person_frames: SpriteFrames = _get_person_frames()

	if person_frames != null and target_sprite != null:
		# Troca diretamente para o spritesheet colorido.
		target_sprite.stop()
		target_sprite.sprite_frames = person_frames
		target_sprite.visible = true
		target_sprite.modulate = Color.WHITE

		# Reproduz a animação idle do civil.
		_play_idle_animation()

		if target_mesh != null:
			target_mesh.visible = false

		return

	# Se não houver spritesheet colorido, mantém a silhueta visível.
	if target_sprite != null and target_sprite.sprite_frames != null:
		target_sprite.visible = true
		target_sprite.modulate = silhouette_color

	if target_mesh != null and (target_sprite == null or target_sprite.sprite_frames == null):
		target_mesh.material_override = original_mesh_material
		target_mesh.visible = true

	push_warning(
		"PhotoTarget '%s': não foi encontrado o spritesheet colorido no índice %d."
		% [nome_exibicao, variation_index]
	)


func _spawn_enemy_replacement() -> bool:
	if enemy_scene == null:
		push_error("PhotoTarget: Enemy Scene não foi configurada.")
		return false

	var spawn_parent: Node = get_tree().current_scene
	if spawn_parent == null:
		spawn_parent = get_parent()

	if spawn_parent == null:
		push_error("PhotoTarget: não foi possível encontrar a cena para criar o inimigo.")
		return false

	var enemy_instance: Node = enemy_scene.instantiate()
	var enemy_node: Node3D = enemy_instance as Node3D

	if enemy_node == null:
		enemy_instance.free()
		push_error("PhotoTarget: a cena configurada em Enemy Scene não possui raiz Node3D.")
		return false

	var spawn_position: Vector3 = global_position
	var spawn_rotation: Vector3 = global_rotation

	spawn_parent.add_child(enemy_node)
	enemy_node.global_position = spawn_position
	enemy_node.global_rotation = spawn_rotation

	_play_transformation_sound(spawn_parent)

	return true


func _play_transformation_sound(parent: Node) -> void:
	if som_transformacao == null or parent == null:
		return

	# O som fica na cena (e não nesta entidade), pois ela é removida logo em seguida.
	var player := AudioStreamPlayer.new()
	player.stream = som_transformacao
	player.volume_db = volume_transformacao_db
	player.bus = &"Realismo"
	parent.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
