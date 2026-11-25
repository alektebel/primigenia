# Brief (QUEUED, design first): start page, one planet in six epochs, reached from a galaxy

Owner, 2026-11-25: "put also on queue design the start page on a galaxy ... this video is cool to design a galaxy (would you change the startup?)".
Status: queued. Nothing is built until the owner confirms the 10-line plan. No tracker test yet: create one before launching.
Video: "Procedurally Generated Galaxy in Three.js tutorial" (Seabass), https://www.youtube.com/watch?v=rd_VCToelw4; local copy
~/Desarrollo/cpore-refs/videos/galaxy-threejs-rd_VCToelw4.webm (never commit). Only a 20-frame sheet was looked at: gaussian core, spiral
arms of star sprites, a haze layer, bloom. Technique reference only.

## Findings (2026-11-25)
- Godot 4.7, gl_compatibility, base 1280x720, boot game/main.tscn -> Game.goto_menu() -> game/menu/main_menu.tscn (main_menu.gd, 501 lines, cards).
- Creature: continue_game (save slot scenario), play_creature (Game.begin_creature), play_plain (begin_creature(true)); Creator -> Game.goto_studio;
  Cell -> _play_cell. Data: Game.player_genome().name, Game.cell_legacy(). Keep these entry points and their tests (test_menu.gd, test_entry_loading.gd).
- Fonts: Alegreya Sans / Alegreya Italic. Accent: the prompt says "ambar actual"; the menu uses both Palette.GOLD and Palette.COPPER. ASK which one.
- Overlap: docs/plans/island-realism.md s12 (O1 planet scene, orbit-to-nest shot) and A98 (4). Share one planet, do not build two.
- gl_compatibility: check bloom and SubViewport cost; the galaxy as one MultiMesh or a shader, not thousands of sprites.

## Open questions
1. Galaxy: short skippable opening (galaxy -> star -> planet) before the planet menu, or the background itself? Claude recommends the opening.
   The prompt forbids a uniform star field and wants few stars, so galaxy and planet are not shown at once.
2. Accent: GOLD or COPPER.
3. Who builds: Claude recommends Fable for art direction and capture critique, Sonnet for code (AGENTS.md: Fable does not write project code).

## Prompt (written by Fable 5.2, pasted by the owner, verbatim)
Rediseña la pantalla de selección de fase de Primigenia (Godot). Antes de escribir nada, inspecciona el proyecto: versión de Godot y renderizador en project.godot, la escena actual del menú, cómo lanza cada fase y de dónde salen los datos de la partida (nombre de la criatura, legado de la célula). Resume lo que encuentres y tu plan en 10 líneas y espera mi confirmación.

CONCEPTO
Un único planeta, el mismo mundo, visto en seis épocas. El jugador no elige una tarjeta: elige un momento de la historia del planeta y el planeta se transforma delante de él. Las épocas, en orden: Cell, Creature, Band, Realm, Industry, Space.

EL PLANETA (la pieza que importa)
- Escena 3D en un SubViewport, con la interfaz de Control por encima.
- Un solo ShaderMaterial con un uniform `epoch` (float 0–5) que interpola entre estados. Nada de seis materiales ni seis mallas.
- Qué distingue cada época, exagerado lo necesario para que se lea desde órbita:
  0 Cell: mundo primordial. Océano oscuro, roca desnuda, sin verde, resplandor volcánico en el lado nocturno, bruma anaranjada densa.
  1 Creature: continentes con vegetación, atmósfera azul limpia, nubes.
  2 Band: igual que el anterior más unos pocos puntos cálidos aislados en el lado nocturno (hogueras).
  3 Realm: cúmulos de luces en costas y ríos, manchas de tierra despejada.
  4 Industry: redes densas de luz, bruma parda, hielo polar en retroceso.
  5 Space: luces en todo el lado nocturno, destellos de satélites y una estructura orbital fina.
- Continentes generados por ruido con semilla fija: la geografía debe ser reconocible como el mismo mundo en las seis épocas.
- Atmósfera por fresnel, terminador día/noche suave, rotación lenta. Al cambiar de época, Tween de `epoch` de unos 0,8 s y un ligero movimiento de cámara. Sin fundidos a negro.

COMPOSICIÓN
- El planeta es enorme y está recortado por el borde del encuadre: ocupa en torno al 60 % de la pantalla, descentrado. No es un icono, es el fondo.
- El texto va directamente sobre la escena, sin paneles, tarjetas ni cajas. Si falta contraste, se resuelve con la posición del texto sobre el espacio oscuro, no con un rectángulo detrás.
- Selector de época: una regla fina con seis marcas y su nombre, como una escala de tiempo geológico. La marca activa se distingue por peso y color, no por un halo.
- Una sola acción primaria visible. Para Creature: Continue como primaria; Creator y Start plain como acciones de texto secundarias. Para Cell: una única acción de entrar.
- Épocas bloqueadas (Band, Realm, Industry, Space): se pueden seleccionar y el planeta se transforma igual, pero no hay acción de jugar, solo "Coming soon". El avance visual es el incentivo; nada de candados.
- Conserva los datos existentes: "Your creature: …" y "Your cell's legacy: …" con sus valores reales, como texto, no como chips.
- Conserva Quit, el título Primigenia y el subtítulo actual.

PROHIBIDO (esto es lo que hace que parezca generado)
- Tarjetas, paneles redondeados, botones píldora, sombras, halos, bordes brillantes.
- Degradados en la interfaz. Los únicos degradados son los del planeta y su atmósfera.
- Más de un color de acento. Usa el ámbar actual y neutros.
- Iconos decorativos, emojis, candados, insignias, texto de relleno inventado.
- Todo centrado y simétrico.
- Campo de estrellas uniforme tipo salvapantallas: pocas estrellas, de brillo desigual.
- Tipografías nuevas: usa la fuente que ya tiene el juego, con dos o tres tamaños como mucho.

CRITERIOS DE ACEPTACIÓN
- Las seis épocas se distinguen entre sí en una captura reducida a 200 px y en escala de grises.
- Navegable entero con teclado y mando (izquierda/derecha cambia de época, aceptar lanza la primaria).
- Correcto a 1280×720 y 1920×1080 sin texto solapado con el planeta iluminado.
- 60 fps en mi máquina; dime el coste del shader si no llega.
- Lanzar Cell y Creature sigue funcionando exactamente como ahora.

PROCESO
Primero solo el planeta con su shader y un slider de depuración para `epoch`; enséñame capturas de las seis épocas. No toques la interfaz hasta que yo dé por bueno el planeta. Después la composición y la interacción. Tras cada paso, haz una captura y critícala tú mismo contra la lista de prohibidos antes de enseñármela.
