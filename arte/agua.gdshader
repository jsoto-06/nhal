// Mar de la costa: olas, color según la profundidad, reflejo del cielo y espuma en la orilla.
// La profundidad sale de un mapa de alturas del suelo, no de la pantalla.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back;

uniform sampler2D alturas : filter_linear, repeat_disable;
uniform vec2 origen;
uniform float lado = 256.0;
uniform sampler2D rizos_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rizos_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D manchas : filter_linear_mipmap, repeat_enable;
uniform vec3 color_somero : source_color = vec3(0.16, 0.55, 0.52);
uniform vec3 color_hondo : source_color = vec3(0.015, 0.11, 0.16);
uniform vec3 color_espuma : source_color = vec3(0.9, 0.95, 0.94);

uniform float noche = 0.0;

// Solo en el juego: fuera de la Costa el agua sigue como siempre. Cada región es un círculo (x, z, radio).
uniform bool por_regiones = false;
uniform vec3 pantano;
uniform vec3 desierto;
uniform vec3 montana;
uniform vec3 cumbres;
uniform float lumen_z = 0.0;
uniform vec3 color_clasico : source_color = vec3(0.05, 0.2, 0.3);

varying vec3 punto;
varying vec2 pendiente;

float suelo(vec2 p) {
	vec2 uv = (p - origen) / lado;
	float h = texture(alturas, uv).r;  // fuera del mapa se repite su borde
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return min(h, -1.5);  // lejos nunca queda el mar sin dibujar; la tierra ya lo tapa
	}
	return h;
}

// dirección, longitud, altura y velocidad de cada ola; devuelve la altura y acumula la pendiente
float ola(vec2 p, vec2 dir, float largo, float alto, float vel, inout vec2 pend) {
	float k = 6.28318 / largo;
	float f = k * dot(normalize(dir), p) + TIME * vel;
	pend += normalize(dir) * k * alto * cos(f);
	return alto * sin(f);
}

// 0 dentro de la región, 1 fuera, con una franja de transición en el borde.
float fuera(vec3 region, vec2 p) {
	return region.z <= 0.0 ? 1.0 : smoothstep(region.z - 30.0, region.z + 10.0, distance(p, region.xy));
}

float en_costa(vec2 p) {
	if (!por_regiones) {
		return 1.0;
	}
	return fuera(pantano, p) * fuera(desierto, p) * fuera(montana, p) * fuera(cumbres, p) * smoothstep(lumen_z - 30.0, lumen_z + 30.0, p.y);
}

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float fuerza = smoothstep(0.1, 3.5, -suelo(p.xz)) * en_costa(p.xz);
	vec2 pend = vec2(0.0);
	// El signo de la dirección hace que avancen hacia el norte, hacia la playa.
	float y = ola(p.xz, vec2(0.12, 1.0), 21.0, 0.16, 1.45, pend)
		+ ola(p.xz, vec2(-0.35, 1.0), 11.0, 0.07, 1.9, pend)
		+ ola(p.xz, vec2(0.7, 0.8), 6.3, 0.035, 2.4, pend)
		+ ola(p.xz, vec2(-0.9, 0.5), 3.7, 0.018, 3.1, pend);
	VERTEX.y += y * fuerza;
	pendiente = pend * fuerza;
	punto = p + vec3(0.0, y * fuerza, 0.0);
}

void fragment() {
	float fondo = punto.y - suelo(punto.xz);

	vec2 r1 = texture(rizos_a, punto.xz / 9.0 + vec2(0.006, -0.021) * TIME).xy * 2.0 - 1.0;
	vec2 r2 = texture(rizos_b, punto.xz / 3.3 + vec2(-0.03, -0.035) * TIME).xy * 2.0 - 1.0;
	float lejos = 1.0 / (1.0 + length(VERTEX) * 0.02);
	vec2 rizo = (r1 * 0.35 + r2 * 0.22) * (0.25 + 0.75 * lejos);
	vec3 n = normalize(vec3(-pendiente.x + rizo.x, 1.0, -pendiente.y - rizo.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	// Espuma: el borde que lame la arena y bandas que llegan hacia la orilla.
	float ruido = texture(manchas, punto.xz / 5.0 + vec2(0.02, 0.03) * TIME).r;
	float ruido2 = texture(manchas, punto.xz / 1.7 - vec2(0.05, 0.02) * TIME).r;
	float grano = ruido * 0.6 + ruido2 * 0.4;
	float borde = 1.0 - smoothstep(0.01, 0.1 + 0.07 * sin(TIME * 0.9 + ruido * 6.0), fondo);
	float banda = pow(0.5 + 0.5 * sin(fondo * 7.0 + TIME * 1.5 + ruido * 3.0), 6.0) * (1.0 - smoothstep(0.2, 1.3, fondo));
	float espuma = clamp(borde + banda, 0.0, 1.0) * smoothstep(0.42, 0.68, grano + borde * 0.12);

	float hondo = 1.0 - exp(-max(fondo, 0.0) * 0.45);
	float rasante = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(mix(color_somero, color_hondo, hondo), color_espuma, espuma);
	ROUGHNESS = mix(0.06, 0.8, espuma);
	SPECULAR = 0.5;
	// Plancton: la espuma y algunas chispas del agua somera se encienden de noche.
	float chispa = smoothstep(0.62, 0.74, ruido2) * smoothstep(0.55, 0.7, ruido) * (1.0 - smoothstep(0.3, 2.5, fondo));
	EMISSION = vec3(0.08, 0.75, 0.9) * noche * (espuma * (0.15 + 0.7 * smoothstep(0.5, 0.75, ruido2)) + chispa * 0.6);
	float alfa = clamp(1.0 - exp(-max(fondo, 0.0) * 1.1) + rasante * 0.5, 0.0, 0.97);
	ALPHA = max(alfa, espuma * 0.92) * smoothstep(0.0, 0.05, fondo);

	float costa = en_costa(punto.xz);
	ALBEDO = mix(color_clasico, ALBEDO, costa);
	ROUGHNESS = mix(0.08, ROUGHNESS, costa);
	METALLIC = mix(0.3, 0.0, costa);
	EMISSION *= costa;
	ALPHA = mix(0.78, ALPHA, costa);
}
