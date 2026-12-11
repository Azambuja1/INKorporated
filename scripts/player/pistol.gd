
extends Node3D

signal ammo_changed(no_pente: int, na_reserva: int)

@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var sprite: AnimatedSprite2D = $Arma/Control/AnimatedSprite2D
@onready var hit_box: Area3D = $Hit

# Configuração do Raycast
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

var camera_mode_active: bool = false
var is_shooting: bool = false
var is_reloading: bool = false


func _ready() -> void:
	municao_no_pente = capacidade_pente
	municao_reserva = municao_reserva_maxima

	animation.play("idle")
	sprite.visible = true

	# Procura automaticamente o AudioStreamPlayer caso não tenha sido
	# atribuído pelo Inspector.
	if som_tiro == null:
		for filho: Node in find_children("*", "AudioStreamPlayer", true, false):
			som_tiro = filho as AudioStreamPlayer
			break

	call_deferred("_notificar_hud")


func _physics_process(_delta: float) -> void:
	# Não permite atirar enquanto a câmera fotográfica estiver ativa.
	if camera_mode_active:
		return

	if is_shooting or is_reloading:
		return

	# Recarregamento manual.
	if Input.is_action_just_pressed("reload"):
		if municao_no_pente < capacidade_pente and municao_reserva > 0:
			reload()
			return

	# Disparo.
	if Input.is_action_just_pressed("shoot"):
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			return
		elif municao_no_pente > 0:
			shoot()
		elif municao_reserva > 0:
			reload()
		else:
			print("Sem munição!")

		return

	if animation.current_animation != "idle":
		animation.play("idle")


func set_camera_mode(active: bool) -> void:
	camera_mode_active = active
	sprite.visible = not active


# ==================================================
# SISTEMA DE DISPARO
# ==================================================

func shoot() -> void:
	if is_shooting or is_reloading or municao_no_pente <= 0:
		return

	is_shooting = true

	municao_no_pente = maxi(municao_no_pente - 1, 0)
	_notificar_hud()

	# Toca o som do disparo.
	tocar_som_tiro()

	# Alerta os inimigos próximos.
	alertar_inimigos_por_disparo()

	# Feedback visual da mira.
	var hud_node: Node = get_tree().get_first_node_in_group("HUD")

	if hud_node != null and hud_node.has_method("pulsar_mira"):
		hud_node.call("pulsar_mira")

	# Obtém a câmera para disparar exatamente pelo centro do retículo.
	var cam: Camera3D = get_viewport().get_camera_3d()

	var origem_tiro: Vector3 = (
		cam.global_position if cam != null else global_position
	)

	var direcao_frente: Vector3 = (
		-cam.global_basis.z if cam != null else -global_basis.z
	)

	var acertou_alvo: bool = false

	# --------------------------------------------------
	# 1. DISPARO PELO CENTRO DO RETÍCULO
	# --------------------------------------------------

	var destino_frente: Vector3 = (
		origem_tiro + direcao_frente * alcance_tiro
	)

	var res_frente: Dictionary = check_raycast(
		destino_frente,
		origem_tiro
	)

	var collider_frente: Object = res_frente.get("collider") as Object
	var inimigo_frente: Node = obter_inimigo(collider_frente)
	var alvo_foto_frente: PhotoTarget = obter_photo_target(collider_frente)

	if inimigo_frente != null:
		eliminar_inimigo(inimigo_frente)
		acertou_alvo = true

	elif alvo_foto_frente != null:
		# Entidade fotografável (civil ou inimigo disfarçado).
		alvo_foto_frente.take_damage(1)
		acertou_alvo = true

	elif collider_frente is RigidBody3D:
		var movel_frente: RigidBody3D = collider_frente as RigidBody3D

		var ponto_frente: Vector3 = (
			res_frente["position"] as Vector3
			if res_frente.has("position")
			else movel_frente.global_position
		)

		empurrar_movel(movel_frente, ponto_frente)
		acertou_alvo = true

	# --------------------------------------------------
	# 2. ASSISTÊNCIA DE MIRA PARA INIMIGOS PRÓXIMOS
	# --------------------------------------------------

	if not acertou_alvo:
		var enemies: Array[Area3D] = hit_box.get_overlapping_areas()

		enemies.sort_custom(
			func(a: Area3D, b: Area3D) -> bool:
				return origem_tiro.distance_squared_to(a.global_position) < origem_tiro.distance_squared_to(b.global_position)
		)

		for area_inimigo: Area3D in enemies:
			var inimigo_alvo: Node = obter_inimigo(area_inimigo)

			if inimigo_alvo == null:
				continue

			var res: Dictionary = check_raycast(
				area_inimigo.global_position,
				origem_tiro
			)

			var collider: Object = res.get("collider") as Object

			if obter_inimigo(collider) == inimigo_alvo:
				eliminar_inimigo(inimigo_alvo)
				acertou_alvo = true
				break

			elif collider is RigidBody3D:
				var movel: RigidBody3D = collider as RigidBody3D

				var ponto: Vector3 = (
					res["position"] as Vector3
					if res.has("position")
					else movel.global_position
				)

				empurrar_movel(movel, ponto)
				acertou_alvo = true
				break

	# --------------------------------------------------
	# 3. ASSISTÊNCIA PARA EMPURRAR OBJETOS PRÓXIMOS
	# --------------------------------------------------

	if not acertou_alvo:
		var corpos: Array[Node3D] = hit_box.get_overlapping_bodies()

		corpos.sort_custom(
			func(a: Node3D, b: Node3D) -> bool:
				return origem_tiro.distance_squared_to(a.global_position) < origem_tiro.distance_squared_to(b.global_position)
		)

		for corpo: Node3D in corpos:
			if corpo is RigidBody3D:
				var movel_area: RigidBody3D = corpo as RigidBody3D

				var res_movel: Dictionary = check_raycast(
					movel_area.global_position,
					origem_tiro
				)

				if (res_movel.get("collider") as Object) == movel_area:
					var ponto_area: Vector3 = (
						res_movel["position"] as Vector3
						if res_movel.has("position")
						else movel_area.global_position
					)

					empurrar_movel(movel_area, ponto_area)
					break

	# --------------------------------------------------
	# 4. ANIMAÇÃO DO DISPARO
	# --------------------------------------------------

	if animation.has_animation("shoot"):
		animation.play("shoot")
		await animation.animation_finished

	is_shooting = false


