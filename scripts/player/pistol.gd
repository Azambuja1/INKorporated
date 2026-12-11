extends Node3D

signal ammo_changed(no_pente: int, na_reserva: int)

@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var hit_box: Area3D = $Hit

# Marque no Inspector as layers de: Paredes/Cenário + Hurtbox/Corpo dos inimigos + Móveis (RigidBody3D)
@export_flags_3d_physics var ray_mask: int = 1

@export_group("Munição e Recarga")
@export var capacidade_pente: int = 8
@export var municao_reserva_maxima: int = 30
@export var tempo_recarga: float = 0.8

@export_group("Combate e Física")
@export var forca_tiro: float = 18.0
@export var impulso_vertical: float = 0.25
@export var alcance_tiro: float = 30.0

@export_group("Áudio")
@export var som_tiro: AudioStreamPlayer
@export var variacao_pitch: float = 0.08

var municao_no_pente: int = 0
var municao_reserva: int = 0
var is_shooting: bool = false
var is_reloading: bool = false

func _ready() -> void:
	municao_no_pente = capacidade_pente
	municao_reserva = municao_reserva_maxima

	if som_tiro == null:
		for filho: Node in find_children("*", "AudioStreamPlayer", true, false):
			som_tiro = filho as AudioStreamPlayer
			break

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
	tocar_som_tiro()

	var hud_node: Node = get_tree().get_first_node_in_group("HUD")
	if hud_node != null and hud_node.has_method("pulsar_mira"):
		hud_node.call("pulsar_mira")

	var cam: Camera3D = get_viewport().get_camera_3d()
	var origem_tiro: Vector3 = cam.global_position if cam != null else global_position
	var direcao_frente: Vector3 = -cam.global_basis.z if cam != null else -global_basis.z

	var acertou_alvo: bool = false

	# 1. Prioriza o raio exatamente no centro do retículo
	var destino_frente: Vector3 = origem_tiro + (direcao_frente * alcance_tiro)
	var res_frente: Dictionary = check_raycast(destino_frente, origem_tiro)
	var collider_frente: Object = res_frente.get("collider") as Object
	var inimigo_frente: Node = obter_inimigo(collider_frente)

	if inimigo_frente != null:
		eliminar_inimigo(inimigo_frente)
		acertou_alvo = true
	elif collider_frente is RigidBody3D:
		var movel_frente: RigidBody3D = collider_frente as RigidBody3D
		var ponto_frente: Vector3 = res_frente["position"] as Vector3 if res_frente.has("position") else movel_frente.global_position
		empurrar_movel(movel_frente, ponto_frente)
		acertou_alvo = true

	# 2. Fallback: área de assistência da pistola (caso o inimigo esteja muito perto)
	if not acertou_alvo:
		var enemies: Array[Area3D] = hit_box.get_overlapping_areas()
		enemies.sort_custom(func(a: Area3D, b: Area3D) -> bool:
			return origem_tiro.distance_squared_to(a.global_position) < origem_tiro.distance_squared_to(b.global_position)
		)

		for area_inimigo: Area3D in enemies:
			var inimigo_alvo: Node = obter_inimigo(area_inimigo)
			if inimigo_alvo == null:
				continue

			var res: Dictionary = check_raycast(area_inimigo.global_position, origem_tiro)
			var collider: Object = res.get("collider") as Object
			if obter_inimigo(collider) == inimigo_alvo:
				eliminar_inimigo(inimigo_alvo)
				break

	animation.play("shoot")
	await animation.animation_finished
	is_shooting = false
func tocar_som_tiro() -> void:
	if som_tiro == null or som_tiro.stream == null:
		return

	som_tiro.pitch_scale = randf_range(1.0 - variacao_pitch, 1.0 + variacao_pitch)
	som_tiro.play()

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

func check_raycast(final_pos: Vector3, origem_pos: Vector3 = Vector3.INF) -> Dictionary:
	var inicio: Vector3 = global_position if origem_pos == Vector3.INF else origem_pos
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(inicio, final_pos, ray_mask)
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
