# Auditoría de rendimiento

23 de diciembre de 2026. La auditoría se hizo sin cambiar el juego. El informe final va primero; la auditoría y cada etapa, después.

Equipo: RTX 2080, Ryzen 5 9600X, 16 GB, ventana de 1920 × 1080, calidad Alta, sin el límite de 60 de la pantalla. Para ir a 60 imágenes por segundo, cada imagen tiene que tardar menos de 16,7 ms (milésimas de segundo).

## Informe final

El juego original y el de ahora, medidos el mismo día, en el mismo ordenador y con la misma prueba. Es una copia de tu partida con 1.277 piezas. Calidad Alta, 1920 × 1080, sin el límite de la pantalla.

| Sitio | Imágenes/s al principio | Ahora |
|---|---|---|
| **Tu partida, con sus 104 animales** | **9** | **176** |
| **60 animales cerca** | **6** | **163** |
| **La misma partida, con un invitado en red** | **6** | **151** |
| Construir en tu partida | 158 | 194 |
| Tu partida, sin animales | 169 | 191 |
| Tu partida de noche, sin animales | 166 | 182 |
| Casa pequeña | 218 | 242 |
| Casa de dos plantas, por dentro | 175 | 184 |
| Casa de dos plantas, por fuera | 175 | 190 |
| Exterior con vegetación | 218 | 234 |
| Bosque denso | 176 | 187 |
| Explorar corriendo | 207 | 228 |
| Tres casas y tres jugadores simulados | 233 | 242 |

Una misma medida varía hasta un 5 % de una vez a otra.

**Otras calidades, en tu partida con sus animales:** en Media, de 7 a 197. En Baja, de 27 a 278.

**El objetivo, 60 imágenes por segundo estables:** cada imagen tiene que tardar menos de 16,7 ms. En un minuto seguido en tu partida con sus animales, la más lenta tardó 16,6. La memoria no creció.

**Los parones** (cálculos sueltos, en tu partida):

| Qué | Al principio | Ahora |
|---|---|---|
| Mirar otra pieza al construir | 14,5 ms | 0,4 ms |
| Repasar el color de las piezas, cada 3 s | 6,1 ms | 0,5 ms |
| La lluvia sobre la obra, cada segundo | 2,1 ms | 0,5 ms |
| La imagen más lenta al construir | 43,8 ms | 19,8 ms |

**Reglas que pusiste:** no se ha quitado ningún objeto, modelo, luz ni sombra, ni se ha acortado la vista. El mundo se genera igual. Tus partidas cargan igual. Pasan las 28 pruebas y, aparte, las de choques, árboles, mando, multijugador y tu partida más reciente.

**Lo que ha costado:**
- El juego usa más memoria del ordenador en tu partida: de 413 a 676 MB. La de la tarjeta gráfica pasa de 1,9 a unos 2 GB, de los 8 que tiene.
- Cambia la versión de red: todos los que jueguen juntos necesitan la misma copia del juego.

**Lo que queda:**
- Al construir, alguna imagen suelta todavía pasa de 16,7 ms (hasta 19,8).
- Lo que más pesa ahora en tus casas son las 77 lámparas, cerca de 1 ms. Bajarlo cambiaría la luz.

**Sin comprobar:** ordenadores más modestos, y jugar por internet entre dos casas. La red se ha medido con dos juegos en este ordenador.

**No se ha hecho, y por qué:**
- Iluminación precalculada: las casas las construye el jugador y el sol se mueve.
- Quitar sombras a objetos pequeños: ganaba como mucho 0,2 ms.

El detalle de cada etapa está más abajo.

## La auditoría, en resumen

**Lo que hunde el juego son los animales, no la casa.** En una copia de tu partida, junto a tus casas (1.277 piezas), el juego va a **174 imágenes por segundo sin animales y a 7 con los 104 animales que hay despiertos** alrededor. Se nota en casa porque es donde más animales se han ido juntando y donde más rato pasas.

Cada animal comprueba 60 veces por segundo si choca con el suelo, y el motor de choques que usa el juego es muy lento haciéndolo. Cuando no le da tiempo, repite el trabajo atrasado hasta 8 veces por imagen, y por eso no baja poco a poco: se hunde de golpe.

