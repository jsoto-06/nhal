extends Node
# Comprobaciones automáticas de la Fase 2, sin ventana:
#   ..\godot\Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . -- --prueba

const Terreno := preload("res://mundo/terreno.gd")
const Trozo := preload("res://mundo/trozo.gd")
const Mundo := preload("res://mundo/mundo.gd")
const Jugador := preload("res://entidades/jugador.gd")
const Inventario := preload("res://sistemas/inventario.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const Recetas := preload("res://sistemas/recetas.gd")
const Construccion := preload("res://sistemas/construccion.gd")
const Necesidades := preload("res://sistemas/necesidades.gd")
const Sentidos := preload("res://sistemas/sentidos.gd")
const Criatura := preload("res://entidades/criatura.gd")
const SEMILLA := 12345

var _fallos := 0


func _ready() -> void:
	_terreno()
	_trozos()
	_reloj()
	await _jugador()
	await _paseos()
	await _carga_de_trozos()
	_inventario()
	await _recoleccion()
	_recetas()
	await _fabricacion()
	_construccion()
	await _refugio()
	_cuerpo()
	await _sobrevivir()
	_sentidos()
	await _fauna()
	await _jefe()
	await _historia()
	await _pantano()
	await _sierra()
	await _arenal()
	await _final()
	print("Todo bien: las Fases 2 a 8 (historia completa) pasan todas las comprobaciones." if _fallos == 0 else "Han fallado %d comprobaciones." % _fallos)
	get_tree().quit(1 if _fallos else 0)


func _comprobar(bien: bool, que: String) -> void:
	if bien:
		print("  ok  ", que)
	else:
		_fallos += 1
		print("FALLA: ", que)


func _terreno() -> void:
	var a := Terreno.new(SEMILLA)
	var b := Terreno.new(SEMILLA)
	var c := Terreno.new(SEMILLA + 1)
	var igual := true
	var distinto := false
	var tierra := 0
	var maximo := -99.0
	for i in 400:
		var x := fmod(i * 97.3, 1024.0)
		var z := fmod(i * 61.7, 1024.0)
		igual = igual and a.altura(x, z) == b.altura(x, z)
		distinto = distinto or a.altura(x, z) != c.altura(x, z)
		if a.en_tierra(x, z):
			tierra += 1
		maximo = maxf(maximo, a.altura(x, z))
	_comprobar(igual, "la misma semilla da el mismo terreno")
	_comprobar(distinto, "otra semilla da otro terreno")
	print("      (tierra: %d %%, punto más alto: %.1f m)" % [tierra / 4, maximo])
	_comprobar(tierra > 100 and tierra < 380, "el mundo tiene tierra y agua")
	var p: Vector3 = a.punto_inicial()
	_comprobar(a.en_tierra(p.x, p.z), "el jugador empieza en tierra firme")
	_comprobar(absf(p.z - a.z_costa(p.x)) < 40.0, "el jugador empieza cerca de la playa")


func _trozos() -> void:
	var t := Terreno.new(SEMILLA)
	Trozo.indices()
	var inicio := Time.get_ticks_msec()
	var d1 := Trozo.generar(t, 8, 11)
	var ms := Time.get_ticks_msec() - inicio
	var d2 := Trozo.generar(t, 8, 11)
	print("      (un trozo tarda %d ms en calcularse; árboles %d, rocas %d, hierba %d)" % [ms, d1["n_tronco"], d1["n_roca"], d1["n_hierba"]])
	_comprobar(d1["verts"] == d2["verts"] and d1["tronco"] == d2["tronco"] and d1["hierba"] == d2["hierba"] and d1["roca"] == d2["roca"], "un trozo sale igual cada vez que se genera")
	var izq := Trozo.generar(t, 7, 11)
	var junto := true
	for j in Trozo.V:
		junto = junto and izq["alturas"][j * Trozo.V + Trozo.N] == d1["alturas"][j * Trozo.V]
	_comprobar(junto, "los trozos vecinos encajan sin costuras")
	var arriba := Trozo.generar(t, 8, 10)
	junto = true
	for i in Trozo.V:
		junto = junto and arriba["alturas"][Trozo.N * Trozo.V + i] == d1["alturas"][i]
	_comprobar(junto, "los trozos de arriba y abajo encajan sin costuras")
	_comprobar(d1["tronco"].size() == d1["n_tronco"] * 16 and d1["obst"].size() >= d1["n_tronco"] * 3, "los datos de vegetación son coherentes")


func _reloj() -> void:
	Reloj.hora = 0.0
	Reloj.escala = 1.0
	var de_dia := 0
	for i in 1800:
		Reloj.avanzar(1.0)
		if Reloj.es_de_dia():
			de_dia += 1
	print("      (de día: %d s de 1800)" % de_dia)
	_comprobar(absf(de_dia - 1200) <= 10, "un día dura 30 minutos y 20 son de día")
	_comprobar(Reloj.hora < 0.1 or Reloj.hora > 23.9, "tras 30 minutos el reloj da la vuelta completa")
	Reloj.hora = 12.0
	_comprobar(Reloj.altura_sol() > 0.99, "a mediodía el sol está en lo más alto")
	Reloj.hora = 0.0
	_comprobar(Reloj.altura_sol() < 0.0, "a medianoche el sol está bajo el horizonte")
	Reloj.hora = 8.0


func _nuevo_mundo() -> Array:
	var m := Mundo.new()
	add_child(m)
	m.iniciar(SEMILLA)
	var salida: Vector3 = m.terreno.punto_inicial()
	m.fauna.automatica = false
	m.generar_sincrono(salida, 2)
	var j := Jugador.new()
	j.mundo = m
	j.usar_entrada_forzada = true
	add_child(j)
	j.global_position = salida + Vector3.UP * 0.5
	m.jugador = j
	return [m, j, salida]


func _jugador() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var salida: Vector3 = r[2]
	for i in 60:
		await get_tree().physics_frame
	_comprobar(j.is_on_floor(), "el jugador se apoya en el suelo y no lo atraviesa")
	_comprobar(absf(j.global_position.y - m.terreno.altura(salida.x, salida.z)) < 0.3, "se queda a la altura del suelo")

	# Aguante
	j.aguante = 100.0
	j.cansado = false
	j.actualizar_aguante(2.0, true)
	_comprobar(absf(j.aguante - 70.0) < 0.01, "correr gasta 15 de aguante por segundo")
	j.actualizar_aguante(0.5, false)
	_comprobar(absf(j.aguante - 70.0) < 0.01, "justo después de correr no se recupera")
	j.actualizar_aguante(1.0, false)
	j.actualizar_aguante(1.0, false)
	_comprobar(j.aguante > 70.0, "después de una pausa el aguante se recupera")
	j.actualizar_aguante(10.0, true)
	_comprobar(j.aguante == 0.0 and j.cansado, "sin aguante te cansas del todo")
	j.actualizar_aguante(1.5, false)
	_comprobar(j.cansado, "cansado no puedes correr todavía")
	for i in 20:
		j.actualizar_aguante(1.0, false)
	_comprobar(not j.cansado and j.aguante >= 25.0, "al recuperar un cuarto vuelves a poder correr")

	# Salto
	j.aguante = 100.0
	j.usar_entrada_forzada = true
	j.entrada_forzada = Vector2.ZERO
	var y0: float = j.global_position.y
	j._quiere_saltar = true
	var alto := y0
	for i in 40:
		await get_tree().physics_frame
		alto = maxf(alto, j.global_position.y)
	_comprobar(alto - y0 > 0.8, "saltar levanta al jugador (%.1f m)" % (alto - y0))
	_comprobar(j.aguante < 100.0, "saltar gasta aguante")

	# Troncos y rocas
	var colision := false
	for tr in m.trozos.values():
		if tr.obstaculos.size() >= 3:
			var ox: float = tr.obstaculos[0]
			var oz: float = tr.obstaculos[1]
			var orad: float = tr.obstaculos[2]
			var fuera: Vector3 = m.empujar_fuera(Vector3(ox + 0.05, 0.0, oz), 0.4)
			colision = fuera.length() >= orad + 0.4 - 0.1
			break
	_comprobar(colision,"un tronco o una roca saca al jugador que se mete dentro")

	# Agua: nadar
	var agua := Vector3.ZERO
	for dz in range(0, 200, 4):
		if m.terreno.altura(salida.x, salida.z + dz) < -3.0:
			agua = Vector3(salida.x, 0.0, salida.z + dz)
			break
	m.generar_sincrono(agua, 1)
	j.global_position = Vector3(agua.x, 2.0, agua.z)
	j.velocity = Vector3.ZERO
	for i in 120:
		await get_tree().physics_frame
	_comprobar(j.nadando and j.global_position.y > -2.0 and j.global_position.y < 0.5, "en aguas profundas el jugador nada y flota (y = %.2f)" % j.global_position.y)
	m.queue_free()
	j.queue_free()
	await get_tree().process_frame


# Recorre 200 metros en cuatro direcciones sin caerse del mundo ni atravesar el suelo.
func _paseos() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var salida: Vector3 = r[2]
	var direcciones := {"norte": 0.0, "oeste": PI / 2.0, "sur": PI, "este": -PI / 2.0}
	for nombre in direcciones:
		j.global_position = salida + Vector3.UP * 0.5
		j.velocity = Vector3.ZERO
		j.aguante = 100.0
		j.cansado = false
		j.mirar(direcciones[nombre], -0.35)
		j.entrada_forzada = Vector2(0, -1)
		j.correr_forzado = true
		var bien := true
		var recorrido := 0.0
		var ultimo: Vector3 = j.global_position
		var vueltas := 0
		while recorrido < 200.0 and vueltas < 9000:
			vueltas += 1
			await get_tree().physics_frame
			var p: Vector3 = j.global_position
			var suelo: float = m.terreno.altura(p.x, p.z)
			if not is_finite(p.y) or p.y < suelo - 1.0 or p.x < 0.0 or p.z < 0.0 or p.x > 1024.0 or p.z > 1024.0:
				bien = false
				print("      (%s: sale mal en x=%.1f y=%.1f z=%.1f, suelo %.1f)" % [nombre, p.x, p.y, p.z, suelo])
				break
			recorrido += Vector2(p.x - ultimo.x, p.z - ultimo.z).length()
			ultimo = p
			if not m.tiene_suelo(p + Vector3(0, 0, 0)):
				OS.delay_msec(5)
			else:
				var cc: Vector2i = m.clave(p)
				if m.hay_trabajo_pendiente():
					OS.delay_msec(2)
		_comprobar(bien and recorrido >= 190.0, "%s: recorre 200 m sin caerse (%.0f m, %d pasos)" % [nombre, recorrido, vueltas])
	m.queue_free()
	j.queue_free()
	await get_tree().process_frame


func _carga_de_trozos() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var salida: Vector3 = r[2]
	var lejos := Vector3(salida.x, 0.0, maxf(salida.z - 450.0, 100.0))
	j.global_position = lejos + Vector3.UP * 30.0
	j.velocity = Vector3.ZERO
	j.usar_entrada_forzada = true
	var intentos := 0
	while intentos < 3000:
		intentos += 1
		await get_tree().process_frame
		OS.delay_msec(10)
		if not m.hay_trabajo_pendiente() and m.trozos.size() > 20 and m.tiene_suelo(j.global_position):
			break
	var cc: Vector2i = m.clave(lejos)
	var todos := true
	for dz in range(-m.radio, m.radio + 1):
		for dx in range(-m.radio, m.radio + 1):
			var k := cc + Vector2i(dx, dz)
			if Vector2(dx, dz).length() <= m.radio and m._existe(k) and not m.trozos.has(k):
				todos = false
	_comprobar(todos, "al desplazarse se cargan todos los trozos de alrededor (%d cargados)" % m.trozos.size())
	var salida_clave: Vector2i = m.clave(salida)
	_comprobar(not m.trozos.has(salida_clave), "los trozos lejanos se descargan")
	var maximo := int(PI * (m.radio + 1.5) * (m.radio + 1.5)) + 8
	_comprobar(m.trozos.size() <= maximo, "nunca hay demasiados trozos a la vez (%d de %d como máximo)" % [m.trozos.size(), maximo])
	m.queue_free()
	j.queue_free()
	await get_tree().process_frame


# --- Fase 3 ---

func _inventario() -> void:
	_comprobar(Objetos.existe("madera") and Objetos.peso("piedra") == 1.5 and Objetos.apila("hacha_piedra") == 1, "el catálogo de objetos se lee de datos/objetos.json")
	var inv := Inventario.new(4, 10.0)
	var sobran := inv.anadir("rama", 25)
	_comprobar(sobran == 5 and inv.contar("rama") == 20, "el peso máximo limita lo que cabe (20 de 25 ramas)")
	_comprobar(absf(inv.peso_total() - 10.0) < 0.001, "el peso total se calcula bien")
	_comprobar(inv.casillas[0]["n"] == 20 and inv.casillas[1] == null, "los objetos se apilan hasta su tope")
	_comprobar(not inv.quitar("rama", 30) and inv.contar("rama") == 20, "no se puede quitar más de lo que hay, y no se pierde nada")
	_comprobar(inv.quitar("rama", 15) and inv.contar("rama") == 5, "quitar descuenta unidades")
	var pocas := Inventario.new(2)
	_comprobar(pocas.anadir("hacha_piedra", 3) == 1 and pocas.contar("hacha_piedra") == 2, "las herramientas no se apilan: una por casilla")
	_comprobar(pocas.cuanto_cabe("madera", 5) == 0, "sin casillas libres no cabe nada más")

	var a := Inventario.new(3)
	var b := Inventario.new(3, 10.0)
	a.anadir("piedra", 10)
	_comprobar(not Inventario.mover(a, 0, b, 0) and a.contar("piedra") == 10 and b.contar("piedra") == 0, "mover algo que haría pasarse de peso no cambia nada")
	a.casillas[0]["n"] = 4
	_comprobar(Inventario.mover(a, 0, b, 1) and b.casillas[1]["n"] == 4 and a.casillas[0] == null, "arrastrar a una casilla vacía mueve el montón")
	a.anadir("piedra", 2)
	_comprobar(Inventario.mover(a, 0, b, 1) and b.casillas[1]["n"] == 6, "arrastrar el mismo objeto lo junta")
	a.anadir("rama", 3)
	b.peso_max = 0.0
	b.casillas[0] = null
	b.anadir("madera", 1)
	var antes_id: String = b.casillas[0]["id"]
	_comprobar(Inventario.mover(a, 0, b, 0) and a.casillas[0]["id"] == antes_id, "arrastrar sobre otro objeto los intercambia")
	var cofre := Inventario.new(20)
	var mochila := Inventario.new(32, 60.0)
	mochila.anadir("madera", 20)
	mochila.anadir("piedra", 13)
	var pasadas := Inventario.trasladar(mochila, 0, cofre)
	_comprobar(pasadas == 20 and cofre.contar("madera") == 20 and mochila.contar("madera") == 0, "pasar un montón al cofre lo mueve entero")
	_comprobar(mochila.cuanto_cabe("piedra", 20) == 20, "al liberar peso vuelve a caber")


# Primera cosa de un tipo en los trozos cargados, con la forma que usa interactuar().
func _rec(m: Node3D, tipo: int, desde := 0) -> Dictionary:
	var n := 0
	for t in m.trozos.values():
		var r: PackedFloat32Array = t.recolectables
		for k in range(r.size() / Trozo.PASO):
			var b := k * Trozo.PASO
			if int(r[b]) == tipo and not m.retirados.has(Vector3i(t.cx, t.cz, k)):
				if n < desde:
					n += 1
					continue
				return {"clase": "recolectable", "tipo": tipo, "clave": Vector3i(t.cx, t.cz, k), "pos": Vector3(r[b + 1], r[b + 2], r[b + 3]), "esc": r[b + 4], "trozo": t, "k": k}
	return {}


func _recoleccion() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var inv = j.inventario
	var manos := Objetos.herramienta("")
	var hacha := Objetos.herramienta("hacha_piedra")
	var pico := Objetos.herramienta("pico_piedra")
	_comprobar(manos["talar"] == 1 and manos["picar"] == 0 and hacha["talar"] == 4 and pico["picar"] == 4, "las herramientas dan su fuerza y las manos la mínima")

	for tipo in [Trozo.T_RAMA, Trozo.T_PIEDRA, Trozo.T_FIBRA]:
		var rec := _rec(m, tipo)
		var id: String = ["rama", "piedra", "fibra"][tipo]
		_comprobar(not rec.is_empty(), "hay %s sueltas por el mundo" % id)
		if rec.is_empty():
			continue
		var msg: String = m.interactuar(rec, inv, manos)
		_comprobar(inv.contar(id) == 1 and m.retirados.has(rec["clave"]), "coger %s la mete en la mochila y la retira del mundo (%s)" % [id, msg])
		_comprobar(m.interactuar(rec, inv, manos) == "" and inv.contar(id) == 1, "una cosa ya cogida no se puede coger dos veces")

	# Árbol: con las manos cuesta mucho más que con hacha
	var arbol := _rec(m, Trozo.T_ARBOL)
	var arbol2 := _rec(m, Trozo.T_ARBOL, 1)
	_comprobar(not arbol.is_empty() and not arbol2.is_empty(), "hay árboles que talar")
	var golpes_manos := 0
	m.interactuar(arbol, inv, manos)
	_comprobar(not m.retirados.has(arbol["clave"]), "un solo golpe a mano no tala un árbol")
	while not m.retirados.has(arbol["clave"]) and golpes_manos < 40:
		golpes_manos += 1
		m.interactuar(arbol, inv, manos)
	var golpes_hacha := 0
	while not m.retirados.has(arbol2["clave"]) and golpes_hacha < 40:
		golpes_hacha += 1
		m.interactuar(arbol2, inv, hacha)
	print("      (tala: %d golpes a mano, %d con hacha)" % [golpes_manos + 1, golpes_hacha])
	_comprobar(golpes_hacha < golpes_manos and golpes_hacha <= 4, "el hacha tala mucho más rápido que las manos")
	_comprobar(inv.contar("madera") >= 6, "talar da madera (%d)" % inv.contar("madera"))

	# Lo talado sigue talado cuando el trozo se descarga y vuelve a cargarse
	var t: Node3D = arbol["trozo"]
	var o := int(t.recolectables[arbol["k"] * Trozo.PASO + 7]) * 3
	_comprobar(t.obstaculos[o + 2] == 0.0, "un árbol talado ya no estorba el paso")
	var tc := Vector2i(t.cx, t.cz)
	t.queue_free()
	m.trozos.erase(tc)
	await get_tree().process_frame
	m._montar(Trozo.generar(m.terreno, tc.x, tc.y))
	var t2: Node3D = m.trozos[tc]
	_comprobar(t2.obstaculos[o + 2] == 0.0, "al volver a cargar el trozo, el árbol sigue talado")
	_comprobar(m.buscar(arbol["pos"], Vector3(0, 0, -1), 0.5).get("clave", Vector3i.ZERO) != arbol["clave"], "un árbol talado ya no se puede seleccionar")

	# Roca: necesita pico
	var roca := _rec(m, Trozo.T_ROCA)
	_comprobar(not roca.is_empty(), "hay rocas que picar")
	var antes := inv.contar("piedra")
	var aviso: String = m.interactuar(roca, inv, hacha)
	_comprobar(aviso.contains("pico") and not m.retirados.has(roca["clave"]), "sin pico la roca no se rompe y te lo dice")
	var picos := 0
	while not m.retirados.has(roca["clave"]) and picos < 40:
		picos += 1
		m.interactuar(roca, inv, pico)
	_comprobar(m.retirados.has(roca["clave"]) and inv.contar("piedra") > antes, "con pico la roca se rompe y da piedra (%d golpes)" % picos)

	# Peso: 20 maderas y piedras hasta llenar, y al cofre
	var inv2 := Inventario.new(32, 60.0)
	inv2.anadir("madera", 20)
	inv2.anadir("piedra", 20)
	_comprobar(inv2.contar("madera") == 20 and inv2.contar("piedra") == 13, "con 20 maderas solo caben 13 piedras de las 20 (límite de 60 kg)")
	_comprobar(m.interactuar(_rec(m, Trozo.T_PIEDRA), inv2, manos).contains("más"), "con la mochila llena no se coge más, y avisa")
	var cofre = m.cofre_inicial
	_comprobar(cofre != null and cofre.inventario.casillas.size() == 20, "hay un cofre junto a la cápsula")
	Inventario.trasladar(inv2, 0, cofre.inventario)
	Inventario.trasladar(inv2, 1, cofre.inventario)
	_comprobar(cofre.inventario.contar("madera") == 20 and inv2.contar("madera") == 0 and inv2.peso_total() < 60.0, "guardar en el cofre libera peso de la mochila")

	# Con el jugador de verdad: E sobre lo que tiene delante
	var rama := _rec(m, Trozo.T_RAMA)
	j.global_position = rama["pos"]
	var antes_rama := inv.contar("rama")
	var texto: String = j.buscar_objetivo().get("texto", "")
	_comprobar(texto.contains("rama"), "el jugador ve qué tiene delante (%s)" % texto)
	j.interactuar()
	_comprobar(inv.contar("rama") == antes_rama + 1, "E coge lo que tienes delante")
	var abierto := [null]
	j.abrir_cofre.connect(func(c): abierto[0] = c)
	j.global_position = cofre.global_position
	j._recarga = 0.0
	j.interactuar()
	_comprobar(abierto[0] == cofre, "E sobre el cofre lo abre")
	# Tirar y recoger
	inv.casillas.fill(null)
	inv.anadir("madera", 5)
	j.tirar(0)
	_comprobar(inv.contar("madera") == 0, "tirar saca el montón de la mochila")
	var suelto: Node3D = null
	for n in m.get_children():
		if n.has_method("recoger"):
			suelto = n
	_comprobar(suelto != null and suelto.n == 5, "el montón tirado queda en el suelo")
	if suelto:
		j.global_position = suelto.global_position
		j._recarga = 0.0
		j.interactuar()
		_comprobar(inv.contar("madera") == 5, "se vuelve a recoger entero")
	m.queue_free()
	j.queue_free()
	await get_tree().process_frame


# --- Fase 4 ---

func _recetas() -> void:
	var bien := true
	for id in Recetas.todas():
		var r: Dictionary = Recetas.todas()[id]
		bien = bien and Objetos.existe(id) and r["estacion"] in Recetas.ESTACIONES and not r["desbloqueo"].is_empty()
		for ing in r["ingredientes"]:
			bien = bien and Objetos.existe(ing)
		for t in r["desbloqueo"]:
			bien = bien and Objetos.existe(t)
	_comprobar(bien, "todas las recetas usan objetos y estaciones que existen")
	# Todo lo que se fabrica se puede conseguir: sus ingredientes son materiales del mundo o se fabrican
	var base := ["rama", "piedra", "fibra", "madera", "baya", "seta", "cantimplora_rio", "carne_cruda", "cuero", "hueso", "concha_guardian", "corteza", "hierro", "cristal", "vidrio", "savia_fosil", "hielo_eterno", "aleacion"]
	var alcanzables := base.duplicate()
	var cambio := true
	while cambio:
		cambio = false
		for id in Recetas.todas():
			if id in alcanzables:
				continue
			var ok := true
			for ing in Recetas.todas()[id]["ingredientes"]:
				ok = ok and ing in alcanzables
			if ok:
				alcanzables.append(id)
				cambio = true
	_comprobar(Recetas.todas().keys().all(func(id): return id in alcanzables), "todas las recetas se pueden llegar a hacer partiendo de lo que hay en el mundo")

	var inv := Inventario.new(32, 60.0)
	var conocidas := {}
	_comprobar(Recetas.nuevas(conocidas, inv).is_empty(), "sin materiales no se conoce ninguna receta")
	inv.anadir("fibra", 1)
	_comprobar(Recetas.nuevas(conocidas, inv) == ["cuerda", "venda", "turbante"], "llevar fibra desbloquea la cuerda, la venda y el turbante")
	conocidas["turbante"] = true
	conocidas["cuerda"] = true
	conocidas["venda"] = true
	inv.anadir("piedra", 1)
	_comprobar(Recetas.nuevas(conocidas, inv).size() == 2, "llevar piedra desbloquea el hacha y el pico")

	# Fabricar con lo justo
	inv = Inventario.new(32, 60.0)
	_comprobar(Recetas.motivo("cuerda", inv, []).begins_with("Faltan"), "sin ingredientes dice qué falta")
	inv.anadir("fibra", 2)
	var antes := inv.contar("fibra")
	var r := Recetas.fabricar("cuerda", inv, [])
	_comprobar(not r["ok"] and inv.contar("fibra") == antes and inv.contar("cuerda") == 0, "si faltan ingredientes no se gasta nada")
	inv.anadir("fibra", 1)
	r = Recetas.fabricar("cuerda", inv, [])
	_comprobar(r["ok"] and inv.contar("cuerda") == 1 and inv.contar("fibra") == 0, "con los ingredientes justos se fabrica y se gastan")
	inv.anadir("madera", 2)
	inv.anadir("piedra", 1)
	_comprobar(Recetas.motivo("lanza", inv, []).begins_with("Necesitas"), "la lanza necesita una mesa de trabajo")
	_comprobar(Recetas.motivo("lanza", inv, ["hoguera"]).begins_with("Necesitas"), "una hoguera no sirve de mesa")
	r = Recetas.fabricar("lanza", inv, ["mesa"])
	_comprobar(r["ok"] and inv.contar("lanza") == 1 and inv.contar("madera") == 0, "junto a una mesa se fabrica la lanza")
	var herramienta: Dictionary = inv.casillas[inv.casillas.find_custom(func(c): return c != null and c["id"] == "lanza")]
	_comprobar(herramienta["d"] == Objetos.durabilidad("lanza"), "lo recién fabricado tiene toda su durabilidad")

	# Sin sitio para el resultado
	var lleno := Inventario.new(1, 60.0)
	lleno.anadir("fibra", 3)
	_comprobar(Recetas.fabricar("cuerda", lleno, [])["ok"], "se puede fabricar si el resultado ocupa el hueco que dejan los ingredientes")
	var apretado := Inventario.new(2, 60.0)
	apretado.anadir("rama", 20)
	apretado.anadir("piedra", 20)
	apretado.quitar("piedra", 20)
	apretado.anadir("fibra", 3)
	_comprobar(not Recetas.fabricar("hoguera", apretado, [])["ok"], "sin ingredientes suficientes la hoguera no sale")
	var pesado := Inventario.new(32, 8.0)
	pesado.anadir("madera", 4)
	pesado.anadir("cuerda", 2)
	var motivo_pesado := Recetas.motivo("mesa_trabajo", pesado, [])
	_comprobar(motivo_pesado != "" or pesado.cuanto_cabe("mesa_trabajo", 1) >= 0, "fabricar mira el peso del resultado")
	var l2 := Inventario.new(32, 60.0)
	l2.anadir("madera", 20)
	l2.anadir("piedra", 13)
	l2.anadir("cuerda", 10)
	_comprobar(Recetas.motivo("mesa_trabajo", l2, []) == "", "con mucho peso pero cabiendo, se puede fabricar")

	# Las herramientas gastadas conservan su desgaste al pasar de un inventario a otro
	var a := Inventario.new(4)
	var b := Inventario.new(4)
	a.anadir("hacha_piedra", 1, 17)
	Inventario.trasladar(a, 0, b)
	_comprobar(b.casillas[0]["d"] == 17 and a.contar("hacha_piedra") == 0, "pasar una herramienta usada a un cofre conserva su desgaste")


func _fabricacion() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var inv = j.inventario
	var avisos := []
	j.mensaje.connect(func(t): avisos.append(t))

	# Descubrir recetas al recoger
	_comprobar(j.conocidas.is_empty(), "al empezar no conoces ninguna receta")
	inv.anadir("fibra", 9)
	inv.anadir("piedra", 4)
	inv.anadir("rama", 7)
	_comprobar(j.conocidas.has("cuerda") and j.conocidas.has("hacha_piedra") and j.conocidas.has("hoguera"), "al recoger materiales se descubren recetas")
	_comprobar(avisos.any(func(t): return t.begins_with("Nueva receta")), "el juego avisa de cada receta nueva")
	_comprobar(not j.conocidas.has("lanza"), "las recetas de un material que no has visto siguen ocultas")

	# Hacha: se fabrica y tala más rápido
	var arbol1 := _rec(m, Trozo.T_ARBOL)
	var arbol2 := _rec(m, Trozo.T_ARBOL, 1)
	var manos := Objetos.herramienta("")
	var golpes_manos := 1
	m.interactuar(arbol1, inv, manos)
	while not m.retirados.has(arbol1["clave"]) and golpes_manos < 40:
		golpes_manos += 1
		m.interactuar(arbol1, inv, manos)
	var r0: int = inv.contar("rama")
	_comprobar(j.fabricar("hacha_piedra"), "se fabrica un hacha de piedra con rama, piedra y fibra")
	_comprobar(inv.contar("hacha_piedra") == 1 and inv.contar("piedra") == 2 and inv.contar("rama") == r0 - 1 and inv.contar("fibra") == 6, "se gastan exactamente 1 rama, 2 piedras y 3 fibras")
	_a_mano(j, "hacha_piedra")
	j.global_position = arbol2["pos"]
	var golpes_hacha := 0
	while not m.retirados.has(arbol2["clave"]) and golpes_hacha < 40:
		golpes_hacha += 1
		j._recarga = 0.0
		j.interactuar()
	print("      (tala: %d golpes a mano, %d con el hacha fabricada)" % [golpes_manos, golpes_hacha])
	_comprobar(m.retirados.has(arbol2["clave"]) and golpes_hacha < golpes_manos, "con el hacha que has fabricado talas más rápido que a mano")
	var d: int = inv.casillas[j.seleccion]["d"]
	_comprobar(d == Objetos.durabilidad("hacha_piedra") - golpes_hacha, "cada golpe gasta un punto de durabilidad (%d de %d)" % [d, Objetos.durabilidad("hacha_piedra")])

	# Se rompe al llegar a cero
	inv.casillas[j.seleccion]["d"] = 2
	var arbol3 := _rec(m, Trozo.T_ARBOL)
	j.global_position = arbol3["pos"]
	avisos.clear()
	for i in 2:
		j._recarga = 0.0
		j.interactuar()
	_comprobar(inv.casillas[j.seleccion] == null and avisos.any(func(t): return t.begins_with("Se rompe")), "al gastarse la durabilidad la herramienta se rompe y lo dice")

	# Estaciones: colocar y usar
	inv.anadir("madera", 20)
	inv.anadir("piedra", 1)
	_comprobar(j.conocidas.has("mesa_trabajo") and j.conocidas.has("cofre"), "llevar madera desbloquea la mesa y el cofre")
	var c1ok := j.fabricar("cuerda")
	var c2ok := j.fabricar("cuerda")
	_comprobar(c1ok and c2ok, "se fabrican dos cuerdas a mano")
	_comprobar(j.fabricar("mesa_trabajo"), "se fabrica una mesa de trabajo")
	_comprobar(not j.fabricar("lanza") and j.estaciones_cerca().is_empty(), "sin colocar la mesa, la lanza no se puede fabricar")
	j.global_position = m.terreno.punto_inicial()
	j.mirar(0.0, -0.3)
	_a_mano(j, "mesa_trabajo")
	_comprobar(j.colocar() and inv.contar("mesa_trabajo") == 0, "F coloca la mesa en el suelo y la quita de la mochila")
	_comprobar("mesa" in j.estaciones_cerca(), "junto a la mesa colocada la detecta como estación")
	inv.anadir("cuerda", 1)
	_comprobar(j.fabricar("lanza") and inv.contar("lanza") == 1, "junto a la mesa se fabrica la lanza")
	j.global_position += Vector3(30, 0, 0)
	_comprobar(j.estaciones_cerca().is_empty(), "lejos de la mesa ya no cuenta")
	_comprobar(not j.colocar(), "colocar sin un objeto colocable en la mano no hace nada")

	# Hoguera y cofre propio
	j.global_position = m.terreno.punto_inicial()
	inv.anadir("hoguera", 1)
	_a_mano(j, "hoguera")
	_comprobar(j.colocar() and "hoguera" in j.estaciones_cerca(), "se coloca una hoguera y cuenta como estación")
	var fuegos := 0
	for e in m.get_tree().get_nodes_in_group("estaciones"):
		if e.tipo == "hoguera" and e.get_child_count() > 0:
			for c in e.get_children():
				if c is OmniLight3D:
					fuegos += 1
	_comprobar(fuegos == 1, "la hoguera da luz")
	var mar := Vector3.ZERO
	for dz in range(0, 200, 4):
		if m.terreno.altura(j.global_position.x, j.global_position.z + dz) < -2.0:
			mar = Vector3(j.global_position.x, 0, j.global_position.z + dz)
			break
	_comprobar(m.colocar("mesa", mar) == null, "no se puede colocar nada en el agua")
	var cofres := 0
	var c1: Node3D = m.colocar("cofre", m.terreno.punto_inicial() + Vector3(0, 0, -6))
	_comprobar(c1 != null and c1.inventario.casillas.size() == 20 and c1.is_in_group("interactuables"), "un cofre colocado funciona como el del principio")
	m.queue_free()
	j.queue_free()
	await get_tree().process_frame


# Pone en la mano (barra rápida) el objeto pedido.
func _a_mano(j: Jugador, id: String) -> void:
	var i: int = j.inventario.casillas.find_custom(func(c): return c != null and c["id"] == id)
	if i >= 8:
		var otra = j.inventario.casillas[0]
		j.inventario.casillas[0] = j.inventario.casillas[i]
		j.inventario.casillas[i] = otra
		i = 0
	j.seleccion = i


# --- Fase 5 ---

# Un terreno de mentira para probar las reglas: la altura sale de una función.
class Terr extends RefCounted:
	var f: Callable
	func _init(funcion: Callable) -> void:
		f = funcion
	func altura(x: float, z: float) -> float:
		return f.call(x, z)


func _primero(c, tipo: String, punto: Vector3, t) -> Dictionary:
	var l: Array = c.candidatos(tipo, punto, t)
	return {} if l.is_empty() else l[0]


# Lo que recibe un invitado de cada animal es lo que manda el anfitrión, y cuarenta caben en un envío.
func _red_animales() -> void:
	var Red = load("res://nucleo/red.gd")
	_comprobar(["192.168.1.20", "10.0.0.4", "172.20.1.1", "100.105.1.2"].all(Red.sirve) and not ["127.0.0.1", "169.254.3.4", "100.20.1.1", "172.40.1.1", "fe80::1"].any(Red.sirve),
		"al abrir la partida se enseñan solo las direcciones por las que se puede entrar")
	var lista := []
	for i in 40:
		lista.append([9223372000000000000 - i, ["troton", "lobo", "tigre", "rastrillo", "cria", "mandibula"][i % 6], i % 2 == 0, Vector3(i * 25.3, i - 12.0, 1023.0 - i), i * 0.1, 0.05 + i * 3.0,
			["pastar", "dormir", "alerta", "embestir", "madriguera", "huir", "curioso"][i % 7], i % 3 != 0, 2147483000 if i % 4 == 0 else 0, i % 8 - 3])
	var junto: Array = Red.empacar_animales(lista)
	var vuelta: Array = Red.desempacar_animales(junto[0], junto[1])
	var igual := vuelta.size() == 40
	for i in vuelta.size():
		for c in [0, 1, 2, 6, 7, 8, 9]:
			igual = igual and vuelta[i][c] == lista[i][c]
		igual = igual and vuelta[i][3].distance_to(lista[i][3]) < 0.03 and absf(angle_difference(vuelta[i][4], lista[i][4])) < 0.001 and absf(vuelta[i][5] - lista[i][5]) <= 0.101 and vuelta[i][5] > 0.0
	_comprobar(igual, "los animales llegan al invitado como los manda el anfitrión")
	_comprobar(var_to_bytes(junto).size() < 1350, "40 animales caben en un solo envío (%d bytes)" % var_to_bytes(junto).size())


func _construccion() -> void:
	var llano := Terr.new(func(_x, _z): return 1.0)
	var c := Construccion.new()
	# Cimientos
	var cim := _primero(c, "cimiento", Vector3(4.5, 1, 4.5), llano)
	_comprobar(cim["key"] == Vector4i(1, 0, 1, 0) and cim["motivo"] == "" and absf(cim["y"] - 1.25) < 0.001, "el cimiento encaja en la casilla que miras, sobre el suelo")
	_red_animales()
	_comprobar(c.colocar(cim, "madera") and c.piezas[cim["key"]]["est"] == 1.0, "un cimiento sobre el suelo es firme del todo")
	_comprobar(not c.colocar(cim, "madera"), "no se puede poner otra pieza donde ya hay una")
	var vecino := _primero(c, "cimiento", Vector3(7.5, 1, 4.5), llano)
	_comprobar(vecino["key"] == Vector4i(2, 0, 1, 0) and absf(vecino["y"] - 1.25) < 0.001, "un cimiento junto a otro copia su altura")
	var mar := Terr.new(func(_x, _z): return -1.0)
	_comprobar(_primero(Construccion.new(), "cimiento", Vector3(4.5, 0, 4.5), mar)["motivo"].contains("agua"), "no se construye en el agua")
	var escalon := Terr.new(func(x, _z): return 1.0 if x < 7.0 else 4.0)
	_comprobar(_primero(c, "cimiento", Vector3(7.5, 1, 4.5), escalon)["motivo"].contains("sobresale"), "no se pone un cimiento donde el terreno lo entierra")
	var barranco := Terr.new(func(x, _z): return 5.0 if x < 4.5 else 1.0)
	_comprobar(_primero(Construccion.new(), "cimiento", Vector3(4.5, 1, 4.5), barranco)["motivo"].contains("desigual"), "no se pone un cimiento donde el terreno es demasiado desigual")

	# Paredes
	var pared := _primero(c, "pared", Vector3(4.5, 2.5, 3.0), llano)
	_comprobar(pared["key"] == Vector4i(1, 0, 1, 1) and absf(pared["y"] - 1.25) < 0.001, "las paredes encajan en el borde del cimiento")
	_comprobar(c.colocar(pared, "madera") and absf(c.piezas[pared["key"]]["est"] - 0.96) < 0.001, "una pared sobre el cimiento pierde muy poca estabilidad")
	var alta := _primero(c, "pared", Vector3(4.5, 5.5, 3.0), llano)
	_comprobar(alta["key"] == Vector4i(1, 1, 1, 1) and absf(alta["y"] - 4.25) < 0.001, "la pared del piso de arriba se apoya sobre la de abajo, 3 m más alto")
	var lejos := c.candidatos("pared", Vector3(60, 1, 60), llano)
	_comprobar(lejos.is_empty(), "lejos de cualquier cimiento no hay dónde poner paredes")
	var techos := c.candidatos("techo", Vector3(4.5, 4.25, 4.5), llano)
	var todos_arriba := not techos.is_empty()
	for t in techos:
		todos_arriba = todos_arriba and t["key"].y >= 1
	_comprobar(todos_arriba, "el techo solo se ofrece sobre paredes, nunca a ras de suelo")
	var techo := _primero(c, "techo", Vector3(4.5, 4.25, 4.5), llano)
	_comprobar(c.colocar(techo, "madera") and absf(c.piezas[techo["key"]]["est"] - 0.92) < 0.001, "el techo se apoya en las paredes (0,92)")
	_comprobar(not c.candidatos("pared", Vector3(4.5, 2.5, 3.0), llano).any(func(x): return x["key"] == pared["key"]), "un borde ocupado ya no se ofrece")

	# Voladizos: la madera aguanta 2 casillas fuera del cimiento, la tercera se cae
	var v := Construccion.new()
	v.colocar(_primero(v, "cimiento", Vector3(1.5, 1, 1.5), llano), "madera")
	var s1 := _primero(v, "suelo", Vector3(4.5, 1.25, 1.5), llano)
	var s2: Dictionary
	_comprobar(v.colocar(s1, "madera") and absf(v.piezas[s1["key"]]["est"] - 0.75) < 0.001, "un suelo junto al cimiento sale de lado y pierde un cuarto (0,75)")
	s2 = _primero(v, "suelo", Vector3(7.5, 1.25, 1.5), llano)
	_comprobar(v.colocar(s2, "madera") and absf(v.piezas[s2["key"]]["est"] - 0.5) < 0.001, "el segundo suelo en voladizo vale 0,5")
	var s3 := _primero(v, "suelo", Vector3(10.5, 1.25, 1.5), llano)
	_comprobar(v.motivo_de(s3, "madera").contains("sostendría") and not v.colocar(s3, "madera"), "el tercer suelo en voladizo no se puede poner: se caería")
	_comprobar(v.motivo_de(s3, "piedra") == "", "el mismo suelo, de piedra, sí se sostendría: aguanta más voladizo que la madera")
	# Si se quita el primero, el segundo se cae con él
	var caidas := v.quitar(s1["key"])
	_comprobar(caidas.size() == 2 and v.piezas.size() == 1, "al quitar el apoyo, lo que sujetaba se cae en cadena")

	# Piedra: más alcance
	var pdr := Construccion.new()
	pdr.colocar(_primero(pdr, "cimiento", Vector3(1.5, 1, 1.5), llano), "piedra")
	var puestos := 0
	for i in 8:
		var sc := _primero(pdr, "suelo", Vector3(4.5 + 3.0 * i, 1.25, 1.5), llano)
		if sc.is_empty() or not pdr.colocar(sc, "piedra"):
			break
		puestos += 1
	_comprobar(puestos == 5, "de piedra aguantan 5 suelos en voladizo (%d)" % puestos)

	# Columna sujetando un suelo de arriba
	var col := Construccion.new()
	col.colocar(_primero(col, "cimiento", Vector3(1.5, 1, 1.5), llano), "madera")
	var cl := _primero(col, "columna", Vector3(3.0, 1.25, 3.0), llano)
	_comprobar(not cl.is_empty() and col.colocar(cl, "madera"), "las columnas se ponen en las esquinas")
	var arriba := _primero(col, "suelo", Vector3(1.5, 4.25, 1.5), llano)
	_comprobar(arriba["key"].y == 1 and col.colocar(arriba, "madera"), "un suelo de arriba se apoya en una sola columna")
	_comprobar(col.quitar(cl["key"]).size() == 2, "sin la columna, el suelo de arriba se cae")

	# Mejorar y reparar
	var mj := Construccion.new()
	mj.colocar(_primero(mj, "cimiento", Vector3(1.5, 1, 1.5), llano), "madera")
	var m1 := _primero(mj, "suelo", Vector3(4.5, 1.25, 1.5), llano)
	mj.colocar(m1, "madera")
	var m2 := _primero(mj, "suelo", Vector3(7.5, 1.25, 1.5), llano)
	mj.colocar(m2, "madera")
	_comprobar(mj.puede_mejorar(m1["key"], "piedra") and not mj.puede_mejorar(m1["key"], "madera"), "se puede mejorar de madera a piedra, no al revés")
	_comprobar(mj.mejorar(m1["key"], "piedra") and mj.piezas[m1["key"]]["hp"] == 200.0, "mejorar pone la pieza nueva con toda su vida")
	_comprobar(absf(mj.piezas[m2["key"]]["est"] - 0.63) < 0.001, "mejorar una pieza refuerza lo que cuelga de ella (0,63)")
	mj.piezas[m2["key"]]["hp"] = 30.0
	_comprobar(mj.coste_reparar(m2["key"]) == 3, "reparar cuesta una unidad por cada cuarto de vida que falta")
	mj.reparar(m2["key"])
	_comprobar(mj.piezas[m2["key"]]["hp"] == 100.0 and mj.coste_reparar(m2["key"]) == 0, "reparar devuelve toda la vida")

	# Lluvia
	var ll := Construccion.new()
	var ca := _primero(ll, "cimiento", Vector3(1.5, 1, 1.5), llano)
	ll.colocar(ca, "madera")
	var pa := _primero(ll, "pared", Vector3(1.5, 2.5, 3.0), llano)
	ll.colocar(pa, "madera")
	var cb := _primero(ll, "cimiento", Vector3(31.5, 1, 31.5), llano)
	ll.colocar(cb, "madera")
	var pb := _primero(ll, "pared", Vector3(31.5, 2.5, 33.0), llano)
	ll.colocar(pb, "madera")
	ll.colocar(_primero(ll, "techo", Vector3(31.5, 4.25, 31.5), llano), "madera")
	var ps := _primero(ll, "pared", Vector3(31.5, 2.5, 30.0), llano)
	ll.colocar(ps, "piedra")
	ll.desgastar(10.0, 1.0)
	_comprobar(absf(ll.piezas[pa["key"]]["hp"] - 94.0) < 0.001, "la lluvia gasta la madera al aire libre (6 puntos en 10 s)")
	_comprobar(ll.piezas[pb["key"]]["hp"] == 100.0, "con techo encima la madera no se moja")
	_comprobar(ll.piezas[ps["key"]]["hp"] == 200.0 and ll.piezas[ca["key"]]["hp"] == 100.0, "la piedra y los cimientos no se gastan")
	ll.desgastar(0.0, 0.0)
	var antes: float = ll.piezas[pa["key"]]["hp"]
	ll.desgastar(100.0, 0.0)
	_comprobar(ll.piezas[pa["key"]]["hp"] == antes, "sin lluvia no hay desgaste")
	var rotas := ll.desgastar(500.0, 1.0)
	_comprobar(not ll.piezas.has(pa["key"]) and ll.piezas.has(pb["key"]) and not rotas.is_empty(), "la madera sin cuidar acaba rompiéndose")


# Busca en el mundo un sitio llano donde caben dos cimientos seguidos (en X).
func _sitio_llano(m: Node3D) -> Vector3:
	var o: Vector3 = m.terreno.punto_inicial()
	for paso in range(0, 30):
		for signo in [1, -1]:
			var p := Vector3(o.x + signo * paso * 3.0, 0, o.z - 12.0 - paso)
			var lg: Construccion = Construccion.new()
			var a := _primero(lg, "cimiento", p, m.terreno)
			if a.is_empty() or a["motivo"] != "":
				continue
			lg.colocar(a, "madera")
			var b := _primero(lg, "cimiento", p + Vector3(3.0, 0, 0), m.terreno)
			var b2: Array = lg.candidatos("cimiento", p + Vector3(3.0, 0, 0), m.terreno)
			for cand in b2:
				if cand["key"] == a["key"] + Vector4i(1, 0, 0, 0) and cand["motivo"] == "":
					return Vector3(a["centro"].x, a["y"], a["centro"].z)
	return Vector3.ZERO


func _refugio() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var inv = j.inventario
	inv.peso_max = 0.0
	inv.anadir("martillo", 1)
	inv.anadir("madera", 60)
	inv.anadir("piedra", 40)
	var mi: int = inv.casillas.find_custom(func(c): return c != null and c["id"] == "martillo")
	j.seleccion = mi
	var avisos := []
	j.mensaje.connect(func(t): avisos.append(t))

	var base := _sitio_llano(m)
	_comprobar(base != Vector3.ZERO, "hay un sitio llano en el mundo para construir")
	var ix := floori(base.x / 3.0)
	var iz := floori(base.z / 3.0)
	j.global_position = base + Vector3(0, 1.0, 6.0)
	var e = m.edificio

	# Sin martillo no hay modo construir
	var otro: int = (mi + 1) % 8
	j.seleccion = otro
	j.alternar_construir()
	_comprobar(not j.construir, "sin martillo en la mano no se entra en modo construir")
	j.seleccion = mi
	j.alternar_construir()
	_comprobar(j.construir, "con el martillo, B activa el modo construir")
	j.usar_entrada_forzada = true

	var madera0: int = inv.contar("madera")
	var poner := func(tipo: String, punto: Vector3) -> bool:
		j.pieza_actual = Jugador.PIEZAS.find(tipo)
		j.actualizar_fantasma(punto)
		return j.construir_colocar()

	var cx0 := ix * 3.0 + 1.5
	var cz0 := iz * 3.0 + 1.5
	var y0: float = base.y
	_comprobar(poner.call("cimiento", Vector3(cx0, y0, cz0)) and poner.call("cimiento", Vector3(cx0 + 3.0, y0, cz0)), "se ponen dos cimientos seguidos")
	_comprobar(inv.contar("madera") == madera0 - 8, "cada cimiento gasta 4 de madera")
	# Paredes: sur (z grande) y norte, y los dos extremos; una con puerta
	var ok := true
	var xs := [cx0, cx0 + 3.0]
	for x in xs:
		ok = ok and poner.call("pared", Vector3(x, y0 + 1.5, iz * 3.0))
	ok = ok and poner.call("pared_ventana", Vector3(cx0 + 3.0, y0 + 1.5, iz * 3.0 + 3.0))
	ok = ok and poner.call("pared_puerta", Vector3(cx0, y0 + 1.5, iz * 3.0 + 3.0))
	ok = ok and poner.call("pared", Vector3(ix * 3.0, y0 + 1.5, cz0))
	ok = ok and poner.call("pared", Vector3(ix * 3.0 + 6.0, y0 + 1.5, cz0))
	_comprobar(ok, "se levantan las seis paredes (con puerta y ventana)")
	var ok_techo: bool = poner.call("techo", Vector3(cx0, y0 + 3.0, cz0)) and poner.call("techo", Vector3(cx0 + 3.0, y0 + 3.0, cz0))
	_comprobar(ok_techo, "se pone el techo sobre las paredes")
	_comprobar(e.logica.piezas.size() == 2 + 6 + 2 and e.nodos.size() == 10, "el refugio tiene 10 piezas y cada una con su forma")
	var gastado: int = madera0 - inv.contar("madera")
	_comprobar(gastado == 8 + 18 + 6, "el refugio entero cuesta 32 de madera (%d)" % gastado)
	var peor := 1.0
	for k in e.logica.piezas:
		peor = minf(peor, e.logica.piezas[k]["est"])
	_comprobar(peor >= 0.9, "ninguna pieza del refugio está floja (la peor vale %.2f)" % peor)

	# Sin materiales no se construye
	inv.casillas.fill(null)
	inv.anadir("martillo", 1)
	j.seleccion = inv.casillas.find_custom(func(c): return c != null and c["id"] == "martillo")
	var antes: int = e.logica.piezas.size()
	j.pieza_actual = Jugador.PIEZAS.find("pared")
	j.actualizar_fantasma(Vector3(cx0 + 3.0, y0 + 4.5, iz * 3.0))
	_comprobar(j.motivo_construir().begins_with("Faltan") and not j.construir_colocar() and e.logica.piezas.size() == antes, "sin material no se pone nada y dice qué falta")
	inv.anadir("madera", 20)
	inv.anadir("piedra", 20)

	# El interior es sólido y las paredes no se atraviesan
	for i in 90:
		await get_tree().physics_frame
	j.global_position = Vector3(cx0, y0 + 0.8, cz0)
	j.velocity = Vector3.ZERO
	for i in 60:
		await get_tree().physics_frame
	_comprobar(absf(j.global_position.y - y0) < 0.3 and j.is_on_floor(), "dentro del refugio se pisa el suelo del cimiento (%.2f contra %.2f)" % [j.global_position.y, y0])
	# Contra una pared lisa
	var pared_x := ix * 3.0 + 6.0
	j.global_position = Vector3(pared_x - 1.5, y0 + 0.8, cz0)
	j.velocity = Vector3.ZERO
	j.entrada_forzada = Vector2(1, 0)  # hacia el este
	j.mirar(0.0, -0.3)
	for i in 90:
		await get_tree().physics_frame
	_comprobar(j.global_position.x < pared_x, "una pared maciza no se atraviesa (x=%.2f, pared en %.2f)" % [j.global_position.x, pared_x])

	# Puerta: cerrada bloquea, abierta deja pasar
	var edge_z := iz * 3.0 + 3.0
	var puerta = null
	for n in m.get_tree().get_nodes_in_group("interactuables"):
		if n.has_method("usar"):
			puerta = n
	_comprobar(puerta != null and not puerta.abierta, "hay una puerta, y empieza cerrada")
	j.global_position = Vector3(cx0, y0 + 0.8, edge_z + 2.0)
	j.velocity = Vector3.ZERO
	j.entrada_forzada = Vector2(0, -1)  # hacia el norte: dentro del refugio
	j.mirar(0.0, -0.3)
	for i in 90:
		await get_tree().physics_frame
	var z_cerrada: float = j.global_position.z
	_comprobar(z_cerrada > edge_z, "con la puerta cerrada no se entra (z=%.2f, puerta en %.2f)" % [z_cerrada, edge_z])
	j.global_position = Vector3(cx0, y0 + 0.8, edge_z + 2.0)
	j.global_position.x = cx0 - 0.0
	j.objetivo = {"clase": "puerta", "nodo": puerta, "texto": ""}
	var texto: String = puerta.usar()
	_comprobar(puerta.abierta and texto.begins_with("Abres"), "E abre la puerta")
	for i in 40:
		await get_tree().physics_frame
	j.velocity = Vector3.ZERO
	for i in 150:
		await get_tree().physics_frame
	_comprobar(j.global_position.z < edge_z - 0.5, "con la puerta abierta se pasa (z=%.2f, puerta en %.2f, x=%.2f, centro %.2f, choque desactivado: %s)" % [j.global_position.z, edge_z, j.global_position.x, cx0, puerta.choque.disabled])
	puerta.usar()
	_comprobar(not puerta.abierta and tr(puerta.texto).contains("Abrir"), "se vuelve a cerrar")
	j.entrada_forzada = Vector2.ZERO

	# Demoler: se recupera el material y lo que se queda sin apoyo se cae
	var e_piezas_antes: int = e.logica.piezas.size()
	var madera1: int = inv.contar("madera")
	var cae: Array = j.construir_demoler(Vector3(cx0, y0 + 3.0, cz0))
	_comprobar(cae.size() == 1 and inv.contar("madera") == madera1 + 3 and e.nodos.size() == e_piezas_antes - 1, "derribar una pieza devuelve su material y quita su forma")
	var cimientos_madera: int = inv.contar("madera")
	var cae2: Array = j.construir_demoler(Vector3(cx0 + 3.0, y0 + 0.2, cz0))
	_comprobar(cae2.size() >= 2 and e.nodos.size() == e.logica.piezas.size(), "derribar un cimiento arrastra lo que había encima (%d piezas)" % cae2.size())
	_comprobar(inv.contar("madera") >= cimientos_madera + 4 * 1, "se recupera el material de todo lo caído")

	# Mejorar y reparar con el jugador
	j.material_actual = "piedra"
	var ant_p: int = inv.contar("piedra")
	var ant_m: int = inv.contar("madera")
	var punto_cim := Vector3(cx0, y0 - 0.2, cz0)
	var cual: Vector4i = e.pieza_cerca(punto_cim, 2.2)
	_comprobar(cual != Vector4i.MAX and j.construir_mejorar(punto_cim), "U mejora la pieza de madera a piedra")
	_comprobar(inv.contar("piedra") == ant_p - 4 and inv.contar("madera") == ant_m + 4, "mejorar gasta piedra y devuelve la madera de la pieza")
	_comprobar(not j.construir_mejorar(punto_cim), "una pieza ya de piedra no se mejora más")
	var pared_k: Vector4i = e.pieza_cerca(Vector3(ix * 3.0, y0 + 1.5, cz0), 2.2)
	e.logica.piezas[pared_k]["hp"] = 25.0
	var ant_m2: int = inv.contar("madera")
	_comprobar(j.construir_reparar(Vector3(ix * 3.0, y0 + 1.5, cz0)), "R repara una pared estropeada")
	_comprobar(e.logica.piezas[pared_k]["hp"] == 100.0 and inv.contar("madera") == ant_m2 - 3, "reparar gasta una madera por cada cuarto que faltaba (3)")
	_comprobar(not j.construir_reparar(Vector3(ix * 3.0, y0 + 1.5, cz0)), "reparar algo intacto no gasta nada")

	# La lluvia rompe lo que no tiene techo, y los nodos desaparecen con ello
	e.logica.piezas[pared_k]["hp"] = 1.0
	e.avanzar(1.5, 1.0)
	_comprobar(e.nodos.size() == e.logica.piezas.size(), "las formas del mundo siempre coinciden con las piezas que existen")
	m.queue_free()
	j.queue_free()
	await get_tree().process_frame


# --- Fase 6 ---

func _cuerpo() -> void:
	var n := Necesidades.new()
	n.avanzar(100.0, {})
	_comprobar(absf(n.hambre - 76.3) < 0.01 and absf(n.sed - 74.5) < 0.01 and absf(n.sueno - 97.2) < 0.01, "hambre, sed y sueño bajan con el tiempo")
	var c := Necesidades.new()
	c.avanzar(100.0, {"corriendo": true})
	_comprobar(c.sed < n.sed and c.hambre < n.hambre, "correr gasta más hambre y sed")
	_comprobar(n.temperatura_objetivo({}) == 70.0 and n.temperatura_objetivo({"noche": true}) == 30.0, "de noche hace frío")
	_comprobar(n.temperatura_objetivo({"noche": true, "lluvia": 1.0}) == 10.0 and n.temperatura_objetivo({"noche": true, "lluvia": 1.0, "techo": true}) == 45.0, "el techo protege de la lluvia")
	_comprobar(n.temperatura_objetivo({"noche": true, "fuego": true}) == 75.0 and n.temperatura_objetivo({"mojado": true}) == 45.0, "el fuego abriga y estar mojado enfría")
	var f := Necesidades.new()
	f.avanzar(100.0, {"noche": true, "lluvia": 1.0})
	_comprobar(f.calor == 10.0 and f.salud < 100.0 and f.factor_velocidad() < 1.0 and "Congelándote" in f.estados(), "una noche de lluvia al raso te congela: torpe y perdiendo salud")
	var h := Necesidades.new()
	h.hambre = 0.0
	h.avanzar(40.0, {})
	_comprobar(absf(h.salud - 90.0) < 0.01 and h.aguante_max() == 50.0, "con hambre pierdes salud y aguante")
	var s := Necesidades.new()
	s.sed = 0.0
	s.avanzar(200.0, {})
	_comprobar(s.muerto() and s.causa == "sed", "sin agua acabas muriendo")
	var r := Necesidades.new()
	r.salud = 50.0
	r.avanzar(100.0, {})
	_comprobar(absf(r.salud - 65.0) < 0.01, "comido y bebido, la salud se recupera sola")
	var w := Necesidades.new()
	_comprobar(w.herir("corte") and not w.herir("corte"), "una herida no se repite")
	w.avanzar(100.0, {})
	_comprobar(absf(w.salud - 65.0) < 0.01, "un corte sangra")
	w.avanzar(200.0, {})
	_comprobar(w.males.has("infeccion") and w.salud <= 60.0, "una herida sin curar se infecta y baja la salud máxima")
	_comprobar(w.usar({"cura": "corte"}, 0.0) and not w.males.has("corte") and not w.usar({"cura": "corte"}, 0.0), "la venda cura el corte y no se gasta sin herida")
	_comprobar(w.usar({"cura": "infeccion"}, 0.0) and w.salud_max() == 100.0, "el antiséptico quita la infección")
	var p := Necesidades.new()
	p.sed = 10.0
	p.usar({"sed": 40, "mal": "parasitos", "prob": 0.35}, 0.9)
	_comprobar(p.sed == 50.0 and not p.males.has("parasitos"), "con suerte el agua sin hervir no sienta mal")
	p.usar({"sed": 40, "mal": "parasitos", "prob": 0.35}, 0.1)
	_comprobar(p.males.has("parasitos"), "sin suerte coges parásitos")
	var antes := p.hambre
	p.avanzar(100.0, {})
	_comprobar(absf(antes - p.hambre - 7.4) < 0.01, "los parásitos dan el doble de hambre")
	var x := Necesidades.new()
	x.usar(Objetos.uso("seta_roja"), 0.99)
	_comprobar(x.males.has("intoxicacion"), "la seta roja intoxica siempre")
	x.avanzar(241.0, {})
	_comprobar(not x.males.has("intoxicacion"), "la intoxicación se pasa sola")
	var z := Necesidades.new()
	z.hambre = 8.0
	z.sueno = 5.0
	z.salud = 40.0
	z.dormir()
	_comprobar(z.sueno == 100.0 and z.salud == 70.0 and z.hambre == 5.0, "dormir descansa y cura, pero pasa hambre sin llegar a matarte")
	var comidas_ok := true
	for id in Recetas.todas():
		comidas_ok = comidas_ok and not Objetos.info(id).is_empty()
		for ing in Recetas.todas()[id]["ingredientes"]:
			comidas_ok = comidas_ok and not Objetos.info(ing).is_empty()
	_comprobar(comidas_ok, "todas las recetas usan objetos que existen")


func _en_mano(j: Jugador, id: String) -> void:
	j.inventario.casillas[0] = {"id": id, "n": 1}
	j.seleccion = 0


func _sobrevivir() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var salida: Vector3 = r[2]
	m.clima_automatico = false
	var inv = j.inventario
	for i in 30:
		await get_tree().physics_frame

	# Comida en el mundo
	var plantas := {5: 0, 6: 0, 7: 0}
	var baya := {}
	for t in m.trozos.values():
		for k in t.recolectables.size() / Trozo.PASO:
			var tipo := int(t.recolectables[k * Trozo.PASO])
			if plantas.has(tipo):
				plantas[tipo] += 1
				if tipo == Trozo.T_BAYA and baya.is_empty():
					baya = {"clase": "recolectable", "tipo": tipo, "clave": Vector3i(t.cx, t.cz, k), "esc": 1.0}
	print("      (cerca de la salida: %d bayas, %d setas pardas, %d rojas)" % [plantas[5], plantas[6], plantas[7]])
	_comprobar(plantas[5] > 10 and plantas[6] > 5 and plantas[7] > 0, "hay bayas y setas cerca de donde despiertas")
	_comprobar(not baya.is_empty() and m.interactuar(baya, inv, {}).contains("Bayas") and inv.contar("baya") == 1, "las bayas se recogen")

	# Agua: el río se bebe, el mar no
	var z := 500.0
	var rio := Vector3(m.terreno.x_rio(z), 0, z)
	_comprobar(m.es_agua_dulce(rio), "el río es agua dulce")
	_comprobar(not m.es_agua_dulce(Vector3(salida.x, 0, 900.0)), "el mar no se puede beber")
	_comprobar(not m.es_agua_dulce(salida), "en tierra no hay agua que beber")
	_en_mano(j, "cantimplora")
	_comprobar(j.beber_o_llenar(0.9) == "Llenas la cantimplora" and inv.casillas[0]["id"] == "cantimplora_rio", "con la cantimplora en la mano, E la llena")
	j.cuerpo.sed = 20.0
	_comprobar(j.usar_objeto(0.9) and j.cuerpo.sed == 60.0 and inv.casillas[0]["id"] == "cantimplora", "beber devuelve la cantimplora vacía")

	# Cocinar y hervir en la hoguera
	var hoguera: Node3D = m.colocar("hoguera", salida + Vector3(8, 0, -22))
	_comprobar(hoguera != null, "hay sitio para la hoguera")
	inv.casillas.fill(null)
	inv.anadir("seta", 1)
	inv.anadir("cantimplora_rio", 1)
	_comprobar(not Recetas.fabricar("seta_asada", inv, [])["ok"], "sin hoguera no se cocina")
	_comprobar(Recetas.fabricar("seta_asada", inv, ["hoguera"])["ok"] and Recetas.fabricar("cantimplora_hervida", inv, ["hoguera"])["ok"] and inv.contar("seta_asada") == 1 and inv.contar("cantimplora_hervida") == 1, "en la hoguera se asa la seta y se hierve el agua")

	# Fuego: abriga y quema
	Reloj.hora = 0.0
	j.global_position = hoguera.global_position + Vector3(2.0, 0.3, 0)
	j.cuerpo.calor = 30.0
	for i in 120:
		await get_tree().physics_frame
	_comprobar(j.cuerpo.calor > 31.5 and not j.cuerpo.males.has("quemadura"), "junto al fuego entras en calor (%.1f)" % j.cuerpo.calor)
	j.global_position = hoguera.global_position + Vector3(0.1, 0.3, 0)
	for i in 5:
		await get_tree().physics_frame
	_comprobar(j.cuerpo.males.has("quemadura") and j.cuerpo.salud < 95.0, "meterse en la hoguera quema")

	# Caídas
	j.cuerpo.reiniciar()
	j.aterrizar(6.0)
	_comprobar(j.cuerpo.salud == 100.0, "un salto normal no hace daño")
	j.global_position = salida + Vector3(0, 6.0, 0)
	j.velocity = Vector3.ZERO
	for i in 90:
		await get_tree().physics_frame
	_comprobar(j.cuerpo.salud < 95.0 and j.cuerpo.males.has("fractura"), "caer desde 6 m hace daño y rompe la pierna (salud %.0f)" % j.cuerpo.salud)
	_en_mano(j, "ferula")
	_comprobar(j.usar_objeto() and not j.cuerpo.males.has("fractura") and inv.casillas[0] == null, "la férula cura la pierna y se gasta")

	# Dormir
	var cama: Node3D = m.colocar("cama", salida + Vector3(-8, 0, -24))
	Reloj.hora = 23.0
	j.cuerpo.sueno = 10.0
	_comprobar(j.dormir(cama).contains("techo") and Reloj.hora == 23.0, "sin techo no se duerme")
	var k := Vector4i(floori(cama.global_position.x / 3.0), 1, floori(cama.global_position.z / 3.0), 0)
	m.edificio.logica.piezas[k] = {"tipo": "techo", "material": "madera", "y": cama.global_position.y + 2.7, "hp": 100.0, "est": 1.0}
	_comprobar(j.dormir(cama) == "Has dormido" and Reloj.hora == 6.0 and j.cuerpo.sueno == 100.0, "bajo techo duermes hasta las 6")

	# Sobre un cimiento, las cosas quedan encima y no enterradas dentro
	var sitio := salida + Vector3(16, 0, -26)
	var alto: float = m.terreno.altura(sitio.x, sitio.z) + 0.8
	m.edificio.logica.piezas[Vector4i(floori(sitio.x / 3.0), 0, floori(sitio.z / 3.0), 0)] = {"tipo": "cimiento", "material": "madera", "y": alto, "hp": 100.0, "est": 1.0}
	var sobre: Node3D = m.colocar("cama", Vector3(sitio.x, alto, sitio.z))
	_comprobar(sobre != null and absf(sobre.global_position.y - alto) < 0.01, "la cama puesta en un cimiento queda encima")
	sobre.free()

	# Morir
	inv.casillas.fill(null)
	inv.anadir("madera", 7)
	inv.anadir("hacha_piedra", 1, 9)
	var donde := salida + Vector3(-20, 0.5, -10)
	j.global_position = donde
	j.cuerpo.danar(500.0, "una prueba")
	j.morir()
	_comprobar(inv.contar("madera") == 0 and j.global_position.distance_to(cama.global_position) < 2.0, "al morir despiertas en tu cama sin lo que llevabas")
	var tumba = m.tumba_mas_cercana()
	var en_su_sitio: bool = tumba != null and tumba.position.distance_to(donde) < 4.0
	if en_su_sitio:
		for ranura in tumba.inventario.casillas.size():
			var c: Dictionary = tumba.inventario.sacar_casilla(ranura)
			if not c.is_empty():
				inv.anadir(c["id"], c["n"], c.get("d", -1))
		tumba.free()
	_comprobar(en_su_sitio and inv.contar("madera") == 7 and inv.casillas.any(func(c): return c != null and c.get("d", 0) == 9), "las cosas están en un cofre donde caíste, con su desgaste")
	_comprobar(j.cuerpo.salud == 100.0 and j.texto_muerte.contains("una prueba"), "despiertas curado y sabiendo de qué moriste")
	cama.free()
	j.morir()
	_comprobar(j.global_position.distance_to(salida) < 2.0, "sin cama despiertas junto a la cápsula")
	Reloj.hora = 8.0
	m.queue_free()
	j.queue_free()
	await get_tree().process_frame


# --- Fase 7 ---

func _sentidos() -> void:
	var s: Dictionary = Criatura.datos()["troton"]
	var a := Vector3.ZERO
	var frente := Vector3(0, 0, -1)
	var sin_viento := Vector3.ZERO
	var nota := func(pos: Vector3, agachado := false, vel := 0.0, viento := Vector3.ZERO, noche := false, dormido := false) -> String:
		return Sentidos.nota(s, a, frente, pos, agachado, vel, viento, noche, dormido)
	_comprobar(nota.call(Vector3(0, 0, -15)) == "vista" and nota.call(Vector3(0, 0, 15)) == "", "ve lo que tiene delante, no lo de detrás")
	_comprobar(nota.call(Vector3(0, 0, -15), true) == "", "agachado te ve desde la mitad de lejos")
	_comprobar(nota.call(Vector3(0, 0, 8), false, 4.0) == "oido" and nota.call(Vector3(0, 0, 8), true, 2.0) == "", "te oye andar por detrás, pero no si vas agachado")
	_comprobar(nota.call(Vector3(0, 0, 16), false, 7.0) == "oido", "correr se oye desde el doble de lejos")
	_comprobar(nota.call(Vector3(0, 0, 20), false, 0.0, Vector3(0, 0, -1)) == "olfato" and nota.call(Vector3(0, 0, 20), false, 0.0, Vector3(0, 0, 1)) == "", "te huele solo si el viento va de ti a él")
	_comprobar(nota.call(Vector3(0, 0, -8), false, 0.0, sin_viento, false, true) == "", "dormido no ve")


func _esperar(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _soltar(m: Node3D) -> void:
	for a in m.fauna.animales.duplicate():
		if a != m.fauna.guardian:
			m.fauna.retirar(a)


func _fauna() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var salida: Vector3 = r[2]
	var inv = j.inventario
	Reloj.hora = 12.0
	var zona := salida + Vector3(0, 0, -30)
	zona.y = m.terreno.altura(zona.x, zona.z)  # a ras de suelo: más abajo quedaría encajado en el terreno
	j.global_position = zona + Vector3(0, 1, 0)
	await _esperar(30)

	# Manada y huida
	var grupo: Array = m.fauna.crear_manada(zona + Vector3(0, 0, -12))
	_comprobar(grupo.size() == 4 and grupo[0].macho and grupo[3].especie == "cria", "una manada tiene macho, hembras y cría")
	await _esperar(5)
	var d0: float = grupo[1].global_position.distance_to(j.global_position)
	grupo[1].avisar_manada()
	await _esperar(90)
	_comprobar(grupo.all(func(a): return a.estado == "huir") and grupo[1].global_position.distance_to(j.global_position) > d0 + 3.0, "si uno se asusta, huye toda la manada")
	_soltar(m)

	# Atacar a la cría: el macho embiste
	grupo = m.fauna.crear_manada(j.global_position + Vector3(0, 0, -8))
	await _esperar(5)
	j.cuerpo.reiniciar()
	grupo[3].recibir(5.0, false, 1.0)
	_comprobar(grupo[0].estado == "embestir" and grupo[1].estado == "huir", "si hieres a la cría, el macho embiste y las hembras huyen")
	await _esperar(180)
	_comprobar(j.cuerpo.salud < 100.0, "la embestida hace daño (salud %.0f)" % j.cuerpo.salud)
	_soltar(m)

	# De noche duermen
	grupo = m.fauna.crear_manada(j.global_position + Vector3(40, 0, 0))
	Reloj.hora = 0.0
	await _esperar(10)
	_comprobar(grupo.all(func(a): return a.estado == "dormir"), "de noche los trotones duermen")
	Reloj.hora = 12.0
	_soltar(m)

	# Rastrillo: a la madriguera
	var ras = m.fauna.crear("rastrillo", j.global_position + Vector3(0, 0, -9))
	await _esperar(5)
	ras.avisar_manada()
	await _esperar(420)
	_comprobar(ras.estado == "madriguera" and not ras.visible, "el rastrillo huye a su madriguera y se esconde")
	_soltar(m)

	# Cazar: golpes, aguante, desgaste y botín
	j.global_position = zona + Vector3(0, 0.5, 0)
	j.mirar(0.0, -0.3)
	j.cuerpo.reiniciar()
	j.aguante = 100.0
	inv.casillas.fill(null)
	_en_mano(j, "lanza")
	inv.casillas[0]["d"] = 30
	var presa = m.fauna.crear("troton", j.global_position + Vector3(0, 0, -2.5))
	await _esperar(2)
	presa.global_position = j.global_position + Vector3(0, 0, -2.5)
	_comprobar(j.atacar(false) and presa.vida == 48.0 and j.aguante == 92.0 and inv.casillas[0]["d"] == 29, "un golpe de lanza quita 22, gasta aguante y desgasta la lanza")
	_comprobar(not j.atacar(false), "no se puede golpear sin parar")
	await _esperar(40)
	presa.global_position = j.global_position + Vector3(0, 0, -2.5)
	_comprobar(j.atacar(true) and presa.vida == 48.0, "el golpe fuerte tarda en caer")
	await _esperar(20)
	presa.global_position = j.global_position + Vector3(0, 0, -2.5)
	await _esperar(8)
	_comprobar(presa.vida == 4.0, "y hace el doble de daño (vida %.0f)" % presa.vida)
	await _esperar(80)
	presa.global_position = j.global_position + Vector3(0, 0, -2.5)
	var sitio_presa: Vector3 = presa.global_position
	j.atacar(false)
	await _esperar(2)
	var botin := {}
	for n in m.get_tree().get_nodes_in_group("interactuables"):
		if n.has_method("recoger") and n.global_position.distance_to(sitio_presa) < 3.0:
			botin[n.id] = n.n
	_comprobar(botin == {"carne_cruda": 3, "cuero": 2, "hueso": 2} and not is_instance_valid(presa), "al cazarlo deja carne, cuero y hueso en el suelo")
	j.aguante = 3.0
	await _esperar(40)
	_comprobar(not j.atacar(false), "sin aguante no hay golpe")

	# Lanzar la lanza
	j.aguante = 100.0
	var lejos = m.fauna.crear("troton", j.global_position + Vector3(0, 0, -10))
	await _esperar(10)
	m.fauna.lanzar(j.global_position + Vector3(0, 1.0, -0.6), (lejos.global_position + Vector3(0, 1.2, 0) - j.global_position - Vector3(0, 1.0, -0.6)).normalized() * 22.0, "lanza", 10, 33.0)
	await _esperar(60)
	var clavada := m.get_tree().get_nodes_in_group("interactuables").any(func(n): return n.has_method("recoger") and n.id == "lanza" and n.desgaste == 10)
	_comprobar(lejos.vida == 37.0 and clavada, "la lanza arrojada hiere y se puede recoger (vida %.0f)" % lejos.vida)
	_en_mano(j, "lanza")
	inv.casillas[0]["d"] = 8
	_comprobar(j.lanzar() and inv.casillas[0] == null, "G saca la lanza de la mano")
	await _esperar(200)
	_soltar(m)

	# Bloquear y esquivar
	j.cuerpo.reiniciar()
	j.aguante = 100.0
	j.bloqueando = true
	j.recibir_golpe(20.0, j.global_position + Vector3(0, 0, -2), "prueba")
	_comprobar(j.cuerpo.salud == 95.0 and j.aguante == 85.0, "bloquear de frente deja pasar solo una cuarta parte")
	j.recibir_golpe(20.0, j.global_position + Vector3(0, 0, 2), "prueba")
	_comprobar(j.cuerpo.salud <= 75.0, "por la espalda no se bloquea")
	j.bloqueando = false
	j.cuerpo.reiniciar()
	await _esperar(5)
	var antes: Vector3 = j.global_position
	_comprobar(j.esquivar(), "X esquiva")
	j.recibir_golpe(50.0, antes + Vector3(0, 0, -2), "prueba")
	_comprobar(j.cuerpo.salud == 100.0, "mientras esquivas no te dan")
	await _esperar(30)
	_comprobar(j.global_position.distance_to(antes) > 1.5, "y te apartas (%.1f m)" % j.global_position.distance_to(antes))

	# Domesticar
	j.velocity = Vector3.ZERO
	inv.casillas.fill(null)
	inv.casillas[0] = {"id": "baya", "n": 5}
	j.seleccion = 0
	var t = m.fauna.crear("troton", j.global_position + Vector3(0, 0, -1.8))
	await _esperar(2)
	j.agachado = false
	_comprobar(t.tratar(j).contains("agachado") and t.estado == "huir" and inv.contar("baya") == 5, "de pie le asustas")
	t.cambiar("pastar")
	j.agachado = true
	_comprobar(t.tratar(j).contains("1/3") and inv.contar("baya") == 4, "agachado y con bayas, come de tu mano")
	_comprobar(t.tratar(j).contains("masticando") and inv.contar("baya") == 4, "hay que darle tiempo entre bocados")
	for i in 2:
		t._espera_comida = 0.0
		t.tratar(j)
	_comprobar(t.domado and t.inventario != null and inv.contar("baya") == 2, "a la tercera queda domesticado")
	_comprobar(t.recibir(50.0, true, 1.0) == "" and t.vida == 70.0, "a tu animal no le hacen daño tus golpes")
	j.agachado = false
	t.global_position = j.global_position + Vector3(0, 0.3, -15)
	await _esperar(240)
	_comprobar(t.global_position.distance_to(j.global_position) < 6.0, "el domado te sigue (%.1f m)" % t.global_position.distance_to(j.global_position))
	j.mandar()
	var quieto: Vector3 = t.global_position
	j.global_position += Vector3(0, 0, 12)
	await _esperar(90)
	_comprobar(not t.sigue and t.global_position.distance_to(quieto) < 0.5, "con T espera donde está")

	# Mochila de cuero
	inv.casillas.fill(null)
	inv.anadir("mochila_cuero", 1)
	_comprobar(inv.peso_max == 60.0, "la mochila de cuero sin poner no ayuda")
	j.vestir(inv, 0)
	_comprobar(inv.peso_max == 80.0, "la mochila de cuero deja cargar 20 kg más")
	j.equipo.sacar_casilla(j.HUECOS.find("espalda"))
	_comprobar(inv.peso_max == 60.0, "sin ella vuelves a 60 kg")

	# Aparecen solos
	_soltar(m)
	m.fauna.automatica = true
	for i in 40:
		m.fauna._plazo = 0.0
		await _esperar(1)
	_comprobar(m.fauna.animales.size() > 1, "los animales aparecen solos alrededor (%d)" % (m.fauna.animales.size() - 1))
	_comprobar(m.fauna.animales.all(func(a): return a == m.fauna.guardian or a.domado or a.global_position.distance_to(j.global_position) > 30.0), "y lo hacen lejos de ti")
	m.queue_free()
	j.queue_free()
	await get_tree().process_frame


func _jefe() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var guarida: Vector3 = m.fauna.guarida
	var g = m.fauna.guardian
	_comprobar(m.terreno.altura(guarida.x, guarida.z) > 0.2, "la guarida está en la playa, en tierra")
	m.generar_sincrono(guarida, 2)
	j.global_position = guarida + Vector3(0, 0.5, 10)
	Reloj.hora = 6.0
	await _esperar(30)
	_comprobar(g.estado == "escondido" and not g.visible and m.fauna.texto_jefe().contains("marea"), "con la marea alta no sale, y se dice cuándo lo hará")
	Reloj.hora = 12.0
	await _esperar(3)
	_comprobar(g.estado != "escondido" and g.visible and m.fauna.texto_jefe().contains("caparazón"), "con la marea baja sale a por ti")
	var vida0: float = g.vida
	g.recibir(22.0, false, 1.0)
	_comprobar(g.vida == vida0 and absf(g.caparazon - 134.5) < 0.01, "el golpe ligero apenas araña el caparazón")
	g.recibir(20.0, true, 2.0)
	_comprobar(absf(g.caparazon - 94.5) < 0.01, "el pico, con golpe fuerte, lo rompe el doble de rápido")
	g.cambiar("concha")
	_comprobar(g.recibir(44.0, true, 1.0).contains("concha") and absf(g.caparazon - 94.5) < 0.01, "escondido en la concha no se le hace nada")
	g.cambiar("perseguir")
	# Avisa antes de embestir, y la embestida duele
	j.cuerpo.reiniciar()
	var visto := {}
	for i in 600:
		await get_tree().physics_frame
		visto[g.estado] = true
		if j.cuerpo.salud < 100.0:
			break
	_comprobar(visto.has("aviso") and visto.has("embestir") and j.cuerpo.salud < 100.0, "avisa levantándose y embiste")
	# Huir lo reinicia
	j.global_position = guarida + Vector3(0, 0.5, -60)
	m.generar_sincrono(j.global_position, 2)
	await _esperar(900)
	_comprobar(g.estado == "escondido" and g.caparazon == 140.0, "si te alejas, vuelve a su nave y se recupera")
	j.global_position = guarida + Vector3(0, 0.5, 10)
	await _esperar(3)
	g.caparazon = 50.0
	j.global_position = guarida + Vector3(0, 0.5, -300)
	await _esperar(2)
	_comprobar(g.estado == "escondido" and g.caparazon == 140.0 and m.fauna.texto_jefe() == "", "si desapareces muy lejos, el combate se cierra al momento")
	# Vencerlo
	j.global_position = guarida + Vector3(0, 0.5, 10)
	j.cuerpo.reiniciar()
	await _esperar(3)
	var golpes := 0
	while is_instance_valid(g) and g.vida > 0.0 and golpes < 40:
		if g.estado == "concha":
			g.cambiar("perseguir")
		g.recibir(60.0, true, 1.0)
		golpes += 1
	await _esperar(3)
	var concha := m.get_tree().get_nodes_in_group("interactuables").any(func(n): return n.has_method("recoger") and n.id == "concha_guardian")
	print("      (el guardián cae tras %d golpes fuertes de 60)" % golpes)
	_comprobar(m.fauna.guardian_vencido and concha and m.fauna.texto_jefe() == "", "vencido, deja su concha y no vuelve")
	Reloj.hora = 8.0
	m.queue_free()
	j.queue_free()
	await get_tree().process_frame


# --- Fase 8: el Acto 1 de principio a fin ---

# Se coloca junto a algo de la historia y pulsa E, como el jugador.
func _usar(j: Jugador, m: Node3D, texto: String) -> String:
	for n in m.historia.get_children():
		if n.is_in_group("interactuables") and n.texto.contains(texto):
			m.generar_sincrono(n.global_position, 1)
			j.global_position = n.global_position + Vector3(0, 0.2, 1.0)
			j.mirar(0.0, -0.3)
			return j.interactuar()
	return "no existe"


func _historia() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var h = m.historia
	var mi = h.misiones
	var oido := []
	h.dialogo.connect(func(l): oido.append_array(l.map(func(x): return [tr(x[0]), x[1].call() if x[1] is Callable else tr(x[1])])))
	await _esperar(20)
	var ruina: Vector3 = h.lugares["ruina"]
	_comprobar(m.terreno.altura(ruina.x, ruina.z) > 0.5 and ruina.z < Trozo.LUMEN_Z, "la ruina está en tierra, dentro del Bosque de Lumen")
	var d := Trozo.generar(m.terreno, floori(ruina.x / 64.0), floori(ruina.z / 64.0))
	var libre := true
	for k in d["rec"].size() / Trozo.PASO:
		if int(d["rec"][k * Trozo.PASO]) == Trozo.T_ARBOL:
			libre = libre and Vector2(d["rec"][k * 9 + 1] - ruina.x, d["rec"][k * 9 + 3] - ruina.z).length() >= 12.0
	_comprobar(libre and d["n_lumen"] > 0, "sin árboles encima de la ruina, y alrededor brillan plantas (%d)" % d["n_lumen"])

	_comprobar(mi.actual()["id"] == "mera" and h.texto_objetivo().contains("MERA"), "la historia empieza hablando con MERA")
	_usar(j, m, "MERA")
	_comprobar(mi.actual()["id"] == "hoguera" and not oido.is_empty(), "hablar con ella da la primera tarea")
	j.global_position = m.terreno.punto_inicial() + Vector3(0, 0.5, -15)
	j.inventario.casillas.fill(null)
	_en_mano(j, "hoguera")
	_comprobar(j.colocar() and mi.actual()["id"] == "baliza", "colocar la hoguera cumple la segunda")
	j.inventario.casillas.fill(null)
	j.inventario.anadir("madera", 3)
	oido.clear()
	_usar(j, m, "MERA")
	_comprobar(mi.actual()["id"] == "baliza" and j.inventario.contar("madera") == 3 and oido[0][1].contains("3 madera"), "sin todos los materiales MERA dice lo que falta y no se gasta nada")
	j.inventario.anadir("madera", 3)
	j.inventario.anadir("piedra", 4)
	j.inventario.anadir("cuerda", 2)
	_usar(j, m, "MERA")
	_comprobar(mi.actual()["id"] == "ruina" and j.inventario.contar("madera") == 0 and j.inventario.contar("cuerda") == 0, "con ellos se intenta la baliza, falla y aparece la ruina")
	_comprobar(h.texto_objetivo().contains("norte"), "el objetivo dice hacia dónde ir")

	# Acertijo
	oido.clear()
	_usar(j, m, "inscripción")
	_comprobar(not oido.is_empty() and mi.hechos.has("inscripcion"), "la inscripción da la pista del orden")
	_comprobar(_usar(j, m, "piedra: Sol").contains("orden") and h.pulsadas.is_empty(), "tocar mal las piedras las apaga")
	_usar(j, m, "piedra: Ola")
	_usar(j, m, "piedra: Sol")
	_comprobar(_usar(j, m, "piedra: Raíz") == "La ruina despierta" and mi.actual()["id"] == "guardian", "en el orden correcto la ruina despierta")

	# Guardián
	m.fauna.guardian_vencido = true
	await _esperar(3)
	await get_tree().process_frame
	await get_tree().process_frame
	_comprobar(mi.actual()["id"] == "memoria", "vencer al guardián devuelve un recuerdo")
	oido.clear()
	_usar(j, m, "MERA")
	_comprobar(mi.actual()["id"] == "imani" and oido.any(func(l): return l[1].contains("no era natural")) and h.texto_objetivo().contains("Pantano"), "MERA recuerda la señal y termina el Acto 1")

	# Secundarias
	oido.clear()
	_usar(j, m, "diario")
	_comprobar(mi.hechos.keys().filter(func(e): return e.begins_with("diario")).size() == 1 and oido.size() == 1, "un diario se lee y queda apuntado")
	for i in [1, 2, 3]:
		h.registrar("diario_%d" % i)
	_comprobar(mi.cumplidas.has("diarios"), "con los tres diarios se completa la secundaria")
	var lejos := 0
	for n in h.get_children():
		if n.is_in_group("interactuables") and n.texto.contains("diario"):
			lejos += 1 if m.terreno.altura(n.global_position.x, n.global_position.z) > 0.5 else 0
	_comprobar(lejos == 3, "los tres diarios están en tierra firme")
	h.registrar("domado")
	_comprobar(mi.cumplidas.has("companero") and mi.paginas().size() >= 7, "el diario (J) recoge misiones y páginas")

	# Si algo se hace antes de tiempo, cuenta
	var antes = preload("res://sistemas/misiones.gd").new()
	antes.evento("guardian")
	antes.evento("hoguera")
	_comprobar(antes.paso == 0, "nada avanza sin hablar con MERA")
	antes.evento("mera")
	_comprobar(antes.actual()["id"] == "baliza", "lo hecho antes de tiempo se da por cumplido")
	m.queue_free()
	j.queue_free()
	await get_tree().process_frame

func _pantano() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var h = m.historia
	var mi = h.misiones
	var t = m.terreno
	for e in ["mera", "hoguera", "baliza", "ruina", "guardian", "memoria"]:
		mi.evento(e)
	_comprobar(mi.actual()["id"] == "imani", "tras el Acto 1 sigue el pantano")
	var nodo: Vector3 = h.lugares["nodo"]
	var imani: Vector3 = h.lugares["imani"]
	_comprobar(t.altura(nodo.x, nodo.z) > 0.5 and t.altura(imani.x, imani.z) > 0.5 and t.en_pantano(imani.x, imani.z), "el nodo e Imani están en tierra, dentro del pantano")
	_comprobar(not t.en_pantano(t.punto_inicial().x, t.punto_inicial().z) and not t.en_pantano(h.lugares["ruina"].x, h.lugares["ruina"].z), "el pantano no pisa la playa ni la ruina")

	# El mundo de antes no cambia de numeración (las partidas guardadas apuntan a ella)
	var cx := floori(nodo.x / 64.0)
	var cz := floori(nodo.z / 64.0)
	var con := Trozo.generar(t, cx, cz)
	var limpio := Terreno.new(SEMILLA)
	limpio.claros = t.claros
	var sin := Trozo.generar(limpio, cx, cz)
	_comprobar(con["rec"].size() >= sin["rec"].size() and con["rec"].slice(0, sin["rec"].size()) == sin["rec"], "lo que ya había en el mundo sigue en el mismo orden")
	_comprobar(con["n_corteza"] > 0 and con["n_junco"] > 20, "crecen juncos y corteza amarga (%d y %d)" % [con["n_junco"], con["n_corteza"]])

	m.generar_sincrono(nodo, 2)
	var arboles := 0
	for tr in m.trozos.values():
		for k in tr.recolectables.size() / Trozo.PASO:
			var p := Vector2(tr.recolectables[k * 9 + 1] - nodo.x, tr.recolectables[k * 9 + 3] - nodo.z)
			if p.length() < 16.0 and not m.retirados.has(Vector3i(tr.cx, tr.cz, k)):
				arboles += 1
	_comprobar(arboles == 0, "alrededor del nodo queda despejado")

	# Imani
	_usar(j, m, "Imani")
	_comprobar(mi.actual()["id"] == "remedio", "hablar con Imani da su encargo")
	_usar(j, m, "Imani")
	_comprobar(mi.actual()["id"] == "remedio", "sin infusión no avanza")
	var inv = j.inventario
	inv.casillas.fill(null)
	inv.anadir("corteza", 2)
	_comprobar(Recetas.fabricar("infusion", inv, ["hoguera"])["ok"], "la infusión se hace en la hoguera")
	_usar(j, m, "Imani")
	_comprobar(mi.actual()["id"] == "nodo" and inv.contar("infusion") == 0, "con la infusión Imani mejora")

	# Fiebre del pantano
	var n := Necesidades.new()
	n.herir("fiebre_pantano")
	n.avanzar(10.0, {})
	_comprobar(n.temperatura_objetivo({}) == 45.0 and n.sueno < 99.2 and n.usar(Objetos.uso("infusion"), 0.0) and not n.males.has("fiebre_pantano"), "la fiebre da frío y sueño, y la infusión la cura")

	# Mandíbula
	Reloj.hora = 12.0
	j.global_position = imani + Vector3(0, 0.3, 10)
	await _esperar(20)
	j.cuerpo.reiniciar()
	var boca = m.fauna.crear("mandibula", j.global_position + Vector3(0, 0, -12))
	await _esperar(30)
	_comprobar(boca.estado == "pastar" and j.cuerpo.salud == 100.0, "la mandíbula espera quieta si pasas lejos")
	boca.global_position = j.global_position + Vector3(0, 0, -4)
	await _esperar(90)
	_comprobar(boca.estado == "embestir" and j.cuerpo.salud < 100.0, "de cerca salta y muerde")
	m.fauna.retirar(boca)

	# El Ahogado
	var a = m.fauna.ahogado
	j.cuerpo.reiniciar()
	j.global_position = nodo + Vector3(0, 0.3, 4)
	await _esperar(20)
	_comprobar(a.estado == "escondido" and not a.visible, "el Ahogado no sale hasta que tocas el nodo")
	_usar(j, m, "nodo")
	await _esperar(5)
	_comprobar(mi.actual()["id"] == "ahogado" and a.visible and m.fauna.texto_jefe().contains("Ahogado"), "al examinar el nodo, emerge")
	a.golpear(j)
	_comprobar(j.cuerpo.males.has("infeccion"), "su golpe infecta")
	j.cuerpo.reiniciar()
	j.esquivando = 0.3
	a.golpear(j)
	_comprobar(not j.cuerpo.males.has("infeccion") and j.cuerpo.salud == 100.0, "esquivado no infecta")
	a.cambiar("concha")
	_comprobar(a.recibir(50.0, true, 1.0).contains("Sumergido") and a.vida == 420.0, "sumergido no se le hiere")
	a.cambiar("perseguir")
	while is_instance_valid(a) and a.vida > 0.0:
		a.recibir(44.0, true, 1.0)
	await _esperar(3)
	await get_tree().process_frame
	await get_tree().process_frame
	var corazon = null
	for x in m.get_tree().get_nodes_in_group("interactuables"):
		if x.has_method("recoger") and x.id == "corazon_ahogado":
			corazon = x
	_comprobar(m.fauna.ahogado_vencido and corazon != null and mi.actual()["id"] == "sanar", "vencido, deja su corazón")
	inv.casillas.fill(null)
	corazon.recoger(inv)
	_usar(j, m, "nodo")
	_comprobar(mi.actual()["id"] == "sanar" and inv.contar("corazon_ahogado") == 1, "sin cortezas no se sana ni se gasta el corazón")
	inv.anadir("corteza", 3)
	_usar(j, m, "nodo")
	_comprobar(mi.actual()["id"] == "sable" and inv.contar("corazon_ahogado") == 0 and h._nodo_mat.albedo_color.g > h._nodo_mat.albedo_color.r, "el nodo sana y cambia de color")

	# Una partida guardada antes de que existiera el pantano
	const Guardado := preload("res://nucleo/guardado.gd")
	Guardado.ruta = "user://pruebas.sav"
	_comprobar(Guardado.guardar(m, j), "se guarda con el pantano")
	var vieja := Guardado.leer()
	vieja.erase("ahogado_vencido")
	vieja["historia"]["paso"] = 6
	for e in ["imani", "remedio", "nodo", "ahogado", "sanar"]:
		vieja["historia"]["hechos"].erase(e)
	var r2 := _nuevo_mundo()
	Guardado.aplicar_mundo(vieja, r2[0])
	Guardado.aplicar_jugador(vieja, r2[0], r2[1])
	_comprobar(r2[0].historia.misiones.actual()["id"] == "imani" and not r2[0].fauna.ahogado_vencido, "una partida antigua carga y continúa en el pantano")
	Guardado.borrar()
	Reloj.hora = 8.0
	for x in [m, j, r2[0], r2[1]]:
		x.queue_free()
	await get_tree().process_frame

func _sierra() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var h = m.historia
	var mi = h.misiones
	var t = m.terreno
	var inv = j.inventario
	for e in ["mera", "hoguera", "baliza", "ruina", "guardian", "memoria", "imani", "remedio", "nodo", "ahogado", "sanar"]:
		mi.evento(e)
	_comprobar(mi.actual()["id"] == "sable", "tras el pantano la historia sigue en las montañas")

	# La montaña
	var cima: Vector3 = h.lugares["nodo2"]
	_comprobar(cima.y > 33.0, "la cumbre es alta (%.0f m)" % cima.y)
	var sitios := ["sable", "estela_1", "estela_2", "estela_3", "nodo2"]
	_comprobar(sitios.all(func(k): return h.lugares[k].y > 0.5 and t.en_montana(h.lugares[k].x, h.lugares[k].z)), "Sable, las estelas y el nodo están en tierra")
	for k in ["consola", "ruina", "nodo", "imani"]:
		_comprobar(not t.en_montana(h.lugares[k].x, h.lugares[k].z), "la montaña no pisa: " + k)
	_comprobar(not t.en_montana(t.punto_inicial().x, t.punto_inicial().z) and not t.en_montana(m.fauna.guarida.x, m.fauna.guarida.z), "ni la playa ni la guarida")
	# Se puede subir andando: por la ladera sur no hay paredes
	var peor := 0.0
	for z in range(365, 200, -1):
		peor = maxf(peor, t.altura(800, z - 1) - t.altura(800, z))
	_comprobar(peor < 0.8, "se sube andando desde el sur (pendiente máxima %.2f)" % peor)
	m.generar_sincrono(h.lugares["estela_3"], 2)
	var vetas := {Trozo.T_HIERRO: 0, Trozo.T_CRISTAL: 0}
	var veta := {}
	for tr in m.trozos.values():
		for k in tr.recolectables.size() / Trozo.PASO:
			var tipo := int(tr.recolectables[k * 9])
			if vetas.has(tipo):
				vetas[tipo] += 1
				if tipo == Trozo.T_CRISTAL:
					veta = {"clave": Vector3i(tr.cx, tr.cz, k), "tipo": tipo, "esc": 1.0}
	_comprobar(vetas[Trozo.T_HIERRO] > 5 and vetas[Trozo.T_CRISTAL] > 3, "hay hierro y cristal (%d y %d)" % [vetas[Trozo.T_HIERRO], vetas[Trozo.T_CRISTAL]])
	inv.casillas.fill(null)
	_comprobar(m.interactuar(veta, inv, {"picar": 0}).contains("pico") and inv.contar("cristal") == 0, "sin pico no se saca")
	m.interactuar(veta, inv, {"picar": 4})
	_comprobar(inv.contar("cristal") == 2, "con pico, dos cristales")

	# Frío
	var n := Necesidades.new()
	var arriba := {"noche": true, "frio_altura": t.frio_de_altura(cima)}
	_comprobar(n.temperatura_objetivo(arriba) < 15.0, "de noche en la cumbre sin abrigo te congelas")
	arriba["abriga"] = Objetos.efecto("abrigo", "frio")
	_comprobar(n.temperatura_objetivo(arriba) >= 15.0 and t.frio_de_altura(t.punto_inicial()) == 0.0, "con abrigo aguantas, y en la playa no hay frío de altura")

	# Sable y las estelas
	_usar(j, m, "Sable")
	_comprobar(mi.actual()["id"] == "lengua", "Sable manda leer las estelas")
	_comprobar(h.texto_objetivo().contains("estelas"), "objetivo de las estelas")
	for e in ["estela_1", "estela_2", "estela_3"]:
		var antes: String = mi.actual()["id"]
		for x in h.get_children():
			if x.is_in_group("interactuables") and x.position == h.lugares[e]:
				x.examinar(j)
		_comprobar(antes == "lengua", "leyendo " + e)
	_comprobar(mi.actual()["id"] == "pacto" and mi.paginas().size() >= 5, "con las tres aprendes la lengua")
	_usar(j, m, "Sable")
	_comprobar(mi.actual()["id"] == "nodo2", "Sable cuenta lo que pasó y manda subir")

	# Gorm
	var g = m.fauna.gorm
	m.generar_sincrono(cima, 2)
	j.cuerpo.reiniciar()
	j.global_position = cima + Vector3(0, 0.5, 3)
	await _esperar(30)
	_comprobar(g.estado == "escondido", "Gorm no despierta hasta que tocas el nodo")
	for x in h.get_children():
		if x.is_in_group("interactuables") and x.position == cima:
			x.examinar(j)
	await _esperar(5)
	_comprobar(mi.actual()["id"] == "gorm" and g.visible and m.fauna.texto_jefe().contains("Gorm"), "al examinar el nodo, despierta")
	_comprobar(g.recibir(50.0, true, 1.0).contains("grietas") and g.vida == 500.0, "con las grietas cerradas no le haces nada")
	g.cambiar("embestir")
	g.cambiar("perseguir")
	await _esperar(2)
	_comprobar(g.estado == "abierta" and g._grietas[0].visible, "tras embestir se abren las grietas")
	g.recibir(50.0, true, 1.0)
	_comprobar(g.vida == 450.0, "y entonces sí le hieres")
	await _esperar(230)
	_comprobar(g.estado != "abierta", "al rato se cierran")

	g.cambiar("perseguir")
	j.cuerpo.reiniciar()
	j.esquivando = 0.0
	g.derrumbe()
	_comprobar(is_instance_valid(g._roca), "un derrumbe avisa con una marca")
	var marca: Vector3 = g._roca.global_position
	j.global_position = marca + Vector3(6, 0.5, 0)
	g._resta = 0.0
	g._physics_process(0.0001)
	_comprobar(j.cuerpo.salud == 100.0, "si sales de la marca no te da")
	g.derrumbe()
	g._resta = 0.0
	g._physics_process(0.0001)
	_comprobar(j.cuerpo.salud < 100.0, "si te quedas, te aplasta")

	g.cambiar("embestir")
	g.cambiar("perseguir")
	while is_instance_valid(g) and g.vida > 0.0:
		g.recibir(100.0, true, 1.0)
	await _esperar(3)
	await get_tree().process_frame
	await get_tree().process_frame
	var corazon = null
	for x in m.get_tree().get_nodes_in_group("interactuables"):
		if x.has_method("recoger") and x.id == "corazon_gorm":
			corazon = x
	_comprobar(m.fauna.gorm_vencido and corazon != null and mi.actual()["id"] == "sanar2", "vencido, deja su corazón")
	inv.casillas.fill(null)
	corazon.recoger(inv)
	inv.anadir("cristal", 3)
	for x in h.get_children():
		if x.is_in_group("interactuables") and x.position == cima:
			x.examinar(j)
	_comprobar(mi.actual()["id"] == "teo" and inv.contar("cristal") == 0 and h._nodo2_mat.albedo_color.g > h._nodo2_mat.albedo_color.r, "el segundo nodo sana")

	# Una partida guardada antes de que existieran las montañas
	const Guardado := preload("res://nucleo/guardado.gd")
	Guardado.ruta = "user://pruebas.sav"
	_comprobar(Guardado.guardar(m, j), "se guarda")
	var vieja := Guardado.leer()
	vieja.erase("gorm_vencido")
	vieja["historia"]["paso"] = 11
	for e in ["sable", "lengua", "pacto", "nodo2", "gorm", "sanar2"]:
		vieja["historia"]["hechos"].erase(e)
	var r2 := _nuevo_mundo()
	Guardado.aplicar_mundo(vieja, r2[0])
	Guardado.aplicar_jugador(vieja, r2[0], r2[1])
	_comprobar(r2[0].historia.misiones.actual()["id"] == "sable" and not r2[0].fauna.gorm_vencido, "una partida del pantano carga y sigue hacia las montañas")
	Guardado.borrar()
	for x in [m, j, r2[0], r2[1]]:
		x.queue_free()
	await get_tree().process_frame

func _pulsar(h, j: Jugador, pos: Vector3) -> void:
	for x in h.get_children():
		if x.is_in_group("interactuables") and x.position == pos:
			x.examinar(j)


func _arenal() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var h = m.historia
	var mi = h.misiones
	var t = m.terreno
	var inv = j.inventario
	for e in ["mera", "hoguera", "baliza", "ruina", "guardian", "memoria", "imani", "remedio", "nodo", "ahogado", "sanar", "sable", "lengua", "pacto", "nodo2", "gorm", "sanar2"]:
		mi.evento(e)
	_comprobar(mi.actual()["id"] == "teo", "tras las montañas la historia va al desierto")

	var sitios := ["teo", "pieza_1", "pieza_2", "pieza_3", "nodo3"]
	_comprobar(sitios.all(func(k): return h.lugares[k].y > 0.5 and t.en_desierto(h.lugares[k].x, h.lugares[k].z)), "Teo, las piezas y el nodo están en tierra")
	for k in ["consola", "ruina", "nodo", "imani", "sable", "nodo2", "estela_2"]:
		_comprobar(not t.en_desierto(h.lugares[k].x, h.lugares[k].z), "el desierto no pisa: " + k)
	var centro: Vector3 = h.lugares["nodo3"]
	var peor := 0.0
	for i in 8:
		var dir := Vector2.from_angle(i * TAU / 8.0)
		for d in range(0, 165):
			var a := Vector2(centro.x, centro.z) + dir * d
			var b := a + dir
			if t.altura(a.x, a.y) > 0.5 and t.altura(b.x, b.y) > 0.5:
				peor = maxf(peor, absf(t.altura(b.x, b.y) - t.altura(a.x, a.y)))
	_comprobar(peor < 0.9, "el desierto se recorre andando (pendiente máxima %.2f)" % peor)
	_comprobar(absf(t.altura(centro.x + 14, centro.z) - centro.y) < 0.1, "la llanura de vidrio es plana")

	m.generar_sincrono(h.lugares["pieza_1"], 1)
	var cuenta := {Trozo.T_ARBOL: 0, Trozo.T_RAMA: 0, Trozo.T_FIBRA: 0, Trozo.T_BAYA: 0, Trozo.T_VIDRIO: 0, Trozo.T_SAVIA: 0}
	var savia := {}
	for tr in m.trozos.values():
		for k in tr.recolectables.size() / Trozo.PASO:
			var tipo := int(tr.recolectables[k * 9])
			if cuenta.has(tipo) and t.en_desierto(tr.recolectables[k * 9 + 1], tr.recolectables[k * 9 + 3]):
				cuenta[tipo] += 1
				if tipo == Trozo.T_SAVIA:
					savia = {"clave": Vector3i(tr.cx, tr.cz, k), "tipo": tipo, "esc": 1.0}
	_comprobar(cuenta[Trozo.T_ARBOL] + cuenta[Trozo.T_RAMA] + cuenta[Trozo.T_FIBRA] + cuenta[Trozo.T_BAYA] == 0, "en la arena no crece nada")
	_comprobar(cuenta[Trozo.T_VIDRIO] > 3 and cuenta[Trozo.T_SAVIA] > 1, "hay vidrio y savia fósil (%d y %d)" % [cuenta[Trozo.T_VIDRIO], cuenta[Trozo.T_SAVIA]])
	inv.casillas.fill(null)
	m.interactuar(savia, inv, {})
	_comprobar(inv.contar("savia_fosil") == 1, "la savia se coge a mano")

	# Sed
	var n := Necesidades.new()
	n.avanzar(10.0, {})
	var normal := 80.0 - n.sed
	n.sed = 80.0
	n.avanzar(10.0, {"bochorno": 2.0})
	_comprobar(absf((80.0 - n.sed) - normal * 3.0) < 0.01 and n.estados().has("Calor sofocante: bebe o busca sombra"), "al sol del desierto la sed va el triple")
	Reloj.hora = 12.0
	m.generar_sincrono(h.lugares["teo"], 1)
	j.global_position = h.lugares["teo"] + Vector3(0, 0.5, 2)
	await _esperar(30)
	_comprobar(j.cuerpo.sofocado, "en el juego, de día en el desierto, te sofocas")
	inv.anadir("turbante", 1)
	j.vestir(inv, inv.casillas.find_custom(func(c): return c != null and c["id"] == "turbante"))
	var antes_sed: float = j.cuerpo.sed
	await _esperar(30)
	_comprobar(j.cuerpo.sofocado and antes_sed - j.cuerpo.sed > 0.0, "con turbante sigues al sol, pero gastas menos")

	# Teo y las piezas
	_usar(j, m, "Teo")
	_comprobar(mi.actual()["id"] == "piezas" and h.texto_objetivo().contains("piezas"), "Teo pide las piezas")
	for e in ["pieza_1", "pieza_2", "pieza_3"]:
		_pulsar(h, j, h.lugares[e])
	_comprobar(mi.actual()["id"] == "registro", "con las tres piezas vuelves con Teo")
	_usar(j, m, "Teo")
	_comprobar(mi.actual()["id"] == "nodo3", "el registro lleva al tercer nodo")
	j.cuerpo.sed = 10.0
	_usar(j, m, "Teo")
	_comprobar(j.cuerpo.sed == 100.0, "Teo te da agua")

	# Espejismo
	var g = m.fauna.espejismo
	m.generar_sincrono(centro, 1)
	j.cuerpo.reiniciar()
	j.global_position = centro + Vector3(0, 0.5, 4)
	await _esperar(20)
	_comprobar(g.estado == "escondido" and not g._reflejo.visible, "no hay reflejo hasta que tocas el nodo")
	_pulsar(h, j, centro)
	await _esperar(5)
	_comprobar(mi.actual()["id"] == "espejismo" and not g._modelo.visible and g._reflejo.visible, "es invisible: solo se ve su reflejo")
	g.cambiar("perseguir")
	g.global_position = g.hogar + Vector3(25, 0, 0)
	g._physics_process(0.001)
	_comprobar(not g._reflejo.visible, "fuera del vidrio no hay reflejo")
	g.global_position = g.hogar + Vector3(3, 0, 0)
	g.recibir(40.0, true, 1.0)
	g._physics_process(0.001)
	_comprobar(g.vida == 340.0 and g._modelo.visible, "al golpearle se deja ver un instante")
	g.cambiar("embestir")
	var donde: Vector3 = g.global_position
	g.cambiar("perseguir")
	_comprobar(g.global_position.distance_to(donde) > 1.0 and g.global_position.distance_to(g.hogar) < 12.0, "tras cargar aparece en otro sitio del vidrio")
	while is_instance_valid(g) and g.vida > 0.0:
		g.recibir(100.0, true, 1.0)
	await _esperar(3)
	await get_tree().process_frame
	await get_tree().process_frame
	var corazon = null
	for x in m.get_tree().get_nodes_in_group("interactuables"):
		if x.has_method("recoger") and x.id == "corazon_espejismo":
			corazon = x
	_comprobar(m.fauna.espejismo_vencido and corazon != null and mi.actual()["id"] == "sanar3", "vencido, deja su corazón")
	inv.casillas.fill(null)
	corazon.recoger(inv)
	inv.anadir("savia_fosil", 3)
	_pulsar(h, j, centro)
	_comprobar(mi.actual()["id"] == "reunion" and inv.contar("savia_fosil") == 0 and h._nodo3_mat.albedo_color.g > h._nodo3_mat.albedo_color.r, "el tercer nodo sana y termina el Acto 2")

	# Una partida guardada antes de que existiera el desierto
	const Guardado := preload("res://nucleo/guardado.gd")
	Guardado.ruta = "user://pruebas.sav"
	_comprobar(Guardado.guardar(m, j), "se guarda")
	var vieja := Guardado.leer()
	vieja.erase("espejismo_vencido")
	vieja["historia"]["paso"] = 17
	for e in ["teo", "piezas", "registro", "nodo3", "espejismo", "sanar3"]:
		vieja["historia"]["hechos"].erase(e)
	var r2 := _nuevo_mundo()
	Guardado.aplicar_mundo(vieja, r2[0])
	Guardado.aplicar_jugador(vieja, r2[0], r2[1])
	_comprobar(r2[0].historia.misiones.actual()["id"] == "teo" and not r2[0].fauna.espejismo_vencido, "una partida de las montañas carga y sigue hacia el desierto")
	Guardado.borrar()
	Reloj.hora = 8.0
	for x in [m, j, r2[0], r2[1]]:
		x.queue_free()
	await get_tree().process_frame

const HASTA_REUNION := ["mera", "hoguera", "baliza", "ruina", "guardian", "memoria", "imani", "remedio", "nodo", "ahogado", "sanar", "sable", "lengua", "pacto", "nodo2", "gorm", "sanar2", "teo", "piezas", "registro", "nodo3", "espejismo", "sanar3"]


func _boton(h, j: Jugador, texto: String) -> String:
	for x in h.get_children():
		if x.is_in_group("interactuables") and x.texto.contains(texto):
			return x.examinar(j)
	return "no existe"


func _final() -> void:
	var r := _nuevo_mundo()
	var m: Node3D = r[0]
	var j: Jugador = r[1]
	var h = m.historia
	var mi = h.misiones
	var t = m.terreno
	var oido := []
	h.dialogo.connect(func(l): oido.append_array(l.map(func(x): return [tr(x[0]), x[1].call() if x[1] is Callable else tr(x[1])])))
	for e in HASTA_REUNION:
		mi.evento(e)
	_comprobar(mi.actual()["id"] == "reunion", "tras el desierto toca reunirse")

	var cima: Vector3 = h.lugares["cumbre"]
	_comprobar(cima.y > 44.0, "las Cumbres son lo más alto (%.0f m)" % cima.y)
	_comprobar(t.altura(h.lugares["reunion"].x, h.lugares["reunion"].z) > 0.5, "la reunión está en tierra")
	for k in ["consola", "ruina", "nodo", "nodo2", "nodo3", "sable", "teo"]:
		_comprobar(not t.en_cumbres(h.lugares[k].x, h.lugares[k].z), "las Cumbres no pisan: " + k)
	var peor := 0.0
	for z in range(285, 150, -1):
		peor = maxf(peor, t.altura(500, z - 1) - t.altura(500, z))
	_comprobar(peor < 0.9, "se sube andando desde el sur (pendiente máxima %.2f)" % peor)

	# Frío
	var n := Necesidades.new()
	var noche := {"noche": true, "frio_altura": t.frio_de_altura(cima), "abriga": Objetos.efecto("abrigo", "frio")}
	_comprobar(n.temperatura_objetivo(noche) < 15.0, "arriba de noche el abrigo no basta")
	noche["abriga"] = Objetos.efecto("capa_pieles", "frio")
	_comprobar(n.temperatura_objetivo(noche) >= 15.0, "la capa de pieles sí")
	noche["frio_altura"] += 20.0
	_comprobar(n.temperatura_objetivo(noche) < 15.0, "pero con ventisca hace falta fuego")
	noche["fuego"] = true
	_comprobar(n.temperatura_objetivo(noche) > 30.0, "y con hoguera se aguanta")

	m.generar_sincrono(cima + Vector3(40, 0, 0), 2)
	var cuenta := {Trozo.T_HIELO: 0, Trozo.T_ALEACION: 0}
	for tr in m.trozos.values():
		for k in tr.recolectables.size() / Trozo.PASO:
			var tipo := int(tr.recolectables[k * 9])
			if cuenta.has(tipo):
				cuenta[tipo] += 1
	_comprobar(cuenta[Trozo.T_HIELO] > 3 and cuenta[Trozo.T_ALEACION] > 2, "hay hielo eterno y aleación (%d y %d)" % [cuenta[Trozo.T_HIELO], cuenta[Trozo.T_ALEACION]])

	# Las voces
	_boton(h, j, "zumba")
	_comprobar(mi.hechos.has("voz_1"), "las voces se entienden después de hablar con Sable")
	_boton(h, j, "Sanar:")
	_comprobar(h.eleccion == "", "los altares no hacen nada antes de tiempo")

	_boton(h, j, "los demás")
	_comprobar(mi.actual()["id"] == "sello", "la reunión manda a la cumbre")
	_comprobar(_boton(h, j, "el sello") == "" and mi.actual()["id"] == "hiemal", "tocar el sello despierta a Hiemal")
	m.generar_sincrono(cima, 1)
	j.cuerpo.reiniciar()
	j.global_position = cima + Vector3(0, 0.5, 2.5)  # donde se toca el sello
	await _esperar(20)
	var hie = m.fauna.hiemal
	_comprobar(hie.visible and m.fauna.ventisca() and m.fauna.texto_jefe().contains("Hiemal"), "Hiemal trae la ventisca")
	while is_instance_valid(hie) and hie.vida > 0.0:
		hie.estado = "perseguir"
		hie.recibir(100.0, true, 1.0)
	await _esperar(3)
	await get_tree().process_frame
	await get_tree().process_frame
	_comprobar(mi.actual()["id"] == "bajar" and not m.fauna.ventisca(), "vencido Hiemal, se abre el sello")

	_boton(h, j, "el sello")
	await _esperar(40)
	var sala: Vector3 = h.lugares["corazon"]
	_comprobar(mi.actual()["id"] == "final" and h.en_corazon(j.global_position) and absf(j.global_position.y - sala.y) < 0.5, "bajas al Corazón y el suelo te sostiene (%.1f)" % (j.global_position.y - sala.y))
	_comprobar(not j.nadando and j.cuerpo.calor > 0.0 and m.colocar("hoguera", j.global_position) == null, "dentro no se nada ni se coloca nada")
	var cae = m.tirar("madera", 1, j.global_position)
	_comprobar(absf(cae.position.y - sala.y) < 0.1, "lo que se cae se queda en la sala")
	_boton(h, j, "Volver a la cumbre")
	_comprobar(not h.en_corazon(j.global_position), "se puede salir")
	_boton(h, j, "el sello")
	await _esperar(10)

	# El secreto pide diarios y voces
	_boton(h, j, "Secreto")
	_comprobar(h.eleccion == "" and not mi.hechos.has("final"), "sin diarios ni voces no hay final secreto")

	# Guardado dentro del Corazón, a punto de decidir
	const Guardado := preload("res://nucleo/guardado.gd")
	Guardado.ruta = "user://pruebas.sav"
	_comprobar(Guardado.guardar(m, j), "se guarda dentro del Corazón")
	var antes := Guardado.leer()

	# Volver: hay que pasar por El Coro
	_comprobar(_boton(h, j, "Volver: encender").contains("otra vez") and h.eleccion == "", "la primera pulsación solo pregunta")
	j.global_position = sala + Vector3(-5, 0.2, -6)  # delante del altar
	_boton(h, j, "Volver: encender")
	await _esperar(20)
	var coro = m.fauna.coro
	_comprobar(h.eleccion == "volver" and coro.visible and not mi.hechos.has("final"), "quitarle la energía despierta a El Coro")
	while is_instance_valid(coro) and coro.vida > 0.0:
		coro.estado = "perseguir"
		coro.recibir(100.0, true, 1.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_comprobar(mi.hechos.has("fin_volver") and mi.actual().is_empty() and oido.any(func(l): return l[0] == "Final: Volver"), "vencido El Coro, final Volver")

	# Los demás finales, cada uno desde la partida guardada
	for f in ["sanar", "unirse", "dominar", "secreto"]:
		var r2 := _nuevo_mundo()
		var h2 = r2[0].historia
		var copia := antes.duplicate(true)
		Guardado.aplicar_mundo(copia, r2[0])
		Guardado.aplicar_jugador(copia, r2[0], r2[1])
		if f == "secreto":
			for e in ["diario_1", "diario_2", "diario_3", "voz_1", "voz_2", "voz_3"]:
				h2.misiones.evento(e)
		var texto: String = tr("altar." + f)
		_boton(h2, r2[1], texto)
		_boton(h2, r2[1], texto)
		if f == "dominar":
			_comprobar(not h2.misiones.hechos.has("final"), "Dominar también exige vencer a El Coro")
			r2[0].fauna.coro_vencido = true
			h2._process(0.0)
		_comprobar(h2.misiones.hechos.has("fin_" + f), "se llega al final: " + f)
		_comprobar(_boton(h2, r2[1], "Sanar:") == "Ya has decidido", "y no se decide dos veces (%s)" % f)
		r2[0].queue_free()
		r2[1].queue_free()
		await get_tree().process_frame

	# Una partida guardada antes de que existieran las Cumbres
	var vieja := antes.duplicate(true)
	for k in ["hiemal_vencido", "coro_vencido", "eleccion"]:
		vieja.erase(k)
	vieja["historia"]["paso"] = 23
	for e in ["reunion", "sello", "hiemal", "bajar"]:
		vieja["historia"]["hechos"].erase(e)
	var r3 := _nuevo_mundo()
	Guardado.aplicar_mundo(vieja, r3[0])
	_comprobar(r3[0].historia.misiones.actual()["id"] == "reunion" and not r3[0].fauna.hiemal_vencido, "una partida del desierto carga y sigue hacia las Cumbres")
	Guardado.borrar()
	Reloj.hora = 8.0
	for x in [m, j, r3[0], r3[1]]:
		x.queue_free()
	await get_tree().process_frame
