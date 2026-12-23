# Manual de Nhal

> Cuaderno detallado, en español. Algunas partes son de versiones anteriores: el resumen al día está en [README.md](README.md).

Juego de supervivencia en 3D con Godot 4.8, para PC. El diseño completo está en [DISEÑO.md](DISEÑO.md).

## Estado: historia completa (tres actos y cinco finales), con guardado

**Hecho y probado con pruebas automáticas:** Fases 2 a 7, el guardado y la historia completa, con sus cinco finales.
**Pendiente de tu visto bueno:** jugar tú las Fases 5 a 8.
**Recortado de la Fase 8:** la relación (afinidad) con cada personaje y los guardianes que faltan; los finales. Del pantano faltan las sanguijuelas, el hongo y las demás plantas medicinales, el filtrado de agua y que Imani enseñe recetas o sume afinidad. Del Bosque de Lumen solo están las plantas que brillan y la ruina (no sus animales ni materiales).
**Tampoco existe:** varias ranuras de guardado, la optimización del resto de la Fase 9, multijugador (Fase 10), voces ni sonido.

### Cómo jugar

Haz doble clic en `jugar.bat` (usa el Godot de la carpeta `godot`, junto a esta carpeta).

| Control | Acción |
|---|---|
| WASD o flechas | Andar |
| Mayúsculas | Correr (gasta aguante) |
| Espacio | Saltar (gasta aguante) |
| C | Agacharse |
| Ratón | Mirar (haz clic para capturarlo; Esc lo suelta y abre la pausa) |
| E | Coger, talar (mantén pulsado), picar o abrir lo que tienes delante |
| Tab o I | Abrir la mochila |
| 1 a 8 o rueda | Elegir la casilla de la barra rápida (lo que llevas en la mano) |
| En la mochila | Arrastrar mueve y apila; Q tira al suelo; Mayúsculas + clic pasa al cofre |
| F | Colocar en el suelo lo que llevas en la mano (hoguera, mesa de trabajo, cofre) |
| En la mochila | Pulsa una receta de la lista "Fabricar" para hacerla |
| B | Con un martillo en la mano: entrar y salir del modo construir |
| En modo construir | V: menú de piezas · rueda: pieza · Z: girar · N: material · clic izquierdo: colocar · clic derecho: derribar o recoger · U: mejorar · K: cambiar · R: reparar |
| Clic izquierdo | Golpe ligero (con lo que lleves, o los puños) |
| Clic derecho | Con un arma: golpe fuerte. Si no: comer, beber o curarte |
| Q (mantener) | Bloquear (solo de frente) |
| X | Esquivar |
| G | Arrojar la lanza (luego se recoge con E) |
| E agachado junto a un trotón (con bayas) o un lobo (con carne) | Darle de comer para ganártelo |
| T | Tu animal: que espere o que te siga |
| J | Diario: objetivo, misiones y lo que has leído |
| Intro, E, Espacio o clic | Pasar las frases de un diálogo (Esc las cierra) |
| E junto a un río o lago | Beber, o llenar la cantimplora si la llevas en la mano |
| E sobre una cama | Dormir (hace falta techo) |
| F2 | Acelera el reloj ×60, para pruebas (el hambre y la sed no se aceleran) |
| F3 | Enciende o apaga la lluvia, para pruebas |

**Con mando** (enchúfalo y pulsa un botón; los avisos cambian solos): palanca izquierda andar, L3 correr, palanca derecha mirar, A saltar, B agacharse, X coger o usar, Y mochila, RT golpe, LT golpe fuerte o comer, LB bloquear, RB esquivar, cruceta ← → barra rápida, ↑ construir, ↓ colocar, R3 orden a tu animal, Select mapa, Start pausa, LB + Y diario, LB + RT lanzar la lanza, LB + Select flecha guía. En los menús: la palanca izquierda mueve el puntero, la cruceta salta de botón en botón, A pulsa, X es el clic derecho y B vuelve.

### Qué hay