Hay además tirones más pequeños al construir, al explorar y con obras muy grandes.

## Los sitios medidos

| Sitio | Imágenes/s | Tiempo por imagen | El 1 % peor | Preparar el dibujo (CPU) | Tarjeta gráfica (GPU) | Dibujos + sombras | Luces |
|---|---|---|---|---|---|---|---|
| Casa pequeña | 221 | 4,5 ms | 8,1 ms | 0,8 ms | 4,1 ms | 1.049 + 796 | 5 |
| Casa de dos plantas, por dentro | 176 | 5,7 ms | 10,4 ms | 1,2 ms | 5,3 ms | 1.522 + 1.656 | 28 |
| Casa de dos plantas, por fuera | 176 | 5,7 ms | 8,7 ms | 2,0 ms | 5,2 ms | 2.047 + 2.348 | 28 |
| Exterior con vegetación | 219 | 4,6 ms | 8,9 ms | 0,7 ms | 4,2 ms | 958 + 615 | 2 |
| Bosque denso | 174 | 5,7 ms | 10,7 ms | 0,8 ms | 5,3 ms | 884 + 493 | 2 |
| Tres casas y tres jugadores más (simulados) | 233 | 4,3 ms | 9,2 ms | 1,0 ms | 3,9 ms | 2.210 + 2.760 | 31 |
| **60 animales cerca** | **6** | **173 ms** | **213 ms** | 4,5 ms | 38 ms | 1.158 + 1.006 | 2 |
| **Tu partida, sin animales** | 174 | 5,7 ms | 7,9 ms | 2,0 ms | 5,2 ms | 3.023 + 7.586 | 77 |
| **Tu partida, con sus animales** | **7** | **143 ms** | **159 ms** | 5,9 ms | 30 ms | 3.468 + 8.132 | 77 |

Solo una luz hace sombra a la vez: el sol o la luna. Las lámparas no hacen sombra.

Memoria: el juego usa entre 460 y 660 MB de RAM, y entre 1,4 y 1,9 GB de los 8 GB de la tarjeta gráfica. No es un problema.

## La causa, comprobada

En tu partida, quitando una cosa cada vez:

| Prueba | Imágenes/s |
|---|---|
| Todo como está | 7 |
| Animales sin moverse | 125 |
| Animales sin dibujar | 26 |
| Animales sin gestos | 9 |

Con 60 animales, chocar con el suelo cuesta 22,6 ms en cada paso, y hay 60 pasos por segundo: no cabe. Pensar qué hacen cuesta solo 0,14 ms.

**Ensayo en una copia aparte:** Godot trae otro motor de choques, llamado Jolt. Con solo cambiarlo:

| | Ahora | Con Jolt |
|---|---|---|
| Tu partida, con sus animales | 7 | 109 |
| 60 animales cerca | 6 | 119 |

Falta comprobar que con Jolt se siga andando, subiendo escaleras, abriendo puertas y cayendo igual que ahora.

## Los tirones

| Cuándo | Qué pasa | Cuánto tarda |
|---|---|---|
| Aparece el primer animal de una especie | Se lee su modelo del disco en ese momento | 211 ms con los trotones |
| Construir y mirar otra pieza, en tu partida | Se copia la obra entera para calcular qué se caería | 14,5 ms (imágenes de hasta 28 ms) |
| Poner o quitar una pieza, en tu partida | Se recalcula la firmeza de todo | 6 ms, más lo anterior |
| Cada 3 segundos, en tu partida | Se repasa el color de todas las piezas, aunque no hayan cambiado | 6 ms (hasta 9) |
| Cada segundo cuando llueve, en tu partida | Se repasa qué madera se moja | 2 ms (hasta 6) |
| Correr por el mapa | Se monta un trozo nuevo del mundo | 7 u 8 ms |
| Guardar | Cada 5 minutos | 4 o 5 ms (hasta 9) |

En las casas aparece también, al empezar a mirar, algún tirón suelto de 20 a 70 ms. Todavía no sé qué lo causa.

## Lo que cuestan las casas

En tu partida, sin animales, quitando una cosa cada vez de los 5,8 ms que tarda la imagen:

