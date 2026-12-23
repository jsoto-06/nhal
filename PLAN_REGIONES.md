# Flecha guía y gráficos de todas las regiones: auditoría y plan

Estado: **pendiente de tu aprobación**. No se ha cambiado nada del juego.

Fotos: `capturas/region_*.png`, hechas en el juego a 1920×1080, calidad Alta, a las 11:00 (y una de noche).

## Qué está renovado

Solo la **Costa del Naufragio**: suelo con texturas PBR, árboles, rocas, hierba, plantas y mar.
El cielo y la luz son nuevos en todo el mundo. El resto de regiones usa colores planos y formas básicas (conos, bolas, cajas).

## Región por región

| Región | Modelos y vegetación | Terreno y materiales | Rocas y estructuras | Luz y ambiente | Diferencia con la Costa |
|---|---|---|---|---|---|
| 1. Costa | Bien | Bien (PBR) | **Ruina, consola y diarios son cajas** | Bien | Pequeña |
| 2. Lumen | Árboles de cono y bola; casi sin plantas bajas, sin setas grandes ni helechos | Verde plano, sin PBR | Orillas de río lisas y grises | Casi sin bioluminiscencia: puntos diminutos | Muy grande |
| 3. Pantano | Los mismos árboles de cono y bola; juncos como pinchos | Oliva plano, sin barro ni charcas | Campamento de Imani y nodo hechos de cajas | Niebla correcta; sin luz viva ni rojo de Fiebre | Muy grande |
| 4. Montañas | Sin vegetación de altura | Cúpula gris lisa | Sin aristas ni losas; estelas y Sable son cajas | Sin cristales que destaquen | Muy grande |
| 5. Desierto | Nada | Llanura de un solo color; las dunas casi no se ven | Rocas de bola facetada; refugio de Teo en cajas | Sin reflejos de vidrio ni calima | Muy grande |
| 6. Cumbres | Nada | Blanco plano, sin nieve ni hielo | Sello y campamento en cajas | Sin auroras ni ventisca visible de día | Muy grande |
| 7. Corazón | Ninguno | Paredes, suelo y techo lisos | Una sala cuadrada de cajas; el jefe son bolas | Oscuro y uniforme, sin partículas | Muy grande |

Además: Imani, Teo y Sable son cajas, y los jefes son formas básicas.

**Fallo encontrado:** en el Corazón, al colocarme en la entrada mirando al fondo, la cámara quedó dentro del portal de salida y la pantalla salió entera morada.

## Rendimiento medido (RTX 2080, quieto, 1920×1080, Alta)

Entre 180 y 300 imágenes por segundo en las siete regiones; memoria de vídeo por debajo de 700 MB.
Hay margen de sobra para mejorar. Ojo: el Pantano llega a 2,9 millones de triángulos (el límite de la guía es 3).
No está probado en una GTX 1060 ni caminando.

## Lo que se puede reutilizar

- El suelo con texturas (`arte/suelo.gdshader`): añadir un juego de texturas por región.
- El sistema que viste la Costa (`arte/vestido_costa.gd`): no toca posiciones, números ni choques; se amplía a las demás.
- El generador de árboles y plantas (`arte/vegetacion.gd`), el viento, las rocas escaneadas y `rock_face_03`.
- El agua (`arte/mar.gd`) para las charcas del Pantano.
- El modelo del náufrago, con otros colores, para Imani, Teo y Sable.
- Sky3D (instalado): no lo recomiendo; habría que rehacer día, noche, lluvia y niebla, que ya funcionan.

Harán falta texturas nuevas gratuitas (Poly Haven, CC0): barro, musgo, arena de duna, nieve, hielo y roca de cueva. Te pediré permiso antes de descargar.

## Flecha guía

- **Paso A:** flecha turquesa con distancia, opción «Guiarme hasta el objetivo» (con tecla configurable), parpadeo y cambio de color al acercarte, aviso al llegar y sonido suave (se puede quitar; sería el primer sonido del juego).
- **Paso B:** camino que rodea agua profunda y laderas de más de 42° (las que te hacen resbalar), con `AStarGrid2D` de Godot. Si no hay camino, dirección en línea recta. No esquiva árboles sueltos ni tus paredes.
- Flecha, mapa y minimapa usan el mismo objetivo, así que no pueden contradecirse.
- **Secretos:** solo guía al objetivo de la historia (cuya distancia ya se muestra hoy), nunca a diarios ni piedras que no hayas descubierto.

## Orden propuesto

1. Flecha guía (paso A).
2. Camino que rodea obstáculos (paso B).
3. Costa: ruina, consola y diarios.
4. Base común: texturas de suelo para todas las regiones.
5. Bosque de Lumen.
6. Pantano del Velo.
7. Montañas Hendidas.
8. Desierto de Vidrio.
9. Cumbres Blancas.
10. El Corazón, incluido el fallo del portal.
11. Personajes y jefes.

Cada paso: etiqueta para volver atrás, pruebas, prueba de integridad (mundo idéntico y partidas intactas), fotos antes y después, medida de rendimiento y tu aprobación.

**Límite:** con formas generadas y recursos gratuitos las regiones quedarán parejas, pero los personajes y jefes no llegarán al nivel de un artista.
