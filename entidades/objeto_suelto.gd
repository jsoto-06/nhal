extends Node3D
# Un montón de objetos tirado en el suelo (lo que el jugador tira de su mochila). Se recoge con E.

const Objetos := preload("res://sistemas/objetos.gd")

var id := ""
var n := 1
var texto: String:
	get:
		return tr("mirar.coger").format({"que": Objetos.nombre(id) + ((" ×%d" % n) if n > 1 else "")})
var desgaste := -1


func iniciar(objeto: String, cantidad: int, d := -1) -> void:
	id = objeto
	n = cantidad
	desgaste = d


func _ready() -> void:
	add_to_group("interactuables")
	var bulto := MeshInstance3D.new()
	var forma := BoxMesh.new()
	forma.size = Vector3(0.35, 0.25, 0.35)
	bulto.mesh = forma
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Objetos.color(id)
	bulto.material_override = mat
	bulto.position.y = 0.13
	bulto.rotation.y = 0.6
	add_child(bulto)


# Mete en el inventario lo que quepa; si queda algo, el montón se queda en el suelo.
func recoger(inventario) -> String:
	var sobran: int = inventario.anadir(id, n, desgaste)
	var cogidas := n - sobran
	if cogidas == 0:
		return tr("aviso.no_cargar_peso")
	var mensaje := "+%d %s" % [cogidas, Objetos.nombre(id)]
	if sobran == 0:
		queue_free()
		remove_from_group("interactuables")
	else:
		n = sobran
	return mensaje
