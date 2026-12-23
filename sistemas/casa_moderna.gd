extends RefCounted
# Una casa moderna de dos plantas, pieza a pieza y con las reglas de siempre: cada una se pone solo si encaja y se sostiene.
# La pide el menú de construir con Superdios. El norte (z menor) es la entrada; el sur, los ventanales y el mar.

const Texto := preload("res://nucleo/texto.gd")
const Construccion := preload("res://sistemas/construccion.gd")
const Trozo := preload("res://mundo/trozo.gd")
const S := Construccion.S
const ANCHO := 6  # casillas de 3 m; en z va de -1 (el porche) a 5 (la terraza)
const BUSCAR := 16  # a cuántas casillas de ti se busca sitio


# [tipo, material, casilla (x, piso, z, sitio), giro]. En los muebles el sitio es 10 + columna + 3 * fila.
static func plano() -> Array:
	var l := []
	var pon := func(tipo: String, mat: String, x: int, lv: int, z: int, w: int, giro := 0): l.append([tipo, mat, Vector4i(x, lv, z, w), giro])
	var fila := func(tipos: Array, lv: int, z: int):  # paredes a lo largo de X
		for x in tipos.size():
			if tipos[x]:
				pon.call(tipos[x][0], tipos[x][1], x, lv, z, 1)
	var lado := func(tipos: Array, lv: int, x: int):  # paredes a lo largo de Z
		for z in tipos.size():
			if tipos[z]:
				pon.call(tipos[z][0], tipos[z][1], x, lv, z, 2)
	var ladrillo := ["pared", "piedra"]
	var ladrillo_v := ["pared_ventana", "piedra"]
	var tabla := ["pared", "madera"]
	var tabla_v := ["pared_ventana", "madera"]
	var lisa := ["pared_lisa", "piedra"]
	var puerta := ["pared_puerta", "madera"]
	var vidrio := ["pared_cristal", "hierro"]
	var vidrio_p := ["ventanal_puerta", "hierro"]

	# Planta baja
	for z in 6:
		for x in ANCHO:
			pon.call("cimiento", "piedra", x, 0, z, 0)
	for x in [1, 2, 3]:
		pon.call("cimiento", "piedra", x, 0, -1, 0)
	for e in [[0, 0], [6, 0], [0, 2], [6, 2], [0, 3], [6, 3], [0, 4], [6, 4], [2, 1], [2, 2], [2, 3], [4, 3], [2, 4], [4, 4], [1, -1], [4, -1]]:
		pon.call("columna", "piedra", e[0], 0, e[1], 3)
	fila.call([ladrillo, ladrillo_v, vidrio_p, ladrillo, ladrillo, ladrillo_v], 0, 0)
	fila.call([vidrio, vidrio_p, vidrio, vidrio, vidrio_p, vidrio], 0, 4)
	lado.call([ladrillo, ladrillo_v, vidrio, vidrio], 0, 0)
	lado.call([ladrillo, ladrillo_v, vidrio, vidrio], 0, 6)
	fila.call([puerta, null, null, null, lisa], 0, 1)
	fila.call([null, null, null, null, puerta, ladrillo], 0, 2)
	lado.call([lisa], 0, 1)
	lado.call([lisa], 0, 2)
	lado.call([puerta, lisa], 0, 4)
	lado.call([lisa], 0, 5)
	for x in ANCHO:
		pon.call("viga", "madera", x, 0, 3, 5)
	pon.call("escalera", "madera", 3, 0, 1, 4)

	# Planta de arriba, con el balcón sobre el salón
	for x in [1, 2, 3]:
		pon.call("techo", "piedra", x, 1, -1, 0)
	for z in 4:
		for x in ANCHO:
			if not (x == 3 and z == 1):
				pon.call("suelo", "madera", x, 1, z, 0)
	for e in [[0, 0], [6, 0], [0, 3], [6, 3], [2, 3], [4, 3], [2, 0], [4, 0]]:
		pon.call("columna", "piedra", e[0], 1, e[1], 3)
	fila.call([tabla_v, tabla, vidrio, vidrio, tabla, tabla_v], 1, 0)
	fila.call([vidrio, vidrio_p, vidrio, vidrio_p, vidrio_p, vidrio], 1, 3)
	lado.call([tabla, tabla_v, vidrio], 1, 0)
	lado.call([tabla, tabla_v, vidrio], 1, 6)
	fila.call([null, lisa, null, null, lisa, lisa], 1, 1)
	lado.call([puerta], 1, 1)
	lado.call([puerta, puerta, lisa], 1, 2)
	lado.call([puerta, lisa, puerta], 1, 4)
	for x in ANCHO:
		pon.call("barandilla", "hierro", x, 1, 4, 1)
	pon.call("barandilla", "hierro", 0, 1, 3, 2)
	pon.call("barandilla", "hierro", 6, 1, 3, 2)
	pon.call("barandilla", "hierro", 3, 1, 1, 2)
	pon.call("barandilla", "hierro", 3, 1, 2, 1)

	# Cubierta plana, y sobre el balcón un ala que sube hacia el mar
	for z in 3:
		for x in ANCHO:
			pon.call("techo", "piedra", x, 2, z, 0)
	for x in ANCHO:
		pon.call("tejado", "piedra", x, 2, 3, 4, 2)

	var mueble := func(tipo: String, mat: String, lv: int, x: int, z: int, col: int, fil: int, giro := 0): pon.call(tipo, mat, x, lv, z, 10 + col + 3 * fil, giro)
	# Porche y recibidor
	mueble.call("aplique", "hierro", 0, 3, -1, 0, 2, 2)
	mueble.call("aplique", "hierro", 0, 1, -1, 2, 2, 2)
	mueble.call("planta_grande", "piedra", 0, 3, -1, 1, 2)
	mueble.call("planta_grande", "piedra", 0, 1, -1, 1, 2)
	mueble.call("lampara_moderna", "hierro", 0, 2, 0, 1, 1)
	mueble.call("aparador", "madera", 0, 3, 0, 1, 0)
	mueble.call("cuadro", "madera", 0, 3, 0, 0, 0)
	mueble.call("reloj", "madera", 0, 4, 1, 1, 0)
	mueble.call("espejo", "madera", 0, 2, 0, 0, 1, 1)
	# Cocina
	mueble.call("encimera", "madera", 0, 0, 1, 0, 0, 1)
	mueble.call("fregadero", "madera", 0, 0, 1, 0, 1, 1)
	mueble.call("encimera", "madera", 0, 0, 1, 0, 2, 1)
	mueble.call("encimera", "madera", 0, 1, 0, 0, 0)
	mueble.call("cocina", "hierro", 0, 1, 0, 1, 0)
	mueble.call("nevera", "hierro", 0, 1, 0, 2, 0)
	mueble.call("encimera", "madera", 0, 1, 1, 0, 1, 2)
	mueble.call("encimera", "madera", 0, 1, 1, 1, 1, 2)
	mueble.call("taburete", "madera", 0, 1, 1, 0, 2, 2)
	mueble.call("taburete", "madera", 0, 1, 1, 1, 2, 2)
	mueble.call("lampara_moderna", "hierro", 0, 1, 0, 1, 2)
	mueble.call("lampara_moderna", "hierro", 0, 0, 1, 2, 1)
	# Almacén
	mueble.call("libreria", "madera", 0, 0, 0, 0, 1, 1)
	mueble.call("barril", "madera", 0, 0, 0, 0, 0)
	mueble.call("caja", "madera", 0, 0, 0, 0, 2, 1)
	mueble.call("aplique", "hierro", 0, 0, 0, 2, 1, 3)
	# Comedor
	mueble.call("mesa_larga", "madera", 0, 1, 2, 0, 2)
	for s in [[0, 2], [1, 0], [1, 1]]:
		mueble.call("silla_comedor", "madera", 0, s[0], 2, s[1], 1)
		mueble.call("silla_comedor", "madera", 0, s[0], 3, s[1], 0, 2)
	mueble.call("lampara_moderna", "hierro", 0, 0, 2, 2, 2)
	mueble.call("lampara_moderna", "hierro", 0, 1, 2, 1, 2)
	mueble.call("planta_grande", "piedra", 0, 0, 3, 0, 2)
	# Salón
	mueble.call("chimenea", "piedra", 0, 5, 2, 1, 0)
	mueble.call("mesa_centro", "madera", 0, 5, 2, 1, 2)
	mueble.call("sofa", "madera", 0, 5, 3, 1, 1, 2)
	mueble.call("butaca", "madera", 0, 5, 3, 0, 0, 1)
	mueble.call("planta_grande", "piedra", 0, 5, 3, 2, 2)
	mueble.call("lampara_moderna", "hierro", 0, 4, 3, 2, 0)
	mueble.call("lampara_moderna", "hierro", 0, 3, 2, 0, 2)
	mueble.call("butaca", "madera", 0, 2, 3, 2, 1, 3)
	mueble.call("butaca", "madera", 0, 2, 3, 0, 1, 1)
	mueble.call("mesa_redonda", "madera", 0, 2, 3, 1, 1)
	mueble.call("planta", "piedra", 0, 3, 3, 2, 2)
	mueble.call("alfombra", "madera", 0, 5, 3, 1, 0)
	# Baño de abajo
	mueble.call("banera", "piedra", 0, 4, 0, 1, 0)
	mueble.call("lavabo", "piedra", 0, 4, 0, 2, 1, 3)
	mueble.call("planta", "piedra", 0, 4, 0, 2, 2)
	mueble.call("inodoro", "piedra", 0, 4, 0, 1, 2, 2)
	mueble.call("aplique", "hierro", 0, 4, 0, 0, 2, 2)
	# Estudio, con cama para invitados
	mueble.call("escritorio", "hierro", 0, 5, 0, 1, 0)
	mueble.call("silla_comedor", "madera", 0, 5, 0, 1, 1, 2)
	mueble.call("planta", "piedra", 0, 5, 0, 2, 0)
	mueble.call("cama_grande", "madera", 0, 5, 1, 1, 1, 3)
	mueble.call("libreria", "madera", 0, 4, 1, 0, 1, 1)
	mueble.call("lampara_moderna", "hierro", 0, 4, 1, 2, 1)
	# Terraza
	for x in [0, 5]:
		mueble.call("farol", "hierro", 0, x, 5, 0 if x == 0 else 2, 2)
		mueble.call("planta_grande", "piedra", 0, x, 4, 0 if x == 0 else 2, 0)
	mueble.call("mesa_comer", "hierro", 0, 2, 5, 1, 0)
	mueble.call("banco", "hierro", 0, 2, 5, 0, 0, 1)
	mueble.call("banco", "hierro", 0, 2, 5, 2, 0, 3)
	mueble.call("banco", "piedra", 0, 4, 5, 0, 1)
	mueble.call("estatua", "piedra", 0, 5, 5, 0, 1)
	mueble.call("farol", "hierro", 0, 3, 5, 2, 2)
	# Dormitorio principal
	mueble.call("cama_grande", "madera", 1, 0, 1, 1, 2, 1)
	mueble.call("mesita", "madera", 1, 0, 1, 0, 1, 1)
	mueble.call("mesita", "madera", 1, 0, 2, 0, 0, 1)
	mueble.call("estanteria", "madera", 1, 0, 0, 0, 1, 1)
	mueble.call("espejo", "madera", 1, 0, 0, 2, 0, 3)
	mueble.call("comoda", "madera", 1, 1, 1, 0, 0)
	mueble.call("cuadro", "madera", 1, 1, 1, 1, 0)
	mueble.call("lampara_moderna", "hierro", 1, 1, 1, 0, 2)
	mueble.call("butaca", "madera", 1, 1, 2, 2, 0, 3)
	mueble.call("planta_grande", "piedra", 1, 0, 2, 0, 2)
	mueble.call("alfombra", "madera", 1, 0, 1, 2, 2, 1)
	# Baño de arriba
	mueble.call("banera", "piedra", 1, 1, 0, 1, 0)
	mueble.call("lavabo", "piedra", 1, 1, 0, 1, 2, 2)
	mueble.call("inodoro", "piedra", 1, 1, 0, 0, 2, 2)
	mueble.call("aplique", "hierro", 1, 1, 0, 2, 0)
	mueble.call("planta", "piedra", 1, 1, 0, 2, 2)
	# Distribuidor y zona de descanso
	mueble.call("planta_grande", "piedra", 1, 3, 0, 1, 0)
	mueble.call("lampara_moderna", "hierro", 1, 2, 0, 1, 1)
	mueble.call("sofa", "madera", 1, 2, 2, 0, 1, 1)
	mueble.call("mesa_centro", "madera", 1, 2, 2, 1, 1)
	mueble.call("butaca", "madera", 1, 2, 2, 2, 1, 3)
	mueble.call("lampara_moderna", "hierro", 1, 2, 1, 1, 2)
	mueble.call("planta", "piedra", 1, 2, 2, 0, 2)
	mueble.call("alfombra", "madera", 1, 2, 2, 1, 0)
	# Segunda habitación
	mueble.call("cama_grande", "madera", 1, 5, 0, 0, 1)
	mueble.call("mesita", "madera", 1, 4, 0, 2, 0)
	mueble.call("comoda", "madera", 1, 5, 0, 2, 2, 2)
	mueble.call("lampara_moderna", "hierro", 1, 4, 0, 1, 1)
	mueble.call("cuadro", "madera", 1, 4, 0, 1, 2, 2)
	mueble.call("alfombra", "madera", 1, 4, 0, 2, 1, 1)
	# Tercera habitación
	mueble.call("cama_grande", "madera", 1, 5, 1, 1, 1, 3)
	mueble.call("mesita", "madera", 1, 5, 1, 2, 0, 3)
	mueble.call("mesita", "madera", 1, 5, 1, 2, 2, 3)
	mueble.call("escritorio", "hierro", 1, 4, 1, 1, 0)
	mueble.call("silla_comedor", "madera", 1, 4, 1, 1, 1, 2)
	mueble.call("libreria", "madera", 1, 4, 1, 0, 2, 1)
	mueble.call("lampara_moderna", "hierro", 1, 4, 2, 2, 0)
	mueble.call("butaca", "madera", 1, 5, 2, 1, 1, 3)
	mueble.call("planta_grande", "piedra", 1, 5, 2, 2, 2)
	mueble.call("alfombra", "madera", 1, 5, 1, 0, 1, 1)
	# Balcón
	mueble.call("banco", "hierro", 1, 2, 3, 0, 1)
	mueble.call("mesa_redonda", "madera", 1, 2, 3, 1, 1)
	mueble.call("banco", "hierro", 1, 2, 3, 2, 1)
	mueble.call("planta_grande", "piedra", 1, 0, 3, 0, 2)
	mueble.call("planta_grande", "piedra", 1, 5, 3, 2, 2)
	mueble.call("farol", "hierro", 1, 0, 3, 0, 0)
	mueble.call("farol", "hierro", 1, 5, 3, 2, 0)
	return l


