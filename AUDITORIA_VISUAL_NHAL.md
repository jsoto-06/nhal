# Auditoría visual y técnica de Nhal

Fecha: 21 de diciembre de 2026. Trabajo de solo lectura: este informe es el único archivo nuevo.

**Cómo leerlo.** Cada dato lleva su tipo cuando puede haber duda:

- ✅ **Comprobado:** lo he visto en el código, en los datos, en una captura o en una medición.
- 📐 **Estimación:** cálculo o deducción mía, sin medir.
- 💡 **Recomendación:** lo que yo haría.

---

## 0. Resumen

- ✅ El juego es funcionalmente grande, pero visualmente es una **maqueta**: todo son figuras básicas (cajas, esferas, cilindros, cápsulas) de color liso. No hay ningún modelo, textura, animación de esqueleto ni sonido.
- ✅ El rendimiento tiene mucho margen en tu equipo: 351 imágenes por segundo de media en calidad alta a 1080p.
- ✅ Hay un defecto visible: **un rectángulo pálido flotando en el cielo** (capturas [1_manana](capturas/1_manana.png), [2_bosque](capturas/2_bosque.png), [18_guardian](capturas/18_guardian.png)). 📐 Casi seguro es la sala del Corazón, construida a 200 m de altura, que se ve desde fuera (coinciden posición y tamaño).
- ✅ La cámara se mete dentro de las copas de los árboles y tapa la pantalla ([2_bosque](capturas/2_bosque.png), [17_manada](capturas/17_manada.png)).
- ✅ Del documento de diseño faltan el jefe Madre Polilla, 8 de las 12 especies de animales, las cuevas, las olas, el viento en la vegetación, la niebla volumétrica y la iluminación indirecta.
- 💡 La renovación debe respetar la forma del terreno y el orden en que se generan árboles y objetos; si cambian, las partidas guardadas se descuadran (apartado 10).

---

## 1. Arquitectura del proyecto

### Carpetas (✅)

| Carpeta | Contenido |
|---|---|
| raíz | `project.godot`, `principal.tscn`, `principal.gd`, `DISEÑO.md`, `README.md`, `jugar.bat`, `export_presets.cfg` |
| `nucleo/` | `ajustes.gd`, `guardado.gd`, `red.gd` (multijugador), `reloj.gd` |
| `mundo/` | `mundo.gd`, `terreno.gd`, `trozo.gd`, `edificio.gd`, `historia.gd`, `fauna.gd` |
| `entidades/` | jugador, avatar, visitante, criaturas, jefes, cofre, cama, estación, puerta, objeto suelto, punto de historia |
| `sistemas/` | inventario, objetos, recetas, construcción, necesidades, sentidos, misiones |
| `interfaz/` | `interfaz.gd`, `panel_inventario.gd`, `dialogo.gd` |
| `datos/` | `criaturas.json`, `historia.json`, `objetos.json`, `piezas.json`, `recetas.json` |
| `pruebas/` | pruebas automáticas, capturas y mediciones |
| `capturas/` | imágenes del juego |

✅ No existe la carpeta `recursos/` (modelos, texturas, sonidos) que prevé el documento de diseño, ni `CREDITOS.md`. El diseño habla de datos en `.tres`; en realidad son `.json`.

### Escenas (✅)

Solo hay **una escena**: `principal.tscn` (un nodo con `principal.gd`). No hay escenas secundarias: menús, mundo, personajes y objetos se construyen desde el código. Para una renovación esto significa que **no se puede retocar nada visualmente desde el editor**; hay que cambiar el código o pasar piezas a escenas.

### Sistemas del mundo 3D (✅)

- `mundo/mundo.gd`: cielo, sol, luna, niebla, agua, lluvia, cápsula, carga de trozos.
- `mundo/terreno.gd`: altura del suelo en cada punto.
- `mundo/trozo.gd`: suelo, choque y vegetación de cada cuadrado de 64 m.
- `mundo/historia.gd`: lugares de la historia, personajes y la sala del Corazón.
- `mundo/fauna.gd` y `entidades/`: animales y jefes.
- `mundo/edificio.gd`: construcciones.

### Dependencias (✅)

Ningún recurso externo ni complemento. Solo Godot. La letra del título usa una fuente instalada en Windows (Palatino Linotype o similar, `interfaz/interfaz.gd`).

