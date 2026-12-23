// Roca de las Cumbres: piedra proyectada desde tres lados, con nieve posada en lo que mira hacia arriba.
shader_type spatial;

uniform sampler2D roca : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roca_relieve : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 punto;
varying vec3 cara;

void vertex() {
	punto = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cara = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 peso = pow(abs(cara), vec3(4.0));
	peso /= peso.x + peso.y + peso.z;
	vec3 piedra = texture(roca, punto.zy * 0.3).rgb * peso.x + texture(roca, punto.xz * 0.3).rgb * peso.y + texture(roca, punto.xy * 0.3).rgb * peso.z;
	float gris = dot(piedra, vec3(0.3, 0.6, 0.1));
	float grumo = texture(roca, punto.xz * 0.11).r;
	float nieve = smoothstep(0.3, 0.55, cara.y + (grumo - 0.3) * 0.8);
	ALBEDO = mix(vec3(gris) * vec3(0.55, 0.62, 0.75), vec3(0.82, 0.87, 0.95), nieve);
	ROUGHNESS = mix(0.9, 0.6, nieve);
	SPECULAR = 0.3;
}
