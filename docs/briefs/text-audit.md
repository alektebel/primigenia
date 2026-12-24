# Text on trial: audit (A256)

Advances: the rule "every piece of on-screen text must fight for its existence" (owner, 2026-12-22, A256). Pillar: the world tells it, not the interface.
How it was counted: `godot/game/tests/text_trial_shots.gd` plays the prologue with the tutorial-following bot (seed 1, 1280x720, Spanish) and `text_census.gd` lists every string that is really drawn, at every step.
A word has two letters or more; key names (K, Alt, Esc) and numbers are not words. Before = `ui/first-steps` 822a19c1. Behind the editor the stage HUD is still drawn but covered: it is left out of the counts.

## Worst moments before
End card 98 words, settings 98, lineage end 47 (of which 31 from the HUD behind it), giving the reed and the leader's song 48 to 50, the egg on the ground 48. In the song five things said the same: card, strip, hint over the leader, skill keys, notes over the leader.

## One voice at a time
| Moment | Speaks | Silent |
|---|---|---|
| A tutorial step is up | the strip: picture or key, up to five words (more only when the player is stuck) | the card keeps its title, its line is held; whispers; hint line |
| Any other moment of a task | the card's one line | raid, herd and reed lines, the 60 s reminder's line (card and mark light up instead) |
| A task is done | the card: its title ticked in green, 2.2 s, with the chime | "Tarea cumplida", "... ✓" |
| The player asked for something impossible | the answer strip | the tutorial strip |
| Fight | the card's line | strip, foe's name over its head, OPEN after three times |
| Menu, journal, end card, lineage end | that screen | card, pack, marks, hint line |

## Verdicts
| Text | Verdict | Reason, and what carries it now |
|---|---|---|
| "Tareas" on the card | CUT | five marks and the K key say it is the list |
| "También: ..." on the card | CUT | the second open ring, and the map |
| Card's line | SHORTEN | only carrier of what to do; 25 lines, mostly 10-18 words, now 3-8 |
| Card's line under the strip | ONLY WHEN NEEDED | the strip is saying it |
| "Tarea cumplida: X" and "X ✓" | REPLACE | tick on the card, chime |
| "Todas las tareas cumplidas", "Los primeros pasos quedan atrás" | CUT | five green marks, end card |
| 60 s reminder | REPLACE | card frame and mark light up; the line is on the card already |
| Name on the goal mark ("Líder de la manada") | CUT | the card names it, the mark points; metres stay |
| "Explorador viene / se llevó / huevo en el suelo / devuelto" | REPLACE | same event lights up card, mark and map |
| Herd lines (accepts you, liked it, ran off, joins you, waits), "Tienes una caña..." | CUT in the prologue | card's line. This also ends "bite the mound" against "wait for the herd" |
| "El líder llama: 3 encanta → ..." | CUT in the prologue | notes over the leader, key cap in the strip |
| "Un nuevo rastro de vida" (every fight won) | CUT | the foe falls, DNA flies to you |
| Strip sentences | SHORTEN | the mouse or key picture is half the sentence: "Haz clic en el suelo para caminar" → [mouse] "Camina", and a ring on the ground from the start |
| Strip: Abre Armas, Pulsa Hecho, Ahora pulsa Evolucionar | REPLACE | frame on the button and a mouse beside it; words only after 8 s |
| "Saltar tutorial (Y)" | SHORTEN, then icon | "Saltar (Y)" in the five start steps, × after |
| "E: Editar criatura" | REPLACE | E key and DNA glyph; words under the pointer |
| "Nuevo: cola espinosa, púa" at the nest | REPLACE | copper dot on that glyph; the names under the pointer |
| "Parte nueva: X. Edítala en el nido." | SHORTEN | "Nuevo: X": the reward's name, once |
| "Enviar a casa" x3 | ONLY WHEN NEEDED | under the pointer, or when the task asks for a free place |
| "Haz un aliado" on a free place | REPLACE | faint friendship glyph |
| Pack names | KEEP | the only way to tell siblings apart (option for the owner) |
| Info card: rows with "?" | CUT | a fact not known is not a fact |
| Info card: "0%", "En tu manada", "Vinculado", "✓ comprendido", "descubierto" | REPLACE | ring that fills, green dot |
| Info card in a fight | ONLY WHEN NEEDED | name and weak spot |
| Name, relation and keys over the picked creature | CUT | name on the card, relation in the arrows' colour, keys on the skill bar |
| Verb name beside an armed verb | ONLY WHEN NEEDED | the circle lights up; name under the pointer |
| Mode ring names | KEEP | already only the first three times |
| "ABIERTO" | ONLY WHEN NEEDED | three times a game, then gold ring and chime |
| Damage numbers, "Caído" | KEEP | asked for by the owner in the fight notes |
| "Aún no: espera un momento" when biting too fast | KEEP | owner, 2026-12-22: say why, every time. It is the noisiest text left in a fight (option for the owner) |
| Other refusals (social, terrain) | KEEP | the same decision |
| Signs over egg and reeds | CUT | the ! or the goal mark |
| "Montículo saqueador" over the mound | KEEP | a player asked "what is this?" |
| "Mantén Alt: si corres, huyen" when running at the herd | ONLY WHEN NEEDED | shortened; only at the mistake |
| Fight line | SHORTEN | "Clic: morder. Clic derecho: esquivar." The dodge has no other carrier |
| Why you lost | KEEP | only carrier; shortest forms |
| "Pulsa una tecla para continuar", "De vuelta en el nido" on death | CUT | the fog lifts by itself in 2.6 s; you see the nest |
| Lineage end | SHORTEN | "No quedan huevos." and the button |
| Song duel: key list, "confianza 0 / 60", "seguidas", lane names | CUT | digits on the pads, the bar, x2 |
| Song duel: whose turn it is | KEEP | the turn is everything |
| Editor: "2 piezas. Quedan 9..." | SHORTEN | "2 / 11"; how to win them under the pointer, or in full words when the tab is empty |
| Editor: second "ADN", "· volver al nido", question over "Evolucionar · 8 ADN" | CUT | said twice |
| Editor: tab and part names, Cancelar, Hecho | KEEP | the controls themselves |
| Main menu: "Evoluciona en la isla.", "Tu criatura: Starter E" | CUT | the title above; a file's name (a player's own name stays) |
| Main menu: tagline, future stages, version | KEEP | identity (option for the owner) |
| Pause: the sentence about N | REPLACE | N as the key of "Carpeta de notas" |
| Settings | KEEP | labels of controls, read on purpose |
| Loading: "Levantando la isla"... | CUT | the bar; the tips stay |
| Saved, loaded, save failed | KEEP | only carrier |
| Journal: page hint and "se rellena cuando la conoces" | SHORTEN, CUT | key glyphs; "Aún sin conocer" |
| End card | SHORTEN | 98 words on screen → 23: five ticks instead of five sentences |

