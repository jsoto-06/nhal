extends Node
# El reloj del mundo. Un día entero dura 30 minutos reales: 20 de día y 10 de noche.

const SEGUNDOS_POR_DIA := 1800.0

var hora := 8.0          # de 0 a 24
var escala := 1.0        # 1 = tiempo normal; para pruebas se acelera
var activo := false      # solo avanza mientras hay una partida en marcha


func _process(delta: float) -> void:
	if activo:
		avanzar(delta)


func avanzar(segundos: float) -> void:
	hora = fposmod(hora + segundos * escala * 24.0 / SEGUNDOS_POR_DIA, 24.0)


# Ángulo del sol en su recorrido: 0 al mediodía, ±π a medianoche.
func angulo() -> float:
	return (hora - 12.0) / 24.0 * TAU


# De -0,33 (medianoche) a 1 (mediodía). Por encima de 0 es de día: 16 de las 24 horas del reloj.
func altura_sol() -> float:
	return clampf((cos(angulo()) + 0.5) / 1.5, -1.0, 1.0)


func es_de_dia() -> bool:
	return altura_sol() > 0.0


func texto_hora() -> String:
	return "%02d:%02d" % [int(hora), int(fposmod(hora, 1.0) * 60.0)]