---

## 2. Configuración de Godot

✅ **Versión:** 4.8 estable (`4.8.stable.official.6b1d9928d`), programado en GDScript.
✅ **Motor gráfico:** Forward+ sobre Vulkan 1.4.

✅ **Calidad** (`nucleo/ajustes.gd`, `mundo/mundo.gd`):

| | Baja | Media (por defecto) | Alta |
|---|---|---|---|
| Suavizado de bordes (MSAA) | no | 2x | 4x |
| Radio de mundo visible | 3 trozos (192 m) | 4 (256 m) | 5 (320 m) |
| Alcance de las sombras del sol | 70 m | 110 m | 160 m |

✅ **Resolución:** base 1280×720, estirada a la ventana (`canvas_items`, proporción `expand`). No hay opciones de resolución, pantalla completa, sincronía vertical ni escalado.
✅ **Cámara:** tercera persona, campo de visión 70°, alcance 600 m, brazo de 4,5 m.
✅ `project.godot` no cambia ningún ajuste gráfico: todo lo demás está como viene de Godot.
✅ **Shaders propios:** ninguno.
✅ **Materiales propios:** solo materiales estándar (`StandardMaterial3D`) creados desde el código, en 26 puntos.

---

## 3. Mundo y escenarios

✅ **Tamaño:** 1024 × 1024 m. El diseño prevé 8 × 8 km.
✅ **Generación:** se calcula a partir de un número (semilla) con ruido matemático; la misma semilla da el mismo mundo.
✅ **Trozos:** cuadrados de 64 m, con un punto de suelo cada metro (8.192 triángulos por trozo). Se calculan en segundo plano y se monta uno por imagen.
✅ **Nivel de detalle:** casi no hay. La hierba desaparece a 90 m, los juncos a 110 m y las plantas luminosas a 140 m. El suelo, los árboles y las rocas se dibujan con el mismo detalle a cualquier distancia.

| Elemento | Estado (✅) |
|---|---|
| Suelo | Color según altura, pendiente y región. Sin textura. Geometría suave, sin relieve fino |
| Playas | Franja de color arena. Sin espuma ni arena mojada. De día se ve casi blanca, muy lavada ([1_manana](capturas/1_manana.png)) |
| Acantilados | No hay como tales; solo colinas suaves |
| Montañas | Una meseta circular de unos 38 m, lisa y caminable. Sin paredes, gargantas ni cuevas |
| Río y lagos | Hondonadas del terreno que rellena el mismo plano de agua del mar. Sin corriente ni cascadas |
| Agua | Un plano de 3 × 3 km, semitransparente, con relieve falso que se desplaza. Sube y baja con la marea. Sin olas, espuma, profundidad ni efecto bajo el agua ([6_mar](capturas/6_mar.png)) |
| Árboles | Dos tipos: tronco + cono, y tronco + bola |
| Rocas | Una esfera de pocas caras, escalada |
| Hierba y juncos | Tres triángulos por mata. Se ven como pinchos ([21_imani](capturas/21_imani.png)) |
| Viento en las plantas | No hay |

---

## 4. Modelos 3D

✅ **Todos son provisionales.** No hay ningún modelo definitivo ni externo.

| Elemento | Cómo está hecho | Dónde |
|---|---|---|
| Jugador y compañeros | Cápsula, visera (caja) y mochila (caja). Sin brazos ni piernas | `entidades/avatar.gd` |
| Personajes (Imani, Teo, Sable) | Dos o tres cajas | `mundo/historia.gd` |
| Trotón y cría | Esferas y seis palos (el macho con cuernos) | `entidades/criatura.gd` |
| Rastrillo, Mandíbula | Esferas y palos | `entidades/criatura.gd` |
| Jefes (6) | Combinaciones de esferas, cilindros y cajas | `entidades/guardian.gd`, `ahogado.gd`, `gorm.gd`, `espejismo.gd`, `hiemal.gd`, `coro.gd` |
| Árboles, plantas, rocas, recogibles | Figuras básicas repetidas en bloque | `mundo/trozo.gd`, `mundo.gd` |
| Construcciones | Cajas. 7 piezas × 2 materiales (madera, piedra) | `mundo/edificio.gd`, `datos/piezas.json` |
| Cofre, mesa, hoguera, cama, puerta | Figuras básicas; la hoguera tiene llama luminosa y luz | `entidades/` |
| Cápsula de escape | Cápsula metálica, una ventana encendida y seis cajas | `mundo/mundo.gd` |

