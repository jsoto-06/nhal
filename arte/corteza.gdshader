// Troncos y ramas: corteza de Poly Haven con relieve. COLOR.a es cuánto los mueve el viento.
shader_type spatial;

#include "res://arte/viento.gdshaderinc"

uniform sampler2D textura : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relieve : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tinte = vec3(1.0);

void vertex() {
	// Un árbol talado queda con tamaño cero: no hay viento que calcular (y la cuenta fallaría).
	if (dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz) > 0.0001) {
		VERTEX += viento(VERTEX, MODEL_MATRIX, COLOR.a, 0.0, TIME);
	}
}

void fragment() {
	ALBEDO = texture(textura, UV).rgb * tinte * COLOR.rgb;
	NORMAL_MAP = texture(relieve, UV).rgb;
	NORMAL_MAP_DEPTH = 1.4;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
