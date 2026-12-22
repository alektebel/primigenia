# Ver todas las criaturas en Blender

Un solo archivo con todas las criaturas del juego tal como están ahora, para mirarlas dando vueltas. Lo que cambies aquí **no afecta al juego**: son copias.

## Abrirlo

```
blender build/blender-cast/criaturas.blend
```

(desde la carpeta del proyecto). Se abre ya en vista **Material Preview** (con colores y dibujo de la piel), mirando a todo el grupo: las criaturas están en una cuadrícula, cada una sobre un disco verde, con su nombre delante. A la izquierda hay un poste rojo y blanco de **1,8 m** (una persona) para comparar tamaños.

## Una criatura cada vez, y su evolución

- `build/blender-cast/uno/NN-nombre.blend`: una sola criatura, tal como está en el juego, para validarla. La lista y el orden están en `build/blender-cast/uno/LISTA.txt`.
- `build/blender-cast/progreso/NN-nombre.blend`: sus versiones en fila (antes, hoy, lo que está en curso), con un texto debajo que dice qué cambió y qué falta. Hay una cámara `camara FILA` y una por versión.

```
blender build/blender-cast/uno/01-inicial.blend
blender build/blender-cast/progreso/01-inicial.blend
```

## Los cinco controles que necesitas

| Qué quieres | Cómo |
|---|---|
| Girar alrededor | Mantén la **rueda del ratón apretada** y arrastra (middle mouse drag) |
| Desplazarte de lado | **Shift** + rueda apretada y arrastra |
| Acercar / alejar | **Rueda** del ratón |
| Centrar en una criatura | Haz **clic** en ella y pulsa **`.`** del teclado numérico (numpad `.`) con el ratón sobre la vista 3D |
| Cambiar cómo se ve | Tecla **Z** y elige: *Solid* (rápido, gris), *Material Preview* (con color), *Wireframe* (malla) |

Consejo: si pulsas `.` y se centra solo en una pata, haz el clic en el cuerpo, o ve al panel de la derecha (Outliner), clic derecho sobre el nombre de la criatura (la carpeta/colección) → **Select Objects**, y luego `.` con el ratón sobre la vista: se centra en la criatura entera.

## Esconder y mostrar criaturas (Outliner)

El **Outliner** es la lista arriba a la derecha. Cada criatura es una *colección* con su nombre. Al lado de cada una hay un **ojo**: clic = la escondes / la vuelves a mostrar. **Ctrl + clic** en el ojo deja visible *solo* esa. Las criaturas con "(bocas nuevas)" en el nombre son la misma criatura con las bocas de cráneo nuevas (todavía no aprobadas para el juego); solo aparecen las que cambian.

Hay también colecciones **ESCALA 1.8 m**, **LUZ Y SUELO** y **CAMARAS**.

## Saltar entre cámaras

Hay una cámara por criatura (`cam_Nombre`, vista de tres cuartos por delante) y `cam_TODAS`, que ve todo el grupo.

- Menú **View → Cameras → Set Active Object as Camera** (elige antes la cámara en el Outliner, colección CAMARAS) y luego **numpad 0** para mirar por ella.
- Para volver a moverte libremente: gira o desplázate con el ratón (sales de la cámara solo), o pulsa numpad 0 otra vez.
- Más rápido: en el Outliner, clic en el nombre de una cámara, con el ratón sobre la vista 3D pulsa **Ctrl + numpad 0** (la cámara elegida pasa a ser la activa y miras por ella).

## Qué no es igual que en el juego

La piel y los colores están "hechos foto" (textura) desde el propio juego; el brillo, la humedad, el hinchado de músculos al respirar o mover las patas y la luz del juego **no** se exportan. Las criaturas están en reposo, de pie. Ver `docs/evidence/blender-cast/` para las capturas de comprobación.

## Volver a generarlo

`tools/blender-cast.sh` (tarda unos 15 minutos y usa solo CPU). Con `BLENDER_CAST_WT=/ruta/al/worktree` lo exporta desde otro worktree (por ejemplo cuando se unan las bocas nuevas).
