extends Node3D
# La hoja de una puerta, con su bisagra en este nodo. Se abre y se cierra con E.

var abierta := false
var texto := "mirar.abrir_puerta"
var choque: CollisionShape3D
var otra: Node3D  # la segunda hoja de un portón: gira al revés
var choque_otra: CollisionShape3D
var _angulo := 0.0


func _ready() -> void:
	add_to_group("interactuables")


func usar() -> String:
	abierta = not abierta
	texto = "mirar.cerrar_puerta" if abierta else "mirar.abrir_puerta"
	if choque:
		choque.disabled = abierta  # abierta, se puede pasar
	if choque_otra:
		choque_otra.disabled = abierta
	return tr("aviso.abres_puerta" if abierta else "aviso.cierras_puerta")


func _process(delta: float) -> void:
	_angulo = move_toward(_angulo, -PI / 2.0 if abierta else 0.0, delta * 5.0)
	rotation.y = _angulo
	if otra:
		otra.rotation.y = -_angulo
