// Folhagem estilizada do WILDHAVEN (docs/DIRECAO_DE_ARTE.md).
// - recorte pela transparencia da textura (folhas em cartoes);
// - vento: balanco lento do conjunto + tremor rapido das folhas, mais forte no alto;
// - cor: base mais escura e fria, topo mais claro e quente;
// - luz atravessando a folha (backlight) para o brilho contra o sol.
// Funciona com MultiMesh: MODEL_MATRIX ja inclui a posicao de cada instancia.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Mesmo vento da grama (rajadas que andam pelo mapa), definido em project.godot.
global uniform vec4 wh_wind;   // xy = direcao, z = forca, w = velocidade

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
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

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
			mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Mundo -> modelo sem inverter a matriz (caro por vertice). Vale para rotacao + escala
// por eixo, que e o caso de todas as instancias do jogo.
vec3 to_local(mat4 m, vec3 w) {
	mat3 r = mat3(m);
	return (transpose(r) * w) / vec3(dot(r[0], r[0]), dot(r[1], r[1]), dot(r[2], r[2]));
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	h01 = clamp(VERTEX.y / height, 0.0, 1.0);
	float bend = h01 * h01;
	float t = TIME * wind_speed * wh_wind.w;
	float phase = origin.x * 0.13 + origin.z * 0.11;
	vec2 wdir = normalize(wh_wind.xy + vec2(0.0001));
	float gust = smoothstep(0.3, 0.9, vnoise(origin.xz * 0.03 - wdir * t * 0.5));
	vec2 sway = (vec2(sin(t * 0.9 + phase), cos(t * 0.7 + phase * 1.3)) * 0.6 + wdir * (0.4 + gust * 1.2)) * wind_strength * wh_wind.z * bend;
	float fl = sin(t * 6.0 + world.x * 2.1 + world.z * 1.7 + world.y * 1.3) * flutter * h01;
	// O balanco e aplicado no espaco do mundo e trazido de volta ao espaco do modelo.
	vec3 offset_world = vec3(sway.x + fl, fl * 0.5, sway.y + fl);
	VERTEX += to_local(MODEL_MATRIX, offset_world);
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
