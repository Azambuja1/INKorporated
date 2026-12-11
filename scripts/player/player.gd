
class_name Player
extends CharacterBody3D

signal stamina_changed(atual: float, maxima: float, exausto: bool, correndo: bool)
signal health_changed(atual: int, maxima: int)
signal player_died

const DEACCEL: float = 55.0

@onready var head: Node3D = $Head

@export_group("Movimentação")
@export var velocidade_andar: float = 3.0
@export var velocidade_correr: float = 5.8
@export var aceleracao_corrida: float = 30.0
@export var forca_empurrao: float = 0.6

@export_group("Vida e Dano")
@export var vida_maxima: int = 3
@export var tempo_invencibilidade: float = 2.0
@export var reiniciar_ao_morrer: bool = true

@export_group("Estamina")
@export var estamina_maxima: float = 100.0
@export var gasto_estamina_por_seg: float = 28.0
@export var regen_estamina_por_seg: float = 18.0
@export var atraso_regen: float = 1.0
@export var estamina_minima_pos_exausto: float = 25.0

@export_group("Head Bob e Passos")
@export var camera: Camera3D
@export var som_passos: AudioStreamPlayer
@export var frequencia_bob: float = 2.4
@export var multiplicador_freq_corrida: float = 1.2
@export var amplitude_vertical: float = 0.028
@export var amplitude_horizontal: float = 0.038
@export var inclinacao_lateral_bob: float = 0.85
@export var inclinacao_vertical_bob: float = 0.0
@export var multiplicador_amp_corrida: float = 1.4
@export var suavizacao_retorno: float = 10.0
@export var variacao_pitch: float = 0.1
@export var bonus_pitch_corrida: float = 0.18
@export var tempo_fade_parada: float = 0.18

@export_group("Câmera e Mira")
@export var sensibilidade_mouse: float = 0.1
@export_range(10.0, 89.0) var limite_vertical: float = 85.0

var cur_speed: float = 0.0
var esta_correndo: bool = false
var estamina_atual: float = 100.0
var exausto: bool = false
var tempo_sem_correr: float = 0.0

var vida_atual: int = 3
var tempo_restante_invencibilidade: float = 0.0
var esta_morto: bool = false

var camera_pos_inicial: Vector3 = Vector3.ZERO
var camera_rotacao_inicial: Vector3 = Vector3.ZERO

var pitch_camera: float = 0.0
var bob_tempo: float = 0.0
var bob_pitch_atual: float = 0.0
var bob_roll_atual: float = 0.0

var pode_tocar_passo: bool = true
var volume_inicial_db: float = 0.0
var fade_tween: Tween = null


func _ready() -> void:
	add_to_group("Player")
	add_to_group("player")

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	estamina_atual = estamina_maxima
	vida_atual = vida_maxima

	# Localiza a câmera automaticamente caso não tenha sido
	# atribuída pelo Inspector.
	if camera == null:
		for filho: Node in find_children("*", "Camera3D", true, false):
			camera = filho as Camera3D
			break

	if camera != null:
		camera_pos_inicial = camera.position
		camera_rotacao_inicial = camera.rotation_degrees

		if head != null:
			pitch_camera = head.rotation_degrees.x
		else:
			pitch_camera = camera.rotation_degrees.x

	# Localiza o som dos passos automaticamente.
	if som_passos == null:
		for filho: Node in find_children("*", "AudioStreamPlayer", true, false):
			som_passos = filho as AudioStreamPlayer
			break

	if som_passos != null:
		volume_inicial_db = som_passos.volume_db

	call_deferred("_notificar_hud_estamina")
	call_deferred("_notificar_hud_vida", false)


# ==================================================
# CONTROLE DA CÂMERA
# ==================================================