✅ Las herramientas y armas **no se ven en la mano** del personaje.

**Fauna frente al diseño (✅):** hay Trotón, cría, Rastrillo y Mandíbula. Faltan Pez linterna, Velero, Acechador, Polilla ceniza, Gorm joven, Grulla de hueso, Halcón de vidrio, Escarchador y los Corrompidos. Jefes: hay 6 de 7; **falta Madre Polilla**.

---

## 5. Materiales y texturas

| Mapa | ¿Se usa? (✅) |
|---|---|
| Albedo (color) | No como imagen; solo colores lisos |
| Normal (relieve) | Solo en el agua: un ruido generado por el juego, de 512×512 (tamaño por defecto de Godot), repetido cada 10 m |
| Roughness (brillo) | Solo como número fijo |
| AO (sombra de recovecos) | No |
| Height (altura) | No |

✅ No hay ningún archivo de textura; los `.png` del proyecto son capturas. Los iconos del inventario son cuadrados de color con el nombre.
📐 **Coherencia:** es alta, precisamente porque todo es igual de simple. La calidad material es nula: madera, piedra, arena, nieve y piel se distinguen solo por el color.
💡 Sustituir primero: suelo, agua, vegetación, roca, madera y piedra de construcción.

---

## 6. Iluminación y atmósfera

| Elemento | Estado (✅) |
|---|---|
| Sol | Luz direccional con sombras (2 niveles); color cálido al bajar |
| Luna | Segunda luz azulada con sombras hasta 80 m |
| Cielo | Degradado generado por Godot (`ProceduralSkyMaterial`), sin nubes ni estrellas |
| Luz ambiental | Tomada del cielo |
| Tono de imagen | Filmic |
| Resplandor (glow) | Activado, intensidad 0,5 |
| Niebla | Simple, por distancia. Más densa con lluvia, al atardecer, en el Pantano y en ventisca |
| Niebla volumétrica | No (el diseño la promete) |
| Iluminación indirecta (SDFGI/VoxelGI) | No (el diseño la promete) |
| Sombras de contacto (SSAO) | No |
| Reflejos (SSR, sondas) | No; el agua solo refleja el cielo |
| Ciclo día/noche | Sí, completo |
| Luces puntuales | Baliza de la cápsula, hogueras (parpadean) y 4 en el Corazón |

✅ Problemas vistos: de noche las sombras de los árboles son manchas totalmente negras ([4_noche](capturas/4_noche.png)); de día la arena y la nieve quedan lavadas ([29_cumbres](capturas/29_cumbres.png)).

---

## 7. Animaciones y efectos

✅ **No hay animaciones de esqueleto.** Nadie mueve piernas al caminar: los cuerpos se deslizan. Lo que sí se mueve:

- Inclinación del jugador al golpear; se aplasta al agacharse.
- Los animales y jefes parpadean en rojo al recibir daño.
- La Mandíbula se hunde y emerge; el primer jefe se inclina antes de atacar.
- Las puertas giran; las llamas y la baliza parpadean; el agua se desplaza.

✅ **Partículas:** solo la lluvia (2.500 gotas). Alguna gota pasa pegada a la cámara y se ve como una barra blanca ([5_lluvia](capturas/5_lluvia.png)). No hay nieve, arena, polvo, humo, chispas ni salpicaduras; la ventisca es solo niebla densa.
✅ **Bioluminiscencia:** sí, básica. Plantas luminosas al norte del mapa (más brillantes de noche), pantallas de las ruinas, nodos y piedras ([20_ruina](capturas/20_ruina.png)). No hay animales luminosos ni red de la Raíz visible.
✅ **Sonido:** no hay ninguno. No es visual, pero afecta mucho a la atmósfera.

---

## 8. Rendimiento

✅ **Condiciones:** juego exportado (`Nhal.exe`), prueba propia `--medir`, 1920×1080 pedidos, sin sincronía vertical. Ryzen 5 9600X, 16 GB, RTX 2080 8 GB, controlador 621.01. Recorre cinco regiones en las tres calidades.

