// Llamas: una hoja que siempre mira a la cámara, con el fuego dibujado a partir de ruido que sube.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 tinte = vec3(1.0);

float azar(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(azar(i), azar(i + vec2(1, 0)), f.x), mix(azar(i + vec2(0, 1)), azar(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	// Gira solo sobre su eje vertical: vista desde arriba no se tumba.
	vec3 pie = MODEL_MATRIX[3].xyz;
	vec2 hacia = normalize(CAMERA_POSITION_WORLD.xz - pie.xz + vec2(0.0001));
	mat4 gira = mat4(vec4(hacia.y, 0, -hacia.x, 0) * length(MODEL_MATRIX[0].xyz), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(hacia.x, 0, hacia.y, 0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * gira;
}

void fragment() {
	float alto = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float t = TIME * 1.6;
	x += (ruido(vec2(alto * 3.0 - t * 1.5, 7.0)) - 0.5) * 0.7 * alto;  // se cimbrea
	float lenguas = ruido(vec2(x * 3.5, alto * 2.6 - t * 2.0)) * 0.6 + ruido(vec2(x * 8.0 + 3.0, alto * 6.0 - t * 3.4)) * 0.4;
	float ancho = sqrt(clamp(1.0 - alto, 0.0, 1.0)) * (0.55 + 0.35 * smoothstep(0.0, 0.2, alto));
	float llama = 1.0 - abs(x) / max(ancho, 0.001) - alto * 0.55 + (lenguas - 0.5) * 1.3;
	float calor = clamp(llama, 0.0, 1.0);
	ALBEDO = mix(mix(vec3(0.9, 0.08, 0.01), vec3(1.0, 0.36, 0.04), smoothstep(0.0, 0.35, calor)), vec3(1.0, 0.8, 0.32), smoothstep(0.3, 0.85, calor)) * 2.4 * tinte;
	ALPHA = smoothstep(0.02, 0.28, llama) * smoothstep(1.0, 0.75, alto) * smoothstep(0.0, 0.06, alto) * 0.95;
}
