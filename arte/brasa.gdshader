// Metal al rojo: vetas que laten encima de la textura de siempre, solo de "desde" hacia arriba (la cabeza de la herramienta).
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled;

uniform float desde = 0.0;
varying vec3 sitio;

float azar(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float ruido(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(mix(azar(i), azar(i + vec3(1, 0, 0)), f.x), mix(azar(i + vec3(0, 1, 0)), azar(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(azar(i + vec3(0, 0, 1)), azar(i + vec3(1, 0, 1)), f.x), mix(azar(i + vec3(0, 1, 1)), azar(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	sitio = VERTEX;
}

void fragment() {
	float n = ruido(sitio * 38.0) * 0.65 + ruido(sitio * 90.0) * 0.35;
	float veta = smoothstep(0.1, 0.0, abs(n - 0.5));
	float late = 0.75 + 0.25 * sin(TIME * 3.0 + n * 6.0);
	float cabeza = smoothstep(desde - 0.06, desde + 0.04, sitio.y);
	float borde = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(1.0, 0.09, 0.015) * (veta * 1.1 * late + borde * 0.35) * cabeza;
}
