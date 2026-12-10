class_name AmmoPickup
extends Area3D

@export_group("Animação Idle")
@export var velocidade_rotacao: float = 2.5
@export var amplitude_flutuacao: float = 0.12
@export var velocidade_flutuacao: float = 3.0

@onready var sprite: Sprite3D = $Sprite3D

var altura_inicial: float = 0.0
var tempo: float = 0.0

func _ready() -> void:
	altura_inicial = sprite.position.y
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	tempo += delta
	sprite.rotate_y(velocidade_rotacao * delta)
	sprite.position.y = altura_inicial + sin(tempo * velocidade_flutuacao) * amplitude_flutuacao

func _on_body_entered(body: Node3D) -> void:
	if not (body is Player or body.is_in_group("Player")):
		return

	var pistola: Node = _encontrar_pistola(body)
	if pistola == null:
		return

	# Passa um valor alto; o método adicionar_municao já limita ao valor de municao_maxima
	# e retorna false caso a arma já esteja cheia
	var recarregou: bool = pistola.call("adicionar_municao", 999999) as bool
	if recarregou:
		queue_free()

func _encontrar_pistola(player_node: Node) -> Node:
	for filho: Node in player_node.find_children("*", "Node", true, false):
		if filho.has_method("adicionar_municao"):
			return filho
	return null
