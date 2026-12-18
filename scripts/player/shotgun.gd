extends "res://scripts/player/pistol.gd"

const QUADROS_PADRAO: Array[Texture2D] = [
	preload("res://assets/gun/shotgun/shotgun1.png"),
	preload("res://assets/gun/shotgun/shotgun2.png"),
	preload("res://assets/gun/shotgun/shotgun3.png"),
	preload("res://assets/gun/shotgun/shotgun2.png")
]

@export_group("Shotgun")
@export_range(1, 15, 2) var quantidade_gotas: int = 7
@export_range(0.0, 20.0, 0.5) var dispersao: float = 7.0
@export var quadros_tiro: Array[Texture2D] = []
@export var sprite_repouso: Texture2D
@export_range(0.2, 2.0, 0.05) var tempo_disparo: float = 0.8

@export_group("Visual")
@export_range(0.1, 0.9, 0.05) var altura_visual: float = 0.65
@export var ajuste_visual: Vector2 = Vector2.ZERO


func _ready() -> void:
	configurar_animacoes()
	super._ready()


# ==================================================
# ANIMAÇÕES E POSICIONAMENTO
# ==================================================

func configurar_animacoes() -> void:
	var texturas: Array[Texture2D] = quadros_tiro

	if texturas.is_empty() or texturas.has(null):
		texturas = QUADROS_PADRAO.duplicate()

	var repouso: Texture2D = (
		sprite_repouso 
		if sprite_repouso != null 
		else texturas[0]
	)

	var frames := SpriteFrames.new()

	frames.remove_animation(&"default")

	frames.add_animation(&"idle")
	frames.add_frame(&"idle", repouso)

	frames.add_animation(&"shoot")
	frames.set_animation_loop(&"shoot", false)

	for textura: Texture2D in texturas:
		frames.add_frame(&"shoot", textura)

	sprite.sprite_frames = frames
	sprite.animation = &"idle"

	posicionar_sprite(texturas, repouso)

	var biblioteca := AnimationLibrary.new()

	var idle := criar_animacao(&"idle", 0.1, 1)

	idle.loop_mode = Animation.LOOP_LINEAR

	biblioteca.add_animation(&"idle", idle)

	biblioteca.add_animation(
		&"shoot",
		criar_animacao(
			&"shoot", 
			tempo_disparo, 
			texturas.size()
		)
	)

	# Animação de recarga.
	var recarga := criar_animacao(
		&"idle", tempo_recarga, 1
	)

	var trilha := recarga.add_track(
		Animation.TYPE_VALUE
	)

	recarga.track_set_path(
		trilha,
		NodePath("Arma/Control/AnimatedSprite2D:position")
	)

	var posicao := sprite.position

	recarga.track_insert_key(
		trilha, 0.0, posicao
	)

	recarga.track_insert_key(
		trilha,
		tempo_recarga * 0.45,
		posicao + Vector2(0, 160)
	)

	recarga.track_insert_key(
		trilha, tempo_recarga, posicao
	)

	biblioteca.add_animation(&"pull", recarga)

	animation.remove_animation_library(&"")
	animation.add_animation_library(&"", biblioteca)


func posicionar_sprite(
	texturas: Array[Texture2D],
	repouso: Texture2D
) -> void:

	var controle: Control = $Arma/Control

	# Centraliza a arma na parte inferior da tela.
	controle.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_BOTTOM
	)

	controle.offset_left = 0
	controle.offset_top = 0
	controle.offset_right = 0
	controle.offset_bottom = 0

	sprite.centered = true
	sprite.offset = Vector2.ZERO

	var tamanho := repouso.get_size()

	for textura: Texture2D in texturas:
		tamanho = tamanho.max(textura.get_size())

	var tela := get_viewport().get_visible_rect().size

	var fator := minf(
		tela.y * altura_visual / tamanho.y,
		tela.x * 0.75 / tamanho.x
	)

	sprite.scale = Vector2.ONE * fator

	# Centraliza somente a parte visível do sprite.
	var area := repouso.get_image().get_used_rect()

	var centro_visivel := (
		area.position.x + area.size.x * 0.5
	)

	var ajuste_x := (
		repouso.get_width() * 0.5 - centro_visivel
	) * fator

	sprite.position = Vector2(
		ajuste_x,
		-tamanho.y * fator * 0.5
	) + ajuste_visual


