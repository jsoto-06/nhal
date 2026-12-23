extends RefCounted
# Qué nota un animal. Solo cálculo, para poder probarlo aparte.
# "s" son sus sentidos (vista, oido, olfato en metros). "frente" es hacia dónde mira.
# "viento" es hacia dónde sopla: el olor viaja con él.

const APERTURA := 0.35  # la vista cubre unos 140 grados por delante


static func nota(s: Dictionary, animal: Vector3, frente: Vector3, presa: Vector3, agachado: bool, velocidad: float, viento: Vector3, noche: bool, dormido: bool) -> String:
	var v := Vector3(presa.x - animal.x, 0.0, presa.z - animal.z)
	var d := v.length()
	var dir := v.normalized()
	var flojo := 0.5 if dormido else 1.0
	var vista: float = s["vista"] * (0.5 if agachado else 1.0) * (0.6 if noche else 1.0)
	if not dormido and d < vista and frente.dot(dir) > APERTURA:
		return "vista"
	var ruido := 0.0
	if velocidad > 0.3:
		ruido = 0.25 if agachado else (2.0 if velocidad > 5.0 else 1.0)
	if d < s["oido"] * ruido * flojo:
		return "oido"
	if d < s["olfato"] * flojo and viento.dot(-dir) > 0.7:
		return "olfato"
	return ""
