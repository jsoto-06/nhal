// Vegetación: hojas recortadas, viento y luz que las atraviesa.
// COLOR.rgb es el color de cada punto; COLOR.a cuánto lo mueve el viento (0 en el suelo).
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

#include "res://arte/viento.gdshaderinc"

uniform sampler2D textura : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float se_apaga_desde = 10000.0;  // la hierba encoge con la distancia en vez de desaparecer de golpe
uniform float se_apaga_hasta = 10001.0;
uniform float trasluz = 0.3;
uniform float temblor = 0.02;
uniform float brillo = 0.0;  // motas que brillan en las hojas del Bosque de Lumen

void vertex() {
	// Un árbol talado queda con tamaño cero: no hay viento que calcular (y la cuenta fallaría).
	if (dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz) > 0.0001) {
		float quita = smoothstep(se_apaga_desde, se_apaga_hasta, distance(MODEL_MATRIX[3].xz, CAMERA_POSITION_WORLD.xz));
		VERTEX *= 1.0 - quita;
		VERTEX += viento(VERTEX, MODEL_MATRIX, COLOR.a, temblor, TIME);
	}
}

void fragment() {
	vec4 t = texture(textura, UV);
	ALBEDO = t.rgb * COLOR.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	// Las dos caras se iluminan igual, con la normal que da volumen a la copa.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	BACKLIGHT = ALBEDO * trasluz;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	if (brillo > 0.0) {
		vec2 celda = floor(UV * 14.0);
		float sorteo = fract(sin(dot(celda, vec2(12.9898, 78.233))) * 43758.5453);
		float mota = step(0.94, sorteo) * step(length(fract(UV * 14.0) - 0.5), 0.18);
		EMISSION = mix(vec3(0.1, 0.9, 0.65), vec3(0.4, 0.35, 1.0), step(0.975, sorteo)) * mota * brillo;
	}
}
