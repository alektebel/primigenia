# Taller de aspecto: ajustar cómo se ven las criaturas, sin tocar código

Una herramienta para que ajustes tú las bocas, los ojos, los cuernos y las proporciones de las criaturas. Cambia solo el **aspecto**: no toca el juego (la simulación nunca lee estos números).

## Cómo abrirlo
Desde la carpeta del repositorio, en una terminal:

    tools/look-tuner.sh

Se abre en la tarjeta gráfica. Para empezar en una criatura concreta: `tools/look-tuner.sh -- --creature=merodeador` (y `-- --en` para el inglés; el botón **ES / EN** abajo a la izquierda también lo cambia).

## Cómo mover la vista
- **Arrastrar con el botón izquierdo**: girar alrededor de la criatura.
- **Rueda**: acercar y alejar.
- **Botón derecho** o **Mayús + arrastrar**: desplazar la vista.
- **Doble clic** sobre un punto: centrar la vista ahí.
- **Frente / Lado / Arriba / Cabeza**: vistas fijas (Cabeza es el primer plano de la boca).
- **Mandíbula abierta**, **Caminar** (camina sin moverse de sitio) y **Boca nueva** (el cráneo nuevo encendido o apagado) son interruptores.
- **La boca de la primera criatura, Merodeador, Garfio y Rondo no se ajusta aquí.** En el juego llevan una boca nueva con calavera propia; el taller muestra y cambia la anterior, así que esos números no se verán en el juego.
- La **miniatura** de abajo a la derecha enseña la criatura como la ve la cámara del juego (a mitad de escala).
- **Clic** sobre una pieza: se ilumina y el panel de la derecha pasa a enseñar la regla de proporciones de su familia (arriba del todo).

## Un ejemplo en seis pasos: hacer más profunda la mandíbula de abajo de Inicial A
1. En la lista de la izquierda elige **Inicial A (pastor)**. Lleva un cráneo de caballo de vista previa (el juego le pone su propio «romo»; ver el paso 6).
2. Pulsa **Cabeza** y enciende **Mandíbula abierta**.
3. En el panel de la derecha abre **Mandíbula y mejilla** y arrastra **Profundidad de la mandíbula** de 1,35 hasta 1,45. El nombre se pone naranja con un punto ●, una rayita azul marca el valor de fábrica y el botón ↺ lo devuelve. La criatura se rehace sola mientras arrastras (una «…» arriba indica que está trabajando).
4. Mantén pulsado **Comparar** para ver cómo estaba lo **guardado**; suéltalo para volver a tu cambio. **Ctrl+Z** deshace, **Ctrl+Mayús+Z** rehace.
5. Pulsa **Guardar** (o Ctrl+S). Se escribe `godot/data/looks/overrides.json` (el título deja de mostrar «●» y el botón la «*»). Solo se guardan los valores que difieren de los de fábrica.
6. Para verlo fuera del taller: cualquier herramienta que dibuje criaturas lee ese archivo; por ejemplo `python3 tools/media/criaturas.py run --only inicial-a` rehace el vídeo «con cráneo» con tu mandíbula. **Ojo:** en el juego la boca de cráneo sigue apagada a propósito (`Exemplars.NEW_MOUTH`, en `godot/creature/exemplars.gd`, hasta que apruebes las bocas), y Inicial A lleva su romo, no un cráneo. Las criaturas que ya llevan boca de cráneo son Espinodo, Garfio, Merodeador e Inicial E; con el interruptor encendido tu cambio se ve en el juego tal cual. Si tocas la boca de Merodeador (aspecto «gato»), lo ves en el juego en cuanto se enciende.

## Para qué sirve cada grupo de deslizadores (panel derecho)
- **Boca de esta criatura**: *Aspecto que lleva* elige el cráneo (inicial, lobo, gato, cocodrilo, caballo, jabalí, roedor, oso, pico). Los grupos de debajo (Forma del hocico, Mandíbula y mejilla, Dientes, Labios y nariz, Colores, Base) ajustan ese aspecto. **Cambiar un aspecto cambia a todas las criaturas que lo llevan.** Cada deslizador llega solo hasta su rango seguro (el de los comentarios de `mouth_looks.gd`); fuera de él la malla sigue siendo válida pero se notan las uniones.
- **Esta especie: multiplicadores**: solo para la criatura elegida (tamaño del ojo, altura del ojo, cuerno, cresta, romo, pinzas). Actúan dentro de los límites de la regla de proporciones.
- **Pieza elegida**: la regla de proporciones de la familia de la pieza que has pulsado (ojos, boca, patas y pies, cuernos, crestas, orejas…). **Esto cambia a TODAS las criaturas.**
- **Guardar como nuevo aspecto**: guarda los números actuales de la boca como un aspecto nuevo con nombre (la criatura lo lleva desde entonces y el aspecto original vuelve a sus valores).
- **Exportar nota**: escribe `godot/data/looks/nota-cambios.txt` y la copia al portapapeles: un resumen de lo que cambió respecto a los valores de fábrica, para pasárselo a quien planifica.

## Cómo deshacer un cambio ya guardado
- Desde el taller: pulsa ↺ en el deslizador (o Ctrl+Z si no has cerrado) y **Guardar** otra vez.
- A mano: abre `godot/data/looks/overrides.json` y borra la entrada, o **borra el archivo entero**: sin archivo (o vacío, `{}`) todo vuelve a los valores de fábrica. El taller nunca modifica código.