func _input(event: InputEvent) -> void:
	if esta_morto:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mouse_event: InputEventMouseMotion = event as InputEventMouseMotion

		# Rotação horizontal do jogador.
		rotation_degrees.y -= mouse_event.relative.x * sensibilidade_mouse

		# Rotação vertical da cabeça.
		if head != null:
			head.rotation_degrees.x = clampf(
				head.rotation_degrees.x - mouse_event.relative.y * sensibilidade_mouse,
				-limite_vertical,
				limite_vertical
			)

			pitch_camera = head.rotation_degrees.x

		# Alternativa caso não exista um nó Head.
		elif camera != null:
			pitch_camera = clampf(
				pitch_camera - mouse_event.relative.y * sensibilidade_mouse,
				-limite_vertical,
				limite_vertical
			)

			camera.rotation_degrees.x = pitch_camera + bob_pitch_atual


# ==================================================
# MOVIMENTAÇÃO
# ==================================================

func _physics_process(delta: float) -> void:
	if esta_morto:
		return

	if tempo_restante_invencibilidade > 0.0:
		tempo_restante_invencibilidade = maxf(
			tempo_restante_invencibilidade - delta,
			0.0
		)

	if not is_on_floor():
		velocity += get_gravity() * delta

	var input_direction: Vector2 = Input.get_vector(
		"A",
		"D",
		"S",
		"W"
	)

	var move_direction: Vector3 = (
		transform.basis *
		Vector3(input_direction.x, 0.0, -input_direction.y)
	).normalized()

	# Verifica se o jogador está tentando correr.
	var segurando_shift: bool = (
		Input.is_action_pressed("sprint")
		if InputMap.has_action("sprint")
		else Input.is_physical_key_pressed(KEY_SHIFT)
	)

	var tentando_correr: bool = (
		segurando_shift and move_direction.length_squared() > 0.001
	)

	atualizar_estamina(delta, tentando_correr)

	# Movimento com aceleração.
	if move_direction.length_squared() > 0.001:
		var velocidade_alvo: float = (
			velocidade_correr if esta_correndo else velocidade_andar
		)

		cur_speed = move_toward(
			cur_speed,
			velocidade_alvo,
			aceleracao_corrida * delta
		)

		velocity.x = cur_speed * move_direction.x
		velocity.z = cur_speed * move_direction.z

	else:
		cur_speed = 0.0

		velocity.x = move_toward(
			velocity.x,
			0.0,
			DEACCEL * delta
		)

		velocity.z = move_toward(
			velocity.z,
			0.0,
			DEACCEL * delta
		)

	# Guarda a velocidade horizontal antes das colisões.
	var vel_horizontal: Vector3 = Vector3(
		velocity.x,
		0.0,
		velocity.z
	)

	move_and_slide()

	atualizar_head_bob(delta)

	# Verifica colisões com inimigos e objetos físicos.
	for i: int in get_slide_collision_count():
		var colisao: KinematicCollision3D = get_slide_collision(i)
		var objeto: Object = colisao.get_collider()

		# Colisão com inimigos.
		var inimigo: Node = obter_inimigo(objeto)

		if inimigo != null:
			var causa_dano: bool = bool(
				_obter_valor_propriedade(
					inimigo,
					"dano_por_contato",
					false
				)
			)

			if causa_dano:
				var dano: int = int(
					_obter_valor_propriedade(
						inimigo,
						"dano_ataque",
						1
					)
				)

				do_damage(maxi(dano, 1))

		# Colisão com objetos físicos.
		elif objeto is RigidBody3D:
			# Ignora colisões ao pisar em cima do objeto.
			if colisao.get_normal().y > 0.7:
				continue

			var direcao: Vector3 = -colisao.get_normal()
			direcao.y = 0.0

			if direcao.length_squared() > 0.001:
				direcao = direcao.normalized()

				var velocidade_impacto: float = vel_horizontal.dot(direcao)

				if velocidade_impacto > 0.1:
					var impulso: Vector3 = (
						direcao *
						velocidade_impacto *
						forca_empurrao
					)

					var movel: RigidBody3D = objeto as RigidBody3D
					movel.apply_central_impulse(impulso)


