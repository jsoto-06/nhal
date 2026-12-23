# Nhal: guía de arte

Versión 1, propuesta del 21 de diciembre de 2026. Sustituye al "naturalismo estilizado" de formas simples del apartado 11 de `DISEÑO.md` cuando la apruebes.

## Dirección: naturalismo estilizado de alta calidad

Materiales y luz creíbles; siluetas y colores algo exagerados y ordenados. Ni dibujo animado ni fotografía.

**Cinco reglas**

1. **Silueta primero.** Cada árbol, roca y criatura se reconoce en sombra.
2. **Materiales con relieve, colores limpios.** Texturas PBR, con el color unificado hacia la paleta de su región. Nada de colores planos ni ruido fotográfico.
3. **La noche nunca es negra.** Siempre se lee el suelo y el horizonte; la luz viva guía.
4. **La luz viva significa algo.** La bioluminiscencia es vida de la Raíz: nunca es decoración al azar.
5. **Lo humano contrasta.** La *Vigía*, la cápsula y las bases usan formas rectas y luz cálida frente a lo orgánico y frío de Nhal.

## La bioluminiscencia

| Color | Significa |
|---|---|
| Turquesa `#4FE3C8` | La Raíz sana |
| Azul violeta `#7D7BF0` | Vida nocturna corriente |
| Rojo carmesí `#D8354F` | La Fiebre |
| Ámbar `#E8B35A` | Tecnología humana (no es bioluminiscencia) |

De día casi no se ve; al anochecer se enciende poco a poco. Se concentra en puntos (base de troncos, raíces, interior de setas), nunca cubre objetos enteros.

## Las siete regiones

| Región | Colores principales | Formas | Aire | Luz viva |
|---|---|---|---|---|
| Costa del Naufragio | Arena tostada `#C8A878`, roca gris pardo `#6E665C`, verde oliva `#5E7A45`, mar verde azulado `#1F6B72` | Rocas redondeadas, árboles torcidos por el viento | Brisa, bruma ligera de mar | Plancton en las olas, algas en rocas |
| Bosque de Lumen | Verde profundo `#24443A`, corteza violácea | Troncos altos, setas grandes, helechos | Esporas flotando | La más intensa: turquesa y violeta |
| Pantano del Velo | Oliva sucio `#4A4C30`, pardo | Raíces aéreas, juncos, lianas | Niebla baja y densa | Escasa; rojo en las zonas enfermas |
| Montañas Hendidas | Gris azulado, óxido | Aristas, losas, gargantas | Aire claro, polvo | Cristales y grietas |
| Desierto de Vidrio | Ocre, verde vidrio | Dunas largas, láminas de vidrio | Calima y arena | Reflejos; luz viva dormida |
| Cumbres Blancas | Blanco azulado, sombras azules | Picos, hielo, cornisas | Nieve y ventisca | Auroras y vetas bajo el hielo |
| El Corazón | Negro violáceo, turquesa | Cueva orgánica, raíces colosales | Partículas lentas | Ella es la única luz |

## Construcciones por eras

Ramas y cuerda → madera labrada y cuero → piedra y metal → cristal tejedor con savia → aleación estelar. Cada era se distingue por la silueta, no solo por el color.

## Personajes y criaturas

Anatomía creíble: articulaciones claras, peso al andar, piel con textura, ojos que miran. Seis patas en la fauna de la Raíz como rasgo común. Requieren un artista o paquetes comprados; no los puedo fabricar yo con calidad comercial.

## Luz por momento del día

| Momento | Sol o luna | Sombras | Niebla |
|---|---|---|---|
| Mañana | Cálido suave | Azuladas, abiertas | Bruma baja |
| Mediodía | Casi blanco, sin quemar la arena | Definidas | Mínima |
| Atardecer | Naranja rasante | Largas | Dorada |
| Noche | Luna azul | Suaves, nunca negras | Azul, con profundidad |

## Presupuesto técnico (1080p, 60 imágenes por segundo)

Orientativo; se corrige midiendo.

- Imagen completa: menos de 12 ms en una RTX 2070.
- Triángulos en pantalla: hasta 3 millones.
- Hierba: menos de 30 triángulos por mata. Árbol: 5.000–15.000 de cerca, menos de 500 de lejos. Roca: 500–5.000. Personaje o criatura: 15.000–40.000.
- Texturas: 2K para suelos y rocas, 1K para lo pequeño, comprimidas. Memoria de vídeo por debajo de 4 GB.
- Calidad baja sin niebla volumétrica ni sombras de contacto, para la GTX 1060.

## Reglas para no romper el juego

1. No se cambia `terreno.altura` ni `trozo.generar`.
2. Ningún identificador de `datos/` cambia.
3. Los modelos se ajustan a los choques actuales, no al revés.
4. La decoración nueva usa su propio azar y no es recogible.
5. Todo recurso externo se apunta en `CREDITOS.md` con autor, enlace y licencia.

## Recursos

Preferencia: **CC0** ([Poly Haven](https://polyhaven.com/license), [ambientCG](https://docs.ambientcg.com/license)): uso comercial permitido y sin obligación de citar.

Aviso comprobado: los árboles y plantas de Poly Haven son de calidad de cine (de 280.000 a 4,7 millones de triángulos). Para usarlos en el juego hay que reducirlos, probablemente con Blender (gratis).

## Etapas de la Costa del Naufragio

Cada una se prueba y la apruebas antes de la siguiente.

| Etapa | Qué se ve | Dónde |
|---|---|---|
| **1A** | Suelo con texturas, agua con olas y espuma, luz y niebla, algunas rocas | Escena aparte |
| **1B** | Árboles, hierba, plantas y rocas grandes, con viento; plancton y algas luminosas | Escena aparte |
| **1C** | La cápsula y restos del naufragio | Escena aparte |
| **2** | Lo aprobado entra en la Costa del juego | El juego |
| Después | Personaje, fauna y las otras regiones, una a una | El juego |

La escena de referencia no será definitiva hasta completar 1A, 1B y 1C.
