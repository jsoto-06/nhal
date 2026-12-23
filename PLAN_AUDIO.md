# Nhal — Diagnóstico y plan de sonido

21 de diciembre de 2026. **Nada del juego se ha modificado ni se ha descargado ningún archivo.** Este documento espera tu aprobación.

## 1. Cómo está ahora

| Cosa | Estado |
|---|---|
| Música, ambiente, efectos, voces | No hay ninguno. Ni un archivo de audio propio |
| Único sonido | El pitido de la flecha guía (se genera dentro del juego, `interfaz/guia.gd`) |
| Canales de volumen («buses») | Solo el general de Godot |
| Ajustes de sonido | Solo «Pitido: sí/no» |
| Animales | Ya tienen estados que sirven para la música: paciendo, durmiendo, alerta, huyendo, embistiendo. Los jefes: escondido, persiguiendo, aviso, embistiendo, en la concha |
| Regiones | Pantano, Montañas, Desierto, Cumbres y El Corazón ya se pueden detectar. Falta separar bien Costa y Bosque |
| Clima | Lluvia y nieve/ventisca. **No hay truenos ni tormentas** |
| Agua | Mar, río y lagos; se puede nadar. **No hay cascadas** |
| Interiores | La cueva de El Corazón y los refugios que construyes |
| Voces | No hay; los diálogos son texto |

Como se parte de cero, no hay nada que duplicar ni que romper.

**Consecuencias para tu lista:** cascadas no tendrá sonido porque no existen. Los truenos puedo ponerlos como sonido lejano cuando llueve fuerte, sin rayos visibles. El canal «Diálogos» lo dejo preparado, pero **sin control en los ajustes** hasta que haya voces (no quieres botones decorativos).

## 2. Licencias (comprobado hoy en las páginas oficiales)

| Fuente | ¿Sirve para vender en Steam? | Condiciones |
|---|---|---|
| **Sonniss GDC** (paquete gratis) | Sí, sin citar | No revender los sonidos sueltos; prohibido usarlos para entrenar IA. Son descargas grandes |
| **Freesound** | Solo CC0 y CC BY | CC BY obliga a citar al autor. **CC BY-NC no.** Se revisa sonido a sonido. Pide cuenta para descargar (la creas tú) |
| **Pixabay** | Sí, sin citar | No es CC0; no garantizan que el autor tuviera los derechos. Guardo prueba de cada uno |
| **Kenney** | Previsiblemente (CC0) | Su página no se dejó comprobar; se revisará en cada paquete antes de usarlo |
| **Suno** | Sí, con condiciones (abajo) | |

### Suno, lo que debes saber antes de pagar

- El plan gratis **no permite uso comercial**. Hace falta **Pro (10 $/mes, 20 descargas al mes)** o superior.
- Solo vale comercialmente lo que **descargas** mientras pagas. Ese derecho sigue aunque luego canceles.
- **Riesgos reales:** Suno no garantiza que las canciones tengan derechos de autor (otra persona podría usar algo parecido y quizá no puedas impedirlo). Universal y Sony tienen juicios abiertos contra Suno, sin sentencia. No encontré nada en sus condiciones que hable expresamente de videojuegos; la parte de garantías no la pude leer entera: léela antes de pagar.
- **Steam obliga a declarar** en la ficha de la tienda que la música está hecha con IA.
- Alternativa si no quieres esos riesgos: música CC0 ya hecha (menos identidad propia) o encargarla a un compositor (cuesta más).

La suscripción y el pago los haces tú. Yo preparo cada descripción y tú generas, escuchas y eliges.

