extends Node3D

signal ammo_changed(no_pente: int, na_reserva: int)

@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var hit_box: Area3D = $Hit

# Marque no Inspector as layers de: Paredes/Cenário + Hurtbox/Corpo dos inimigos + Móveis (RigidBody3D)
@export_flags_3d_physics var ray_mask: int = 1

@export_group("Munição e Recarga")
@export var capacidade_pente: int = 8
@export var municao_reserva_maxima: int = 40
@export var tempo_recarga: float = 0.8

@export_group("Combate e Física")
@export var forca_tiro: float = 18.0
@export var impulso_vertical: float = 0.25
@export var alcance_tiro: float = 30.0

var municao_no_pente: int = 0
var municao_reserva: int = 0
var is_shooting: bool = false
var is_reloading: bool = false

func _ready() -> void:
	municao_no_pente = capacidade_pente
	municao_reserva = municao_reserva_maxima
	call_deferred("_notificar_hud")

func _physics_process(_delta: float) -> void:
	if is_shooting or is_reloading:
		return

	if Input.is_action_just_pressed("reload") and municao_no_pente < capacidade_pente and municao_reserva > 0:
		reload()
		return

	if Input.is_action_just_pressed("shoot"):
		if municao_no_pente > 0:
			shoot()
		elif municao_reserva > 0:
			reload()
		else:
			print("Sem munição!")
		return

	if animation.current_animation != "idle":
		animation.play("idle")

func shoot() -> void:
	is_shooting = true
	municao_no_pente = maxi(municao_no_pente - 1, 0)
	_notificar_hud()

	var acertou_alvo: bool = false

	# 1. Prioriza inimigos dentro da área de mira (estilo DOOM)
	var enemies: Array[Area3D] = hit_box.get_overlapping_areas()
	enemies.sort_custom(func(a: Area3D, b: Area3D) -> bool:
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
			var ponto: Vector3 = res["position"] as Vector3 if res.has("position") else movel.global_position
			empurrar_movel(movel, ponto)
			acertou_alvo = true
			break

	# 2. Se não acertou pela área de mira, dispara um raio reto à frente da pistola
	if not acertou_alvo:
		var destino_frente: Vector3 = global_position + (-global_basis.z * alcance_tiro)
		var res_frente: Dictionary = check_raycast(destino_frente)
		var collider_frente: Object = res_frente.get("collider") as Object
		var inimigo_frente: Node = obter_inimigo(collider_frente)

		if inimigo_frente != null:
			eliminar_inimigo(inimigo_frente)
		elif collider_frente is RigidBody3D:
			var movel_frente: RigidBody3D = collider_frente as RigidBody3D
			var ponto_frente: Vector3 = res_frente["position"] as Vector3 if res_frente.has("position") else movel_frente.global_position
			empurrar_movel(movel_frente, ponto_frente)
		else:
			var corpos: Array[Node3D] = hit_box.get_overlapping_bodies()
			corpos.sort_custom(func(a: Node3D, b: Node3D) -> bool:
				return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)
			)

			for corpo: Node3D in corpos:
				if corpo is RigidBody3D:
					var movel_area: RigidBody3D = corpo as RigidBody3D
					var res_movel: Dictionary = check_raycast(movel_area.global_position)
					if (res_movel.get("collider") as Object) == movel_area:
						var ponto_area: Vector3 = res_movel["position"] as Vector3 if res_movel.has("position") else movel_area.global_position
						empurrar_movel(movel_area, ponto_area)
						break

	animation.play("shoot")
	await animation.animation_finished
	is_shooting = false

func reload() -> void:
	if is_reloading or municao_no_pente >= capacidade_pente or municao_reserva <= 0:
		return

	is_reloading = true

	if animation.has_animation("reload"):
		animation.play("reload")
		await animation.animation_finished
	else:
		await get_tree().create_timer(tempo_recarga).timeout

	var balas_necessarias: int = capacidade_pente - municao_no_pente
	var balas_carregadas: int = mini(balas_necessarias, municao_reserva)

	municao_no_pente += balas_carregadas
	municao_reserva -= balas_carregadas

	_notificar_hud()
	is_reloading = false

func adicionar_municao(quantidade: int) -> bool:
	if municao_reserva >= municao_reserva_maxima:
		return false

	municao_reserva = mini(municao_reserva + quantidade, municao_reserva_maxima)
	_notificar_hud()
	return true

func _notificar_hud() -> void:
	ammo_changed.emit(municao_no_pente, municao_reserva)
	var hud_node: Node = get_tree().get_first_node_in_group("HUD")
	if hud_node != null and hud_node.has_method("atualizar_municao"):
		hud_node.call("atualizar_municao", municao_no_pente, municao_reserva)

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
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position, final_pos, ray_mask)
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
