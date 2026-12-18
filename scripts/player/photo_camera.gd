extends Node

signal photo_taken(target: PhotoTarget)

@export_range(0.5, 50.0, 0.5) var photo_range: float = 12.0
@export_range(1.0, 100.0, 1.0) var detection_range: float = 30.0
@export_range(20.0, 90.0, 1.0) var photo_fov: float = 42.0

@export_range(0.8, 1.8, 0.05) var camera_sprite_height_multiplier: float = 1.25
@export_range(-0.2, 0.3, 0.01) var camera_sprite_vertical_offset: float = 0.10
@export_range(100.0, 320.0, 10.0) var photo_preview_size: float = 190.0

@export_group("Fotos e Áudio")
@export_range(1, 20, 1) var fotos_maximas: int = 3
@export var som_foto: AudioStream = preload("res://assets/camera/som_foto.mp3")
@export_range(-30.0, 6.0, 0.5) var volume_som_foto_db: float = -4.0
@export_group("")

@export var ray_collision_mask: int = 0xFFFFFFFF
@export var camera_sprite_texture: Texture2D = preload(
	"res://assets/camera/Gemini_Generated_Image_iomkjeiomkjeiomk.png"
)

const PANEL_SIZE: Vector2 = Vector2(680.0, 440.0)
const VIEWFINDER_CENTER_OFFSET: Vector2 = Vector2(0.0, -43.0)
const PHOTO_MARGIN: float = 8.0

@onready var player: CharacterBody3D = get_parent() as CharacterBody3D
@onready var camera_3d: Camera3D = player.get_node("Head/Camera3D") as Camera3D
#@onready var pistol: Node = player.get_node_or_null("Head/Camera3D/Pistol")

var original_fov: float = 75.0
var camera_open: bool = false
var camera_ready: bool = false
var photo_in_progress: bool = false

var fotos_restantes: int = 3
var foto_audio: AudioStreamPlayer

var current_target: PhotoTarget
var current_target_distance: float = INF

var transition: Tween
var flash_tween: Tween
var photo_preview_tween: Tween

var camera_canvas: CanvasLayer
var photo_canvas: CanvasLayer
var flash_canvas: CanvasLayer
var camera_overlay: Control
var camera_sprite: TextureRect
var camera_panel: Control

var status_label: Label
var result_label: Label
var flash: ColorRect

var photo_frame: Panel
var photo_preview: TextureRect


func _ready() -> void:
	original_fov = camera_3d.fov
	fotos_restantes = fotos_maximas
	_create_ui()
	_create_photo_audio()
	call_deferred("_notificar_hud_fotos")
	get_viewport().size_changed.connect(_on_viewport_resized)


func _process(_delta: float) -> void:
	var right_mouse_pressed: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)

	if right_mouse_pressed and not camera_open:
		_open_camera()
	elif not right_mouse_pressed and camera_open:
		_close_camera()


func _physics_process(_delta: float) -> void:
	if camera_open and camera_ready:
		_update_target()


func _input(event: InputEvent) -> void:
	if not camera_open or not camera_ready or photo_in_progress:
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_take_photo()


