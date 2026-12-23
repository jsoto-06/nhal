# Registro de licencias de audio

Cada archivo de sonido o música del juego debe tener una fila antes de integrarlo. Los justificantes (facturas, capturas de la licencia) se guardan fuera del repositorio, en `ProyectoG\justificantes_audio\`.

**⚠ Las canciones de la tabla son provisionales y NO se pueden vender.** No están dentro del proyecto; la copia gratis para los amigos sí las lleva desde el 2026-12-23. Hay que quitarlas de cualquier versión pública o de pago. El pitido de la flecha guía se genera dentro del juego.

| Archivo en el juego | Título original | Autoría | Fuente y URL | Licencia (y plan de Suno) | Fecha de creación o descarga | Cambios | Justificante |
|---|---|---|---|---|---|---|---|
| `../musica_suno/Vast alien world.wav` (menú) | Vast alien world | Suno, pedida por Jony | suno.com (sin enlace guardado) | **Suno gratis: solo uso personal, no comercial** | 2026-12-21 | Ninguno | No hay |
| `../musica_suno/Tide of Glass.wav` (Costa) | Tide of Glass | Suno, pedida por Jony | suno.com (sin enlace guardado) | **Suno gratis: solo uso personal, no comercial** | 2026-12-21 | Ninguno | No hay |
| `../musica_suno/Bosque de Lumen.wav` | Bosque de Lumen | Suno, pedida por Jony | suno.com (sin enlace guardado) | **Suno gratis: solo uso personal, no comercial** | 2026-12-21 | Ninguno | No hay |
| `../musica_suno/Pantano del Velo.wav` | Pantano del Velo | Suno, pedida por Jony | suno.com (sin enlace guardado) | **Suno gratis: solo uso personal, no comercial** | 2026-12-21 | Ninguno | No hay |
| `../musica_suno/Montañas Hendidas.wav` | Montañas Hendidas | Suno, pedida por Jony | suno.com (sin enlace guardado) | **Suno gratis: solo uso personal, no comercial** | 2026-12-21 | Ninguno | No hay |
| `../musica_suno/Desierto de Vidrio.mp3` | Desierto de Vidrio | Suno, pedida por Jony | suno.com (sin enlace guardado) | **Suno gratis: solo uso personal, no comercial** | 2026-12-21 | Ninguno | No hay |
| `../musica_suno/Cumbres Blancas.mp3` | Cumbres Blancas | Suno, pedida por Jony | suno.com (sin enlace guardado) | **Suno gratis: solo uso personal, no comercial** | 2026-12-21 | Ninguno | No hay |

## Efectos (sí se pueden vender)

Todos en `audio/sfx/`, sin modificar. Autor: Kenney (www.kenney.nl), licencia **CC0**. Descargados el 2026-12-21. Justificantes: `justificantes_audio\kenney_*_CC0.txt`.

| Paquete y URL | Archivos usados |
|---|---|
| Impact Sounds — https://kenney.nl/assets/impact-sounds | `footstep_*`, `impact*` |
| RPG Audio — https://kenney.nl/assets/rpg-audio | `handle*`, `door*`, `metal*`, `cloth*` |
| Interface Sounds — https://kenney.nl/assets/interface-sounds | `click_*` |

## Ambiente (sí se puede vender)

En `audio/ambience/`, convertidos a OGG y subidos de volumen (olas +12 dB, viento +13 dB, lluvia +25 dB). Licencia **Creative Commons 0**, comprobada en cada página el 2026-12-21. Originales en `ProyectoG\sonidos_originales`.

| Archivo | Título original | Autoría | URL |
|---|---|---|---|
| `olas.ogg` | Gentle Ocean Waves Loop | kkenny101 | https://freesound.org/people/kkenny101/sounds/852826/ |
| `viento.ogg` | Wind through trees (loop) | NomadApe | https://freesound.org/people/NomadApe/sounds/444921/ |
| `lluvia.ogg` | Slowly Raining Loop | unfa | https://freesound.org/people/unfa/sounds/177479/ (la autoría pide no usarlo para entrenar IA) |

## Animales y jefes (sí se puede vender)

En `audio/sfx/animales/`: recortados, en mono, subidos de volumen y en OGG. Licencia **Creative Commons 0**, comprobada en cada página el 2026-12-21.

| Archivo | Autoría | URL |
|---|---|---|
| `caballo` | KaleidacousticsAudio | https://freesound.org/people/KaleidacousticsAudio/sounds/628978/ |
| `zorro` | Setzilla | https://freesound.org/people/Setzilla/sounds/173188/ |
| `tigre_rugido`, `tigre_dolor` | lauramellis | https://freesound.org/people/lauramellis/sounds/263115/ |
| `cocodrilo`, `cocodrilo_ataque` | craigsmith | https://freesound.org/people/craigsmith/sounds/437933/ |
| `monstruo_rugido` | ecfike | https://freesound.org/people/ecfike/sounds/132874/ |
| `monstruo_dolor` | MalikArsYasakani | https://freesound.org/people/MalikArsYasakani/sounds/876576/ |
| `monstruo_aliento` | NearTheAtmoshphere | https://freesound.org/people/NearTheAtmoshphere/sounds/676477/ |

`lobo_aullido`, `lobo_grunido` y `lobo_quejido` no son grabaciones: los genera `pruebas/hacer_voz_lobo.py`, así que son del proyecto.

## Ruinas y tecnología (sí se puede vender)

En `audio/sfx/tecnologia/`, sin modificar. Autor: Kenney, **CC0**, 2026-12-21.

| Paquete y URL | Archivos |
|---|---|
| Sci-Fi Sounds — https://kenney.nl/assets/sci-fi-sounds | `spaceEngineLow_000`, `engineCircular_000`, `computerNoise_*`, `forceField_*` |
| RPG Audio — https://kenney.nl/assets/rpg-audio | `creak1`, `creak2`, `creak3` |