## Words and texts on screen, before → after

| Still | Words | Texts |
|---|---|---|
| menu_apertura | 6 → 6 | 2 → 2 |
| menu | 24 → 15 | 9 → 7 |
| saltado | 32 → 16 | 12 → 7 |
| nido_sin_tutorial | 27 → 13 | 12 → 6 |
| hermano_elegido | 45 → 23 | 27 → 16 |
| hermano_amistad | 45 → 23 | 24 → 13 |
| pieza_nueva | 33 → 17 | 14 → 7 |
| pausa | 43 → 17 | 19 → 12 |
| ajustes | 98 → 72 | 57 → 50 |
| guardado | 29 → 15 | 13 → 7 |
| diario | 40 → 18 | 18 → 11 |
| muerte | 39 → 10 | 14 → 4 |
| canto_duelo | 39 → 14 | 16 → 7 |
| tarjeta_final | 96 → 23 | 17 → 6 |
| fin_del_linaje | 47 → 10 | 15 → 3 |
| egg_back_egg_wait | 25 → 13 | 11 → 6 |
| move | 36 → 8 | 14 → 6 |
| look | 36 → 9 | 14 → 6 |
| zoom | 35 → 9 | 14 → 6 |
| walk | 36 → 10 | 14 → 6 |
| goal | 37 → 17 | 14 → 8 |
| egg_back_egg_coming | 32 → 13 | 13 → 5 |
| bite | 35 → 9 | 14 → 5 |
| egg_back_egg_scout | 34 → 10 | 12 → 5 |
| pelea | 39 → 11 | 17 → 6 |
| egg_back_egg_dropped | 48 → 17 | 15 → 7 |
| friend_herd_walk | 46 → 12 | 16 → 6 |
| sneak | 43 → 10 | 14 → 5 |
| friend_herd_stay | 40 → 10 | 14 → 5 |
| friend_herd_reed | 44 → 15 | 13 → 5 |
| friend_herd_give | 50 → 12 | 14 → 5 |
| gift | 50 → 13 | 20 → 9 |
| friend_herd_answer | 48 → 13 | 22 → 9 |
| song | 48 → 13 | 22 → 9 |
| friend_friend_slot | 44 → 15 | 13 → 6 |
| home | 40 → 17 | 13 → 8 |
| friend_friend_join | 40 → 10 | 13 → 4 |
| join | 39 → 8 | 13 → 4 |
| nest_mound_go | 34 → 8 | 13 → 5 |
| nest_mound_bite | 35 → 26 | 12 → 11 |
| evolve_grow_go | 32 → 10 | 11 → 5 |
| evolve_grow_edit | 42 → 11 | 15 → 5 |
| edit | 37 → 11 | 14 → 5 |
| weapons | 20 → 12 | 15 → 12 |
| spines | 43 → 19 | 20 → 16 |
| done | 22 → 12 | 15 → 12 |
| confirm | 33 → 18 | 19 → 15 |
| editor | 16 → 12 | 13 → 12 |
| editor_con_puas | 16 → 12 | 13 → 12 |
| editor_hecho | 28 → 18 | 17 → 15 |
| fin | 98 → 23 | 17 → 6 |
| **all 51 stills** | **2024 → 758** | **802 → 430** |

## Inventory before the cut
Words in brackets, then the key in `strings.gd` and the script. In the editor's stills the stage HUD is listed too, though the editor covers it.

### menu_apertura: 6 words, 2 texts

- `Pulsa una tecla para saltar` (5) `skip_hint` ui/skip_gate.gd:54
- `0.1.0-alpha` (1) main_menu.gd

### menu: 24 words, 9 texts

- `Primigenia` (1) start_screen.gd
- `Semillas de la oscuridad entre las estrellas echan raíces.` (9) `tagline` game/menu/main_menu.gd:159
- `Criatura` (1) `stage_creature` game/menu/main_menu.gd:173
- `Evoluciona en la isla.` (4) `stage_creature_line` game/menu/main_menu.gd:173
- `Tu criatura: Starter E: First loop` (5) `your_creature` game/menu/main_menu.gd:177
- `Empezar` (1) `start_new` game/menu/start_screen.gd:201
- `Creador` (1) `creator` game/menu/main_menu.gd:191
- `Salir` (1) `quit` game/menu/main_menu.gd:219
- `0.1.0-alpha` (1) main_menu.gd

