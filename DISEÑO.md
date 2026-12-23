# Nhal: documento de diseño

**Fase 1 de 10. Versión 1, 20 de diciembre de 2026.**

Estado: propuesta para revisar. Nada de lo que describe este documento está programado todavía; cada fase dirá qué está hecho y probado.

---

## 1. El juego en pocas palabras

Nhal es un juego de supervivencia en mundo abierto, en 3D, para 1 a 4 jugadores. Te estrellas en un planeta desconocido que está vivo. Empiezas con las manos vacías y terminas descubriendo qué le pasa al planeta y decidiendo su destino.

Lo que todo el juego debe reforzar:

1. **El planeta está vivo.** El clima, los animales y las ruinas forman parte de un mismo organismo enfermo. Todo lo que pasa tiene una causa que se puede descubrir.
2. **De las manos a las máquinas.** Cada herramienta nueva cambia cómo juegas, no solo cuánto daño haces.
3. **El cuerpo importa.** Comer, beber, abrigarse y curarse son decisiones con consecuencias, sin tareas repetitivas que aburran.
4. **Construir es quedarse.** La base es tu ancla en el mundo y crece con la tecnología.

---

## 2. Motor recomendado

Pides elegir entre Unreal Engine 5 y Unity. Recomiendo una tercera opción: **Godot 4** (versión 4.8, publicada el 10 de diciembre de 2026).

| | Unreal Engine 5 | Unity | Godot 4 |
|---|---|---|---|
| Realismo gráfico | El mejor | Muy bueno | Bueno, por debajo de los otros dos |
| Cuánto puedo construir y comprobar yo | Poco: mucho se hace con clics en su editor, en archivos que solo él abre | Bastante: el código es texto; las escenas también, pero son delicadas de escribir a mano | Casi todo: código, escenas y datos son texto que puedo escribir y probar sin abrir el editor |
| Instalación | Decenas de GB, Visual Studio y cuenta de Epic | Varios GB, Unity Hub y cuenta | 70 MB, sin cuenta |
| Coste | 5 % de los ingresos a partir del primer millón de dólares | Gratis para proyectos pequeños; licencia de pago a partir de cierto nivel de ingresos | Gratis siempre, sin porcentajes |
| Multijugador | Integrado y muy completo | Paquete oficial aparte | Integrado, más sencillo |

**Por qué Godot:** en este proyecto el código lo escribo yo y tú no programas. Con Godot puedo construir casi todo y comprobar que funciona con pruebas automáticas reales, que es lo que pides: no inventar funcionalidades y no avanzar sin probar. Con Unreal dependeríamos de que hicieras tú gran parte del trabajo dentro de su editor.

**Lo que se pierde:** realismo gráfico. Se compensa con una dirección de arte estilizada y una iluminación cuidada (apartado 11), como hacen muchos juegos de supervivencia independientes de éxito.

**Cuándo replantearlo:** si se une al proyecto un equipo con experiencia en Unreal, o si el realismo fotográfico pasa a ser lo más importante.

---

## 3. Alcance: lo que es realista

Los juegos que tomas como referencia los hicieron equipos de entre 5 y más de 50 personas durante varios años. Un juego comercial con cientos de horas es la meta a largo plazo, no lo que saldrá de las primeras fases. Cada fase entrega algo real y jugable, y el juego crece sobre eso.

- **Lo que yo puedo hacer:** el código, todos los sistemas, el mundo generado, la interfaz y las pruebas automáticas.
- **Lo que no puedo producir con calidad comercial:** modelos 3D detallados de criaturas y personajes, sus animaciones, la música y los efectos de sonido.

Plan para el arte:

1. Fases 2 a 5: formas sencillas (una "maqueta gris") y recursos gratuitos de uso libre (licencia CC0) de bibliotecas conocidas como Quaternius, Kenney o Poly Haven. Cada descarga se pide antes.
2. Antes de lanzar: encargar a un artista, o comprar paquetes profesionales, las criaturas, los personajes, las animaciones y la música.
3. Las licencias de todo lo que no hagamos nosotros quedan apuntadas en `CREDITOS.md`.