| Calidad | Media | 1 % más lento | Peor imagen | Llamadas de dibujo (máx.) | Triángulos (máx.) | Memoria de vídeo (según Godot) |
|---|---|---|---|---|---|---|
| Alta | 351 img/s | 9,8 ms | 14,4 ms | 748 | 837.866 | 357 MB |
| Media | 372 img/s | 9,1 ms | 11,4 ms | 621 | 598.398 | 291 MB |
| Baja | 433 img/s | 8,3 ms | 11,2 ms | 402 | 400.925 | 228 MB |

Ninguna imagen bajó de 60 por segundo. Carga de una partida: 140 ms. Trozo: 7,6 ms de cálculo y 0,48 ms de montaje (peor 1,79).

✅ **Base grande construida:**

| Piezas | Llamadas de dibujo | Tiempo de imagen |
|---|---|---|
| 156 | 720 | 2,7 ms |
| 528 | 1.504 | 2,9 ms |
| 1.116 | 2.736 | 3,2 ms |

✅ **Memoria del proceso:** 724–793 MB (incluye motor y controlador).
✅ **Tarjeta gráfica:** uso entre 65 y 97 % durante la prueba (sin límite de velocidad); memoria total de la tarjeta 1,3–1,6 GB, frente a 0,8 GB sin el juego.
**Procesador:** no tengo una medición fiable del porcentaje de uso.
**No medido:** tiempo de la gráfica por imagen, GTX 1060 (el equipo mínimo), otros ordenadores, partidas de 4 jugadores.

**Cantidad de objetos:** ✅ 62 trozos cargados en calidad media. Cada trozo intenta colocar hasta 130 árboles, 16 rocas, 380 matas, 90 plantas luminosas y 260 juncos; se descartan muchos según el terreno. 📐 El suelo aporta la mayoría de los triángulos (62 × 8.192 ≈ 508.000).

**Problemas de optimización (✅):**

- El suelo no se simplifica a lo lejos.
- Árboles y rocas no se simplifican ni dejan de dibujarse por distancia.
- Cada pieza construida tiene su propia malla y material: las llamadas de dibujo crecen con la base.

**Riesgos al mejorar la calidad (📐):**

- Hojas con transparencia y sombras de vegetación densa son lo que más puede hundir la velocidad.
- Árboles detallados sin niveles de detalle multiplicarían los triángulos por 20 o más.
- Más elementos por trozo alargan el montaje y pueden dar tirones al andar.
- Texturas 2K sin comprimir llenarían la memoria en la GTX 1060.
- Una GTX 1060 rinde aproximadamente la mitad que tu 2080 o menos: queda margen para 1080p/60, pero mucho menor del que parece. Hay que medirlo en una de verdad.

---

## 9. Las siete regiones

✅ Las siete existen como zonas jugables, pero solo se diferencian por color del suelo, niebla, relieve y algunos objetos.

| Región | Qué existe | Estado visual | Qué falta |
|---|---|---|---|
| **Costa del Naufragio** | Playa, mar, río, bosque, cápsula, ruina, primer jefe | La más completa. Arena lavada | Acantilados, restos de nave, conchas, espuma, mareas visibles en la orilla |
| **Bosque de Lumen** | La franja norte: árboles iguales a los de la costa + plantas luminosas | Solo se distingue de noche, y poco | Identidad propia, árboles luminosos, sotobosque, setas grandes, Madre Polilla, sus animales |
| **Pantano del Velo** | Suelo oscuro, juncos, niebla, corteza, Imani, El Ahogado | Niebla eficaz; el resto pobre ([22_nodo](capturas/22_nodo.png)) | Agua estancada propia, selva, raíces, musgo, vapor, insectos |
| **Montañas Hendidas** | Meseta con hierro y cristal, Sable, estelas, Gorm | Colina suave ([23_sable](capturas/23_sable.png)) | Riscos, gargantas, cuevas, derrumbes, roca |
| **Desierto de Vidrio** | Dunas bajas, vidrio, savia, restos, Teo, Espejismo | Plano y vacío ([25_teo](capturas/25_teo.png)) | Llanuras de vidrio reflectante, ruinas, restos grandes de la *Vigía*, arena en el aire, calor |
| **Cumbres Blancas** | Nieve (solo color), hielo eterno, aleación, Hiemal | Llanura blanca casi sin formas ([29_cumbres](capturas/29_cumbres.png)) | Glaciares, picos, nieve cayendo, huellas, rocas |
| **El Corazón** | Una sala cuadrada de 44 × 44 m con un cristal y altares | Cajas lisas ([30_corazon](capturas/30_corazon.png)) | Cueva orgánica, la Raíz, bioluminiscencia, escala; además no debe verse desde fuera |

