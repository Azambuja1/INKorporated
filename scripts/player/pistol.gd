
extends Node3D

signal ammo_changed(atual: int, maxima: int)

@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var sprite: AnimatedSprite2D = $CanvasLayer/Control/AnimatedSprite2D
@onready var hit_box: Area3D = $Hit

# Configuração do Raycast
@export_flags_3d_physics var ray_mask: int = 1

@export_group("Munição")
@export var municao_maxima: int = 8

@export_group("Combate e Física")
@export var forca_tiro: float = 18.0
@export var impulso_vertical: float = 0.25
@export var alcance_tiro: float = 30.0

var municao_atual: int = 0
var camera_mode_active: bool = false
var is_shooting: bool = false


func _ready() -> void:
	municao_atual = municao_maxima

	animation.play("idle")
	sprite.visible = true

	# Aguarda um frame para garantir que o HUD esteja na árvore.
	call_deferred("_notificar_hud")


func _physics_process(_delta: float) -> void:
	if camera_mode_active:
		return

	if Input.is_action_just_pressed("shoot") and not is_shooting:
		if municao_atual > 0:
			shoot()
		else:
			print("Sem munição!")

	if not is_shooting and animation.current_animation != "idle":
		animation.play("idle")


func set_camera_mode(active: bool) -> void:
	camera_mode_active = active
	sprite.visible = not active


func shoot() -> void:
	is_shooting = true

	municao_atual = maxi(municao_atual - 1, 0)
	_notificar_hud()
	alertar_inimigos_por_disparo()
	var acertou_alvo: bool = false

	# 1. Prioriza inimigos dentro da área de mira.
	var enemies: Array[Area3D] = hit_box.get_overlapping_areas()

	enemies.sort_custom(
		func(a: Area3D, b: Area3D) -> bool:
			return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)
	)

	for area_inimigo: Area3D in enemies:
		var inimigo_alvo: Node = obter_inimigo(area_inimigo)

		if inimigo_alvo == null:
			continue

		var res: Dictionary = check_raycast(area_inimigo.global_position)
		var collider: Object = res.get("collider") as Object
		var inimigo_atingido: Node = obter_inimigo(collider)

		if inimigo_atingido == inimigo_alvo:
			eliminar_inimigo(inimigo_alvo)
			acertou_alvo = true
			break

		elif collider is RigidBody3D:
			var movel: RigidBody3D = collider as RigidBody3D
			var ponto: Vector3 = res["position"] if res.has("position") else movel.global_position

			empurrar_movel(movel, ponto)
			acertou_alvo = true
			break

	# 2. Se não acertou pela área de mira, dispara um raio reto.
	if not acertou_alvo:
		var destino_frente: Vector3 = global_position + (-global_basis.z * alcance_tiro)
		var res_frente: Dictionary = check_raycast(destino_frente)

		var collider_frente: Object = res_frente.get("collider") as Object
		var inimigo_frente: Node = obter_inimigo(collider_frente)

		if inimigo_frente != null:
			eliminar_inimigo(inimigo_frente)

		elif collider_frente is RigidBody3D:
			var movel_frente: RigidBody3D = collider_frente as RigidBody3D
			var ponto_frente: Vector3 = res_frente["position"] if res_frente.has("position") else movel_frente.global_position

			empurrar_movel(movel_frente, ponto_frente)

		else:
			var corpos: Array[Node3D] = hit_box.get_overlapping_bodies()

			corpos.sort_custom(
				func(a: Node3D, b: Node3D) -> bool:
					return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)
			)

			for corpo: Node3D in corpos:
				if corpo is RigidBody3D:
					var movel_area: RigidBody3D = corpo as RigidBody3D
					var res_movel: Dictionary = check_raycast(movel_area.global_position)

					if (res_movel.get("collider") as Object) == movel_area:
						var ponto_area: Vector3 = res_movel["position"] if res_movel.has("position") else movel_area.global_position

						empurrar_movel(movel_area, ponto_area)
						break

	animation.play("shoot")
	await animation.animation_finished

	is_shooting = false


func adicionar_municao(quantidade: int) -> bool:
	if municao_atual >= municao_maxima:
		return false

	municao_atual = mini(municao_atual + quantidade, municao_maxima)
	_notificar_hud()

	return true


func _notificar_hud() -> void:
	ammo_changed.emit(municao_atual, municao_maxima)

	var hud_node: Node = get_tree().get_first_node_in_group("HUD")

	if hud_node != null and hud_node.has_method("atualizar_municao"):
		hud_node.call("atualizar_municao", municao_atual, municao_maxima)


func obter_inimigo(obj: Object) -> Node:
	if obj == null or not (obj is Node):
		return null

	var node: Node = obj as Node

	if node is Enemy or node.is_in_group("Enemy"):
		return node

	if node.owner != null and (node.owner is Enemy or node.owner.is_in_group("Enemy")):
		return node.owner

	var atual: Node = node.get_parent()

	while atual != null:
		if atual is Enemy or atual.is_in_group("Enemy"):
			return atual

		atual = atual.get_parent()

	return null


func eliminar_inimigo(inimigo: Node) -> void:
	if inimigo.has_method("take_damage"):
		inimigo.call("take_damage", 1)
	else:
		inimigo.queue_free()


func empurrar_movel(movel: RigidBody3D, ponto_impacto: Vector3) -> void:
	movel.sleeping = false

	var direcao: Vector3 = (ponto_impacto - global_position).normalized()
	direcao = (direcao + Vector3.UP * impulso_vertical).normalized()

	var ponto_relativo: Vector3 = ponto_impacto - movel.global_position

	movel.apply_impulse(direcao * forca_tiro, ponto_relativo)


func check_raycast(final_pos: Vector3) -> Dictionary:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position,
		final_pos,
		ray_mask
	)

	query.collide_with_areas = true
	query.collide_with_bodies = true

	var excludes: Array[RID] = [hit_box.get_rid()]

	var atual: Node = get_parent()

	while atual != null:
		if atual is CollisionObject3D:
			var col_obj: CollisionObject3D = atual as CollisionObject3D
			excludes.append(col_obj.get_rid())

		atual = atual.get_parent()

	query.exclude = excludes

	return space_state.intersect_ray(query)


func alertar_inimigos_por_disparo() -> void:
	var player: Node3D = get_tree().get_first_node_in_group("player") as Node3D

	if player == null:
		player = get_parent() as Node3D

	if player == null:
		return

	for node: Node in get_tree().get_nodes_in_group("Enemy"):
		if not is_instance_valid(node):
			continue

		if node is Enemy:
			var enemy: Enemy = node as Enemy
			enemy.hear_gunshot(player.global_position)
