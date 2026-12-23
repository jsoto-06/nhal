// Una capa de pelo por encima de la piel; varias seguidas forman el pelaje.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D a_color : source_color, filter_linear_mipmap, repeat_enable;
uniform float capa = 0.0;    // 0 la raíz, 1 la punta
uniform float largo = 0.17;
uniform float finura = 120.0;  // mechones por metro
uniform vec3 tono : source_color = vec3(1.0);
uniform float rojo = 0.0;

varying vec3 punto;
varying vec3 nrep;

void vertex() {
	punto = CUSTOM0.xyz;
	nrep = CUSTOM1.xyz;
	float mecha = 0.55 + 0.45 * sin(punto.x * 9.0 + punto.z * 7.0) * sin(punto.y * 8.0 + punto.x * 5.0);
	VERTEX += (NORMAL + vec3(0.0, -0.75, 0.25) * capa * capa) * capa * largo * mecha;
}

float azar(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 a = abs(nrep);
	vec2 uv = a.x > a.y && a.x > a.z ? punto.zy : (a.y > a.z ? punto.xz : punto.xy);
	vec2 q = uv * finura;
	float pelo = azar(floor(q));
	float grueso = length(fract(q) - 0.5);
	if (pelo < capa * 0.95 || grueso > 0.75 * (1.1 - capa)) {
		discard;
	}
	vec3 c = texture(a_color, uv * 0.7).rgb;
	ALBEDO = mix(c * tono * COLOR.rgb * mix(0.45, 1.25, capa) * mix(0.8, 1.15, pelo), vec3(1.0, 0.08, 0.04), rojo * 0.6);
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(pelo - 0.5, 0.25, fract(pelo * 7.0) - 0.5, 0.0)).xyz * 0.5);
}