| Sin… | Se ahorra |
|---|---|
| Todas las construcciones | 1,8 ms |
| Muebles, con sus lámparas | 1,7 ms |
| Las luces de las casas | 1,1 ms |
| Campo y árboles | 1,1 ms |
| Las sombras del sol | 0,9 ms |
| Las sombras de las casas | 0,4 ms |
| Los cristales | 0,3 ms |

Cada pieza se dibuja por separado y con su propio material; por eso, con tus casas a la vista, se pasa de unos 1.700 dibujos a más de 10.000, contando sombras. De noche son 16.000 y va igual: 169 imágenes por segundo. En tu equipo todavía cabe de sobra. En uno más modesto pesaría más.

## Lo que ya está bien

- Hierba, árboles y piedras ya se dibujan en grupos.
- El mundo ya se carga por trozos y en segundo plano.
- Las lámparas ya se apagan con la distancia.
- Los animales a más de 90 metros ya no se mueven ni gesticulan.
- Las colisiones de los muebles ya son cajas sencillas.

## Plan

Cada etapa se mide antes y después con esta misma prueba, y se queda solo lo que mejore.

1. **El hundimiento por los animales.** Cambiar el motor de choques y comprobar jugador, escaleras, puertas, derrumbes, jefes y partida en red. No se quita ningún animal.
2. **Los tirones.** Modelos de animales leídos de antemano; calcular lo que se caería sin copiar la obra; repasar el color solo de lo que cambia; montar los trozos sin parones; averiguar el tirón suelto de las casas.
3. **Las casas.** Agrupar piezas iguales, quitar la sombra a lo diminuto o lejano y no dibujar las habitaciones tapadas. Es donde menos se gana en tu equipo: como mucho 1,8 ms.
4. **El exterior.** Menos detalle con la distancia en árboles, rocas y animales, sin acortar lo que se ve.
5. **Repaso final** e informe con el antes y el después de cada sitio.

**No recomiendo la iluminación precalculada:** las casas las construye el jugador, se pueden cambiar en cualquier momento y el sol se mueve. Habría que recalcularla cada vez.

## Lo que no se ha medido

- Una partida en red de verdad con muchos animales: los otros jugadores eran simulados.
- Calidades Media y Baja, y ordenadores más modestos.
- El juego a pantalla completa, con el límite de 60: se ha medido sin límite para ver el margen.

## Repetir las medidas

```
..\godot\Godot_v4.8-stable_win64_console.exe --path . --resolution 1920x1080 res://pruebas/rendimiento.tscn -- --sitio=casa_grande --causas --costes
```

Los sitios están apuntados al principio de `pruebas/rendimiento.gd`.

## Etapa 1, hecha: otro motor de choques

El único cambio en el juego es una línea en `project.godot`, que elige Jolt. Punto de restauración: `antes-rendimiento-1`.

| Sitio | Antes | Después |
|---|---|---|
| **Tu partida, con sus 104 animales** | **7** imágenes/s | **110** |
| **60 animales cerca** | **6** | **123** |
| Casa pequeña | 221 | 224 |
| Casa de dos plantas, por dentro | 176 | 175 |
| Casa de dos plantas, por fuera | 176 | 181 |
| Exterior con vegetación | 219 | 219 |
| Bosque denso | 174 | 174 |
| Tres casas y tres jugadores simulados | 233 | 232 |
| Explorar corriendo | 201 | 212 |
| Construir en tu partida | 151 | 159 |

En tu partida con animales, el 1 % peor de las imágenes pasa de 159 ms a 15,5 ms. Mover los animales cuesta 1,2 ms por paso; antes, 21,5.

**Partida en red de verdad** (dos juegos en este ordenador, tu partida con los 104 animales): el anfitrión va a 95 imágenes por segundo. No hay medida de antes para comparar. El invitado recibe las 1.277 piezas y los 40 animales más cercanos, que es el tope de siempre.

**Se choca igual que antes.** `pruebas/choques.tscn` mide lo mismo con los dos motores: andar, correr, saltar, caer, cuestas, paredes, escalera, cámara, puntería al construir, animales contra la casa y suelo picado. Las únicas diferencias son de 2 cm en dónde se paran el lobo y el tigre, y de 10 cm en la cámara.

