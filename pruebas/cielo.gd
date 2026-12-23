extends Node
# El cielo a cada hora, en la partida de verdad:
#   godot --path . res://pruebas/cielo.tscn -- --capturas        (sin ventana solo comprueba)

const VISTAS := [["amanecer", 4.3, 0.0], ["manana", 8.0, 0.0], ["mediodia", 12.0, 0.0], ["tarde", 17.5, 0.0], ["atardecer", 19.7, 0.0],
	["anochecer", 20.6, 0.0], ["noche", 0.5, 0.0], ["lluvia", 13.0, 1.0], ["lluvia_noche", 1.0, 1.0]]

var _mal := 0


func _ver(que: String, bien: bool) -> void:
	print("  %s  %s" % ["bien" if bien else "MAL", que])
	if not bien:
		_mal += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	preload("res://nucleo/guardado.gd").ruta = "user://pruebas.sav"
	var p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(12345)
	p.interfaz.dialogo.cerrar()
	var m = p.mundo
	var j = p.jugador
	m.fauna.automatica = false
	m.clima_automatico = false
	Reloj.escala = 0.0
	var con_foto := DisplayServer.get_name() != "headless"
	p.interfaz.visible = not con_foto
	for f in m._cielo.FOTOS:
		_ver("carga " + m._cielo.FOTOS[f], m._cielo.material.get_shader_parameter(f) is Texture2D)
	var c = m._cielo.material
	for v in VISTAS:
		Reloj.hora = v[1]
		m.lluvia_objetivo = v[2]
		m.intensidad_lluvia = v[2]
		# De mañana y de tarde se mira hacia el sol; al mediodía, tierra adentro.
		var s: Vector3 = Vector3(-sin(Reloj.angulo()), 0, -0.3)
		j.mirar(atan2(-s.x, -s.z), 0.12)
		for i in (25 if con_foto else 2):
			await get_tree().process_frame
		match v[0]:
			"mediodia":
				_ver("al mediodía manda el cielo de día", c.get_shader_parameter("dia") == 1.0 and c.get_shader_parameter("tarde") == 0.0)
			"noche":
				_ver("de noche mandan las estrellas", c.get_shader_parameter("dia") == 0.0 and c.get_shader_parameter("tarde") == 0.0)
			"atardecer":
				_ver("al ponerse el sol manda el atardecer", c.get_shader_parameter("tarde") > 0.7)
			"lluvia":
				_ver("con lluvia se tapa", c.get_shader_parameter("lluvia") == 1.0)
		if con_foto:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_jpg("res://arte/capturas/cielo_%s.jpg" % v[0], 0.92)
	# Sin saltos: de un instante al siguiente nada cambia de golpe, tampoco a medianoche.
	var salto := 0.0
	var antes := []
	for i in 961:
		var h := i * 0.025
		Reloj.hora = fposmod(h, 24.0)
		m._actualizar_cielo()
		var g: float = c.get_shader_parameter("giro")
		var ahora := [c.get_shader_parameter("dia"), c.get_shader_parameter("tarde"), c.get_shader_parameter("luz_tarde"), cos(g * TAU), sin(g * TAU)]
		for k in antes.size():
			salto = maxf(salto, absf(ahora[k] - antes[k]))
		antes = ahora
	_ver("el día entero pasa sin saltos (%.3f)" % salto, salto < 0.05)
	print("CIELO: " + ("todo bien" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(1 if _mal else 0)
