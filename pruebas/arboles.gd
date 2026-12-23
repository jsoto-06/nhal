extends Node
# Comprueba los árboles, rocas y fibra de la Costa y el Bosque de Lumen: talar, picar o recoger esconde exactamente ese, y sigue escondido al volver.
# Necesita ventana (sin ella Godot no guarda lo que se dibuja): godot --path . res://pruebas/arboles.tscn

const Mundo := preload("res://mundo/mundo.gd")
const Trozo := preload("res://mundo/trozo.gd")

var _bien := true


func _ready() -> void:
	Reloj.activo = false
	var antes := Time.get_ticks_msec()
	var mundo = Mundo.new()
	add_child(mundo)
	mundo.iniciar(12345)
	print("  crear el mundo: %d ms" % (Time.get_ticks_msec() - antes))
	var inicio: Vector3 = mundo.terreno.punto_inicial()
	mundo.generar_sincrono(inicio, 3)

	for tipo in [Trozo.T_ARBOL, Trozo.T_ROCA, Trozo.T_FIBRA]:
		var nombre: String = {Trozo.T_ARBOL: "árbol", Trozo.T_ROCA: "roca", Trozo.T_FIBRA: "mata de fibra"}[tipo]
		var caso := _buscar(mundo, tipo)
		_ver("hay un %s de la Costa con aspecto nuevo" % nombre, not caso.is_empty())
		if caso.is_empty():
			continue
		var trozo: Node3D = caso[0]
		var k: int = caso[1]
		var otro: int = caso[2]
		var clasico: String = {Trozo.T_ARBOL: "tronco", Trozo.T_ROCA: "roca", Trozo.T_FIBRA: "fibra"}[tipo]
		var i1 := int(trozo.recolectables[k * Trozo.PASO + 5])
		_ver("el dibujo antiguo de ese %s no se ve" % nombre, _escondido(trozo.multis[clasico], i1))
		_ver("el dibujo nuevo sí", trozo.nuevos[k].all(func(par): return not _escondido(par[0], par[1])))
		var key := Vector3i(trozo.cx, trozo.cz, k)
		mundo._retirar(key)
		_ver("al quitarlo desaparece", trozo.nuevos[k].all(func(par): return _escondido(par[0], par[1])))
		_ver("el de al lado sigue ahí", trozo.nuevos[otro].all(func(par): return not _escondido(par[0], par[1])))
		# Como al cargar la partida: el trozo se vuelve a montar con la lista de retirados.
		var nuevo = Trozo.new()
		add_child(nuevo)
		nuevo.montar(Trozo.generar(mundo.terreno, key.x, key.y), mundo._rec, mundo.retirados, mundo.terreno)
		_ver("al volver a cargar sigue quitado", nuevo.nuevos[k].all(func(par): return _escondido(par[0], par[1])))
		nuevo.queue_free()

	_hierba_lejos_de_lo_recogible(mundo)

	# Cambiar la calidad en plena partida: baja recorta hierba, alta la devuelve. No se guarda nada.
	var elegida: int = Ajustes.calidad
	for calidad in [0, 2]:
		Ajustes.calidad = calidad
		Ajustes.aplicar()
		var hierbas: Array = []
		for t in mundo.trozos.values():
			hierbas.append_array(t.get_children().filter(func(n): return n.get_meta("clase", "") == "hierba"))
		_ver("calidad %d: la hierba se ajusta" % calidad, not hierbas.is_empty() and hierbas.all(func(n):
			return n.multimesh.visible_instance_count == (n.multimesh.instance_count / 2 if calidad == 0 else -1)))
	Ajustes.calidad = elegida
	Ajustes.aplicar()

	mundo.generar_sincrono(Vector3(inicio.x, 0, 200), 1)
	var fuera: Array = mundo.trozos.values().filter(func(t): return t.cz * Trozo.N + Trozo.N < Trozo.LUMEN_Z)
	_ver("el Bosque de Lumen también tiene los árboles nuevos", fuera.any(func(t): return not t.nuevos.is_empty()))
	var vestido = mundo._rec["vestido"]
	for grupo in [vestido._torcidos, vestido._pinos, vestido._torcidos_lumen, vestido._pinos_lumen, vestido._secos, vestido._pinos_nieve]:
		_ver("los troncos llevan corteza de verdad, de cerca y de lejos", grupo.all(func(par): return par.all(func(malla):
			var mat: ShaderMaterial = malla.surface_get_material(0)
			return mat.get_shader_parameter("textura") != null and mat.get_shader_parameter("relieve") != null \
				and malla.surface_get_arrays(0)[Mesh.ARRAY_TANGENT] != null)))
	var luces := 0
	for t in fuera:
		var verde: Dictionary = vestido.preparar(Trozo.generar(mundo.terreno, t.cx, t.cz))
		luces += verde["plantas"]["flor"].size() + verde["plantas"]["hongo"].size()
	_ver("en el bosque hay flora que brilla", luces > 0)
	var pantano: Vector3 = mundo.terreno.pantano
	mundo.generar_sincrono(Vector3(pantano.x, 0, pantano.y), 0)
	var dentro = mundo.trozos.get(Vector2i(int(pantano.x) / Trozo.N, int(pantano.y) / Trozo.N))
	_ver("el pantano tiene sus árboles retorcidos", dentro != null and dentro.nuevos.keys().any(func(k):
		var b: int = k * Trozo.PASO
		return int(dentro.recolectables[b]) == Trozo.T_ARBOL and mundo.terreno.en_pantano(dentro.recolectables[b + 1], dentro.recolectables[b + 3])))
	var montana: Vector3 = mundo.terreno.montana
	mundo.generar_sincrono(Vector3(montana.x, 0, montana.y), 2)
	var cosas := {Trozo.T_ARBOL: "pino", Trozo.T_ROCA: "peñasco", Trozo.T_CRISTAL: "cristal", Trozo.T_HIERRO: "veta de hierro"}
	for tipo in cosas:
		var caso := []
		for t in mundo.trozos.values():
			for k in t.nuevos:
				var b: int = k * Trozo.PASO
				if caso.is_empty() and int(t.recolectables[b]) == tipo and mundo.terreno.en_montana(t.recolectables[b + 1], t.recolectables[b + 3]):
					caso = [t, k]
		_ver("montaña: hay %s nuevo" % cosas[tipo], not caso.is_empty())
		if not caso.is_empty():
			var mm: MultiMesh = caso[0].nuevos[caso[1]][0][0]
			var nodo = caso[0].get_children().filter(func(n): return n is MultiMeshInstance3D and n.multimesh == mm)[0]
			_ver("montaña: el %s se ve de cerca" % cosas[tipo], nodo.visibility_range_begin == 0.0)
			mundo._retirar(Vector3i(caso[0].cx, caso[0].cz, caso[1]))
			_ver("montaña: al quitar el %s desaparece" % cosas[tipo], caso[0].nuevos[caso[1]].all(func(par): return _escondido(par[0], par[1])))
	var desierto: Vector3 = mundo.terreno.desierto
	mundo.generar_sincrono(Vector3(desierto.x, 0, desierto.y), 2)
	var arenas := {Trozo.T_ROCA: "roca erosionada", Trozo.T_VIDRIO: "vidrio", Trozo.T_SAVIA: "savia"}
	for tipo in arenas:
		var caso := []
		for t in mundo.trozos.values():
			for k in t.nuevos:
				var b: int = k * Trozo.PASO
				if caso.is_empty() and int(t.recolectables[b]) == tipo and mundo.terreno.en_desierto(t.recolectables[b + 1], t.recolectables[b + 3]) and not mundo.retirados.has(Vector3i(t.cx, t.cz, k)):
					caso = [t, k]
		_ver("desierto: hay %s con aspecto nuevo" % arenas[tipo], not caso.is_empty())
		if not caso.is_empty():
			var mm: MultiMesh = caso[0].nuevos[caso[1]][0][0]
			var nodo = caso[0].get_children().filter(func(n): return n is MultiMeshInstance3D and n.multimesh == mm)[0]
			_ver("desierto: %s se ve de cerca" % arenas[tipo], nodo.visibility_range_begin == 0.0)
			mundo._retirar(Vector3i(caso[0].cx, caso[0].cz, caso[1]))
			_ver("desierto: al quitar %s desaparece" % arenas[tipo], caso[0].nuevos[caso[1]].all(func(par): return _escondido(par[0], par[1])))
	var cumbres: Vector3 = mundo.terreno.cumbres
	mundo.generar_sincrono(Vector3(cumbres.x, 0, cumbres.y), 2)
	var hielos := {Trozo.T_ROCA: "roca nevada", Trozo.T_HIELO: "hielo", Trozo.T_ALEACION: "aleación"}
	for tipo in hielos:
		var caso := []
		for t in mundo.trozos.values():
			for k in t.nuevos:
				var b: int = k * Trozo.PASO
				if caso.is_empty() and int(t.recolectables[b]) == tipo and mundo.terreno.en_cumbres(t.recolectables[b + 1], t.recolectables[b + 3]) and not mundo.retirados.has(Vector3i(t.cx, t.cz, k)):
					caso = [t, k]
		_ver("cumbres: hay %s con aspecto nuevo" % hielos[tipo], not caso.is_empty())
		if not caso.is_empty():
			var mm: MultiMesh = caso[0].nuevos[caso[1]][0][0]
			var nodo = caso[0].get_children().filter(func(n): return n is MultiMeshInstance3D and n.multimesh == mm)[0]
			_ver("cumbres: %s se ve de cerca" % hielos[tipo], nodo.visibility_range_begin == 0.0)
			mundo._retirar(Vector3i(caso[0].cx, caso[0].cz, caso[1]))
			_ver("cumbres: al quitar %s desaparece" % hielos[tipo], caso[0].nuevos[caso[1]].all(func(par): return _escondido(par[0], par[1])))
	# Cuánto cuesta montar un trozo al caminar, con el aspecto nuevo y sin él.
	for con in [true, false]:
		var rec: Dictionary = mundo._rec.duplicate()
		if not con:
			rec.erase("vestido")
		var us := 0
		for i in 40:
			var datos: Dictionary = Trozo.generar(mundo.terreno, 6 + i % 8, 9 + i / 8)
			var t = Trozo.new()
			add_child(t)
			if con:
				datos["verde"] = mundo._rec["vestido"].preparar(datos)  # en el juego se hace en segundo plano
			var t0 := Time.get_ticks_usec()
			t.montar(datos, rec, {}, mundo.terreno)
			us += Time.get_ticks_usec() - t0
			t.free()
		print("  montar un trozo %s: %.1f ms" % ["con lo nuevo" if con else "como antes", us / 40000.0])
	print("ARBOLES: ", "todo bien" if _bien else "MAL")
	get_tree().quit(0 if _bien else 1)