### saltado: 32 words, 12 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Tutorial quitado. Para verlo otra vez: Esc, Ajustes.` (7) `fs_skipped` game/stage/first_steps.gd:129
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### nido_sin_tutorial: 27 words, 12 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### hermano_elegido: 45 words, 27 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `Tara` (1) info_card.gd
- `Dieta` (1) `ic_diet` ui/info_card.gd:122
- `Carnívoro` (1) `ic_diet_1` info_card.gd
- `Carácter` (1) `ic_temper` ui/info_card.gd:123
- `Territorial` (1) `j_temper_1` info_card.gd
- `Amistad` (1) `befriend` ui/palette.gd:17
- `En tu manada` (3) `ic_pack` ui/info_card.gd:77
- `Punto débil` (2) `ic_weak` ui/info_card.gd:137
- `descubierto` (1) `ic_weak_known` ui/info_card.gd:78
- `✓ comprendido` (1) info_card.gd
- `Tara` (1) field_note.gd
- `Observar` (1) `observe` ui/palette.gd:17
- `Atacar` (1) `attack` ui/palette.gd:17
- `Intimidar` (1) `intimidate` ui/palette.gd:17
- `Amistad` (1) `befriend` ui/palette.gd:17
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### hermano_amistad: 45 words, 24 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `Tara` (1) info_card.gd
- `Dieta` (1) `ic_diet` ui/info_card.gd:122
- `Carnívoro` (1) `ic_diet_1` info_card.gd
- `Carácter` (1) `ic_temper` ui/info_card.gd:123
- `Territorial` (1) `j_temper_1` info_card.gd
- `Amistad` (1) `befriend` ui/palette.gd:17
- `En tu manada` (3) `ic_pack` ui/info_card.gd:77
- `Punto débil` (2) `ic_weak` ui/info_card.gd:137
- `descubierto` (1) `ic_weak_known` ui/info_card.gd:78
- `✓ comprendido` (1) info_card.gd
- `Tara` (1) field_note.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Tara ya va contigo` (4) `soc_in_pack` game/stage/stage_ui.gd:745
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### pieza_nueva: 33 words, 14 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Nuevo: púa` (2) `nest_new_parts` ui/nest_prompt.gd:42
- `Tara ya va contigo` (4) `soc_in_pack` game/stage/stage_ui.gd:745
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### pausa: 43 words, 19 texts

- `Seguir` (1) `resume` ui/menu.gd:39
- `Diario` (1) `journal` ui/glyphs.gd:8
- `Árbol familiar` (2) `family_tree` ui/stub_view.gd:41
- `Movimientos` (1) `loadout` ui/loadout_sheet.gd:169
- `Editar criatura` (2) `nest_edit` ui/menu.gd:43
- `Ajustes` (1) `settings` ui/menu.gd:44
- `Cámara` (1) `camera` ui/menu.gd:45
- `Teclas` (1) `keys` ui/onboarding.gd:9
- `Abrir la carpeta de notas` (5) `notes_folder` ui/menu.gd:451
- `Guardar` (1) `save` ui/menu.gd:48
- `Cargar` (1) `load` ui/menu.gd:49
- `Menú principal` (2) `end_menu` ui/end_card.gd:61
- `Pulsa N en cualquier momento para dejar una nota; se guarda en la carpeta de notas.` (15) `note_how` ui/menu.gd:461
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### ajustes: 98 words, 57 texts

- `Seguir` (1) `resume` ui/menu.gd:39
- `Diario` (1) `journal` ui/glyphs.gd:8
- `Árbol familiar` (2) `family_tree` ui/stub_view.gd:41
- `Movimientos` (1) `loadout` ui/loadout_sheet.gd:169
- `Editar criatura` (2) `nest_edit` ui/menu.gd:43
- `Ajustes` (1) `settings` ui/menu.gd:44
- `Cámara` (1) `camera` ui/menu.gd:45
- `Teclas` (1) `keys` ui/onboarding.gd:9
- `Abrir la carpeta de notas` (5) `notes_folder` ui/menu.gd:451
- `Guardar` (1) `save` ui/menu.gd:48
- `Cargar` (1) `load` ui/menu.gd:49
- `Menú principal` (2) `end_menu` ui/end_card.gd:61
- `Pulsa N en cualquier momento para dejar una nota; se guarda en la carpeta de notas.` (15) `note_how` ui/menu.gd:461
- `Ajustes` (1) `settings` ui/menu.gd:44
- `Idioma` (1) `language` ui/game_ui.gd:543
- `English` (1) `english` ui/menu.gd:80
- `Español` (1) `spanish` ui/menu.gd:80
- `Tamaño de los signos` (4) `size_signs` ui/menu.gd:81
- `Nombres en los signos` (4) `names_signs` ui/menu.gd:82
- `Al pasar` (2) `on_hover` ui/menu.gd:82
- `Siempre` (1) `always` ui/menu.gd:82
- `Números` (1) `numbers` ui/game_ui.gd:543
- `No` (1) `off` ui/goal_mark.gd:57
- `Sí` (1) `on` ui/menu.gd:83
- `Contornos más fuertes` (3) `outlines` ui/menu.gd:84
- `No` (1) `off` ui/goal_mark.gd:57
- `Sí` (1) `on` ui/menu.gd:83
- `Menos movimiento` (2) `less_motion` ui/menu.gd:85
- `No` (1) `off` ui/goal_mark.gd:57
- `Sí` (1) `on` ui/menu.gd:83
- `Mapa redondo` (2) `minimap` ui/game_ui.gd:543
- `No` (1) `off` ui/goal_mark.gd:57
- `Sí` (1) `on` ui/menu.gd:83
- `Editar donde sea` (3) `edit_anywhere` ui/menu.gd:87
- `No` (1) `off` ui/goal_mark.gd:57
- `Sí` (1) `on` ui/menu.gd:83
- `Render (al reiniciar)` (3) `renderer` ui/menu.gd:88
- `Auto` (1) `r_auto` ui/menu.gd:88
- `Alto` (1) `r_high` ui/menu.gd:88
- `Compatible` (1) `r_compat` ui/menu.gd:88
- `Sonido` (1) `master` ui/menu.gd:35
- `Música` (1) `music` ui/menu.gd:35
- `Efectos` (1) `sfx` ui/menu.gd:35
- `Ambiente` (1) `ambience` ui/menu.gd:35
- `Silenciar` (1) `mute` ui/menu.gd:93
- `No` (1) `off` ui/goal_mark.gd:57
- `Sí` (1) `on` ui/menu.gd:83
- `Tutorial` (1) `first_steps` ui/menu.gd:94
- `No` (1) `off` ui/goal_mark.gd:57
- `Sí` (1) `on` ui/menu.gd:83
- `Repetir tutorial y pistas` (3) `show_hints` ui/menu.gd:95
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### guardado: 29 words, 13 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Partida guardada` (2) `saved` game/stage/stage_ui.gd:172
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### diario: 40 words, 18 texts

