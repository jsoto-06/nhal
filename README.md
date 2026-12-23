# Nhal

![Nhal](docs/portada.jpg)

**[English](#english) · [Español](#español)**

---

## English

You crash on an unknown planet with nothing. Gather, build, tame its animals and find out what happened there.

Nhal is a 3D survival game for Windows, made with [Godot 4.8](https://godotengine.org). Play alone or with up to three friends.

### What's in the game

- **An island that is different every new game**, with day and night, rain, tides and seven regions: the Coast, the Lumen Forest, the Swamp of the Veil, the Cloven Mountains, the Desert of Glass, the White Summits and the Heart.
- **Survival:** hunger, thirst, cold, sleep, wounds and illnesses, each with its own remedy.
- **Building** in wood, stone, iron and alloy. Pieces need support: remove the wrong one and the rest comes down.
- **Animals** you can hunt or tame, and six bosses.
- **A complete story** in three acts, with five endings.
- **Co-op for 1–4 players**, on your local network or online through Tailscale.
- **English and Spanish**, keyboard and mouse or gamepad.

### Screenshots

| | |
|---|---|
| ![The crashed escape capsule on the beach](docs/nave.jpg) The escape capsule | ![The player on the beach at sunset](docs/atardecer.jpg) Sunset on the Coast |
| ![Campfire, bed and fireplace](docs/campamento.jpg) A first camp | ![Twisted trees covered in moss](docs/pantano.jpg) The Swamp of the Veil |
| ![Two-storey house lit up at night](docs/casa_noche.jpg) A house built with the game's pieces | ![Living room with stairs and fireplace](docs/casa_dentro.jpg) The same house, inside |

**The bosses**

| | | |
|---|---|---|
| ![Hollow Shell, a giant crab](docs/jefe_guardian.jpg) Hollow Shell | ![The Drowned in the swamp](docs/jefe_ahogado.jpg) The Drowned | ![Gorm, a giant of rock](docs/jefe_gorm.jpg) Gorm |
| ![Mirage, a creature of glass](docs/jefe_espejismo.jpg) Mirage | ![Hiemal, a beast with antlers of ice](docs/jefe_hiemal.jpg) Hiemal | ![The Choir, in a purple hall](docs/jefe_coro.jpg) The Choir |

### Run it from the source code

1. Download [Godot 4.8](https://godotengine.org/download) (standard version, not .NET).
2. Download this repository: **Code → Download ZIP**, or `git clone`.
3. Open Godot, choose **Import** and select `project.godot`. The first time takes several minutes.
4. Press **F5** to play.

The songs are not in this repository because their licence does not allow it to include them freely. The game runs without them; all other sounds are here.

### Main controls

| Action | Keyboard and mouse |
|---|---|
| Move, run, jump, crouch | WASD, Shift, Space, C |
| Use, pick up, talk | E |
| Hit, heavy hit or eat | Left click, right click |
| Block, dodge | Q, X |
| Backpack, journal, map | Tab, J, M |
| Build (holding a hammer) | B |
| Place what you are holding | F |

Keys can be changed in the settings.

### Playing with friends

The host opens their game, presses **Esc** and chooses **Open to local network**. The others choose **Join a game** and type the address shown. To play from different homes, everyone installs [Tailscale](https://tailscale.com/download), the host shares their computer, and the others use the address that starts with 100.

### Credits and licence

Made by [jsoto-06](https://github.com/jsoto-06). Models, textures and sounds by other authors are listed with their licences in [CREDITOS.md](CREDITOS.md).

This repository has no open-source licence: you can read the code, but ask before reusing it. Third-party assets keep their own licences.

---

## Español

Te estrellas en un planeta desconocido y empiezas sin nada. Recoge, construye, domestica a sus animales y descubre qué pasó allí.

Nhal es un juego de supervivencia en 3D para Windows, hecho con [Godot 4.8](https://godotengine.org). Puedes jugar solo o con hasta tres amigos.

### Qué tiene el juego

- **Una isla distinta en cada partida nueva**, con día y noche, lluvia, mareas y siete regiones: la Costa, el Bosque de Lumen, el Pantano del Velo, las Montañas Hendidas, el Desierto de Vidrio, las Cumbres Blancas y el Corazón.
- **Supervivencia:** hambre, sed, frío, sueño, heridas y enfermedades, cada una con su remedio.
- **Construcción** en madera, piedra, hierro y aleación. Las piezas necesitan apoyo: si quitas la que no debes, se cae lo demás.
- **Animales** que puedes cazar o domesticar, y seis jefes.
- **Una historia completa** en tres actos, con cinco finales.
- **Cooperativo de 1 a 4 jugadores**, en la misma red o por internet con Tailscale.
- **Español e inglés**, con teclado y ratón o con mando.

### Capturas

| | |
|---|---|
| ![La cápsula estrellada en la playa](docs/nave.jpg) La cápsula de escape | ![El jugador en la playa al atardecer](docs/atardecer.jpg) Atardecer en la Costa |
| ![Hoguera, cama y chimenea](docs/campamento.jpg) Un primer campamento | ![Árboles retorcidos cubiertos de musgo](docs/pantano.jpg) El Pantano del Velo |
| ![Casa de dos plantas iluminada de noche](docs/casa_noche.jpg) Una casa hecha con las piezas del juego | ![Salón con escalera y chimenea](docs/casa_dentro.jpg) La misma casa, por dentro |

**Los jefes**

| | | |
|---|---|---|
| ![Caparazón Hueco, un cangrejo gigante](docs/jefe_guardian.jpg) Caparazón Hueco | ![El Ahogado en el pantano](docs/jefe_ahogado.jpg) El Ahogado | ![Gorm, un gigante de roca](docs/jefe_gorm.jpg) Gorm |
| ![El Espejismo, una criatura de vidrio](docs/jefe_espejismo.jpg) El Espejismo | ![Hiemal, una bestia con astas de hielo](docs/jefe_hiemal.jpg) Hiemal | ![El Coro, en una sala morada](docs/jefe_coro.jpg) El Coro |

### Abrirlo desde el código

1. Descarga [Godot 4.8](https://godotengine.org/download) (versión normal, no la de .NET).
2. Descarga este repositorio: **Code → Download ZIP**, o `git clone`.
3. Abre Godot, elige **Importar** y selecciona `project.godot`. La primera vez tarda varios minutos.
4. Pulsa **F5** para jugar.

Las canciones no están en este repositorio porque su licencia no permite incluirlas libremente. El juego funciona sin ellas; los demás sonidos sí están.

### Controles principales

| Acción | Teclado y ratón |
|---|---|
| Andar, correr, saltar, agacharse | WASD, Mayúsculas, Espacio, C |
| Usar, recoger, hablar | E |
| Golpe, golpe fuerte o comer | Clic izquierdo, clic derecho |
| Bloquear, esquivar | Q, X |
| Mochila, diario, mapa | Tab, J, M |
| Construir (con un martillo en la mano) | B |
| Colocar lo que llevas en la mano | F |

Las teclas se pueden cambiar en los ajustes. Hay más detalle en el [manual](MANUAL.md).

### Jugar con amigos

Quien abre la partida pulsa **Esc** y elige **Abrir a la red local**. Los demás eligen **Unirse a una partida** y escriben la dirección que aparece. Para jugar cada uno desde su casa, todos instalan [Tailscale](https://tailscale.com/download), quien abre la partida comparte su ordenador y los demás usan la dirección que empieza por 100.

### Créditos y licencia

Hecho por [jsoto-06](https://github.com/jsoto-06). Los modelos, texturas y sonidos de otros autores están en [CREDITOS.md](CREDITOS.md), con sus licencias.

Este repositorio no tiene licencia de código abierto: puedes leer el código, pero pregunta antes de reutilizarlo. Los recursos de otros autores conservan su propia licencia.
