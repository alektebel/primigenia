# Content bible: song families, regional forms, food-web fixes, the story and the field guide (Fable 5.2, 2026-12-06)

Status: **design draft. Nothing here is approved to build.** Designer only: Markdown and lore data drafts, no C and no GDScript.
Pillars: **4** (exploration pulls you, species by species), **7** (real biology, bent a little), **1** (befriend or kill, both pay), **2** (some creatures need a strategy).
It extends `docs/plans/world-atlas.md` rev 2 (§4, §6, §8, §9, §10) and `docs/plans/growth-loop.md` (§2.2, §3). Where it changes a starting value of those plans it says so. It advances the tracker tests of AT-0 (atlas data), AT-3 (journal), AT-4 (calls and motifs), AT-5 (variants and the per-seed checker) and W7 (the ending); it starts no task of its own.

Data drafts written with this file (both status `draft`, not read by `tools/lore/validate.py` yet):
- `lore/songs/families.json`: the 10 families, their cadences and phrases, and a voice row for each of the 62 food-web species.
- `lore/variants/primigenia.json`: 99 regional forms for the 62 species, with palettes and places.

How to read numbers: **[F..]** a planet fact (`lore/worlds/primigenia.json`); **[A..]** an owner decision; **[S]** a starting value, checked by the test of the brief that builds it (named in each section); **[T]** topography rev 3; **[W]** the food web; **[L]** the species' lore file; **[atlas]**, **[growth]**, **[loop-lab]**, **[audio]**, **[combat]** the plans of those names.

Contents: 1 song families · 2 regional forms and per-seed variety · 3 food-web gaps · 4 the story bible · 5 the field-guide entry · 6 open questions.

---

## 1. The ten song families

### 1.1 How a song is built
The atlas fixed the pieces (A192, A201, A204): each species has a **call** and a **motif** of 3-5 notes on the pentatonic lanes; two motifs of one family give that family's **phrase**; killing teaches no motif. This section says what the notes are.

- **Lanes** are the degrees of the major pentatonic [loop-lab §4.1], written here as letters: **D R M S L** (do re mi sol la) and **D' R' M'** an octave up. A 3-note voice has D M S, a 5-note voice D R M S L, an 8-note voice all eight.
- **A motif = a head + the family cadence.**
  - The **head** is 2 or 3 notes and belongs to the species.
  - The **cadence** is 2 notes with a fixed rhythm and belongs to the family. Every member ends its motif with it.
  - Real basis: related species share inherited call elements and differ in the learned or derived part (shared syllables in finch and warbler clades; the island is one radiation from a few founders [F27]).
- **The player hears the family before the journal names it.** After one motif the journal shows 4-5 notes. After a second motif of the same family the shared tail is inked in on both entries. That moment is the phrase being learned.
- **A phrase = 2 notes of one learned head + 2 notes of a second learned head + the cadence: 6 notes.**
  - Any two learned members work, so a phrase is the player's own. *Low step* from Rondo and Zancuda is `M S · S M · S D`; from Odrero and Saltarroca it is `D M · M D · S D`.
  - Creatures and the C core recognise it by the cadence after two different known heads of that family [S, AT-4].
  - After the player has sung a phrase by hand 3 times, one key replays it (as the Rally key replays the rally motif, loop-lab §4.4) [S].
- **A note you cannot sing yet shows hollow.** A sentinel's motif heard with a 3-note voice shows its *la* as an empty glyph. Nothing is locked; the voice has to grow. It is a pull to come back, and it costs no gate.
- **Pitch comes from the body** [audio §4.1]: tonic = 220 Hz × (mass / 30 kg)^-0.40, kept between 25 and 3,000 Hz. A sac or bladder resonator sings one octave under that (Rondo: 78 Hz against its lore's 90 Hz hum). The same lane is a different pitch for each body, so the player echoes a Coloso in their own register.
- **Tempo follows size too:** small bodies sing fast (200-350 ms a beat), large ones slow (900-1,200 ms). A family keeps one cadence across that range, so Atalaya sings the sentinel figure about three times slower than Zancuilla (a held-out version of the same tune).
- **Carry** [S, AT-4], from F4 (low sound travels 1.6-2 times farther on still dawns; high pitches die within tens of metres):

  | Carry | Tonic | Heard from | Consequence |
  |---|---|---|---|
  | far | under 150 Hz | 600 m or more at dawn | opens a "?" from another site; big animals and sac singers |
  | mid | 150-800 Hz | about 250 m | opens a "?" from inside its site |
  | near | over 800 Hz | about 40 m | you find it by sight or sign first; small animals |

- **Not every voice is a throat.** Beetles stridulate, spiders drum, Ojal slaps trunks, the worm rumbles the sand. The synth gives these a noise burst at the lane's pitch in place of a sung tone; the player still answers with their own voice. Sea voices are only clear with the head under water.

### 1.2 The families at a glance
| Family | Phrase | Cadence (rhythm) | Voice needed | Timbre in one line | First learnable | First useful |
|---|---|---|---|---|---|---|
| Grazers | *Low step* | S D (long long) | 3 notes | sac hums and big chests | S1, valley | S2 (the pass) |
| Diggers | *Drum* | D D (short short) | 3 notes | struck and rubbed, through the ground | S1, valley | S3 (dune sea) |
| Stalkers | *Hush* | M D (long, held) | 3 notes | breathy, sparse, low | S2, valley rim and desert | S3 |
| Stone | *Echo* | L · L (note, rest, softer note) | 5 notes | creaks, clicks, stone on stone | S4, valley and canyon | S4 |
| Canopy | *Rattle* | R R (quick quick) | 5 notes | shell, trunk and silk percussion | S5, Ojal basin | S5 |
| Sentinels | *Alarm* | M L (short long) | 5 notes | piped, clear, sharp attack | S3, meadows | S3 |
| Fire | *Ember* | L S (swung) | 5 notes | hiss, puff, pop | S4, lava tubes (a short detour) | S4 |
| Drifters | *Hail* | D' M' (long long) | 8 notes | airy, no attack | S5, the springs | S6 (Globo ride) |
| Fliers | *Wind call* | R' L (short long) | 8 notes | reedy, bending downward | S5, desert sky and shore | S6 |
| Sea | *Tide* | D D' (very long, very long) | 8 notes | pulses and buzz under water | S5, south shore | S6 (reef) |
| *(secret)* | *Harmony* | n/a | 8 notes | two voices | the whale (rare, after v1) | n/a |

All ten cadences differ in interval or rhythm, so a phrase is known by its last two notes. The three free motifs of loop-lab §4.4 (calm, lure, rally) stay reserved; rule S4 below keeps phrases clear of them.

### 1.3 Family by family
Membership is the atlas's (§6.2), unchanged: **all 62 creature species of the food web have a family** (63 creature rows minus the player's own lineage) [W]. Presence: 35 core, 23 swing, 4 rare. "First stage" is the earliest body stage at which the main path meets the species [growth §2.2]; `*` marks a species only met on a detour off the main path. Mass marked [S] has no number in its lore file yet. Heads are the base draft; a seed redraws them inside the rules of §1.4.

#### Grazers: *Low step*

- **Character:** throat and gular sacs, big chests: a hum you feel in the feet; the lowest plain voices on land.
- **Lanes:** D M S (3-note voice). **Cadence:** S D (long long): a step down to the home note, like a hoof set down. **Beat:** 250-1200 ms.
- **Phrase effect:** grazers within 30 m follow you (the lure motif, LL-5); lures the old Coloso off the pass (A204).
- **Learned:** valley meadow and spring (Rondo + Zancuda); ring 0; first learnable at S1, first useful at S2; on the main path. **Tier:** easy.

| Species | Presence | Mass | Voice | Tonic, carry | Beat ms | Head | Motif (head + cadence) | Learn by | First stage |
|---|---|---|---|---|---|---|---|---|---|
| Rondo | core | 70 kg | paired gular sac hum (lore: 90 Hz) | 78 Hz, far | 600 | M S M | M S M S D | befriend, observe | S1 |
| Zancuda | core | 25 kg [S] | neck pipe and beak clack | 237 Hz, mid | 500 | S M | S M S D | befriend, observe | S1 |
| Alfombrilla | swing | 0.8 g | swarm wing buzz | 3000 Hz (clamped), near | 250 | S S M | S S M S D | observe | S2 |
| Zanco | core | 120 kg [S] | hoof drum on rock and a nasal call | 126 Hz, far | 400 | D S S | D S S S D | befriend, observe | S4* |
| Odrero | core | 250 kg [S] | belly-resonant herd hum | 47 Hz, far | 700 | D M | D M S D | befriend, observe | S3 |
| Lanudo | core | 300 kg [S] | chest grunt and huff | 88 Hz, far | 650 | D D M | D D M S D | befriend, observe, out-sing | S4* |
| Saltarroca | core | 60 kg [S] | low rumbling canyon call | 167 Hz, mid | 550 | M D M | M D M S D | befriend, observe | S4 |
| Coloso | core | 6 t [S] | chest infrasound and stomp | 26 Hz, far | 1200 | S D S | S D S S D | befriend, observe, out-sing | S1 (the exile), S6 (the herd) |

#### Diggers: *Drum*

- **Character:** no throat at all: feet, plates and bodies struck or rubbed on the ground (stridulation, peristalsis, foot slap); heard through the soil as much as the air.
- **Lanes:** D M S (3-note voice). **Cadence:** D D (short short): the same low note struck twice, a knock on the ground. **Beat:** 200-400 ms.
- **Phrase effect:** burrowers within 30 m come to your drumming; in the dune sea Tragarenas comes too (lure it onto your enemies, A88 (2)).
- **Learned:** valley floor (Babosa + Pelotero); desert (Trampero); ring 0; first learnable at S1, first useful at S3; on the main path. **Tier:** easy to learn; the worm it calls is must-flee.

| Species | Presence | Mass | Voice | Tonic, carry | Beat ms | Head | Motif (head + cadence) | Learn by | First stage |
|---|---|---|---|---|---|---|---|---|---|
| Tragarenas | core | 30 t [S] | peristaltic rumble through sand | 25 Hz (clamped), far | 400 | D M D | D M D D D | observe, befriend(young) | S3 |
| Trampero | core | 40 kg [S] | jaw clack and flung grit | 196 Hz, mid | 350 | M D | M D D D | observe, out-sing | S3 |
| Pelotero | core | 0.4 g | stridulation | 3000 Hz (clamped), near | 200 | S D | S D D D | observe | S1 |
| Gusano Ceniza | swing | 2 g | rasp on frozen litter | 3000 Hz (clamped), near | 300 | M M | M M D D | observe | S4* |
| Enterrador | swing | 0.15 g | stridulation chirp at a carcass | 3000 Hz (clamped), near | 220 | S M | S M D D | observe | S2 |
| Babosa | core | 8 kg [S] | foot slap and mucus pop | 373 Hz, mid | 400 | D S | D S D D | befriend, observe | S1 |
| Cascarudo | swing | 0.8 g | wing-case click | 3000 Hz (clamped), near | 240 | M S | M S D D | observe | S4 |
| Cenizuela | swing | 0.8 g | forewing rustle | 3000 Hz (clamped), near | 260 | S S | S S D D | observe | S5 |

#### Stalkers: *Hush*

- **Character:** breathy, low and sparse: long gaps between notes, growl and cough under the pitch; they sing rarely and never in chorus.
- **Lanes:** D M S (3-note voice). **Cadence:** M D (long held): a slow fall that is held, a breath let out. **Beat:** 700-1000 ms.
- **Phrase effect:** the calm motif works on predators your own size or smaller for 10 s.
- **Learned:** valley rim (Garfio, out-sing) + desert (Vinagrón) or any night (Acechalunas); ring 0; first learnable at S2, first useful at S3; on the main path. **Tier:** fair to hard.

| Species | Presence | Mass | Voice | Tonic, carry | Beat ms | Head | Motif (head + cadence) | Learn by | First stage |
|---|---|---|---|---|---|---|---|---|---|
| Garfio | core | 45 kg [S] | ragged heckle and throat-sac boom | 94 Hz, far | 700 | D S D | D S D M D | out-sing | S1 |
| Vinagrón | core | 30 kg [S] | hiss and feeler taps | 220 Hz, mid | 800 | S M | S M M D | out-sing, observe | S3 |
| Cierzo | core | 150 kg [S] | heavy chest whoop on a cold breath | 116 Hz, far | 1000 | D D | D D M D | observe, out-sing | S4* |
| Merodeador | core | 60 kg [S] | one cough, then silence | 167 Hz, mid | 900 | M M | M M M D | observe, out-sing | S4 |
| Acechalunas | swing | 20 kg [S] | dark call, low and long | 259 Hz, mid | 900 | D M | D M M D | befriend, observe | S2 |
| Cazanoche | rare | 185 kg | deep hum from a laryngeal sac | 53 Hz, far | 1000 | M S | M S M D | out-sing | S5 |

#### Stone: *Echo*

