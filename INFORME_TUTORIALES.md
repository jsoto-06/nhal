# Informe final: tutoriales, guías y descubrimiento progresivo

22 de diciembre de 2026

## En resumen

Nhal enseña a jugar mientras juegas. Al empezar una partida nueva explica lo básico poco a poco, y cada vez que descubres algo por primera vez sale una ficha pequeña que dice qué es y para qué sirve. Cada jugador tiene su propio historial y todo se puede volver a leer en la Guía de supervivencia. Las 8 pruebas que pediste salen bien. Falta que lo pruebe una persona que no conozca el juego, y usar un mando de verdad.

## Qué hay ahora

- **68 fichas**, repartidas en las 13 categorías que pediste: 9 de introducción, 56 de descubrimientos y 3 que solo están en la guía (mapa, diario y pelear).
- **La introducción** sigue tu ritmo: moverte; correr, saltar y agacharte; recoger; mochila; barra rápida; indicadores; fabricar; construir y guardar. Si ya has hecho algo por tu cuenta, no te lo explica.
- **La ficha** sale a la derecha, no detiene el juego y se va sola. También se cierra con Intro.
- **Seis vídeos cortos** dentro del juego: fabricar, construir, usar una herramienta, domesticar, vestirse y usar una estación. No necesitan Internet. Si uno fallara, queda su imagen.
- **La Guía de supervivencia** está en el menú principal y en la pausa. Lo que no has descubierto no se destripa: solo dice cuántas quedan.
- **Opciones**, en la misma guía: encender o apagar las fichas, repetir la introducción y borrar el historial (pide confirmación).
- **Mando:** el juego entero se puede manejar con mando, y las fichas enseñan sus botones.

## Las reglas que pediste

- No sale nada si te atacan, acabas de recibir daño, nadas, lees un diálogo o tienes abierta la mochila o el mapa. La ficha espera.
- Entre dos descubrimientos pasan al menos 25 segundos.
- Una ficha solo cuenta como vista si ha estado en pantalla dos segundos o más.
- Si cambias una tecla en Controles, las fichas enseñan la nueva.

## Las 8 pruebas obligatorias

Las hace el propio juego, con teclas simuladas, talando árboles y cerrando y abriendo el juego de verdad.

| Prueba | Resultado |
|---|---|
| 1. Una partida nueva muestra la introducción | Bien |
| 2. La primera madera muestra su tutorial | Bien |
| 3. Volver a recoger madera no lo repite | Bien, tampoco al volver a abrir el juego |
| 4. Cerrar y abrir conserva el historial | Bien |
| 5. Un descubrimiento nuevo trae una guía nueva | Bien, con fibra y con piedra |
| 6. Se puede consultar cualquier tutorial anterior | Bien, leídos uno a uno los 67 que estaban vistos |
| 7. Cada jugador tiene su historial en multijugador | Bien, con tres jugadores en este ordenador |
| 8. Los tutoriales no bloquean el juego | Bien: con la ficha puesta se anda y se golpea |

## Lo que se arregló en este repaso

- **La guía del animal domesticado** le salía a cualquiera que pasara cerca. Ahora solo a su dueño.
- **Si el anfitrión abría la pausa o la guía, el mundo se paraba para todos.** Ahora sigue para los demás. Mientras está en el menú, el anfitrión no recibe daño.
- **Textos para quien está de visita:** decían que dormir guarda la partida, que podía lanzar la lanza y que al morir sus cosas quedan en un cofre. Para un invitado no es así, y ahora lo cuentan bien.
- **El mensaje de muerte** enseña la tecla o el botón que tengas puesto para la flecha guía; antes ponía siempre H.

## Otras comprobaciones

- Todas las pruebas anteriores del juego salen bien, y la partida guardada está intacta.
- Con el mando simulado se han probado también reparar, mejorar y cambiar piezas, colocar lo de la mano y la orden al animal.
- Los tutoriales no frenan el juego de forma apreciable. Imágenes y vídeos ocupan unos 4 MB.

## Lo que no se ha comprobado

- Un mando de verdad: solo uno simulado.
- Varios ordenadores distintos: los tres jugadores estaban en el mismo.
- Que una persona que no conoce Nhal aprenda sola. Es la prueba que más vale, y solo la puede hacer alguien de fuera.

## Límites conocidos

- El historial es de cada ordenador. Dos personas que compartan el mismo usuario de Windows comparten historial.
- Los botones del mando no se pueden cambiar.
- La pausa del anfitrión ya no detiene la partida cuando está abierta a la red, aunque no haya entrado nadie.
- Al morir, las cosas de un invitado quedan sueltas por el suelo y no tienen ficha propia; se lo dice el mensaje de muerte.

## Para volver atrás

Cada etapa tiene su punto de restauración: `antes-tutoriales` y de `antes-tutoriales-2` a `antes-tutoriales-6`.

## Para repetir las pruebas

Desde la carpeta `Nhal`:

- `pruebas/obligatorias.tscn`: las 8 pruebas, menos la 7. Se lanza dos veces.
- `pruebas/probar_tutoriales_red.sh`: la 7, con tres jugadores.
- `pruebas/tutoriales.tscn`: todas las fichas, una por una.
- `pruebas/mando.tscn`: el juego con mando.
