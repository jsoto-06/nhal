extends RefCounted
# Los textos de idiomas/ para las reglas, los catálogos y las funciones estáticas, que no tienen tr().
# "datos" rellena los huecos: uno suelto o una lista para los %s, un diccionario para los {nombre}.

static func de(id: String, datos = null) -> String:
	var t := String(TranslationServer.translate(id))
	if datos is Dictionary:
		return t.format(datos)
	return t if datos == null else t % datos


# Una frase de un diálogo: su identificador o, si lleva datos dentro, la función que la compone.
static func frase(f) -> String:
	return f.call() if f is Callable else de(f)


# Hace algo con los textos en otro idioma, sin cambiar lo que ya hay en pantalla ("" es el de este ordenador).
# Así el anfitrión contesta a cada invitado en el suyo.
static func en(idioma: String, hacer: Callable):
	var textos := TranslationServer.get_or_add_domain(&"")
	var antes := textos.get_locale_override()
	textos.set_locale_override(idioma)
	var salida = hacer.call()
	textos.set_locale_override(antes)
	return salida


# Con singular y plural; {n} es la cantidad.
static func varios(id: String, n: int) -> String:
	return String(TranslationServer.translate_plural(id, id, n)).format({"n": n})


# Un nombre del catálogo dentro de una frase: en español empieza en minúscula; en inglés se queda como está.
static func seguido(nombre: String) -> String:
	return nombre.left(1).to_lower() + nombre.substr(1) if de("formato.nombres") == "aa" else nombre
