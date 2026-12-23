extends RefCounted
# El cuerpo: salud, hambre, sed, calor, sueño, heridas y enfermedades. Solo reglas, sin gráficos.
# Las barras van de 0 (mal) a 100 (bien). Los tiempos son segundos reales: F2 no acelera el cuerpo.

const GASTO_HAMBRE := 0.037   # de lleno a vacío en unos 45 minutos (un día y medio de juego)
const GASTO_SED := 0.055      # unos 30 minutos (un día)
const GASTO_SUENO := 0.028    # unos 60 minutos (dos días)
const PLAZO_INFECCION := 300.0
const DURA_INTOXICACION := 240.0

const Texto := preload("res://nucleo/texto.gd")

var salud := 100.0
var hambre := 80.0
var sed := 80.0
var calor := 70.0
var sueno := 100.0
var males := {}        # nombre -> segundos que lleva
var sofocado := false
var arena := 0.0      # la tormenta de arena que te llega, de 0 a 1
var insectos := false # te están picando
var causa := ""        # lo último que te ha quitado salud ("causa." + eso, en idiomas/), para decir de qué has muerto
var dios := false      # truco de pruebas (sistemas/truco_dios.gd): nada te hace daño y no tienes hambre, sed ni frío


# "c" describe dónde estás: corriendo, noche, lluvia (0 a 1), mojado, fuego y techo;
# y lo que hace tu ropa: abriga (grados) e impermeable (la parte de lluvia que no te llega, de 0 a 1).
func avanzar(d: float, c: Dictionary) -> void:
	if dios:
		salud = 100.0
		hambre = 100.0
		sed = 100.0
		calor = 70.0
		sueno = 100.0
		sofocado = false
		arena = 0.0
		insectos = false
		males.clear()
		return
	var esfuerzo := 2.0 if c.get("corriendo", false) else 1.0
	hambre = maxf(0.0, hambre - GASTO_HAMBRE * d * esfuerzo * (2.0 if males.has("parasitos") else 1.0))
	sed = maxf(0.0, sed - GASTO_SED * d * esfuerzo * (2.5 if males.has("intoxicacion") else 1.0) * (1.0 + c.get("bochorno", 0.0)))
	sofocado = c.get("bochorno", 0.0) > 0.0
	arena = c.get("arena", 0.0)
	insectos = c.get("insectos", false)
	sueno = maxf(0.0, sueno - GASTO_SUENO * d * (3.0 if males.has("fiebre_pantano") else 1.0))
	calor = move_toward(calor, temperatura_objetivo(c), 1.0 * d)

	for m in males.keys():
		males[m] += d
	if males.get("intoxicacion", 0.0) >= DURA_INTOXICACION:
		males.erase("intoxicacion")
	if maxf(males.get("corte", 0.0), males.get("quemadura", 0.0)) >= PLAZO_INFECCION and not males.has("infeccion"):
		males["infeccion"] = 0.0

	var sano := true
	if hambre <= 0.0:
		danar(0.25 * d, "hambre")
		sano = false
	if sed <= 0.0:
		danar(0.6 * d, "sed")
		sano = false
	if calor < 15.0:
		danar(0.3 * d, "frio")
		sano = false
	if arena > 0.05:  # raspa y agota, pero por sí sola no mata
		if salud > 25.0:
			danar(minf(0.4 * arena * d, salud - 25.0), "arena")
		sano = false
	if males.has("corte"):
		danar(0.35 * d, "herida")
		sano = false
	if males.has("quemadura"):
		danar(0.12 * d, "quemaduras")
		sano = false
	if sano and hambre > 30.0 and sed > 30.0 and salud > 0.0:
		salud += 0.15 * d
	salud = minf(salud, salud_max())


func temperatura_objetivo(c: Dictionary) -> float:
	var t := 30.0 if c.get("noche", false) else 70.0
	if c.get("techo", false):
		t += 15.0
	else:
		t -= 20.0 * c.get("lluvia", 0.0) * (1.0 - c.get("impermeable", 0.0))
	if c.get("mojado", false):
		t -= 25.0
	if c.get("fuego", false):
		t += 45.0
	if males.has("fiebre_pantano"):
		t -= 25.0  # escalofríos
	t -= c.get("frio_altura", 0.0)
	t += c.get("abriga", 0.0)
	return clampf(t, 0.0, 100.0)


func danar(cantidad: float, por: String) -> void:
	if dios:
		return
	salud = maxf(0.0, salud - cantidad)
	causa = por


# Lo que no está en idiomas/ (una criatura, una partida de antes) ya trae su nombre.
func texto_causa() -> String:
	var t := Texto.de("causa." + causa)
	return causa if t == "causa." + causa else t


func muerto() -> bool:
	return salud <= 0.0


# Devuelve true si es un mal nuevo (para avisar una sola vez).
func herir(mal: String) -> bool:
	if dios or males.has(mal):
		return false
	males[mal] = 0.0
	return true


func salud_max() -> float:
	return 60.0 if males.has("infeccion") else 100.0


func aguante_max() -> float:
	return 50.0 if hambre < 20.0 or sueno < 10.0 else 100.0


func factor_velocidad() -> float:
	var f := 1.0
	if males.has("fractura"):
		f *= 0.55
	if calor < 35.0:
		f *= 0.8
	return f


# Usar un objeto sobre el cuerpo (comer, beber, curar). "u" es el campo "usar" del objeto; "azar" va de 0 a 1.
# Devuelve false si no hace falta, para no gastarlo.
func usar(u: Dictionary, azar: float) -> bool:
	if u.has("cura"):
		return males.erase(u["cura"])
	var llena: bool = (u.get("hambre", 0.0) <= 0.0 or hambre >= 99.0) and (u.get("sed", 0.0) <= 0.0 or sed >= 99.0)
	if llena and not u.has("mal"):
		return false
	hambre = minf(100.0, hambre + u.get("hambre", 0.0))
	sed = minf(100.0, sed + u.get("sed", 0.0))
	if u.has("mal") and azar < u.get("prob", 1.0):
		herir(u["mal"])
	return true


# Dormir en una cama: descansas, pero pasan horas sin comer ni beber (nunca te mata).
func dormir() -> void:
	sueno = 100.0
	hambre = maxf(minf(hambre, 5.0), hambre - 15.0)
	sed = maxf(minf(sed, 5.0), sed - 20.0)
	calor = maxf(calor, 70.0)
	salud = minf(salud_max(), salud + 30.0)


func reiniciar() -> void:
	salud = 100.0
	hambre = 60.0
	sed = 60.0
	calor = 70.0
	sueno = 80.0
	males.clear()


# Lo que hay que avisar en pantalla, en palabras (no solo colores).
func estados() -> PackedStringArray:
	var lista := PackedStringArray()
	if hambre < 20.0:
		lista.append(Texto.de("estado.hambre" if hambre > 0.0 else "estado.sin_comer"))
	if sed < 20.0:
		lista.append(Texto.de("estado.sed" if sed > 0.0 else "estado.sin_beber"))
	if calor < 35.0:
		lista.append(Texto.de("estado.frio" if calor >= 15.0 else "estado.helado"))
	if sofocado:
		lista.append(Texto.de("estado.sofocado"))
	if arena > 0.05:
		lista.append(Texto.de("estado.arena"))
	if insectos:
		lista.append(Texto.de("estado.insectos"))
	if sueno < 20.0:
		lista.append(Texto.de("estado.sueno"))
	for m in males:
		lista.append(Texto.de("mal." + m))
	return lista
