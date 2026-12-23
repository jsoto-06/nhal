extends Node3D
# El cuerpo de un monstruo: la malla esculpida (arte/monstruos/esculpir.py), sus texturas de Poly Haven
# y el movimiento del esqueleto. Solo es aspecto: el choque, el daño y las reglas están en entidades/.

const PIEL := preload("res://arte/monstruos/monstruo.gdshader")
const OJO := preload("res://arte/monstruos/ojo.tres")
const PELO := preload("res://arte/monstruos/pelo.gdshader")
const CAPAS := 9

# Grupo de la malla -> textura, metros que ocupa, tono y ajustes.
const PIELES := {
	"ahogado": {
		"piel": ["tree_bark_03", 0.9, Color(0.78, 0.82, 0.66), {"mojado": 0.9, "gris": 0.6, "b": "brown_mud_leaves_01", "tono_b": Color(0.55, 0.75, 0.4)}],
		"boca": ["tree_bark_03", 0.6, Color(0.42, 0.17, 0.15), {"mojado": 1.0, "gris": 0.8}],
		"alga": ["brown_mud_leaves_01", 0.5, Color(0.42, 0.62, 0.3), {"mojado": 0.9, "gris": 0.4}],
		"cuerno": ["rock_boulder_dry", 0.6, Color(0.34, 0.36, 0.27), {"mojado": 0.7}]},
	"gorm": {
		"piel": ["dark_rock_02", 1.5, Color(1.25, 1.28, 1.35), {"relieve": 1.5, "gris": 0.55, "brasa": Color(0.2, 0.85, 1.0)}],
		"cuerno": ["dark_rock_02", 0.8, Color(1.2, 1.1, 1.1), {"mojado": 0.6, "borde": Color(0.02, 0.08, 0.1)}]},
	"guardian": {
		"piel": ["tiger_rock", 0.9, Color(1.15, 0.72, 0.6), {"mojado": 0.75, "relieve": 1.3, "gris": 0.25}],
		"concha": ["coral_fort_wall_01", 1.3, Color(0.85, 0.6, 0.58), {"mojado": 0.35, "relieve": 1.4, "b": "brown_mud_leaves_01", "tono_b": Color(0.35, 0.5, 0.36)}],
		"percebe": ["rock_boulder_dry", 0.4, Color(0.85, 0.8, 0.72), {"mojado": 0.3}],
		"cuerno": ["tiger_rock", 0.5, Color(0.4, 0.33, 0.34), {"mojado": 0.8}]},
	"hiemal": {
		"piel": ["curly_teddy_natural", 0.6, Color(1.0, 1.08, 1.18), {"pelo": true}],
		"craneo": ["rock_boulder_dry", 0.8, Color(1.15, 1.12, 1.05), {"mojado": 0.25}],
		"hielo": ["snow_02", 0.7, Color(0.55, 0.8, 0.95), {"mojado": 1.0, "borde": Color(0.35, 0.7, 0.9)}],
		"cuerno": ["dark_rock_02", 0.4, Color(0.7, 0.8, 1.0), {"mojado": 0.6}]},
	"coro": {
		"piel": ["dark_rock_02", 0.9, Color(0.75, 0.6, 0.95), {"mojado": 0.9, "brasa": Color(0.55, 0.2, 1.0), "fuerza": 0.9}],
		"tentaculo": ["tree_bark_03", 0.45, Color(0.3, 0.2, 0.4), {"mojado": 1.0, "gris": 0.5, "relieve": 2.0, "borde": Color(0.05, 0.02, 0.1)}],
		"craneo": ["leather_white", 0.7, Color(0.95, 0.9, 0.82), {"mojado": 0.45}],
		"cuerno": ["dark_rock_02", 0.4, Color(0.8, 0.65, 1.0), {"mojado": 0.9, "borde": Color(0.3, 0.12, 0.6)}]},
	"espejismo": {},
}

var especie := ""
var esqueleto: Skeleton3D
var _pieles: Array[ShaderMaterial] = []
var _fase := 0.0
var _reloj := randf() * 10.0
var _ahora := {}   # hueso -> giro que lleva puesto
var _camina := 0.0


