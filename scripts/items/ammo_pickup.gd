class_name AmmoPickup
extends Area3D

@export var quantidade_municao: int = 8
@export var quantidade_fotos: int = 3
@export var velocidade_rotacao: float = 2.5
@export var som_coleta: AudioStreamPlayer
@export var variacao_pitch: float = 0.08

var coletado: bool = false

func _ready() -> void:
	if som_coleta == null:
		for filho: Node in find_children("*", "AudioStreamPlayer", true, false):
			som_coleta = filho as AudioStreamPlayer
			break

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	if not coletado:
		rotate_y(velocidade_rotacao * delta)

func _on_body_entered(body: Node3D) -> void:
	if coletado:
		return

	if not (body is Player or body.is_in_group("Player")):
		return

	var adicionou: bool = false

	var alvo_arma: Node = _encontrar_no_com_metodo(body, "adicionar_municao")
	if alvo_arma != null:
		adicionou = bool(alvo_arma.call("adicionar_municao", quantidade_municao))

	var alvo_camera: Node = _encontrar_no_com_metodo(body, "adicionar_fotos")
	if alvo_camera != null:
		if bool(alvo_camera.call("adicionar_fotos", quantidade_fotos)):
			adicionou = true

	# Só some se reabasteceu balas ou fotos.
	if not adicionou:
		return

	coletar()

func coletar() -> void:
	coletado = true
	visible = false
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)

	if som_coleta != null and som_coleta.stream != null:
		som_coleta.pitch_scale = randf_range(1.0 - variacao_pitch, 1.0 + variacao_pitch)
		som_coleta.play()
		await som_coleta.finished

	queue_free()

func _encontrar_no_com_metodo(jogador: Node, metodo: StringName) -> Node:
	if jogador.has_method(metodo):
		return jogador

	for filho: Node in jogador.find_children("*", "Node", true, false):
		if filho.has_method(metodo):
			return filho

	return null