---

## 4. Historia

### Premisa

Año 2391. La *Vigía*, una nave de exploración del Consorcio Halden, sigue una señal que llega de un planeta sin catalogar: Nhal. Al acercarse, un pulso electromagnético que sale del propio planeta parte la nave en pedazos.

El protagonista, un ingeniero o ingeniera de la expedición (el jugador elige nombre y aspecto), despierta en una cápsula de escape varada en una playa. Su única compañía es MERA, la inteligencia artificial de la nave, dañada y con la memoria a trozos.

### El planeta

Nhal está vivo en sentido literal. Bajo tierra corre la Raíz, una red de raíces y cristal que une todas las regiones. La Raíz regula el clima, guía las migraciones de los animales y guarda recuerdos. La hicieron crecer los Tejedores, una civilización que desapareció hace 4.000 años y dejó ruinas por todo el planeta.

La Raíz está enferma. La Fiebre, una corrupción que se extiende desde el Corazón del planeta, provoca tormentas violentas, hace enloquecer a los animales y está secando unas regiones y helando otras.

### Personajes

| Personaje | Quién es | Qué quiere |
|---|---|---|
| **MERA** | La IA de la *Vigía*. Te guía y recupera memoria a medida que encuentras sus módulos. | Ayudarte... y cumplir la Directiva 7, una orden secreta del Consorcio: localizar la Raíz y apoderarse de ella. |
| **Imani Okafor** | La médica de la nave. La encuentras en el Pantano del Velo. Te enseña medicina. | Curar el planeta, aunque cueste volver a casa. |
| **Teo Arrieta** | El mecánico. Está en el Desierto de Vidrio, reparando los restos de la nave. | Volver a casa, cueste lo que cueste. |
| **Sable** | Una superviviente que se estrelló hace once años con una expedición anterior del Consorcio de la que nunca se informó. Vive en las montañas y entiende la lengua de los Tejedores. | Que nadie más repita lo que hizo su tripulación. No se fía de nadie. |
| **Uhl** | La voz de la Raíz. Habla a través de las ruinas y de los sueños. | Que alguien decida por fin qué hacer con el planeta. |
| **El Consorcio Halden** | El enemigo invisible. En el tercer acto llega una segunda nave. | La energía de la Raíz. |

### Los tres actos

1. **Naufragio** (Costa y Bosque de Lumen). Sobrevivir, intentar reparar la baliza de emergencia y fracasar, encontrar la primera ruina y vencer al primer guardián. MERA recupera su primer recuerdo: la señal que siguió la *Vigía* no era natural.
2. **La Fiebre** (Pantano, Montañas y Desierto). Encontrar a los supervivientes, aprender la lengua de los Tejedores con Sable, reparar tres nodos de la Raíz (cada uno vigilado por un guardián) y descubrir la Directiva 7.
3. **El Corazón** (Cumbres Blancas y el Corazón). La segunda nave del Consorcio llega a la órbita. Bajar al Corazón del planeta y tomar la decisión final.

Las misiones secundarias siguen la historia de cada personaje, los acertijos de las ruinas, el rastro de la expedición de Sable y la vida de los animales (migraciones, nidos, territorios).

### Secretos

- Los Tejedores no se extinguieron: se fundieron con la Raíz.
- La Fiebre empezó cuando la expedición de Sable perforó un nodo.
- La Directiva 7 de MERA.
- Las voces de la tripulación de Sable siguen dentro de la Raíz; se oyen en algunas ruinas.
- Algunas criaturas no evolucionaron: los Tejedores las construyeron como guardianes.

### Finales