Siguen ahí los tirones de la tabla de arriba (187 ms al aparecer los primeros trotones; hasta 29 ms al construir): son la etapa 2.

Visto de paso, sin cambiar: con 40 animales cerca, cada aviso al invitado ocupa más de tres veces lo que cabe en un envío de red. En este ordenador llega bien; por internet podría perderse alguno y verse a los animales a saltitos.

## Etapa 2, hecha: los tirones

Punto de restauración: `antes-rendimiento-2`. Medido en una copia de tu partida (1.277 piezas), salvo explorar.

| Qué | Antes | Después |
|---|---|---|
| Aparece el primer trotón al explorar | 187 a 211 ms | no se nota: la peor imagen de todo el recorrido, 11 a 13 ms |
| Mirar otra pieza al construir | 14,4 ms | 0,4 ms |
| Poner una pieza (recalcular la firmeza) | 6,2 ms | 1,1 ms de media |
| Quitar una pieza (recalcular lo que cae) | más de 6 ms | 0,4 ms |
| Repasar el color, cada 3 s | 5,9 ms | 0,5 ms |
| La lluvia sobre la obra, cada segundo | 2,2 ms | 0,5 ms |
| Construir: el 1 % peor de las imágenes | 16,4 a 18,2 ms | 9,2 a 10,7 ms |
| Explorar: el 1 % peor de las imágenes | 6,5 a 10 ms | 6,3 a 6,6 ms |

Las imágenes por segundo de media casi no cambian (construir, de 159 a 170): esta etapa quita parones, no da más velocidad.

**Cómo:**
- Los modelos de los animales se leen en segundo plano mientras carga la partida, y se quedan en memoria. La carga tarda lo mismo. Cuesta unos 200 a 350 MB más de memoria de la tarjeta gráfica, que llega como mucho a 2 de sus 8 GB.
- Al construir se recalcula solo lo que rodea a la pieza, no la obra entera.
- El color se repasa solo en las piezas que han perdido vida, y la lluvia solo mira la madera al aire libre.
- Cada trozo nuevo del mundo se monta en dos imágenes seguidas en vez de en una.

**Da lo mismo que antes, comprobado con tu partida:** qué se caería (320 piezas), dónde encaja cada pieza (320 casos), 60 piezas quitadas y la firmeza de todas las que quedan. Además, `pruebas/piezas.tscn` hace 500 cambios al azar y los compara con recalcularlo todo.

**El tirón suelto de las casas no lo causa la casa.** Pasa una vez en cada arranque, unos segundos después de empezar, mires donde mires: la tarjeta gráfica baja de golpe su trabajo durante 0,1 segundos y las imágenes tardan unos 15 ms. No llega a bajar de 60.

**Animales en red:** los 40 animales de cada aviso ocupaban 4.632 bytes y ahora 1.236; caben en un solo envío (1.392). Por eso cambia la versión de red: todos los que jueguen juntos necesitan la misma copia del juego.

**Lo que queda:**
- En 2 de las 6 mediciones de construir salió una imagen suelta de unos 60 ms que no viene de los guiones ni del dibujo del juego. No se ha repetido en las cuatro últimas y no sé qué la causa.
- Mejorar una pieza de material o cambiarla por otra sigue recalculando la obra entera (unos 7 ms en tu partida, solo al pulsar).
- La red por internet, entre dos casas, sigue sin probarse.

## Etapa 3, hecha: las casas

Punto de restauración: `antes-rendimiento-3`. "Antes" es como quedó tras la etapa 2.

| Sitio | Imágenes/s antes | Después | Dibujos + sombras antes | Después |
|---|---|---|---|---|
| **Tu partida, con sus 104 animales** | 109 | **138** | 3.488 + 7.524 | 1.712 + 2.954 |
| Construir en tu partida | 170 | 190 | 3.017 + 7.606 | 1.320 + 2.895 |
| Tu partida de noche, sin animales | 169 | 185 | 2.984 + 13.088 | 1.337 + 5.801 |
| Tu partida, sin animales | 174 | 185 | 3.023 + 7.586 | 1.345 + 2.920 |
| Casa pequeña | 220 | 226 | 1.041 + 799 | 600 + 762 |
| Casa de dos plantas, por dentro | 173 | 178 | 1.522 + 1.664 | 958 + 1.011 |
| Casa de dos plantas, por fuera | 176 | 179 | 2.055 + 2.348 | 1.334 + 1.131 |
| Tres casas y tres jugadores simulados | 232 | 237 | 2.228 + 2.756 | 1.419 + 1.360 |
| Exterior y bosque (sin casas) | 219 y 174 | 219 y 174 | igual | igual |