- `Especies` (1) `jt_species` journal_view.gd
- `Piezas` (1) `jt_parts` journal_view.gd
- `Secretos` (1) `jt_secrets` journal_view.gd
- `Recetas` (1) `jt_recipes` journal_view.gd
- `Plantas` (1) `jt_plants` journal_view.gd
- `Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Diario de campo` (3) `journal_book` ui/journal_view.gd:283
- `ADN ganado  1` (2) journal_view.gd
- `Aún sin conocer` (3) `j_unseen` ui/journal_view.gd:456
- `Su página se rellena cuando la conoces.` (7) `j_unseen_note` ui/journal_view.gd:458
- `Página 1 de 4` (2) `j_page` ui/journal_view.gd:297
- `Flechas pasan la página, Tab cambia de sección, Esc o J cierran` (8) `j_hint` ui/journal_view.gd:310
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### muerte: 39 words, 14 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Pulsa una tecla para continuar` (5) `skip_hint_continue` ui/skip_gate.gd:54
- `Eran tres contra ti: haz aliados primero` (7) `pointer_defeat_alone` game/player/pointer_feel.gd:124
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### canto_duelo: 39 words, 16 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `5  show` (1) song_highway.gd
- `Acércate: un cantor tranquilo a menos de 16 m` (6) `song_come` ui/song_highway.gd:267
- `confianza 0 / 60` (1) `song_trust` ui/song_highway.gd:277
- `Tab sale   1 2 3 notas   4 paso   5 lucirse` (4) `song_keys` ui/song_highway.gd:286
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### tarjeta_final: 96 words, 17 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Fin de la alfa` (4) `end_title` ui/end_card.gd:91
- `Has terminado todo lo que hay que hacer en esta alfa. ¡Gracias por jugar!` (14) `end_body` ui/end_card.gd:92
- `✓  Protegiste tu huevo / ✓  Hiciste un amigo de otra especie / ✓  Sumaste un segundo herbívoro a tu manada / ✓  Rompiste el montículo saqueador / ✓  Te crecieron púas y evolucionaste / Tiempo de juego: 14 min` (27) end_card.gd
- `Cuéntanos qué encontraste: pulsa N en cualquier momento para dejar una nota, o abre la carpeta de notas desde el menú de pausa y envíanosla.` (22) `end_notes` ui/end_card.gd:97
- `Menú principal` (2) `end_menu` ui/end_card.gd:61
- `Seguir jugando` (2) `end_keep` ui/end_card.gd:62
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### fin_del_linaje: 47 words, 15 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `El linaje termina` (3) `lineage_end` game/stage/stage_ui.gd:2128
- `No quedan huevos. Tu ADN y la isla te recuerdan; vuelve a tu última partida.` (13) `lineage_end_sub` game/stage/stage_ui.gd:2137
- `Volver a la última partida` (4) `lineage_end_back` game/stage/stage_ui.gd:2145

