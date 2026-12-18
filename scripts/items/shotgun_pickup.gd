extends Area3D

const CENA_SHOTGUN: PackedScene = preload(
	"res://scenes/player/shotgun.tscn"
)

@export var textura_item: Texture2D
@export var tamanho_item: float = 1.0

@onready var sprite_item: Sprite3D = $Sprite3D
@onready var som_coleta: AudioStreamPlayer = $SomColeta

var coletado: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	configurar_sprite()


# ==================================================
# SPRITE DA ARMA NO CHÃO
# ==================================================

func configurar_sprite() -> void:

	if textura_item != null:

		sprite_item.texture = textura_item

	else:

		var arma := CENA_SHOTGUN.instantiate()

		var repouso := arma.get("sprite_repouso") as Texture2D
		var quadros: Array = arma.get("quadros_tiro")

		if repouso != null:

			sprite_item.texture = repouso

		elif not quadros.is_empty() and quadros[0] != null:

			sprite_item.texture = quadros[0]

		else:

			push_warning("ShotgunPickup: atribua a textura do item.")

			var sprite_arma := arma.get_node(
				"Arma/Control/AnimatedSprite2D"
			) as AnimatedSprite2D

			sprite_item.texture = (
				sprite_arma.sprite_frames.get_frame_texture(
					&"idle", 0
				)
			)

		arma.free()

	if sprite_item.texture != null:

		var tamanho := sprite_item.texture.get_size()

		sprite_item.pixel_size = (
			tamanho_item / maxf(tamanho.x, tamanho.y)
		)


# ==================================================
# DETECÇÃO DO JOGADOR
# ==================================================

func _on_body_entered(body: Node3D) -> void:

	if coletado or not (body is Player):
		return

	var jogador := body as Player

	if jogador.esta_morto:
		return

	coletado = true

	_equipar_shotgun.call_deferred(jogador)


# ==================================================
# TROCA DE ARMA
# ==================================================

func _equipar_shotgun(jogador: Player) -> void:

	if not is_instance_valid(jogador) or jogador.esta_morto:
		coletado = false
		return

	var camera := jogador.get_node_or_null(
		"Head/Camera3D"
	) as Camera3D

	if camera == null:
		coletado = false
		return

	var pistola := camera.get_node_or_null("Pistol")

	if pistola == null or camera.has_node("Shotgun"):
		coletado = false
		return

	var shotgun := CENA_SHOTGUN.instantiate()

	var camera_ativa := bool(
		pistola.get("camera_mode_active")
	)

	# Preserva o HUD atual do jogador.
	var hud_atual := pistola.get_node_or_null("HUD")
	var hud_novo := shotgun.get_node_or_null("HUD")

	if hud_atual != null and hud_novo != null:

		hud_novo.free()
		hud_atual.reparent(jogador)

	# Remove a pistola.
	camera.remove_child(pistola)
	pistola.queue_free()

	# Equipa a shotgun.
	camera.add_child(shotgun)

	shotgun.call("set_camera_mode", camera_ativa)
	shotgun.call("_notificar_hud")

	# Remove o item do cenário.
	visible = false
	monitoring = false
	monitorable = false

	# Reproduz o som da coleta.
	if som_coleta.stream != null:
		som_coleta.play()
		await som_coleta.finished

	queue_free()