# "unico": un material para todo el cuerpo (el vidrio de Espejismo y su reflejo).
func _init(e: String, unico: Material = null) -> void:
	especie = e
	var escena: Node3D = load("res://arte/monstruos/%s.scn" % e).instantiate()
	add_child(escena)
	esqueleto = escena.get_node("Esqueleto")
	for i in esqueleto.get_bone_count():
		_ahora[esqueleto.get_bone_name(i)] = Vector3.ZERO
	for m in esqueleto.get_children():
		if unico and m.name != "ojo":
			m.material_override = unico
		elif m.name == "ojo":
			m.material_override = unico if unico is ShaderMaterial or unico and unico.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else OJO
		else:
			m.material_override = _piel(PIELES[e].get(m.name, ["rock_boulder_dry", 0.4, Color(1.25, 1.12, 0.85), {"mojado": 0.6}]))


func _piel(d: Array) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PIEL
	var ruta := "res://arte/texturas/%s/" % d[0]
	for c in ["color", "normal", "arm"]:
		mat.set_shader_parameter("a_" + c, load(ruta + c + ".jpg"))
	mat.set_shader_parameter("metros", d[1])
	mat.set_shader_parameter("tono", d[2])
	var o: Dictionary = d[3]
	for c in ["mojado", "gris", "relieve", "brasa", "borde"]:
		if o.has(c):
			mat.set_shader_parameter(c, o[c])
	mat.set_shader_parameter("fuerza_brasa", o.get("fuerza", 0.0))
	if o.has("b"):
		mat.set_shader_parameter("b_color", load("res://arte/texturas/%s/color.jpg" % o["b"]))
		mat.set_shader_parameter("tono_b", o["tono_b"])
		mat.set_shader_parameter("cuanto_b", 0.85)
	_pieles.append(mat)
	var debajo: ShaderMaterial = mat
	for i in (CAPAS if o.has("pelo") and Ajustes.calidad > 0 else 0):
		var pelo := ShaderMaterial.new()
		pelo.shader = PELO
		pelo.set_shader_parameter("a_color", load(ruta + "color.jpg"))
		pelo.set_shader_parameter("tono", d[2])
		pelo.set_shader_parameter("capa", (i + 1.0) / CAPAS)
		debajo.next_pass = pelo
		debajo = pelo
		_pieles.append(pelo)
	return mat


func herido(si: bool) -> void:
	for m in _pieles:
		m.set_shader_parameter("rojo", 1.0 if si else 0.0)


# Las grietas de Gorm: apagadas, un rescoldo; abiertas, a plena luz.
func brasas(fuerza: float) -> void:
	for m in _pieles:
		m.set_shader_parameter("fuerza_brasa", fuerza)


# Se llama en cada imagen: qué está haciendo, a qué velocidad avanza (m/s) y cuánto lleva en ese estado.
func mover(delta: float, estado: String, rapidez: float, tiempo: float) -> void:
	_reloj += delta
	_camina = lerpf(_camina, clampf(rapidez / 3.0, 0.0, 1.0), minf(1.0, delta * 6.0))
	_fase += delta * (1.6 + rapidez * 1.15)
	var g := {}
	var resuello := sin(_reloj * 1.7)
	var ataque := estado == "embestir"
	var avisa := estado == "aviso"
	g["mandibula"] = Vector3(-0.55 if avisa else (-0.3 - 0.2 * sin(_reloj * 9.0) if ataque else -0.08 - 0.06 * resuello), 0, 0)
	match especie:
		"ahogado", "gorm":
			_a_dos_patas(g, avisa, ataque, estado == "abierta", resuello)
		"hiemal":
			_a_cuatro_patas(g, avisa, ataque, resuello)
		"guardian":
			_cangrejo(g, avisa, ataque, estado == "concha", tiempo, resuello)
		"espejismo":
			_mantis(g, avisa, ataque, resuello)
		"coro":
			_coro(g, avisa, ataque)
	var k := minf(1.0, delta * (16.0 if ataque else 9.0))
	for h in g:
		var i := esqueleto.find_bone(h)
		if i < 0:
			continue  # no todos tienen mandíbula
		_ahora[h] = _ahora[h].lerp(g[h], k)
		esqueleto.set_bone_pose_rotation(i, Quaternion.from_euler(_ahora[h]))


func _paso(g: Dictionary, arriba: String, abajo: String, fase: float, cuanto: float, dobla: float) -> void:
	g[arriba] = Vector3(sin(fase) * cuanto * _camina, 0, 0)
	g[abajo] = Vector3(dobla * maxf(0.0, cos(fase)) * _camina, 0, 0)