### egg_back_egg_wait: 25 words, 11 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### move: 36 words, 14 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Haz clic en el suelo para caminar` (7) `fs_move` tutorial_strip.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### look: 36 words, 14 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Mantén el botón derecho y arrastra para mirar` (7) `fs_look` tutorial_strip.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### zoom: 35 words, 14 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `Tu nido · 6 m` (2) goal_mark.gd
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Gira la rueda para acercarte o alejarte` (6) `fs_zoom` tutorial_strip.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### walk: 36 words, 14 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `Tu nido · 6 m` (2) goal_mark.gd
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Mantén Alt mientras te mueves para ir despacio` (7) `fs_walk` tutorial_strip.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### goal: 37 words, 14 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Quédate junto a tu nido. Un explorador` (6) quest_card.gd
- `vendrá a robarte un huevo.` (4) quest_card.gd
- `Tu nido · 10 m` (2) goal_mark.gd
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Tu objetivo está siempre aquí: sigue la marca` (8) `fs_goal` tutorial_strip.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### egg_back_egg_coming: 32 words, 13 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `¡Ya viene el explorador! Haz clic en él para` (9) quest_card.gd
- `morderlo.` (1) quest_card.gd
- `Explorador · 78 m` (1) goal_mark.gd
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `¡Un explorador viene por tu huevo!` (6) `raid_start` game/stage/egg_task.gd:70
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### bite: 35 words, 14 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `¡Ya viene el explorador! Haz clic en él para` (9) quest_card.gd
- `morderlo.` (1) quest_card.gd
- `Explorador · 35 m` (1) goal_mark.gd
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Haz clic en el explorador para morderlo` (7) `fs_bite` tutorial_strip.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### egg_back_egg_scout: 34 words, 12 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `¡Tiene tu huevo! Haz clic en él para` (8) quest_card.gd
- `morderlo y lo soltará.` (3) quest_card.gd
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `¡El explorador se llevó tu huevo! Persíguelo y golpéalo.` (8) `raid_taken` game/stage/egg_task.gd:71
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### pelea: 39 words, 17 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `¡Tiene tu huevo! Haz clic en él para` (8) quest_card.gd
- `morderlo y lo soltará.` (3) quest_card.gd
- `Espinodo` (1) info_card.gd
- `Dieta` (1) `ic_diet` ui/info_card.gd:122
- `Carácter` (1) `ic_temper` ui/info_card.gd:123
- `Territorial` (1) `j_temper_1` info_card.gd
- `Amistad` (1) `befriend` ui/palette.gd:17
- `Punto débil` (2) `ic_weak` ui/info_card.gd:137
- `¡El explorador se llevó tu huevo! Persíguelo y golpéalo.` (8) `raid_taken` game/stage/egg_task.gd:71
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### egg_back_egg_dropped: 48 words, 15 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Recupera tu huevo` (3) quest_card.gd
- `Tu huevo está en el suelo. Haz clic en él, o` (10) quest_card.gd
- `acércate y pulsa E.` (2) quest_card.gd
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `El huevo está en el suelo. Acércate y pulsa E.` (8) `raid_dropped` game/stage/egg_task.gd:72
- `¡El explorador se llevó tu huevo! Persíguelo y golpéalo.` (8) `raid_taken` game/stage/egg_task.gd:71
- `ABIERTO` (1) `pointer_open` game/stage/stage_ui.gd:366
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Huevo · clic para devolverlo` (4) `egg_label` game/island/nest_markers.gd:52

### friend_herd_walk: 46 words, 16 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Haz un amigo` (3) quest_card.gd
- `Acércate al líder de la manada andando:` (7) quest_card.gd
- `mantén Alt al moverte. Si corres, huyen.` (6) quest_card.gd
- `También: Destruye el nido saqueador` (5) `goal_also` game/stage/first_quest.gd:301
- `Líder de la manada · 71 m` (4) goal_mark.gd
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Recupera tu huevo ✓` (3) words.gd
- `Tarea cumplida: Recupera tu huevo` (5) `quest_task_done` game/stage/first_quest.gd:162
- `ABIERTO` (1) `pointer_open` game/stage/stage_ui.gd:366
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### friend_herd_scared: 41 words, 14 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Haz un amigo` (3) quest_card.gd
- `La manada se asustó. Espera a que se` (7) quest_card.gd
- `calme y vuelve andando (Alt).` (3) quest_card.gd
- `También: Destruye el nido saqueador` (5) `goal_also` game/stage/first_quest.gd:301
- `Manada · 15 m` (1) goal_mark.gd
- `La manada ha huido. Espera a que vuelva` (7) `herd_scatter` game/stage/stage_ui.gd:1948
- `Un nuevo rastro de vida` (5) `trace_of_life` game/stage/stage_ui.gd:1492
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### sneak: 43 words, 14 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Haz un amigo` (3) quest_card.gd
- `Acércate al líder de la manada andando:` (7) quest_card.gd
- `mantén Alt al moverte. Si corres, huyen.` (6) quest_card.gd
- `También: Destruye el nido saqueador` (5) `goal_also` game/stage/first_quest.gd:301
- `Líder de la manada · 13 m` (4) goal_mark.gd
- `Mantén Alt: si corres, la manada huye` (6) `fs_sneak` tutorial_strip.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### friend_herd_stay: 40 words, 14 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Haz un amigo` (3) quest_card.gd
- `Muy bien. Quédate un momento junto al` (7) quest_card.gd
- `líder, sin correr.` (3) quest_card.gd
- `También: Destruye el nido saqueador` (5) `goal_also` game/stage/first_quest.gd:301
- `Líder de la manada · 12 m` (4) goal_mark.gd
- `Mantén Alt: si corres, la manada huye` (6) `fs_sneak` tutorial_strip.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### friend_herd_reed: 44 words, 13 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Haz un amigo` (3) quest_card.gd
- `La manada quiere cañas de savia. Haz clic` (8) quest_card.gd
- `en la caña para coger una.` (6) quest_card.gd
- `También: Destruye el nido saqueador` (5) `goal_also` game/stage/first_quest.gd:301
- `Caña de savia · 36 m` (3) goal_mark.gd
- `La manada te acepta. Llévale una caña al líder (G)` (9) `herd_beat_1` game/stage/stage_ui.gd:1933
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### friend_herd_give: 50 words, 14 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Haz un amigo` (3) quest_card.gd
- `Lleva la caña al líder: haz clic en él y pulsa` (10) quest_card.gd
- `G. Ve andando (Alt).` (2) quest_card.gd
- `También: Destruye el nido saqueador` (5) `goal_also` game/stage/first_quest.gd:301
- `Líder de la manada · 29 m` (4) goal_mark.gd
- `Tienes una caña. Elige al líder de la manada y pulsa G` (10) `reed_picked` game/stage/stage_ui.gd:1957
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Cañas de savia · clic para recoger` (6) `reeds_label` game/island/nest_markers.gd:52

### gift: 50 words, 20 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Haz un amigo` (3) quest_card.gd
- `Lleva la caña al líder: haz clic en él y pulsa` (10) quest_card.gd
- `G. Ve andando (Alt).` (2) quest_card.gd
- `También: Destruye el nido saqueador` (5) `goal_also` game/stage/first_quest.gd:301
- `Rondo` (1) info_card.gd
- `Dieta` (1) `ic_diet` ui/info_card.gd:122
- `Carácter` (1) `ic_temper` ui/info_card.gd:123
- `Tímida` (1) `j_temper_0` info_card.gd
- `Amistad` (1) `befriend` ui/palette.gd:17
- `Punto débil` (2) `ic_weak` ui/info_card.gd:137
- `Rondo` (1) field_note.gd
- `Dale la caña; luego repite su canto con las teclas 1 a 4` (10) `fs_gift` tutorial_strip.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### friend_herd_answer: 48 words, 22 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Haz un amigo` (3) quest_card.gd
- `El líder te llama. Responde con las teclas` (8) quest_card.gd
- `También: Destruye el nido saqueador` (5) `goal_also` game/stage/first_quest.gd:301
- `Rondo` (1) info_card.gd
- `Dieta` (1) `ic_diet` ui/info_card.gd:122
- `Carácter` (1) `ic_temper` ui/info_card.gd:123
- `Tímida` (1) `j_temper_0` info_card.gd
- `Amistad` (1) `befriend` ui/palette.gd:17
- `Punto débil` (2) `ic_weak` ui/info_card.gd:137
- `Rondo` (1) target_marker.gd
- `amistosa` (1) `rel_friendly` game/stage/stage_ui.gd:987
- `1-4 al compás: canta, baila, encanta, posa` (6) `hint_beat` game/stage/stage_ui.gd:998
- `Amistad` (1) `befriend` ui/palette.gd:17
- `Repite su canto: pulsa 3` (4) `fs_song` game/stage/first_steps.gd:354
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### song: 48 words, 22 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Haz un amigo` (3) quest_card.gd
- `El líder te llama. Responde con las teclas` (8) quest_card.gd
- `También: Destruye el nido saqueador` (5) `goal_also` game/stage/first_quest.gd:301
- `Rondo` (1) info_card.gd
- `Dieta` (1) `ic_diet` ui/info_card.gd:122
- `Carácter` (1) `ic_temper` ui/info_card.gd:123
- `Tímida` (1) `j_temper_0` info_card.gd
- `Amistad` (1) `befriend` ui/palette.gd:17
- `Punto débil` (2) `ic_weak` ui/info_card.gd:137
- `Rondo` (1) target_marker.gd
- `amistosa` (1) `rel_friendly` game/stage/stage_ui.gd:987
- `1-4 al compás: canta, baila, encanta, posa` (6) `hint_beat` game/stage/stage_ui.gd:998
- `Amistad` (1) `befriend` ui/palette.gd:17
- `Repite su canto: pulsa 3` (4) `fs_song` game/stage/first_steps.gd:354
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### friend_friend_slot: 44 words, 13 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Haz un amigo` (3) quest_card.gd
- `Tu manada está llena. Pulsa «Enviar a casa»` (7) quest_card.gd
- `en un hermano, a la derecha.` (5) quest_card.gd
- `También: Destruye el nido saqueador` (5) `goal_also` game/stage/first_quest.gd:301
- `Tu nueva amistad espera en el nido: tu grupo está completo` (11) `herd_friend_waits` game/stage/stage_ui.gd:1954
- `Rondo: un vínculo` (3) `bonded` ui/journal_data.gd:42
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### home: 40 words, 13 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Haz un amigo` (3) quest_card.gd
- `Tu manada está llena. Pulsa «Enviar a casa»` (7) quest_card.gd
- `en un hermano, a la derecha.` (5) quest_card.gd
- `También: Destruye el nido saqueador` (5) `goal_also` game/stage/first_quest.gd:301
- `Tu manada está llena: envía a un hermano a casa` (8) `fs_home` tutorial_strip.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### friend_friend_join: 40 words, 13 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Haz un amigo` (3) quest_card.gd
- `Acércate a tu nuevo amigo y pulsa U: se` (6) quest_card.gd
- `unirá a tu manada.` (3) quest_card.gd
- `También: Destruye el nido saqueador` (5) `goal_also` game/stage/first_quest.gd:301
- `Tu nuevo amigo` (3) `goal_at_friend` game/stage/goal_guide.gd:97
- `Tu manada está llena: envía a un hermano a casa` (8) `fs_home` tutorial_strip.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Haz un aliado` (3) `pack_empty` ui/pack_slots.gd:104
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### join: 39 words, 13 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Haz un amigo` (3) quest_card.gd
- `Acércate a tu nuevo amigo y pulsa U: se` (6) quest_card.gd
- `unirá a tu manada.` (3) quest_card.gd
- `También: Destruye el nido saqueador` (5) `goal_also` game/stage/first_quest.gd:301
- `Tu nuevo amigo` (3) `goal_at_friend` game/stage/goal_guide.gd:97
- `Pulsa U cerca de tu amigo y vendrá contigo` (7) `fs_join` tutorial_strip.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Haz un aliado` (3) `pack_empty` ui/pack_slots.gd:104
- `Luma` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### nest_mound_go: 34 words, 13 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Destruye el nido saqueador` (4) quest_card.gd
- `Ve al montículo saqueador con tu manada.` (7) quest_card.gd
- `Sus guardianes pelearán.` (3) quest_card.gd
- `Montículo saqueador · 128 m` (2) goal_mark.gd
- `Un segundo herbívoro ✓` (3) words.gd
- `Tarea cumplida: Un segundo herbívoro` (5) `quest_task_done` game/stage/first_quest.gd:162
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### nest_mound_bite: 35 words, 12 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Destruye el nido saqueador` (4) quest_card.gd
- `Haz clic en el montículo una y otra vez` (8) quest_card.gd
- `hasta que se rompa.` (4) quest_card.gd
- `La manada ha huido. Espera a que vuelva` (7) `herd_scatter` game/stage/stage_ui.gd:1948
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Montículo saqueador` (2) `mound_name` game/island/nest_markers.gd:126

### evolve_grow_go: 32 words, 11 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Crece con las púas` (4) quest_card.gd
- `Vuelve a tu nido: ya puedes evolucionar.` (6) `goal_grow_go` quest_card.gd
- `Tu nido · 76 m` (2) goal_mark.gd
- `Destruye el nido saqueador ✓` (4) words.gd
- `Tarea cumplida: Destruye el nido saqueador` (6) `quest_task_done` game/stage/first_quest.gd:162
- `Haz un aliado` (3) `pack_empty` ui/pack_slots.gd:104
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### evolve_grow_edit: 42 words, 15 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Crece con las púas` (4) quest_card.gd
- `Pulsa E, añade púas (en Armas) y termina` (6) quest_card.gd
- `con «Hecho».` (2) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Nuevo: cola espinosa, púa` (4) `nest_new_parts` ui/nest_prompt.gd:42
- `Destruye el nido saqueador ✓` (4) words.gd
- `Tarea cumplida: Destruye el nido saqueador` (6) `quest_task_done` game/stage/first_quest.gd:162
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `Haz un aliado` (3) `pack_empty` ui/pack_slots.gd:104
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### edit: 37 words, 14 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Crece con las púas` (4) quest_card.gd
- `Pulsa E, añade púas (en Armas) y termina` (6) quest_card.gd
- `con «Hecho».` (2) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Nuevo: cola espinosa, púa` (4) `nest_new_parts` ui/nest_prompt.gd:42
- `Pulsa E para cambiar tu cuerpo` (5) `fs_edit` tutorial_strip.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83
- `Haz un aliado` (3) `pack_empty` ui/pack_slots.gd:104
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70

### weapons: 46 words, 26 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Crece con las púas` (4) quest_card.gd
- `Pulsa E, añade púas (en Armas) y termina` (6) quest_card.gd
- `con «Hecho».` (2) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Abre Armas` (2) `fs_weapons` tutorial_strip.gd
- `Haz un aliado` (3) `pack_empty` ui/pack_slots.gd:104
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Bocas` (1) studio.gd
- `Sentidos` (1) studio.gd
- `Patas` (1) studio.gd
- `Brazos` (1) studio.gd
- `Armas` (1) studio.gd
- `Alas` (1) studio.gd
- `Aletas` (1) studio.gd
- `Excavar` (1) studio.gd
- `Detalles` (1) studio.gd
- `ADN` (1) `vital_dna` ui/quiet_signs.gd:230
- `ADN  224` (1) studio.gd
- `Cancelar` (1) studio.gd
- `Hecho · volver al nido` (4) studio.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83

