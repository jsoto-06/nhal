# Informe final: Nhal en español y en inglés

23 de diciembre de 2026

## En resumen

Todo lo que se lee en Nhal está en español de España y en inglés, y se cambia en Configuración en cualquier momento, sin reiniciar. Si jugáis varios, cada uno lo ve en su idioma. Las partidas guardadas siguen valiendo y no ha cambiado ninguna mecánica. Falta que una persona nativa revise el inglés.

## Qué está traducido

Son unos 1.200 textos en cada idioma:

- **Menús:** principal, pausa, configuración, controles, sonido, unirse a una partida y créditos.
- **Jugar:** indicadores, avisos, mochila, fabricación, ropa, construcción y mapa.
- **Mundo:** animales, jefes, tutoriales y Guía de supervivencia, con sus vídeos en inglés.
- **Historia:** MERA, los demás personajes, misiones, diarios, estelas y los cinco finales.
- **Multijugador:** mensajes de conexión y lo que le llega a cada invitado.

No se traducen los nombres propios (Nhal, MERA, Gorm, Hiemal, Imani, Teo, Sable, Uhl), los nombres de las obras y sus autores en los créditos, ni las licencias de Godot, que se dejan como las publican.

## Cómo funciona

- La primera vez, el juego mira el idioma del ordenador: si es español, sale en español; si no, en inglés.
- El idioma que elijas se recuerda.
- Si a un idioma le faltara un texto, saldría en inglés.
- Los nombres de las teclas en los avisos cambian si cambias las teclas o usas el mando.

## Lo que se arregló en este último repaso

- **El objetivo pisaba el mapa** cuando era largo. Ahora va en su columna, encima de los dibujos.
- **Español:** quitados los usos de «le» donde toca «lo» («Lo has asustado», «No lo alcanzas») y varios textos que daban por hecho que juega un hombre.
- **Inglés:** dos frases mal construidas, un objeto que tenía dos nombres distintos (Eternal Ice) y la ortografía de Estados Unidos en todo.
- **Aviso de visita:** decía que el trotón es solo del anfitrión. Lo que es suyo son las alforjas.

## Comprobaciones

| Qué | Resultado |
|---|---|
| Los dos idiomas tienen los mismos textos, y ninguno vacío | Bien |
| No quedan frases escritas dentro del código del juego | Bien |
| Todas las pantallas, sin textos cortados ni en el otro idioma | Bien |
| Las frases de la historia y las 68 fichas, una a una | Bien |
| Tildes, eñes y signos: la letra los tiene todos | Bien |
| Ventanas de 1280 × 720, 1366 × 768 y panorámica | Bien |
| Un jugador en español y otro en inglés, en la misma partida | Bien |
| Las demás pruebas del juego | Bien |
| Velocidad, comparada con la de antes de esta etapa | Igual |
| Tu partida guardada | Intacta |

## Añadir otro idioma

Lo he ensayado con un idioma inventado, en una copia, y funciona. Son tres pasos:

1. Copiar `idiomas/en.po` con el código del idioma nuevo (por ejemplo `fr.po`) y traducirlo.
2. Apuntarlo en `project.godot`, junto a los otros dos.
3. Apuntarlo en la lista `IDIOMAS` de `nucleo/ajustes.gd`.

La prueba de idiomas revisa el nuevo sola y dice qué textos no caben. Las fichas de los tutoriales van justas de sitio: en un idioma con frases más largas habrá que acortar alguna. Los vídeos con texto saldrán en inglés hasta que se graben los suyos.

## Voces en el futuro

Ahora no hay voces: los diálogos se leen. Cada frase tiene su propio nombre (por ejemplo `historia.mera_1`), el mismo en todos los idiomas. Para doblar el juego bastaría un archivo de sonido por frase e idioma con ese nombre, y añadir la parte que los reproduce, que todavía no existe, con su volumen en Configuración.

## Lo que no se ha comprobado

- Que una persona nativa lea el inglés. Lo he escrito yo.
- Jugar entre ordenadores distintos: los jugadores de las pruebas estaban en este.
- Un mando de verdad: solo uno simulado.

## Límites conocidos

- El .zip de tus amigos es anterior a los idiomas y ya no puede entrar en tus partidas. Hace falta hacer uno nuevo.
- En los créditos no pone quién ha hecho Nhal.
- Las cantidades no llevan plural: «2 piedra», «2 Stone». Ya era así antes.

## Volver atrás

Hay un punto de restauración antes de cada etapa: `antes-idiomas` y de `antes-idiomas-2` a `antes-idiomas-6`.