Las diferencias de 2 o 3 imágenes por segundo entran en lo que varía una medida de otra. De noche, el antes es el de la auditoría.

**Qué se ha hecho:**
- Las piezas iguales comparten forma y material, y la tarjeta gráfica las dibuja juntas. Una pieza estropeada pasa a un material más oscuro, sin afectar a las demás.
- No se dibuja lo que queda detrás de suelos, techos y paredes macizas. Las ventanas, puertas y cristales no tapan nada. Es una línea en `project.godot`.

**No se pierde nada a la vista.** Con el juego parado se hizo la misma foto con y sin esconder lo tapado, desde 60 puntos de tu partida y otros 60 de la casa de dos plantas: ni un punto distinto. La prueba comprueba además que sabe ver una diferencia.

**Un fallo de la etapa 2, corregido aquí:** al cargar una partida, los muebles estropeados salían como nuevos hasta que volvían a gastarse. Era solo el color.

**Medido y descartado:**
- Quitar la sombra a los objetos pequeños: con todas las casas sin sombra se ganarían como mucho 0,2 ms. No compensa perderla.
- Las lámparas cuestan cerca de 1 ms en tu partida, con 77 encendidas a la vez. Bajarlo cambiaría la luz de las casas, así que no se han tocado.

## Etapa 4, hecha: el exterior

Punto de restauración: `antes-rendimiento-4`. "Antes" es como quedó tras la etapa 3.

| Sitio | Imágenes/s antes | Después | Triángulos antes | Después |
|---|---|---|---|---|
| **Tu partida, con sus 104 animales** | 138 | **177** | 6,9 millones | 6,2 |
| Tu partida, sin animales | 185 | 196 | 4,2 | 3,8 |
| Explorar corriendo | 211 | 230 | 3,6 | 2,3 |
| Bosque | 174 | 190 | 4,2 | 2,6 |
| Exterior | 219 | 230 | 3,2 | 2,0 |
| Casa pequeña | 226 | 246 | 2,9 | 1,9 |
| Casa de dos plantas, por dentro y por fuera | 178 y 179 | 183 y 189 | 3,7 y 4,2 | 2,8 y 3,2 |
| Tres casas y tres jugadores simulados | 237 | 238 | 4,9 | 3,9 |

Una misma medida varía hasta un 5 % de una vez a otra: el bosque ha dado de 169 a 178 antes y de 186 a 193 después.

**Qué se ha hecho:**
- **Animales:** a menos de 20 m mueven las patas en cada imagen. De 20 a 45 m, 30 veces por segundo; de 45 a 90 m, 20; fuera de la vista, 10. Siguen avanzando igual de suave. Es lo que más gana.
- **Árboles, rocas y hierba:** se agrupan por cuadros de 32 m en vez de 64. El detalle completo llega ahora con seguridad hasta unos 67 m; antes, hasta unos 45.
- **Matas de bayas y piedras:** se dibujaban enteras a cualquier distancia. Ahora tienen versiones más sencillas para lejos.
- **Hierba:** no se manda a dibujar la que ya había encogido hasta desaparecer.

**No cambia el mundo.** En 10 trozos comparados, los 5.956 dibujos de árboles, rocas y plantas están en el mismo sitio y con el mismo tamaño que antes. La distancia de visión es la misma.

**Coste:** los cuadros más pequeños son más dibujos por imagen (en el exterior, de 957 a 1.266) y una décima de milésima más de procesador. Compensa en todos los sitios medidos.

**Medido y descartado:**
- Acercar a 75 m el cambio de los árboles a su versión sencilla: solo 0,1 ms, y acercaría el cambio y quitaría sombras lejanas.
- Esconder del todo los dibujos antiguos, ya encogidos a cero: no gana nada.