Fuentes: [condiciones de Suno](https://suno.com/terms) · [precios](https://suno.com/pricing) · [Pixabay](https://pixabay.com/service/license-summary/) · [Freesound](https://freesound.org/help/faq/) · [Sonniss](https://sonniss.com/gdc-bundle-license/)

## 3. Música: 20 composiciones (caben en un mes de Suno Pro)

Todas instrumentales, sin nombrar artistas ni obras. Hilo común para que suenen a un mismo planeta: un motivo de cuatro notas, voces sin palabras muy lejanas y un instrumento «de cristal».

| # | Pieza | Idea para Suno (se afina en la etapa 2) |
|---|---|---|
| 1 | Menú principal | slow cinematic ambient, vast alien sky, glass harmonics, wordless distant choir, four-note motif |
| 2 | Costa del Naufragio | calm ambient, soft bowed strings, hang drum, slow tide feeling, hopeful loneliness |
| 3 | Bosque de Lumen | gentle bioluminescent forest, celesta, wooden flute, shimmering pads, wonder |
| 4 | Pantano del Velo | murky ambient, low clarinet, detuned marimba, breathing drones, unease |
| 5 | Montañas Hendidas | wide open ambient, low horns, frame drum heartbeat, ancient stone |
| 6 | Desierto de Vidrio | sparse shimmering ambient, bowed glass, dry plucked strings, heat haze |
| 7 | Cumbres Blancas | fragile icy ambient, high strings, soft bells, thin air, long silences |
| 8 | El Corazón | deep subterranean, slow pulse, choir clusters, sacred and alien |
| 9 | Exploración nocturna | very quiet night ambient, soft piano fragments, warm low drone |
| 10 | Lugares desconocidos | mysterious, sparse bells, unresolved chords, lots of space |
| 11 | Descubrimiento (corta) | short rising reveal, strings and glass, awe |
| 12 | Amenaza cercana | tense low drone, ticking percussion, no melody, slowly rising |
| 13 | Detectado | urgent ostinato, pulsing strings, restrained drums |
| 14 | Combate | intense hybrid percussion, driving low strings, loopable |
| 15 | Jefe | massive drums, brass swells, distorted choir, loopable |
| 16 | Jefe final (El Coro) | overwhelming choir, four-note motif turned dissonant |
| 17 | Momento narrativo | intimate solo cello and piano, memory, regret |
| 18 | Gran acontecimiento | epic swell, full ensemble, four-note motif resolved |
| 19 | Victoria (corta) | short warm resolution, strings and bells |
| 20 | Derrota (corta) | short falling phrase, low strings, fading breath |

No habrá música sin parar: suena una pieza y después quedan entre 1 y 4 minutos solo con ambiente.

## 4. Cómo se decide qué suena

| Estado | Cuándo | Qué se oye |
|---|---|---|
| Calma | Nada peligroso cerca | Ambiente y, a ratos, la música de la región |
| Misterio | Cerca de ruinas o en lugar sin descubrir | Menos música, notas inquietantes |
| Amenaza cercana | Depredador o jefe cerca que **no** te ha visto | Tensión suave |
| Detectado | Ese animal está en alerta mirándote | Más intensidad |
| Combate | Está embistiendo o te ha golpeado / le has golpeado | Música de combate o de jefe |
| Superado | Unos segundos sin peligro | Baja poco a poco y vuelve el ambiente |

- Rastrillos, crías, trotones tranquilos y animales domados **nunca** activan peligro.
- Unos segundos de margen antes de bajar, para que la música no salte de un lado a otro.
- Funciona igual para el invitado en red, sin cambiar lo que se envían los ordenadores.

## 5. Ambiente y efectos

- **Ambiente** por capas: región, día/noche, lluvia, viento, altura, distancia al agua y bajo techo o cueva (con eco).
- **Pasos** según el suelo: hierba, arena, piedra, madera, nieve, barro y agua.
- **Jugador:** correr, saltar, caer, nadar, cansancio, recoger, talar, picar, fabricar, construir, cofres, puertas, herramientas.
- **Criaturas** (trotón, rastrillo, tigre, mandíbula y los seis jefes): sonidos propios, colocados en 3D. Las alienígenas se hacen mezclando y deformando grabaciones reales con licencia.
- **Mundo:** ruinas, piedras que zumban, consola de MERA, nave varada, Fiebre.

## 6. Cómo se construye

```
audio/
  music/  ambience/  sfx/  voices/
  documentation/AUDIO_ASSET_LICENSES.md   (autor, fuente, licencia, URL, fecha y prueba)
  audio.gd      gestor único: volúmenes, límite y prioridad de sonidos, efectos 3D
  musica.gd     región + peligro, con fundidos suaves
  ambiente.gd   capas de ambiente
```

- Canales: General, Música, Ambiente, Efectos, Criaturas, Interfaz, Diálogos.
- Ajustes: pestaña de sonido con un control por canal, guardada junto a tus otros ajustes (no en la partida).
- Música y ambiente en OGG leídos poco a poco; efectos cortos en WAV. Máximo de unos 32 sonidos a la vez.
- El .zip para amigos crecerá aproximadamente 130 MB (hoy 206 MB). Es una estimación.
- En los archivos del juego solo se añaden líneas que avisan «aquí suena algo». No se toca generación del mundo, identificadores, guardados ni multijugador. `export_presets.cfg` no cambia.

## 7. Etapas (cada una la pruebas y la apruebas antes de seguir)

| Etapa | Qué recibes | Qué haces tú |
|---|---|---|
| 1 | Canales, gestor de sonido y controles de volumen que se guardan | Probar los ajustes |
| 2 | Las 20 descripciones finales para Suno | Suscribirte y generar; empezar por menú y Costa |
| 3 | Lista de sonidos concretos, con enlace y licencia | Aprobar las descargas |
| 4 | **Costa completa**: música, ambiente, pasos y agua | Jugarla y decir si ese es el tono |
| 5 | Peligro y combate, con animales y el primer jefe | Probarlo |
| 6 | Las demás regiones | Probarlo |
| 7 | Resto de efectos, ecos y jefes | Probarlo |
| 8 | Prueba de todas las transiciones, rendimiento (60 FPS) y .zip nuevo | Partida completa |

Antes de cada etapa creo un punto de restauración. Las pruebas automáticas comprobarán que cada estado elige la música correcta; **cómo suena solo puedes juzgarlo tú**: yo no puedo oír.

## 8. Lo que necesito que decidas

1. ¿Música con Suno Pro aceptando los riesgos del apartado 2, o buscamos otra vía?
2. ¿Apruebas empezar por la etapa 1?