func _hierba_lejos_de_lo_recogible(mundo) -> void:
	var vestido = mundo._rec["vestido"]
	var matas := 0
	var tapadas := 0
	var fuera := 0
	for trozo in mundo.trozos.values():
		var d: Dictionary = Trozo.generar(mundo.terreno, trozo.cx, trozo.cz)
		var verde: Dictionary = vestido.preparar(d)
		for i_mata in 12:
			var cuarto := i_mata % 4
			var buf: PackedFloat32Array = verde["plantas"]["mata%d#%d" % [i_mata / 4, cuarto]]
			for i in buf.size() / 12:
				matas += 1
				fuera += int((buf[i * 12 + 3] >= 0.0) != (cuarto % 2 == 1) or (buf[i * 12 + 11] >= 0.0) != (cuarto >= 2))
				var p := Vector2(buf[i * 12 + 3] + Trozo.N / 2.0 + trozo.position.x, buf[i * 12 + 11] + Trozo.N / 2.0 + trozo.position.z)
				for k in d["rec"].size() / Trozo.PASO:
					var b: int = k * Trozo.PASO
					if int(d["rec"][b]) in [Trozo.T_ARBOL, Trozo.T_ROCA]:
						continue
					if p.distance_to(Vector2(d["rec"][b + 1], d["rec"][b + 3])) < 0.85:
						tapadas += 1
	_ver("hay hierba nueva (%d matas) y ninguna encima de algo que se recoge" % matas, matas > 0 and tapadas == 0)
	_ver("cada mata va en su cuarto de trozo", fuera == 0)


# Un trozo con al menos dos de ese tipo vestidos: [trozo, número, número del vecino].
func _buscar(mundo, tipo: int) -> Array:
	for trozo in mundo.trozos.values():
		var nums: Array = trozo.nuevos.keys().filter(func(k): return int(trozo.recolectables[k * Trozo.PASO]) == tipo)
		if nums.size() >= 2:
			return [trozo, nums[0], nums[1]]
	return []


func _escondido(mm: MultiMesh, i: int) -> bool:
	return mm.get_instance_transform(i).basis.x.length() < 0.001


func _ver(que: String, ok: bool) -> void:
	_bien = _bien and ok
	print("  %s  %s" % ["bien" if ok else "MAL ", que])