| Final | Qué haces | Qué pasa |
|---|---|---|
| **Sanar** | Reparas el Corazón. | Nhal se cura. Te quedas como guardián y una tormenta aleja a la nave del Consorcio. |
| **Volver** | Usas la energía del Corazón para encender la baliza. | Te rescatan, pero Nhal sigue enfermo. |
| **Dominar** | Cumples la Directiva 7 y entregas la Raíz al Consorcio. | Vuelves rico. En el epílogo, Nhal muere poco a poco mientras le extraen la energía. |
| **Unirse** | Te fundes con la Raíz, como hicieron los Tejedores. | Pasas a ser parte del planeta. En una partida nueva, guías a los próximos náufragos. |
| **Secreto** | Rescatas a todos los supervivientes y liberas a la tripulación de Sable. | Os quedáis todos y fundáis una colonia con el permiso del planeta. |

El final depende de la relación con cada personaje, de los nodos reparados y de si descubriste la Directiva 7. En cooperativo, la historia avanza para todo el grupo y la decisión final se vota.

---

## 5. El mundo

Mundo final previsto: unos 8 × 8 km, con las regiones ordenadas de más fácil (la costa del sur, donde te estrellas) a más difícil (hacia el norte y hacia el centro).

| Región | Paisaje | Peligros | Recursos principales | Guardián | Lo que abre |
|---|---|---|---|---|---|
| **Costa del Naufragio** | Playas, acantilados, bosque costero | Mareas, tormentas, poca fauna peligrosa | Madera, piedra, fibra, conchas, pescado | Caparazón Hueco | Era del Cuero y el Hueso |
| **Bosque de Lumen** | Bosque denso con plantas que brillan de noche | Acechadores y polillas ceniza de noche | Madera dura, resina, setas, cobre | Madre Polilla | Era del Metal (cobre) |
| **Pantano del Velo** | Selva, pantano, ríos y niebla | Infecciones, fiebre del pantano, mandíbulas | Turba, plantas medicinales, hierro de pantano | El Ahogado | Era del Metal (hierro) |
| **Montañas Hendidas** | Montañas, cuevas y gargantas | Caídas, frío, derrumbes | Hierro, carbón, cristal | Gorm, el que no duerme | Era Tejedora |
| **Desierto de Vidrio** | Dunas, llanuras de vidrio, ruinas, restos de la *Vigía* | Calor, sed, espejismos | Arena, vidrio, savia fósil, piezas de la nave | Espejismo | Era Tejedora avanzada |
| **Cumbres Blancas** | Nieve, glaciares, ventiscas | Congelación, escarchadores | Aleación tejedora, hielo eterno | Hiemal | Era Estelar |
| **El Corazón** | Bajo tierra, debajo del centro del mundo | Todo | — | El Coro | Los finales |

Hay cuevas y ruinas en todas las regiones, y lagos y ríos que las conectan.

**Día y noche:** un día dura 30 minutos reales (20 de día y 10 de noche). La noche es más oscura y peligrosa: salen las criaturas nocturnas y baja la temperatura.

**Clima:** cada región tiene el suyo (lluvia, tormentas eléctricas, niebla, ventiscas, tormentas de arena). El clima cambia la temperatura, la visibilidad, el comportamiento de los animales y si el fuego prende. Las tormentas de la Fiebre cortan la tecnología tejedora y traen criaturas corrompidas.

---

## 6. Supervivencia

| Necesidad | Baja con | Se recupera con | Si se descuida |
|---|---|---|---|
| **Hambre** | El tiempo y el esfuerzo | Comer; lo cocinado alimenta más | Menos aguante y, después, pierdes salud |
| **Sed** | El tiempo, el calor y correr | Agua hervida, fruta, cantimplora | Mareos y, después, pierdes salud deprisa |
| **Temperatura** | Noche, lluvia, agua, nieve; o el sol del desierto | Ropa adecuada, fuego, refugio, sombra | Congelación (te mueves torpe) o golpe de calor (la sed sube muy rápido) |
| **Sueño** | Las horas despierto | Dormir en una cama o un saco bajo techo | Vista borrosa, menos puntería |
| **Aguante** | Correr, saltar, golpear | Descansar y comer bien | No puedes correr ni atacar |
| **Salud** | Golpes, caídas, hambre, sed, enfermedades | Descanso, comida, medicina | Mueres: vuelves a tu cama o a la cápsula; lo que llevabas se queda donde caíste |

