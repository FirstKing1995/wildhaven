// Ceu pintado do WILDHAVEN (docs/DIRECAO_DE_ARTE.md, docs/PESQUISA_VISUAL.md).
// - degrade azul -> horizonte claro, aquecendo do lado do sol;
// - disco do sol com halo grande (o "brilho" dos shaders de Minecraft e do ENB);
// - nuvens pintadas paradas (ruido em camadas, borda macia, base sombreada).
// Nao usa TIME de proposito: assim o Godot nao recalcula a luz do ceu a cada quadro.
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.24, 0.45, 0.72);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.82, 0.86);
uniform vec3 warm_color : source_color = vec3(1.0, 0.82, 0.58);
uniform vec3 ground_color : source_color = vec3(0.22, 0.28, 0.27);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.97, 0.92);
uniform vec3 cloud_shade : source_color = vec3(0.62, 0.68, 0.80);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.48;
uniform float sun_size = 0.9995;
uniform float halo = 0.45;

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = EYEDIR;
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(0.3, 0.5, -0.8));
	float sun_dot = max(dot(dir, sun), 0.0);
	float up = dir.y;

	// Degrade do ceu.
	float hgrad = pow(clamp(up, 0.0, 1.0), 0.45);
	vec3 col = mix(horizon_color, top_color, hgrad);
	// Lado do sol mais quente perto do horizonte.
	float warm = pow(sun_dot, 3.0) * (1.0 - hgrad * 0.7);
	col = mix(col, warm_color, warm * 0.55);

	// Nuvens (projecao num "teto" plano acima do jogador).
	if (up > 0.02) {
		vec2 uv = dir.xz / (up + 0.12) * 1.4;
		float n = fbm(uv * 1.3 + vec2(3.0, 7.0));
		float detail = fbm(uv * 4.0);
		float shape = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.22, n + detail * 0.12);
		// Base da nuvem mais escura e azulada, topo iluminado; borda brilha contra o sol.
		float shade = smoothstep(0.0, 0.6, n - (1.0 - cloud_cover));
		vec3 cc = mix(cloud_shade, cloud_light, shade * 0.8 + 0.2);
		cc += warm_color * pow(sun_dot, 6.0) * (1.0 - shape) * 0.9;
		float fade = smoothstep(0.02, 0.25, up);
		col = mix(col, cc, shape * fade * 0.92);
	}

	// Abaixo do horizonte: chao enevoado.
	col = mix(col, mix(horizon_color, ground_color, 0.55), smoothstep(0.0, -0.25, up));

	// Sol e halo.
	if (LIGHT0_ENABLED) {
		col += warm_color * pow(sun_dot, 64.0) * halo;
		col += warm_color * pow(sun_dot, 8.0) * halo * 0.25;
		col = mix(col, vec3(1.6, 1.45, 1.2), smoothstep(sun_size - 0.0004, sun_size, sun_dot));
	}
	COLOR = col;
}