# Los cofres del almacén: metros desde la esquina de la casa, y giro.
const COFRES := [[Vector3(1.6, 0, 0.5), 0.0], [Vector3(2.55, 0, 2.0), -PI / 2.0]]


# La esquina (casilla) más cercana a ese punto donde cabe entera, o Vector2i.MAX. No tala, no allana y no pisa nada.
static func buscar_sitio(mundo, cerca: Vector3) -> Vector2i:
	var medio := Vector2i(floori(cerca.x / S) - ANCHO / 2, floori(cerca.z / S) - 2)
	var sitios := []
	for dz in range(-BUSCAR, BUSCAR + 1):
		for dx in range(-BUSCAR, BUSCAR + 1):
			sitios.append(medio + Vector2i(dx, dz))
	sitios.sort_custom(func(a, b): return (a - medio).length_squared() < (b - medio).length_squared())
	var suelos := _cimientos()
	for aire in [3.5, 0.3]:  # mejor sin copas de árbol encima; si no hay, donde quepa
		var estorbos := _estorbos(mundo, aire)
		estorbos.append(Vector3(cerca.x, cerca.z, 4.0))  # ni encima de ti
		for s in sitios:
			if _cabe(mundo, s, suelos, estorbos):
				return s
	return Vector2i.MAX


