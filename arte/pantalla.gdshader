// Pantalla vieja: fondo verdoso con líneas de barrido, una banda que baja y bordes oscuros. El texto va encima.
shader_type spatial;

uniform vec3 luz : source_color = vec3(0.31, 0.89, 0.78);

void fragment() {
	vec2 u = UV * vec2(3.0, 2.0);  // la cara de delante de una caja ocupa un tercio por un medio
	vec2 b = fract(u) - 0.5;
	float centro = 1.0 - smoothstep(0.25, 0.75, length(b));
	float raya = 0.75 + 0.25 * sin(fract(u.y) * 300.0);
	float banda = smoothstep(0.88, 1.0, fract(fract(u.y) - TIME * 0.12));
	ALBEDO = vec3(0.004, 0.012, 0.012);
	EMISSION = luz * (0.05 + 0.10 * centro + 0.06 * banda) * raya;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
