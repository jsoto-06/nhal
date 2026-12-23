// El cielo del juego: fotos HDRI de Poly Haven (día, atardecer, noche y lluvia) mezcladas según la hora y el tiempo,
// el sol y la luna del juego por delante y, cerca de un monstruo, la foto de su guarida encima.
shader_type sky;
render_mode use_debanding;

uniform sampler2D foto_dia : filter_linear, source_color, repeat_enable, hint_default_black;
uniform sampler2D foto_tarde : filter_linear, source_color, repeat_enable, hint_default_black;
uniform sampler2D foto_noche : filter_linear, source_color, repeat_enable, hint_default_black;
uniform sampler2D foto_lluvia : filter_linear, source_color, repeat_enable, hint_default_black;
uniform float dia = 1.0;
uniform float tarde = 0.0;
uniform float luz_tarde = 1.0;
uniform float lluvia = 0.0;
uniform float giro = 0.0;        // las nubes y las estrellas dan una vuelta al día, con el sol
uniform float giro_tarde = 0.0;  // el resplandor del atardecer (o del amanecer) siempre donde está el sol
uniform vec3 noche_arriba : source_color = vec3(0.02, 0.045, 0.12);
uniform vec3 noche_abajo : source_color = vec3(0.09, 0.14, 0.25);

uniform sampler2D panorama : filter_linear, source_color, hint_default_black;
uniform float peso = 0.0;
uniform float luz = 1.0;
uniform float baja = 0.0;   // cuánto se hunde la foto tras el horizonte (tapa unas cabañas que salen en la del desierto)
uniform vec3 tinte : source_color = vec3(1.0);

const float SOL = 0.20943951;  // 12 grados de resplandor

vec3 viveza(vec3 c, float cuanta) {
	return max(mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, cuanta), vec3(0.0));
}

vec3 astro(vec3 cielo, vec3 mira, vec3 dir, vec3 color, float energia, float medida) {
	float a = acos(clamp(dot(dir, mira), -1.0, 1.0));
	if (a < medida) {
		return color * energia;
	}
	if (a < SOL) {
		float c = (a - medida) / (SOL - medida);
		return mix(color * energia, cielo, clamp(1.0 - pow(1.0 - c, 1.0 / 0.15), 0.0, 1.0));
	}
	return cielo;
}

void sky() {
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / TAU, acos(clamp(EYEDIR.y, -1.0, 1.0)) / PI);
	vec2 girada = uv + vec2(giro, 0.0);
	float bajo = 1.0 - clamp(EYEDIR.y, 0.0, 1.0);

	vec3 color = vec3(0.0);
	if (dia < 1.0) {
		// De la foto de noche solo se usan las estrellas: a cada punto se le resta lo que brilla a su alrededor,
		// y así desaparece el resplandor de ciudad, que en un lado de la foto llega muy alto.
		float e = dot(texture(foto_noche, girada).rgb, vec3(0.3333));
		float cerca = 0.0;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * TAU / 8.0;
			cerca += dot(texture(foto_noche, girada + vec2(cos(a), sin(a) * 2.0) * 0.003).rgb, vec3(0.3333)) / 8.0;
		}
		e = max(e - cerca * 1.06, 0.0) * smoothstep(0.04, 0.16, EYEDIR.y) * 1.6;
		color = mix(noche_arriba, noche_abajo, bajo * bajo * bajo) + min(e, 2.5) * vec3(0.32, 0.36, 0.45);
	}
	if (dia > 0.0) {
		color = mix(color, viveza(min(texture(foto_dia, girada).rgb, vec3(1.7)), 1.3), dia);
	}
	if (tarde > 0.0) {
		color = mix(color, viveza(min(texture(foto_tarde, uv + vec2(giro_tarde, 0.0)).rgb, vec3(5.0)), 1.35) * mix(vec3(0.95, 0.85, 0.95), vec3(1.35, 0.8, 0.5), bajo * bajo) * luz_tarde, tarde);
	}
	if (LIGHT0_ENABLED) {
		color = astro(color, EYEDIR, LIGHT0_DIRECTION, LIGHT0_COLOR, LIGHT0_ENERGY, LIGHT0_SIZE);
	}
	if (LIGHT1_ENABLED) {
		color = astro(color, EYEDIR, LIGHT1_DIRECTION, LIGHT1_COLOR, LIGHT1_ENERGY, LIGHT1_SIZE);
	}
	if (lluvia > 0.0) {
		color = mix(color, texture(foto_lluvia, girada).rgb * vec3(0.27, 0.29, 0.32) * mix(0.05, 1.0, dia), lluvia);
	}
	if (peso > 0.0) {
		vec3 foto = min(texture(panorama, vec2(SKY_COORDS.x, max(SKY_COORDS.y - baja, 0.0))).rgb, vec3(12.0)) * tinte * luz;
		color = mix(color, foto, peso);
	}
	COLOR = color;
}