- Una isla de 1 × 1 km: playa, bosque de pinos y árboles de copa redonda, colinas, un río, lagos y mar abierto al sur. El mundo sale de un número (la semilla): el mismo número da siempre el mismo mundo. Cada partida nueva usa uno distinto.
- El mundo se carga y descarga por trozos de 64 × 64 m alrededor del jugador, en segundo plano.
- La cápsula de escape, estrellada cerca de donde despiertas.
- Un día dura 30 minutos: 20 de día y 10 de noche. Sol, luna, atardeceres y niebla.
- Lluvia que aparece y desaparece sola, y que puedes forzar con F3.
- Los troncos y las rocas no se atraviesan; se nada en aguas profundas.
- Opciones (sensibilidad, calidad, mostrar imágenes por segundo) que se guardan entre partidas.

- Ramas, piedras y fibra por el suelo; árboles que se talan (con las manos cuesta, con hacha mucho menos) y rocas que solo rompe un pico. Lo que cortas no vuelve a aparecer.
- Mochila de 32 casillas y 60 kg, con barra rápida de 8. Un cofre junto a la cápsula de escape.
- Fabricación: la mochila tiene una lista de recetas. Aparecen cuando llevas encima el material que las desbloquea; las que no puedes hacer salen apagadas y dicen qué falta o qué estación necesitas. Si falla, no se gasta nada.
- Recetas: cuerda, hacha de piedra, pico de piedra, hoguera y mesa de trabajo (a mano); lanza y cofre (junto a una mesa de trabajo, a 4 m o menos). Las recetas están en `datos/recetas.json`.
- Las herramientas se gastan: cada golpe útil resta durabilidad (se ve en % en la casilla) y se rompen al llegar a cero. Cuidado: el hacha y el pico pierden durabilidad solo al talar o picar.
- Construcción: con un martillo pulsa B. Hay 25 piezas de madera, piedra, hierro o aleación (`datos/piezas.json`); muchas se descubren al llevar encima materiales nuevos. Lo último que se ha hecho está en [INFORME_FAUNA_Y_CONSTRUCCION.md](INFORME_FAUNA_Y_CONSTRUCCION.md).
- Estabilidad: el cimiento vale 100 %. Cada pieza vale lo de lo que la sujeta menos una pérdida (poca hacia abajo, mucha de lado). Por debajo del 30 % se cae. La madera aguanta 2 suelos en voladizo; la piedra, 5. Si derribas una pieza, lo que se apoyaba en ella se cae también y recuperas el material (lo que quepa).
- Las puertas se abren con E. La madera sin techo se estropea con la lluvia (se oscurece); R la repara con una unidad de madera por cada cuarto que le falte. La piedra y los cimientos no se estropean.
- Ahora se sube andando un escalón de hasta 45 cm (el borde de un cimiento).
- Hoguera, mesa y cofre se colocan con F. En modo construir, el clic derecho los recoge.

### Sobrevivir

- Barras abajo a la izquierda: salud, hambre, sed, calor, sueño y aguante. Encima, en palabras, lo que te pasa y con qué se cura.
- Hambre: se vacía en unos 45 minutos. Sed: en unos 30. Correr gasta el doble. Sueño: en unos 60.
- Comida: bayas, setas pardas y setas rojas (intoxican). En la hoguera: seta asada y compota. Lo que coges no vuelve a crecer.
- Agua: ríos y lagos (el mar es salado). Sin hervir puede darte parásitos. La cantimplora se fabrica en la mesa y se hierve en la hoguera.
- Frío: la noche, la lluvia y estar mojado enfrían. El fuego (a 5 m o menos) y el techo abrigan. Si te metes en la hoguera, te quemas.
- Heridas: cortes (a veces al talar a mano, o al caer) → venda. Pierna rota (caídas fuertes) → férula. Quemadura → ungüento. Un corte o quemadura sin curar 5 minutos se infecta → antiséptico.
- Enfermedades: parásitos → purgante. Intoxicación → carbón vegetal (o esperar 4 minutos).
- Cama (madera y fibra): con techo encima, duermes hasta las 6 y es donde despiertas si mueres.
- Si mueres, tus cosas quedan donde caíste.

### Animales y combate

