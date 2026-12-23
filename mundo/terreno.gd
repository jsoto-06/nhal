extends RefCounted
# La forma del mundo: dado un punto (x, z) dice a qué altura está el suelo.
# Es una función pura de la semilla: el mismo número da siempre el mismo mundo, en cualquier ordenador.
#
# El mundo mide 1024 x 1024 m. El mar está al sur (z grande); hacia el norte la costa sube a bosque y colinas.
# Lo que el jugador pica se guarda aparte, en "cambios": natural() no lo ve y altura() sí.
#
# Un río baja de norte a sur y desemboca en el mar. Los bordes del mundo se hunden en mar profundo.

const LADO := 1024.0
const NIVEL_MAR := 0.0

var semilla := 1
var pantano := Vector3.ZERO  # x, z, radio del Pantano del Velo (radio 0: no hay)
var montana := Vector3.ZERO   # x, z, radio de las Montañas Hendidas (radio 0: no hay)
const CUMBRE := 38.0
var desierto := Vector3.ZERO   # x, z, radio del Desierto de Vidrio (radio 0: no hay)
var cumbres := Vector3.ZERO    # x, z, radio de las Cumbres Blancas (radio 0: no hay)
const CUMBRE_BLANCA := 46.0
var cambios := {}              # Vector2i(x, z) -> metros que se aparta del terreno natural (lo picado)
var _llave := Mutex.new()      # el mar lee las alturas desde otro hilo
var despejes: Array = []      # como los claros, pero escondiendo lo que hubiera: no mueve la numeración de lo demás
var claros: Array = []   # Vector3(x, z, radio): sitios de la historia sin árboles ni rocas
var _grande := FastNoiseLite.new()
var _medio := FastNoiseLite.new()
var _fino := FastNoiseLite.new()
var _costa := FastNoiseLite.new()
var _rio := FastNoiseLite.new()
var _bosque := FastNoiseLite.new()


func _init(s := 1) -> void:
	semilla = s
	_ruido(_grande, s, 0.0022)
	_ruido(_medio, s + 1, 0.009)
	_ruido(_fino, s + 2, 0.05)
	_ruido(_costa, s + 3, 0.004)
	_ruido(_rio, s + 4, 0.006)
	_ruido(_bosque, s + 5, 0.012)


func _ruido(r: FastNoiseLite, s: int, frecuencia: float) -> void:
	r.seed = s
	r.frequency = frecuencia
	r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	r.fractal_octaves = 3


# Dónde está la orilla del mar en cada x.
func z_costa(x: float) -> float:
	return 800.0 + _costa.get_noise_1d(x) * 70.0


# Por dónde pasa el centro del río en cada z.
func x_rio(z: float) -> float:
	return 520.0 + sin(z * 0.008) * 90.0 + _rio.get_noise_1d(z) * 120.0


# La altura del suelo tal como está ahora, con lo que se haya picado.
func altura(x: float, z: float) -> float:
	return natural(x, z) if cambios.is_empty() else natural(x, z) + cambio(x, z)


# Cuánto se ha picado o rellenado ahí: se reparte entre las cuatro esquinas de su metro cuadrado.
func cambio(x: float, z: float) -> float:
	var v := Vector2i(floori(x), floori(z))
	_llave.lock()
	var a: float = cambios.get(v, 0.0)
	var b: float = cambios.get(v + Vector2i(1, 0), 0.0)
	var c: float = cambios.get(v + Vector2i(0, 1), 0.0)
	var d: float = cambios.get(v + Vector2i(1, 1), 0.0)
	_llave.unlock()
	return lerpf(lerpf(a, b, x - v.x), lerpf(c, d, x - v.x), z - v.y)


func cambiar(parte: Dictionary) -> void:
	_llave.lock()
	cambios.merge(parte, true)
	_llave.unlock()