---

## 10. Compatibilidad y riesgos

Lo visual que está unido al funcionamiento. ✅ Comprobado en el código.

| Qué se toca | Qué puede romper | Regla a respetar |
|---|---|---|
| **Altura del terreno** (`terreno.altura`) | Choques, animales, nado, construcciones, lugares de la historia, partidas guardadas, multijugador | No cambiar la forma. Cambiar solo cómo se pinta |
| **Orden de generación** (`trozo.gd`) | Cada árbol u objeto recogible se identifica por su número dentro del trozo. Si cambia, reaparecen o desaparecen cosas en partidas guardadas y en red | Decoración nueva con su propio azar y al final; nunca intercalada |
| **Árbol en dos piezas** (tronco y copa) | Talar esconde ambas por número (`ocultar`) | Un árbol nuevo debe poder esconderse entero |
| **Choques de árboles y rocas** | Son círculos, no la forma del modelo (tronco 0,3 × escala; roca 0,95 × escala) | Los modelos nuevos deben caber en esos círculos |
| **Color de las construcciones** (`edificio._pintar`) | Repinta cada pieza por su desgaste suponiendo un material estándar. Un shader propio daría error; una textura saldría teñida | Cambiar ese código a la vez que los materiales |
| **Puerta** | El código toma el choque como segundo hijo de la hoja (`hoja.get_child(1)`) | No cambiar el orden al poner un modelo |
| **Parpadeo de daño** | Animales y jefes guardan sus materiales para teñirlos de rojo; Espejismo cambia su transparencia | Los modelos nuevos necesitan el mismo aviso |
| **Cuerpos** | El jugador usa su propio choque en cápsula; los animales, una esfera según `criaturas.json` | El modelo debe ajustarse al choque, no al revés |
| **Navegación** | No hay mapa de navegación: los animales van en línea recta y se apartan de troncos y rocas con los círculos | Obstáculos grandes nuevos necesitan su círculo |
| **Interacciones** | Cofres, estaciones, camas y puntos de historia se apuntan por posición y choque | Mantener posiciones y tamaños |
| **Inventario** | Iconos y objetos tirados usan el `color` de `datos/objetos.json` | Añadir iconos sin quitar ese dato de golpe |
| **Animaciones** | El estado del animal ya viaja por la red (huir, alerta, dormir...) | Animar según ese estado; no hace falta cambiar la red |
| **Guardado** | Guarda datos (piezas, objetos retirados, posiciones), no modelos | Cambiar modelos es seguro; cambiar identificadores no |
| **Multijugador** | Cada ordenador genera el mundo por su cuenta | Todos con la misma versión; subir `VERSION` en `nucleo/red.gd` si cambia la generación |

💡 Antes de cada paso de la renovación: pasar las pruebas de `pruebas/`, incluida la de dos jugadores, y cargar una partida antigua.

---

## 11. Evaluación artística

Objetivo: **naturalismo estilizado de alta calidad**. 📐 Valoración mía sobre las capturas.

| Criterio | Nota (0–5) | Comentario |
|---|---|---|
| Naturaleza creíble y detallada | 1 | Conos y bolas idénticos |
| Texturas PBR | 0 | No hay |
| Vegetación abundante y variada | 1 | Hay cantidad, no variedad |
| Iluminación y sombras | 2 | Ciclo correcto; negros cerrados de noche y zonas quemadas de día |
| Agua realista | 1 | Se lee como mar, sin más |
| Niebla y atmósfera cinematográfica | 2 | Pantano y atardecer apuntan bien |
| Bioluminiscencia como identidad | 1 | Existe, pero no domina ninguna escena |
| Fauna alienígena creíble | 0 | No hay anatomía |
| Construcción con evolución tecnológica | 0 | Solo cambia el color entre madera y piedra |
| Interfaz | 3 | Limpia y legible ([7_interfaz](capturas/7_interfaz.png), [0a_menu](capturas/0a_menu.png)) |

