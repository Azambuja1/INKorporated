extends Sprite3D

@export var tempo_vida: float = 20.0 # Deixe em 0.0 se quiser que as marcas nunca sumam
@export var tempo_fade: float = 1.5
@export var escala_min: float = 0.8
@export var escala_max: float = 1.3
@export var limite_marcas_cenario: int = 60

@export_group("Cores")
@export var usar_paleta: bool = false
@export var paleta_cores: Array[Color] = [
	Color(0.95, 0.2, 0.25),  # Vermelho
	Color(0.15, 0.65, 1.0),  # Azul
	Color(1.0, 0.85, 0.15),  # Amarelo
	Color(0.2, 0.85, 0.4),   # Verde
	Color(0.95, 0.25, 0.85), # Magenta
	Color(1.0, 0.5, 0.1)     # Laranja
]
@export_range(0.0, 1.0) var saturacao: float = 0.9
@export_range(0.0, 1.0) var brilho: float = 1.0

func _ready() -> void:
	scale *= randf_range(escala_min, escala_max)
	aplicar_cor_aleatoria()

	if tempo_vida > 0.0:
		iniciar_desaparecimento()

func aplicar_cor_aleatoria() -> void:
	var cor_escolhida: Color
	if usar_paleta and not paleta_cores.is_empty():
		cor_escolhida = paleta_cores.pick_random()
	else:
		cor_escolhida = Color.from_hsv(randf(), saturacao, brilho)

	modulate = Color(cor_escolhida.r, cor_escolhida.g, cor_escolhida.b, modulate.a)

func registrar_no_cenario() -> void:
	add_to_group("MarcaTintaCenario")
	var marcas: Array[Node] = get_tree().get_nodes_in_group("MarcaTintaCenario")
	while marcas.size() > limite_marcas_cenario:
		var mais_antiga: Node = marcas.pop_front()
		if is_instance_valid(mais_antiga):
			mais_antiga.queue_free()

func iniciar_desaparecimento() -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(tempo_vida)
	tween.tween_property(self, "modulate:a", 0.0, tempo_fade)
	tween.tween_callback(queue_free)
