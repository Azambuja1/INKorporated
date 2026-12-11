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
@export var cena_marca_tinta: PackedScene

@export_group("Áudio")
@export var som_tiro: AudioStreamPlayer
@export var variacao_pitch: float = 0.08

var municao_no_pente: int = 0
var municao_reserva: int = 0
var is_shooting: bool = false
var is_reloading: bool = false
var is_pulling: bool = false

func _ready() -> void:
	municao_no_pente = capacidade_pente
	municao_reserva = municao_reserva_maxima

	if som_tiro == null:
		for filho: Node in find_children("*", "AudioStreamPlayer", true, false):
			som_tiro = filho as AudioStreamPlayer
			break

	call_deferred("_notificar_hud")
	tocar_pull_inicial()

func _physics_process(_delta: float) -> void:
	if is_shooting or is_reloading or is_pulling:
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

func tocar_pull_inicial() -> void:
	if not animation.has_animation("pull"):
		return

	is_pulling = true
	animation.play("pull")
	await animation.animation_finished
	is_pulling = false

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
	var destrutivel_frente: Node = obter_destrutivel(collider_frente)

	if inimigo_frente != null:
		if res_frente.has("position") and inimigo_frente.has_method("adicionar_marca_tinta"):
			inimigo_frente.call("adicionar_marca_tinta", res_frente["position"] as Vector3, cena_marca_tinta)
		eliminar_inimigo(inimigo_frente)
		acertou_alvo = true
	elif destrutivel_frente != null:
		if res_frente.has("position") and res_frente.has("normal"):
			criar_marca_cenario(res_frente["position"] as Vector3, res_frente["normal"] as Vector3, collider_frente)
		destrutivel_frente.call("take_damage", 1)
		acertou_alvo = true
	elif collider_frente is RigidBody3D:
		var movel_frente: RigidBody3D = collider_frente as RigidBody3D
		var ponto_frente: Vector3 = res_frente["position"] as Vector3 if res_frente.has("position") else movel_frente.global_position
		if res_frente.has("normal"):
			criar_marca_cenario(ponto_frente, res_frente["normal"] as Vector3, movel_frente)
		empurrar_movel(movel_frente, ponto_frente)
		acertou_alvo = true
	elif collider_frente != null and res_frente.has("position") and res_frente.has("normal"):
		criar_marca_cenario(res_frente["position"] as Vector3, res_frente["normal"] as Vector3, collider_frente)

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
				if res.has("position") and inimigo_alvo.has_method("adicionar_marca_tinta"):
					inimigo_alvo.call("adicionar_marca_tinta", res["position"] as Vector3, cena_marca_tinta)
				eliminar_inimigo(inimigo_alvo)
				break

	animation.play("shoot")
	await animation.animation_finished
	is_shooting = false

func criar_marca_cenario(ponto: Vector3, normal: Vector3, alvo: Object) -> void:
	if cena_marca_tinta == null or normal.length_squared() < 0.001:
		return

	var marca: Node3D = cena_marca_tinta.instantiate() as Node3D
	if marca == null:
		return

	var normal_dir: Vector3 = normal.normalized()
	var pai: Node = alvo as Node if alvo is RigidBody3D else get_tree().current_scene
	if pai == null:
		marca.queue_free()
		return

	pai.add_child(marca)

	# Deslocamento leve na normal evita Z-fighting contra a parede e entre marcas sobrepostas
	marca.global_position = ponto + normal_dir * randf_range(0.012, 0.022)

	# Evita erro do look_at quando o tiro acerta o chão ou teto (normal paralela a Vector3.UP)
	var up_ref: Vector3 = Vector3.FORWARD if absf(normal_dir.dot(Vector3.UP)) > 0.99 else Vector3.UP
	marca.look_at(marca.global_position + normal_dir, up_ref, true)
	marca.rotate_object_local(Vector3.BACK, randf_range(0.0, TAU))

	if marca.has_method("registrar_no_cenario"):
		marca.call("registrar_no_cenario")

func tocar_som_tiro() -> void:
	if som_tiro == null or som_tiro.stream == null:
		return

	som_tiro.pitch_scale = randf_range(1.0 - variacao_pitch, 1.0 + variacao_pitch)
	som_tiro.play()

func reload() -> void:
	if is_reloading or municao_no_pente >= capacidade_pente or municao_reserva <= 0:
		return

	is_reloading = true

	if animation.has_animation("pull"):
		animation.play("pull")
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

func obter_destrutivel(obj: Object) -> Node:
	if obj == null or not (obj is Node):
		return null

	var node: Node = obj as Node
	if node.has_method("take_damage") and not (node is Player):
		return node

	if node.owner != null and node.owner.has_method("take_damage") and not (node.owner is Player):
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