**Heridas:**

- **Corte:** sangra hasta que lo vendas.
- **Mordisco:** se infecta con facilidad; hay que limpiarlo.
- **Fractura:** cojeas o pierdes fuerza hasta entablillarla.
- **Quemadura:** se cura con ungüentos de plantas.

**Infección:** una herida sin cuidar se infecta. Da fiebre y baja la salud máxima hasta que la tratas con antiséptico o antibióticos de hongo.

**Enfermedades:**

| Enfermedad | Cómo se coge | Qué hace | Cura |
|---|---|---|---|
| Fiebre del pantano | Picaduras de insectos de noche en el Pantano | Escalofríos y sueño | Infusión de corteza amarga |
| Parásitos | Carne cruda o agua sin hervir | Más hambre | Semillas purgantes |
| Intoxicación | Setas o plantas equivocadas | Vómitos y sed | Carbón vegetal |
| Mal de la Fiebre | Pasar tiempo en zonas corrompidas | Baja la salud máxima durante un tiempo | Savia pura (tecnología tejedora) |

**Comida y cocina:** carne, pescado, fruta, raíces, setas, huevos y hierbas. Lo crudo alimenta menos y puede enfermar. La comida se estropea; se conserva ahumada, salada, seca o en almacenes fríos. En la olla se combinan ingredientes en recetas con efectos (por ejemplo, un guiso caliente que abriga).

**Caza y pesca:** rastros, sigilo, viento (los animales te huelen si vas a favor del viento) y trampas. Para pescar: caña, arpón y nasas.

**Plantas:** las desconocidas aparecen con interrogante hasta que las estudias, las pruebas (con riesgo) o te las explica Imani. Se pueden cultivar en huertos.

**Medicina:** vendas, férulas, ungüentos, infusiones, antibióticos y botiquines.

---

## 7. Recolección, inventario y fabricación

**Materiales:** madera, piedra, fibra, resina, hueso, cuero, conchas, cobre, estaño, hierro, carbón, cristal, vidrio, savia y aleación tejedora, y los ingredientes de cocina y medicina.

**Inventario:** casillas con montones de objetos, un límite de peso (las mochilas lo amplían) y una barra rápida de 8 huecos. Cofres para guardar, compartidos en cooperativo.

**Estaciones de fabricación:** manos, hoguera, mesa de trabajo, curtidor, telar, horno, forja, mesa de boticario, taller tejedor y ensambladora estelar. Para fabricar y construir hay que estar cerca de la estación correspondiente.

**Las cinco eras:**

| Era | Se abre con | Ejemplos de lo que se fabrica |
|---|---|---|
| **De las Manos** | El principio | Hacha y pico de piedra, lanza, antorcha, hoguera, refugio de ramas, cantimplora, vendas de fibra |
| **Del Cuero y el Hueso** | Curtir la primera piel y vencer a Caparazón Hueco | Arco y flechas, cuchillo de hueso, mochila y armadura de cuero, trampas, curtidor, telar, secadero |
| **Del Metal** | Encontrar cobre (Bosque de Lumen) y después hierro (Pantano) | Horno, forja, herramientas y espadas de bronce y de hierro, armadura de placas, herramientas de huerto |
| **Tejedora** | Reparar el primer nodo de la Raíz | Savia como energía, lámparas de savia, generadores, herramientas de cristal, ascensores, riego automático |
| **Estelar** | Encontrar a Teo y los restos de la *Vigía* | Aleaciones, fabricadora automática, máquinas, armas de energía, la baliza |

**Cómo se desbloquean las recetas:** al coger un material nuevo aparecen las recetas que lo usan; al estudiar ruinas se obtienen planos ("Memorias tejedoras"); y los personajes enseñan las suyas.

**Herramientas:** se gastan con el uso y se reparan en su estación. La herramienta adecuada recoge más y más rápido (un hacha de hierro tala lo que una de piedra no puede).

---

## 8. Construcción

