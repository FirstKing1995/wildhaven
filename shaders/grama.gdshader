// Grama estilizada em tufos (docs/DIRECAO_DE_ARTE.md, docs/PESQUISA_VISUAL.md).
// UV.y = 0 na base e 1 na ponta; UV.x = 0..1 de um lado ao outro da folha.
// COLOR.rgb = cor do chao naquele ponto (vem do mapa de cores do terreno);
// COLOR.a = "secura" do tufo (0 verde, 1 palha), feita em manchas pelo GrassField.
//
// Ideias da comunidade usadas aqui:
// - rajadas de vento que correm pelo campo como ondas, com a ponta clareando quando dobra
//   (grama de Ghost of Tsushima e Breath of the Wild);
// - a grama se abre quando o jogador passa (shaders de Minecraft e mods de grama do Skyrim);
// - normal "arredondada": a folha plana ganha volume na luz (Complex Grass do Skyrim);
// - base escura como sombra de contato barata e ponta que deixa a luz passar;
// - longe, a cor se funde com a do chao antes de encolher, sem borda visivel.
shader_type spatial;
render_mode cull_disabled;

global uniform vec3 wh_player_pos;
global uniform vec4 wh_wind;   // xy = direcao, z = forca, w = velocidade

uniform vec4 base_color : source_color = vec4(0.16, 0.30, 0.11, 1.0);
uniform vec4 tip_color : source_color = vec4(0.70, 0.86, 0.34, 1.0);
uniform vec4 dry_color : source_color = vec4(0.86, 0.74, 0.38, 1.0);
uniform float fade_start = 30.0;
uniform float fade_end = 44.0;
uniform float wind_strength = 0.22;
uniform float push_radius = 1.1;

varying float tip;
varying float gust_v;
varying float far01;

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
	tip = UV.y;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = distance(origin, cam);
	far01 = smoothstep(fade_start * 0.6, fade_end, d);
	float s = 1.0 - smoothstep(fade_start, fade_end, d);
	VERTEX *= max(s, 0.02);

	vec2 dir = normalize(wh_wind.xy + vec2(0.0001));
	float t = TIME * wh_wind.w;
	// Rajada: ruido grande que anda na direcao do vento.
	float gust = vnoise(origin.xz * 0.045 - dir * t * 0.55);
	gust = smoothstep(0.35, 0.85, gust);
	gust_v = gust;
	float flick = sin(t * 2.3 + origin.x * 0.7 + origin.z * 0.5) * 0.35;
	float bend = (0.25 + gust * 1.1 + flick * 0.4) * wind_strength * wh_wind.z;
	vec3 off = vec3(dir.x, 0.0, dir.y) * bend;
	off.y = -bend * 0.35;

	// Empurrao do jogador: abre a grama em volta dos pes.
	vec3 away = origin - wh_player_pos;
	float pd = length(away.xz);
	float push = (1.0 - smoothstep(push_radius * 0.3, push_radius, pd)) * step(abs(away.y), 2.5);
	vec2 pdir = pd > 0.001 ? away.xz / pd : vec2(0.0);
	off += vec3(pdir.x, -0.55, pdir.y) * push * 0.45;

	off *= tip * tip;
	VERTEX += to_local(MODEL_MATRIX, off);

	// Normal arredondada misturada com "para cima": volume sem lado escuro.
	vec3 up = to_local(MODEL_MATRIX, vec3(0.0, 1.0, 0.0));
	NORMAL = normalize(mix(NORMAL, normalize(up), 0.55));
}

void fragment() {
	vec3 ground = clamp(COLOR.rgb, vec3(0.0), vec3(1.5));
	vec3 tipc = mix(tip_color.rgb, dry_color.rgb, COLOR.a);
	vec3 c = mix(base_color.rgb, tipc, smoothstep(0.0, 1.0, tip));
	c *= mix(vec3(1.0), ground * 1.6, 0.5);
	// Ponta clareia quando a rajada passa (onda visivel no campo).
	c *= 1.0 + gust_v * 0.22 * tip;
	// Base escura: sombra de contato barata.
	c *= mix(0.68, 1.0, smoothstep(0.0, 0.45, tip));
	// Longe, funde com o chao para nao haver borda.
	ALBEDO = mix(c, ground * 0.9, far01 * 0.6);
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.32, 0.42, 0.12) * tip;
}