static func _cimientos() -> Array:
	return plano().filter(func(p): return p[0] == "cimiento").map(func(p): return Vector2i(p[2].x, p[2].z))


# Troncos y rocas, los lugares de la historia, la nave y lo que haya puesto el jugador: Vector3(x, z, radio).
static func _estorbos(mundo, aire: float) -> Array:
	var l := []
	for t in mundo.trozos.values():
		var o: PackedFloat32Array = t.obstaculos
		for i in range(0, o.size(), 3):
			if o[i + 2] > 0.0:
				l.append(Vector3(o[i], o[i + 1], o[i + 2] + aire))
	for p in mundo.historia.lugares.values():
		if p is Vector3:
			l.append(Vector3(p.x, p.z, 9.0))
	var nave: Vector3 = mundo.cofre_inicial.position
	l.append(Vector3(nave.x, nave.z, 12.0))
	for n in mundo.get_tree().get_nodes_in_group("interactuables"):
		l.append(Vector3(n.global_position.x, n.global_position.z, 1.5))
	for k in mundo.edificio.logica.piezas:
		var c := Construccion.posicion(k, 0.0)
		l.append(Vector3(c.x, c.z, 4.0))
	return l


static func _cabe(mundo, s: Vector2i, suelos: Array, estorbos: Array) -> bool:
	var alto := -INF
	var bajo := INF
	for c in suelos:
		for d in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0.5)]:
			var p: Vector2 = (Vector2(s + c) + d) * S
			if not mundo.tiene_suelo(Vector3(p.x, 0, p.y)):
				return false
			var h: float = mundo.terreno.altura(p.x, p.y)
			alto = maxf(alto, h)
			bajo = minf(bajo, h)
			if bajo < 0.5 or alto - bajo > 1.6:
				return false
	var marco := Rect2(Vector2(s + Vector2i(0, -1)) * S, Vector2(ANCHO, 7) * S)
	for e in estorbos:
		var p := Vector2(float(e.x), float(e.y))
		if p.distance_to(p.clamp(marco.position, marco.end)) < e.z:
			return false
	return true