- **Character:** dry and hard: socket creaks, clicks, stone on stone, drummed legs; voices made for rock walls, with a long tail of reverb.
- **Lanes:** D R M S L (5-note voice). **Cadence:** L - L (short rest short (the second softer)): a high note and its own echo. **Beat:** 250-600 ms.
- **Phrase effect:** for 5 s, hollows, caves and caches within 60 m show (land, not contents, A154).
- **Learned:** valley (Espinodo) + canyon or lava tubes (Hondero, Ecolumbre); ring 1; first learnable at S4, first useful at S4; on the main path. **Tier:** fair to hard.

| Species | Presence | Mass | Voice | Tonic, carry | Beat ms | Head | Motif (head + cadence) | Learn by | First stage |
|---|---|---|---|---|---|---|---|---|---|
| Hondero | core | 80 kg [S] | chest hoot and a stone knocked on its anvil | 149 Hz, far | 500 | S R S | S R S L L | out-sing, observe | S4 |
| Espinodo | core | 90 kg [S] | socket creak under a low note | 142 Hz, far | 500 | D R | D R L L | out-sing, observe | S1 |
| Ecolumbre | core | 500 g [S] | click trains and a low flock hum | 1132 Hz, near | 300 | L S L | L S L L L | befriend, observe | S4 |
| Albinos | swing | 50 kg [S] | a thin bleat | 179 Hz, mid | 600 | M R | M R L L | befriend, observe | S5 |
| Ciegotela | rare | 180 g | legs drummed on silk and rock | 1703 Hz, near | 250 | R M | R M L L | observe | S4 |
| Zancarril | swing | 450 g | mandible crunch and claw scrape | 1180 Hz, near | 350 | S L | S L L L | observe | S6 |

#### Canopy: *Rattle*

- **Character:** percussive and wooden: shell rattle, arm slap on trunks, tail ticks, plucked silk, wing whirr; the trunk or the web is the sound box.
- **Lanes:** D R M S L (5-note voice). **Cadence:** R R (quick quick): two fast ticks on the second note, a shell knocked twice. **Beat:** 200-400 ms.
- **Phrase effect:** every hidden Ojal and litter ambusher within 30 m shows itself for 4 s.
- **Learned:** Ojal basin (Ojal + Aguijón or Alula); Pellizcador on the valley's Rondos; ring 2; first learnable at S5, first useful at S5; on the main path. **Tier:** fair; the dusk swarm hard.

| Species | Presence | Mass | Voice | Tonic, carry | Beat ms | Head | Motif (head + cadence) | Learn by | First stage |
|---|---|---|---|---|---|---|---|---|---|
| Ojal | core | 40 kg [S] | arm slap on trunks and the shell's rattle | 196 Hz, mid | 300 | R S R | R S R R R | observe, out-sing | S5 |
| Alula | core | 3 kg [S] | bright squawk | 553 Hz, mid | 350 | L S | L S R R | befriend, observe | S5 |
| Aguijón | core | 6 kg [S] | tail-tip tick | 419 Hz, mid | 280 | D R | D R R R | observe, out-sing | S5 |
| Tejedora | rare | 15 kg [S] | a low pluck on the signal line | 290 Hz, mid | 400 | M D | M D R R | observe, befriend | S5 |
| MantoHoja | swing | 0.12 g | wing whirr | 3000 Hz (clamped), near | 200 | S S | S S R R | observe | S5 |
| Brincaniebla | swing | 12 kg [S] | a snort and a soft landing thump | 317 Hz, mid | 350 | M S | M S R R | befriend, observe | S5 |
| Pellizcador | swing | 2 g | taps on its host's hide | 3000 Hz (clamped), near | 220 | R M | R M R R | observe | S1 |

#### Sentinels: *Alarm*

- **Character:** piped and clear: small syrinx voices with a sharp attack; Atalaya sings the same figure four times slower from a 3 m neck.
- **Lanes:** D R M S L (5-note voice). **Cadence:** M L (short long): a rising leap that hangs, a head thrown up. **Beat:** 300-900 ms.
- **Phrase effect:** sentinel warning range +50 % for 60 s; wild herds near you warn you too.
- **Learned:** valley and middle meadows (Zancuilla + Bello-pico or Llorona); ring 0; first learnable at S3, first useful at S3; on the main path. **Tier:** easy.

| Species | Presence | Mass | Voice | Tonic, carry | Beat ms | Head | Motif (head + cadence) | Learn by | First stage |
|---|---|---|---|---|---|---|---|---|---|
| Atalaya | core | 3 t [S] | dusk howl down a 3 m neck | 35 Hz, far | 900 | D S | D S M L | observe, befriend | S5* |
| Zancuilla | core | 280 g | piping whistle | 1427 Hz, near | 350 | S L S | S L S M L | befriend, observe | S1 |
| Llorona | swing | 380 g | a wail from small vocal sacs | 631 Hz, mid | 450 | L M | L M M L | observe | S2 |
| Bello-pico | swing | 150 g | bright trill | 1832 Hz, near | 300 | R S | R S M L | befriend, out-sing | S2 |

#### Fire: *Ember*

- **Character:** hiss, puff and pop: gas bladders and fuming chambers; noise first, pitch second, never a clean note.
- **Lanes:** D R M S L (5-note voice). **Cadence:** L S (swung (long short)): a fall of one step with a limp, a sputter. **Beat:** 400-500 ms.
- **Phrase effect:** creatures smaller than you back off 8 m (intimidate, A82).
- **Learned:** the lava tubes under the valley and the volcano (Sosa + El Resoplido); the fumaroles (Tizón); ring 1; first learnable at S4, first useful at S4; a short detour off the main path (the tubes). **Tier:** easy members; Tizón hard.

| Species | Presence | Mass | Voice | Tonic, carry | Beat ms | Head | Motif (head + cadence) | Learn by | First stage |
|---|---|---|---|---|---|---|---|---|---|
| Tizón | core | 200 kg [S] | fuming hiss, then a chamber pop | 103 Hz, far | 500 | D L | D L L S | observe, out-sing | S5* |
| El Resoplido | core | 15 kg [S] | bladder puff and snort | 290 Hz, mid | 450 | M R M | M R M L S | befriend, observe | S4 |
| Sosa | core | 5 kg [S] | vent hiss and a sulfur puff | 450 Hz, mid | 400 | R D | R D L S | befriend, observe | S4 |

#### Drifters: *Hail*

- **Character:** airy, with no hard attack: wing hum, a peep, a bladder's sigh; the notes swell and fade like breath.
- **Lanes:** D R M S L D' R' M' (8-note voice). **Cadence:** D' M' (long long): a slow rise in the top lanes that never lands. **Beat:** 300-1200 ms.
- **Phrase effect:** a Globo comes down, lifts you and carries you along its route if you are calm (A203, the A91 stretch).
- **Learned:** valley and giant-tree springs (Alasucena + Chispilla); Globo at dusk; ring 0; first learnable at S5, first useful at S6; on the main path. **Tier:** easy members; Globo must-flee early.

| Species | Presence | Mass | Voice | Tonic, carry | Beat ms | Head | Motif (head + cadence) | Learn by | First stage |
|---|---|---|---|---|---|---|---|---|---|
| Globo | core | 400 kg [S] | a bladder's sigh | 39 Hz, far | 1200 | D S D' | D S D' D' M' | observe, befriend | S6 |
| Alasucena | core | 180 g | wing-flick hum | 1703 Hz, near | 300 | M' D' | M' D' D' M' | befriend, observe | S1 (heard), S5 (sung) |
| Chispilla | core | 150 g | peep | 1832 Hz, near | 350 | R' L | R' L D' M' | befriend, observe, out-sing | S1 (heard), S5 (sung) |

#### Fliers: *Wind call*

- **Character:** reedy and bright: hollow bones and hollow beaks, a cry that bends downward as the bird drops.
- **Lanes:** D R M S L D' R' M' (8-note voice). **Cadence:** R' L (short long): a stoop from the top lane, a dive. **Beat:** 350-600 ms.
- **Phrase effect:** fliers circle you and show the land around for 8 s (perch view anywhere: land, not contents, A154).
- **Learned:** desert or canyon sky (Alariz) + south shore (Aceitera); the spine (Cegacima); ring 1; first learnable at S5, first useful at S6; on the main path. **Tier:** easy to fair.

| Species | Presence | Mass | Voice | Tonic, carry | Beat ms | Head | Motif (head + cadence) | Learn by | First stage |
|---|---|---|---|---|---|---|---|---|---|
| Cegacima | core | 60 kg | whistle through a hollow beak | 167 Hz, mid | 500 | D' S | D' S R' L | out-sing, observe | S4* |
| Alariz | core | 85 kg | grunt, hiss and wing rush | 145 Hz, far | 600 | S D' | S D' R' L | observe, befriend | S3 |
| Aceitera | core | 4 kg [S] | colony cackle | 493 Hz, mid | 350 | M' R' | M' R' R' L | befriend, observe | S6 |

#### Sea: *Tide*

- **Character:** pulses, clicks and electric buzz, heard clearly only with your head under water; from the shore they are thumps in the wet sand.
- **Lanes:** D R M S L D' R' M' (8-note voice). **Cadence:** D D' (very long, very long): the home note and the same note an octave up, a swell. **Beat:** 250-1000 ms.
- **Phrase effect:** sea creatures within 20 m ignore you for 10 s.
- **Learned:** south shore and reef (any two of 14); ring 1; first learnable at S5, first useful at S6; on the main path. **Tier:** easy to hard.

| Species | Presence | Mass | Voice | Tonic, carry | Beat ms | Head | Motif (head + cadence) | Learn by | First stage |
|---|---|---|---|---|---|---|---|---|---|
| Sombra de la Marea | core | 85 kg | pressure thump | 145 Hz, far | 1000 | D S | D S D D' | out-sing, observe | S6 |
| Arponera | core | 3 kg [S] | lure pulse and a cocking click | 553 Hz, mid | 800 | R D | R D D D' | observe | S6 |
| Sifón | core | 10 kg [S] | siphon whistle and glow pulse | 341 Hz, mid | 700 | L D' | L D' D D' | befriend, observe | S6 |
| Corona | swing | 5 kg [S] | frill rustle on the flood | 450 Hz, mid | 900 | M D | M D D D' | befriend, observe | S6 |
| Cuarteta | swing | 8 kg [S] | four-beat bell pulse | 373 Hz, mid | 600 | S S | S S D D' | observe | S6 |
| Morrudo | rare | 11 kg | electric buzz and a grunt | 329 Hz, mid | 800 | D R | D R D D' | out-sing | S6 |
| Brújula | swing | 4 kg [S] | tube-foot clicks in fives | 493 Hz, mid | 500 | M S | M S D D' | befriend, observe | S6 |
| Garra marea | swing | 800 g | tide hiss and claw click | 938 Hz, near | 400 | R M | R M D D' | observe, out-sing | S6 |
| Lengua de marea | swing | 350 g | radula rasp on basalt | 1305 Hz, near | 600 | S R | S R D D' | observe | S6 |
| Pataosca | swing | 40 g | leg taps on wet rock | 3000 Hz (clamped), near | 300 | L S | L S D D' | observe | S6 |
| Hilachuela | swing | 0.2 g | swarm shimmer at dusk | 3000 Hz (clamped), near | 250 | M' D' | M' D' D D' | observe | S6 |
| Limosilla | swing | 420 g | electro-buzz | 1213 Hz, near | 450 | D' L | D' L D D' | befriend, observe | S6 |
| Aguijuela | swing | 2.8 g | tick under moonlight | 3000 Hz (clamped), near | 300 | R' D' | R' D' D D' | observe | S6 |
| Rastrón | swing | 700 g | sniff and squeak | 989 Hz, near | 400 | L M | L M D D' | befriend, observe | S6 |

