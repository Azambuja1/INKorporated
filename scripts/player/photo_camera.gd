
extends Node

signal photo_taken(target: PhotoTarget)

@export_range(0.5, 50.0, 0.5) var photo_range: float = 12.0
@export_range(1.0, 100.0, 1.0) var detection_range: float = 30.0
@export_range(20.0, 90.0, 1.0) var photo_fov: float = 42.0

@export_range(0.8, 1.8, 0.05) var camera_sprite_height_multiplier: float = 1.25
@export_range(-0.2, 0.3, 0.01) var camera_sprite_vertical_offset: float = 0.10

@export var ray_collision_mask: int = 0xFFFFFFFF
@export var camera_sprite_texture: Texture2D = preload(
	"res://assets/camera/Gemini_Generated_Image_iomkjeiomkjeiomk.png"
)

const PANEL_SIZE: Vector2 = Vector2(680.0, 440.0)
const VIEWFINDER_CENTER_OFFSET: Vector2 = Vector2(0.0, -43.0)

@onready var player: CharacterBody3D = get_parent() as CharacterBody3D
@onready var camera_3d: Camera3D = player.get_node("Head/Camera3D") as Camera3D
@onready var pistol: Node = player.get_node_or_null("Pistol")

var original_fov: float = 75.0
var camera_open: bool = false
var camera_ready: bool = false

var current_target: PhotoTarget
var current_target_distance: float = INF

var transition: Tween
var flash_tween: Tween

var camera_overlay: Control
var camera_sprite: TextureRect
var camera_panel: Control

var status_label: Label
var result_label: Label
var flash: ColorRect


func _ready() -> void:
	original_fov = camera_3d.fov

	_create_ui()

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
	if not camera_open or not camera_ready:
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

	transition.tween_property(
		camera_sprite,
		"modulate:a",
		1.0,
		0.18
	)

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

	transition.tween_property(
		camera_panel,
		"modulate:a",
		1.0,
		0.14
	)

	transition.parallel().tween_property(
		camera_panel,
		"scale",
		Vector2.ONE,
		0.14
	)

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

	transition.tween_property(
		camera_sprite,
		"modulate:a",
		1.0,
		0.12
	)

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

	transition.parallel().tween_property(
		camera_sprite,
		"modulate:a",
		0.0,
		0.32
	)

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
	if is_instance_valid(pistol) and pistol.has_method("set_camera_mode"):
		pistol.call("set_camera_mode", active)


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
	if not is_instance_valid(current_target):
		_show_result(
			"NENHUMA ENTIDADE",
			Color(1.0, 0.75, 0.35)
		)
		return

	if current_target_distance > photo_range:
		_show_result(
			"APROXIME-SE",
			Color(1.0, 0.75, 0.35)
		)
		return

	var photographed_target: PhotoTarget = current_target

	_play_flash()

	_alert_nearby_enemies()

	photographed_target.registrar_fotografia()

	_show_result(
		"FOTOGRAFIA CAPTURADA",
		Color(0.35, 1.0, 0.78)
	)

	photo_taken.emit(photographed_target)

	current_target = null
	current_target_distance = INF


func _alert_nearby_enemies() -> void:
	for node in get_tree().get_nodes_in_group("Enemy"):
		if not is_instance_valid(node):
			continue

		var enemy: Enemy = node as Enemy

		if enemy:
			enemy.hear_camera_flash(player.global_position)


func _show_result(message: String, color: Color) -> void:
	result_label.text = message

	result_label.add_theme_color_override(
		"font_color",
		color
	)


func _play_flash() -> void:
	if flash_tween != null and flash_tween.is_running():
		flash_tween.kill()

	flash.modulate.a = 0.0

	flash_tween = create_tween()

	flash_tween.tween_property(
		flash,
		"modulate:a",
		0.9,
		0.035
	)

	flash_tween.tween_property(
		flash,
		"modulate:a",
		0.0,
		0.25
	)


func _create_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)

	camera_overlay = Control.new()
	camera_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camera_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_overlay.visible = false
	canvas.add_child(camera_overlay)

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

	flash = ColorRect.new()
	flash.color = Color.WHITE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.modulate.a = 0.0
	camera_overlay.add_child(flash)

	_update_camera_sprite_layout()
	camera_panel.position = _center_position()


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

	float keep_alpha = smoothstep(
		tolerance,
		tolerance + softness,
		color_distance
	);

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

	label.add_theme_font_size_override(
		"font_size",
		font_size
	)

	label.add_theme_color_override(
		"font_color",
		Color(0.88, 0.95, 0.93)
	)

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

	return Vector2(
		center.x,
		viewport_size.y + 24.0
	)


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
