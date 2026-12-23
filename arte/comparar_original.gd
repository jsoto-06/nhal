extends Node3D
# El juego tal como es hoy, visto desde los mismos puntos que la escena nueva. No cambia nada del juego.
# "-- --capturas" o "-- --medir".

const Mundo := preload("res://mundo/mundo.gd")
const Avatar := preload("res://entidades/avatar.gd")
const Banco := preload("res://arte/banco.gd")

var mundo
var camara: Camera3D
var _cuerpo  # un jugador invisible: el mundo necesita saber dónde está para cargar


func _ready() -> void:
	Reloj.activo = false
	mundo = Mundo.new()
	add_child(mundo)
	mundo.iniciar(Banco.SEMILLA)
	mundo.clima_automatico = false
	_cuerpo = Avatar.new()
	add_child(_cuerpo)
	_cuerpo.iniciar("", Color.WHITE, mundo.terreno.punto_inicial())
	_cuerpo.visible = false
	mundo.jugador = _cuerpo
	camara = Camera3D.new()
	camara.fov = 65.0
	camara.far = 600.0
	add_child(camara)
	camara.current = true
	var banco := Banco.new()
	add_child(banco)
	banco.correr(self, "original", "--medir" in OS.get_cmdline_user_args())


func ir_a(vista: Dictionary) -> void:
	var p: Vector3 = mundo.terreno.punto_inicial() + vista["desde"]
	p.y = maxf(mundo.terreno.altura(p.x, p.z), 0.0) + 1.8 + vista["desde"].y
	camara.position = p
	camara.rotation = Vector3(deg_to_rad(vista["mira"]), deg_to_rad(vista["giro"]), 0.0)
	_cuerpo.destino = p
	_cuerpo.position = p
	mundo.generar_sincrono(p, mundo.radio)


func poner_momento(m: int) -> void:
	Reloj.hora = [9.0, 19.0, 23.0][m - 1]


func poner_calidad(c: int) -> void:
	Ajustes.calidad = c
	Ajustes.aplicar()
