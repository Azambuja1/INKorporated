
extends Node3D

signal ammo_changed(no_pente: int, na_reserva: int)

@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var sprite: AnimatedSprite2D = $Arma/Control/AnimatedSprite2D
@onready var hit_box: Area3D = $Hit

@export_flags_3d_physics var ray_mask: int = 1

@export_group("Munição e Recarga")
@export var capacidade_pente: int = 8
@export var municao_reserva_maxima: int = 30
@export var tempo_recarga: float = 0.8

@export_group("Combate e Física")
@export var forca_tiro: float = 18.0
@export var impulso_vertical: float = 0.25
@export var alcance_tiro: float = 30.0
@export var cena_marca_tinta: PackedScene

@export_group("Áudio")
@export var som_tiro: AudioStreamPlayer
@export var variacao_pitch: float = 0.08

var municao_no_pente: int = 0
var municao_reserva: int = 0

var camera_mode_active: bool = false
var is_shooting: bool = false
var is_reloading: bool = false
var is_pulling: bool = false


func _ready() -> void:
	municao_no_pente = capacidade_pente
	municao_reserva = municao_reserva_maxima

	animation.play("idle")
	sprite.visible = true

	if som_tiro == null:
		for filho: Node in find_children("*", "AudioStreamPlayer", true, false):
			som_tiro = filho as AudioStreamPlayer
			break

	call_deferred("_notificar_hud")
	tocar_pull_inicial()


func _physics_process(_delta: float) -> void:
	# Impede ações enquanto a câmera fotográfica estiver ativa.
	if camera_mode_active:
		return

	# Impede ações durante animações.
	if is_shooting or is_reloading or is_pulling:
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


func tocar_pull_inicial() -> void:
	if not animation.has_animation("pull"):
		return

	is_pulling = true
	animation.play("pull")
	await animation.animation_finished

	if not is_inside_tree():
		return

	is_pulling = false

	if not camera_mode_active and not is_shooting and not is_reloading:
		animation.play("idle")


# ==================================================
# SISTEMA DE DISPARO
# ==================================================

func shoot() -> void:
	if is_shooting or is_reloading or is_pulling:
		return

	if camera_mode_active or municao_no_pente <= 0:
		return

	is_shooting = true

	municao_no_pente = maxi(municao_no_pente - 1, 0)
	_notificar_hud()

	tocar_som_tiro()
	alertar_inimigos_por_disparo()

	var hud_node: Node = get_tree().get_first_node_in_group("HUD")

	if hud_node != null and hud_node.has_method("pulsar_mira"):
		hud_node.call("pulsar_mira")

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
	var destrutivel_frente: Node = obter_destrutivel(collider_frente)

	if inimigo_frente != null:
		if res_frente.has("position") and inimigo_frente.has_method("adicionar_marca_tinta"):
			inimigo_frente.call(
				"adicionar_marca_tinta",
				res_frente["position"] as Vector3,
				cena_marca_tinta
			)

		eliminar_inimigo(inimigo_frente)
		acertou_alvo = true

	elif alvo_foto_frente != null:
		# Entidade fotografável (civil ou inimigo disfarçado).
		alvo_foto_frente.take_damage(1)
		acertou_alvo = true

	elif destrutivel_frente != null:
		if res_frente.has("position") and res_frente.has("normal"):
			criar_marca_cenario(
				res_frente["position"] as Vector3,
				res_frente["normal"] as Vector3,
				collider_frente
			)

		destrutivel_frente.call("take_damage", 1)
		acertou_alvo = true

	elif collider_frente is RigidBody3D:
		var movel_frente: RigidBody3D = collider_frente as RigidBody3D

		var ponto_frente: Vector3 = (
			res_frente["position"] as Vector3
			if res_frente.has("position")
			else movel_frente.global_position
		)

		if res_frente.has("normal"):
			criar_marca_cenario(
				ponto_frente,
				res_frente["normal"] as Vector3,
				movel_frente
			)

		empurrar_movel(movel_frente, ponto_frente)
		acertou_alvo = true

	elif collider_frente != null and res_frente.has("position") and res_frente.has("normal"):
		criar_marca_cenario(
			res_frente["position"] as Vector3,
			res_frente["normal"] as Vector3,
			collider_frente
		)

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
				if res.has("position") and inimigo_alvo.has_method("adicionar_marca_tinta"):
					inimigo_alvo.call(
						"adicionar_marca_tinta",
						res["position"] as Vector3,
						cena_marca_tinta
					)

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

				if res.has("normal"):
					criar_marca_cenario(
						ponto,
						res["normal"] as Vector3,
						movel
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

					if res_movel.has("normal"):
						criar_marca_cenario(
							ponto_area,
							res_movel["normal"] as Vector3,
							movel_area
						)

					empurrar_movel(movel_area, ponto_area)
					break

	# --------------------------------------------------
	# 4. ANIMAÇÃO DO DISPARO
	# --------------------------------------------------

	if animation.has_animation("shoot"):
		animation.play("shoot")
		await animation.animation_finished

	if not is_inside_tree():
		return

	is_shooting = false


# ==================================================
# MARCAS DE TINTA NO CENÁRIO
# ==================================================

func criar_marca_cenario(ponto: Vector3, normal: Vector3, alvo: Object) -> void:
	if cena_marca_tinta == null or normal.length_squared() < 0.001:
		return

	var marca: Node3D = cena_marca_tinta.instantiate() as Node3D

	if marca == null:
		return

	var normal_dir: Vector3 = normal.normalized()

	var pai: Node = (
		alvo as Node
		if alvo is RigidBody3D
		else get_tree().current_scene
	)

	if pai == null:
		marca.queue_free()
		return

	pai.add_child(marca)

	marca.global_position = ponto + normal_dir * randf_range(0.012, 0.022)

	var up_ref: Vector3 = (
		Vector3.FORWARD
		if absf(normal_dir.dot(Vector3.UP)) > 0.99
		else Vector3.UP
	)

	marca.look_at(
		marca.global_position + normal_dir,
		up_ref,
		true
	)

	marca.rotate_object_local(
		Vector3.BACK,
		randf_range(0.0, TAU)
	)

	if marca.has_method("registrar_no_cenario"):
		marca.call("registrar_no_cenario")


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
	if is_reloading or is_shooting or is_pulling or camera_mode_active:
		return

	if municao_no_pente >= capacidade_pente or municao_reserva <= 0:
		return

	is_reloading = true

	if animation.has_animation("pull"):
		animation.play("pull")
		await animation.animation_finished
	else:
		await get_tree().create_timer(tempo_recarga).timeout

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
	if municao_reserva >= municao_reserva_maxima or quantidade <= 0:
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


# ==================================================
# IDENTIFICAÇÃO DE ENTIDADES FOTOGRAFÁVEIS
# ==================================================

func obter_photo_target(obj: Object) -> PhotoTarget:
	if obj == null or not (obj is Node):
		return null

	var atual: Node = obj as Node

	while atual != null:
		if atual is PhotoTarget:
			return atual as PhotoTarget

		atual = atual.get_parent()

	return null


# ==================================================
# IDENTIFICAÇÃO DE OBJETOS DESTRUTÍVEIS
# ==================================================

func obter_destrutivel(obj: Object) -> Node:
	if obj == null or not (obj is Node):
		return null

	var node: Node = obj as Node

	if node.has_method("take_damage") and not (node is Player):
		return node

	if node.owner != null:
		if node.owner.has_method("take_damage") and not (node.owner is Player):
			return node.owner

	var atual: Node = node.get_parent()

	while atual != null:
		if atual.has_method("take_damage") and not (atual is Player):
			return atual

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