### spines: 69 words, 31 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Crece con las púas` (4) quest_card.gd
- `Pulsa E, añade púas (en Armas) y termina` (6) quest_card.gd
- `con «Hecho».` (2) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Arrastra las púas hasta tu cuerpo` (6) `fs_spines` tutorial_strip.gd
- `Haz un aliado` (3) `pack_empty` ui/pack_slots.gd:104
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Bocas` (1) studio.gd
- `Sentidos` (1) studio.gd
- `Patas` (1) studio.gd
- `Brazos` (1) studio.gd
- `Armas` (1) studio.gd
- `Armas` (1) studio.gd
- `Alas` (1) studio.gd
- `Aletas` (1) studio.gd
- `Excavar` (1) studio.gd
- `Detalles` (1) studio.gd
- `Armas` (1) studio.gd
- `2 piezas. Quedan 9 por descubrir: gánalas en peleas, hazte amigo de criaturas o busca huesos y fósiles.` (14) studio.gd
- `Púa` (1) studio.gd
- `Cola espinosa` (2) studio.gd
- `ADN` (1) `vital_dna` ui/quiet_signs.gd:230
- `ADN  224` (1) studio.gd
- `Cancelar` (1) studio.gd
- `Hecho · volver al nido` (4) studio.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83

### done: 48 words, 26 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Crece con las púas` (4) quest_card.gd
- `Pulsa E, añade púas (en Armas) y termina` (6) quest_card.gd
- `con «Hecho».` (2) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Pulsa «Hecho» para evolucionar` (4) `fs_done` tutorial_strip.gd
- `Haz un aliado` (3) `pack_empty` ui/pack_slots.gd:104
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Bocas` (1) studio.gd
- `Sentidos` (1) studio.gd
- `Patas` (1) studio.gd
- `Brazos` (1) studio.gd
- `Armas` (1) studio.gd
- `Alas` (1) studio.gd
- `Aletas` (1) studio.gd
- `Excavar` (1) studio.gd
- `Detalles` (1) studio.gd
- `ADN` (1) `vital_dna` ui/quiet_signs.gd:230
- `ADN  224` (1) studio.gd
- `Cancelar` (1) studio.gd
- `Hecho · volver al nido` (4) studio.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83

