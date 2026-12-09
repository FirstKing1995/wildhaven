// Grama estilizada em tufos (docs/DIRECAO_DE_ARTE.md).
// UV.y = 0 na base e 1 na ponta da folha. Cor por instancia (COLOR) vem do mapa de cores do chao.
// Some suavemente perto do limite (encolhe), sem "estalo" ao aparecer.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 base_color : source_color = vec4(0.18, 0.34, 0.12, 1.0);
uniform vec4 tip_color : source_color = vec4(0.72, 0.86, 0.36, 1.0);
uniform float fade_start = 30.0;
uniform float fade_end = 44.0;
uniform float wind_strength = 0.18;

varying float tip;

void vertex() {
	tip = UV.y;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float d = distance(origin, (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	float s = 1.0 - smoothstep(fade_start, fade_end, d);
	VERTEX *= max(s, 0.02);
	float t = TIME;
	float w = sin(t * 1.6 + origin.x * 0.35 + origin.z * 0.27) + 0.5 * sin(t * 3.1 + origin.x * 0.9);
	vec3 off = vec3(w, 0.0, w * 0.6) * wind_strength * tip * tip;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	// Normal para cima: a grama acende como o chao, sem lado escuro.
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	vec3 c = mix(base_color.rgb, tip_color.rgb, smoothstep(0.0, 1.0, tip));
	vec3 ground = clamp(COLOR.rgb, vec3(0.0), vec3(1.5));
	ALBEDO = c * mix(vec3(1.0), ground * 1.6, 0.55);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = vec3(0.3, 0.4, 0.1) * tip;
}
