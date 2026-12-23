extends RefCounted
# El aspecto de las piezas de construir: texturas y muebles de Poly Haven (CC0), elegidos por el usuario. Ver CREDITOS.md.
# Lo que no sale aquí es de un solo color (el del material, en datos/piezas.json).

const TABLERO := ["plywood", 1.0]
const LADRILLO := ["red_brick", 1.5]
const AZUL := ["blue_metal_plate", 1.5]
const CHAPA := ["metal_plate", 1.0]
const REJILLA := ["metal_grate_rusty", 0.5]
# material -> pieza: [textura, cada cuántos metros se repite]. Divisores de 3 m, para que case entre piezas vecinas.
const TEXTURAS := {
	"madera": {
		"cimiento": ["worn_planks", 1.5], "suelo": ["laminate_floor_02", 1.5],
		"techo": ["weathered_plank_siding", 1.5], "tejado": ["weathered_plank_siding", 1.5],
		"valla": ["metasequoia_bark", 1.0], "valla_puerta": ["metasequoia_bark", 1.0],
		"escalera": TABLERO, "pared": TABLERO, "pared_puerta": TABLERO, "porton": TABLERO, "pared_ventana": TABLERO,
		"pared_baja": TABLERO, "hastial": TABLERO, "columna": TABLERO,
		"farol": TABLERO,  # el poste; la lámpara es el modelo
		"viga": TABLERO, "encimera": ["laminate_floor_02", 1.0], "fregadero": ["laminate_floor_02", 1.0],
		"cama_grande": ["weathered_plank_siding", 1.0], "alfombra": ["wool_boucle", 0.5],
	},
	"piedra": {
		"cimiento": ["concrete_layers_02", 1.5], "suelo": ["rock_embedded_concrete", 1.5], "escalera": ["brushed_concrete_2", 1.5],
		"pared": LADRILLO, "pared_puerta": LADRILLO, "porton": LADRILLO, "pared_ventana": LADRILLO, "pared_baja": LADRILLO,
		"valla": ["worn_mossy_plasterwall", 1.5], "valla_puerta": ["worn_mossy_plasterwall", 1.5],
		"techo": ["flour", 1.5], "tejado": ["flour", 1.5],
		"hastial": ["plastered_wall_05", 1.5], "columna": ["plastered_wall_05", 1.5], "banco": ["concrete_wall_004", 1.5],
		"pared_lisa": ["flour", 1.5], "chimenea": ["plastered_wall_05", 1.5], "banera": ["long_white_tiles", 1.0], "lavabo": ["concrete_wall_004", 1.5],
	},
	"hierro": {
		"cimiento": ["rust_coarse_01", 1.5], "suelo": ["metal_plate_02", 1.5], "escalera": ["green_metal_rust", 1.0],
		"pared": CHAPA, "pared_puerta": CHAPA, "porton": CHAPA, "pared_ventana": CHAPA, "pared_baja": CHAPA,
		"valla": ["container_side", 1.5], "valla_puerta": ["container_side", 1.5],
		"techo": ["roof_tiles_14", 1.5], "tejado": ["roof_tiles_14", 1.5], "hastial": ["long_white_tiles", 1.5],
		"columna": REJILLA, "viga": REJILLA, "pared_cristal": AZUL, "ventanal_puerta": AZUL, "barandilla": AZUL,
		"farol": REJILLA,  # el poste; la lámpara es el modelo
	},
}
const PORTON := [preload("res://arte/modelos/large_castle_door/large_castle_door_1k.gltf"), Vector3(1.0, 0.78, 1.0)]
# material -> mueble: [modelo, tamaño respecto al original, choque, dónde va el modelo, dónde va el centro del choque]. El cofre, la mesa de trabajo y la hoguera tienen el suyo propio.
const MODELOS := {
	"madera": {
		"banco": [preload("res://arte/modelos/wooden_stool_02/wooden_stool_02_1k.gltf"), Vector3(2.5, 2.5, 2.5), Vector3(0.66, 0.46, 0.46)],
		"mesa_comer": [preload("res://arte/modelos/wooden_table_02/wooden_table_02_1k.gltf"), Vector3(0.9, 1.0, 0.9), Vector3(1.02, 0.8, 0.64)],
		"estanteria": [preload("res://arte/modelos/gothiccabinet_01/GothicCabinet_01_1k.gltf"), Vector3(0.58, 0.72, 0.58), Vector3(1.0, 1.7, 0.6)],
		"maceta": [preload("res://arte/modelos/planter_pot_clay/planter_pot_clay_1k.gltf"), Vector3(1.7, 1.7, 1.7), Vector3(0.44, 0.38, 0.44)],
		"farol": [preload("res://arte/modelos/lantern_01/Lantern_01_1k.gltf"), Vector3(1.5, 1.5, 1.5)],
		"silla": [preload("res://arte/modelos/painted_wooden_chair_01/painted_wooden_chair_01_1k.gltf"), Vector3.ONE, Vector3(0.43, 0.95, 0.5)],
		"mesa_redonda": [preload("res://arte/modelos/round_wooden_table_02/round_wooden_table_02_1k.gltf"), Vector3(1.15, 1.0, 1.15), Vector3(0.92, 0.75, 0.92)],
		"barril": [preload("res://arte/modelos/wine_barrel_01/wine_barrel_01_1k.gltf"), Vector3.ONE, Vector3(0.74, 0.87, 0.74)],
		"caja": [preload("res://arte/modelos/wooden_crate_01/wooden_crate_01_1k.gltf"), Vector3(1.1, 1.1, 1.1), Vector3(0.9, 0.38, 0.45)],
		"comoda": [preload("res://arte/modelos/gothiccommode_01/GothicCommode_01_1k.gltf"), Vector3(0.8, 0.8, 0.8), Vector3(0.96, 0.97, 0.46), Vector3(0, 0, -0.15)],
		"libreria": [preload("res://arte/modelos/wooden_bookshelf_worn/wooden_bookshelf_worn_1k.gltf"), Vector3(0.72, 0.9, 0.7), Vector3(0.99, 1.86, 0.41), Vector3(0, 0, -0.19)],
		"reloj": [preload("res://arte/modelos/vintage_grandfather_clock_01/vintage_grandfather_clock_01_1k.gltf"), Vector3(0.9, 0.9, 0.9), Vector3(0.56, 1.97, 0.38), Vector3(0, 0, -0.22)],
		"cuadro": [preload("res://arte/modelos/fancy_picture_frame_01/fancy_picture_frame_01_1k.gltf"), Vector3(1.4, 1.4, 1.4), Vector3(0.84, 0.64, 0.05), Vector3(0, 1.55, -0.395), Vector3(0, 1.55, -0.375)],
		"espejo": [preload("res://arte/modelos/ornate_mirror_01/ornate_mirror_01_1k.gltf"), Vector3(1.3, 1.3, 1.3), Vector3(0.63, 0.96, 0.05), Vector3(0, 1.5, -0.395), Vector3(0, 1.45, -0.375)],
		"porton": PORTON,
		"sofa": [preload("res://arte/modelos/sofa_02/sofa_02_1k.gltf"), Vector3(0.95, 0.95, 0.95), Vector3(1.7, 0.67, 0.77), Vector3(0, 0, 0.05)],
		"butaca": [preload("res://arte/modelos/modern_arm_chair_01/modern_arm_chair_01_1k.gltf"), Vector3(0.9, 0.9, 0.9), Vector3(0.74, 0.92, 0.88), Vector3(0, 0, 0.07)],
		"mesa_centro": [preload("res://arte/modelos/modern_coffee_table_01/modern_coffee_table_01_1k.gltf"), Vector3.ONE, Vector3(0.6, 0.39, 1.2)],
		"aparador": [preload("res://arte/modelos/modern_wooden_cabinet/modern_wooden_cabinet_1k.gltf"), Vector3(0.8, 0.95, 0.8), Vector3(1.95, 0.65, 0.42), Vector3(0, 0, -0.18)],
		"silla_comedor": [preload("res://arte/modelos/dining_chair_02/dining_chair_02_1k.gltf"), Vector3.ONE, Vector3(0.44, 0.97, 0.55)],
		"mesa_larga": [preload("res://arte/modelos/painted_wooden_table/painted_wooden_table_1k.gltf"), Vector3(1.0, 0.8, 0.85), Vector3(2.4, 0.77, 0.97)],
		"mesita": [preload("res://arte/modelos/side_table_01/side_table_01_1k.gltf"), Vector3(0.9, 0.9, 0.9), Vector3(0.5, 0.5, 0.42)],
		"taburete": [preload("res://arte/modelos/bar_chair_round_01/bar_chair_round_01_1k.gltf"), Vector3(0.9, 0.9, 0.9), Vector3(0.43, 0.67, 0.43)],
		"cofre": [preload("res://arte/modelos/treasure_chest/treasure_chest_1k.gltf"), Vector3(1.15, 1.15, 1.15)],
		"mesa_trabajo": [preload("res://arte/modelos/tool_cart/tool_cart_1k.gltf"), Vector3(1.2, 1.0, 1.2)],
	},
	"piedra": {
		"hoguera": [preload("res://arte/modelos/stone_fire_pit/stone_fire_pit_1k.gltf"), Vector3(0.95, 0.8, 0.95)],
		"mesa_comer": [preload("res://arte/modelos/folding_wooden_stool/folding_wooden_stool_1k.gltf"), Vector3(1.6, 1.6, 1.6), Vector3(0.84, 0.7, 0.86)],
		"estanteria": [preload("res://arte/modelos/shelf_01/Shelf_01_1k.gltf"), Vector3(0.98, 0.95, 1.2), Vector3(1.0, 1.95, 0.3), Vector3(0, 0, -0.37), Vector3(0, 0.975, -0.22)],
		"maceta": [preload("res://arte/modelos/planter_box_03/planter_box_03_1k.gltf"), Vector3(0.75, 0.6, 0.75), Vector3(0.68, 0.5, 0.48)],
		"planta": [preload("res://arte/modelos/potted_plant_04/potted_plant_04_1k.gltf"), Vector3(2.2, 2.2, 2.2), Vector3(0.35, 0.35, 0.35)],
		"estatua": [preload("res://arte/modelos/gothic_statue/gothic_statue_1k.gltf"), Vector3(0.65, 0.65, 0.65), Vector3(0.7, 1.1, 0.7), Vector3(0, 0.01, 0.26), Vector3(0, 0.55, 0)],
		"planta_grande": [preload("res://arte/modelos/potted_plant_02/potted_plant_02_1k.gltf"), Vector3(1.15, 1.15, 1.15), Vector3(0.55, 0.5, 0.55)],
		"porton": PORTON,
	},
	"hierro": {
		"banco": [preload("res://arte/modelos/mid_century_lounge_chair/mid_century_lounge_chair_1k.gltf"), Vector3(0.8, 0.8, 0.8), Vector3(0.8, 0.9, 0.94)],
		"mesa_comer": [preload("res://arte/modelos/schooldesk_01/SchoolDesk_01_1k.gltf"), Vector3(1.2, 1.0, 1.2), Vector3(0.86, 0.88, 0.66)],
		"estanteria": [preload("res://arte/modelos/steel_frame_shelves_03/steel_frame_shelves_03_1k.gltf"), Vector3(0.43, 0.6, 0.5), Vector3(1.0, 1.39, 0.36), Vector3(-0.06, 0, -0.2), Vector3(0, 0.695, -0.2)],
		"maceta": [preload("res://arte/modelos/planter_box_02/planter_box_02_1k.gltf"), Vector3(0.75, 0.9, 0.8), Vector3(0.94, 0.41, 0.37)],
		"farol": [preload("res://arte/modelos/street_lamp_02/street_lamp_02_1k.gltf"), Vector3(0.7, 0.7, 0.7)],
		"pared_puerta": [preload("res://arte/modelos/large_iron_gate/large_iron_gate_1k.gltf"), Vector3(0.78, 0.72, 1.0)],  # solo la hoja
		"lampara_techo": [preload("res://arte/modelos/lantern_chandelier_01/lantern_chandelier_01_1k.gltf"), Vector3(0.7, 0.7, 0.7), Vector3(0.5, 0.7, 0.5), Vector3(0, 2.7, 0), Vector3(0, 2.35, 0)],
		"aplique": [preload("res://arte/modelos/industrial_wall_lamp/industrial_wall_lamp_1k.gltf"), Vector3(0.9, 0.9, 0.9), Vector3(0.25, 0.39, 0.13), Vector3(0, 1.75, -0.395), Vector3(0, 1.75, -0.33)],
		"cocina": [preload("res://arte/modelos/electric_stove/electric_stove_1k.gltf"), Vector3(1.15, 1.05, 1.0), Vector3(0.6, 0.9, 0.6), Vector3(0, 0, -0.1)],
		"lampara_moderna": [preload("res://arte/modelos/modern_ceiling_lamp_01/modern_ceiling_lamp_01_1k.gltf"), Vector3(0.75, 0.75, 0.75), Vector3(0.33, 0.7, 0.33), Vector3(0, 1.82, 0), Vector3(0, 2.35, 0)],
		"escritorio": [preload("res://arte/modelos/metal_office_desk/metal_office_desk_1k.gltf"), Vector3(0.8, 0.95, 0.8), Vector3(1.6, 0.75, 0.74)],
		"porton": PORTON,
	},
}


