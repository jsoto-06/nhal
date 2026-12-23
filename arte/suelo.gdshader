// El suelo del mundo. En la Costa mezcla arena, piedras, tierra y roca; cada otra región tiene su propia textura.
shader_type spatial;

uniform sampler2D arena_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arena_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arena_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D grava_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grava_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grava_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D tierra_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tierra_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tierra_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D roca_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roca_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roca_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D hojas_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hojas_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hojas_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D barro_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D barro_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D barro_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D duna_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D duna_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D duna_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D nieve_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nieve_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nieve_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D manchas : filter_linear_mipmap, repeat_enable;

uniform vec3 tinte_arena : source_color = vec3(1.0);
uniform vec3 tinte_grava : source_color = vec3(1.0);
uniform vec3 tinte_tierra : source_color = vec3(1.0);
uniform vec3 tinte_roca : source_color = vec3(1.0);

// Solo en el juego: la mezcla se hace región a región. Cada región es un círculo (x, z, radio).
uniform bool por_regiones = false;
uniform vec3 pantano;
uniform vec3 desierto;
uniform vec3 montana;
uniform vec3 cumbres;
uniform float lumen_z = 0.0;
uniform float marea = 0.0;
uniform bool sencillo = false;  // calidad baja: solo el color, con la mitad de lecturas

varying vec3 punto;
varying vec3 normal_mundo;
varying vec3 color_clasico;
varying float picado;  // 1 donde el pico ha dejado la tierra a la vista

// 0 dentro de la región, 1 fuera, con una franja de transición en el borde.
float fuera(vec3 region) {
	return region.z <= 0.0 ? 1.0 : smoothstep(region.z - 30.0, region.z + 10.0, distance(punto.xz, region.xy));
}

void vertex() {
	punto = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	picado = 1.0 - COLOR.a;
	normal_mundo = normalize(mat3(MODEL_MATRIX) * NORMAL);
	// Los colores del terreno vienen en sRGB: se convierten igual que lo hace el material normal de Godot.
	color_clasico = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}

