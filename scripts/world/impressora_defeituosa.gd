class_name Impressora
extends StaticBody3D

@export var vida: int = 1
@export_file("*.tscn") var cena_tela_final: String = "res://scenes/stages/final_jogo.tscn"
@export var atraso_troca_cena: float = 0.5
@export var inverter_frente: bool = false

var destruida: bool = false

func _process(_delta: float) -> void:
	if destruida:
		return

	olhar_para_jogador()

func olhar_para_jogador() -> void:
	var alvo_pos: Vector3 = Vector3.ZERO
	var cam: Camera3D = get_viewport().get_camera_3d()

	if cam != null:
		alvo_pos = cam.global_position
	else:
		var jogador: Node3D = get_tree().get_first_node_in_group("Player") as Node3D
		if jogador == null:
			return
		alvo_pos = jogador.global_position

	var alvo_plano: Vector3 = Vector3(alvo_pos.x, global_position.y, alvo_pos.z)
	if not global_position.is_equal_approx(alvo_plano):
		look_at(alvo_plano, Vector3.UP, not inverter_frente)

func take_damage(dano: int = 1) -> void:
	if destruida:
		return

	vida -= dano
	if vida <= 0:
		destruir()

func destruir() -> void:
	destruida = true
	visible = false
	collision_layer = 0
	collision_mask = 0

	var hud_node: Node = get_tree().get_first_node_in_group("HUD")
	if hud_node != null and hud_node.has_method("escurecer_morte"):
		hud_node.call("escurecer_morte")

	await get_tree().create_timer(atraso_troca_cena).timeout

	if cena_tela_final != "":
		get_tree().call_deferred("change_scene_to_file", cena_tela_final)
	else:
		push_warning("Impressora: Nenhuma cena de tela final definida no Inspector.")
