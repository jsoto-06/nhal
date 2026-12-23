extends Node
# Convierte lo que deja arte/monstruos/esculpir.py en las escenas que usa el juego:
#   godot --headless --path . res://pruebas/hacer_monstruos.tscn -- --de=<carpeta>


func _ready() -> void:
	var de := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--de="):
			de = a.trim_prefix("--de=")
	for nombre in ["ahogado", "gorm", "guardian", "hiemal", "espejismo", "coro"]:
		if FileAccess.file_exists(de + "/%s.json" % nombre):
			_hacer(de, nombre)
	get_tree().quit()


func _hacer(de: String, nombre: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(de + "/%s.json" % nombre))
	var f := FileAccess.open(de + "/%s.bin" % nombre, FileAccess.READ)
	var raiz := Node3D.new()
	var esq := Skeleton3D.new()
	esq.name = "Esqueleto"
	raiz.add_child(esq)
	esq.owner = raiz
	var piel := Skin.new()
	for i in d["huesos"].size():
		var h: Array = d["huesos"][i]
		var p := Vector3(h[2], h[3], h[4])
		var padre := int(h[1])
		esq.add_bone(h[0])
		var suyo := p
		if padre >= 0:
			esq.set_bone_parent(i, padre)
			suyo -= Vector3(d["huesos"][padre][2], d["huesos"][padre][3], d["huesos"][padre][4])
		esq.set_bone_rest(i, Transform3D(Basis.IDENTITY, suyo))
		esq.set_bone_pose_position(i, suyo)
		piel.add_bind(i, Transform3D(Basis.IDENTITY, -p))
	var de3 := func(n: int) -> PackedVector3Array: return f.get_buffer(n * 12).to_vector3_array()
	for g in d["grupos"]:
		var n := int(g[1])
		var datos := []
		datos.resize(Mesh.ARRAY_MAX)
		var v: PackedVector3Array = de3.call(n)
		var nor: PackedVector3Array = de3.call(n)
		datos[Mesh.ARRAY_VERTEX] = v
		datos[Mesh.ARRAY_NORMAL] = nor
		datos[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array()
		datos[Mesh.ARRAY_BONES] = f.get_buffer(n * 16).to_int32_array()
		datos[Mesh.ARRAY_WEIGHTS] = f.get_buffer(n * 16).to_float32_array()
		datos[Mesh.ARRAY_INDEX] = f.get_buffer(int(g[2]) * 4).to_int32_array()
		datos[Mesh.ARRAY_CUSTOM0] = v.to_byte_array().to_float32_array()
		datos[Mesh.ARRAY_CUSTOM1] = nor.to_byte_array().to_float32_array()
		var malla := ArrayMesh.new()
		malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos, [], {},
			(Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		var m := MeshInstance3D.new()
		m.name = g[0]
		m.mesh = malla
		m.skin = piel
		m.extra_cull_margin = 1.0
		esq.add_child(m)
		m.owner = raiz
		m.skeleton = NodePath("..")
	var e := PackedScene.new()
	e.pack(raiz)
	print(nombre, " ", error_string(ResourceSaver.save(e, "res://arte/monstruos/%s.scn" % nombre, ResourceSaver.FLAG_COMPRESS)))
	raiz.free()