# La altura que sale de la semilla.
func natural(x: float, z: float) -> float:
	var c := z_costa(x) - z  # metros tierra adentro (negativo: mar)
	var m := _grande.get_noise_2d(x, z)
	var h: float
	if c >= 0.0:
		h = minf(c * 0.03, 2.5) + _fino.get_noise_2d(x, z) * 0.35 * smoothstep(0.0, 30.0, c)
	else:
		h = -10.0 * (1.0 - exp(c * 0.012))
	var tierra := smoothstep(40.0, 140.0, c)
	var dr := absf(x - x_rio(z))
	var cerro := smoothstep(0.0, 0.45, m) * (12.0 + 14.0 * (0.5 + 0.5 * _medio.get_noise_2d(x, z)))
	h += cerro * tierra * smoothstep(10.0, 55.0, dr)
	h = lerpf(h, -2.5, smoothstep(0.28, 0.42, -m) * tierra)  # lagos
	h = lerpf(h, -1.6, (1.0 - smoothstep(4.0, 13.0, dr)) * smoothstep(-10.0, 30.0, c))  # río
	var borde := minf(minf(x, LADO - x), z)
	if borde < 90.0:
		h -= pow(1.0 - borde / 90.0, 2.0) * 25.0
	var dm := Vector2(x - montana.x, z - montana.y).length()
	if dm < montana.z:  # la montaña sube suave (se puede andar) hasta una cumbre llana
		var w := smoothstep(montana.z, 30.0, dm)
		h = lerpf(h, CUMBRE + _fino.get_noise_2d(x, z) * 0.3, w) + _medio.get_noise_2d(x, z) * 3.0 * sin(PI * w)
	var dd := Vector2(x - desierto.x, z - desierto.y).length()
	if dd < desierto.z:  # dunas, y en el centro una llanura
		var dunas := sin(x * 0.11 + _medio.get_noise_2d(x, z) * 4.0) * 1.4 * smoothstep(20.0, 40.0, dd)
		h = lerpf(h, 4.0 + dunas, smoothstep(desierto.z, desierto.z - 80.0, dd))
	var dc := Vector2(x - cumbres.x, z - cumbres.y).length()
	if dc < cumbres.z:
		h = lerpf(h, CUMBRE_BLANCA, smoothstep(cumbres.z, 25.0, dc))
	return h


func en_montana(x: float, z: float) -> bool:
	return Vector2(x - montana.x, z - montana.y).length() < montana.z


func en_desierto(x: float, z: float) -> bool:
	return Vector2(x - desierto.x, z - desierto.y).length() < desierto.z


func en_cumbres(x: float, z: float) -> bool:
	return Vector2(x - cumbres.x, z - cumbres.y).length() < cumbres.z


# Cuánto frío añade la altura en las montañas.
func frio_de_altura(p: Vector3) -> float:
	if en_cumbres(p.x, p.z):
		return clampf((p.y - 14.0) * 2.0, 0.0, 55.0)
	return clampf((p.y - 18.0) * 2.0, 0.0, 40.0) if en_montana(p.x, p.z) else 0.0


func en_tierra(x: float, z: float) -> bool:
	return altura(x, z) > NIVEL_MAR + 0.2


func en_claro(x: float, z: float) -> bool:
	for c in claros:
		if Vector2(x - c.x, z - c.y).length() < c.z:
			return true
	return false


func en_pantano(x: float, z: float) -> bool:
	return Vector2(x - pantano.x, z - pantano.y).length() < pantano.z


# Cuánto bosque hay en ese sitio, de 0 a 1.
func densidad_bosque(x: float, z: float) -> float:
	return clampf(_bosque.get_noise_2d(x, z) * 1.6 + 0.35, 0.0, 1.0)


# Dónde despierta el jugador: una playa tranquila, lejos del río.
func punto_inicial() -> Vector3:
	for paso in range(0, 400, 8):
		for signo in [1.0, -1.0]:
			var x: float = 520.0 + paso * signo
			var z := z_costa(x) - 20.0
			var h := altura(x, z)
			if h > 0.3 and h < 1.4 and absf(x - x_rio(z)) > 40.0:
				return Vector3(x, h, z)
	return Vector3(520.0, altura(520.0, 700.0), 700.0)
