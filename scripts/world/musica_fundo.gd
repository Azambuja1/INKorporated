extends AudioStreamPlayer

@export var pitch_base: float = 0.72
@export var intensidade_oscilacao: float = 0.025
@export var velocidade_oscilacao: float = 0.8

var tempo: float = 0.0

func _ready() -> void:
	pitch_scale = pitch_base

func _process(delta: float) -> void:
	tempo += delta
	# Combina duas ondas lentas para simular um disco empenado ou motor perdendo força
	var variacao: float = sin(tempo * velocidade_oscilacao) * 0.7 + sin(tempo * velocidade_oscilacao * 2.3) * 0.3
	pitch_scale = pitch_base + (variacao * intensidade_oscilacao)