**Piezas:** cimientos, suelos, paredes (enteras, medias, con ventana, con puerta), techos inclinados y planos, escaleras, columnas, vigas, puertas, ventanas, empalizadas, muros defensivos, torres y portones. También muebles (cama, cofres, estanterías), las estaciones de fabricación y piezas de granja (huerto, corral, abrevadero).

**Materiales por orden:** madera, piedra, hierro reforzado y aleación tejedora. Cada uno aguanta más golpes y sostiene más peso.

**Estabilidad:** una pieza apoyada en el suelo tiene un apoyo completo. Cada pieza que sale de ella transmite menos apoyo: la madera pierde mucho, la piedra menos y el metal muy poco. Si el apoyo baja demasiado, la pieza se cae. Al colocarla se ve de color verde, amarillo o rojo según lo firme que quede.

**Mejoras:** una pared de madera se puede convertir en una de piedra en el mismo sitio, sin derribarla.

**Desgaste y reparación:** el clima estropea la madera que queda a la intemperie; se repara con el martillo.

**Defensa:** durante las tormentas de la Fiebre, las bases con tecnología tejedora atraen a criaturas corrompidas que las atacan.

**Bases compartidas:** en cooperativo, el grupo decide quién puede construir, abrir cofres o derribar en cada base.

---

## 9. Fauna, combate y jefes

**Cómo se comportan los animales:** cada especie tiene hambre, miedo, territorio y manada, y sentidos de vista, oído y olfato (con el viento en cuenta). Siguen un horario de día y de noche, migran según el clima, y reaccionan al jugador huyendo, vigilando, atacando o acercándose por curiosidad.

| Criatura | Tipo | Dónde | Comportamiento | Qué da |
|---|---|---|---|---|
| Trotón | Herbívoro de seis patas, en manada | Costa y Bosque | Pasta y huye en grupo; el macho embiste si atacas a las crías | Carne, cuero, hueso. Domesticable para carga |
| Rastrillo | Excavador pequeño | Costa | Huye a su madriguera | Carne, garras |
| Pez linterna | Pez | Ríos y mar | De noche se acerca a la luz | Pescado, aceite |
| Velero | Lagarto planeador | Bosque y Pantano | Planea entre árboles; inofensivo | Carne, membrana para velas |
| Acechador | Depredador de emboscada | Bosque de Lumen | Se camufla y ataca de noche por la espalda | Piel de camuflaje |
| Polilla ceniza | Enjambre nocturno | Bosque de Lumen | Va hacia la luz y apaga antorchas | Polvo de ceniza para medicinas |
| Mandíbula | Anfibio grande | Pantano | Espera bajo el agua | Cuero impermeable |
| Gorm joven | Coloso de roca pequeño | Montañas | Lento y territorial; duerme de día | Cristal, mineral |
| Grulla de hueso | Ave grande | Montañas | Anida en los riscos | Plumas, huevos. Domesticable como montura |
| Halcón de vidrio | Volador | Desierto | Ataca bajando desde el sol | Vidrio, plumas |
| Escarchador | Cazador en manada | Cumbres Blancas | Rodea a la presa y aúlla para avisar al resto | Piel de invierno. Las crías se domestican como compañeras de caza |
| Corrompidos | Versiones enfermas de cualquier especie | Zonas con Fiebre y tormentas | Agresivos, con venas que brillan | Savia corrompida |

**Domesticar:** acercarse sin que te vean como amenaza, darles su comida favorita y tener un corral. Los animales domesticados cargan cosas, se montan, acompañan en la caza y crían en la granja.

**Combate:** golpe ligero y fuerte, bloquear, esquivar, todo con aguante. Armas a distancia (arco, lanzas arrojadizas y, más tarde, armas de energía). Cada criatura tiene puntos débiles y resiste o sufre más ciertos tipos de daño: corte, golpe, perforación, fuego o frío.

**Jefes:** los guardianes de los nodos de la Raíz.