func _a_dos_patas(g: Dictionary, avisa: bool, ataque: bool, abierta: bool, resuello: float) -> void:
	_paso(g, "caderaD", "rodillaD", _fase, 0.55, -0.8)
	_paso(g, "caderaI", "rodillaI", _fase + PI, 0.55, -0.8)
	g["raiz"] = Vector3(0, sin(_fase) * 0.1 * _camina, cos(_fase) * 0.06 * _camina)
	g["pecho"] = Vector3(-0.05 + 0.04 * resuello, -sin(_fase) * 0.16 * _camina, 0)
	g["cabeza"] = Vector3(0.06 * resuello, sin(_reloj * 0.7) * 0.18, sin(_reloj * 0.9) * 0.07)
	for par in [["D", 1.0, 0.0], ["I", -1.0, PI]]:
		var s: float = par[1]
		var h := Vector3(-sin(_fase + par[2]) * 0.45 * _camina + 0.04 * resuello, 0, s * (0.05 + 0.04 * resuello))
		var c := Vector3(0.12 + 0.1 * _camina, 0, 0)
		if avisa:       # se yergue con los brazos en alto
			h = Vector3(1.75, 0, s * 0.45)
			c = Vector3(0.7, 0, 0)
		elif ataque:    # y los descarga corriendo
			h = Vector3(1.15 + 0.55 * sin(_fase * 1.4 + par[2]), -s * 0.35, 0)
			c = Vector3(0.45, 0, 0)
		elif abierta:   # agotado, apoyado en los puños
			h = Vector3(0.55, 0, s * 0.1)
			c = Vector3(-0.2, 0, 0)
		g["hombro" + par[0]] = h
		g["codo" + par[0]] = c
	if avisa:
		g["pecho"] = Vector3(0.3, 0, 0)
		g["cabeza"] = Vector3(0.15, 0, 0.05 * sin(_reloj * 40.0))
	elif ataque:
		g["pecho"] = Vector3(-0.3, 0, 0)
		g["cabeza"] = Vector3(0.3, 0, 0)
	elif abierta:
		g["pecho"] = Vector3(-0.42 + 0.07 * sin(_reloj * 5.0), 0, 0)
		g["cabeza"] = Vector3(-0.25, 0, 0)


func _a_cuatro_patas(g: Dictionary, avisa: bool, ataque: bool, resuello: float) -> void:
	var galope := 1.0 if ataque else 0.0
	_paso(g, "hombroD", "codoD", _fase, 0.6, 0.0)
	_paso(g, "hombroI", "codoI", _fase + lerpf(PI, 0.5, galope), 0.6, 0.0)
	_paso(g, "caderaD", "rodillaD", _fase + lerpf(PI, 2.8, galope), 0.6, 0.0)
	_paso(g, "caderaI", "rodillaI", _fase + lerpf(0.0, 3.3, galope), 0.6, 0.0)
	for par in [["D", 0.0], ["I", lerpf(PI, 0.5, galope)]]:
		g["codo" + par[0]] = Vector3(-0.8 * maxf(0.0, cos(_fase + par[1])) * _camina, 0, 0)
	for par in [["D", lerpf(PI, 2.8, galope)], ["I", lerpf(0.0, 3.3, galope)]]:
		g["rodilla" + par[0]] = Vector3(-0.5 * maxf(0.0, cos(_fase + par[1])) * _camina, 0, 0)
	g["pecho"] = Vector3(0.03 * resuello + 0.12 * sin(_fase) * galope, 0, 0)
	g["cuello"] = Vector3(-0.05 + 0.04 * resuello, sin(_reloj * 0.6) * 0.18, 0)
	g["cabeza"] = Vector3(0.05 * sin(_reloj * 1.1), sin(_reloj * 0.6 + 0.5) * 0.2, 0)
	g["cola"] = Vector3(0.15 * sin(_reloj * 1.4), 0.3 * sin(_reloj * 1.1), 0)
	if avisa:   # agacha la cuerna y escarba
		g["cuello"] = Vector3(-0.5, 0, 0)
		g["cabeza"] = Vector3(-0.35, 0, 0.12 * sin(_reloj * 14.0))
		g["hombroD"] = Vector3(0.5 * sin(_reloj * 11.0), 0, 0)
	elif ataque:
		g["cuello"] = Vector3(-0.42, 0, 0)
		g["cabeza"] = Vector3(-0.2, 0, 0)