# ==================================================
# IDENTIFICAÇÃO DE INIMIGOS
# ==================================================

func obter_inimigo(obj: Object) -> Node:
	if obj == null or not (obj is Node):
		return null

	var node: Node = obj as Node

	if node.is_in_group("Enemy"):
		return node

	if node.owner != null and node.owner.is_in_group("Enemy"):
		return node.owner

	var atual: Node = node.get_parent()

	while atual != null:
		if atual.is_in_group("Enemy"):
			return atual

		atual = atual.get_parent()

	return null


func _obter_valor_propriedade(
	obj: Object,
	nome: StringName,
	valor_padrao: Variant
) -> Variant:
	if obj == null:
		return valor_padrao

	for propriedade: Dictionary in obj.get_property_list():
		if StringName(str(propriedade.get("name", ""))) == nome:
			return obj.get(nome)

	return valor_padrao


# ==================================================
# VIDA E DANO
# ==================================================

func do_damage(dano: int = 1) -> void:
	if esta_morto or tempo_restante_invencibilidade > 0.0 or dano <= 0:
		return

	vida_atual = maxi(vida_atual - dano, 0)

	_notificar_hud_vida(true)

	if vida_atual <= 0:
		morrer()
	else:
		tempo_restante_invencibilidade = tempo_invencibilidade


func take_damage(dano: int = 1) -> void:
	do_damage(dano)


func morrer() -> void:
	if esta_morto:
		return

	esta_morto = true
	esta_correndo = false
	velocity = Vector3.ZERO

	parar_som_passo()

	player_died.emit()

	var hud_node: Node = get_tree().get_first_node_in_group("HUD")

	if hud_node != null and hud_node.has_method("escurecer_morte"):
		hud_node.call("escurecer_morte")

	if reiniciar_ao_morrer:
		await get_tree().create_timer(0.8).timeout

		if is_inside_tree():
			get_tree().reload_current_scene()


func _notificar_hud_vida(piscar: bool) -> void:
	health_changed.emit(vida_atual, vida_maxima)

	var hud_node: Node = get_tree().get_first_node_in_group("HUD")

	if hud_node == null:
		return

	if hud_node.has_method("atualizar_vida"):
		hud_node.call(
			"atualizar_vida",
			vida_atual,
			vida_maxima
		)

	if piscar and hud_node.has_method("piscar_dano"):
		hud_node.call("piscar_dano")


# ==================================================
# ESTAMINA E CORRIDA
# ==================================================

func atualizar_estamina(delta: float, tentando_correr: bool) -> void:
	var estamina_anterior: float = estamina_atual
	var exausto_anterior: bool = exausto
	var correndo_anterior: bool = esta_correndo

	if tentando_correr and not exausto and estamina_atual > 0.0:
		esta_correndo = true
		tempo_sem_correr = 0.0

		estamina_atual = maxf(
			estamina_atual - gasto_estamina_por_seg * delta,
			0.0
		)

		if estamina_atual <= 0.0:
			exausto = true
			esta_correndo = false

	else:
		esta_correndo = false
		tempo_sem_correr += delta

		if tempo_sem_correr >= atraso_regen and estamina_atual < estamina_maxima:
			estamina_atual = minf(
				estamina_atual + regen_estamina_por_seg * delta,
				estamina_maxima
			)

			if exausto and estamina_atual >= estamina_minima_pos_exausto:
				exausto = false

	if (
		not is_equal_approx(estamina_atual, estamina_anterior)
		or exausto != exausto_anterior
		or esta_correndo != correndo_anterior
	):
		_notificar_hud_estamina()


func _notificar_hud_estamina() -> void:
	stamina_changed.emit(
		estamina_atual,
		estamina_maxima,
		exausto,
		esta_correndo
	)

	var hud_node: Node = get_tree().get_first_node_in_group("HUD")

	if hud_node != null and hud_node.has_method("atualizar_estamina"):
		hud_node.call(
			"atualizar_estamina",
			estamina_atual,
			estamina_maxima,
			exausto,
			esta_correndo
		)


