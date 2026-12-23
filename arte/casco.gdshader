// Chapa pintada de la nave: pintura real con arañazos, desconchones de óxido, juntas, remaches, franja y hollín.
// Las texturas se proyectan por los tres lados (en metros), así no se estiran en ninguna pieza.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D pintura : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pintura_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D oxido : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D oxido_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 color : source_color = vec3(0.70, 0.71, 0.69);
uniform vec3 franja : source_color = vec3(0.78, 0.36, 0.13);
uniform float paneles = 1.0;  // 0: sin juntas, franja ni hollín (cajas y piezas sueltas)
uniform float gastado = 0.5;

varying vec3 sitio;
varying vec3 peso;

float azar(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(azar(i), azar(i + vec2(1, 0)), f.x), mix(azar(i + vec2(0, 1)), azar(i + vec2(1, 1)), f.x), f.y);
}

float manchas(vec2 p) {
	return ruido(p) * 0.55 + ruido(p * 2.3 + 7.0) * 0.28 + ruido(p * 5.1 + 3.0) * 0.17;
}

vec4 tres(sampler2D t, vec3 p) {
	return texture(t, p.zy) * peso.x + texture(t, p.xz) * peso.y + texture(t, p.xy) * peso.z;
}

void vertex() {
	sitio = VERTEX;
	vec3 n = abs(NORMAL);
	peso = pow(n, vec3(4.0));
	peso /= peso.x + peso.y + peso.z;
	TANGENT = normalize(vec3(n.y + n.z, 0.0, -n.x));
	BINORMAL = normalize(vec3(0.0, n.x + n.z, -n.y));
}

void fragment() {
	vec2 p = vec2(peso.x > peso.z ? sitio.z : sitio.x, sitio.y);
	vec3 pint = tres(pintura, sitio * 0.7).rgb;
	float raya = dot(pint, vec3(0.33)) / 0.075;  // solo interesa lo claro y lo oscuro: el color lo pone la nave
	vec3 hierro = tres(oxido, sitio * 0.9).rgb;
	float rojo = smoothstep(0.02, 0.16, hierro.r - hierro.b);  // dónde el óxido se comió la pintura

	// Juntas entre paneles y remaches. Una vuelta del casco son 16 paneles.
	vec2 q = UV * vec2(8.0, 6.0);
	float fila = floor(q.y);
	q.x += mod(fila, 2.0) * 0.5;
	vec2 c = fract(q);
	vec2 m = min(c, 1.0 - c) * vec2(0.48, 0.7);  // metros hasta el borde
	float borde = min(m.x, m.y);
	float junta = (1.0 - smoothstep(0.004, 0.011, borde)) * paneles;
	vec2 r = vec2(fract((m.x < m.y ? c.y * 0.7 : c.x * 0.48) / 0.08) - 0.5, (borde - 0.035) / 0.08) * 0.08;
	float remache = (1.0 - smoothstep(0.007, 0.011, length(r))) * paneles;

	float sucio = manchas(p * 1.4);
	vec3 base = mix(color, franja, step(0.34, UV.y) * step(UV.y, 0.44) * paneles);
	base *= clamp(raya, 0.55, 1.35) * (1.0 - 0.12 * azar(vec2(floor(q.x), fila)) * paneles);
	base *= 1.0 - 0.35 * smoothstep(0.05, 0.0, borde) * sucio * paneles;  // mugre junto a las juntas
	float cae = smoothstep(0.86 - gastado * 0.66, 0.96 - gastado * 0.66, manchas(p * 0.9 + 11.0) + 0.12 * (1.0 - smoothstep(0.0, 0.07, borde)) * paneles);
	float salta = rojo * cae;
	base *= 1.0 - 0.3 * smoothstep(0.4, 0.75, sucio);
	base = mix(base, hierro * 1.5, salta);
	// Hollín de la entrada: mucho junto al escudo, y lenguas que suben por el casco.
	float lengua = manchas(vec2(UV.x * 14.0, UV.y * 2.2));
	float hollin = smoothstep(0.42, 0.95, UV.y + (lengua - 0.5) * 0.9) * paneles;
	hollin = max(hollin, smoothstep(0.55, 0.78, lengua) * 0.75 * paneles);
	base = mix(base, vec3(0.022, 0.019, 0.017), hollin * 0.88);
	base *= 1.0 - junta * 0.75;

	float h = remache * 0.004 - junta * 0.006;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float d = dot(dx, r1);
	vec3 sube = (dFdx(h) * r1 + dFdy(h) * r2) * sign(d);
	NORMAL = normalize(max(abs(d), 1e-9) * NORMAL - sube);
	NORMAL_MAP = mix(tres(pintura_normal, sitio * 0.7).xyz, tres(oxido_normal, sitio * 0.9).xyz, salta);
	ALBEDO = base;
	METALLIC = mix(0.35, 0.15, max(salta, hollin));
	ROUGHNESS = clamp(mix(0.42 + sucio * 0.25, 0.9, max(salta, hollin)), 0.0, 1.0);
}