func _cangrejo(g: Dictionary, avisa: bool, ataque: bool, metido: bool, _tiempo: float, resuello: float) -> void:
	for i in 3:
		for par in [["D", 1.0], ["I", -1.0]]:
			var s: float = par[1]
			var f := _fase * 1.5 + i * 2.1 + (PI if s < 0 else 0.0)
			var alza := maxf(0.0, cos(f)) * _camina
			g["pata%d%s" % [i, par[0]]] = Vector3(0, s * sin(f) * 0.32 * _camina, s * (alza * 0.35 + (0.75 if metido else 0.0)))
			g["canilla%d%s" % [i, par[0]]] = Vector3(0, 0, s * (alza * 0.15 - (1.3 if metido else 0.0)))
	g["raiz"] = Vector3(0.02 * resuello, 0, 0.03 * sin(_fase * 1.5) * _camina)
	g["cabeza"] = Vector3(0.05 * resuello, sin(_reloj * 0.8) * 0.12, 0)
	for par in [["D", 1.0], ["I", -1.0]]:
		var s: float = par[1]
		var b := Vector3(0.08 * resuello, 0.1 * s * sin(_reloj + s), 0)
		var pinza := 0.12 + 0.12 * sin(_reloj * 2.0 + s)
		if avisa:
			b = Vector3(0.75, -s * 0.35, s * 0.25)
			pinza = 0.5
		elif ataque:
			b = Vector3(0.15, s * 0.3, 0)
			pinza = 0.5 * absf(sin(_reloj * 12.0))
		elif metido:
			b = Vector3(-0.1, s * 0.85, 0)
			pinza = 0.0
		g["brazo" + par[0]] = b
		g["dedo" + par[0]] = Vector3(0, s * pinza, 0)
	if metido:
		g["cabeza"] = Vector3(-0.35, 0, 0)


func _mantis(g: Dictionary, avisa: bool, ataque: bool, resuello: float) -> void:
	for i in 2:
		for par in [["D", 1.0], ["I", -1.0]]:
			var s: float = par[1]
			var f := _fase * 1.4 + i * PI + (PI if s < 0 else 0.0)
			g["pata%d%s" % [i, par[0]]] = Vector3(0, s * sin(f) * 0.4 * _camina, s * maxf(0.0, cos(f)) * 0.35 * _camina)
	g["pecho"] = Vector3(0.05 * resuello + (0.25 if avisa else (-0.3 if ataque else 0.0)), 0, 0)
	g["cabeza"] = Vector3(0, sin(_reloj * 1.3) * 0.4, sin(_reloj * 0.9) * 0.2)
	for par in [["D", 1.0], ["I", -1.0]]:
		g["hombro" + par[0]] = Vector3(0.9 if avisa else (0.4 * sin(_reloj * 14.0 + par[1]) if ataque else 0.06 * resuello), 0, 0)
		g["mano" + par[0]] = Vector3(0.8 if avisa else (0.6 + 0.5 * sin(_reloj * 14.0 + par[1]) if ataque else 0.0), 0, 0)


func _coro(g: Dictionary, avisa: bool, ataque: bool) -> void:
	g["raiz"] = Vector3(0.05 * sin(_reloj * 0.8), 0, 0.05 * cos(_reloj * 0.7))
	var agita := 2.2 if ataque or avisa else 1.0
	for i in 6:
		g["cara%d" % i] = Vector3(0.09 * sin(_reloj * 1.6 * agita + i), 0.12 * sin(_reloj * 1.1 * agita + i * 2.0), 0.14 * sin(_reloj * 0.9 * agita + i * 1.3)) * agita
	for i in 10:
		var a := i * PI / 5.0 + 0.3
		var eje := Vector3(-cos(a), 0, -sin(a))   # sube y baja en su propia dirección
		for j in 4:
			var onda := sin(_reloj * 1.5 * agita - j * 0.9 + i * 1.7)
			g["tent%d_%d" % [i, j]] = eje * onda * 0.11 * agita * (1.0 + _camina * 0.5) + Vector3(0, 0.14 * cos(_reloj * 1.1 * agita - j * 0.8 + i), 0) + (eje * (-0.22) if avisa and j < 2 else Vector3.ZERO)
