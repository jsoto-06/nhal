// La tela del paracaídas: gajos naranjas y crudos cosidos, trama real, arena acumulada y quemaduras.
// UV.x = vuelta (0 a 16, un número por gajo), UV.y = del centro (0) al borde (1). COLOR.a = cuánto la mueve el viento.
shader_type spatial;
render_mode cull_disabled;

#include "res://arte/viento.gdshaderinc"

uniform sampler2D trama : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D trama_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform vec3 naranja : source_color = vec3(0.70, 0.36, 0.17);
uniform vec3 crudo : source_color = vec3(0.84, 0.80, 0.70);

varying vec3 sitio;

void vertex() {
	sitio = VERTEX;
	VERTEX += viento(VERTEX, MODEL_MATRIX, COLOR.a, 0.06, TIME);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float ancho = 1.33 * max(UV.y, 0.05);  // metros que mide el gajo a esta altura
	float costura = min(fract(UV.x), 1.0 - fract(UV.x)) * ancho;
	float aro = abs(fract(UV.y * 4.0) - 0.5) * 0.85;  // tres costuras en redondo
	aro = 0.425 - aro;
	float hilo = 1.0 - smoothstep(0.012, 0.022, min(costura, UV.y > 0.2 && UV.y < 0.85 ? aro : 1.0));
	float orilla = smoothstep(0.972, 0.978, UV.y) + 1.0 - smoothstep(0.095, 0.1, UV.y);

	vec3 color = mod(floor(UV.x), 2.0) < 0.5 ? naranja : crudo;
	float tela = dot(texture(trama, sitio.xz * 2.5).rgb, vec3(0.33));
	color *= clamp(tela / 0.38, 0.75, 1.2);
	float m = texture(manchas, sitio.xz * 0.13).r;
	float m2 = texture(manchas, sitio.xz * 0.45 + 0.3).r;
	color *= 1.0 - 0.45 * hilo;
	color = mix(color, color * vec3(0.72, 0.70, 0.66), clamp(orilla, 0.0, 1.0));
	// Arena en los pliegues hondos y en el borde.
	float arena = smoothstep(0.55, 0.95, m2 * 0.6 + (1.0 - COLOR.r) * 0.3 + UV.y * UV.y * 0.15);
	color = mix(color, vec3(0.46, 0.33, 0.19) * (0.8 + 0.4 * tela), arena * 0.6);
	// Quemaduras: un borde tostado y, en medio, un agujero.
	float q = m * 0.7 + m2 * 0.3 + 0.1 * tela;
	color = mix(color, vec3(0.03, 0.02, 0.015), smoothstep(0.735, 0.80, q));
	ALPHA = 1.0 - step(0.81, q);
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	ALBEDO = color;
	NORMAL_MAP = texture(trama_normal, sitio.xz * 2.5).xyz;
	NORMAL_MAP_DEPTH = 0.8;
	BACKLIGHT = color * 0.25;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
}