**Coverage and odd fits, argued:**
- **Nothing is left out.** The whale (*Harmony*) is the only singer outside the 62; it is not in the food web and stays after v1.
- **Three additions to the core list** (the atlas's bold names are 32): **Saltarroca** (Hondero's only live prey, so rule R6 needs it wherever Hondero is), **Merodeador** (the caves' apex), and **Zancuilla** (so *Alarm* has two members in ring 0 in every seed). That makes 35, the atlas's "about 35".
- **Pellizcador in Canopy** is a meadow tick among forest animals. It stays: its voice is a tick on a hide, the family's percussive character, and it puts one canopy motif in the valley, so a seed with a thin forest roster still reaches *Rattle*.
- **Albinos and Zancarril in Stone** are cave animals by habitat, not by body. They stay: the family is defined by singing for rock walls.
- **Sea has 14 members**, so *Tide* is the easiest phrase to complete once the voice has 8 notes. That is intended: the reef is the last site of the main path and should not stall the ending.
- **Fire, Drifters and Fliers have 3 members each, all core** (atlas rule), so every seed can reach their phrases. The two council briefs of §3 would give Drifters and Canopy one more swing member each.
- **Brincaniebla's lore file has no habitat, diet or body text** ("to be written"). Its voice row here is a placeholder until the lore council fills it.

### 1.4 Song rules for the checkers
Added to AT-0's atlas checker (static) and AT-5's per-seed checker. All [S].

| Rule | Checks |
|---|---|
| **S1 one family** | every food-web creature has exactly one family; every family has ≥ 2 members |
| **S2 cadences differ** | no two families share cadence notes and rhythm |
| **S3 motif shape** | motif = head (2-3 notes) + cadence; every note inside the family's lanes; length 4-5 |
| **S4 no collisions** | inside a family no two heads share their first 2 notes; no phrase equals another family's phrase or one of the reserved free motifs (calm, lure, rally); a phrase match wins over a free-motif match |
| **S5 per seed** | redrawn heads keep S3 and S4; each species keeps its favourite lane in its head; no two species present in one site share a full motif at the same beat (±10 %) |
| **S6 reachable** (extends R4) | each family has ≥ 2 members present, ≥ 1 learnable without a fight and ≥ 1 by out-sing; an out-sing duel lost to a non-predator makes it leave, not attack |
| **S7 the voice is keyed** | a seed has ≥ 2 sources of a first voice organ in rings 0-1 and ≥ 2 sources of a second in rings 1-2, since 7 of 10 phrases need more than 3 notes (§1.5) |
| **S8 main path** | on the main-path sites (valley, desert, canyon, Ojal basin, south shore) ≥ 6 families have 2 members present (5 + 1 spare, as R3) and at least 3 of those need only the 3-note or 5-note voice |

### 1.5 Families and the growth stages
The voice grows on the body's curve: 3 notes at S1-S2, 5 at S3 (Awakening 2 and a crest), 8 at S5 [growth §3.3]. The families are laid on that curve so each stage has something new to sing and something it can hear but not sing yet.

| Stage | Voice | Motifs heard here | Phrase that becomes singable | What the stage does with it | Heard but out of reach (the pull) |
|---|---|---|---|---|---|
| **S1 Hatchling** | 3 | Rondo, Zancuda, Babosa, Pelotero, Garfio, Espinodo, Pellizcador | none yet (first motif at ~1 min; second grazer motif by ~12 min) | the first echo; siblings answer | Zancuilla's *la*; Alasucena and Chispilla in the top lanes at the spring |
| **S2 Juvenile** | 3 | + Alfombrilla, Acechalunas, Llorona, Enterrador | ***Low step*** (0:13), ***Drum*** | leads the herd; lures the old Coloso off the pass (A204) | the old ones' dawn calls; Espinodo's creak ends on *la* |
| **S3 Wanderer** | 5 | + Odrero, Trampero, Vinagrón, Tragarenas (from the dune edge), Alariz | ***Hush***, ***Alarm*** | *Drum* now calls the worm; *Hush* calms a Vinagrón of your size; *Alarm* guards the new nest | Alariz's cry climbs into the top lanes |
| **S4 Ranger** | 5 | + Saltarroca, Hondero, Ecolumbre, Merodeador, Sosa and El Resoplido in the tubes | ***Echo***, ***Ember*** | *Echo* shows the gorge's hollows and the Oklo alcove's shape; shards hum back (§4) | the Ojal rattle at dusk, far west |
| **S5 Climber** | 8 | + Ojal, Alula, Aguijón, Brincaniebla, Albinos | ***Rattle***, then ***Hail*** (both drifters sing at the giant-tree spring) | *Rattle* unmasks the canopy before the dusk swarm; first Globo answer | the islet herd's hum from the top of the giant tree |
| **S6 Elder** | 8 | + the sea's 14, Aceitera, the Coloso herd, Globo | ***Tide***, ***Wind call*** | *Hail* rides; *Tide* crosses the reef; *Low step* near the herd answers the exile (§4.3 B15) | the trench's hum below every lane (§4.3 B30) |

- **Phrases on the main path: 9 of 10** can be completed at the main-path sites, and none is forced: *Low step*, *Drum* and *Hush* by S3, *Alarm*, *Echo* and *Rattle* by S5, and *Hail*, *Tide* and *Wind call* at S5-S6. *Ember* needs the lava tubes under the valley (a short detour) or the volcano. The growth loop counted 6; this draft adds *Alarm* and *Wind call* on the path and *Ember* beside it, so the ending's 5 leave 4 spare.
- **The ending needs a 5-note voice in practice.** Only three families sing on 3 notes, and the ending needs five phrases. This is not a new gate (Awakening 2 comes at 5 species, and a crest is an S3 part), but it must be true in every seed: rule S7.
- **The body stage stays out of the ending gate** [growth §7 Q11]: a small body with two voice organs can sing all ten.
- **Old ones** sing their species' motif one octave down, at half tempo [atlas §4.2]. Learning from an old one counts as that species' motif.

---

## 2. Regional forms and per-seed variety

### 2.1 What a seed varies
From A204 and atlas §9, restated as the frame the forms sit in:

| Layer | Per seed | Chosen by |
|---|---|---|
| Terrain, sites, landmarks | fixed | hand-drawn (A163, A197) |
| **Core species** | 35, present at every site their habitats allow | fixed list (§1.3) |
| **Swing species** | 23 in the pool; each site has **2-4 spare slots** [S] | hash(seed, site, slot), weighted by food-web spawn weights |
| **Rare species** | **2-4** of Tejedora, Cazanoche, Morrudo, Ciegotela, the whale | hash(seed, rare slot); each at one mid-tier place |
| **Old ones** | **6-8** of 10; the old Coloso always | hash(seed, old-one slot); only if the species is present |
| **Regional forms** | per (species, place): the base form or one variant; ≥ 1 visible variant per site | hash(seed, species, place) |
| **Rare forms** | 2-5 of the 11 per seed [S] | hash(seed, form); each ≤ 25 % of seeds |
| **Motif heads** | redrawn inside the family rules (§1.4) | hash(seed, species) |

### 2.2 How a form is built
A form is the same species with a short override record (atlas §9.2): one palette, at most 2 part swaps, scale ×0.85-1.15, temperament one step, at most one weakness modifier, and a form name. **Every form answers one pressure of its place with a change that real animals show** (A91, pillar 7). The journal's Forms row teaches the rule, in one line per form.

| Pressure of the place | Planet fact | The rule from real biology | What changes on the creature |
|---|---|---|---|
| Humid, dark cloud forest | F8, F18 | Gloger's rule: darker in humid air | `cloud_moss`; often smaller |
| Cold: tundra, frost mesa, high ridges | F15 | Bergmann's rule (bigger), Allen's rule (shorter limbs and ears) | scale up; `frost_pale`; broad hooves |
| Heat and dry ground | F18, F28 | Allen's rule the other way: long ears, lean bodies; pale coats | scale down; `sand_pale`; long ears; bare skin |
| UV above 1,500 m | F14, F25 | dark screening pigment | `alpine_dark`, `dusk_violet` |
| Black lava of the 400-year flow | F7 | background-matching melanism (rock pocket mice) | `lava_black` |
| Pale salt, sand and clay | F28 | pale morphs on pale ground (White Sands, beach mice) | `salt_white`, `sand_pale` |
| Permanent dark in lava tubes | F9 | troglomorphy: no pigment, no eyes, longer feelers | `cave_pallid`; eyes to feelers |
| Gales on cliffs and ridges | F19 | low, heavy, sure-footed bodies; flight reduced | scale up; grip feet; smaller bladder |
| Small islet, few predators | F13, F27 | island dwarfing, island tameness, duller display | scale down; calmer; `salt_white` |
| Mineral licks, or none | F23 | armour and horn track mineral supply | thicker or thinner plates and spines |
| Turbid water | F20 | senses shift from sight to lure, touch and electric sense | brighter lure; duller colour |
| Poison plants nearby | F25, F26 | warning colours and their mimics | `warn_orange`, `dusk_violet` |

**Palettes** (ids are drafts; the files come from cpore-assets):

| Palette id | What it is and why |
|---|---|
| `meadow_green` | meadow: grass green over straw; base for valley species |
| `fog_grey` | fog and cliff: neutral grey with a pale underside (countershading in mist) |
| `cloud_moss` | cloud forest: dark green with moss banding (darker in humid air, Gloger's rule) |
| `dry_bark` | dry forest, woodland and summer grass: tawny brown |
| `lava_black` | lava and burnt ground: melanic (rock pocket mice on lava flows) |
| `ash_grey` | ash, tuff and fumarole ground: mid grey, dusted |
| `sand_pale` | dunes: pale tan (beach mice, White Sands lizards) |
| `salt_white` | salt crust and islet rock: chalk white |
| `redrock` | badlands and canyon strata: orange and rust |
| `frost_pale` | snow and frost: white to pale blue-grey |
| `alpine_dark` | above 1,500 m: dark, UV-screening (F14; thermal melanism) |
| `cave_pallid` | lava tubes: unpigmented pink-white (troglomorphy) |
| `reef_mottle` | reef: broken mottle of rust, cream and green |
| `tide_dark` | wet basalt and kelp: near-black above, pale below |
| `sulfur_yellow` | vents: yellow-white sulfur stain |
| `sky_pale` | sky and open water: translucent, pale blue-white |
| `dusk_violet` | red-purple screen pigment (F25: UV stress and alkaloids) |
| `warn_orange` | warning colour: orange bands on black (honest signal, F25) |

### 2.3 The forms, family by family
99 forms; every species has 1-3. The atlas guessed about 40 (only species with 2+ habitats); this draft gives every species at least one, by using places inside a habitat (the burnt band, the salt flats, the sunken tube). They are data rows only, and AT-5's first batch stays about 15 (valley, desert, canyon, forest). The first column gives the species' base form (where it lives, its palette and temperament). "Where" uses the place ids of `lore/variants/primigenia.json`; each place has one food-web habitat, and a form only lives where its species' habitats allow [W]. Part swaps in backticks are catalogue ids (`godot/game/data/parts.json`); "short → long" pairs change the size of a part the species already wears. Motif tempo moves with scale (a bigger form sings slower, at most ±15 %) and is not listed. All values [S, AT-5].

#### Grazers

| Species (base: place, palette, temperament) | Form | Where | Palette | Part swaps | Scale | Temperament | Weakness change (cue) | Pressure → real basis |
|---|---|---|---|---|---|---|---|---|
| **Rondo** (valley, meadow_green, timid) | ridge form | middle | dry_bark | short ears → long ears (`oreja`) | ×1.05 | timid | none | open, drier grass with long sight lines: hearing and size beat hiding → open-country hares and gazelles carry longer ears and paler coats than forest kin |
|  | spring form | giant tree spring | cloud_moss | `pezuna` → `pata` (splayed toes) | ×0.92 | timid | none | soft wet ground and dark, humid forest; Ojal hunts from above → forest buffalo and forest elephants are smaller and darker than savanna forms (Gloger's rule); sitatunga splay their hooves on mud |
| **Zancuda** (valley, fog_grey, timid) | tide form | south shore | tide_dark | `pico` → `mandible_shear` (shears kelp ribbon) | ×1.08 | timid | none | deeper wading and a kelp diet instead of grass → Galápagos finch beaks track diet; longer legs in deeper-wading shorebirds |
|  | islet form **(rare)** | islet | salt_white | none | ×0.88 | neutral | none | a small islet with little food and no Garfio → island dwarfing of large grazers and island tameness (Galápagos) |
| **Alfombrilla** (ojal basin, cloud_moss, timid) | straw form | middle | dry_bark | none | ×0.90 | timid | none | dry midday air drains small fliers fast → smaller bodies and paler colour in dry-grass insect races |
| **Zanco** (spine, ash_grey, timid) | frost form | tundra nw, frost mesa | frost_pale | `zanca` → `foot_hoof` (broad hoof) | ×1.10 | timid | none | cold and snow crust → Bergmann's rule; caribou hooves spread on snow |
|  | cliff form | cliffs headland, sea stack | fog_grey | `zanca` → `pezuna` (cloven grip) | ×0.92 | neutral | none | narrow ledges, gales (F19); the cliff is a refuge, so it stands its ground → mountain goats: compact, with soft-padded cloven hooves |
| **Odrero** (desert, redrock, neutral) | dune-edge form | dune sea | sand_pale | `pata` → `foot_hoof` (wide pad) | ×0.95 | timid | none | loose sand, and the worm listens for heavy steps → camel foot pads; prey near an ambusher turn flighty |
|  | redrock form | badlands | redrock | none | ×1.08 | neutral | none | longer walks between seeps need a bigger water store → larger body, larger reserves in arid-zone ungulates |
| **Lanudo** (frost mesa, frost_pale, neutral) | steam form | tundra nw | ash_grey | long horns → short horns (`cuerno`); thick coat → thin coat (`placa` off) | ×0.92 | neutral | cold: resist → none (bare flanks steam beside the hot spring) | warm ground by the hot spring: a heavy coat overheats, and there is no snow to rake → hot-spring macaques; coat thins with warmth in musk ox kept in mild climates |
|  | white form | frost mesa | frost_pale | none | ×1.10 | neutral | none | permanent snow on the mesa cap → Bergmann's rule; white winter coats (Arctic hare, Peary caribou) |
| **Saltarroca** (canyon, redrock, timid) | gorge form | echo gorge | fog_grey | short ears → long ears (`oreja`) | ×0.95 | timid | none | shade, damp rock and echoes that hide a predator's direction → darker coats in shade (Gloger); larger ears in cluttered sound fields |
|  | clay form | tableland | sand_pale | none | ×1.05 | neutral | none | pale kaolin clay, where the base coat stands out (its lore flaw) → rock pocket mice match pale or dark rock within a few km |
| **Coloso** (islet, tide_dark, neutral) | mossback form | giant tree spring | cloud_moss | none | ×1.00 | neutral | none | the animals that summer under the giant tree grow moss on the back in the fog (F8) → sloths carry algae in the fur; old tortoises carry lichen |

#### Diggers

| Species (base: place, palette, temperament) | Form | Where | Palette | Part swaps | Scale | Temperament | Weakness change (cue) | Pressure → real basis |
|---|---|---|---|---|---|---|---|---|
| **Tragarenas** (dune sea, sand_pale, aggressive) | salt-flat form | salt flats | salt_white | none | ×0.85 | neutral | none | a thin damp layer under the crust only holds small, young worms → juvenile habitat partitioning in burrowing predators; pale on pale ground |
| **Trampero** (desert, ash_grey, aggressive) | salt-lick form | salt flats | salt_white | `placa` → `shell_plate` (mineral crust) | ×1.05 | aggressive | none | mineral-rich seeps thicken the plate; prey comes to the lick → antlion pits cluster where prey is funnelled; shell thickness tracks calcium supply |
|  | redrock form | badlands | redrock | none | ×0.92 | aggressive | none | firmer ground holds only small cones → pit size tracks grain size in antlions |
| **Pelotero** (valley, lava_black, timid) | dune form | desert, dune sea | salt_white | `pata` → `zanca` (stilts) | ×1.10 | timid | none | hot sand: the base form's dark shell overheats at midday (its lore flaw) → white Namib darkling beetles stay cooler and stilt above hot sand |
|  | spring form | giant tree spring | cloud_moss | none | ×0.90 | timid | none | wet, cool ground → darker in humid air (Gloger) |
| **Gusano Ceniza** (spine, lava_black, timid) | red form **(rare)** | tundra nw, frost mesa | dusk_violet | none | ×1.10 | timid | none | UV on open snow (F14) → red carotenoid screens in alpine copepods and snow algae |
| **Enterrador** (ojal basin, lava_black, timid) | banded form | middle | warn_orange | none | ×1.00 | timid | none | open meadow under day-flying Bello-pico: a warning beats hiding → orange-banded Nicrophorus burying beetles are chemically defended |
| **Babosa** (valley, cloud_moss, timid) | vent form | volcano | sulfur_yellow | none | ×0.90 | timid | none | hot, dry ground loses water fast → small body, thick mucus near geothermal soil |
|  | crust form | desert, badlands | sand_pale | `placa` → `shell_plate` (dry crust cap) | ×0.88 | timid | none | drought: it seals itself under a crust and waits for fog → desert snails aestivate behind an epiphragm for years |
|  | blind form | lava tubes valley, lava tubes volcano | cave_pallid | `ojo` → `antena` (longer feelers) | ×1.00 | timid | none | permanent dark → cave slugs and snails lose eyes and pigment |
| **Cascarudo** (lava tubes valley, cave_pallid, timid) | vent-tube form | lava tubes volcano | sulfur_yellow | none | ×1.10 | timid | none | warm tubes with more dung and Sosa litter → larger cave beetles where food is rich |
| **Cenizuela** (ojal basin, dry_bark, timid) | burnt-band form | burnt band | lava_black | none | ×1.00 | timid | none | black rock under thin new litter → melanic insects on burnt ground and lava |

#### Stalkers

| Species (base: place, palette, temperament) | Form | Where | Palette | Part swaps | Scale | Temperament | Weakness change (cue) | Pressure → real basis |
|---|---|---|---|---|---|---|---|---|
| **Garfio** (valley, dry_bark, aggressive) | dune form | desert, badlands | sand_pale | short ears → long ears (`oreja`) | ×0.92 | aggressive | none | heat and pale ground: lean body, big ears to dump heat → fennec and kit foxes (Allen's rule); pale desert coats |
|  | dark form | giant tree spring | cloud_moss | none | ×1.05 | neutral | none | humid dark forest where it is no longer top predator (Ojal, Cazanoche) → melanic forest leopards and jaguars; mesopredators turn wary under an apex |
|  | cliff form | cliffs headland, south shore | tide_dark | `leg_sprinter` → `foot_gecko` (grip) | ×1.10 | aggressive | none | gales (F19) and carcass drift lines (F20): low, heavy, sure-footed → coastal wolves and brown hyenas that beachcomb are stockier |
| **Vinagrón** (badlands, lava_black, aggressive) | salt form | salt flats | salt_white | none | ×0.95 | aggressive | none | on salt crust the dark base form shows (its lore flaw) → White Sands lizards and beach mice: pale morphs on pale ground |
|  | dyke form | desert | redrock | short feelers → long feelers (`antena`) | ×1.08 | aggressive | none | dark dyke gaps where touch replaces sight → whip-scorpion feelers lengthen in cave and crevice species |
| **Cierzo** (frost mesa, frost_pale, aggressive) | hot-spring form | tundra nw | ash_grey | sparse spines → dense spines (`espinas_dorsales`) | ×1.05 | aggressive | none | mineral licks at the hot spring feed the spine row (lore: it must keep visiting licks) → horn and antler mass tracks mineral supply |
| **Merodeador** (ojal basin, dry_bark, aggressive) | cave form | lava tubes valley, lava tubes volcano | cave_pallid | small eyes → large eyes (`eye_triad`) | ×0.92 | aggressive | glare: none → weak (its eyes shine back in your light) | near-dark: wide eyes gather the little light from shafts → cave-mouth hunters and night cats carry larger eyes and a tapetum; dazzle follows |
|  | grass form | middle | meadow_green | none | ×1.00 | neutral | none | tall grass: vertical stripes break the outline → serval and tiger striping in grass |
|  | ridge form | spine | alpine_dark | none | ×1.10 | aggressive | none | cold and UV at altitude → Bergmann's rule; dark alpine coats |
| **Acechalunas** (spine, alpine_dark, neutral) | canopy form | ojal basin | cloud_moss | `pata` → `foot_gecko` (clinging pads) | ×0.90 | neutral | none | hunting along branches needs a light body and grip → arboreal geckos and genets are lighter than ground kin |
|  | cave form | lava tubes valley | cave_pallid | dim photophores → bright (`lure_lantern`) | ×1.00 | neutral | none | total dark: the glow code is the only signal left → deep-cave and deep-sea signalling by light |
|  | frost form **(rare)** | tundra nw, frost mesa | frost_pale | none | ×1.10 | neutral | none | moonlit snow: a dark hunter shows from far away → ermine and ptarmigan turn white on snow |
| **Cazanoche** (ojal basin, cloud_moss, aggressive) | meadow form | middle | dry_bark | none | ×1.05 | aggressive | none | open ground under moonlight → open-country big cats are paler and larger than forest ones |

#### Stone

| Species (base: place, palette, temperament) | Form | Where | Palette | Part swaps | Scale | Temperament | Weakness change (cue) | Pressure → real basis |
|---|---|---|---|---|---|---|---|---|
| **Hondero** (canyon, redrock, aggressive) | gorge form | echo gorge | lava_black | none | ×0.95 | aggressive | none | short throws in a narrow gorge: it drops stones instead of slinging → tool use adapts to site in chimps and capuchins |
|  | butte form **(rare)** | tableland | sand_pale | none | ×1.05 | neutral | none | alone on a butte far from the anvil larders: it watches more than it throws → lone-living primates at range edges are warier |
| **Espinodo** (valley, ash_grey, aggressive) | canyon form | canyon | redrock | `placa` → `shell_plate` (thick plates) | ×1.05 | aggressive | none | canyon mineral licks build heavy armour (lore: it must seek licks for armour) → armour thickness tracks mineral supply (sticklebacks, tortoises) |
|  | ridge form | spine | alpine_dark | `pua` → `espinas_dorsales` (long spine row) | ×1.10 | aggressive | none | cold, open ridges: bigger body, longer display row → Bergmann's rule; longer display structures in open habitat |
|  | soft form | middle | dry_bark | thick plates → thin pale plates (`placa` thin) | ×0.95 | neutral | physical: resist (front) → none (thin pale plates with dark, empty seams) | no mineral lick within its range (lore: meat alone leaves it soft) → low-plated sticklebacks in mineral-poor lakes |
| **Ecolumbre** (lava tubes valley, lava_black, timid) | waterfall form | waterfall cave | fog_grey | short ears → long ears (`oreja`) | ×1.00 | timid | none | the roar of falling water masks clicks → bats shift call pitch and ear size near noisy water |
|  | deep form | lava tubes volcano | cave_pallid | `ojo` → `antena` (no eyes) | ×0.90 | timid | none | permanent dark and little food → troglobites lose eyes and shrink |
| **Albinos** (ojal basin, cave_pallid, timid) | cave form | lava tubes valley | cave_pallid | none | ×0.90 | timid | none | permanent shade: no sun to burn it, little to eat → cave populations are small-bodied |
| **Ciegotela** (lava tubes valley, lava_black, neutral) | sunken-tube form | sunken tube | tide_dark | none | ×1.10 | neutral | none | wet tube walls and bigger prey (Corona) → larger spiders where prey is larger |
| **Zancarril** (sunken tube, tide_dark, timid) | reef form | reef | reef_mottle | none | ×1.10 | timid | none | open reef: more carrion, more predators, so a heavier shell → reef crabs outgrow cave kin |

#### Canopy

| Species (base: place, palette, temperament) | Form | Where | Palette | Part swaps | Scale | Temperament | Weakness change (cue) | Pressure → real basis |
|---|---|---|---|---|---|---|---|---|
| **Ojal** (ojal basin, fog_grey, aggressive) | giant-tree form | giant tree spring | cloud_moss | 6 pores → 8 pores (two more `arm_grasper`) | ×1.10 | aggressive | none | the widest trunks on the island: more arms span them → limb number and reach track substrate size (brittle stars, octopus arm use) |
|  | dry-wood form | sw woodland | dry_bark | 6 pores → 4 pores; bone shell → armour shell (`shell_plate`) | ×0.88 | aggressive | acid: none → weak (a plated shell, etched pale where sap has dripped) | thin, close trunks and more ground time under Garfio: fewer arms, a heavier shell (the A176 armour shell) → armour is thicker where predators are common; plate armour is weak to acid (combat-roles) |
|  | burnt-band form **(rare)** | burnt band | lava_black | none | ×1.00 | aggressive | none | black snags of the 400-year flow → melanic morphs on lava |
| **Alula** (ojal basin, frost_pale, timid) | ridge form | spine | frost_pale | `wing_glider` → `wing_vane` (long wings) | ×1.08 | timid | none | ridge lift and UV (lore: UV-reflective plumage) → longer wings in open-country soarers |
|  | understory form | notch valley | cloud_moss | none | ×0.92 | neutral | none | tight turns between trunks → short broad wings in forest raptors and gliders |
| **Aguijón** (ojal basin, dry_bark, aggressive) | moss form | notch valley | cloud_moss | none | ×0.95 | aggressive | none | green moss mats instead of brown litter → leaf-litter mantids and frogs match the local litter |
|  | burnt-band form | burnt band | lava_black | none | ×1.05 | aggressive | none | black rock under thin litter → melanic morphs on lava |
| **Tejedora** (ojal basin, fog_grey, neutral) | canyon form | canyon | redrock | none | ×1.10 | neutral | none | wider gaps to span and heavier prey (Saltarroca) → larger orb-weavers spin across wider gaps |
| **MantoHoja** (ojal basin, cloud_moss, timid) | red-leaf form | ojal basin | dusk_violet | none | ×1.00 | timid | none | canopy heavy with red-veined Suspiro: it copies the poison signal (F25) → Batesian mimicry of toxic models |
| **Brincaniebla** (ojal basin, cloud_moss, timid) | dry-wood form | sw woodland | dry_bark | short ears → long ears (`oreja`) | ×0.92 | timid | none | drier, more open wood → paler and smaller in dry forest |
| **Pellizcador** (valley, dry_bark, neutral) | ridge form | middle | dry_bark | none | ×1.10 | neutral | none | larger hosts on the open ridge → tick size tracks host size |

#### Sentinels

| Species (base: place, palette, temperament) | Form | Where | Palette | Part swaps | Scale | Temperament | Weakness change (cue) | Pressure → real basis |
|---|---|---|---|---|---|---|---|---|
| **Atalaya** (cliffs headland, ash_grey, neutral) | stack form | sea stack | tide_dark | none | ×0.92 | neutral | none | narrow shelves and less browse → island and cliff populations of large browsers dwarf |
| **Zancuilla** (valley, meadow_green, timid) | straw form | middle | dry_bark | none | ×1.00 | timid | none | summer-dry grass, where green shows → larks match soil colour locally |
|  | shore form | south meadow | fog_grey | none | ×1.05 | timid | none | wind off the sea (F19) favours a heavier bird → coastal passerines run larger |
| **Llorona** (valley, dry_bark, timid) | ridge form | middle | dry_bark | short ears → long ears (`oreja`) | ×0.95 | timid | none | open ridge at night: hears Cazanoche farther → kangaroo rats: big ears, pale coat in open ground |
| **Bello-pico** (valley, meadow_green, neutral) | shore form | south shore | tide_dark | short bill → long probe (`pico`) | ×1.10 | neutral | none | cleans Zancuda and Coloso on the flats: deeper skin folds to probe → oxpecker and finch bills track the host |
|  | islet form **(rare)** | islet | fog_grey | none | ×1.05 | neutral | none | few rivals and few predators: display colour fades → island birds are duller and tamer than mainland kin |

#### Fire

| Species (base: place, palette, temperament) | Form | Where | Palette | Part swaps | Scale | Temperament | Weakness change (cue) | Pressure → real basis |
|---|---|---|---|---|---|---|---|---|
| **Tizón** (volcano, sulfur_yellow, aggressive) | flow form | old flow | lava_black | none | ×1.05 | aggressive | none | on dark rock the pale base mantle shows (its lore flaw) → melanic morphs on lava |
| **El Resoplido** (volcano, ash_grey, timid) | ridge form | spine | alpine_dark | large bladder → small bladder (`bulbo`) | ×0.90 | timid | none | cold wind cools the bladder and drops it (lore), so it flies less and walks more → flight loss on windy islands (Darwin's wingless beetles) |
|  | tube form | lava tubes volcano | cave_pallid | none | ×1.00 | neutral | none | closed tubes give no escape by air, so it stands and puffs → flightless island birds become bolder |
| **Sosa** (volcano, sulfur_yellow, timid) | tube form | lava tubes volcano, lava tubes valley | tide_dark | thick keratin → thin keratin (`placa` thin) | ×0.90 | timid | fire: resist → none (no steam rises from its back) | cool tubes away from the vents: the heat armour is not worth growing → costly defences are lost where the stress is absent |

#### Drifters

| Species (base: place, palette, temperament) | Form | Where | Palette | Part swaps | Scale | Temperament | Weakness change (cue) | Pressure → real basis |
|---|---|---|---|---|---|---|---|---|
| **Globo** (sky corridor, sky_pale, aggressive) | plume form **(rare)** | sky plume | sulfur_yellow | none | ×1.10 | aggressive | none | warm thin air over the volcano needs a bigger bladder → lift scales with volume and air density |
|  | sea-fog form | sky coast | fog_grey | dry tunic → wet tunic (`placa` wet) | ×1.00 | neutral | fire: weak → none (its tunic drips) | it rests in sea fog (F8): a soaked tunic does not catch → wet tissue does not ignite; fog-basking beetles and siphonophores hold water films |
| **Alasucena** (valley, meadow_green, timid) | spring form | giant tree spring | cloud_moss | short proboscis → long (`trompa`) | ×0.95 | timid | none | deeper flowers under the giant tree → hummingbird bills match their flowers |
|  | high form **(rare)** | sky corridor, sky plume | sky_pale | `wing_flap` → `wing_vane` (long wings) | ×1.10 | timid | none | lives on air plankton and stays aloft for days → swifts: long wings, life on the wing |
| **Chispilla** (valley spring, cloud_moss, timid) | mist form | giant tree spring | fog_grey | small pads → large pads (`foot_gecko`) | ×0.90 | timid | none | wet smooth bark and dripping moss → torrent frogs carry larger toe pads |

#### Fliers

| Species (base: place, palette, temperament) | Form | Where | Palette | Part swaps | Scale | Temperament | Weakness change (cue) | Pressure → real basis |
|---|---|---|---|---|---|---|---|---|
| **Cegacima** (spine, ash_grey, aggressive) | frost form | tundra nw, frost mesa | frost_pale | none | ×1.10 | aggressive | none | snow below and cold air → white gyrfalcon morphs; Bergmann's rule |
|  | storm form **(rare)** | storm peak | alpine_dark | none | ×1.00 | aggressive | none | UV above 1,500 m (F14) and dark storm cloud → dark-morph raptors in wet, cloudy ranges |
| **Alariz** (spine, dry_bark, neutral) | desert form | desert, canyon | sand_pale | feathered head → bare head (`cresta` off) | ×0.95 | neutral | none | heat, and feeding inside carcasses → bare-headed vultures shed heat through the skin |
|  | cliff form | cliffs headland | tide_dark | none | ×1.08 | neutral | none | gales and sea carrion (F19, F20) → giant petrels: heavy, dark coastal scavengers |
|  | frost form | tundra nw | frost_pale | none | ×1.12 | neutral | none | cold → Bergmann's rule; feathered legs in cold-climate birds |
| **Aceitera** (cliffs headland, fog_grey, neutral) | shore form | south shore | sand_pale | none | ×0.95 | timid | none | flat ground with no ledge to launch from (its lore flaw): lighter, quicker to flee → smaller, flightier birds at ground colonies |
|  | dark form **(rare)** | sea stack | tide_dark | none | ×1.05 | neutral | none | cold, wet stacks → northern fulmars have light and dark morphs by latitude |

#### Sea

| Species (base: place, palette, temperament) | Form | Where | Palette | Part swaps | Scale | Temperament | Weakness change (cue) | Pressure → real basis |
|---|---|---|---|---|---|---|---|---|
| **Sombra de la Marea** (reef, tide_dark, aggressive) | sand-flat form | causeway | sand_pale | none | ×0.95 | aggressive | none | bare sand at low tide → flatfish and rays match sand |
|  | arch form | drowned arch | tide_dark | none | ×1.12 | aggressive | none | deep shade, large prey → morays in caves run larger and darker |
| **Arponera** (reef, reef_mottle, aggressive) | mud form | east bays | sand_pale | none | ×0.95 | aggressive | none | soft mud to bury in → cone snails on sand are paler and smoother |
|  | arch form | drowned arch | lava_black | none | ×1.10 | aggressive | none | black basalt; no light, so the lure matters more → deep and cave forms rely on lures |
| **Sifón** (reef, reef_mottle, timid) | sunken-tube form | sunken tube | cave_pallid | dim lure → bright lure (`lure_lantern`) | ×0.90 | timid | none | dark flooded tube → cave fish: pale, small, with stronger non-visual senses |
| **Corona** (sunken tube, tide_dark, timid) | reef form | reef | reef_mottle | narrow frill → wide frill (`frill_fan`) | ×1.10 | timid | none | stronger tidal flow carries more food → filter feeders grow larger fans in flow |
| **Cuarteta** (reef, sky_pale, neutral) | surge form | drowned arch | tide_dark | none | ×0.90 | neutral | none | surge through the arch tears long arms → jellyfish in rough water are small and thick-belled |
| **Morrudo** (reef, tide_dark, aggressive) | drop-off form | drop off | tide_dark | none | ×1.15 | aggressive | none | colder, darker water at the shelf edge → deeper fish run larger (Bergmann-like depth clines) |
| **Brújula** (south shore, reef_mottle, neutral) | shelf form | south shore | tide_dark | none | ×0.92 | neutral | none | wave shock on open rock → small, flat sea stars on exposed shores |
|  | six-arm form **(rare)** | lagoon | reef_mottle | five arms → six arms | ×1.05 | neutral | none | calm water lets odd bodies live → arm number varies in sea stars; six-armed morphs persist in sheltered bays |
| **Garra marea** (south shore, warn_orange, neutral) | cliff form | cliffs headland | tide_dark | small claws → large claws (`pinzas`) | ×1.10 | neutral | none | Aceitera hunts it here: heavier claws, duller shell → crab claw size tracks predation |
| **Lengua de marea** (south shore, tide_dark, timid) | islet form | islet | salt_white | none | ×0.90 | timid | none | bare pale rock, little algae → limpets match rock colour |
| **Pataosca** (south shore, tide_dark, timid) | wrack form | south shore | dry_bark | none | ×1.00 | timid | none | lives in the kelp wrack line → kelp-coloured isopods and amphipods |
| **Hilachuela** (reef, sky_pale, timid) | ash-water form | east bays | ash_grey | none | ×1.00 | timid | none | water thick with volcanic sediment (F20) → turbid-water fish are pale and silvery-grey |
| **Limosilla** (reef, meadow_green, neutral) | murk form | east bays | ash_grey | none | ×1.08 | neutral | none | too turbid for colour signals: clients find it by touch → cleaner fish lose their stripe signal in turbid water |
| **Aguijuela** (reef, sky_pale, aggressive) | red form | reef | reef_mottle | none | ×1.00 | aggressive | none | red is black under water at night → red deep-reef invertebrates |
| **Rastrón** (south shore, dry_bark, timid) | east-bay form | east bays shore | sand_pale | none | ×0.95 | timid | none | pale tuff sand → beach mice |

**Rare forms (11):** Zancuda islet form, Gusano Ceniza red form, Acechalunas frost form, Hondero butte form, Ojal burnt-band form, Bello-pico islet form, Globo plume form, Alasucena high form, Cegacima storm form, Aceitera dark form, Brújula six-arm form. A rare form is a 100 % collectible only.

**Forms that change a weakness (6):** Lanudo steam form, Merodeador cave form, Espinodo soft form, Ojal dry-wood form, Globo sea-fog form, Sosa tube form. Each moves one modifier one step, is explained by a swapped part, and has a cue the player can read before the fight (combat-roles §3.2: look, behaviour, first hit).

**Forms that fix a flaw their own lore names.** Several lore files say where the base animal shows up badly: Vinagrón "shows pale against salt crust", Tizón is "conspicuous on dark rock", Saltarroca "stands out against pale clay", Pelotero "overheats during peak sun", Espinodo is soft "on meat alone". Their local forms are the island's answer to exactly that flaw, so a player who has read the journal can predict the form before seeing it.

### 2.4 Rules the per-seed checker enforces for forms
These extend atlas §9.5 rule R7 and run in `tools/lore/atlas.py check --seeds N` (AT-5). A seed fails if any rule fails.

| Rule | Checks |
|---|---|
| **V1 swaps** | ≤ 2 part swaps; each names a catalogue part and is on the species' allowed list; no swap removes the species' signature part (the one befriending gives, A205) or a part that is an organ key (atlas §5.1) |
| **V2 scale** | ×0.85-1.15; the old-one flag, not a form, makes anything larger |
| **V3 temperament** | at most one step from the species' base |
| **V4 weakness** | at most one modifier, moved one step (none ↔ weak, resist ↔ none); needs a swapped part that explains it and a cue line; never removes the species' only learnable weakness; never touches an immunity; never creates "very weak" |
| **V5 place** | every place of a form has a habitat the species lives in; the palette is on that place's palette list (AT-5 adds the list per place; the draft JSON does not carry it yet) |
| **V6 readable** | a form differs from the base, and from any other form of its species in an adjacent place, by palette or by a visible part |
| **V7 song** | a form never changes family or motif notes; tempo within ±15 %; tonic follows mass |
| **V8 tier holds** | with the form's scale, temperament and weakness, the species' intended fight tier (A194) does not change; the tier mix of R5 is computed on the forms actually present |
| **V9 the prologue is fixed** | in the valley and its spring every species shows its base form in every seed, so the first 20 minutes teach the same animals (Rondo, Zancuda, Garfio, Espinodo, Babosa) |
| **V10 visible variety** | every site outside the valley shows ≥ 1 non-base form; no site shows more than 60 % non-base forms (the base stays the norm) |
| **V11 rare forms** | 2-5 per seed; each in ≤ 25 % of seeds across the 1,000-seed sweep; rules R1-R6 pass with every rare form replaced by its base |
| **V12 journal** | form names are unique inside a species; a form with a changed weakness or temperament carries its one-line note for the Forms row |

The seed sweep report (atlas §9.5) gains two columns: forms per site and the rate of each rare form.

---

## 3. Food-web gaps
`python3 tools/lore/foodweb.py check` today: 0 errors, 3 warnings [W]. Two were asked about; the third is the same kind and is argued as an exception.

| Warning | Why it matters in play | Proposed fix | Cost |
|---|---|---|---|
| **Sky has plants but no decomposer** | dead air plankton and Globo's shed tunic go nowhere; rule R6 would fail the sky in any seed once the per-seed checker is strict | **3.1 A** a decomposer plant, *Moho de nube*; **3.1 B** later, a small creature, *Barrenube* | A: one flora file. B: one creature through the full pipeline |
| **Suspiro: defended, only decomposers use it** | its toxic berries are a journal lesson (red veins mean poison, F25) with nobody to demonstrate it | **3.2 A** add the edge Alula eats Suspiro (its lore already says so); **3.2 B** later, a specialist, *Tintilla* | A: one food-web line. B: one creature |
| **Hierroflor: defended, only decomposers use it** | none: it should stay uneaten | **3.3** keep, and record it as intended | none |

### 3.1 The sky's decomposer
**A. Habitat fix now: *Moho de nube* (cloud mould), a decomposer plant.**
- A yeast-like mould that grows on dead threads of Plancton de aire and on Globo's shed tunic. Wet clumps get heavy and fall as grey flecks, **sky snow**, most at dusk when the air cools.
- Food web: kind plant, level decomposer, role fungal_decomposer, habitat sky, eats detritus. It clears the warning with no creature art. Alariz keeps eating the fallen detritus on the ground, as the atlas says.
- Play value: the flecks fall under the evening wind corridor, so **a faint grey line on the ground at dusk marks where Globos pass overhead**. That is a track for a creature you cannot reach yet (pillar 4), and a wind-direction cue.
- Real basis: microbes live and feed in cloud water; marine snow carries dead plankton down through the sea.
- Council run: plants go through the food-web slot list, not a concept argument. Add this slot to `plant_slots` in `lore/foodweb/primigenia.draw.json`, then run `python3 tools/lore/council/foodweb.py flora` (resumable; it only drafts the new slot):
  ```
  {"slot": "P09", "level": "decomposer", "role": "fungal_decomposer", "habitats": ["sky"], "hint": "Moho de nube, a cloud mould: a yeast-like decomposer on dead air-plankton threads and on Globo's shed tunic in fog banks (F4 dense air holds it up, F8 fog feeds it); wet clumps fall at dusk as grey flecks under the evening wind corridor and mark it on the ground. Dries and stops growing in clear dry wind (F19). Real basis: cloud-water microbes, marine snow. No numbers."}
  ```

**B. Later, a swing species: *Barrenube* (cloud-sweep), a creature brief.**
- A thumb-sized flier that lives on Globos: it eats dead zooids, shed tunic and the mould, and keeps the tentacles clean. A cloud of them around a Globo means the Globo is sick or shedding.
- Food web: creature, decomposer, detritivore; habitats sky and cliffs (it roosts on ledges in gales); eats detritus and moho_de_nube; eaten by Chispilla. Globo does not eat it (it is the cleaner).
- Family: Drifters (a fourth member, swing). Voice: a swarm wing hiss; head draft `L R'`.
- Play value: follow a Barrenube swarm at dawn and it leads to a Globo's fog-bank roost; a Globo with no sweepers is weak (a readable cue for the fight or the ride).
- Real basis: whale lice and remoras; the moths that live in sloth fur; cleaner shrimp.
- Concept line (`got.py species "<concept>"` derives one species around a concept; never run two council processes at once):
  ```
  python3 tools/lore/council/got.py species "Barrenube: a thumb-sized flying detritivore that lives its whole life on and around Globo, the gas-bag drifter of Primigenia's sky. It eats dead zooids, shed tunic and cloud mould, cleaning the tentacles; it roosts on cliff ledges in gales (F19) and rides the evening wind corridor with its host. Level decomposer, role detritivore, habitats sky and cliffs, eats detritus and moho_de_nube; Chispilla eats it. Pressures: dense air makes small flight cheap (F4); a host that sinks when fouled. Skills to derive: a cleaning station on the host, a swarm that thickens around a sick Globo, a dawn flight back to the host's fog-bank roost. Weaknesses to derive: gales scatter it, it starves away from a host. Observe cues and one journal line per chain. Real basis: whale lice, remoras, sloth moths. No numbers (A102)."
  ```

**Recommendation:** run A now (it is the cheap fix and gives a track on the ground); queue B behind the alpha with the atlas's other after-v1 council proposals.

### 3.2 Suspiro
**A. Edge fix now: Alula eats Suspiro berries.** Suspiro's own lore says "Birds like Alula disperse seeds via fruit", and both live in the forest; only the food-web edge is missing.
- Change: add `suspiro` to Alula's `eats` in `lore/foodweb/primigenia.json` (Alula is an omnivore and seed disperser, so the level check passes), then `foodweb.py apply`.
- Lore touch for Alula (one chain, through the council): it swallows the berry whole, passes the seed in minutes and wipes the sticky seed onto a branch. The berry's poison is in the skin; a creature that chews it is poisoned. That is the journal lesson: **the same berry feeds the animal that eats it the right way**.
- Suspiro's lore also contradicts itself on Albinos ("Albinos avoid the plant" against "Albinos can resist the poison"). Albinos's own file says it lacks detox enzymes and dies of toxic plants, so **avoid** is right; the council pass should drop the "resist" line.
- Real basis: mistletoe and the mistletoebird; waxwings and toxic berries.
- Concept line (a chain for an existing species):
  ```
  python3 tools/lore/council/got.py species "Alula, new chain: berry carrier of Suspiro. Alula swallows the red-veined, alkaloid-skinned berries of the canopy parasite Suspiro whole, passes the sticky seed within minutes and wipes it onto a branch, planting the next Suspiro (F24 one biochemistry, F25 red means poison, F27 island radiation). Pressure: fruit is scarce in the fog season, and a berry nobody else dares eat has no competitors. Skill to derive: a short poison tolerance after feeding. Weakness to derive: it is sluggish for a while after a berry meal; a chewed berry poisons it like anyone else. Observe cues: it wipes its vent on a branch; a row of Suspiro seedlings along one perch. One journal line. Real basis: mistletoebird, waxwings. No numbers (A102)."
  ```

**B. Later, a swing species: *Tintilla*, a specialist that wears the poison.**
- A hand-sized canopy browser that eats Suspiro leaves and berries, stores the alkaloids in its skin and turns red-purple (the plant's own warning, F25). It is slow and unafraid. Mantohoja's red-leaf form (§2.3) copies it.
- Food web: creature, primary_consumer, browser; habitat forest; eats suspiro and nieblon; eaten by Aguijón (immune to venom, and here tolerant) and, once, by any young predator that has not learned.
- Family: Canopy (an eighth member, swing). Voice: a leaf-rasp tick; head draft `S R`.
- Play value: eating a Tintilla carcass poisons you (diet fact learned the hard way); a bonded Tintilla lets you rub its skin for a short venom resistance, the same trick Hondero's lore gives it with red-veined leaves.
- Real basis: monarch caterpillars on milkweed; mistletoe-feeding *Delias* butterflies; poison frogs that get their toxin from diet; birds that rub ants or millipedes into their feathers.
- Concept line:
  ```
  python3 tools/lore/council/got.py species "Tintilla: a hand-sized, slow canopy browser of Primigenia's west forest that feeds on the parasitic shrub Suspiro. It stores the plant's alkaloids in its skin and turns red-purple, the island's honest poison colour (F25, F26); high oxygen pays for the detox (F5). Level primary_consumer, role browser, habitat forest, eats suspiro and nieblon; Aguijon eats it. Pressures: a defended plant nobody else uses; canopy predators that learn by one bad meal. Skills to derive: a skin toxin that punishes a bite, a warning display. Weaknesses to derive: slow and visible; off Suspiro its colour and poison fade within days. Observe cues and one journal line per chain. Real basis: monarch and milkweed, Delias butterflies on mistletoe, diet-derived toxins in poison frogs. No numbers (A102)."
  ```

**Recommendation:** make the edge fix A with the next lore commit; queue B with Barrenube.

### 3.3 Hierroflor stays uneaten, on purpose
Hierroflor is the nickel-storing rosette that grows on the meteor's debris [L]. Its uneaten violet-red patches are **the visible trace of the ejecta ray** (§4.3 B24). If anything grazed it the trail would break. Real basis: nickel hyperaccumulators are avoided by almost all herbivores. Proposal: add an `uneaten_by_design` note for it in the food web (as `no_predator` does for Coloso) so the warning stops and the reason is on record. Its web habitat is `highlands` only; if the ray of §4.3 is accepted, AT-0 adds `meadow`, `canyon` and `tundra` for the shard patches (it stays uneaten in all of them).

---

## 4. The story bible
### 4.1 The rules of telling
- **No dialogue and no narrator** (A195). The only words are journal lines (A22), a few per beat, written as the creature's own field notes.
- **Every beat is a thing in the world** that the player can miss, find late or find out of order. No beat is a gate (A201, growth §3.2).
- **Sound first.** A beat is usually heard before it is seen: the thick air carries low sound far on still dawns [F4].
- **The camera is taken only three times:** the pass reveal, an old one's entrance (2-4 s, A196) and the ending (atlas §11).
- Each beat below gives **where**, **when** (the body stage at which the main path meets it), **what you see and hear**, and **what it means**. "Journal" is the proposed line, a draft for the owner.

### 4.2 What is true underneath (designer's notes, never stated in the game)
| When | What happened | Fact |
|---|---|---|
| ~900 million years ago | the first capsule fell into the ocean and started all life (the cell stage) | F22 |
| 1.2 million years ago | the island rose; a few founders rafted, swam or flew in and split into today's species | F7, F27 |
| ~12,000 years ago | the second arrival: a ~40 m iron-nickel body with a second, smaller capsule made the crater; five shards fell along one ray that runs north and bends east to the frost mesa | F22 |
| since then | the crater **hums**, very low, on still dawns. Animals that hear it turn toward it. Over thousands of generations each species' call settled into its own band around that hum (real basis: the acoustic niche hypothesis, where species in one soundscape divide the bands). That divided chorus is **the Low Song**. One band stays empty | proposal, owner question 6 |
| some thousands of years ago | **the lone singer**: one small animal with a large braincase learned the others' voices, walked the island and sang at the crater. Nothing came, because it had befriended nothing; it had only listened. The giant tree has since grown over one of its bones | proposal |
| every generation | old and solitary animals of many species walk to the crater at the end of their lives and lie down facing the hum: **the fossil ring**. Each came alone | proposal |
| 400 years ago | the last eruption: a lava flow cut the west forest; ash buried and kept the ring's older bones | F7 |
| now | you hatch in the valley whose south-east wall is the crater's rim | A197 |

- **What the second capsule did stays the stage's mystery** [F22]. The game shows only that the crater answers the empty band, and that something in the player's lineage can fill it.
- **"Low" means two things, and both are physical.** Low sound is what the island's air carries farthest [F4], and the lowest voices belong to the largest and oldest animals (pitch falls with body mass, audio §4.1). So the island's memory sits in its lowest octave, and the old ones are its keepers without being its gate.

### 4.3 The beats
**A. The Low Song frame**

| # | Beat | Where | When | You see and hear | It means |
|---|---|---|---|---|---|
| B1 | **The hum at hatching** | the nest, valley centre (0, 0) [T] | S1, first seconds | Fog. Siblings beside you. One long low note comes through the pass to the east; the fog on the grass shivers with it. Nothing visible makes it | something old is out there. *Journal: "A sound I feel in my feet. East."* |
| B2 | **The first "?"** | the valley rim | S1, first 5 min | a short call from above the wall, a direction ripple on the ground, no animal; the journal opens a page with an arrow | there is more to meet than you can see |
| B3 | **The first dawn chorus** | the lip of the pass, looking east and north | S2, the first dawn past the pass (~0:25) | voices start one after another from every direction, each in its own band: grazer hums low to the north, a hiss from the desert, ticks from the forest edge, the old ones under everything. No camera cut; ripples show directions; 6-10 "?" open at once [S] | the island is alive and every voice can be learned |
| B4 | **The empty line** | the journal's song book; any dawn | noticed by S3-S4 | the song book lists ten family lines and, under them, one line with no name and no notes. In every dawn chorus there is one band where nobody sings; when the player sings there, nothing answers yet | a voice is missing, and it could be yours |
| B5 | **The island fills in** | every site | all stages | each motif learned adds that species' line to the site's ambient bed [growth §3.2]: a site you know sounds fuller than one you just entered | understanding is audible; you can hear how much of a place you know |
| B6 | **Low is old** | anywhere, at dawn | from S2 | the deepest call of each dawn comes from a different far place on different days and is always the slowest. Followed, it leads to an old one (§D) | the oldest animals hold the bottom of the song |

**B. The lone singer and its four bones**
Each bone is a fossil node [growth §3.2]. Inspecting one plays **one note** and writes one journal line. The four notes are **M, S, L, R**: a rising line that stops on *re* and never comes home. Bones 1-3 are where the growth loop put them; bone 4 moves a little (see the note under the table).

| # | Beat | Where | When | You see and hear | It means |
|---|---|---|---|---|---|
| B7 | **Bone 1: the skull** | the first fossil bed past the pass, in the lee of the east ridge by the pass gorge [T §2.6] | S2 | among big grazer bones, one small skull with a braincase too large for it. It rings *mi* when touched | someone small and clever came this way. *Journal: "A small skull with a big braincase. It sang alone."* |
| B8 | **Bone 2: the jaw in the gorge** | the canyon's echo gorge, on a ledge below the rim [T: canyon (1210, −2465) → (4465, −2280)] | S4 | a jaw and throat bones set on a ledge that faces the long axis of the gorge. It rings *sol*, and the gorge returns it three times, each softer. Sing *Echo* here and the ledge shows as a hollow before you see it | it stood here to hear its own voice come back: it was practising. *Journal: "It stood where the rock answers."* |
| B9 | **Bone 3: the hand in the roots** | the giant tree's roots at the spring hollow (−3115, −790) [T] | S5 | hand and arm bones high in the root mass, with the root grown around them; old claw scars run up the trunk above, long healed over. It rings *la* | it climbed too, and it was here before the tree was this big: all this was long ago. *Journal: "The tree has grown around it."* |
| B10 | **Bone 4: the last steps** | the sill of the crater's south-east breach, facing in [T: crater (180, 480)] | S6 | ribs and legs, laid out toward the crater's centre as it fell or lay down, 300 m short. It rings *re*. The four notes now play in order on the lane bar and stop | it was going home to sing and did not finish. *Journal: "Four notes. It wants a fifth."* |
| B11 | **The singer itself** | the crater's centre | the ending | §4.4 E3 | it had no herd; you do |

- **Bone 4's place.** The growth loop put it "on the crater's ejecta ray". The ray runs north (§C), while the S6 approach comes from the south shore through the breach, so this draft moves the bone to the breach sill. Still [S].
- **Missed bones are allowed.** A bone not found leaves a silent gap in the line at the ending; the song can still be finished (§4.4 E4).

**B2. The fossil ring at the crater**
The crater is beside the valley and is never closed: a curious player can walk into it in the first hour. Before the gate is met the ring is silent, and that silence is the beat.

| # | Beat | Where | When | You see and hear | It means |
|---|---|---|---|---|---|
| B12 | **The ring from above** | the crater floor (180, 480) [T], seen from the crown of the giant tree (faint, S5), on the first glide, and clearly from a Globo (S6) [growth §2.2: "the crater ring from a Globo"] | S5-S6 | a circle of pale specks about 120 m across [S] on the dark crater floor, with one speck alone in the middle. From the ground it is only scattered bones; the circle shows from the air | there is a pattern at home that you could not see while you lived beside it |
| B13 | **The one that walks in** | any trail toward the crater's breach; then the ring's outer edge | once, between S3 and S5, at a dawn when the player is within 400 m [S] | an old, grey animal of a species you know (your first befriended species if it is a grazer) walks alone at dawn, against its herd's direction, and does not flee from you. On your next visit it lies at the ring's outer edge, its head toward the centre. Scavengers come as they would anywhere (A198) | the ring is still being made, one animal at a time, and each one comes alone |

- **An early visit** (any stage): old bones of many species, every skull turned to the centre; the small skeleton in the middle; the mound. Singing here returns nothing but the bowl's own echo. The journal writes one line the first time: *"Bones, all looking the same way."*
- **The ring is read twice:** once as a puzzle (B12, B13, the early visit) and once as an answer (the ending, §4.4 E2-E3).

**C. The arrival: the crater, the ray and the shards** [F22]

| # | Beat | Where | When | You see and hear | It means |
|---|---|---|---|---|---|
| B23 | **The rim on the skyline** | the crest that the valley's south-east wall shares with the crater's rim [T] | S1, from the nest | a wall too even and too round among ragged andesite; at dawn the fog pours over it into the valley | home was made by something that fell |
| B24 | **The violet-red ray** | from the rim north across the knoll chain and the herd ridge, then bending north-east past the canyon's head to the frost mesa [T §2.6] | S2 onward | patches of **Hierroflor**: low violet-red rosettes that nothing grazes [L], in a broken line a few metres wide. From any rise you see the next patch. Rondo trails bend around them | a line of poisoned ground points away from home; follow it and it also points back |
| B25 | **The five shards** | see the table below | S1 (seen), S4-S5 (passed), one detour | dark, pitted iron bodies half sunk in tuff, each in a ring of Hierroflor, each with rub marks from animals. **Sing a family phrase within 15 m and the shard hums the cadence back an octave down, then holds the empty band's note for 2 s** [S] | the song and the thing that fell are tied; the shard knows the note nobody sings |
| B28 | **The flare night** | anywhere; best from high ground | once, on the first night after the third phrase is learned | aurora over the island [F10, F14]; every shard glows dull red and hums without being sung to; the animals go quiet for a minute; the evening star hangs over the sea [F12] | the sky is part of this, and it is the next question (the A92 glimpse) |
| B29 | **The mound** | the crater's centre, beside the singer | the ending | a low dome of fused tuff with one lip of dark metal showing, the same iron as the shards. It is never opened. The crater's hum comes from under it | the answer is under your feet and stays there |
| B30 | **The older hum** | the reef drop-off, head under water [T: south of the shelf] | S6; pays off after v1 (the trench) | below the sea family's pulses, a second hum far deeper than the crater's, from the trench. No shard and no animal answers it | this was not the first arrival [F22: the first capsule fell into the ocean] |

Shard places [S, site brief; coordinates approximate, T]:

| Shard | Where | Ring | Met at | Note |
|---|---|---|---|---|
| 1 | on the crest shared by the valley's south-east wall and the crater's rim, about (200, 190) | 0 | S1 seen from the nest; reached at S5 with grip arms, or from the crater side | the first thing on the skyline that is not rock |
| 2 | a saddle of the knoll chain north of the valley, about (250, −700) | 1 | S2-S4 | Rondo trails split around it |
| 3 | a saddle of the herd ridge, about (450, −1300) | 1 | S4 → S5, on the way from the canyon west to the notch | the herds cross here; the shard is polished on one side |
| 4 | the canyon's head by the canyon river, about (900, −2300) | 2 | S4, with bone 2 and *Echo* | the largest; the gorge carries its hum for a long way (growth §3.2: "the shards hum back to a phrase") |
| 5 | the south-east foot of the frost mesa's strata face, about (1070, −2800) | 3 | detour | half in ice; near the glacier heart's site (A87) |

The ray is one curve: north from the rim, then bending east of north to the mesa. It crosses the leg of the main path that runs from the canyon back west, so shards 2-4 are met without a detour.

**D. Old ones: the giants are old animals** (A201, atlas §4.2)
An old one is not a monster. It is one very old animal of a species the player already knows, larger (×1.8-2.5 [S]) because many of the island's animals keep growing all their lives and the rich air lets large bodies work [F5, F27]; the size itself is the allowed stretch (A91). Each sings its species' motif an octave down. Each has a page in the journal under its species. None is ever a gate.

| # | Old one | Where and when | You see and hear | It means |
|---|---|---|---|---|
| O1 / B14 | **the old Coloso** (every seed) | stands in the notch of the pass, east of the valley; S1 heard, S2 met | the hum of B1 is its hum. Scarred flanks, one broken tusk-plate, alone. It answers *Low step* by turning to follow (A204) | it was cast out, and it still sings the herd's song to nobody |
| O2 | the great worm (Tragarenas) | the mega-dune (3440, 975) [T], which moves a little each day; plumes at dusk | the dune itself booms as it slides (real dunes boom at 70-105 Hz); the sand ripples in a ring before it rises | the ground has a voice older than any herd |
| O3 | the old Atalaya | the cliff top by day; the headland (−3395, −2510) at dusk | a broken pillar on the skyline that turns its head; ring scars of a worm's mouth on one leg. Its dusk howl gets no answer | it once crossed the desert: the old remember routes no herd uses now |
| O4 | the lantern Globo | leads the evening corridor, larger and brighter | the first light in the dusk sky that is not a star; the other Globos follow its turns | the sky has an elder, and it can carry a whole pack (atlas §4.2) |
| O5 | Hondero Mayor | the canyon, near the Oklo alcove | boulders crack before it is seen; around the alcove it has piled stones into cairns over years (chimps build such piles) | something here is worth guarding, and it has been guarded a long time |
| O6 | Cierzo Blanco | the frost mesa's rim (1070, −2930) at dawn | white with age; its breath plume is visible from the canyon floor; frozen carcasses along its route | the cold keeps what it kills |
| O7 | Cegacima Madre | circles the storm peak before each evening storm | one wide cross in the sky that starts to circle about 20 min before lightning [S] | weather can be read off a living thing |
| O8 | Tizón Viejo | walks the 400-year flow at night | a dull glow moving down black rock; glands fused pale with age [L] | it may have seen the eruption (a stretch, A91; the Greenland shark lives about 400 years) |
| O9 | Gran Sombra | crosses the causeway at spring low tide; may sit in the drowned arch | a long shadow in the shallows beside the wading Coloso herd; it never strikes the herd | the tide sets the island's calendar, and even hunters keep it |
| O10 | the old Garfio | the valley rim at night, in some seeds | the first enemy's ragged call, slower and an octave down, above your first nest | your first enemy grew old too |

| # | Beat | Where | When | You see and hear | It means |
|---|---|---|---|---|---|
| B15 | **The herd answers** | the islet (370, 4790) [T], or the south shore when the herd wades | S6 | the herd hums the same figure as the exile at the pass. Sing *Low step* near it: the herd stops, turns north toward the pass and hums back. If the exile lives, at the next spring low tide it is seen walking the south downs toward the causeway [S] | some things that were broken can be answered |
| B16 | **An old one passes your nest** | any nest on an old one's route | any stage, if you have not understood its species | its dawn call close by; it walks past and does not stop (A88 (4) as a reminder) | the world keeps its own routes; you built on one |

**E. The land and its migrations**

| # | Beat | Where | When | You see and hear | It means |
|---|---|---|---|---|---|
| B17 | **The worn trails** | the saddles of the herd ridge, 1.1-1.4 km north of the valley [T §2.6] | S2 | paths cut knee-deep into the turf, with dung, Pelotero balls and a Trampero pit where the trail narrows. At dawn Rondos file through; Zancos cross higher | the herds were walking here long before you; predators know the trails too |
| B18 | **The crossing** | the causeway to the islet [F13] | S6; every 4th in-game day at spring low tide [atlas §6.3] | the Coloso herd wades in line, calves inside, humming a slow *S D*; Bello-picos ride their backs; Gran Sombra's shadow keeps pace | the tide is a clock that the largest animals obey |
| B19 | **The evening corridor** | the sky over the valley, the coast and the volcano's flank; about 18 km a lap [T] | seen from S1; ridden at S6 | Globos cross the skyline at the same hour every evening, lit from below by the sunset [F17]; grey sky snow falls under them (§3.1) | there is a road you cannot walk yet |
| B20 | **The lick road** | desert, from the spring line to the salt licks | S3 | a pale path over the tuff with rubbing posts polished by Odrero flanks [L], and a Trampero cone beside each lick | water and salt decide where everything walks in the dry east [F23] |
| B21 | **The lights go in** | the mouth of the sunken lava tube, south shore | S4-S6, the evening before a spring tide | a line of small belly lights files down the rocks into the tube: Ecolumbres going to lay [L] | even the cave animals keep the moon's time |
| B26 | **The burnt band** | the 400-year lava flow through the west forest [F7] | S5 | a black road of rock with silver snags; dark forms of forest animals on it (§2.3); the Ojal are gone from here and gathered at the giant tree | the volcano decides who lives where |
| B27 | **Regional forms** | first at the desert edge | S3 | a sand-pale, long-eared Garfio where the valley's was brown; the journal adds a second sketch under the same name | the island shapes its species, as it shapes you |
| B22 | **Cousins** | every nest you left (A13, A145) | from S3 | a small village of your older form at each old nest, using the trails you made; they sing your first motif | your own line is now part of the island's map |

That is **30 beats** (B1-B30; the numbers are ids, not an order) and **10 old-one pages** (O1 is also B14).

### 4.4 The crater ending, beat by beat
**Gate** (A204): 30 species understood and any 5 of the 10 family phrases. Old ones, legendary organs, rare species, singer bones and the body stage are never needed.
**Who comes** (pillar 1: a fighter's ending is as full as a befriender's):

| Your relation to the species | Where it stands |
|---|---|
| befriended (bonded at any time) | comes down to you, inside the ring |
| motif learned by observing or out-singing | comes to the fossil ring and stops there |
| understood, no motif (the kill path's facts) | watches from the rim |
| never understood | not seen; a few call from beyond the rim, and the journal opens a last "?" |

| Step | What happens | Control |
|---|---|---|
| **E0 The pull** | from the first dawn after the gate is met, the crater's hum is audible at dawn from anywhere on the island, in the empty band. No marker. The journal's empty line shows a faint pulse | yours |
| **E1 The approach** | through the south-east breach, past bone 4. Hierroflor thickens. Wind noise falls away inside the bowl; the ambient bed thins to almost nothing. Your pack follows and goes quiet | yours |
| **E2 The fossil ring** | the ring of old bones (B12, B13): many species, many sizes, some under ash, every skull turned to the centre. As you pass a skeleton whose family phrase you know, it rings that cadence once, very softly. *Journal: "They all came. Each one alone."* | yours |
| **E3 The lone singer** | at the centre, beside the mound (B29): a small skeleton with a large braincase, curled, facing the mound. No ring around it, no pack bones near it. The four bone notes you found play in order (M S L R); missing ones are silent gaps | yours |
| **E4 The fifth note** | Tab: song mode. The lane bar shows the four notes hollow and one empty slot. You sing them and end on **D**, the home note. Any timing counts; the fifth note is the only one that matters. The ground answers one octave down: dust on the tuff jumps into ripple patterns (sand on a struck plate does this), and the nameless line in the song book takes its first notes | yours |
| **E5 The phrases** | you sing your family phrases, in any order. After each one the crater repeats its cadence low, and that family is **heard first** (calls from the directions of their sites, in order of distance), then **seen** on the rim skyline, then descends. Five phrases complete the gate; every further phrase you know brings its family too | yours; each arrival takes 5-8 s [S] |
| **E6 Arrival order** | inside each family, species arrive in the order you befriended them, your first friend first (for most players a Rondo). Regional forms you met arrive in their own colours. Small species arrive as swarms and flocks | yours |
| **E7 The old ones** | old ones you befriended come last and sing lowest. Old ones you only met call once from their far places, on time, and stay there. **The exile:** if you answered the herd (B15) and the old Coloso lives, the Coloso herd comes in through the south-east breach and the exile walks down from the pass side to meet it; the two hums join. If you killed it, the herd comes and leaves one gap in its line | yours |
| **E8 The cousins** | over the rim behind you come your own older forms, one group from each nest you left, oldest form first (A13, A145). They sing your first three notes | yours |
| **E9 The whole song** | every family sings its cadence in its own register, lowest first, until all the lanes are full from the Coloso's 26 Hz to the smallest tick. Your pack sings in the empty band with you (with *Harmony*, in two voices). The fossil ring rings with it | camera starts to rise; you can still sing |
| **E10 The new note** | the hum under the mound rises one step to **a note that is not on any lane**: the seventh degree, which the game's voice has never had (loop-lab §4.1 leaves it out on purpose). Every animal stops. Your creature alone answers it. A stretch, marked (A91) | none (the clip, ≤ 20 s) |
| **E11 The herd** | the camera lifts over the crater: the animals stand in one shape around you, no longer in families. Dawn fog pours over the rim into the valley; every nest you made is in view, each with its cousins. The inner planet stands low beside the rising sun [F12] | none |
| **E12 After** | the Band stage begins (A1): you are the voice a herd follows. Whether the island stays open to walk after the ending is owner question 8 | n/a |

Clip budget: the atlas gives 45-60 s for the ending clip; E9-E11 are that clip. E0-E8 are play, about 10-14 min [S] inside the atlas's 15 min for the site.
Night and day: the gathering works at any hour. If the first note is sung outside dawn, the arrivals run through the night (night species first), and the clip's last shot is the next dawn (the atlas allows an hour override in a clip).

### 4.5 Planet facts: checks and conflicts
The beats above use F4, F5, F7, F8, F10, F12-F14, F17, F19, F20, F22-F27 as written. Conflicts found, none of them created by this file:

| # | Conflict | Where | Proposed fix |
|---|---|---|---|
| C1 | **Island size.** F7 says the island's "visible top" is 3.6 km across on an 8 km base; A200 and topography rev 3 make the island 8.3 × 8.5 km | F7 against A200 | amend F7's claim as A199 added F28: "visible island about 8.4 km across over a wider submarine base"; the 2,050 m canon height stays (791 m on the A99 scale) |
| C2 | **The start valley's position.** F8 and F18 call it "the east start valley" and "the east meadows"; A197 puts the valley at the island's centre with its pass to the east | F8, F18 against A197 | reword to "the central valley, in the lee of the spine"; the fog-trap and rain-shadow reasoning still holds |
| C3 | **"Fossils" 12,000 years old.** The fossil ring and the singer can be no older than the crater [F22]; bone that young is not mineralised | atlas §10, growth §3.2 | keep "fossil node" as the game term; journal lines say "old bones"; the ash of older eruptions and of the last one [F7] is what kept them |
| C4 | **The flare night.** F10 gives X-class flares once per 40 years; the atlas stages one in every playthrough | F10 against atlas §10 | keep it, marked as this generation's flare (a coincidence allowed by A91); a seed may place it on a different night, never before the third phrase |
| C5 | **Crater rim height.** F22: a 25 m rim (10 m on the A99 scale); topography: rim 90-105 m over a 56 m floor, 34-49 m | F22 against T §2.4 | the rim doubles as the valley wall; either raise F22's rim or note that the valley side is built up by older tuff. Topography's owner decides |
| C6 | **The month.** F6's 29.7 d and 450,000 km disagree by 9 % (the validator's known warning) | F6 | no story effect; the tide calendar is squeezed to 4 in-game days anyway |
| C7 | **Old ones' ages.** Tizón Viejo "may have seen the eruption" implies about 400 years | this file | marked as a stretch (A91) with a real analogue; nothing depends on it |

---

## 5. The field-guide entry
One template for the A202 info card (top left, while a creature is looked at or targeted) and the AT-3 journal page. The card shows a subset of the same entry. Unlock rules are the atlas's (§8.1) and are not changed; this section fixes **which facts exist, where their text comes from, and what this bible adds** (family, voice, forms, the real-biology line).

### 5.1 The facts
"Counts" marks the five facts that make a species **understood** (A204).

| # | Field | Shown as | Source of the text or value | Unlocks when (atlas §8.1) | On the card | Counts |
|---|---|---|---|---|---|---|
| 1 | **Name** | species name; "Unknown species" before | lore `name` | in view within 25 m for 1.5 s, or contact | yes | |
| 2 | **Sketch** | pencil portrait; silhouette "?" before | portrait render + sketch shader (AT-3) | with the name | no | |
| 3 | **Call** | waveform, direction arrow, hour first heard | call event (AT-4) | first heard | no | |
| 4 | **How you met** | one line: day, place, what happened | first-met record in C (AT-1) | first contact, written once | no | |
| 5 | **Habitat** | biome icons + hours active | food-web `habitats`; lore `niche.active` | seen at its den, or in 2 spots ≥ 100 m apart | no | ✓ |
| 6 | **Diet** | carnivore / herbivore / omnivore / scavenger + "eats: …" names you have witnessed | food-web `level`, `eats` | seen eating, or you ate its carcass | yes | ✓ |
| 7 | **Temperament** | timid / neutral / aggressive | atlas data; the form's override (§2) | it reacts to you within 20 m | yes | ✓ |
| 8 | **Behaviour** | its signature skill in one line, plus the lore journal lines unlocked so far | lore `chains[].skill.name`, `chains[].journal.en` | you witness an `observe` cue within 30 m, or it is bonded | no | ✓ |
| 9 | **Weakness** | one hint icon and line, never a table (A203) | combat-roles §3.2 row; lore `chains[].weakness` for the line | first weak hit, its readable cue, or a bonded packmate | yes (icon) | ✓ |
| 10 | **Friendship** | trust ring 0-60, "Bonded", "In your pack" | C social state | always, once named | yes | |
| 11 | **Family** | family name and its line in the song book; "?" until a motif is known | `lore/songs/families.json` | first motif learned (the cadence inks in at the second) | no | |
| 12 | **Voice** | how it makes sound, and "heard from far / from close" | `families.json` `voice`, `carry` | with the call | no | |
| 13 | **Motif** | notes on the lane bar, a play button; hollow glyphs for lanes you lack | `families.json` `motif` (per seed) | befriend, observe or out-sing (never by killing) | no | |
| 14 | **Eaten by / eats** | small portraits of species you have seen in the act | food-web edges | each edge when witnessed (A198 hunts) | no | |
| 15 | **Sign** | track, dung, bed or trail sketch | lore `observe` cues tagged as sign (new tag, AT-3) | found before or after the animal | no | |
| 16 | **Gives** | the signature part (on bond) and parts seen dropped | parts tables (A205) | when received or seen | no | |
| 17 | **Forms** | one small sketch per regional form seen, with its one-line reason | `lore/variants/primigenia.json` `form`, `pressure` | each form seen | form name on the card | |
| 18 | **Why it is so** | one line of real biology | lore `plausibility.analogues`, rewritten short by a writer pass | when the species is understood (the reward for finishing the page) | no | |
| 19 | **Old one** | a sub-page: scars, route, hour, how you met, its deep motif | atlas §4.2 data | first close contact | "Old one" badge | |
| 20 | **Rare** | a small mark on the entry | presence class | with the name | no | |

- **Card order** (top to bottom): name and form · diet · temperament · friendship · weakness icon · "✓ understood" · "Old one" badge. Seven lines at most; an unknown fact reads "?".
- **Journal page order:** sketch and name · how you met · the five counted facts · behaviour lines · family, voice and motif · eats and eaten by · sign · gives · forms · why it is so.
- **Words budget [S]:** each line ≤ 90 characters in English; a full page ≤ 12 lines of text, so it reads in under 20 s.
- **Two lines a species never shows:** numbers (no health, no damage; A203) and anything the player has not witnessed.
- **No fact row for kills.** The kill path fills diet (carcass) and weakness (first weak hit) and can fill all five counted facts, but never the motif (A204).

### 5.2 A filled entry (Rondo, all facts learned)
| Field | Entry |
|---|---|
| Name, sketch | **Rondo** · pencil portrait, throat sac inflated |
| Call | low hum · first heard to the east at dawn |
| How you met | Day 1, the valley: it hummed and my siblings answered. |
| Habitat | meadow, spring · dawn and dusk; bunches in fog |
| Diet | herbivore · eats: paja dulce, perlilla |
| Temperament | timid |
| Behaviour | **Long hum**: draws the herd together and calms it. · *"Fog takes the light; they answer with a note you feel in your feet."* · *"Its gifts ripen in its throat before they are given."* |
| Weakness | a high whistle turns the nearest adult (it hears a calf in trouble) |
| Friendship | In your pack |
| Family · voice | Grazers · a throat-sac hum, heard from far |
| Motif | M S M · S D (the last two notes inked as the grazers' cadence) |
| Eaten by / eats | Garfio (seen), Espinodo (seen), Ojal (?) |
| Sign | a ring of flattened grass where the herd slept; dried fruit strips on warm rock |
| Gives | its signature part on first bond |
| Forms | valley form · ridge form: longer ears, paler; open ground · spring form (?) |
| Why it is so | Elephants and howler monkeys also call low to stay together when they cannot see each other. |

### 5.3 What each species' lore file must hold for the template to fill
Every field above already has a source except four. These are the only lore additions this bible asks for (no numbers, A102):
1. a **sign** tag on one or two `observe` cues per species (tracks, beds, dung, feeding marks);
2. a short **why** line per species, cut from `plausibility.analogues` by a writer pass (weak models may draft; Claude audits);
3. **mass** for the 34 species whose lore gives none, as a size class if not a number (it sets the tonic and the carry, §1.1);
4. **Brincaniebla**'s missing habitat, diet and body text.

---

## 6. Open questions for the owner (recommended default in bold)
1. **How a phrase is built.** **Head of one species + head of another + the family's fixed 2-note cadence, 6 notes, so each player's phrase is their own;** the alternative is one fixed phrase per family that every player sings the same.
2. **Core list.** **Add Saltarroca, Merodeador and Zancuilla to the atlas's 32 bold names (35 core).**
3. **The ending needs a 5-note voice in practice** (only 3 families sing on 3 notes). **Accept it and let the checker guarantee two sources of a voice organ in rings 0-1 (rule S7).**
4. **The sky's decomposer.** **Run the *Moho de nube* flora line now; queue Barrenube as an after-v1 swing species.**
5. **Suspiro.** **Add the Alula edge now and drop the "Albinos resist" line; queue Tintilla as an after-v1 swing species. Record Hierroflor as uneaten by design.**
6. **The truths under the story** (§4.2): the crater hums in the one band no species sings; the singer was a small animal of no living species that listened but befriended nothing; the ring is thousands of years of animals that came alone; the mound is never opened. **Accept as the designer's notes, never stated in the game?**
7. **The new note at the end** (E10): the first seventh-degree note in the game, as the sign of what the second capsule gives. **Keep, marked as an A91 stretch.**
8. **After the ending:** **the island stays open to walk with the herd around you until the Band stage exists;** the alternative is a hard cut to credits.
9. **If the player killed the old Coloso:** **the herd still comes, with one gap in its line; no penalty.**
10. **Planet-fact patches C1, C2 and C5** (§4.5): **amend F7, F8 and F18 as A199 amended the canon for the dune sea; leave C5 to the topography's next revision.**
