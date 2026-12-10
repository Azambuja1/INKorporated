extends OmniLight3D

@export var energia_base: float = 1.2
@export var variacao: float = 0.25
@export var velocidade_tremor: float = 12.0

var tempo: float = 0.0

func _process(delta: float) -> void:
	tempo += delta
	var ruido: float = sin(tempo * velocidade_tremor) * cos(tempo * velocidade_tremor * 0.43)
	light_energy = energia_base + (ruido * variacao)