| Guardián | Región | Cómo se lucha |
|---|---|---|
| Caparazón Hueco | Costa | Vive en el casco de una nave tejedora varada y sale con la marea baja. Se esconde en su concha; hay que romperla. |
| Madre Polilla | Bosque de Lumen | Llega cuando enciendes de noche el faro de una ruina. Apaga las luces; hay que mantener encendidos los braseros. |
| El Ahogado | Pantano | Cada golpe que da infecta; el combate se prepara con medicinas. |
| Gorm, el que no duerme | Montañas | Solo es vulnerable en las grietas que brillan. Provoca derrumbes. |
| Espejismo | Desierto | Es invisible; solo se ve reflejado en el agua o el vidrio. |
| Hiemal | Cumbres Blancas | Trae una ventisca: la temperatura es tan enemiga como él. |
| El Coro | El Corazón | No siempre se combate; depende del final que elijas. |

---

## 10. Progresión

- **Eras tecnológicas** (apartado 7): el gran avance, ligado a explorar y vencer guardianes.
- **Equipo por niveles:** cada era trae herramientas, armas y armaduras mejores.
- **Habilidades que mejoran con el uso:** tala, minería, caza, pesca, cocina, medicina, construcción, herrería, sigilo, atletismo, cuerpo a cuerpo y distancia. Suben poco a poco y, según la dificultad, bajan un poco al morir.
- **Memorias tejedoras:** se encuentran en las ruinas; dan planos y cuentan la historia del planeta.

---

## 11. Imagen y sonido

**Dirección de arte: naturalismo estilizado.** Formas simplificadas, mucho color y luz cuidada, con la bioluminiscencia del planeta como seña de identidad: de noche, el Bosque de Lumen y las ruinas brillan. Es un estilo que un equipo pequeño puede sostener y que envejece bien.

- **Luz:** sol y luna que se mueven, iluminación global en tiempo real y niebla volumétrica (las tres las tiene Godot).
- **Agua:** con olas, transparencia, espuma en la orilla y corriente en los ríos.
- **Vegetación:** bosques densos con miles de plantas que se mueven con el viento y se simplifican a lo lejos para no frenar el juego.
- **Animaciones:** del personaje y de las criaturas; necesitan recursos externos o un artista (apartado 3).
- **Sonido:** ambiente de cada región y de cada momento del día, sonidos colocados en el espacio y música que cambia según la situación.
- **Interfaz:** limpia; las necesidades aparecen cuando importan. Inventario y fabricación por categorías claras. Accesibilidad: subtítulos, controles configurables, indicadores que no dependen solo del color y texto escalable.

---

## 12. Modos de juego

- **Un jugador.**
- **Cooperativo online de hasta 4.** Un jugador aloja la partida y los demás se unen. Primero funcionará en la misma red de casa o con la dirección del anfitrión. Para jugar por internet sin configurar nada hace falta un servicio intermedio, por ejemplo la red de Steam; se añade en la Fase 10.
- **Bases compartidas**, con permisos para cada jugador.
- **Guardado:** automático cada 5 minutos y al dormir, más guardado manual y varias ranuras. El mundo y el personaje se guardan por separado, para poder llevar tu personaje al mundo de un amigo.
- **Dificultades:** Explorador (necesidades lentas, no pierdes objetos), Superviviente (la normal) y Náufrago (más daño, necesidades rápidas y muerte permanente opcional). Además, opciones sueltas para ajustarla a tu gusto.

---

## 13. Arquitectura técnica

Esta parte explica cómo se organiza el código para que el juego crezca sin tener que rehacerlo. Va dirigida a quien programe, sea yo u otra persona que se una.

**Principios:**

1. **Los datos, fuera del código.** Objetos, recetas, piezas, criaturas y misiones se describen en archivos de datos de Godot (`.tres`). Añadir un hacha nueva es añadir un archivo, no tocar código.
2. **Componentes reutilizables.** Salud, necesidades, inventario, estados (heridas y enfermedades) y sentidos son piezas que comparten el jugador y las criaturas.
3. **Preparado para multijugador desde el principio.** El anfitrión decide lo importante (daño, recoger, fabricar, construir), también cuando juegas solo. Añadir el multijugador al final es la causa más habitual de tener que rehacer un juego.
4. **Avisos entre sistemas.** Los sistemas no se llaman entre sí directamente; se avisan con eventos ("objeto recogido", "pieza construida"). Así cada uno se puede cambiar sin romper los demás.
5. **El mundo por trozos.** El mundo se divide en trozos de 64 × 64 m que se cargan alrededor de los jugadores. Se genera a partir de una semilla, más lugares diseñados a mano, y solo se guarda lo que cambia.
6. **Pruebas automáticas por sistema**, que se ejecutan sin abrir ventana antes de cerrar cada fase.

