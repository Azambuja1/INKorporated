shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D textura_atual : source_color;
uniform float inverter : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	// Y-Billboard: mantém o sprite de frente para a câmera sem inclinar na vertical
	vec3 cam_frente = MAIN_CAM_INV_VIEW_MATRIX[2].xyz;
	cam_frente.y = 0.0;
	if (length(cam_frente) > 0.0001) {
		cam_frente = normalize(cam_frente);
	} else {
		cam_frente = vec3(0.0, 0.0, 1.0);
	}

	vec3 direita = normalize(cross(vec3(0.0, 1.0, 0.0), cam_frente));
	vec3 frente = cross(direita, vec3(0.0, 1.0, 0.0));

	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(direita, 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(frente, 0.0),
		MODEL_MATRIX[3]
	);

	// Preserva a escala configurada no nó Sprite3D
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);

	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 tex = texture(textura_atual, UV);

	// Converte para sRGB antes de inverter para manter o contraste correto dos tons médios
	vec3 srgb = pow(max(tex.rgb, vec3(0.0)), vec3(1.0 / 2.2));
	vec3 inv_srgb = vec3(1.0) - srgb;
	vec3 cor_invertida = pow(max(inv_srgb, vec3(0.0)), vec3(2.2));

	// Multiplica por COLOR para preservar o piscar vermelho ao tomar dano (sprite.modulate)
	ALBEDO = mix(tex.rgb, cor_invertida, inverter) * COLOR.rgb;
	ALPHA = tex.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