// Dos tamaños mezclados, para que no se note la repetición.
// (Macro y no función: Godot no deja pasar texturas de distinto tipo a la misma función.)
#define SIN_REPETIR(t, uv, m) mix(texture(t, uv).rgb, texture(t, (uv) * -0.37 + vec2(0.3, 0.7)).rgb, smoothstep(0.35, 0.65, m))
#define UNA(t, uv) texture(t, uv).rgb
// La roca se proyecta desde tres lados para que no se estire en las cuestas.
#define TRES_LADOS(t, p, w) (texture(t, (p).zy / 5.0).rgb * (w).x + texture(t, (p).xz / 5.0).rgb * (w).y + texture(t, (p).xy / 5.0).rgb * (w).z)
// Lee el juego de texturas "j" a un tamaño "e" (en metros) en capa_color, capa_nor y capa_arm.
#define CAPA(j, e) \
	capa_color = SIN_REPETIR(j##_color, punto.xz / (e), m2); \
	if (!sencillo) { capa_nor = SIN_REPETIR(j##_normal, punto.xz / (e), m2); capa_arm = SIN_REPETIR(j##_arm, punto.xz / (e), m2); }
// Suma lo que hay en "color", "n", "arm" y "brillo" (rugosidad) con el peso de la región.
#define SUMAR(w) suma += color * (w); suma_n += n * (w); suma_arm += arm * (w); suma_rugoso += rugoso * (w); total += (w);

void fragment() {
	float m1 = texture(manchas, punto.xz / 37.0).r;
	float m2 = texture(manchas, punto.xz / 9.0 + vec2(0.5)).r;
	float h = punto.y;
	float costa = 1.0;
	float lumen = 0.0;
	float velo = 0.0;
	float dunas = 0.0;
	float hendidas = 0.0;
	float blancas = 0.0;
	if (por_regiones) {
		float libre = fuera(pantano) * fuera(desierto) * fuera(montana) * fuera(cumbres);
		float sur = smoothstep(lumen_z - 30.0, lumen_z + 30.0, punto.z);
		costa = libre * sur;
		lumen = libre * (1.0 - sur);
		velo = 1.0 - fuera(pantano);
		dunas = 1.0 - fuera(desierto);
		hendidas = 1.0 - fuera(montana);
		blancas = 1.0 - fuera(cumbres);
	}

	// Piedras sueltas: en franjas rotas junto al agua y en el fondo, no en manchas por toda la playa.
	float grava = smoothstep(0.56, 0.82, m1 * 0.6 + m2 * 0.4) * smoothstep(1.5, 0.5, h) * 0.85 + smoothstep(-0.2, -1.2, h) * 0.6;
	float tierra = smoothstep(1.25, 1.9, h + (m2 - 0.5) * 1.6);
	float roca = max(smoothstep(0.90, 0.76, normal_mundo.y + (m2 - 0.5) * 0.08), smoothstep(22.0, 28.0, h));

	vec3 color;
	vec3 arm = vec3(1.0, 0.9, 0.0);
	vec3 n = normal_mundo;
	if (sencillo) {
		color = UNA(arena_color, punto.xz / 3.0) * tinte_arena;
		color = mix(color, UNA(grava_color, punto.xz / 2.6) * tinte_grava, clamp(grava, 0.0, 1.0));
		color = mix(color, UNA(tierra_color, punto.xz / 2.4) * tinte_tierra, tierra);
		if (roca > 0.001) {
			color = mix(color, UNA(roca_color, vec2(punto.x + punto.z, punto.y) / 5.0) * tinte_roca, roca);
		}
	} else {
		vec2 ua = punto.xz / 3.0;
		color = SIN_REPETIR(arena_color, ua, m2) * tinte_arena;
		vec3 nor = SIN_REPETIR(arena_normal, ua, m2);
		arm = SIN_REPETIR(arena_arm, ua, m2);

		vec2 ug = punto.xz / 2.6;
		color = mix(color, SIN_REPETIR(grava_color, ug, m2) * tinte_grava, clamp(grava, 0.0, 1.0));
		nor = mix(nor, SIN_REPETIR(grava_normal, ug, m2), clamp(grava, 0.0, 1.0));
		arm = mix(arm, SIN_REPETIR(grava_arm, ug, m2), clamp(grava, 0.0, 1.0));

		vec2 ut = punto.xz / 2.4;
		color = mix(color, SIN_REPETIR(tierra_color, ut, m2) * tinte_tierra, tierra);
		nor = mix(nor, SIN_REPETIR(tierra_normal, ut, m2), tierra);
		arm = mix(arm, SIN_REPETIR(tierra_arm, ut, m2), tierra);

		vec2 t = nor.xy * 2.0 - 1.0;
		n = normalize(normal_mundo + vec3(t.x, 0.0, -t.y) * 0.8);

		if (roca > 0.001) {
			vec3 peso = pow(abs(normal_mundo), vec3(4.0));
			peso /= peso.x + peso.y + peso.z;
			vec3 rc = TRES_LADOS(roca_color, punto, peso);
			vec3 ra = TRES_LADOS(roca_arm, punto, peso);
			vec2 tr = texture(roca_normal, punto.xz / 5.0).xy * 2.0 - 1.0;
			color = mix(color, rc * tinte_roca, roca);
			arm = mix(arm, ra, roca);
			n = normalize(mix(n, normalize(normal_mundo + vec3(tr.x, 0.0, -tr.y)), roca));
		}
	}

	// Arena mojada junto al agua: más oscura y brillante.
	float mojado = smoothstep(0.55, 0.12, h - marea + (m2 - 0.5) * 0.25) * (1.0 - tierra);
	color *= mix(1.0, 0.55, mojado) * mix(0.9, 1.08, m1);

	vec3 suma = vec3(0.0);
	vec3 suma_n = vec3(0.0);
	vec3 suma_arm = vec3(0.0);
	float suma_rugoso = 0.0;
	float total = 0.0;
	float rugoso = mix(arm.g, 0.18, mojado);
	SUMAR(costa)

	// Fuera de la Costa: una textura por región, con roca en las cuestas y orilla junto al agua.
	if (costa < 0.999) {
		vec3 peso = pow(abs(normal_mundo), vec3(4.0));
		peso /= peso.x + peso.y + peso.z;
		vec3 piedra = TRES_LADOS(roca_color, punto, peso);
		vec3 piedra_arm = sencillo ? vec3(1.0, 0.9, 0.0) : TRES_LADOS(roca_arm, punto, peso);
		vec2 piedra_t = sencillo ? vec2(0.0) : texture(roca_normal, punto.xz / 5.0).xy * 2.0 - 1.0;
		vec3 piedra_n = normalize(normal_mundo + vec3(piedra_t.x, 0.0, -piedra_t.y));
		float cuesta = smoothstep(0.90, 0.74, normal_mundo.y + (m2 - 0.5) * 0.12);
		float orilla = smoothstep(1.4, 0.6, h + (m2 - 0.5) * 0.6);
		vec3 capa_color = vec3(0.0);
		vec3 capa_nor = vec3(0.5, 0.5, 1.0);
		vec3 capa_arm = vec3(1.0, 0.9, 0.0);
		vec2 t;

		// Bosque de Lumen: mantillo verde profundo, con musgo azulado a manchas.
		if (lumen > 0.001) {
			CAPA(hojas, 3.2)
			color = mix(vec3(dot(capa_color, vec3(0.3, 0.6, 0.1))), capa_color, 0.15) * mix(vec3(0.32, 0.92, 0.36), vec3(0.16, 0.66, 0.66), smoothstep(0.45, 0.75, m1));
			arm = capa_arm;
			t = capa_nor.xy * 2.0 - 1.0;
			n = normalize(normal_mundo + vec3(t.x, 0.0, -t.y) * 0.9);
			color = mix(color, vec3(dot(piedra, vec3(0.3, 0.6, 0.1))) * vec3(0.55, 0.68, 0.66), max(cuesta, orilla));
			n = normalize(mix(n, piedra_n, max(cuesta, orilla)));
			rugoso = mix(arm.g, 0.35, orilla);
			SUMAR(lumen)
		}
		// Pantano del Velo: barro oscuro con charcas que brillan.
		if (velo > 0.001) {
			CAPA(barro, 3.0)
			float charca = smoothstep(0.60, 0.70, m1 * 0.55 + (1.0 - m2) * 0.45) * smoothstep(0.93, 0.99, normal_mundo.y);
			color = capa_color * vec3(0.52, 0.62, 0.42);
			arm = capa_arm;
			t = capa_nor.xy * 2.0 - 1.0;
			n = normalize(normal_mundo + vec3(t.x, 0.0, -t.y));
			color = mix(color, vec3(0.022, 0.030, 0.018), charca);
			n = normalize(mix(n, vec3(0.0, 1.0, 0.0), charca));
			rugoso = mix(clamp(arm.g * 0.8, 0.0, 1.0), 0.04, charca);
			SUMAR(velo)
		}
		// Desierto de Vidrio: arena ocre y placas de vidrio verdoso que reflejan el cielo.
		if (dunas > 0.001) {
			CAPA(duna, 3.5)
			float vidrio = smoothstep(0.66, 0.72, m1 * 0.7 + m2 * 0.3) * smoothstep(0.92, 0.99, normal_mundo.y);
			color = capa_color * vec3(1.35, 1.02, 0.62) * mix(0.82, 1.15, m1);
			arm = capa_arm;
			t = capa_nor.xy * 2.0 - 1.0;
			n = normalize(normal_mundo + vec3(t.x, 0.0, -t.y) * 0.8);
			color = mix(color, vec3(0.16, 0.34, 0.30), vidrio);
			n = normalize(mix(n, normal_mundo, vidrio));
			rugoso = mix(arm.g, 0.08, vidrio);
			SUMAR(dunas)
		}
		// Montañas Hendidas: roca gris azulada con vetas de óxido; grava y algo de verde abajo.
		if (hendidas > 0.001) {
			float veta = smoothstep(0.55, 0.75, texture(manchas, vec2(punto.x + punto.z, h * 9.0) / 60.0).r);
			color = mix(piedra, UNA(roca_color, punto.zx / 23.0), 0.35 + m2 * 0.45) * mix(vec3(0.82, 0.90, 1.08), vec3(1.12, 0.85, 0.66), veta * 0.7);
			arm = piedra_arm;
			n = piedra_n;
			float bajo = smoothstep(16.0, 8.0, h + (m2 - 0.5) * 10.0) * (1.0 - cuesta);
			CAPA(hojas, 3.0)
			color = mix(color, capa_color * vec3(0.85, 0.95, 0.65), bajo * smoothstep(0.35, 0.6, m1));
			color = mix(color, UNA(grava_color, punto.xz / 2.6) * vec3(0.75, 0.78, 0.85), (1.0 - cuesta) * smoothstep(0.55, 0.7, m2) * 0.8);
			rugoso = arm.g;
			SUMAR(hendidas)
		}
		// Cumbres Blancas: nieve con sombras azules, hielo liso a placas y roca donde no agarra.
		if (blancas > 0.001) {
			CAPA(nieve, 3.0)
			float hielo = smoothstep(0.62, 0.72, m1 * 0.6 + m2 * 0.4) * smoothstep(0.9, 0.98, normal_mundo.y);
			color = mix(capa_color, vec3(0.85), 0.35) * vec3(0.98, 1.08, 1.22);
			arm = capa_arm;
			t = capa_nor.xy * 2.0 - 1.0;
			n = normalize(normal_mundo + vec3(t.x, 0.0, -t.y) * 0.8);
			color = mix(color, vec3(0.34, 0.55, 0.70), hielo);
			n = normalize(mix(n, normal_mundo, hielo));
			rugoso = mix(arm.g, 0.06, hielo);
			float pelada = max(smoothstep(0.86, 0.70, normal_mundo.y + (m2 - 0.5) * 0.15), smoothstep(16.0, 8.0, h + (m2 - 0.5) * 8.0));
			color = mix(color, piedra * vec3(0.55, 0.62, 0.75), pelada);
			n = normalize(mix(n, piedra_n, pelada));
			rugoso = mix(rugoso, 0.9, pelada);
			SUMAR(blancas)
		}
	}

	if (total > 0.001) {
		color = suma / total;
		n = normalize(suma_n);
		arm = suma_arm / total;
		rugoso = suma_rugoso / total;
	}
	if (picado > 0.01) {
		float tierra_vista = smoothstep(0.25, 0.7, picado + (m2 - 0.5) * 0.5);
		vec3 tono = mix(vec3(1.0, 0.86, 0.68), vec3(0.75, 0.80, 0.90), max(blancas, hendidas));
		color = mix(color, UNA(barro_color, punto.xz / 2.8) * tono, tierra_vista * (1.0 - dunas));
		rugoso = mix(rugoso, 0.95, tierra_vista);
	}
	float texturas = clamp(total, 0.0, 1.0);

	ALBEDO = mix(color_clasico, color, texturas);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(mix(normal_mundo, n, texturas)), 0.0)).xyz);
	AO = mix(1.0, arm.r, texturas);
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = mix(1.0, rugoso, texturas);
	SPECULAR = mix(0.5, mix(0.25, 0.5, max(mojado * costa, max(velo, blancas))), texturas);
}
