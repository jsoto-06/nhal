// El surco del aterrizaje: arena removida a los lados y, en medio, tierra quemada, cuarteada y con alguna brasa.
// UV.x = de lado a lado (-1 a 1), UV.y = de la nave (0) al final (1). COLOR.a = cuánto se ve.
shader_type spatial;

uniform sampler2D arena : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D arena_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grietas : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grietas_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;

varying vec3 sitio;

void vertex() {
	sitio = VERTEX;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float m = texture(manchas, sitio.xz * 0.35).r;
	float m2 = texture(manchas, sitio.xz * 1.3).r;
	vec3 suelta = texture(arena, sitio.xz * 0.6).rgb * vec3(0.62, 0.56, 0.50);
	float g = texture(grietas, sitio.xz * 0.55).r;
	float quemado = smoothstep(0.75, 0.3, abs(UV.x) + (m - 0.5) * 0.9) * smoothstep(1.0, 0.25, UV.y + (m2 - 0.5) * 0.5);
	vec3 carbon = mix(vec3(0.032, 0.027, 0.024), vec3(0.10, 0.072, 0.05), smoothstep(0.1, 0.8, UV.y + (m - 0.5) * 0.8)) * (0.25 + 1.6 * g);
	ALBEDO = mix(suelta * (0.75 + 0.5 * m2), carbon, quemado * 0.94);
	NORMAL_MAP = mix(texture(arena_normal, sitio.xz * 0.6).xyz, texture(grietas_normal, sitio.xz * 0.55).xyz, quemado);
	NORMAL_MAP_DEPTH = 1.5;
	// Rescoldos en las grietas, solo cerca de la nave.
	float brasa = smoothstep(0.30, 0.08, g) * quemado * smoothstep(0.5, 0.15, UV.y) * smoothstep(0.42, 0.62, m);
	EMISSION = vec3(1.0, 0.22, 0.03) * brasa * (1.6 + 0.8 * sin(TIME * 1.7 + m * 20.0));
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	ALPHA = smoothstep(0.35, 0.75, COLOR.a + (m2 - 0.5) * 0.9 * (1.0 - COLOR.a * 0.6) + (m - 0.5) * 0.5 * (1.0 - COLOR.a * 0.6));
}