- Trotones: manadas de macho, dos hembras y cría. Ven por delante, oyen (agachado casi no) y huelen si el viento va de ti a ellos (arriba a la derecha se ve hacia dónde sopla). Si se asusta uno, huyen todos; si hieres a alguno, el macho embiste. De noche duermen.
- Rastrillos: huyen a su madriguera.
- Cazar deja carne (hay que asarla), cuero y hueso en el suelo. Con ellos: lanza de hueso y mochila de cuero (20 kg más).
- Domesticar: agachado, dale bayas tres veces. Te sigue y lleva alforjas (E).
- Guardián de la costa, Caparazón Hueco: en una nave varada en la playa, a unos 100 m o más de donde despiertas, hacia el este o el oeste. Sale con la marea baja (10 a 14 h y 22 a 2 h). Rompe primero el caparazón con golpes fuertes (el pico lo rompe el doble de rápido). Cuando se levanta, va a embestir: esquiva. Deja una concha para la lanza de concha.

### Historia: Acto 1

Arriba a la izquierda está el objetivo actual, con distancia y dirección. MERA habla desde la consola junto a la cápsula. Hay seis pasos (hablar, hoguera, baliza, ruina, guardián, volver) y dos misiones secundarias (tres diarios de una expedición anterior y domesticar un trotón). El juego se detiene mientras lees.

### El Pantano del Velo

Se abre al terminar el Acto 1, al oeste. Allí están Imani (cúrate con ella cuando la hayas salvado), la corteza amarga, las mandíbulas (emboscan entre los juncos; agachado te dejan acercarte más) y el primer nodo, guardado por El Ahogado. De noche y sin fuego puedes coger la fiebre del pantano: se cura con la infusión amarga (2 cortezas en la hoguera).

### Las Montañas Hendidas

Se abren al sanar el primer nodo, al noreste. Sable vive en la ladera; hay tres estelas que leer antes de que se fíe de ti y el segundo nodo está en la cumbre, guardado por Gorm (solo se le hiere cuando sus grietas brillan; las marcas rojas avisan de un derrumbe). Arriba hace frío: fabrica un abrigo (4 cueros y 6 fibras, en la mesa). Hay hierro y cristal, que se sacan con pico; con hierro se hace una lanza mejor.

Faltan de las montañas: cuevas, gargantas, gorm jóvenes, grullas de hueso, fundición y la Era Tejedora.

### El Desierto de Vidrio

Se abre al sanar el segundo nodo, al noroeste. Teo pide tres piezas de la nave; el tercer nodo está en una llanura de vidrio. Al Espejismo no se le ve: mira su reflejo oscuro en el vidrio (se pone rojo antes de cargar). De día, al sol, la sed baja el triple; el turbante (6 fibras) o un techo lo alivian, y allí no hay agua: lleva cantimploras. Hay vidrio (para una lanza) y savia fósil.

Faltan del desierto: espejismos fuera del combate, tormentas de arena, animales propios y la Era Tejedora. La decisión sobre la baliza de Teo se queda para los finales.

### Las Cumbres, el Corazón y los finales

Tras el tercer nodo: reunión al norte, al pie de las Cumbres. Arriba hace falta la capa de pieles (abrigo + 4 cueros) y, contra Hiemal, una hoguera (trae ventisca). Su sello baja al Corazón, donde hay un altar por final; se pulsa E dos veces. **Sanar** y **Unirse** se deciden al momento; **Volver** y **Dominar** obligan a vencer a El Coro; **Secreto** exige los tres diarios y las tres voces (piedras que zumban en la ruina, el pantano y la cumbre de las Montañas, tras hablar con Sable). Después del final puedes seguir jugando.

### Rendimiento (medido en RTX 2080, Ryzen 5 9600X, a 1920×1080)

| Calidad | Imágenes por segundo (media) | La imagen más lenta |
|---|---|---|
| Alta | unas 390 | 13 ms |
| Media | unas 470 | 10 ms |
| Baja | unas 520 | 10 ms |

Unos 130 MB de memoria y hasta 360 MB de memoria gráfica; empezar una partida tarda menos de 1 s. En el equipo mínimo (GTX 1060) no se ha probado: por las cifras debería ir holgado. Para medir en otro ordenador: `..\godot\Godot_v4.8-stable_win64_console.exe --path . --resolution 1920x1080 -- --medir`.

### Multijugador (en la misma red o por internet con Tailscale)