func criar_animacao(
	nome: StringName, 
	duracao: float, 
	total_quadros: int
) -> Animation:

	var anim := Animation.new()
	anim.length = duracao

	var trilha_nome := anim.add_track(
		Animation.TYPE_VALUE
	)

	anim.track_set_path(
		trilha_nome,
		NodePath("Arma/Control/AnimatedSprite2D:animation")
	)

	anim.value_track_set_update_mode(
		trilha_nome, 
		Animation.UPDATE_DISCRETE
	)

	anim.track_insert_key(
		trilha_nome, 0.0, nome
	)

	var trilha_frame := anim.add_track(
		Animation.TYPE_VALUE
	)

	anim.track_set_path(
		trilha_frame,
		NodePath("Arma/Control/AnimatedSprite2D:frame")
	)

	anim.value_track_set_update_mode(
		trilha_frame, 
		Animation.UPDATE_DISCRETE
	)

	for i in range(total_quadros):

		var tempo := (
			duracao * float(i) 
			/ float(total_quadros)
		)

		anim.track_insert_key(
			trilha_frame, tempo, i
		)

	return anim


# ==================================================
# DISPARO
# ==================================================

func shoot() -> void:

	if is_shooting or is_reloading or is_pulling:
		return

	if camera_mode_active or municao_no_pente <= 0:
		return

	is_shooting = true
	municao_no_pente -= 1

	_notificar_hud()
	tocar_som_tiro()
	alertar_inimigos_por_disparo()

	var hud_node := get_tree().get_first_node_in_group(
		"HUD"
	)

	if hud_node != null and hud_node.has_method("pulsar_mira"):
		hud_node.call("pulsar_mira")

	var cam := get_viewport().get_camera_3d()

	var origem := (
		cam.global_position 
		if cam != null 
		else global_position
	)

	var base := (
		cam.global_basis 
		if cam != null 
		else global_basis
	)

	var abertura := tan(deg_to_rad(dispersao))

	var impactos: Array[Dictionary] = []

	for i in range(quantidade_gotas):

		var desvio := Vector2.ZERO

		if i > 0:

			var angulo := (
				TAU * float(i - 1) 
				/ float(quantidade_gotas - 1)
			)

			desvio = Vector2(
				cos(angulo), 
				sin(angulo)
			) * abertura

		var direcao := (
			-base.z 
			+ base.x * desvio.x 
			+ base.y * desvio.y
		).normalized()

		var impacto := check_raycast(
			origem + direcao * alcance_tiro,
			origem
		)

		if not impacto.is_empty():
			impactos.append(impacto)

	processar_impactos(impactos)

	animation.play(&"shoot")
	await animation.animation_finished

	if not is_inside_tree():
		return

	is_shooting = false
	animation.play(&"idle")


# ==================================================
# IMPACTOS E DANOS
# ==================================================

func processar_impactos(
	impactos: Array[Dictionary]
) -> void:

	var danos: Dictionary = {}
	var empurroes: Dictionary = {}

	for impacto: Dictionary in impactos:

		var collider := impacto.get("collider") as Object

		if not is_instance_valid(collider):
			continue

		var ponto: Vector3 = impacto["position"]
		var normal: Vector3 = impacto["normal"]

		var inimigo := obter_inimigo(collider)
		var alvo_foto := obter_photo_target(collider)
		var destrutivel := obter_destrutivel(collider)

		if inimigo != null:

			if inimigo.has_method("adicionar_marca_tinta"):

				inimigo.call(
					"adicionar_marca_tinta",
					ponto,
					cena_marca_tinta
				)

			danos[inimigo] = danos.get(inimigo, 0) + 1

		elif alvo_foto != null:

			danos[alvo_foto] = 1

		else:

			criar_marca_cenario(
				ponto, normal, collider
			)

			if destrutivel != null:

				danos[destrutivel] = (
					danos.get(destrutivel, 0) + 1
				)

			elif collider is RigidBody3D:

				empurroes[collider] = ponto

	for alvo: Object in danos:

		if not is_instance_valid(alvo):
			continue

		if alvo.has_method("take_damage"):
			alvo.call("take_damage", danos[alvo])
		else:
			alvo.queue_free()

	for corpo: RigidBody3D in empurroes:

		if is_instance_valid(corpo):

			empurrar_movel(
				corpo, empurroes[corpo]
			)
