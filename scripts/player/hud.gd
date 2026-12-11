
class_name HUD
extends CanvasLayer

@export var ammo_label: Label
@export var stamina_bar: ProgressBar
@export var vida_label: Label
@export var fotos_label: Label

@export_group("Vida")
@export var barra_vida: Sprite2D
@export var sprites_vida: Array[Texture2D] = []

@export_group("Retículo de Mira")
@export var mostrar_mira: bool = true
@export var estilo_cruz: bool = true
@export var mostrar_ponto_central: bool = true
@export var cor_mira: Color = Color(0.95, 0.88, 0.72, 0.85)
@export var cor_borda_mira: Color = Color(0.03, 0.02, 0.01, 0.95)
@export var tamanho_traco: float = 6.0
@export var espessura_traco: float = 2.0
@export var raio_ponto: float = 1.5
@export var abertura_base: float = 5.0
@export var abertura_tiro: float = 13.0

@export_group("Efeito de Dano")
@export var damage_overlay: ColorRect
@export_range(0.0, 1.0) var intensidade_vinheta_dano: float = 0.95
@export var tempo_fade_in_dano: float = 0.12
@export var tempo_fade_out_dano: float = 0.55

@export_group("Alerta de Civil Morto")
@export var cor_alerta_civil: Color = Color(0.85, 0.02, 0.02, 1.0)
@export_range(0.0, 1.0) var intensidade_alerta_civil: float = 0.6
@export var tempo_fade_in_alerta: float = 0.05
@export var tempo_fade_out_alerta: float = 0.9

var alerta_overlay: ColorRect = null
var alerta_tween: Tween = null

var _vida_anterior: int = -1
var _escala_inicial_vida: Vector2 = Vector2.ONE
var _escala_vida_salva: bool = false
var _tween_vida: Tween = null

var damage_tween: Tween = null
var mira_tween: Tween = null
var reticulo: ReticuloMira = null


func _ready() -> void:
	add_to_group("HUD")
	_buscar_elementos_ui()
	_salvar_escala_inicial_vida()
	_garantir_overlay_dano()
	_garantir_reticulo()

	if stamina_bar != null:
		stamina_bar.visible = false


func _buscar_elementos_ui() -> void:
	if ammo_label == null:
		for filho: Node in find_children("*", "Label", true, false):
			ammo_label = filho as Label
			break

	if stamina_bar == null:
		for filho: Node in find_children("*", "ProgressBar", true, false):
			stamina_bar = filho as ProgressBar
			break

	if barra_vida == null:
		for filho: Node in find_children("*", "Sprite2D", true, false):
			barra_vida = filho as Sprite2D
			break


func _salvar_escala_inicial_vida() -> void:
	if barra_vida != null and not _escala_vida_salva:
		_escala_inicial_vida = barra_vida.scale
		_escala_vida_salva = true


func _garantir_reticulo() -> void:
	if reticulo != null:
		return

	reticulo = ReticuloMira.new()
	reticulo.name = "Reticle"
	reticulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reticulo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reticulo.estilo_cruz = estilo_cruz
	reticulo.mostrar_ponto_central = mostrar_ponto_central
	reticulo.cor_principal = cor_mira
	reticulo.cor_borda = cor_borda_mira
	reticulo.tamanho_traco = tamanho_traco
	reticulo.espessura = espessura_traco
	reticulo.raio_ponto = raio_ponto
	reticulo.abertura = abertura_base
	reticulo.visible = mostrar_mira

	add_child(reticulo)


func pulsar_mira() -> void:
	if reticulo == null or not reticulo.visible:
		return

	if mira_tween != null and mira_tween.is_running():
		mira_tween.kill()

	reticulo.abertura = abertura_tiro
	mira_tween = create_tween()
	mira_tween.tween_property(reticulo, "abertura", abertura_base, 0.16)\
		.set_trans(Tween.TRANS_QUAD)\
		.set_ease(Tween.EASE_OUT)


func definir_visibilidade_mira(visivel: bool) -> void:
	if reticulo != null:
		reticulo.visible = visivel and mostrar_mira


func _garantir_overlay_dano() -> void:
	if damage_overlay != null:
		damage_overlay.modulate.a = 0.0
		return

	var overlay: ColorRect = ColorRect.new()
	overlay.name = "DamageVignette"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shader: Shader = Shader.new()
	shader.code = """
shader_type canvas_item;

uniform float raio_interno : hint_range(0.0, 1.0) = 0.25;
uniform float suavidade : hint_range(0.05, 1.0) = 0.65;

void fragment() {
	vec2 centro = UV - vec2(0.5);
	float dist = length(centro) * 2.0;
	float vinheta = smoothstep(raio_interno, raio_interno + suavidade, dist);
	COLOR = vec4(0.0, 0.0, 0.0, vinheta * COLOR.a);
}
"""
	var material_vinheta: ShaderMaterial = ShaderMaterial.new()
	material_vinheta.shader = shader

	overlay.material = material_vinheta
	overlay.modulate = Color(1.0, 1.0, 1.0, 0.0)

	add_child(overlay)
	move_child(overlay, 0)
	damage_overlay = overlay


func _garantir_overlay_alerta() -> void:
	if alerta_overlay != null:
		return

	alerta_overlay = ColorRect.new()
	alerta_overlay.name = "AlertaVermelho"
	alerta_overlay.color = cor_alerta_civil
	alerta_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alerta_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	alerta_overlay.modulate = Color(1.0, 1.0, 1.0, 0.0)

	add_child(alerta_overlay)


