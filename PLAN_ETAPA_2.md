# Etapa 2: llevar el nuevo aspecto al juego

Estado: **plan pendiente de tu aprobación**. Todavía no se ha tocado el juego.

## La regla

Cambia **cómo se ve**, no **cómo funciona**. Cada árbol, roca y objeto sigue en el mismo sitio, con el mismo número interno (el que usan el guardado y el multijugador) y el mismo choque.

Qué es "la Costa": todo lo que no es Pantano, Montañas, Desierto, Cumbres ni el Bosque de Lumen del norte. Esas regiones conservan su aspecto actual, con una excepción posible: cielo, luz y agua (ver "Decisiones").

## Pasos, de menor a mayor riesgo

Cada paso se prueba, lo juegas, lo apruebas y queda guardado en el historial. Si algo sale mal, se vuelve al anterior.

| Paso | Qué verás en el juego | Lo delicado |
|---|---|---|
| **2A** Cápsula y restos | La nueva cápsula donde despiertas | Se mantienen su choque y el cofre. Los restos no deben tapar el cofre ni lo que construyas |
| **2B** Suelo | Arena, hierba y roca con texturas | El juego usa un mismo suelo para todas las regiones: hay que mezclar en las fronteras sin cortes |
| **2C** Árboles y rocas | Los árboles nuevos y las rocas en 3D | Talar y picar tienen que seguir haciendo desaparecer exactamente ese árbol o esa roca. Lo talado sigue talado al cargar |
| **2D** Hierba y plantas | Hierba densa, helechos, arbustos, algas luminosas | Fibra, bayas, setas, ramas y piedras deben distinguirse bien entre la vegetación |
| **2E** Agua, cielo y luz | Mar con olas y espuma, nubes, noche con luz viva | Es el paso más difícil: el juego tiene día y noche continuos, lluvia, marea, niebla y ventisca. La escena de prueba solo tiene tres momentos fijos |
| **2F** Ajuste final | Calidad alta, media y baja bien repartidas | Rendimiento al caminar, sin tirones, y prueba en un equipo modesto si consigues uno |

## Qué no se pasa al juego (de momento)

- **Peñascos grandes de la orilla:** en la escena no tienen choque. Ponerlos en el juego obligaría a añadir obstáculos nuevos.
- **Piedrecitas decorativas:** se confundirían con las piedras que se pueden recoger.

## Comprobaciones en cada paso

- Las pruebas actuales: sistemas, juego completo y dos jugadores.
- La prueba de integridad: el mundo debe generarse **idéntico** y tus partidas cargarse completas.
- Una prueba nueva en 2C y 2D: talar, picar y recoger, y confirmar que desaparece lo correcto.
- Fotos antes y después desde los mismos puntos, y medida de rendimiento. Objetivo: más de 60 imágenes por segundo.

El guardado y el multijugador no cambian de formato. Aun así, tus amigos necesitarán la versión nueva para verlo.

## Decisiones (con mi recomendación)

1. **Cielo y luz:** usar los nuevos en **todo el mundo**, conservando las nieblas propias de cada región. Hacerlo solo en la Costa obligaría a un cambio de cielo visible al cruzar fronteras.
2. **Retoques pendientes** (atardecer muy naranja, troncos angulosos, paracaídas rígido): corregir cada uno al llegar a su paso, no antes.
3. **Volver al aspecto anterior:** por el historial, sin añadir un botón al menú.

## Sobre `export_presets.cfg`

El cambio que te propuse antes (excluir `arte/` al crear el juego para tus amigos) **ya no sirve**: a partir de 2A el juego usará archivos de esa carpeta. Hoy se incluiría todo, así que el juego seguirá funcionando. Al terminar 2F te enseñaré un cambio para dejar fuera solo lo que sobre, antes de aplicarlo.
