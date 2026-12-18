shader_type spatial;
// unshaded mantém o visual 2D/desenho sem iluminação 3D realista
render_mode unshaded, cull_disabled;

uniform vec4 cor_tinta : source_color = vec4(0.05, 0.04, 0.03, 1.0); // Preto sépia
uniform vec4 cor_papel : source_color = vec4(0.85, 0.78, 0.62, 1.0); // Creme/Amarelado
uniform float fps_animacao = 12.0; // Simula desenho animado antigo
uniform bool modo_billboard_doom = true;

void vertex() {
	if (modo_billboard_doom) {
		// Faz o portal sempre encarar o jogador apenas no eixo Y (estilo DOOM clássico)
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]
		);
	}
}

void fragment() {
	// Centraliza as coordenadas UV (-1 a 1)
	vec2 uv = UV * 2.0 - 1.0;
	
	// "Trava" o tempo para dar a sensação de 12 FPS (stop-motion / cel animation)
	float tempo_travado = floor(TIME * fps_animacao) / fps_animacao;
	
	float dist = length(uv);
	float angulo = atan(uv.y, uv.x);
	
	// Cria bordas tremidas e orgânicas como tinta desenhada à mão
	float tremor_borda = sin(angulo * 6.0 + tempo_travado * 4.0) * 0.06 
					   + cos(angulo * 11.0 - tempo_travado * 6.0) * 0.03;
	
	// Recorta o círculo do portal (descarta o que está fora)
	if (dist + tremor_borda > 0.92) {
		discard;
	}
	
	// Cria espiral hipnótica de desenho animado no centro
	float espiral = sin(dist * 18.0 - tempo_travado * 8.0 + angulo * 3.0);
	
	// Usa step() para cores chapadas (sem degradê suave), estilo tinta nanquim
	float mascara_tinta = step(0.1, espiral);
	
	// Borda externa sempre preta (contorno de desenho)
	if (dist + tremor_borda > 0.80) {
		mascara_tinta = 0.0;
	}
	
	vec3 cor_final = mix(cor_tinta.rgb, cor_papel.rgb, mascara_tinta);
	ALBEDO = cor_final;
}