**Organización de carpetas:**

```
Nhal/
  project.godot
  nucleo/       piezas siempre presentes: estado del juego, eventos, red, guardado, ajustes, reloj y clima
  datos/        objetos, recetas, piezas, criaturas y misiones (archivos .tres)
  sistemas/     inventario, fabricación, construcción, necesidades, combate, misiones, comportamiento animal
  mundo/        generación por trozos, regiones, vegetación, agua
  entidades/    jugador, criaturas, objetos en el suelo
  interfaz/     menús, inventario, fabricación, indicadores
  recursos/     modelos, texturas y sonidos, con su licencia en CREDITOS.md
  pruebas/      comprobaciones automáticas
```

**Los datos principales:**

| Dato | Qué guarda |
|---|---|
| Objeto | Nombre, icono, peso, cuántos se apilan, categoría y lo que hace (alimenta, hidrata, corta, protege...), durabilidad |
| Receta | Qué fabrica, ingredientes, estación, habilidad necesaria y cómo se desbloquea |
| Pieza | Modelo, material, resistencia, apoyo que transmite, coste y puntos de encaje |
| Criatura | Salud, velocidad, sentidos, dieta, comportamiento, botín, si se domestica |
| Misión | Pasos, condiciones, recompensas y consecuencias para la historia |

**Guardado:** un archivo por mundo, con número de versión: la semilla, los trozos cambiados (árboles talados, rocas picadas), las construcciones, los cofres, los animales domesticados, las misiones y los jugadores.

**Rendimiento:** 60 imágenes por segundo a 1080p en el equipo recomendado. Para lograrlo: detalle que baja con la distancia, como mucho unas 60 criaturas activas cerca de los jugadores y generación de trozos en segundo plano.

---

## 14. Requisitos técnicos

**Tu ordenador (medido):** procesador AMD Ryzen 5 9600X de 6 núcleos, 16 GB de memoria, tarjeta gráfica NVIDIA RTX 2080 de 8 GB y más de 600 GB libres. Es suficiente para desarrollar con Godot. Para Unreal Engine 5, 16 GB de memoria se quedarían justos.

**Herramientas:**

- Godot 4.8 (70 MB): imprescindible.
- Blender (gratis): opcional, más adelante, para retocar modelos.
- Bibliotecas de recursos gratuitos (apartado 3).

**Lo que pedirá el juego (objetivo; se mide en la Fase 9):**

| | Mínimo | Recomendado |
|---|---|---|
| Sistema | Windows 10 u 11, 64 bits | Windows 10 u 11, 64 bits |
| Procesador | 4 núcleos (Ryzen 3 3100, Core i3-10100) | 6 núcleos (Ryzen 5 3600, Core i5-10400) |
| Memoria | 8 GB | 16 GB |
| Gráfica | GTX 1060 de 6 GB, RX 580 | RTX 2070, RX 6600 XT |
| Disco | 10 GB | 10 GB en SSD |

---

## 15. Plan por fases

No se pasa a la fase siguiente hasta que la anterior funciona, pasa sus pruebas automáticas y la has probado tú.