# ==================================================
# HEAD BOB
# ==================================================

func atualizar_head_bob(delta: float) -> void:
	if camera == null:
		return

	var vel_real: Vector3 = get_real_velocity()

	var velocidade_plana: float = Vector2(
		vel_real.x,
		vel_real.z
	).length()

	if is_on_floor() and velocidade_plana > 0.2:
		var mult_freq: float = (
			multiplicador_freq_corrida if esta_correndo else 1.0
		)

		var mult_amp: float = (
			multiplicador_amp_corrida if esta_correndo else 1.0
		)

		bob_tempo += delta * velocidade_plana * frequencia_bob * mult_freq

		var seno: float = sin(bob_tempo)
		var cosseno: float = cos(bob_tempo * 0.5)

		var alvo_pos: Vector3 = camera_pos_inicial + Vector3(
			cosseno * amplitude_horizontal * mult_amp,
			seno * amplitude_vertical * mult_amp,
			0.0
		)

		var alvo_roll: float = (
			-cosseno * inclinacao_lateral_bob * mult_amp
		)

		var alvo_pitch: float = (
			seno * inclinacao_vertical_bob * mult_amp
		)

		var fator_suavizacao: float = minf(delta * 22.0, 1.0)

		camera.position = camera.position.lerp(
			alvo_pos,
			fator_suavizacao
		)

		bob_roll_atual = lerpf(
			bob_roll_atual,
			alvo_roll,
			fator_suavizacao
		)

		bob_pitch_atual = lerpf(
			bob_pitch_atual,
			alvo_pitch,
			fator_suavizacao
		)

		# Toca o som dos passos.
		if seno < -0.9 and pode_tocar_passo:
			tocar_som_passo()
			pode_tocar_passo = false

		elif seno > 0.0:
			pode_tocar_passo = true

	else:
		bob_tempo = 0.0
		pode_tocar_passo = true

		parar_som_passo()

		var fator_retorno: float = minf(
			delta * suavizacao_retorno,
			1.0
		)

		camera.position = camera.position.lerp(
			camera_pos_inicial,
			fator_retorno
		)

		bob_roll_atual = lerpf(
			bob_roll_atual,
			0.0,
			fator_retorno
		)

		bob_pitch_atual = lerpf(
			bob_pitch_atual,
			0.0,
			fator_retorno
		)

	# O olhar vertical é controlado pelo Head.
	# A câmera recebe apenas o movimento do head bob.
	if head != null:
		camera.rotation_degrees.x = (
			camera_rotacao_inicial.x + bob_pitch_atual
		)
	else:
		camera.rotation_degrees.x = (
			pitch_camera + bob_pitch_atual
		)

	camera.rotation_degrees.z = (
		camera_rotacao_inicial.z + bob_roll_atual
	)


# ==================================================
# ÁUDIO DOS PASSOS
# ==================================================

func tocar_som_passo() -> void:
	if som_passos == null or som_passos.stream == null:
		return

	if fade_tween != null and fade_tween.is_running():
		fade_tween.kill()

	var pitch_base: float = (
		1.0 + bonus_pitch_corrida
		if esta_correndo
		else 1.0
	)

	som_passos.volume_db = volume_inicial_db

	som_passos.pitch_scale = randf_range(
		pitch_base - variacao_pitch,
		pitch_base + variacao_pitch
	)

	som_passos.play()


func parar_som_passo() -> void:
	if som_passos == null or not som_passos.playing:
		return

	if fade_tween != null and fade_tween.is_running():
		return

	fade_tween = create_tween()

	fade_tween.tween_property(
		som_passos,
		"volume_db",
		-40.0,
		tempo_fade_parada
	)

	fade_tween.tween_callback(som_passos.stop)
