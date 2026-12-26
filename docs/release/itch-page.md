# itch.io page text, private alpha (draft, 2026-12-26)

Draft by Claude for the owner to approve (A240, A264). **Nothing is uploaded, and nobody logs in to itch, until the owner says go at that moment.** It replaces the draft of 2026-12-18, which described an older alpha. Facts were read from the code of `integration/alpha-candidate-6` at cbf82573 (package 8, not built when this was written). Lines marked **[check]** need the owner, or a fact that does not exist yet.

## Settings
- Kind: downloadable game. Visibility: **restricted; testers get in with a download key** (A264: "private with a key").
- Price: free. Version text: the one the package carries.
- Files: `primigenia-linux.zip`, and `primigenia-windows.zip` if it is ready (**[check: D-63, Linux only first or wait for Windows]**). About 150 MB each.
- Generative AI: itch asks; proposed answer below, the owner decides.

## Short description (one line)
EN: A raider steals an egg from your nest. Get it back, sing your way into a herd, and take the valley with your pack. A short private alpha.
ES: Un saqueador roba un huevo de tu nido. Recupéralo, gánate a una manada cantando y conquista el valle con ella. Una alfa privada y corta.

## Body, English
**Primigenia** is a creature game: you hatch small, and what you fight, befriend and eat decides what you become.

This alpha is the opening valley. It is short: about ten minutes **[check: the owner's own time; the end card shows it. Bots finish in 4 to 5 minutes; no person has played this version]**.

- A raider takes an egg while you hatch. Run it down and take the egg back.
- Walk up to the herd, softly. Give its leader a reed and sing its call back to make a friend.
- Bring a second one into your pack.
- Break the raiders' mound, together.
- Go back to your nest and grow your first spines.
- Walk to the pass and see what guards it.

The game saves by itself; **Continue** on the start screen takes you back. It is in English and Spanish (Esc changes it).

It is early. Expect rough edges and placeholder shapes. A save from this version will not open in the next one.

**Controls.** Esc, then Controls, shows them all. The ones you need first: **W A S D** or **left click** to walk, **left click** on a creature to bite, **right click** in a fight to dodge, **Alt** to tread softly, **E** to use what the "!" marks, **1 to 4** to sing.

**Tell me what you think.** Press **N** at any moment and write a note; the game keeps a picture and the place with it. When you finish, send me the notes folder (the readme in the download says where it is) **[check: the address, or another way to send them: D-46, D-52]**.

**Needs**
- Windows 10 or 11, or Linux, 64-bit, and a graphics card from roughly the last ten years (OpenGL 3.3). **[check: never tried on a slow laptop]**
- Windows: unzip and run `primigenia.exe`. Windows will warn that the publisher is unknown: "More info", then "Run anyway". **[check: never run on a real Windows PC]**
- Linux: unzip and run `primigenia.x86_64`.
- If it is slow, the readme says how to run a one-minute test; send me the file it leaves.

## Body, Spanish
**Primigenia** es un juego de criaturas: naces pequeño, y con quién luchas, de quién te haces amigo y qué comes decide en qué te conviertes.

Esta alfa es el valle inicial. Es corta: unos diez minutos.

- Un saqueador se lleva un huevo mientras naces. Alcánzalo y recupera el huevo.
- Acércate a la manada, con sigilo. Regala una caña a su líder y repite su canto para hacerte su amigo.
- Suma un segundo compañero a tu manada.
- Destruid juntos el montículo de los saqueadores.
- Vuelve a tu nido y haz crecer tus primeras púas.
- Camina hasta el paso y mira qué lo guarda.

El juego guarda solo; **Continuar**, en la pantalla de inicio, te devuelve a donde estabas. Está en español y en inglés (se cambia con Esc).

Es una versión temprana. Habrá fallos y formas provisionales. Una partida de esta versión no se abrirá en la siguiente.

**Controles.** Esc y luego Controles los enseña todos. Los primeros que necesitas: **W A S D** o **clic izquierdo** para andar, **clic izquierdo** sobre una criatura para morder, **clic derecho** en una pelea para esquivar, **Alt** para ir con sigilo, **E** para usar lo que marca la «!», **1 a 4** para cantar.

**Cuéntame qué te parece.** Pulsa **N** en cualquier momento y escribe una nota; el juego guarda con ella una imagen y el lugar. Al acabar, envíame la carpeta de notas (el archivo LEEME de la descarga dice dónde está).

**Requisitos**
- Windows 10 u 11, o Linux, de 64 bits, y una tarjeta gráfica de los últimos diez años más o menos (OpenGL 3.3).
- Windows: descomprime y abre `primigenia.exe`. Windows avisará de que el editor es desconocido: «Más información» y luego «Ejecutar de todas formas».
- Linux: descomprime y abre `primigenia.x86_64`.
- Si va lento, el LEEME explica cómo hacer una prueba de un minuto; envíame el archivo que deja.

## Generative AI (itch asks for it): proposed answer, the owner decides
"Yes. The code, including the code that builds the creatures, the terrain and the animation, was written with AI coding assistants under the author's direction and review. Sounds are free recordings (CC0) and sounds made by our own scripts. Textures are free photographs (CC0)." **[check: the six pictures on the stage menu, D-65: if any was made with an image generator, say so here]**

## Pictures for the page (to make from package 8, JPG)
Four or five, taken from the package itself and not from the working tree: the thief leaving with the egg; singing with the herd; the pack at the raiders' mound; the nest with the new spines; the giant at the pass. **[check: taken on the owner's graphics card (AL-9), or the agents' software renders]**

## What a tester should hear from us before they find it
- The Windows version has not yet run on a real Windows machine.
- Speed on ordinary laptops is not measured; the one-minute test in the readme tells us.
- Attacking the raiders' mound alone is slow and usually fails: it is meant for the pack.

## Open before upload
1. The owner has played package 8 and passed it [ALPHA-PLAY].
2. Linux only, or both systems [D-63].
3. Where testers send their notes; the readmes still hold a placeholder there [D-46, D-52].
4. The credits and licence texts are in the package (branch `ship/notices`, not merged) [AL-27]; the six menu pictures [D-65]; the font and software licences [D-66].
5. The play time on this page, from the owner's own run [D-42].
6. The pictures.
7. The owner's go, at that moment, for the login and the upload (`tools/ship/upload.sh`).

## What changed from the draft of 18 December
The run (it now opens with the theft and a chase, has six tasks and ends at the pass), saving (Continue exists), the controls (the game shows them itself; right click dodges), the needs (no Vulkan card required), the visibility (a key, decided), and the length (short, and said so). Dropped: "survive your first nights" (there is no night to survive in this alpha), the pause menu's notes-folder button (testers' pause screen has none; the readme gives the folder), and "missing sound".