static func tiene_textura(tipo: String, material_de: String) -> bool:
	return TEXTURAS.has(material_de) and TEXTURAS[material_de].has(tipo)


static func tiene_modelo(tipo: String, material_de: String) -> bool:
	return MODELOS.has(material_de) and MODELOS[material_de].has(tipo)


static func vestir(mat: StandardMaterial3D, tipo: String, material_de: String) -> void:
	if not tiene_textura(tipo, material_de):
		return
	var cual: Array = TEXTURAS[material_de][tipo]
	poner_textura(mat, cual[0], cual[1])


static func poner_textura(mat: StandardMaterial3D, textura: String, metros: float) -> void:
	var ruta := "res://arte/texturas/%s/" % textura
	var arm: Texture2D = load(ruta + "arm.jpg")
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = load(ruta + "color.jpg")
	mat.normal_enabled = true
	mat.normal_texture = load(ruta + "normal.jpg")
	mat.ao_enabled = true
	mat.ao_texture = arm
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.metallic = 1.0
	mat.metallic_texture = arm
	mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mat.roughness = 1.0
	mat.roughness_texture = arm
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.uv1_triplanar = true  # las piezas son cajas de muchos tamaños: la textura se proyecta y no se estira
	mat.uv1_scale = Vector3.ONE / metros


static func crear(tipo: String, material_de := "madera") -> Node3D:
	var n: Node3D = MODELOS[material_de][tipo][0].instantiate()
	n.scale = MODELOS[material_de][tipo][1]
	return n


# Una llama con el pie en el origen. Se mueve sola.
static func fuego(ancho: float, alto: float, tinte := Vector3.ONE) -> MeshInstance3D:
	var hoja := QuadMesh.new()
	hoja.size = Vector2(ancho, alto)
	hoja.center_offset.y = alto / 2.0
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://arte/fuego.gdshader")
	mat.set_shader_parameter("tinte", tinte)
	var n := MeshInstance3D.new()
	n.mesh = hoja
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n
