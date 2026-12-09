// Flores miudas do campo (referencias pintadas de 09/12: pontinhos brancos e amarelos no verde).
// Malha feita pelo GrassField: haste (COLOR.r = 0) e corola (COLOR.r = 1, COLOR.g = 1 no miolo).
// A cor da petala vem do dado extra de cada instancia (INSTANCE_CUSTOM).
shader_type spatial;
render_mode cull_disabled;

global uniform vec4 wh_wind;
global uniform vec3 wh_player_pos;

uniform vec4 stem_color : source_color = vec4(0.25, 0.45, 0.16, 1.0);
uniform vec4 center_color : source_color = vec4(1.0, 0.78, 0.2, 1.0);
uniform float fade_end = 44.0;

varying vec3 marks;
varying vec3 petal;

vec3 to_local(mat4 m, vec3 w) {
	mat3 r = mat3(m);
	return (transpose(r) * w) / vec3(dot(r[0], r[0]), dot(r[1], r[1]), dot(r[2], r[2]));
}

void vertex() {
	marks = COLOR.rgb;
	petal = INSTANCE_CUSTOM.rgb;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float s = 1.0 - smoothstep(fade_end * 0.6, fade_end, distance(origin, cam));
	VERTEX *= max(s, 0.02);
	float h = clamp(VERTEX.y / 0.45, 0.0, 1.0);
	vec2 dir = normalize(wh_wind.xy + vec2(0.0001));
	float t = TIME * wh_wind.w;
	float sway = (0.4 + 0.6 * sin(t * 1.7 + origin.x * 0.5 + origin.z * 0.4)) * 0.08 * wh_wind.z;
	vec3 off = vec3(dir.x, 0.0, dir.y) * sway;
	vec3 away = origin - wh_player_pos;
	float pd = length(away.xz);
	float push = (1.0 - smoothstep(0.3, 1.0, pd)) * step(abs(away.y), 2.5);
	off += vec3(away.x, 0.0, away.z) / max(pd, 0.001) * push * 0.25;
	VERTEX += to_local(MODEL_MATRIX, off * h * h);
}

void fragment() {
	vec3 c = mix(stem_color.rgb, petal, marks.r);
	c = mix(c, center_color.rgb, marks.g);
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.25) * marks.r;
}
