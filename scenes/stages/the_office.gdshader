shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

// Cores do estilo desenho antigo (deixe preto e branco puro para estilo noir, ou creme/marrom para sépia anos 30)
uniform vec3 cor_clara : source_color = vec3(0.95, 0.88, 0.72);
uniform vec3 cor_escura : source_color = vec3(0.03, 0.02, 0.01);

uniform float contraste : hint_range(0.5, 3.0) = 1.45;
uniform float niveis_posterizacao : hint_range(0.0, 16.0) = 8.0; // 0.0 desativa a posterização
uniform float fps_filme : hint_range(6.0, 24.0) = 12.0;

uniform float intensidade_grao : hint_range(0.0, 0.4) = 0.12;
uniform float intensidade_riscos : hint_range(0.0, 1.0) = 0.25;
uniform float intensidade_flicker : hint_range(0.0, 0.25) = 0.06;
uniform float forca_vinheta : hint_range(0.0, 3.0) = 1.6;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	// Trava o tempo em 12 FPS para imitar um projetor antigo
	float frame_time = floor(TIME * fps_filme);

	// Leve trepidação vertical do quadro (gate weave)
	float tremor_y = (hash(vec2(frame_time, 1.0)) - 0.5) * 0.0025;
	vec2 uv = SCREEN_UV + vec2(0.0, tremor_y);

	vec3 cor = texture(screen_texture, clamp(uv, 0.0, 1.0)).rgb;

	// Converte para luminância (preto e branco) e reforça o contraste
	float lum = dot(cor, vec3(0.299, 0.587, 0.114));
	lum = clamp((lum - 0.5) * contraste + 0.5, 0.0, 1.0);

	// Posterização sutil para dar cara de pintura/desenho animado
	if (niveis_posterizacao > 1.0) {
		lum = floor(lum * niveis_posterizacao + 0.5) / niveis_posterizacao;
	}

	// Oscilação sutil de brilho do projetor (flicker)
	float flicker = 1.0 + (hash(vec2(frame_time, 7.3)) - 0.5) * intensidade_flicker;
	lum *= flicker;

	// Granulação de película
	float grao = (hash(floor(uv * 320.0) + frame_time) - 0.5) * intensidade_grao;
	lum += grao;

	// Riscos verticais ocasionais da película
	float col_x = floor(uv.x * 220.0);
	float chance_risco = hash(vec2(col_x, frame_time * 0.5));
	if (chance_risco > 0.996) {
		lum += intensidade_riscos * hash(vec2(uv.y * 10.0, frame_time));
	}

	// Vinheta pesada fechando a visão nas bordas
	vec2 dist_centro = SCREEN_UV - vec2(0.5);
	float vinheta = 1.0 - dot(dist_centro, dist_centro) * forca_vinheta * 2.2;
	lum *= clamp(vinheta, 0.0, 1.0);

	// Mapeia o brilho final para a paleta de desenho antigo (escuro -> sépia/papel)
	vec3 cor_final = mix(cor_escura, cor_clara, clamp(lum, 0.0, 1.0));
	COLOR = vec4(cor_final, 1.0);
}