### confirm: 59 words, 30 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Crece con las púas` (4) quest_card.gd
- `Pulsa E, añade púas (en Armas) y termina` (6) quest_card.gd
- `con «Hecho».` (2) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Ahora pulsa «Evolucionar»` (3) `fs_done_confirm` game/stage/first_steps.gd:438
- `Haz un aliado` (3) `pack_empty` ui/pack_slots.gd:104
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Bocas` (1) studio.gd
- `Sentidos` (1) studio.gd
- `Patas` (1) studio.gd
- `Brazos` (1) studio.gd
- `Armas` (1) studio.gd
- `Alas` (1) studio.gd
- `Aletas` (1) studio.gd
- `Excavar` (1) studio.gd
- `Detalles` (1) studio.gd
- `ADN` (1) `vital_dna` ui/quiet_signs.gd:230
- `ADN  224` (1) studio.gd
- `Cancelar` (1) studio.gd
- `Hecho · volver al nido` (4) studio.gd
- `Evolucionar por 8 ADN y volver al nido` (6) studio.gd
- `Evolucionar · 8 ADN` (2) studio.gd
- `Seguir editando` (2) studio.gd
- `Descartar y salir` (2) studio.gd
- `Saltar tutorial (Y)` (2) `fs_skip` ui/tutorial_strip.gd:83

