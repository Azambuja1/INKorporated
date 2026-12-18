extends Area3D

@export_file("*.tscn") var proxima_fase: String
@export var grupo_jogador: String = "player"
@export var atraso_transicao: float = 0.6

@onready var audio_player: AudioStreamPlayer3D = get_node_or_null("AudioStreamPlayer3D")

var ativado: bool = false

func _ready() -> void:
	# Conecta o sinal automaticamente via código
	body_entered.connect(_ao_entrar_no_teleporte)

func _ao_entrar_no_teleporte(body: Node3D) -> void:
	if ativado:
		return
		
	if body.is_in_group(grupo_jogador):
		ativado = true
		_iniciar_transicao(body)

func _iniciar_transicao(jogador: Node3D) -> void:
	# 1. Trava o movimento do jogador (se o seu script de player tiver essa variável)
	if "pode_mover" in jogador:
		jogador.pode_mover = false
	
	# 2. Toca um efeito sonoro de teleporte/tinta se existir
	if audio_player:
		audio_player.pitch_scale = 0.7 # Dá um efeito dramático de fita desacelerando
		audio_player.play()
	
	# 3. Se você tiver um Autoload de transição (ex: Iris Out), chame aqui:
	# TransicaoGlobal.fechar_iris()
	
	# 4. Aguarda o tempo da animação e troca de fase
	await get_tree().create_timer(atraso_transicao).timeout
	
	if proxima_fase != "":
		get_tree().change_scene_to_file(proxima_fase)
	else:
		push_warning("TeleporteTinta: Nenhuma cena definida em 'proxima_fase'!")