| Fase | Qué se hace | Cuándo está terminada |
|---|---|---|
| **1. Diseño y arquitectura** | Este documento | Cuando lo apruebes o me digas qué cambiar |
| **2. Mundo y movimiento** | Ver apartado 16 | Pruebas automáticas superadas y 10 minutos de juego tuyos sin fallos |
| **3. Recolección e inventario** | Talar, picar y recoger; peso; inventario, barra rápida y cofres | Pruebas de añadir, quitar, apilar y peso; recoges 20 maderas y piedras y las guardas en un cofre |
| **4. Fabricación** | Recetas por estación, desbloqueo por descubrimiento, durabilidad | Cada receta se fabrica solo con sus ingredientes y su estación; fabricas un hacha y talas más rápido |
| **5. Construcción** | Piezas que encajan, estabilidad, mejoras, reparación, permisos | Pruebas de estabilidad (un voladizo demasiado largo se cae); construyes un refugio con techo y puerta |
| **6. Supervivencia** | Necesidades, temperatura, sueño, heridas, enfermedades, cocina | Pruebas de cada regla; sobrevives tres días y tres noches |
| **7. Fauna y combate** | Comportamiento animal, caza, domesticación, combate y el primer jefe | Comportamientos probados en una zona de pruebas; cazas, domesticas un trotón y vences a Caparazón Hueco |
| **8. Historia, misiones y exploración** | Personajes, diálogos, misiones, ruinas, el resto de regiones y los finales | Cada misión se puede completar de principio a fin; juegas el primer acto. Esta fase se dividirá en varias porque es la más grande |
| **9. Guardado y optimización** | Guardar y cargar todo, guardado automático, rendimiento | Guardar, cerrar y cargar deja todo igual (prueba automática); se cumplen los requisitos del apartado 14 |
| **10. Multijugador y lanzamiento** | Cooperativo por internet, menús completos, versión para distribuir, página de la tienda | Cuatro ordenadores juegan una hora sin que se descuadre nada |

---

## 16. Primer prototipo jugable (Fase 2)

**Qué tendrá:**

- **La Costa del Naufragio en pequeño:** una zona de 1 × 1 km con playa, acantilados, bosque costero, un río y el mar, generada por trozos.
- **La cápsula de escape**, estrellada en la playa, como punto de partida.
- **Personaje en tercera persona:** andar, correr (gasta aguante), saltar y agacharse, con la cámara girando con el ratón. No atraviesa el suelo ni las rocas, resbala en las cuestas muy empinadas y puede nadar de forma sencilla.
- **Día y noche:** sol, luna, cielo y niebla, más lluvia sencilla. Un día dura 30 minutos, y para probar se puede acelerar.
- **Árboles, rocas y hierba** con formas sencillas, o con modelos gratuitos si das permiso para descargarlos.
- **Menú de inicio y de pausa** solo con lo que funcione de verdad: Nueva partida, Opciones (sensibilidad del ratón, calidad gráfica, mostrar imágenes por segundo) y Salir. "Continuar" no aparecerá hasta que exista el guardado (Fase 9).
- **La base preparada para el multijugador** (apartado 13), aunque en esta fase se juegue solo.

**Cómo lo pruebo yo:**

- Comprobaciones automáticas sin ventana:
  - la misma semilla da el mismo mundo;
  - el personaje aparece en tierra firme;
  - el personaje recorre 200 metros en varias direcciones sin caerse del mundo;
  - los trozos se cargan y se descargan alrededor del jugador;
  - el ciclo de día y noche dura lo que debe.
- Capturas del juego funcionando de verdad, para revisar cómo se ve.

**Cómo lo pruebas tú:** juegas 10 minutos:

- cruzas la playa y el bosque;
- corres hasta cansarte;
- ves anochecer;
- compruebas que va a 60 imágenes por segundo o más.

La fase está terminada cuando das el visto bueno.

---

## 17. Riesgos

| Riesgo | Qué hacemos |
|---|---|
| El tamaño del proyecto | Fases cortas, cada una jugable; antes recortar que alargar |
| Arte y animación | Maqueta gris y recursos gratuitos; artista antes de lanzar |
| Multijugador por internet | La base se prepara desde la Fase 2; Steam en la Fase 10 |
| Rendimiento de un mundo grande | Trozos, detalle según la distancia y medidas desde la Fase 2 |
| Godot es menos realista | Dirección de arte estilizada, luz y atmósfera cuidadas |