# ==================================================
# ÁUDIO
# ==================================================

func tocar_som_tiro() -> void:
	if som_tiro == null or som_tiro.stream == null:
		return

	som_tiro.pitch_scale = randf_range(
		1.0 - variacao_pitch,
		1.0 + variacao_pitch
	)

	som_tiro.play()


# ==================================================
# ALERTA DOS INIMIGOS
# ==================================================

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


# ==================================================
# SISTEMA DE RECARGA
# ==================================================

func reload() -> void:
	if is_reloading or is_shooting:
		return

	if municao_no_pente >= capacidade_pente or municao_reserva <= 0:
		return

	is_reloading = true

	if animation.has_animation("reload"):
		animation.play("reload")
		await animation.animation_finished
	else:
		await get_tree().create_timer(tempo_recarga).timeout

	# Verifica se o nó ainda existe.
	if not is_inside_tree():
		return

	var balas_necessarias: int = (
		capacidade_pente - municao_no_pente
	)

	var balas_carregadas: int = mini(
		balas_necessarias,
		municao_reserva
	)

	municao_no_pente += balas_carregadas
	municao_reserva -= balas_carregadas

	_notificar_hud()

	is_reloading = false

	if not camera_mode_active:
		animation.play("idle")


func adicionar_municao(quantidade: int) -> bool:
	if municao_reserva >= municao_reserva_maxima:
		return false

	municao_reserva = mini(
		municao_reserva + quantidade,
		municao_reserva_maxima
	)

	_notificar_hud()

	return true


# ==================================================
# HUD E MUNIÇÃO
# ==================================================

func _notificar_hud() -> void:
	ammo_changed.emit(
		municao_no_pente,
		municao_reserva
	)

	var hud_node: Node = get_tree().get_first_node_in_group("HUD")

	if hud_node != null and hud_node.has_method("atualizar_municao"):
		hud_node.call(
			"atualizar_municao",
			municao_no_pente,
			municao_reserva
		)


# ==================================================
# IDENTIFICAÇÃO DE INIMIGOS
# ==================================================

func obter_inimigo(obj: Object) -> Node:
	if obj == null or not (obj is Node):
		return null

	var node: Node = obj as Node

	if node is Enemy or node.is_in_group("Enemy"):
		return node

	if node.owner != null and (
		node.owner is Enemy or node.owner.is_in_group("Enemy")
	):
		return node.owner

	var atual: Node = node.get_parent()

	while atual != null:
		if atual is Enemy or atual.is_in_group("Enemy"):
			return atual

		atual = atual.get_parent()

	return null


func obter_photo_target(obj: Object) -> PhotoTarget:
	if obj == null or not (obj is Node):
		return null

	var atual: Node = obj as Node

	while atual != null:
		if atual is PhotoTarget:
			return atual as PhotoTarget

		atual = atual.get_parent()

	return null


func eliminar_inimigo(inimigo: Node) -> void:
	if inimigo.has_method("take_damage"):
		inimigo.call("take_damage", 1)
	else:
		inimigo.queue_free()


# ==================================================
# FÍSICA E OBJETOS
# ==================================================

func empurrar_movel(
	movel: RigidBody3D,
	ponto_impacto: Vector3
) -> void:

	movel.sleeping = false

	var direcao: Vector3 = (
		ponto_impacto - global_position
	).normalized()

	direcao = (
		direcao + Vector3.UP * impulso_vertical
	).normalized()

	var ponto_relativo: Vector3 = (
		ponto_impacto - movel.global_position
	)

	movel.apply_impulse(
		direcao * forca_tiro,
		ponto_relativo
	)


# ==================================================
# RAYCAST
# ==================================================

func check_raycast(
	final_pos: Vector3,
	origem_pos: Vector3 = Vector3.INF
) -> Dictionary:

	var inicio: Vector3 = (
		global_position if origem_pos == Vector3.INF else origem_pos
	)

	var space_state: PhysicsDirectSpaceState3D = (
		get_world_3d().direct_space_state
	)

	var query: PhysicsRayQueryParameters3D = (
		PhysicsRayQueryParameters3D.create(
			inicio,
			final_pos,
			ray_mask
		)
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
