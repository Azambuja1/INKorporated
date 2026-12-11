class_name AmmoPickup
extends Area3D

@export var quantidade_municao: int = 8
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

	var alvo_arma: Node = _encontrar_arma(body)
	if alvo_arma == null:
		return

	var adicionou: bool = bool(alvo_arma.call("adicionar_municao", quantidade_municao))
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

func _encontrar_arma(jogador: Node) -> Node:
	if jogador.has_method("adicionar_municao"):
		return jogador

	for filho: Node in jogador.find_children("*", "Node", true, false):
		if filho.has_method("adicionar_municao"):
			return filho

	return null
