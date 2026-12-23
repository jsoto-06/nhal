extends CharacterBody3D
# El jugador: anda, corre (gasta aguante), salta, se agacha y nada. Cámara en tercera persona.

signal mensaje(texto: String)
signal abrir_cofre(cofre)
signal ha_dormido
signal abrir_piezas  # el menú de piezas
signal hace(que: String)  # lo escuchan los tutoriales
signal suena(nombre: String)  # lo escucha audio/efectos.gd

const Inventario := preload("res://sistemas/inventario.gd")
const Texto := preload("res://nucleo/texto.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const Recetas := preload("res://sistemas/recetas.gd")
const Trozo := preload("res://mundo/trozo.gd")
const Necesidades := preload("res://sistemas/necesidades.gd")
const CAIDA_DANINA := 11.0  # velocidad al tocar el suelo a partir de la cual te haces daño (unos 3,4 m de caída)
const Construccion := preload("res://sistemas/construccion.gd")
const PIEZAS := ["cimiento", "suelo", "pared", "pared_puerta", "pared_ventana", "techo", "columna", "valla",
	"pared_baja", "hastial", "tejado", "escalera", "viga", "valla_puerta", "banco", "mesa_comer", "estanteria", "farol", "maceta",
	"cofre", "mesa_trabajo", "cama", "hoguera", "pared_cristal", "luz_tejedora",
	"porton", "silla", "mesa_redonda", "barril", "caja", "comoda", "libreria", "reloj", "cuadro", "espejo", "planta", "estatua", "lampara_techo", "aplique",
	"ventanal_puerta", "barandilla", "sofa", "butaca", "mesa_centro", "aparador", "silla_comedor", "mesa_larga", "mesita", "taburete", "cama_grande", "lampara_moderna", "escritorio", "planta_grande", "chimenea", "encimera", "fregadero", "cocina", "banera", "lavabo", "pared_lisa", "alfombra", "inodoro", "nevera"]  # las nuevas, al final: la partida guarda el número de la elegida
const MATERIALES := ["madera", "piedra", "hierro", "tejedor"]
const ALCANCE_CONSTRUIR := 9.0
const HUECOS := ["cabeza", "torso", "piernas", "pies", "manos", "espalda", "accesorio"]
const CASILLAS := 32       # las 8 primeras son la barra rápida
const PESO_MAX := 60.0
const ALCANCE := 2.6       # a qué distancia se puede coger, talar o abrir algo

const VELOCIDAD_ANDAR := 4.0
const VELOCIDAD_CORRER := 7.0
const VELOCIDAD_AGACHADO := 2.0
const VELOCIDAD_NADO := 3.2
const SALTO := 6.0  # unos 1,0 m de altura
const GRAVEDAD := 18.0
const AGUANTE_MAX := 100.0
const COSTE_SALTO := 10.0
const GASTO_CORRER := 15.0
const Ropa := preload("res://arte/ropa.gd")
const Avatar := preload("res://entidades/avatar.gd")
const Herramientas := preload("res://arte/herramientas.gd")
const RADIO := 0.4
const Picar := preload("res://sistemas/picar.gd")
const VELOCIDAD_VUELO := 12.0
const VELOCIDAD_VUELO_RAPIDO := 35.0
const TECHO := 150.0  # más arriba está dibujada la cueva del final
const LIMITE := 12.0  # no se puede salir del mundo: a esta distancia del borde hay una pared invisible

var mundo: Node3D
var invitado := false      # en la partida de otro: quien decide lo del mundo es el anfitrión
var cofre_abierto = null   # el cofre (o las alforjas) que estás mirando
var leyendo := false       # en red el diálogo no detiene el juego
var cuerpo := Necesidades.new()
var cama: Node3D           # donde despiertas si mueres (si no, junto a la cápsula)
var mojado := 0.0          # segundos que te quedan empapado
var texto_muerte := ""
var aviso_muerte := 0.0    # segundos que se sigue enseñando la pantalla de muerte
var bloqueando := false
var volando := false       # solo en modo dios
var arma_dios := ""         # con Superdios, "pico" o "hacha" si llevas esa en llamas (el martillo es "construir")
var _toque_salto := -1.0   # cuándo se pulsó Saltar por última vez, para notar la pulsación doble
var _nivel := 0.0          # la altura a la que estás allanando con el pico
var _nivel_t := -100.0
var _nivel_sitio := Vector3.ZERO
var _aro: MeshInstance3D   # enseña dónde picará y a qué altura
var esquivando := 0.0      # segundos de esquiva que quedan (no te pueden dar)
var _dir_esquiva := Vector3.ZERO
var _espera_ataque := 0.0
var _ataque_fuerte := 0.0  # el golpe fuerte tarda un momento en caer
var _carga := 0.0          # los kilos de más que ya cuenta el peso máximo
var ambiente := {}         # lo último que notó el cuerpo: noche, lluvia, ropa... (lo enseña el vestidor)
var _plazo_insectos := 20.0
var aguante := AGUANTE_MAX
var cansado := false      # agotado del todo: no puede correr hasta recuperar un cuarto
var agachado := false
var nadando := false
var camara: Camera3D
var inventario := Inventario.new(CASILLAS, PESO_MAX)
var equipo := Inventario.new(HUECOS.size())  # lo que llevas puesto, una casilla por hueco; no pesa
var seleccion := 0         # casilla de la barra rápida en la mano
var objetivo := {}         # lo que tienes delante y se puede usar
var conocidas := {}        # recetas descubiertas: id -> true
var construir := false     # modo construir: hace falta un martillo en la mano
var pieza_actual := 0
var _mirando := ""         # lo que ya hay puesto donde miras
var giro_pieza := -1       # -1: la pared mira hacia donde mejor encaja; de 0 a 3, como la has girado tú
var material_actual := "madera"
var candidato := {}        # el sitio donde iría la pieza (lo que enseña el fantasma)
var ui_abierta := false    # con la mochila o un cofre abiertos no te mueves ni miras

# Para las pruebas automáticas: sustituyen al teclado.
var usar_entrada_forzada := false
var entrada_forzada := Vector2.ZERO
var correr_forzado := false
var subir_forzado := 0.0

var _pausa_recarga := 0.0
var _eje: Node3D
var _brazo: SpringArm3D
var _modelo: Node3D
var _forma: CapsuleShape3D
var _choque: CollisionShape3D
var _quiere_saltar := false
var _recarga := 0.0
var _golpe := 0.0
var _plazo_objetivo := 0.0


func _ready() -> void:
	Ajustes.mando.jugador = self
	floor_max_angle = deg_to_rad(42.0)  # más empinado que esto, resbala
	floor_snap_length = 0.5
	equipo.huecos = HUECOS
	equipo.cambiado.connect(func(): inventario.cambiado.emit())  # un solo aviso para el panel, la red y las recetas
	inventario.cambiado.connect(descubrir)
	_forma = CapsuleShape3D.new()
	_forma.radius = RADIO
	_forma.height = 1.8
	_choque = CollisionShape3D.new()
	_choque.shape = _forma
	_choque.position.y = 0.9
	add_child(_choque)

	_modelo = Avatar.crear_modelo(Color("3f8f86"))
	add_child(_modelo)

	_eje = Node3D.new()
	_eje.position.y = 1.5
	add_child(_eje)
	_brazo = SpringArm3D.new()
	_brazo.spring_length = 4.5
	_brazo.margin = 0.2
	_brazo.rotation.x = -0.35
	_brazo.add_excluded_object(get_rid())
	_eje.add_child(_brazo)
	camara = Camera3D.new()
	camara.far = 600.0
	camara.fov = 70.0
	camara.current = true
	_brazo.add_child(camara)


func mirada() -> Vector2:
	return Vector2(_eje.rotation.y, _brazo.rotation.x)


# Hacia dónde apunta tu cuerpo (para que los demás te vean girar).
func rumbo() -> float:
	return _modelo.rotation.y


func mirar(yaw: float, pitch: float) -> void:
	_eje.rotation.y = yaw
	_brazo.rotation.x = clampf(pitch, -1.3, 0.3)


func _unhandled_input(evento: InputEvent) -> void:
	if get_tree().paused:
		return
	var clic := evento as InputEventMouseButton
	var raton := evento as InputEventMouseMotion
	if ui_abierta:
		return
	var pulsada := evento as InputEventKey
	if invitado and pulsada and (Ajustes.es(pulsada, "lanzar")):
		return  # de visita no hay lanzas arrojadas
	if en_mano() in ["pico_llamas", "hacha_llamas"] and clic and clic.pressed and clic.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		golpe_de_dios()
		return
	if construir and clic and clic.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		match clic.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_pasar_pieza(-1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_pasar_pieza(1)
			MOUSE_BUTTON_LEFT:
				if construye_gratis():
					romper()
				else:
					construir_colocar()
			MOUSE_BUTTON_RIGHT:
				if construye_gratis():
					construir_colocar()
				else:
					construir_demoler()
		return
	if clic and clic.pressed and clic.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		arma_dios = ""
		seleccion = posmod(seleccion + (-1 if clic.button_index == MOUSE_BUTTON_WHEEL_UP else 1), 8)
		inventario.cambiado.emit()
	elif clic and clic.pressed and clic.button_index == MOUSE_BUTTON_RIGHT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if Objetos.es_arma(_id_en_mano()):
			atacar(true)
		else:
			usar_objeto()
	elif clic and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		atacar(false)
	elif clic and clic.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif raton and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var f := Ajustes.factor_raton()
		_eje.rotation.y -= raton.relative.x * f
		_brazo.rotation.x = clampf(_brazo.rotation.x - raton.relative.y * f, -1.3, 0.3)
	elif evento is InputEventKey and evento.pressed and not evento.echo:
		if Ajustes.es(evento, "saltar"):
			_quiere_saltar = true
			_pulsar_salto()
		elif Ajustes.es(evento, "esquivar"):
			esquivar()
		elif Ajustes.es(evento, "lanzar"):
			lanzar()
		elif Ajustes.es(evento, "troton"):
			mandar()
		elif Ajustes.es(evento, "colocar"):
			colocar()
		elif Ajustes.es(evento, "construir"):
			alternar_construir()
			if construir:
				abrir_piezas.emit()
			get_viewport().set_input_as_handled()
		elif construir and Ajustes.es(evento, "piezas"):
			abrir_piezas.emit()
			get_viewport().set_input_as_handled()
		elif construir and Ajustes.es(evento, "girar"):
			girar_pieza()
		elif construir and Ajustes.es(evento, "cambiar"):
			construir_cambiar()
		elif construir and Ajustes.es(evento, "material"):
			material_actual = MATERIALES[(MATERIALES.find(material_actual) + 1) % MATERIALES.size()]
		elif construir and Ajustes.es(evento, "mejorar"):
			construir_mejorar()
		elif construir and Ajustes.es(evento, "reparar"):
			construir_reparar()
		else:
			for i in 8:
				if Ajustes.es(evento, "barra_%d" % (i + 1)):
					if martillo_llamas():  # elegir algo de la barra guarda el martillo
						alternar_construir()
					arma_dios = ""
					seleccion = i
					inventario.cambiado.emit()


# Gasto y recuperación del aguante. Aparte del movimiento para poder probarlo solo.
func actualizar_aguante(delta: float, corriendo: bool) -> void:
	if corriendo:
		aguante = maxf(0.0, aguante - GASTO_CORRER * delta)
		_pausa_recarga = 1.0
		if aguante <= 0.0:
			cansado = true
	else:
		_pausa_recarga -= delta
		if _pausa_recarga <= 0.0:
			aguante = minf(AGUANTE_MAX, aguante + 10.0 * (1.0 + ropa("aguante") / 100.0) * delta)
		if cansado and aguante >= 25.0:
			cansado = false
	aguante = minf(aguante, cuerpo.aguante_max())


func _physics_process(delta: float) -> void:
	if mundo == null:
		return
	# Si el suelo de aquí todavía no se ha cargado, esperamos en el aire en vez de caernos.
	if not mundo.tiene_suelo(global_position):
		velocity = Vector3.ZERO
		return

	var entrada := Vector2.ZERO
	var quiere_correr := false
	if usar_entrada_forzada:
		entrada = entrada_forzada
		quiere_correr = correr_forzado
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		entrada = Ajustes.direccion()
		quiere_correr = Ajustes.pulsada("correr")
		agachado = Ajustes.pulsada("agacharse")
	if usar_entrada_forzada:
		agachado = false
	_recarga -= delta
	_golpe = maxf(0.0, _golpe - delta)
	Herramientas.poner(_modelo, en_mano())
	Herramientas.mover(_modelo, _golpe / 0.2)
	if construir:
		if not tiene_martillo():
			construir = false
			mundo.edificio.ocultar_fantasma()
			mundo.edificio.quitar_avisos()
		elif not usar_entrada_forzada:
			actualizar_fantasma(_punto_apuntado())
	_plazo_objetivo -= delta
	if _plazo_objetivo <= 0.0:
		objetivo = buscar_objetivo()
		_plazo_objetivo = 0.1
	if not ui_abierta and not leyendo and not usar_entrada_forzada and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and Ajustes.pulsada("interactuar") and _recarga <= 0.0:
		interactuar()
	_supervivencia(delta)
	_combate(delta)
	var salta := _quiere_saltar
	_quiere_saltar = false
	_forma.height = 1.2 if agachado else 1.8
	_choque.position.y = _forma.height / 2.0
	_modelo.agachado = agachado
	_eje.position.y = lerpf(_eje.position.y, 1.1 if agachado else 1.5, delta * 10.0)

	var suelo: float = mundo.terreno.altura(global_position.x, global_position.z)
	var profundidad := -suelo
	nadando = profundidad > 1.2
	var dir := Vector3(entrada.x, 0.0, entrada.y).rotated(Vector3.UP, _eje.rotation.y).normalized() if entrada.length() > 0.1 else Vector3.ZERO
	_mover_aro()
	if volando and construye_gratis():
		_volar(dir, quiere_correr, delta)
		return
	volando = false
	var corre := quiere_correr and dir != Vector3.ZERO and not agachado and not nadando and not cansado and aguante > 0.0
	var velocidad := VELOCIDAD_NADO if nadando else (VELOCIDAD_AGACHADO if agachado else (VELOCIDAD_CORRER if corre else VELOCIDAD_ANDAR))
	if not nadando and profundidad > 0.3:
		velocidad *= 0.75  # vadeando
	velocidad *= cuerpo.factor_velocidad()
	actualizar_aguante(delta, corre)
	if bloqueando:
		velocidad *= 0.5

	var aceleracion := 30.0 if is_on_floor() or nadando else 8.0
	velocity.x = move_toward(velocity.x, dir.x * velocidad, aceleracion * delta)
	velocity.z = move_toward(velocity.z, dir.z * velocidad, aceleracion * delta)
	if esquivando > 0.0:
		velocity.x = _dir_esquiva.x * 10.0
		velocity.z = _dir_esquiva.z * 10.0
	if nadando:
		velocity.y = clampf((-0.9 - global_position.y) * 4.0, -3.0, 3.0)  # flota con la cabeza fuera
	elif is_on_floor():
		velocity.y = -1.0
		if salta and not agachado and aguante >= COSTE_SALTO and not cuerpo.males.has("fractura"):
			velocity.y = SALTO
			aguante -= COSTE_SALTO
			_pausa_recarga = 1.0
	else:
		velocity.y -= GRAVEDAD * delta
	if is_on_floor() and not nadando:
		_subir_escalon(delta)
	var en_aire := not is_on_floor()
	_modelo.nadando = nadando
	_modelo.en_aire = en_aire and not nadando and absf(velocity.y) > 2.0
	var caida := -velocity.y
	move_and_slide()
	if en_aire and is_on_floor() and not nadando:
		aterrizar(caida)

	# Los troncos y las rocas no se atraviesan; el borde del mundo tampoco.
	global_position += mundo.empujar_fuera(global_position, RADIO)
	global_position.x = clampf(global_position.x, LIMITE, mundo.terreno.LADO - LIMITE)
	global_position.z = clampf(global_position.z, LIMITE, mundo.terreno.LADO - LIMITE)
	var piso: float = mundo.terreno.altura(global_position.x, global_position.z)
	if global_position.y < piso - 3.0:  # por si el motor de choques se equivoca alguna vez
		global_position.y = maxf(piso, -0.9) + 0.5

	if dir != Vector3.ZERO:
		_modelo.rotation.y = lerp_angle(_modelo.rotation.y, atan2(-dir.x, -dir.z), delta * 12.0)


# --- Volar (solo en modo dios) ---

# Dos toques seguidos a Saltar: echa a volar o deja de hacerlo.
func _pulsar_salto() -> void:
	var ahora := Time.get_ticks_msec() / 1000.0
	if construye_gratis() and ahora - _toque_salto < 0.35:
		volando = not volando
		_quiere_saltar = false
		_toque_salto = -1.0
		mensaje.emit(Texto.de("aviso.vuelas" if volando else "aviso.no_vuelas"))
	else:
		_toque_salto = ahora


func _volar(dir: Vector3, rapido: bool, delta: float) -> void:
	var sube := subir_forzado
	if not usar_entrada_forzada and not ui_abierta and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		sube = float(Ajustes.pulsada("saltar")) - float(Ajustes.pulsada("agacharse"))
	agachado = false
	nadando = false
	var v := (dir + Vector3.UP * sube) * (VELOCIDAD_VUELO_RAPIDO if rapido else VELOCIDAD_VUELO)
	velocity = velocity.lerp(v, minf(1.0, delta * 6.0))
	_modelo.agachado = false
	_modelo.nadando = dir != Vector3.ZERO  # tumbado, como al nadar
	_modelo.en_aire = dir == Vector3.ZERO
	move_and_slide()
	global_position.x = clampf(global_position.x, LIMITE, mundo.terreno.LADO - LIMITE)
	global_position.z = clampf(global_position.z, LIMITE, mundo.terreno.LADO - LIMITE)
	if not mundo.historia.en_corazon(global_position):
		global_position.y = clampf(global_position.y, maxf(mundo.terreno.altura(global_position.x, global_position.z), 0.0), TECHO)
	if dir != Vector3.ZERO:
		_modelo.rotation.y = lerp_angle(_modelo.rotation.y, atan2(-dir.x, -dir.z), delta * 12.0)


# --- Picar el terreno ---

# Con el pico en la mano y nada delante. La altura es la que pisabas al empezar, y se mantiene mientras sigas:
# así, aunque avances por una cuesta, todo queda al mismo nivel.
func _nivel_de_picar() -> float:
	var ahora := Time.get_ticks_msec() / 1000.0
	if ahora - _nivel_t > 10.0 or global_position.distance_to(_nivel_sitio) > 18.0:
		return mundo.terreno.altura(global_position.x, global_position.z)
	return _nivel


func _punto_de_picar() -> Vector3:
	return global_position + _frente() * (4.5 if construye_gratis() else 2.0)


func puede_picar_suelo() -> bool:
	return herramienta()["picar"] >= 2 and not construir and not nadando and not mundo.historia.en_corazon(global_position)


func picar_suelo() -> void:
	var punto := _punto_de_picar()
	if not mundo.tiene_suelo(punto):
		return
	_nivel = _nivel_de_picar()
	_nivel_t = Time.get_ticks_msec() / 1000.0
	_nivel_sitio = global_position
	_sonar("picar")
	if invitado:
		if mundo.remoto.pedir("picar_suelo", [punto, _nivel]) and randf() < 0.25:
			_desgastar("")
		return
	var msg := Picar.golpear(mundo, punto, _nivel, construye_gratis())
	if msg == "" and not construye_gratis() and randf() < 0.25:  # la tierra gasta el pico menos que la roca
		msg = _desgastar("")
	if msg != "":
		mensaje.emit(msg)


func _mover_aro() -> void:
	var se_ve: bool = puede_picar_suelo() and objetivo.is_empty() and not ui_abierta
	if _aro == null:
		if not se_ve:
			return
		_aro = MeshInstance3D.new()
		var anillo := TorusMesh.new()
		anillo.inner_radius = 0.96
		anillo.outer_radius = 1.0
		anillo.rings = 40
		anillo.ring_segments = 4
		_aro.mesh = anillo
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.85, 0.4, 0.55)
		mat.no_depth_test = true  # se ve aunque la altura a la que va a quedar esté dentro del cerro
		_aro.material_override = mat
		_aro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aro.top_level = true
		add_child(_aro)
		mensaje.emit(Texto.de("picar.ayuda"))
	_aro.visible = se_ve
	if se_ve:
		var p := _punto_de_picar()
		_aro.global_position = Vector3(p.x, maxf(_nivel_de_picar(), 0.4) + 0.06, p.z)
		_aro.scale = Vector3.ONE * (Picar.RADIO_DIOS if construye_gratis() else Picar.RADIO)


# --- Recoger, talar, picar, abrir y tirar ---

func herramienta() -> Dictionary:
	if en_mano() in ["pico_llamas", "hacha_llamas"]:
		return {"talar": 99 * int(arma_dios == "hacha"), "picar": 99 * int(arma_dios == "pico")}
	var c = inventario.casillas[seleccion]
	return Objetos.herramienta("" if c == null else c["id"])


func buscar_objetivo() -> Dictionary:
	var dir := Vector3(0, 0, -1).rotated(Vector3.UP, _eje.rotation.y)
	return mundo.buscar(global_position, dir, ALCANCE)


# Lo que hace la tecla E sobre lo que tienes delante. Devuelve el mensaje que se enseña ("" si ninguno).
func interactuar() -> String:
	objetivo = buscar_objetivo()
	if objetivo.is_empty():
		return ""
	if invitado and objetivo["clase"] == "animal":
		_recarga = 0.6
		mundo.remoto.pedir("tratar", [objetivo["nodo"].get_meta("red", 0)])
		return ""
	var msg := ""
	match objetivo["clase"]:
		"recolectable":
			var herr := {"talar": 99, "picar": 99} if inventario.infinito else herramienta()  # con Superdios todo sale a la primera
			var tipo: int = objetivo["tipo"]
			msg = mundo.interactuar(objetivo, inventario, herr)
			if (tipo == Trozo.T_ARBOL and herr["talar"] >= 2) or ((tipo == Trozo.T_ROCA or tipo == Trozo.T_HIERRO or tipo == Trozo.T_CRISTAL or tipo == Trozo.T_HIELO or tipo == Trozo.T_ALEACION) and herr["picar"] >= 2):
				msg = _desgastar(msg)
			elif tipo == Trozo.T_ARBOL and inventario.casillas[seleccion] == null and randf() < 0.03 and cuerpo.herir("corte"):
				msg = Texto.de("aviso.corte_arbol")
			if tipo == Trozo.T_ARBOL:
				suena.emit("talar")
			elif tipo in [Trozo.T_ROCA, Trozo.T_HIERRO, Trozo.T_CRISTAL, Trozo.T_HIELO, Trozo.T_ALEACION]:
				suena.emit("picar")
			elif invitado or msg.begins_with("+"):
				suena.emit("recoger")
			_recarga = 0.45
			_golpe = 0.2
			_modelo.golpear()
		"suelto":
			suena.emit("recoger")
			if invitado:
				mundo.remoto.pedir("coger", [objetivo["nodo"].get_meta("red")])
			else:
				msg = objetivo["nodo"].recoger(inventario)
			_recarga = 0.3
		"cofre":
			if invitado:
				mundo.remoto.pedir("abrir", [objetivo["nodo"].get_meta("red", -1)])
			elif objetivo["nodo"].has_meta("usa"):
				msg = Texto.de("aviso.en_uso")
			else:
				abrir_cofre.emit(objetivo["nodo"])
			_recarga = 0.5
		"puerta":
			if invitado:
				mundo.remoto.pedir("puerta", [mundo.edificio.nodos.find_key(objetivo["nodo"].get_parent())])
			else:
				msg = objetivo["nodo"].usar()
				suena.emit("puerta_abre" if objetivo["nodo"].abierta else "puerta_cierra")
			_recarga = 0.4
		"cama":
			msg = objetivo["nodo"].acostarse(self)
			_recarga = 1.0
		"historia":
			if invitado:
				mundo.remoto.pedir("examinar", [objetivo["nodo"].get_index()])
			else:
				msg = objetivo["nodo"].examinar(self)
			var aviso: String = objetivo["nodo"].rotulo
			if "MERA" in aviso:
				suena.emit("mera")
			elif not "Hablar" in aviso and not "diario" in aviso:
				suena.emit("reliquia")
			_recarga = 0.6
		"animal":
			msg = objetivo["nodo"].tratar(self)
			_recarga = 0.6
		"agua":
			msg = beber_o_llenar(randf())
			_recarga = 1.0
	if msg != "":
		mensaje.emit(msg)
	_plazo_objetivo = 0.0
	return msg


# Tira al suelo el montón de una casilla.
func tirar(casilla: int) -> void:
	var c := inventario.sacar_casilla(casilla)
	if c.is_empty():
		return
	var delante := Vector3(0, 0, -1).rotated(Vector3.UP, _eje.rotation.y) * 1.3
	mundo.tirar(c["id"], c["n"], global_position + delante, c.get("d", -1))
	mensaje.emit(Texto.de("aviso.tiras", {"n": c["n"], "que": Objetos.nombre(c["id"])}))


# Cada golpe útil gasta un punto de la herramienta que llevas; al llegar a cero se rompe.
func _desgastar(msg: String) -> String:
	var c = inventario.casillas[seleccion]
	if inventario.infinito or c == null or Objetos.durabilidad(c["id"]) == 0:
		return msg
	c["d"] -= 1
	if c["d"] <= 0:
		inventario.casillas[seleccion] = null
		msg = Texto.de("aviso.se_rompe", Objetos.nombre(c["id"]))
	inventario.cambiado.emit()
	return msg


func puestas() -> Array:
	return equipo.casillas.filter(func(c): return c != null).map(func(c): return c["id"])


func tintes() -> Array:
	return equipo.casillas.filter(func(c): return c != null).map(Objetos.tinte)


# Tiñe la prenda que llevas en ese hueco. Devuelve "" si se ha teñido; si no, por qué no.
func tenir(h: int, tinte: int) -> String:
	var c = equipo.casillas[h]
	if c == null or not Ropa.tenible(c["id"]):
		return Texto.de("ropa.no_tenible")
	if Objetos.tinte(c) == tinte:
		return Texto.de("ropa.ya_ese_color")
	var t: Array = Objetos.TINTES[tinte]
	if tinte > 0 and not inventario.quitar(t[2], t[3]):
		return Texto.de("ropa.falta_tinte", {"n": t[3] - inventario.contar(t[2]), "de": Objetos.en_frase(t[2])})
	c["d"] = tinte
	if tinte == 0:
		c.erase("d")
	suena.emit("fabricar")
	equipo.cambiado.emit()
	return ""


# Lo que suma toda la ropa puesta en eso (ver Objetos.EFECTOS).
func ropa(que: String) -> float:
	return Objetos.sumar(puestas(), que)


# Se pone la prenda de esa casilla (de la mochila o de un cofre); si ya llevaba otra ahí, se cambian.
func vestir(de: Inventario, i: int) -> bool:
	var c = de.casillas[i]
	var h := -1 if c == null else HUECOS.find(Objetos.hueco(c["id"]))
	if h < 0 or not Inventario.mover(de, i, equipo, h):
		return false
	mensaje.emit(Texto.de("aviso.te_pones", Objetos.nombre(c["id"])))
	return true


func desvestir(h: int) -> bool:
	var c = equipo.casillas[h]
	var libre := inventario.casillas.find(null)
	if c == null:
		return false
	if libre < 0 or not Inventario.mover(equipo, h, inventario, libre):
		mensaje.emit(Texto.de("aviso.no_cabe_mochila"))
		return false
	mensaje.emit(Texto.de("aviso.te_quitas", Objetos.nombre(c["id"])))
	return true


# Las partidas de antes de la ropa: lo que llevabas en la mochila te servía sin más, así que se te pone.
func ponerse_lo_que_lleve() -> void:
	for i in inventario.casillas.size():
		var c = inventario.casillas[i]
		var h := -1 if c == null else HUECOS.find(Objetos.hueco(c["id"]))
		if h >= 0 and equipo.casillas[h] == null:
			Inventario.mover(inventario, i, equipo, h)


# Apunta las recetas nuevas que se desbloquean por llevar ciertos objetos encima.
func descubrir() -> void:
	_modelo.vestir(puestas(), tintes())
	inventario.peso_max += ropa("carga") - _carga  # la mochila de cuero deja cargar 20 kg más
	_carga = ropa("carga")
	if inventario.infinito:  # con Superdios hay de todo, pero eso no es haberlo descubierto
		return
	var nuevas := Recetas.nuevas(conocidas, inventario)
	for id in nuevas:
		conocidas[id] = true
		mensaje.emit(Texto.de("aviso.receta_nueva", Objetos.nombre(id)))
	if nuevas.size() > 2:  # el aviso solo enseña lo último
		mensaje.emit(Texto.varios("aviso.recetas_nuevas", nuevas.size()))
	for tipo in Construccion.nuevas(conocidas, inventario):
		conocidas["pieza:" + tipo] = true
		mensaje.emit(Texto.de("aviso.pieza_nueva", Construccion.nombre(tipo)))


func estaciones_cerca() -> Array:
	return mundo.estaciones_cerca(global_position)


func fabricar(receta: String) -> bool:
	var r := Recetas.fabricar(receta, inventario, estaciones_cerca())
	mensaje.emit(r["texto"])
	if r["ok"]:
		suena.emit("fabricar")
		hace.emit("fabricar")
	return r["ok"]


# F: coloca en el suelo, delante de ti, el objeto que llevas en la mano (hoguera, mesa, cofre).
func colocar() -> bool:
	var c = inventario.casillas[seleccion]
	if c == null or Objetos.colocable(c["id"]) == "":
		return false
	var delante := Vector3(0, 0, -1).rotated(Vector3.UP, _eje.rotation.y) * 2.0
	return _dejar(c["id"], global_position + delante, _eje.rotation.y)


func _dejar(id: String, donde: Vector3, giro: float, regalado := false) -> bool:
	if invitado:
		return mundo.remoto.pedir("colocar", [id, donde, giro])
	var nodo: Node3D = mundo.colocar(Objetos.colocable(id), donde)
	if nodo == null:
		mensaje.emit(Texto.de("obra.aqui_no"))
		return false
	nodo.rotation.y = giro
	if Objetos.colocable(id) == "hoguera":
		mundo.historia.registrar("hoguera")
	if not regalado:
		inventario.quitar(id, 1)
	suena.emit("construir")
	mensaje.emit(Texto.de("aviso.colocas", Objetos.nombre(id)))
	return true


# --- Combate ---

func _id_en_mano() -> String:
	var c = inventario.casillas[seleccion]
	return "" if c == null else c["id"]


# Lo que se te ve en la mano.
func en_mano() -> String:
	if construye_gratis() and (construir or arma_dios != ""):
		return ("martillo" if construir else arma_dios) + "_llamas"
	return _id_en_mano()


func lleva(id: String) -> bool:
	return inventario.infinito or _id_en_mano() == id


func _frente() -> Vector3:
	return Vector3(0, 0, -1).rotated(Vector3.UP, _eje.rotation.y)


func _gastar_aguante(n: float) -> bool:
	if aguante < n:
		mensaje.emit(Texto.de("aviso.sin_aguante"))
		return false
	aguante -= n
	_pausa_recarga = 1.0
	return true


# Golpe ligero (rápido y barato) o fuerte (doble de daño, tarda más y rompe caparazones).
func atacar(fuerte: bool) -> bool:
	if _espera_ataque > 0.0 or bloqueando or nadando or not _gastar_aguante(22.0 if fuerte else 8.0):
		return false
	_espera_ataque = 1.2 if fuerte else 0.55
	suena.emit("atacar")
	_golpe = 0.2  # se ve el golpe
	_modelo.golpear()
	_golpe = 0.2
	_modelo.rotation.y = _eje.rotation.y
	if fuerte:
		_ataque_fuerte = 0.4
	else:
		_golpear(false)
	return true


func _golpear(fuerte: bool) -> void:
	var arma := Objetos.arma(_id_en_mano())
	var mejor = null
	var mejor_d: float = arma["alcance"]
	for a in mundo.fauna.animales:
		if not a.visible or a.domado:
			continue
		var v: Vector3 = a.global_position - global_position
		var d: float = Vector2(v.x, v.z).length() - a.info["radio"]
		if d < mejor_d and absf(v.y) < 2.5 and (d < 0.3 or _frente().dot(Vector3(v.x, 0, v.z).normalized()) > 0.5):
			mejor = a
			mejor_d = d
	if mejor == null:
		if not fuerte and puede_picar_suelo():
			picar_suelo()
		return
	suena.emit("golpe")
	var msg := ""
	if invitado:  # quien decide el daño es el anfitrión
		mejor._rojo = 0.15
		mundo.remoto.pedir("golpear", [mejor.get_meta("red", 0), fuerte, _id_en_mano()])
		msg = Texto.de("aviso.golpeas", mejor.nombre())
	else:
		msg = mejor.recibir(arma["dano"] * (2.0 if fuerte else 1.0), fuerte, arma.get("romper", 1.0))
	if msg != "":
		mensaje.emit(_desgastar(msg))


func descansar_entrada() -> void:
	_recarga = 0.5
	_quiere_saltar = false


func _combate(delta: float) -> void:
	_espera_ataque -= delta
	esquivando = maxf(0.0, esquivando - delta)
	if _ataque_fuerte > 0.0:
		_ataque_fuerte -= delta
		if _ataque_fuerte <= 0.0:
			_golpear(true)
	if not usar_entrada_forzada:
		bloqueando = not ui_abierta and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Ajustes.pulsada("bloquear")


# Un salto rápido hacia donde andes (o hacia atrás), durante el que no te pueden dar.
func esquivar() -> bool:
	if esquivando > 0.0 or nadando or cuerpo.males.has("fractura") or not _gastar_aguante(20.0):
		return false
	var v := Vector3(velocity.x, 0, velocity.z)
	_dir_esquiva = v.normalized() if v.length() > 0.5 else -_frente()
	esquivando = 0.3
	return true


func recibir_golpe(dano: float, desde: Vector3, quien: String, mal := "") -> void:
	if get_tree().paused:  # con invitados el mundo sigue mientras el anfitrión está en el menú
		return
	if esquivando > 0.0:
		mensaje.emit(Texto.de("aviso.esquivado"))
		return
	var llega := 1.0 - ropa("golpes") / 100.0  # lo que la ropa no para: ni del golpe ni de que te corte
	dano *= llega
	var hacia := Vector3(desde.x - global_position.x, 0, desde.z - global_position.z).normalized()
	if bloqueando and _frente().dot(hacia) > 0.3 and aguante >= 15.0:
		aguante -= 15.0
		_pausa_recarga = 1.0
		cuerpo.danar(dano * 0.25, quien)
		mensaje.emit(Texto.de("aviso.bloqueas"))
		_contagiar(mal)
		return
	suena.emit("herida")
	cuerpo.danar(dano, quien)
	if randf() < 0.35 * llega and cuerpo.herir("corte"):
		mensaje.emit(Texto.de("aviso.herida"))
	_contagiar(mal)


func _contagiar(mal: String) -> void:  # esquivar libra de ello; bloquear, no
	if mal != "" and cuerpo.herir(mal):
		mensaje.emit(Texto.de("aviso.infecta"))


# G: arroja la lanza que llevas en la mano, hacia donde mira la cámara. Luego hay que recogerla.
func lanzar() -> bool:
	var c = inventario.casillas[seleccion]
	if c == null or not c["id"].begins_with("lanza") or _espera_ataque > 0.0 or not _gastar_aguante(18.0):
		return false
	_espera_ataque = 0.8
	var dir := -camara.global_transform.basis.z
	dir.y += 0.22  # la cámara mira un poco hacia abajo
	if not inventario.infinito:
		inventario.sacar_casilla(seleccion)
	mundo.fauna.lanzar(global_position + Vector3.UP * 1.5 + _frente() * 0.6, dir.normalized() * 22.0, c["id"], c["d"] - 1, Objetos.arma(c["id"])["dano"] * 1.5)
	return true


# Tu número en la partida: el mismo que llevan apuntado tus animales ("dueno").
func quien_soy() -> int:
	return multiplayer.get_unique_id() if invitado else 1


# T: tu animal domado más cercano pasa de seguirte a esperar, y al revés.
func mandar() -> void:
	var yo := quien_soy()
	var mejor = null
	var mejor_d := 20.0
	for a in mundo.fauna.animales:
		if a.domado and a.dueno == yo and a.global_position.distance_to(global_position) < mejor_d:
			mejor = a
			mejor_d = a.global_position.distance_to(global_position)
	if mejor == null:
		return
	if invitado:
		mundo.remoto.pedir("mandar", [mejor.get_meta("red", 0)])
		return
	mejor.ordenar(not mejor.sigue)
	mensaje.emit(Texto.de("aviso.te_sigue" if mejor.sigue else "aviso.espera"))


# --- Sobrevivir ---

func _supervivencia(delta: float) -> void:
	aviso_muerte = maxf(0.0, aviso_muerte - delta)
	mojado = 60.0 if nadando else maxf(0.0, mojado - delta)
	var fuego := false
	for e in get_tree().get_nodes_in_group("estaciones"):
		if e.tipo == "hoguera":
			var d: float = e.global_position.distance_to(global_position)
			fuego = fuego or d < 5.0
			if d < 0.6 and cuerpo.herir("quemadura"):
				cuerpo.danar(8.0, "quemaduras")
				mensaje.emit(Texto.de("aviso.quemas"))
	# De noche y sin fuego, los insectos del pantano contagian la fiebre.
	var picaduras := 1.0 - ropa("insectos") / 100.0  # las que la ropa no evita
	var insectos: bool = picaduras > 0.0 and not Reloj.es_de_dia() and not fuego and mundo.terreno.en_pantano(global_position.x, global_position.z)
	if insectos:
		_plazo_insectos -= delta
		if _plazo_insectos <= 0.0:
			_plazo_insectos = 20.0
			if randf() < 0.25 * picaduras and cuerpo.herir("fiebre_pantano"):
				mensaje.emit(Texto.de("aviso.contagio"))
	var desierto: bool = mundo.terreno.en_desierto(global_position.x, global_position.z)
	var techo: bool = mundo.edificio.hay_techo(global_position)
	var bochorno := 0.0  # sed de más bajo el sol del desierto
	if desierto and Reloj.es_de_dia() and not techo:
		bochorno = 2.0 * (1.0 - ropa("sol") / 100.0)
	var dentro: bool = mundo.historia.en_corazon(global_position)  # en el Corazón no hay clima
	var tormenta: float = 0.0 if dentro else mundo.tormenta_arena(global_position)
	bochorno *= 1.0 - tormenta  # la arena tapa el sol
	if dentro:
		construir = false
		mundo.edificio.ocultar_fantasma()
		mundo.edificio.quitar_avisos()
	ambiente = {
		"corriendo": Vector2(velocity.x, velocity.z).length() > VELOCIDAD_ANDAR + 0.5,
		"noche": not Reloj.es_de_dia() and not dentro,
		"lluvia": 0.0 if dentro or desierto else mundo.intensidad_lluvia,  # en el desierto no llueve: hay tormenta de arena
		"mojado": mojado > 0.0,
		"fuego": fuego,
		"techo": techo or dentro,
		"bochorno": bochorno,
		"arena": 0.0 if techo else tormenta * (1.0 - ropa("arena") / 100.0),
		"insectos": insectos,
		"abriga": ropa("frio"),
		"impermeable": ropa("lluvia") / 100.0,
		"frio_altura": 0.0 if dentro else mundo.terreno.frio_de_altura(global_position) + (15.0 if desierto and not Reloj.es_de_dia() else 0.0) + (20.0 if mundo.fauna.ventisca() else 0.0),
	}
	cuerpo.avanzar(delta, ambiente)
	if cuerpo.muerto():
		morir()


func aterrizar(velocidad_caida: float) -> void:
	velocidad_caida = CAIDA_DANINA + (velocidad_caida - CAIDA_DANINA) * (1.0 - ropa("caidas") / 100.0)  # lo que amortigua la ropa
	if velocidad_caida <= CAIDA_DANINA:
		return
	cuerpo.danar((velocidad_caida - CAIDA_DANINA) * 8.0, "caida")
	if velocidad_caida > 13.0 and cuerpo.herir("fractura"):
		mensaje.emit(Texto.de("aviso.pierna"))
	elif velocidad_caida > 11.5 and cuerpo.herir("corte"):
		mensaje.emit(Texto.de("aviso.corte_caer"))


# Clic derecho: come, bebe o se cura con lo que llevas en la mano.
func usar_objeto(azar := -1.0) -> bool:
	var c = inventario.casillas[seleccion]
	if c == null:
		return false
	var id: String = c["id"]
	var u := Objetos.uso(id)
	if u.is_empty():
		return false
	if not cuerpo.usar(u, randf() if azar < 0.0 else azar):
		mensaje.emit(Texto.de("aviso.no_hace_falta"))
		return false
	if inventario.infinito:
		pass  # con Superdios no se gasta
	elif u.has("devuelve"):
		inventario.casillas[seleccion] = {"id": u["devuelve"], "n": 1}
	else:
		c["n"] -= 1
		if c["n"] <= 0:
			inventario.casillas[seleccion] = null
	inventario.cambiado.emit()
	mensaje.emit(Texto.de("aviso.usas", Objetos.nombre(id)))
	return true


# E junto a un río o un lago: llena la cantimplora vacía que lleves en la mano, o bebe directamente.
func beber_o_llenar(azar: float) -> String:
	var c = inventario.casillas[seleccion]
	if c != null and c["id"] == "cantimplora":
		c["id"] = "cantimplora_rio"
		inventario.cambiado.emit()
		return Texto.de("aviso.llenas")
	if not cuerpo.usar({"sed": 25, "mal": "parasitos", "prob": 0.25}, azar):
		return Texto.de("aviso.sin_sed")
	return Texto.de("aviso.bebes")


func dormir(donde: Node3D) -> String:
	if not mundo.edificio.hay_techo(donde.global_position):
		return Texto.de("aviso.cama_techo")
	cama = donde
	if Reloj.es_de_dia() and cuerpo.sueno > 50.0:
		return Texto.de("aviso.sin_sueno")
	if invitado:  # la hora la manda el anfitrión
		cuerpo.dormir()
		return Texto.de("aviso.descansado")
	Reloj.hora = 6.0 if not Reloj.es_de_dia() else fposmod(Reloj.hora + 4.0, 24.0)
	cuerpo.dormir()
	ha_dormido.emit()
	return Texto.de("aviso.dormido")


# Mueres: lo que llevabas se queda donde caíste y despiertas en tu cama o junto a la cápsula.
func morir() -> void:
	var donde := global_position
	var sacadas: Array = []
	for n in inventario.casillas.size():
		var c := inventario.sacar_casilla(n)
		if not c.is_empty():
			sacadas.append(c)
	for h in HUECOS.size():
		var c := equipo.sacar_casilla(h)
		if not c.is_empty():
			sacadas.append(c)
	if not invitado and not sacadas.is_empty():
		mundo.crear_tumba(donde, sacadas)  # shortcut: el invitado las tira sueltas, la tumba es cosa del anfitrión
	else:
		var i := 0
		for c in sacadas:
			var angulo := i * 0.9
			mundo.tirar(c["id"], c["n"], donde + Vector3(cos(angulo), 0, sin(angulo)) * (0.6 + i * 0.05), c.get("d", -1))
			i += 1
	var en_cama := is_instance_valid(cama)
	var punto: Vector3 = cama.global_position if en_cama else mundo.terreno.punto_inicial()
	texto_muerte = "%s\n%s %s" % [Texto.de("muerte.de_que", cuerpo.texto_causa()), Texto.de("muerte.en_cama" if en_cama else "muerte.en_capsula"),
		Ajustes.con_teclas("muerte.cosas_suelo" if invitado else "muerte.cosas_cofre")]
	aviso_muerte = 6.0
	mundo.generar_sincrono(punto, 1)
	global_position = punto + Vector3.UP * 0.5
	velocity = Vector3.ZERO
	construir = false
	mundo.edificio.ocultar_fantasma()
	mundo.edificio.quitar_avisos()
	mojado = 0.0
	aguante = AGUANTE_MAX
	cansado = false
	cuerpo.reiniciar()


# --- Construir ---

# Con Superdios se construye sin martillo, sin recetas y sin que la mochila gane ni pierda nada.
# Es solo de quien lo tiene puesto, y solo puede ponérselo quien abre la partida (sistemas/truco_dios.gd).
func construye_gratis() -> bool:
	return cuerpo.dios and not invitado


# El martillo en llamas sale con Superdios al construir: clic derecho pone y clic izquierdo rompe lo que sea.
func martillo_llamas() -> bool:
	return construir and construye_gratis()


func _sonar(que: String) -> void:
	if has_signal("suena"):  # en la versión de git todavía no está
		emit_signal("suena", que)


# Rompe de un golpe lo que señalas: animal salvaje, árbol, roca, planta, pieza o mueble. Verdadero si había algo.
# Tus animales, la nave, las ruinas, la caja del principio y las tumbas no se rompen.
func romper(desde := Vector3.INF, hasta := Vector3.INF) -> bool:
	if desde == Vector3.INF:
		hasta = _punto_apuntado()
		desde = _desde_ti(hasta)
	_gesto()
	var mueble: Node3D = mundo.objeto_en(hasta)
	var obra: bool = mueble != null or mundo.edificio.pieza_cerca(hasta, 2.2) != Vector4i.MAX
	# Si apuntas a algo construido, lo que hay pegado a ello (una planta bajo el suelo) no se lleva el golpe
	var que: Dictionary = mundo.en_la_mira(desde, hasta.move_toward(desde, 0.6) if obra else hasta)
	if que.is_empty():
		if not obra:
			mensaje.emit(Texto.de("dios.nada"))
			return false
		if mueble != null and mueble.get("inventario") != null and not mueble.has_meta("usa"):  # lo que guardaba queda en el suelo
			for i in mueble.inventario.casillas.size():
				var c: Dictionary = mueble.inventario.sacar_casilla(i)
				if not c.is_empty():
					mundo.tirar(c["id"], c["n"], mueble.position + Vector3(cos(i * 0.9), 0, sin(i * 0.9)) * 0.8, c.get("d", -1))
		construir_demoler(hasta)
		return true
	_arrasar(que)
	return true


# De dónde sale la línea de lo que apuntas: de la cámara, pero sin contar lo que tienes a la espalda.
func _desde_ti(hasta: Vector3) -> Vector3:
	var desde := camara.global_position
	var dir := (hasta - desde).normalized()
	return desde + dir * clampf((global_position - desde).dot(dir), 0.0, desde.distance_to(hasta))


func _gesto() -> void:
	_golpe = 0.2
	_modelo.golpear()
	_modelo.rotation.y = _eje.rotation.y
	_sonar("atacar")
	_plazo_objetivo = 0.0


func _arrasar(que: Dictionary) -> void:
	if que["clase"] == "animal":
		_sonar("golpe")
		mensaje.emit(Texto.de("fauna.cazado", que["nodo"].nombre()))
		que["nodo"].vida = 0.0
		que["nodo"].morir()
	else:
		_sonar("talar" if que["tipo"] == Trozo.T_ARBOL else "picar")
		mundo._retirar(que["clave"])
	mundo.edificio.derrumbe.polvo(que["pos"])


# F5, F6 y F7 con Superdios: saca el martillo, el pico o el hacha en llamas, o lo guarda si ya lo llevabas.
func sacar_de_dios(cual: String) -> void:
	var ya := en_mano() == cual + "_llamas"
	if construir != (cual == "martillo" and not ya):
		alternar_construir()
	arma_dios = "" if ya or cual == "martillo" else cual
	if arma_dios != "":
		mensaje.emit(Texto.de("dios." + cual))


# El hacha mata lo que tienes delante y tala; el pico saca rocas y minerales y, si no apuntas a ninguno, allana el suelo.
func golpe_de_dios(desde := Vector3.INF, hasta := Vector3.INF) -> void:
	if desde == Vector3.INF:
		hasta = _punto_apuntado()
		desde = _desde_ti(hasta)
	_gesto()
	var de_piedra := func(q: Dictionary) -> bool:
		return q["clase"] == "recolectable" and q["tipo"] in [Trozo.T_ROCA, Trozo.T_PIEDRA, Trozo.T_HIERRO, Trozo.T_CRISTAL, Trozo.T_HIELO, Trozo.T_ALEACION]
	if arma_dios == "pico":
		var roca: Dictionary = mundo.en_la_mira(desde, hasta, de_piedra)
		if not roca.is_empty():
			_arrasar(roca)
		elif not nadando and not mundo.historia.en_corazon(global_position):
			picar_suelo()
		return
	var que: Dictionary = mundo.en_la_mira(desde, hasta, func(q): return not de_piedra.call(q))
	if que.get("clase") != "animal":  # aunque no apuntes bien, a lo que tienes delante le das
		var cerca := 4.5
		for a in mundo.fauna.animales:
			var v: Vector3 = a.global_position - global_position
			var d: float = Vector2(v.x, v.z).length() - a.info["radio"]
			if d < cerca and absf(v.y) < 4.0 and a.visible and not a.domado and a.vida > 0.0 and a.estado != "escondido" \
					and (d < 0.3 or _frente().dot(Vector3(v.x, 0, v.z).normalized()) > 0.5):
				cerca = d
				que = {"clase": "animal", "nodo": a, "pos": a.global_position}
	if que.is_empty():
		mensaje.emit(Texto.de("dios.nada"))
	else:
		_arrasar(que)


func conoce_pieza(tipo: String) -> bool:
	return construye_gratis() or Construccion.conocida(tipo, conocidas)


func tiene_martillo() -> bool:
	return nivel_martillo() > 0


# 1 el de piedra, 2 el de hierro, 3 el tejedor; 0 si no llevas ninguno en la mano.
func nivel_martillo() -> int:
	return 3 if construye_gratis() else Objetos.info(_id_en_mano()).get("martillo", 0)


# Por qué no se puede usar ese material con lo que llevas en la mano ("" si se puede).
func motivo_material(mat: String) -> String:
	if Construccion.material(mat)["rango"] <= maxi(1, nivel_martillo()):
		return ""
	return Texto.de("obra.falta_martillo", {"material": Construccion.nombre_material(mat), "martillo": Objetos.en_frase("martillo_" + mat)})


# Por qué no se puede hacer esa pieza de ese material, sin mirar cuánto llevas.
func motivo_pieza(tipo: String, mat: String) -> String:
	var d: Dictionary = Construccion.datos()["piezas"][tipo]
	if not conoce_pieza(tipo):
		return Texto.de("obra.por_descubrir", Objetos.en_frase(d["desbloqueo"][0]))
	if d["clase"] == "objeto":
		return ""
	if not mat in Construccion.materiales_de(tipo):
		return Texto.de("obra.solo_de", Texto.de("comun.o_lista").join(PackedStringArray(Construccion.materiales_de(tipo).map(Construccion.nombre_material))))
	return motivo_material(mat)


# Lo que te falta de un precio {objeto: cantidad}, o "".
func falta_de(precio: Dictionary) -> String:
	if construye_gratis():
		return ""
	var faltan: PackedStringArray = []
	for id in precio:
		var n: int = int(precio[id]) - inventario.contar(id)
		if n > 0:
			faltan.append(Texto.de("formato.cantidad_de", [n, Objetos.en_frase(id)]))
	return "" if faltan.is_empty() else Texto.de("obra.faltan", Texto.de("comun.y").join(faltan))


func alternar_construir() -> void:
	if construir:
		construir = false
		mundo.edificio.ocultar_fantasma()
		mundo.edificio.quitar_avisos()
	elif tiene_martillo():
		construir = true
		arma_dios = ""
		mensaje.emit(Texto.de("obra.activado"))
	else:
		mensaje.emit(Texto.de("obra.falta_en_mano"))


# El punto del mundo al que miras (un rayo desde el centro de la pantalla).
func _punto_apuntado() -> Vector3:
	var centro := get_viewport().get_visible_rect().size / 2.0
	var origen := camara.project_ray_origin(centro)
	var dir := camara.project_ray_normal(centro)
	var q := PhysicsRayQueryParameters3D.create(origen, origen + dir * 16.0)
	q.exclude = [get_rid()]
	var golpe := get_world_3d().direct_space_state.intersect_ray(q)
	return golpe["position"] if not golpe.is_empty() else origen + dir * 16.0


func tipo_actual() -> String:
	return PIEZAS[pieza_actual]


# La rueda se salta las que aún no conoces.
func _pasar_pieza(paso: int) -> void:
	var i := pieza_actual
	for vuelta in PIEZAS.size():
		i = posmod(i + paso, PIEZAS.size())
		if conoce_pieza(PIEZAS[i]):
			break
	elegir_pieza(i)


func elegir_pieza(i: int) -> void:
	pieza_actual = i
	giro_pieza = -1


# Un cuarto de vuelta. Media vuelta cambia de lado la bisagra de la puerta.
func girar_pieza() -> void:
	var clase := Construccion.clase_de(tipo_actual())
	if clase in ["losa", "columna"]:
		mensaje.emit(Texto.de("obra.igual"))
		return
	if giro_pieza < 0:
		if clase in ["pared", "viga"]:
			giro_pieza = 0 if candidato.is_empty() else candidato["key"].w % 4 - 1
		else:
			giro_pieza = _vuelta()
	giro_pieza = (giro_pieza + 1) % 4


# El giro que se guarda. En paredes, 2 si está dada la vuelta; lo demás, cuartos de vuelta (sin girar, hacia donde miras).
func _vuelta() -> int:
	match Construccion.clase_de(tipo_actual()):
		"losa", "columna":
			return 0
		"pared", "viga":
			if giro_pieza < 0 and tipo_actual() == "hastial" and not candidato.is_empty():
				return mundo.edificio.logica.giro_hastial(candidato["key"])
			return 2 if giro_pieza >= 2 else 0
	return giro_pieza if giro_pieza >= 0 else posmod(roundi(_eje.rotation.y / (PI / 2.0)), 4)


func _es_objeto() -> bool:
	return Construccion.clase_de(tipo_actual()) == "objeto"


# Busca dónde iría la pieza elegida cerca de ese punto y lo enseña con el fantasma (verde, amarillo o rojo).
func actualizar_fantasma(punto: Vector3) -> void:
	candidato = {}
	_mirando = _texto_mirando(punto)
	var lista: Array = []
	if _es_objeto():
		var sitio := Vector3(punto.x, mundo.edificio.altura_apoyo(punto), punto.z)
		lista = [{"key": Vector4i.MAX, "tipo": tipo_actual(), "y": sitio.y, "centro": sitio, "motivo": mundo.motivo_objeto(sitio)}]
	else:
		lista = mundo.edificio.logica.candidatos(tipo_actual(), punto, mundo.terreno, giro_pieza % 2 if giro_pieza >= 0 else -1)
	if not lista.is_empty():
		candidato = lista[0]
	if candidato.is_empty():
		mundo.edificio.ocultar_fantasma()
		return
	var por_que := motivo_construir()
	var color := Color("e0463a")
	if por_que == "":
		color = Color("5ccf6a") if _estabilidad_candidato() >= mundo.edificio.FLOJA else Color("e6c34a")
	mundo.edificio.mostrar_fantasma(candidato, color, _vuelta(), lista, material_actual)


# Qué hay ya puesto donde miras, y cómo está.
func _texto_mirando(punto: Vector3) -> String:
	var n: Node3D = mundo.objeto_en(punto)
	var k: Vector4i = mundo.edificio.pieza_cerca(punto, 2.2) if n == null else Vector4i.MAX
	var caen: int = mundo.edificio.avisar(k)
	if n != null:
		return Texto.de("obra.miras_objeto", Objetos.en_frase(mundo.id_de_objeto(n)))
	if k == Vector4i.MAX:
		return ""
	var p: Dictionary = mundo.edificio.logica.piezas[k]
	return Texto.de("obra.miras", {"que": Texto.seguido(Construccion.nombre_con_material(p["tipo"], p["material"])),
		"vida": ceili(100.0 * p["hp"] / Construccion.hp_max(p["material"])), "est": roundi(100.0 * p["est"])}) \
		+ ("" if caen == 0 else "\n" + Texto.varios("obra.caeran", caen))


func _estabilidad_candidato() -> float:
	if _es_objeto():
		return 1.0
	return mundo.edificio.logica.estabilidad_de(candidato, material_actual)


# Por qué no se puede poner la pieza ahora ("" si se puede).
func motivo_construir() -> String:
	var no := motivo_pieza(tipo_actual(), material_actual)
	if no != "":
		return no
	if candidato.is_empty():
		return Texto.de("obra.sin_sitio")
	if global_position.distance_to(candidato["centro"]) > ALCANCE_CONSTRUIR:
		return Texto.de("obra.lejos")
	if _es_objeto():
		return candidato["motivo"] if candidato["motivo"] != "" else motivo_objeto(tipo_actual())
	var por_que: String = mundo.edificio.logica.motivo_de(candidato, material_actual)
	if por_que != "":
		return por_que
	return falta_de(Construccion.precio(tipo_actual(), material_actual))


# Un cofre, una cama...: vale el que lleves en la mochila; si no llevas, se fabrica al ponerlo.
func motivo_objeto(id: String) -> String:
	if construye_gratis() or inventario.contar(id) > 0:
		return ""
	if not conocidas.has(id):
		return Texto.de("obra.sin_receta")
	return Recetas.motivo(id, inventario, estaciones_cerca())


func construir_colocar() -> bool:
	var por_que := motivo_construir()
	if por_que != "":
		mensaje.emit(por_que)
		return false
	if _es_objeto():
		var id := tipo_actual()
		var regalado := construye_gratis()
		return (regalado or inventario.contar(id) > 0 or fabricar(id)) and _dejar(id, candidato["centro"], _vuelta() * PI / 2.0, regalado)
	if invitado:
		hace.emit("construir")
		return mundo.remoto.pedir("construir", [tipo_actual(), candidato["centro"], candidato["key"], material_actual, _vuelta()])
	if not mundo.edificio.poner(candidato, material_actual, _vuelta()):
		return false
	hace.emit("construir")
	_pagar(Construccion.precio(tipo_actual(), material_actual))
	suena.emit("construir")
	_plazo_objetivo = 0.0
	return true


# Lo negativo se recupera.
func _pagar(precio: Dictionary) -> void:
	if construye_gratis():
		return
	for id in precio:
		if precio[id] > 0:
			inventario.quitar(id, int(precio[id]))
		elif inventario.anadir(id, -int(precio[id])) > 0:
			mensaje.emit(Texto.de("obra.no_cabia"))


func _devolver(piezas: Array) -> void:
	var perdidas := 0
	for p in [] if construye_gratis() else piezas:
		var precio := Construccion.precio(p["tipo"], p["material"])
		for id in precio:
			perdidas += inventario.anadir(id, int(precio[id]))
	if piezas.size() > 1:
		mensaje.emit(Texto.varios("obra.caen", piezas.size() - 1))
	if perdidas > 0:
		mensaje.emit(Texto.de("obra.no_cabia_n", perdidas))


# Clic derecho: derriba la pieza que miras y recuperas su material (lo que quepa).
func construir_demoler(punto := Vector3.INF) -> Array:
	var p := _punto_apuntado() if punto == Vector3.INF else punto
	var objeto: Node3D = mundo.objeto_en(p)
	if objeto != null:
		_recoger_objeto(objeto, p)
		return []
	var k: Vector4i = mundo.edificio.pieza_cerca(p, 2.2)
	if k == Vector4i.MAX:
		return []
	if invitado:
		mundo.remoto.pedir("demoler", [k])
		return []
	var caidas: Array = mundo.edificio.quitar(k)
	_devolver(caidas)
	return caidas


func _recoger_objeto(n: Node3D, p: Vector3) -> void:
	if invitado:
		mundo.remoto.pedir("quitar_objeto", [p])
		return
	var id: String = mundo.id_de_objeto(n)
	if not construye_gratis() and inventario.cuanto_cabe(id, 1) < 1:
		mensaje.emit(Texto.de("obra.no_te_cabe"))
		return
	var no: String = mundo.quitar_objeto(n)
	if no == "":
		_pagar({id: -1})
		no = Texto.de("obra.quitas" if construye_gratis() else "obra.recoges", Objetos.nombre(id))
	mensaje.emit(no)


# K: cambia la pieza que miras por la elegida (pared por ventana, suelo por techo...). Si ya es igual, la gira.
func construir_cambiar(punto := Vector3.INF) -> bool:
	var p := _punto_apuntado() if punto == Vector3.INF else punto
	var k: Vector4i = mundo.edificio.pieza_cerca(p, 2.2)
	if k == Vector4i.MAX:
		return false
	var pieza: Dictionary = mundo.edificio.logica.piezas[k]
	var viejo: String = pieza["tipo"]
	var nuevo := tipo_actual()
	if viejo == nuevo:
		if Construccion.clase_de(nuevo) in ["losa", "columna"]:
			mensaje.emit(Texto.de("obra.igual"))
			return false
	else:
		var no := motivo_pieza(nuevo, pieza["material"])
		if not Construccion.intercambiables(viejo, nuevo):
			no = Texto.de("obra.no_cambia", {"vieja": Texto.seguido(Construccion.nombre(viejo)), "nueva": Texto.seguido(Construccion.nombre(nuevo))})
		if no == "":  # lo que recuperas de la vieja también cuenta
			no = falta_de(Construccion.diferencia(nuevo, viejo, pieza["material"]))
		if no != "":
			mensaje.emit(no)
			return false
	if invitado:
		return mundo.remoto.pedir("cambiar", [k, nuevo])
	if viejo != nuevo:
		_pagar(Construccion.diferencia(nuevo, viejo, pieza["material"]))
	mundo.edificio.cambiar(k, nuevo)
	suena.emit("construir")
	return true


func construir_mejorar(punto := Vector3.INF) -> bool:
	var p := _punto_apuntado() if punto == Vector3.INF else punto
	var k: Vector4i = mundo.edificio.pieza_cerca(p, 2.2)
	if k == Vector4i.MAX:
		return false
	var e = mundo.edificio
	var pieza: Dictionary = e.logica.piezas[k]
	if not e.logica.puede_mejorar(k, material_actual):
		mensaje.emit(Texto.de("obra.ya_mejor", Construccion.nombre_material(material_actual)))
		return false
	if motivo_material(material_actual) != "":
		mensaje.emit(motivo_material(material_actual))
		return false
	var item: String = Construccion.material(material_actual)["item"]
	var viejo: String = Construccion.material(pieza["material"])["item"]
	var coste: int = Construccion.coste(pieza["tipo"])
	var falta := falta_de({item: coste})
	if falta != "":
		mensaje.emit(falta)
		return false
	if invitado:
		return mundo.remoto.pedir("mejorar", [k, material_actual])
	e.mejorar(k, material_actual)
	_pagar({item: coste, viejo: -coste})
	mensaje.emit(Texto.de("obra.mejoras", Construccion.nombre_material(material_actual)))
	return true


func construir_reparar(punto := Vector3.INF) -> bool:
	var p := _punto_apuntado() if punto == Vector3.INF else punto
	var k: Vector4i = mundo.edificio.pieza_cerca(p, 2.2)
	if k == Vector4i.MAX:
		return false
	var e = mundo.edificio
	var pieza: Dictionary = e.logica.piezas[k]
	var unidades: int = e.logica.coste_reparar(k)
	if unidades == 0:
		mensaje.emit(Texto.de("obra.como_nueva"))
		return false
	var item: String = Construccion.material(pieza["material"])["item"]
	var falta := falta_de({item: unidades})
	if falta != "":
		mensaje.emit(Texto.de("obra.para_reparar", falta.left(1).to_lower() + falta.substr(1)))
		return false
	if invitado:
		return mundo.remoto.pedir("reparar", [k])
	_pagar({item: unidades})
	e.reparar(k)
	mensaje.emit(Texto.de("obra.reparas"))
	return true


# El texto de ayuda del modo construir.
func texto_construccion() -> String:
	if not construir:
		return ""
	var por_que := motivo_construir()
	var tipo := tipo_actual()
	var llevas := inventario.contar(tipo) if _es_objeto() else 0
	var que := Construccion.nombre(tipo) if _es_objeto() else Construccion.nombre_con_material(tipo, material_actual)
	var linea := Texto.de("obra.gratis", que) if construye_gratis() else (Texto.de("obra.llevas", {"que": que, "n": llevas}) if llevas > 0 \
		else Texto.de("obra.cuesta", {"que": que, "n": Recetas.ingredientes_texto(tipo) if _es_objeto() else str(Construccion.coste(tipo))}))
	if not _es_objeto() and not candidato.is_empty():
		linea += "   ·   " + Texto.de("obra.estabilidad", {"n": int(100.0 * _estabilidad_candidato())})
	if giro_pieza >= 0:
		linea += "   ·   " + Texto.de("obra.girada", {"n": giro_pieza * 90})
	linea += "\n" + (Texto.de("obra.se_puede") if por_que == "" else Texto.de("obra.no_se_puede", por_que))
	if _mirando != "":
		linea += "\n" + _mirando
	linea += "\n" + Texto.de("obra.teclas_dios" if construye_gratis() else "obra.teclas")
	return linea


const ESCALON := 0.45  # altura máxima que se sube andando (el borde de un cimiento, un escalón)

# Si algo bajo (un escalón, el borde de un cimiento) bloquea el paso, se sube encima en vez de quedarse parado.
func _subir_escalon(delta: float) -> void:
	var avance := Vector3(velocity.x, 0.0, velocity.z) * delta
	if avance.length() < 0.001 or not test_move(global_transform, avance):
		return
	var arriba := global_transform.translated(Vector3.UP * ESCALON)
	if not test_move(global_transform, Vector3.UP * ESCALON) and not test_move(arriba, avance.normalized() * maxf(avance.length(), 0.1)):
		global_position.y += ESCALON