func _open_camera() -> void:
	camera_open = true
	camera_ready = false
	current_target = null
	current_target_distance = INF

	_set_pistol_camera_mode(true)
	camera_overlay.visible = true

	camera_sprite.visible = true
	camera_panel.visible = false
	camera_sprite.position = _camera_sprite_hidden_position()
	camera_sprite.scale = Vector2(0.92, 0.92)
	camera_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)

	_kill_transition()

	transition = create_tween()
	transition.set_parallel(true)

	transition.tween_property(camera_sprite, "modulate:a", 1.0, 0.18)
	transition.tween_property(
		camera_sprite,
		"position",
		_camera_sprite_center_position(),
		0.42
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	transition.tween_property(
		camera_sprite,
		"scale",
		Vector2.ONE,
		0.42
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	transition.set_parallel(false)
	transition.tween_property(
		camera_3d,
		"fov",
		photo_fov,
		0.25
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	transition.tween_callback(_switch_to_viewfinder)
	transition.tween_property(camera_panel, "modulate:a", 1.0, 0.14)
	transition.parallel().tween_property(camera_panel, "scale", Vector2.ONE, 0.14)
	transition.tween_callback(_on_open_finished)


func _close_camera() -> void:
	camera_open = false
	camera_ready = false
	current_target = null
	current_target_distance = INF
	camera_panel.visible = false

	camera_sprite.visible = true
	camera_sprite.position = _camera_sprite_center_position()
	camera_sprite.scale = Vector2.ONE
	camera_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)

	_kill_transition()

	transition = create_tween()
	transition.tween_property(camera_sprite, "modulate:a", 1.0, 0.12)
	transition.parallel().tween_property(
		camera_3d,
		"fov",
		original_fov,
		0.25
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	transition.tween_property(
		camera_sprite,
		"position",
		_camera_sprite_hidden_position(),
		0.4
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	transition.parallel().tween_property(camera_sprite, "modulate:a", 0.0, 0.32)
	transition.parallel().tween_property(
		camera_sprite,
		"scale",
		Vector2(0.92, 0.92),
		0.4
	)
	transition.tween_callback(_on_close_finished)


func _switch_to_viewfinder() -> void:
	if not camera_open:
		return

	camera_sprite.visible = false
	camera_panel.position = _center_position()
	camera_panel.scale = Vector2(0.97, 0.97)
	camera_panel.modulate.a = 0.0
	camera_panel.visible = true


func _on_open_finished() -> void:
	if camera_open:
		camera_ready = true


func _on_close_finished() -> void:
	if not camera_open:
		camera_overlay.visible = false
		camera_sprite.visible = false
		_set_pistol_camera_mode(false)


func _set_pistol_camera_mode(active: bool) -> void:

	for arma: Node in camera_3d.get_children():

		if arma.has_method("set_camera_mode"):
			arma.call("set_camera_mode", active)


func _kill_transition() -> void:
	if transition != null and transition.is_running():
		transition.kill()


func _update_target() -> void:
	var frame_rect := Rect2(
		camera_panel.position + Vector2(28, 26),
		Vector2(624, 302)
	)
	var frame_center: Vector2 = frame_rect.get_center()

	var best_target: PhotoTarget = null
	var best_distance: float = INF
	var best_center_distance: float = INF

	for node in get_tree().get_nodes_in_group("photo_targets"):
		if not is_instance_valid(node) or not (node is PhotoTarget):
			continue

		var target: PhotoTarget = node as PhotoTarget
		var photo_point: Vector3 = target.get_photo_point()

		if camera_3d.is_position_behind(photo_point):
			continue

		var screen_point: Vector2 = camera_3d.unproject_position(photo_point)
		if not frame_rect.has_point(screen_point):
			continue

		var distance: float = camera_3d.global_position.distance_to(photo_point)
		if distance > detection_range:
			continue

		if not _has_line_of_sight(target, photo_point):
			continue

		var center_distance: float = screen_point.distance_to(frame_center)
		if center_distance < best_center_distance:
			best_target = target
			best_distance = distance
			best_center_distance = center_distance

	current_target = best_target
	current_target_distance = best_distance

	if current_target == null:
		status_label.text = "NENHUMA ENTIDADE NO ENQUADRAMENTO"
	elif current_target_distance > photo_range:
		status_label.text = "ALVO FORA DO ALCANCE: %.1f m" % current_target_distance
	else:
		status_label.text = "ALVO ENQUADRADO: %s" % current_target.nome_exibicao


func _has_line_of_sight(target: PhotoTarget, photo_point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
		camera_3d.global_position,
		photo_point
	)
	query.collision_mask = ray_collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.exclude = [player.get_rid()]

	var result: Dictionary = camera_3d.get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return false

	var collider: Node = result.get("collider") as Node
	while collider != null:
		if collider == target:
			return true
		collider = collider.get_parent()

	return false


func _take_photo() -> void:
	if photo_in_progress:
		return

	if not is_instance_valid(current_target):
		_show_result("NENHUMA ENTIDADE", Color(1.0, 0.75, 0.35))
		return

	if current_target_distance > photo_range:
		_show_result("APROXIME-SE", Color(1.0, 0.75, 0.35))
		return

	if fotos_restantes <= 0:
		_show_result("SEM FILME", Color(1.0, 0.4, 0.35))
		return

	var photographed_target: PhotoTarget = current_target
	photo_in_progress = true
	camera_ready = false

	# Esconde o HUD, espera o quadro sem interface renderizar e só então fotografa.
	var captured_texture: Texture2D = await _capture_photo_without_ui()

	if not camera_open or not is_instance_valid(photographed_target):
		photo_in_progress = false
		camera_ready = camera_open
		return

	if captured_texture != null:
		_show_photo_preview(captured_texture)

	fotos_restantes = maxi(fotos_restantes - 1, 0)
	_notificar_hud_fotos()

	_play_flash()
	_play_photo_sound()
	photo_taken.emit(photographed_target)

	# A entidade é transformada/removida primeiro, para que o inimigo recém-criado
	# também receba o alerta do flash logo depois.
	photographed_target.registrar_fotografia()
	_alert_nearby_enemies()

	_show_result("FOTOGRAFIA CAPTURADA", Color(0.35, 1.0, 0.78))

	current_target = null
	current_target_distance = INF
	photo_in_progress = false
	camera_ready = camera_open


# ==================================================
# FILME (MUNIÇÃO DE FOTOS) E ÁUDIO
# ==================================================

func adicionar_fotos(quantidade: int) -> bool:
	if fotos_restantes >= fotos_maximas:
		return false

	fotos_restantes = mini(fotos_restantes + quantidade, fotos_maximas)
	_notificar_hud_fotos()
	return true


func _notificar_hud_fotos() -> void:
	var hud_node: Node = get_tree().get_first_node_in_group("HUD")

	if hud_node != null and hud_node.has_method("atualizar_fotos"):
		hud_node.call("atualizar_fotos", fotos_restantes, fotos_maximas)


func _create_photo_audio() -> void:
	foto_audio = AudioStreamPlayer.new()
	foto_audio.name = "SomFoto"
	foto_audio.stream = som_foto
	foto_audio.volume_db = volume_som_foto_db
	foto_audio.bus = &"Realismo"
	add_child(foto_audio)


func _play_photo_sound() -> void:
	if foto_audio != null and foto_audio.stream != null:
		foto_audio.play()


func _capture_photo_without_ui() -> Texture2D:
	# Esconde tudo que é interface (viewfinder da câmera, HUD da pistola,
	# miniatura da foto anterior e flash) apenas durante o quadro da captura.
	# O FiltroTerror continua visível, pois faz parte do visual do jogo.
	var hidden_layers: Array[CanvasLayer] = []

	for layer in _get_ui_layers_to_hide():
		if is_instance_valid(layer) and layer.visible:
			layer.visible = false
			hidden_layers.append(layer)

	# Aguarda o quadro (já sem interface) terminar de ser desenhado.
	await RenderingServer.frame_post_draw

	var captured_texture: Texture2D = _capture_square_screenshot()

	for layer in hidden_layers:
		if is_instance_valid(layer):
			layer.visible = true

	return captured_texture


func _get_ui_layers_to_hide() -> Array[CanvasLayer]:
	var layers: Array[CanvasLayer] = []

	for layer in [camera_canvas, photo_canvas, flash_canvas]:
		if layer != null:
			layers.append(layer)

	for node in get_tree().get_nodes_in_group("HUD"):
		var hud_layer: CanvasLayer = node as CanvasLayer
		if hud_layer != null and not layers.has(hud_layer):
			layers.append(hud_layer)

	return layers


func _capture_square_screenshot() -> Texture2D:
	var viewport_image: Image = get_viewport().get_texture().get_image()
	if viewport_image == null or viewport_image.is_empty():
		push_warning("Não foi possível capturar a imagem do viewport.")
		return null

	var image_width: int = viewport_image.get_width()
	var image_height: int = viewport_image.get_height()
	var square_size: int = mini(image_width, image_height)

	if square_size <= 0:
		return null

	# Em telas widescreen, corta as laterais e mantém o centro da imagem.
	var crop_x: int = (image_width - square_size) / 2
	var crop_y: int = (image_height - square_size) / 2
	var crop_rect := Rect2i(crop_x, crop_y, square_size, square_size)

	var square_image := Image.create(
		square_size,
		square_size,
		false,
		Image.FORMAT_RGBA8
	)
	square_image.blit_rect(viewport_image, crop_rect, Vector2i.ZERO)

	return ImageTexture.create_from_image(square_image)


func _show_photo_preview(texture: Texture2D) -> void:
	if texture == null:
		return

	photo_preview.texture = texture
	photo_frame.visible = true
	photo_frame.scale = Vector2(0.78, 0.78)
	photo_frame.modulate.a = 0.0

	if photo_preview_tween != null and photo_preview_tween.is_running():
		photo_preview_tween.kill()

	photo_preview_tween = create_tween()
	photo_preview_tween.set_parallel(true)
	photo_preview_tween.tween_property(photo_frame, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	photo_preview_tween.tween_property(photo_frame, "modulate:a", 1.0, 0.18)


func _alert_nearby_enemies() -> void:
	for node in get_tree().get_nodes_in_group("Enemy"):
		if not is_instance_valid(node):
			continue

		var enemy: Enemy = node as Enemy
		if enemy != null:
			enemy.hear_camera_flash(player.global_position)


func _show_result(message: String, color: Color) -> void:
	result_label.text = message
	result_label.add_theme_color_override("font_color", color)


func _play_flash() -> void:
	if flash_tween != null and flash_tween.is_running():
		flash_tween.kill()

	flash.modulate.a = 0.0
	flash_tween = create_tween()
	flash_tween.tween_property(flash, "modulate:a", 0.9, 0.035)
	flash_tween.tween_property(flash, "modulate:a", 0.0, 0.25)


func _create_ui() -> void:
	camera_canvas = CanvasLayer.new()
	camera_canvas.layer = 10
	add_child(camera_canvas)

	camera_overlay = Control.new()
	camera_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camera_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_overlay.visible = false
	camera_canvas.add_child(camera_overlay)

	camera_sprite = TextureRect.new()
	camera_sprite.texture = camera_sprite_texture
	camera_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	camera_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	camera_sprite.material = _create_camera_sprite_material()
	camera_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_sprite.visible = false
	camera_overlay.add_child(camera_sprite)

	camera_panel = Control.new()
	camera_panel.size = PANEL_SIZE
	camera_panel.pivot_offset = PANEL_SIZE * 0.5
	camera_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_panel.visible = false
	camera_overlay.add_child(camera_panel)

	var body_color := Color(0.025, 0.035, 0.04, 0.96)
	var accent_color := Color(0.35, 0.9, 0.78, 0.9)

	_add_rect(camera_panel, Vector2(0, 0), Vector2(680, 12), body_color)
	_add_rect(camera_panel, Vector2(0, 0), Vector2(12, 440), body_color)
	_add_rect(camera_panel, Vector2(668, 0), Vector2(12, 440), body_color)
	_add_rect(camera_panel, Vector2(0, 428), Vector2(680, 12), body_color)
	_add_rect(camera_panel, Vector2(12, 350), Vector2(656, 78), body_color)

	_add_rect(camera_panel, Vector2(28, 26), Vector2(624, 2), accent_color)
	_add_rect(camera_panel, Vector2(28, 26), Vector2(2, 302), accent_color)
	_add_rect(camera_panel, Vector2(650, 26), Vector2(2, 302), accent_color)
	_add_rect(camera_panel, Vector2(28, 326), Vector2(624, 2), accent_color)

	_add_rect(camera_panel, Vector2(330, 176), Vector2(20, 2), accent_color)
	_add_rect(camera_panel, Vector2(339, 167), Vector2(2, 20), accent_color)

	status_label = _add_label(
		camera_panel,
		"NENHUMA ENTIDADE NO ENQUADRAMENTO",
		Vector2(28, 358),
		Vector2(400, 30),
		16
	)

	result_label = _add_label(
		camera_panel,
		"",
		Vector2(420, 358),
		Vector2(230, 30),
		18
	)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_add_label(
		camera_panel,
		"CLIQUE ESQUERDO: FOTOGRAFAR     |     SOLTE BOTÃO DIREITO: ABAIXAR CÂMERA",
		Vector2(28, 394),
		Vector2(620, 25),
		13
	)

	_create_photo_preview()
	_create_flash_overlay()

	_update_camera_sprite_layout()
	camera_panel.position = _center_position()


func _create_photo_preview() -> void:
	photo_canvas = CanvasLayer.new()
	photo_canvas.layer = 11
	add_child(photo_canvas)

	photo_frame = Panel.new()
	# Ancorada no canto superior direito da tela.
	photo_frame.anchor_left = 1.0
	photo_frame.anchor_top = 0.0
	photo_frame.anchor_right = 1.0
	photo_frame.anchor_bottom = 0.0

	var frame_size: float = photo_preview_size + PHOTO_MARGIN * 2.0
	photo_frame.offset_left = -frame_size - 22.0
	photo_frame.offset_top = 22.0
	photo_frame.offset_right = -22.0
	photo_frame.offset_bottom = frame_size + 22.0
	photo_frame.size = Vector2(frame_size, frame_size)
	photo_frame.pivot_offset = Vector2(frame_size, frame_size) * 0.5
	photo_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.94, 0.93, 0.86, 1.0)
	frame_style.set_border_width_all(2)
	frame_style.border_color = Color(0.16, 0.17, 0.16, 1.0)
	frame_style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	frame_style.shadow_size = 8
	frame_style.shadow_offset = Vector2(0, 3)
	photo_frame.add_theme_stylebox_override("panel", frame_style)
	photo_frame.visible = false
	photo_canvas.add_child(photo_frame)

	photo_preview = TextureRect.new()
	photo_preview.position = Vector2(PHOTO_MARGIN, PHOTO_MARGIN)
	photo_preview.size = Vector2(photo_preview_size, photo_preview_size)
	photo_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo_frame.add_child(photo_preview)


func _create_flash_overlay() -> void:
	flash_canvas = CanvasLayer.new()
	flash_canvas.layer = 12
	add_child(flash_canvas)

	flash = ColorRect.new()
	flash.color = Color.WHITE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.modulate.a = 0.0
	flash_canvas.add_child(flash)


func _create_camera_sprite_material() -> ShaderMaterial:
	var key_shader := Shader.new()
	key_shader.code = """
shader_type canvas_item;

uniform vec3 background_key = vec3(0.262, 0.251, 0.235);
uniform float tolerance = 0.035;
uniform float softness = 0.14;

void fragment() {
	vec4 sampled = texture(TEXTURE, UV);
	float color_distance = distance(sampled.rgb, background_key);
	float keep_alpha = smoothstep(tolerance, tolerance + softness, color_distance);
	COLOR = vec4(sampled.rgb, sampled.a * keep_alpha) * COLOR;
}
"""

	var material := ShaderMaterial.new()
	material.shader = key_shader
	return material


func _add_rect(
	parent: Control,
	rect_position: Vector2,
	rect_size: Vector2,
	color: Color
) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = rect_position
	rect.size = rect_size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


func _add_label(
	parent: Control,
	text_value: String,
	label_position: Vector2,
	label_size: Vector2,
	font_size: int
) -> Label:
	var label := Label.new()
	label.text = text_value
	label.position = label_position
	label.size = label_size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.88, 0.95, 0.93))
	parent.add_child(label)
	return label


func _center_position() -> Vector2:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	return (viewport_size - PANEL_SIZE) * 0.5 - VIEWFINDER_CENTER_OFFSET


func _camera_sprite_center_position() -> Vector2:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var center: Vector2 = (viewport_size - camera_sprite.size) * 0.5
	center.y += viewport_size.y * camera_sprite_vertical_offset
	return center


func _camera_sprite_hidden_position() -> Vector2:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var center: Vector2 = _camera_sprite_center_position()
	return Vector2(center.x, viewport_size.y + 24.0)


func _update_camera_sprite_layout() -> void:
	if camera_sprite == null:
		return

	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var sprite_size: float = minf(
		viewport_size.y * camera_sprite_height_multiplier,
		viewport_size.x * 0.95
	)

	camera_sprite.size = Vector2(sprite_size, sprite_size)
	camera_sprite.pivot_offset = camera_sprite.size * 0.5
	camera_sprite.position = _camera_sprite_hidden_position()


func _on_viewport_resized() -> void:
	if camera_panel == null:
		return

	camera_panel.position = _center_position()
	_update_camera_sprite_layout()

	if camera_open and camera_sprite.visible:
		camera_sprite.position = _camera_sprite_center_position()
