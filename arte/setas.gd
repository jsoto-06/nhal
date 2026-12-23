extends RefCounted
# El aspecto de las setas que se recogen: un grupito de tres, con pie claro y sombrero del color de cada clase.
# El origen queda 12 cm por encima del suelo, donde las coloca Trozo.

const SHADER := """
shader_type spatial;
varying vec3 punto;
varying vec3 tinte;

void vertex() {
	punto = VERTEX;
	tinte = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}

void fragment() {
	bool sombrero = UV.x > 0.5;
	vec3 color = sombrero ? tinte : vec3(0.75, 0.68, 0.52);
	// Las rojas (las que sientan mal) llevan motas blancas, para reconocerlas sin depender del color.
	if (sombrero && tinte.r > 0.4 && tinte.g < 0.1) {
		vec3 c = fract(punto * 16.0) - 0.5;
		color = mix(color, vec3(0.85), 1.0 - smoothstep(0.22, 0.3, length(c.xz)));
	}
	ALBEDO = color;
	ROUGHNESS = 0.7;
}
"""


static func malla() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	# [posición del pie, tamaño, inclinación]
	for seta in [[Vector3.ZERO, 1.0, 0.0], [Vector3(0.16, 0, 0.06), 0.65, -0.3], [Vector3(-0.1, 0, 0.13), 0.5, 0.35]]:
		var s: float = seta[1]
		var base := Transform3D(Basis(Vector3.BACK, seta[2]).scaled(Vector3.ONE * s), seta[0] + Vector3(0, -0.12, 0))
		var pie := CylinderMesh.new()
		pie.top_radius = 0.035
		pie.bottom_radius = 0.055
		pie.height = 0.2
		pie.radial_segments = 10
		pie.rings = 1
		var copa := SphereMesh.new()
		copa.radius = 0.14
		copa.height = 0.11
		copa.is_hemisphere = true
		copa.radial_segments = 14
		copa.rings = 5
		var bajo := CylinderMesh.new()  # cierra el sombrero por debajo
		bajo.top_radius = 0.14
		bajo.bottom_radius = 0.04
		bajo.height = 0.035
		bajo.radial_segments = 14
		bajo.rings = 1
		for parte in [[pie, Vector3(0, 0.1, 0), 0.0], [bajo, Vector3(0, 0.183, 0), 0.0], [copa, Vector3(0, 0.2, 0), 1.0]]:
			var datos: Array = (parte[0] as PrimitiveMesh).get_mesh_arrays()
			var t := base * Transform3D(Basis.IDENTITY, parte[1])
			var desde := v.size()
			for p in datos[Mesh.ARRAY_VERTEX]:
				v.append(t * p)
				uv.append(Vector2(parte[2], 0.0))
			for d in datos[Mesh.ARRAY_NORMAL]:
				n.append((t.basis * d).normalized())
			for i in datos[Mesh.ARRAY_INDEX]:
				ix.append(desde + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


static func material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat
