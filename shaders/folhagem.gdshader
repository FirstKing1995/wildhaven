// Folhagem estilizada do WILDHAVEN (docs/DIRECAO_DE_ARTE.md).
// - recorte pela transparencia da textura (folhas em cartoes);
// - vento: balanco lento do conjunto + tremor rapido das folhas, mais forte no alto;
// - cor: base mais escura e fria, topo mais claro e quente;
// - luz atravessando a folha (backlight) para o brilho contra o sol.
// Funciona com MultiMesh: MODEL_MATRIX ja inclui a posicao de cada instancia.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.45;
uniform vec4 tint_bottom : source_color = vec4(0.55, 0.70, 0.62, 1.0);
uniform vec4 tint_top : source_color = vec4(1.08, 1.04, 0.80, 1.0);
uniform float height = 9.0;
uniform float wind_strength = 0.12;
uniform float wind_speed = 1.0;
uniform float flutter = 0.03;
uniform vec4 backlight_color : source_color = vec4(0.55, 0.62, 0.25, 1.0);
uniform float roughness_value = 0.85;

varying float h01;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	h01 = clamp(VERTEX.y / height, 0.0, 1.0);
	float bend = h01 * h01;
	float t = TIME * wind_speed;
	float phase = origin.x * 0.13 + origin.z * 0.11;
	vec2 sway = vec2(sin(t * 0.9 + phase), cos(t * 0.7 + phase * 1.3)) * wind_strength * bend;
	float fl = sin(t * 6.0 + world.x * 2.1 + world.z * 1.7 + world.y * 1.3) * flutter * h01;
	// O balanco e aplicado no espaco do mundo e trazido de volta ao espaco do modelo.
	vec3 offset_world = vec3(sway.x + fl, fl * 0.5, sway.y + fl);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(offset_world, 0.0)).xyz;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < alpha_cut) {
		discard;
	}
	vec3 tint = mix(tint_bottom.rgb, tint_top.rgb, smoothstep(0.15, 1.0, h01));
	ALBEDO = tex.rgb * COLOR.rgb * tint;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.2;
	BACKLIGHT = backlight_color.rgb * 0.6;
}
