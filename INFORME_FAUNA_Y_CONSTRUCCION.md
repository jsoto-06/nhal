# Informe final: fauna, domesticación, construcción y Superdios

22 de diciembre de 2026

## En resumen

Las tres mejoras que pediste están hechas y guardadas: los lobos se quedan en el mundo y se pueden domesticar, la construcción es mucho más completa y con Superdios se construye sin gastar nada. Las pruebas automáticas pasan. Falta que las juegues tú a fondo y probarlas con más de dos jugadores.

## Qué ha cambiado

### 1. Lobos y animales que permanecen

- Al alejarte mucho, los animales ya no se borran: se quedan dormidos y, al volver, están donde los dejaste, con sus heridas y su confianza.
- Un animal salvaje al que nadie visita en tres días de juego se marcha. Uno domesticado, nunca.
- Los animales nuevos nacen fuera de tu vista, a 45 metros o más.
- Hay manadas de tres lobos con modelo, animaciones y voces propias. De día te rodean y se van. Atacan si los provocas o de noche, y temen la hoguera.

### 2. Domesticación

- El lobo pasa por cuatro estados: salvaje, desconfiado, confiado y domesticado.
- Se gana con carne, cruda o asada, acercándote con cuidado. Hacen falta varios bocados con espera entre ellos, y a veces la rechaza.
- Ya domesticado te sigue, espera donde le digas (tecla T) y te defiende. Si cae malherido no muere: se levanta al rato, o antes si le das carne.
- El trotón usa el mismo sistema. Añadir otra especie consiste sobre todo en escribir qué come y cuánto cuesta ganársela.

### 3. Construcción

- **Menú con dibujos:** 25 piezas. Antes de colocar ves la forma real, los puntos donde encaja y si se puede poner.
- **Piezas nuevas:** escaleras, vigas, tejados inclinados, paredes de varias alturas, valla con puerta, muebles, faroles, pared de vidrio y luz tejedora.
- **Cuatro materiales:** madera, piedra, hierro y aleación de los Tejedores. Los dos últimos piden su propio martillo.
- **Progresión:** las piezas nuevas se descubren al llevar encima materiales nuevos.
- **Modificar:** se puede mejorar, reparar, cambiar una pieza por otra, girarla y quitarla recuperando el material. También se recogen cofres, mesas, camas y hogueras.
- **Estabilidad:** lo flojo se ve en amarillo y lo que está al límite, en rojo. Antes de quitar una pieza ves qué se caería.
- **Derrumbe:** lo que pierde el apoyo cae, con polvo y ruido. Los cofres de encima bajan al suelo con lo que tenían dentro.

### 4. Superdios

- Puedes colocar cualquier pieza de cualquiera de sus materiales, sin martillo, sin descubrirla y sin gastar.
- Tu mochila no cambia: ni pierde al construir ni gana al derribar.
- La estabilidad sigue funcionando.
- Al quitarlo, todo vuelve a costar.
- Solo afecta a quien lo tiene puesto, y solo puede activarlo quien abre la partida.

### Lo que no se ha tocado

La forma de crear el mundo es la misma, y tus partidas guardadas siguen valiendo. No se ha quitado ninguna función.

## Pruebas superadas

| Qué se prueba | Resultado |
|---|---|
| El juego completo y la historia de principio a fin | Bien |
| El mundo y los guardados siguen intactos | Bien |
| Animales que permanecen, lobos y domesticación | Bien |
| Construir, piezas nuevas, progresión y derrumbe | Bien |
| Superdios | Bien |
| Cofre al morir | Bien |
| Dos jugadores conectados: construir, cambiar, recoger y domesticar un lobo | Bien |

En la última pasada falló una comprobación del aviso de muerte. El fallo estaba en la prueba, que miraba la pantalla demasiado pronto si el ordenador daba un tirón; el juego estaba bien. Lo reproduje, corregí la prueba y la repetí entera dos veces sin fallos.

**Rendimiento:** en una construcción de 576 piezas, calcular qué se caería tarda unas 6 milésimas de segundo, y solo cuando miras otra pieza.

## Problemas pendientes

- **Tres o cuatro jugadores:** el juego admite cuatro, pero solo está probado con dos, y en el mismo ordenador.
- **El zip de tus amigos es antiguo.** No tiene nada de esto y no podrá conectarse con tu versión hasta que se rehaga.
- **Materiales gratis:** lo que construyas con Superdios sí da materiales si lo derribas después con Superdios apagado. Y al revés: si derribas con Superdios algo que pagaste, no recuperas nada.
- **Sonidos sin escuchar:** no puedo oírlos. Falta tu opinión sobre las voces de los lobos y el ruido del derrumbe.
- **La música y los sonidos nuevos no están guardados en git.** Son del otro chat, el de la banda sonora. Funcionan en tu ordenador, pero todavía no tienen copia en el historial del proyecto.

## Lo que todavía necesita trabajo

- **Domesticar más especies.** Hoy se puede con el trotón y el lobo.
- **Cuidar al lobo.** Una vez domesticado no pasa hambre; la comida solo sirve para ganártelo y curarlo.
- **Morir en grupo.** Quien abre la partida deja un cofre con sus cosas; a los invitados se les caen sueltas al suelo.
- **La estantería es solo decoración:** no guarda objetos.
- **La pared en pico** solo cierra tejados de dos casillas de ancho.
- **El derrumbe no hace daño** a jugadores ni animales.
- **El precio de la aleación** puede ser alto: cada roca da 2 y una pared cuesta 3. Conviene ajustarlo cuando lo juegues.

## Qué probar a mano

1. Gánate un lobo con carne, cierra el juego, vuelve a abrirlo y mira si sigue contigo.
2. Construye una casa de dos pisos con escalera y tejado.
3. Alarga un suelo en el aire hasta que salga en rojo y quita lo que lo sujeta.
4. Junto a la nave escribe `superdios`, pulsa B y construye con aleación. Escríbelo otra vez para quitarlo.