✅ Hoy el aspecto es de prototipo geométrico. No es cartoon intencionado ni realista: es el "bloque gris" que el propio diseño anunciaba para las primeras fases.

---

## 12. Plan de renovación visual

No se ha ejecutado nada.

### Imprescindibles 💡

1. **Guía de arte** de una página y una escena de muestra (un trozo de costa terminado) antes de rehacer el resto.
2. **Ocultar la sala del Corazón** desde el exterior.
3. **Cámara que no se meta en las copas** (o copas que se vuelvan transparentes).
4. **Personaje** con cuerpo y animaciones: andar, correr, saltar, agacharse, nadar, golpear, talar, con la herramienta en la mano.
5. **Animales y jefes** con anatomía y animaciones; son lo que no se puede resolver con recursos genéricos.
6. **Material del suelo** con texturas y mezcla por altura, pendiente y región, sin tocar la forma.
7. **Vegetación y rocas** nuevas, con niveles de detalle y viento.
8. **Agua** con olas, transparencia por profundidad y espuma.
9. **Luz:** sombras de contacto, niebla volumétrica y ajuste de exposición de día y de noche.

### Importantes 💡

- Niveles de detalle del suelo y distancias máximas para árboles y rocas; agrupar las piezas construidas.
- Identidad por región, empezando por el Bosque de Lumen y el Corazón.
- Bioluminiscencia en plantas, fauna, ruinas y la Raíz, que responda a la Fiebre.
- Construcciones por eras: madera, piedra, metal, tejedora, estelar.
- Partículas: nieve, arena, humo, chispas, polvo al golpear.
- Personajes de la historia e iconos de inventario.
- Cielo con nubes y estrellas.
- Sonido (no es visual, pero la atmósfera depende de él).

### Opcionales 💡

- Iluminación indirecta en tiempo real (cara; dejarla como calidad alta).
- Reflejos en pantalla en agua y vidrio.
- Opciones de resolución, pantalla completa, sincronía y escalado.
- Huellas, superficies mojadas, escenas cinemáticas.

### Conviene conservar

- El mundo por semilla y por trozos, calculado en segundo plano.
- Los objetos repetidos dibujados en bloque (MultiMesh).
- El reloj, el ciclo día/noche, la marea y el clima.
- Los datos separados en `datos/`.
- La interfaz: tipografía del título, paleta y barras.
- Los colores por región como guía inicial.
- Las pruebas automáticas y las tres calidades.

### Recursos

| Recurso | Vía sugerida 💡 |
|---|---|
| Texturas de suelo, roca, madera, metal | Descargar con licencia CC0 (Poly Haven, ambientCG) y unificar el color |
| Rocas, plantas genéricas | Descargar CC0 (Poly Haven, Quaternius) y adaptar |
| Árboles de Lumen, Raíz, ruinas tejedoras | Producir a medida: son la identidad de Nhal |
| Criaturas, jefes y sus animaciones | Encargar a un artista (o comprar y modificar, con menos identidad) |
| Personaje y animaciones | Comprar un paquete o encargar; las animaciones humanas genéricas sirven |
| Agua, viento, mezcla de terreno, bioluminiscencia | Programarlo (lo puedo hacer yo) |
| Sonido y música | Comprar o encargar |

No doy precios porque no los he consultado. Toda descarga o compra se te preguntará antes, y sus licencias deberán apuntarse en `CREDITOS.md`.

**Presupuesto de rendimiento propuesto para 1080p/60 en el equipo recomendado del diseño** (RTX 2070 / RX 6600 XT) 📐: 16,6 ms por imagen como máximo, apuntando a 12; hasta unos 3 millones de triángulos; texturas 1K–2K comprimidas; hasta 4 GB de memoria de vídeo (para que la mínima de 6 GB siga sirviendo).

**Orden sugerido 💡:** terminar lo funcional → arreglos 2 y 3 → luz y suelo → vegetación y agua → personaje → fauna → regiones una a una, midiendo tras cada paso.

---

## Capturas

Las enlazadas arriba están en `capturas/`. Son reales, hechas por el propio juego, algunas anteriores al multijugador (el menú [0a_menu](capturas/0a_menu.png) no muestra sus botones). Hay un juego más reciente de las mismas escenas, sacado del ejecutable, fuera del proyecto.
