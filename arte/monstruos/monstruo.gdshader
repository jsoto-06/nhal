// La piel de los monstruos: texturas de Poly Haven proyectadas desde tres lados sobre la forma en reposo
// (CUSTOM0 = punto, CUSTOM1 = normal), para que no resbalen cuando el esqueleto se mueve.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D a_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D a_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D a_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D b_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;  // donde manda COLOR.a
uniform float metros = 1.2;
uniform float metros_b = 1.0;
uniform vec3 tono : source_color = vec3(1.0);
uniform vec3 tono_b : source_color = vec3(1.0);
uniform float gris = 0.0;         // cuánto color propio pierde la textura antes de teñirla
uniform float relieve = 1.0;
uniform float mojado = 0.0;       // 0 seco, 1 empapado
uniform float cuanto_b = 0.0;
uniform vec3 brasa : source_color = vec3(0.0);  // lo que brilla en las grietas (COLOR.a)
uniform float fuerza_brasa = 0.0;
uniform vec3 borde : source_color = vec3(0.0);  // luz en los contornos (hielo, energía)
uniform float rojo = 0.0;
uniform float metal = 0.0;

varying vec3 punto;
varying vec3 nrep;
varying vec3 color_lineal;

void vertex() {
	punto = CUSTOM0.xyz;
	nrep = CUSTOM1.xyz;
	color_lineal = COLOR.rgb;
}

#define TRES(t, m) (texture(t, punto.zy / (m)).rgb * w.x + texture(t, punto.xz / (m)).rgb * w.y + texture(t, punto.xy / (m)).rgb * w.z)

void fragment() {
	vec3 r = normalize(nrep);
	vec3 w = pow(abs(r), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 color = TRES(a_color, metros);
	color = mix(color, vec3(dot(color, vec3(0.3, 0.6, 0.1))), gris) * tono;
	vec3 arm = TRES(a_arm, metros);
	float b = 0.0;
	if (cuanto_b > 0.0) {
		b = smoothstep(0.15, 0.6, COLOR.a) * cuanto_b;
		color = mix(color, TRES(b_color, metros_b) * tono_b, b);
	}
	color *= color_lineal;

	// El relieve de la textura, llevado de la postura de reposo a la de ahora.
	vec2 nx = texture(a_normal, punto.zy / metros).xy * 2.0 - 1.0;
	vec2 ny = texture(a_normal, punto.xz / metros).xy * 2.0 - 1.0;
	vec2 nz = texture(a_normal, punto.xy / metros).xy * 2.0 - 1.0;
	vec3 d = vec3(0.0, nx.y, nx.x) * w.x + vec3(ny.x, 0.0, ny.y) * w.y + vec3(nz.x, nz.y, 0.0) * w.z;
	vec3 n = normalize(NORMAL);
	mat3 rep = mat3(dFdx(punto), dFdy(punto), r * length(dFdx(punto)));
	mat3 aho = mat3(dFdx(VERTEX), dFdy(VERTEX), n * length(dFdx(VERTEX)));
	if (abs(determinant(rep)) > 1e-14) {
		vec3 dv = aho * (inverse(rep) * d);
		if (dot(dv, dv) < 9.0) { n = normalize(n + (dv - n * dot(dv, n)) * relieve); }
	}
	NORMAL = n;
	float canto = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(color, vec3(1.0, 0.08, 0.04), rojo * 0.65);
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = clamp(mix(arm.g, arm.g * 0.38, mojado), 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = mix(0.4, 0.7, mojado);
	EMISSION = brasa * fuerza_brasa * COLOR.a * COLOR.a + borde * canto + vec3(0.5, 0.02, 0.0) * rojo;
}