# La levanta poco a poco, para que se vea crecer. Devuelve lo que no se ha podido poner (vacío: está entera).
static func levantar(mundo, s: Vector2i, por_imagen := 6) -> Array:
	var e = mundo.edificio
	var faltan := plano()
	for p in faltan:
		p[2] += Vector4i(s.x, 0, s.y, 0)
	# El primer cimiento da la altura a los demás: se empieza por donde el terreno está más alto y se sigue por los vecinos.
	var suelos := faltan.filter(func(p): return p[0] == "cimiento")
	var alto := func(p) -> float: return e.logica._y_libre(p[2].x, p[2].z, mundo.terreno)
	suelos.sort_custom(func(a, b): return alto.call(a) > alto.call(b))
	var orden := [suelos.pop_front()]
	while not suelos.is_empty():
		var i := suelos.find_custom(func(p): return orden.any(func(o): return absi(o[2].x - p[2].x) + absi(o[2].z - p[2].z) == 1))
		orden.append(suelos.pop_at(i))
	faltan = orden + faltan.filter(func(p): return p[0] != "cimiento")
	var n := 0
	while not faltan.is_empty():
		var quedan := []
		for p in faltan:
			if not _poner(e, mundo.terreno, p):
				quedan.append(p)
				continue
			n += 1
			if por_imagen > 0 and n % por_imagen == 0:
				await mundo.get_tree().process_frame
		if quedan.size() == faltan.size():
			break
		faltan = quedan
	var base: Dictionary = e.logica.piezas.get(orden[0][2], {"y": 0.0})
	for c in COFRES:
		mundo.colocar("cofre", Vector3(s.x * S, base["y"], s.y * S) + c[0]).rotation.y = c[1]
	# Las plantas, ramas y piedras que quedan debajo, como si las hubieras cogido antes de construir.
	for t in mundo.trozos.values():
		for i in t.recolectables.size() / Trozo.PASO:
			var b: int = i * Trozo.PASO
			var k := Vector4i(floori(t.recolectables[b + 1] / S), 0, floori(t.recolectables[b + 3] / S), 0)
			if e.logica.piezas.has(k):
				mundo._retirar(Vector3i(t.cx, t.cz, i))
	return faltan


# Como si la pusiera el jugador apuntando ahí.
static func _poner(e, terreno, p: Array) -> bool:
	var k: Vector4i = p[2]
	var punto := Construccion.posicion(k, 0.0)
	for c in e.logica.candidatos(p[0], punto, terreno):
		if c["key"] == k and c["motivo"] == "":
			return e.poner(c, p[1], p[3])
	return false


# Desde el menú de construir: elige sitio cerca de quien la pide y la levanta.
static func pedir(j) -> void:
	var s := buscar_sitio(j.mundo, j.global_position)
	if s == Vector2i.MAX:
		j.mensaje.emit(Texto.de("casa.no_cabe"))
		return
	var centro := Vector3((s.x + 3) * S, 0, (s.y + 2.5) * S)
	var rumbo := Vector2(centro.x - j.global_position.x, centro.z - j.global_position.z)
	j.mensaje.emit(Texto.de("casa.levantando", {"n": int(rumbo.length()), "rumbo": j.mundo.fauna.rumbo(Vector3(rumbo.x, 0, rumbo.y))}))
	var faltan: Array = await levantar(j.mundo, s)
	j.mensaje.emit(Texto.de("casa.terminada") if faltan.is_empty() else Texto.varios("casa.faltan", faltan.size()))