### editor: 48 words, 25 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Crece con las púas` (4) quest_card.gd
- `Pulsa E, añade púas (en Armas) y termina` (6) quest_card.gd
- `con «Hecho».` (2) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `L cambia tus movimientos en el nido` (6) `hint_nest` ui/onboarding.gd:16
- `Haz un aliado` (3) `pack_empty` ui/pack_slots.gd:104
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Bocas` (1) studio.gd
- `Sentidos` (1) studio.gd
- `Patas` (1) studio.gd
- `Brazos` (1) studio.gd
- `Armas` (1) studio.gd
- `Alas` (1) studio.gd
- `Aletas` (1) studio.gd
- `Excavar` (1) studio.gd
- `Detalles` (1) studio.gd
- `ADN` (1) `vital_dna` ui/quiet_signs.gd:230
- `ADN  216` (1) studio.gd
- `Cancelar` (1) studio.gd
- `Hecho · volver al nido` (4) studio.gd

### editor_con_puas: 48 words, 25 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Crece con las púas` (4) quest_card.gd
- `Pulsa E, añade púas (en Armas) y termina` (6) quest_card.gd
- `con «Hecho».` (2) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `L cambia tus movimientos en el nido` (6) `hint_nest` ui/onboarding.gd:16
- `Haz un aliado` (3) `pack_empty` ui/pack_slots.gd:104
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Bocas` (1) studio.gd
- `Sentidos` (1) studio.gd
- `Patas` (1) studio.gd
- `Brazos` (1) studio.gd
- `Armas` (1) studio.gd
- `Alas` (1) studio.gd
- `Aletas` (1) studio.gd
- `Excavar` (1) studio.gd
- `Detalles` (1) studio.gd
- `ADN` (1) `vital_dna` ui/quiet_signs.gd:230
- `ADN  216` (1) studio.gd
- `Cancelar` (1) studio.gd
- `Hecho · volver al nido` (4) studio.gd

### editor_hecho: 60 words, 29 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Crece con las púas` (4) quest_card.gd
- `Pulsa E, añade púas (en Armas) y termina` (6) quest_card.gd
- `con «Hecho».` (2) quest_card.gd
- `Tu nido` (2) `goal_at_nest` game/stage/goal_guide.gd:91
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `L cambia tus movimientos en el nido` (6) `hint_nest` ui/onboarding.gd:16
- `Haz un aliado` (3) `pack_empty` ui/pack_slots.gd:104
- `Rondo` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Neri` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Bocas` (1) studio.gd
- `Sentidos` (1) studio.gd
- `Patas` (1) studio.gd
- `Brazos` (1) studio.gd
- `Armas` (1) studio.gd
- `Alas` (1) studio.gd
- `Aletas` (1) studio.gd
- `Excavar` (1) studio.gd
- `Detalles` (1) studio.gd
- `ADN` (1) `vital_dna` ui/quiet_signs.gd:230
- `ADN  216` (1) studio.gd
- `Cancelar` (1) studio.gd
- `Hecho · volver al nido` (4) studio.gd
- `Evolucionar por 0 ADN y volver al nido` (6) studio.gd
- `Evolucionar · 0 ADN` (2) studio.gd
- `Seguir editando` (2) studio.gd
- `Descartar y salir` (2) studio.gd

### fin: 98 words, 17 texts

- `K  Tareas` (1) `jt_tasks` ui/quest_card.gd:115
- `Todas las tareas cumplidas` (4) `quest_done` ui/quest_card.gd:137
- `E: Editar criatura` (2) `nest_edit_prompt` ui/nest_prompt.gd:39
- `Un nuevo rastro de vida` (5) `trace_of_life` game/stage/stage_ui.gd:1492
- `L cambia tus movimientos en el nido` (6) `hint_nest` ui/onboarding.gd:16
- `Fin de la alfa` (4) `end_title` ui/end_card.gd:91
- `Has terminado todo lo que hay que hacer en esta alfa. ¡Gracias por jugar!` (14) `end_body` ui/end_card.gd:92
- `✓  Protegiste tu huevo / ✓  Hiciste un amigo de otra especie / ✓  Sumaste un segundo herbívoro a tu manada / ✓  Rompiste el montículo saqueador / ✓  Te crecieron púas y evolucionaste / Tiempo de juego: 7 min` (27) end_card.gd
- `Cuéntanos qué encontraste: pulsa N en cualquier momento para dejar una nota, o abre la carpeta de notas desde el menú de pausa y envíanosla.` (22) `end_notes` ui/end_card.gd:97
- `Menú principal` (2) `end_menu` ui/end_card.gd:61
- `Seguir jugando` (2) `end_keep` ui/end_card.gd:62
- `Boro` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Numa` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
- `Tara` (1) pack_slots.gd
- `Enviar a casa` (2) `pack_home` ui/pack_slots.gd:70
