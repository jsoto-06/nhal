// El viento que mueve hojas y troncos: los dos usan la misma cuenta para que no se separen.
// Viene del mar (empuja hacia el norte, -z) y llega a rachas.
vec3 viento(vec3 punto, mat4 modelo, float cuanto, float temblor_hoja, float t) {
	vec3 base = modelo[3].xyz;
	vec3 mundo = (modelo * vec4(punto, 1.0)).xyz;
	float racha = 0.6 + 0.4 * sin(t * 0.7 + base.x * 0.07 + base.z * 0.11);
	float vaiven = sin(t * 1.8 + base.x * 0.9 + base.z * 0.7);
	vec3 empuje = vec3(0.25 * vaiven, 0.0, -0.55 - 0.45 * vaiven) * 0.16 * racha * cuanto;
	empuje += vec3(sin(t * 5.0 + mundo.x * 3.1), sin(t * 4.3 + mundo.z * 2.7), 0.0) * temblor_hoja * cuanto * racha;
	return inverse(mat3(modelo)) * empuje;
}