- **Anfitrión:** empieza o continúa tu partida, pulsa Esc y **Abrir a la red local**. Aparecerá una dirección (por ejemplo `192.168.1.20`). Si Windows pregunta, permite el acceso en redes privadas.
- **Invitado:** en el menú, **Unirse a una partida** y escribe esa dirección. Hasta 3 invitados, en la misma red.
- **Por internet:** el anfitrión y los invitados instalan Tailscale (gratis) y el anfitrión comparte su ordenador con ellos. Al abrir la partida aparece también una dirección que empieza por 100: esa es la que escriben los invitados.
- Para probarlo en un solo ordenador: abre `jugar.bat` dos veces y en la segunda ventana usa `127.0.0.1`.
- Se comparte: el mundo, dónde está cada uno, la hora y la lluvia, lo que se recoge, tala o pica, los objetos tirados y las construcciones (poner, mejorar, reparar, derribar, puertas, hogueras, mesas).
- El invitado tiene hambre, sed, frío, sueño y puede morir. Puede usar cofres (uno cada vez por cofre), camas, hogueras y mesas. Dormir le descansa, pero la hora solo la cambia el anfitrión.
- Los animales son de todos: van a por el jugador que tengan más cerca y cualquiera puede cazarlos. Aparecen alrededor de cada jugador.
- El invitado empieza de cero cada vez que entra (mochila vacía, sin hambre). Cuando se va, lo que llevaba **queda en el suelo** del anfitrión.
- **La historia es de todos:** cualquiera puede hablar con los personajes, leer, tocar piedras y nodos; los diálogos salen en todas las pantallas sin detener el juego, y el objetivo y el diario (J) son comunes. Lo que haga falta entregar sale de la mochila de quien lo toca. **El final lo elige quien abrió la partida**, y se guarda en su partida.
- **Jefes:** van a por quien esté más cerca de su guarida y los golpes de todos cuentan.
- **Todavía no, para el invitado:** domesticar, usar el trotón y arrojar la lanza.
- Prueba automática con dos juegos a la vez: `sh pruebas/probar_red.sh`.

### El juego para los amigos

`..\Nhal_para_amigos.zip` (Nhal.exe + LEEME.txt). Para volver a crearlo tras un cambio: `..\godot\Godot_v4.8-stable_win64_console.exe --headless --path . --export-release Windows ..\Nhal_para_amigos\Nhal.exe` y comprimir de nuevo. Usa la plantilla de `..\plantillas_godot` (Godot 4.8 oficial).

### Guardado

- Se guarda solo cada 5 minutos, al dormir, al salir al menú y al cerrar la ventana. También con "Guardar partida" en la pausa.
- "Continuar partida" en el menú vuelve donde lo dejaste. Hay una sola partida: "Nueva partida" pide confirmación.
- Se guarda lo tuyo (mochila, estado, historia), lo que has cambiado en el mundo y tus animales. Los animales salvajes vuelven a aparecer, y un combate con el jefe a medias empieza de nuevo.

### Qué no está

- Modelos y animaciones de calidad: el personaje, los árboles y la cápsula son formas sencillas.
- Sonido.
- Estrellas en el cielo nocturno.
- Hierba y árboles solo se ven por trozos cercanos; la hierba desaparece a 90 m.

## Pruebas automáticas

Desde la carpeta `Nhal`, en PowerShell:

```powershell
..\godot\Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . -- --prueba
..\godot\Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . -- --humo
```

- `--prueba`: terreno, trozos, reloj, aguante, salto, colisiones, nado, paseos de 200 m en cuatro direcciones y carga de trozos.
- `--humo`: recorre el juego con su menú: Nueva partida, pausa, opciones y salir al menú.

## Carpetas

- `nucleo/`: reloj del mundo, ajustes y guardado.
- `datos/`: objetos (`objetos.json`); añadir un objeto es añadir una línea.
- `sistemas/`: reglas del cuerpo (`necesidades.gd`), inventario, objetos, recetas y construcción (`construccion.gd`, que no depende de gráficos).
- `mundo/`: terreno, trozos, cielo, agua, lluvia, cápsula, construcciones y animales (`fauna.gd`).
- `entidades/`: el jugador.
- `interfaz/`: menús y pantalla de juego.
- `pruebas/`: comprobaciones automáticas y el script que hace las capturas.
