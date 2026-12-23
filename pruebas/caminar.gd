extends Node3D
# Mide los tirones al correr por la costa: se cargan trozos nuevos y se rehace el mapa del mar.
# godot --path . res://pruebas/caminar.tscn  (no cambia tus ajustes ni tu partida)

const Mundo := preload("res://mundo/mundo.gd")
const Avatar := preload("res://entidades/avatar.gd")
const Banco := preload("res://arte/banco.gd")

const PASO := 8.0       # metros por segundo, algo más que corriendo
const SEGUNDOS := 40.0


func _ready() -> void:
	Reloj.activo = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var mundo = Mundo.new()
	add_child(mundo)
	mundo.iniciar(Banco.SEMILLA)
	mundo.clima_automatico = false
	var cuerpo = Avatar.new()
	add_child(cuerpo)
	cuerpo.iniciar("", Color.WHITE, mundo.terreno.punto_inicial())
	cuerpo.visible = false
	mundo.jugador = cuerpo
	var camara := Camera3D.new()
	camara.fov = 75.0
	camara.far = 600.0
	add_child(camara)
	camara.current = true
	var inicio: Vector3 = mundo.terreno.punto_inicial()
	for calidad in [2, 1, 0]:
		Ajustes.calidad = calidad
		Ajustes.aplicar()
		_colocar(mundo, cuerpo, camara, inicio.x - 160.0)
		mundo.generar_sincrono(camara.position, mundo.radio)
		for i in 120:
			await get_tree().process_frame
		var ms := PackedFloat32Array()
		var recorrido := 0.0
		var antes := Time.get_ticks_usec()
		while recorrido < PASO * SEGUNDOS:
			await get_tree().process_frame
			var ahora := Time.get_ticks_usec()
			var t := (ahora - antes) / 1000000.0
			antes = ahora
			ms.append(t * 1000.0)
			recorrido += PASO * t
			_colocar(mundo, cuerpo, camara, inicio.x - 160.0 + recorrido)
		var total := 0.0
		var lentas := 0
		for t in ms:
			total += t
			lentas += int(t > 16.7)
		ms.sort()
		print("CAMINAR %s: %.0f img/s, el 0,1%% más lento %.1f ms, la peor %.1f ms, por debajo de 60 img/s: %d de %d; triángulos %d" % [
			["baja", "media", "alta"][calidad], 1000.0 * ms.size() / total, ms[int(ms.size() * 0.999)], ms[ms.size() - 1], lentas, ms.size(),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()


func _colocar(mundo, cuerpo, camara: Camera3D, x: float) -> void:
	var z: float = mundo.terreno.z_costa(x) - 22.0
	var p := Vector3(x, maxf(mundo.terreno.altura(x, z), 0.0) + 1.7, z)
	camara.position = p
	camara.rotation = Vector3(deg_to_rad(-6.0), deg_to_rad(-70.0), 0.0)  # mirando hacia donde se avanza
	cuerpo.destino = p
	cuerpo.position = p