func piscar_vermelho() -> void:
	_garantir_overlay_alerta()

	if alerta_tween != null and alerta_tween.is_running():
		alerta_tween.kill()

	alerta_overlay.color = cor_alerta_civil
	alerta_overlay.modulate.a = 0.0

	alerta_tween = create_tween()
	alerta_tween.tween_property(
		alerta_overlay,
		"modulate:a",
		intensidade_alerta_civil,
		tempo_fade_in_alerta
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	alerta_tween.tween_property(
		alerta_overlay,
		"modulate:a",
		0.0,
		tempo_fade_out_alerta
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func piscar_dano() -> void:
	_garantir_overlay_dano()

	if damage_overlay == null:
		return

	if damage_tween != null and damage_tween.is_running():
		damage_tween.kill()

	damage_overlay.modulate.a = 0.0

	damage_tween = create_tween()
	damage_tween.tween_property(
		damage_overlay,
		"modulate:a",
		intensidade_vinheta_dano,
		tempo_fade_in_dano
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	damage_tween.tween_property(
		damage_overlay,
		"modulate:a",
		0.0,
		tempo_fade_out_dano
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func escurecer_morte() -> void:
	definir_visibilidade_mira(false)
	_garantir_overlay_dano()

	if damage_overlay == null:
		return

	if damage_tween != null and damage_tween.is_running():
		damage_tween.kill()

	damage_tween = create_tween()
	damage_tween.tween_property(
		damage_overlay,
		"modulate:a",
		1.0,
		0.45
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func atualizar_vida(atual: int, maxima: int) -> void:
	if barra_vida == null:
		_buscar_elementos_ui()
		_salvar_escala_inicial_vida()

	if vida_label != null:
		vida_label.text = "%d / %d" % [atual, maxima]

	if barra_vida == null:
		push_warning("HUD: Nenhum nó Sprite2D encontrado para a barra de vida.")
		return

	if sprites_vida.is_empty():
		push_warning("HUD: Preencha o array 'Sprites Vida' no Inspector.")
		return

	var total_sprites: int = sprites_vida.size()
	var indice: int = 0

	if total_sprites == maxima + 1:
		indice = clampi(atual, 0, total_sprites - 1)
	elif atual <= 0:
		indice = 0
	else:
		var proporcao: float = clampf(
			float(atual) / maxf(float(maxima), 1.0),
			0.0,
			1.0
		)
		indice = clampi(
			roundi(proporcao * float(total_sprites - 1)),
			0,
			total_sprites - 1
		)

	if sprites_vida[indice] != null:
		barra_vida.texture = sprites_vida[indice]

	if _vida_anterior != -1 and atual < _vida_anterior:
		_pulsar_barra_vida()

	_vida_anterior = atual


func _pulsar_barra_vida() -> void:
	if barra_vida == null:
		return

	_salvar_escala_inicial_vida()

	if _tween_vida != null and _tween_vida.is_running():
		_tween_vida.kill()

	barra_vida.scale = _escala_inicial_vida * 1.18

	_tween_vida = create_tween()
	_tween_vida.tween_property(
		barra_vida,
		"scale",
		_escala_inicial_vida,
		0.16
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func atualizar_fotos(atual: int, maxima: int) -> void:
	if fotos_label == null:
		return

	fotos_label.text = "%d" % atual
	fotos_label.modulate = Color(1.0, 0.35, 0.35, 1.0) if atual <= 0 else Color.WHITE


func atualizar_municao(atual: int, maxima: int) -> void:
	if ammo_label == null:
		_buscar_elementos_ui()

	if ammo_label != null:
		ammo_label.text = "%d / %d" % [atual, maxima]
	else:
		push_warning("HUD: Nenhum nó Label encontrado dentro do CanvasLayer.")


func atualizar_estamina(
	atual: float,
	maxima: float,
	exausto: bool = false,
	correndo: bool = false
) -> void:
	if stamina_bar == null:
		_buscar_elementos_ui()

	if stamina_bar == null:
		push_warning("HUD: Nenhum nó ProgressBar encontrado dentro do CanvasLayer.")
		return

	stamina_bar.visible = correndo or exausto or atual < maxima
	stamina_bar.max_value = maxima
	stamina_bar.value = atual
	stamina_bar.modulate = Color(0.85, 0.35, 0.35, 1.0) if exausto else Color.WHITE


class ReticuloMira extends Control:
	var estilo_cruz: bool = true
	var mostrar_ponto_central: bool = true
	var cor_principal: Color = Color(0.95, 0.88, 0.72, 0.85)
	var cor_borda: Color = Color(0.03, 0.02, 0.01, 0.95)
	var tamanho_traco: float = 6.0
	var espessura: float = 2.0
	var raio_ponto: float = 1.5

	var abertura: float = 5.0:
		set(value):
			abertura = value
			queue_redraw()

	func _draw() -> void:
		var centro: Vector2 = size * 0.5

		if estilo_cruz:
			var meio_esp: float = espessura * 0.5
			var retangulos: Array[Rect2] = [
				Rect2(centro.x - meio_esp, centro.y - abertura - tamanho_traco, espessura, tamanho_traco),
				Rect2(centro.x - meio_esp, centro.y + abertura, espessura, tamanho_traco),
				Rect2(centro.x - abertura - tamanho_traco, centro.y - meio_esp, tamanho_traco, espessura),
				Rect2(centro.x + abertura, centro.y - meio_esp, tamanho_traco, espessura),
			]

			for r: Rect2 in retangulos:
				draw_rect(r.grow(1.0), cor_borda)

			for r: Rect2 in retangulos:
				draw_rect(r, cor_principal)

		if mostrar_ponto_central:
			draw_circle(centro, raio_ponto + 1.0, cor_borda)
			draw_circle(centro, raio_ponto, cor_principal)
