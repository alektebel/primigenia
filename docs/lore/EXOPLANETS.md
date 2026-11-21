# Exoplanets batch (L-EXO40): draft

Status: **draft, Step 1** (Opus picked the planets and wrote the seeds; the council has not run). Step 4 will add the species count and the verdict per world.

Data: `lore/exoplanets/exoplanets-40.json` (NASA Exoplanet Archive `pscomppars`, retrieved 2026-11-21T13:44Z, plus papers checked against Crossref/arXiv). Seeds: `tools/lore/council/worlds_seed.json` (ids `exo_*`, batch 2, paused until Codex's Step 2). Method: `lore/rules/derivation.md`.

Every biochemistry entry below is a **speculative candidate**: the council derives the real answer and may reject it with a reason. `?` = not in the archive (null in the data, with a note). M is in Earth masses (`min` = m sin i, `<` = upper limit, `est` = from radius), g in Earth gravities (derived as M/R²), lock is a period heuristic.

| # | Game name | Real name | Kind | Key physics | Biochemistry hint | Why |
|---|---|---|---|---|---|---|
| 1 | Glisa 12b | Gliese 12 b | temperate rocky (HZ) | M 0.95, R 0.93, Teq 315 K, g 1.1, lock likely | carbon in sulfuric acid | Venus-side insolation: if it ran away, life lives in acid clouds |
| 2 | Kepleria 1649c | Kepler-1649 c | temperate rocky (HZ) | M 1.2 est, R 1.06, Teq 234 K, g 1.1, lock likely | water-carbon | Earth-sized at 0.75 S_earth; water under a modest greenhouse |
| 3 | Keplera 442b | Kepler-442 b | temperate rocky (HZ) | M 2.36 est, R 1.34, Teq 241 K, g 1.3, lock unlikely | water-carbon | unlocked K-star super-Earth: real days, seasons, ~1.3 g |
| 4 | Próxima Bruma | Proxima Cen b | temperate rocky (HZ) | M 1.05 min, R 1.02, Teq 218 K, g >1, lock likely | water-carbon | water only in a substellar eye or terminator; superflares shape everything |
| 5 | Toyá 700d | TOI-700 d | temperate rocky (HZ) | M 1.58 est, R 1.15, Teq 269 K, g 1.2, lock possible | water-carbon | locked temperate world; substellar ocean under a fixed sun |
| 6 | Trapista-1e | TRAPPIST-1 e | temperate rocky (HZ) | M 0.692, R 0.92, Teq 250 K, g 0.82, lock likely, atm constrained | water-carbon | Earth insolation, H2 ruled out: liquid water is the simplest chain (control case) |
| 7 | Trapista-1f | TRAPPIST-1 f | temperate rocky (HZ) | M 1.04, R 1.04, Teq 218 K, g 0.95, lock likely | carbon in ammonia | too cold for open water; ammonia keeps a subsurface ocean liquid |
| 8 | Tegarda b | Teegarden's Star b | temperate rocky (HZ) | M 1.16 min, R 1.05, Teq 277 K, g >1.1, lock likely | water-carbon | Earth insolation around an old, quiet, very red star |
| 9 | Gejo 1214b | GJ 1214 b | super-Earth / sub-Neptune | M 8.41, R 2.73, Teq 567 K, g 1.1, lock likely, atm detected | supercritical fluid | 567 K, metal-rich haze: no liquid water; probably lifeless |
| 10 | Geyota 9827d | GJ 9827 d | super-Earth / sub-Neptune | M 3.02, R 1.98, Teq 675 K, g 0.77, lock likely, atm detected | supercritical fluid | steam world above water's critical point; probably lifeless |
| 11 | Kadosbe | K2-18 b | super-Earth / sub-Neptune | M 8.92, R 2.37, Teq 284 K, g 1.6, lock possible, atm detected | water-carbon | CH4+CO2 measured; hycean ocean is one disputed reading |
| 12 | Képlar 22b | Kepler-22 b | super-Earth / sub-Neptune | M 9.1 <, R 2.1, Teq 279 K, g <2.1, lock unlikely | carbon in ammonia | possible ocean world, maybe eccentric; ammonia widens the liquid range |
| 13 | Lehesa 1140b | LHS 1140 b | super-Earth / sub-Neptune | M 5.6, R 1.73, Teq 226 K, g 1.9, lock possible, atm constrained | water-carbon | H2 ruled out, N2 hinted: ice globe with a liquid substellar eye |
| 14 | Elepé 791d | LP 791-18 d | super-Earth / sub-Neptune | M 0.91, R 1.03, Teq 396 K, g 0.85, lock likely | liquid sulfur | tidal volcanism: molten sulfur near vents as solvent |
| 15 | Toirra 270d | TOI-270 d | super-Earth / sub-Neptune | M 4.2, R 2, Teq 383 K, g 1.1, lock likely, atm detected | supercritical fluid | no sharp surface: chemistry in a supercritical water-rich layer |
| 16 | Gejina 486b | GJ 486 b | locked M-dwarf world | M 2.77, R 1.29, Teq 696 K, g 1.7, lock likely, atm ambiguous | silicon, hot (silicates/siloxanes) | 700 K, maybe steam: silica sol-gel chemistry in hot vapour |
| 17 | Elache 3844b | LHS 3844 b | locked M-dwarf world | M 2.37, R 1.29, Teq 816 K, g 1.4, lock likely, atm constrained | silicon, hot (silicates/siloxanes) | airless, 1040 K dayside: solid-state silicate lattice on the day-night line |
| 18 | Eletete 1445b | LTT 1445 A b | locked M-dwarf world | M 2.73, R 1.34, Teq 431 K, g 1.5, lock likely, atm constrained | carbon in sulfuric acid | 430 K, little or no air: acid films at best; probably lifeless |
| 19 | Rosa 128b | Ross 128 b | locked M-dwarf world | M 1.4 min, R 1.11, Teq 301 K, g >1.1, lock likely | water-carbon | quiet star, temperate: the calmest locked water world |
| 20 | Trapista-1d | TRAPPIST-1 d | locked M-dwarf world | M 0.388, R 0.788, Teq 286 K, g 0.62, lock likely, atm constrained | water-carbon | nearly airless per JWST: only subsurface brines |
| 21 | Lobo 1069b | Wolf 1069 b | locked M-dwarf world | M 1.26 min, R 1.08, Teq 250 K, g >1.1, lock likely | water-carbon | frozen locked world with one warm sea under the star |
| 22 | Cancrina 55e | 55 Cnc e (Janssen) | lava / ultra-hot | M 7.99, R 1.88, Teq 1958 K, g 2.3, lock likely, atm detected | silicon, hot (silicates/siloxanes) | 2000 K magma ocean under CO/CO2: the melt is the solvent |
| 23 | Corota 7b | CoRoT-7 b | lava / ultra-hot | M 4.08, R 1.68, Teq 1756 K, g 1.4, lock likely | silicon, hot (silicates/siloxanes) | dense iron-rich lava world: glass chemistry at the lava shore |
| 24 | Gejú 367b | GJ 367 b | lava / ultra-hot | M 0.503, R 0.736, Teq 1329 K, g 0.93, lock likely, atm constrained | probably lifeless | airless iron world, 7.7 h year: honestly lifeless |
| 25 | Kados 141b | K2-141 b | lava / ultra-hot | M 4.97, R 1.51, Teq 2103 K, g 2.2, lock likely, atm tentative | silicon, hot (silicates/siloxanes) | rock evaporates, blows to night, snows: a rock 'water cycle' |
| 26 | Kadusta 22b | K2-22 b | lava / ultra-hot | M 445 <, R 2.3, Teq 2100 K, g <84, lock likely, atm detected | silicon, hot (silicates/siloxanes) | planet evaporating into a dust tail: grains, not organisms |
| 27 | Kelta 9b | KELT-9 b | lava / ultra-hot | M 915, R 21.7, Teq 3921 K, g 1.9, lock likely, atm detected | probably lifeless | 3900 K, atoms not molecules: lifeless |
| 28 | Toisa 561b | TOI-561 b | lava / ultra-hot | M 2.02, R 1.4, Teq 2319 K, g 1, lock likely, atm detected | silicon, hot (silicates/siloxanes) | ancient metal-poor magma world with thick volatile air |
| 29 | Moára 192 | MOA-2007-BLG-192L b | very cold (cryogenic) | M 12.5, R 3.58, Teq ? K, g 0.97, lock ? | silicon, cold (silanes) | massive cold world, H2 sky could warm cryogenic seas: silanes |
| 30 | Oglea 390 | OGLE-2005-BLG-390L b | very cold (cryogenic) | M 5.5, R 2.21, Teq 50 K, g 1.1, lock unlikely | silicon, cold (silanes) | ~50 K: N2 frozen, so silanes only in warmed subsurface pockets |
| 31 | Oglea 1195 | OGLE-2016-BLG-1195L b | very cold (cryogenic) | M 1.43, R 1.11, Teq ? K, g 1.2, lock ? | silicon, cold (silanes) | Earth-mass around a barely-star: cryogenic silanes on radiogenic heat |
| 32 | Trapista-1h | TRAPPIST-1 h | cold icy, subsurface ocean | M 0.326, R 0.755, Teq 172 K, g 0.57, lock likely | carbon in ammonia | coldest sibling: thick ice over a tidally heated ammonia-water ocean |
| 33 | Keplaria 167e | Kepler-167 e | giant, cloud layer | M 321, R 10.2, Teq 134 K, g 3.1, lock unlikely | carbon in ammonia | cold Jupiter twin: life in ammonia cloud droplets |
| 34 | Huaspa 107b | WASP-107 b | giant, cloud layer | M 33, R 10.5, Teq 736 K, g 0.3, lock likely, atm detected | probably lifeless | 740 K super-puff, every deeper layer hotter: probably lifeless |
| 35 | Épsilon Indra | eps Ind A b | giant, cloud layer | M 2066, R 12.7, Teq 275 K, g 13, lock unlikely, atm detected | water-carbon | imaged at ~275 K: water clouds at depth host aerial floaters |
| 36 | Hachedé 80606b | HD 80606 b | eccentric orbit | M 1323, R 11.6, Teq 405 K, g 9.9, lock unlikely, atm detected | water-carbon | e=0.93: hours of furnace, months of cold; dormancy through the flash |
| 37 | Kepladoble 16b | Kepler-16 b | circumbinary | M 106, R 8.45, Teq 206 K, g 1.5, lock unlikely | carbon in ammonia | cold Saturn under two suns: ammonia cloud deck |
| 38 | Pulsara 1257c | PSR B1257+12 c (Poltergeist) | pulsar planet | M 4.3, R 1.91, Teq ? K, g 1.2, lock unlikely | silicon, cold (silanes) | no daylight, only pulsar particles: cold silanes on radiolysis |
| 39 | Matusalena 1620b | PSR B1620-26 b | pulsar planet | M 795, R 13.3, Teq ? K, g 4.5, lock ? | carbon in ammonia | ancient metal-poor giant: element-starved ammonia clouds |
| 40 | Iraza 04125b | IRAS 04125+2902 b | youngest | M 80.8 est, R 10.7, Teq 854 K, g 0.7, lock likely | probably lifeless | 3 Myr old, still forming: lifeless, pre-life chemistry only |

## Biochemistry mix (quota: at most ~40% water-carbon, at least 20% silicon, both kinds)

| Class | Worlds | Share |
|---|---|---|
| water-carbon | 13 | 32.5% |
| silicon, hot (silicates/siloxanes) | 7 | 17.5% |
| silicon, cold (silanes) | 4 | 10.0% |
| carbon in ammonia | 6 | 15.0% |
| supercritical fluid | 3 | 7.5% |
| carbon in sulfuric acid | 2 | 5.0% |
| liquid sulfur | 1 | 2.5% |
| probably lifeless | 4 | 10.0% |

Water-carbon 13/40 (32.5%, under 40%). Silicon 11/40 (27.5%, over 20%): 7 hot, 4 cold. Two of the hot silicon worlds (Elache 3844b, Kadusta 22b) are flagged probably lifeless; without them silicon is still 9/40 (22.5%).

New silicon worlds differ from the house examples: the house `silicon_hot` is 150-450 °C sulfur/silicate chemistry and the house `silicon_cryo` has 60-110 K open N₂/CH₄ seas. Here the hot ones are melt-as-solvent (Cancrina 55e, Corota 7b, Toisa 561b), a rock-vapour cycle (Kados 141b), airless solid-state lattices (Elache 3844b), steam sol-gel (Gejina 486b) and a dust tail (Kadusta 22b). The cold ones are subsurface N₂ pockets below 63 K (Oglea 390), radiogenic heat with no light (Oglea 1195), an H₂-greenhouse sea (Moára 192) and pulsar radiolysis (Pulsara 1257c).

## Kinds (no more than 8 of any one)

| Kind | Worlds |
|---|---|
| temperate rocky (HZ) | 8 |
| super-Earth / sub-Neptune | 7 |
| locked M-dwarf world | 6 |
| lava / ultra-hot | 7 |
| very cold (cryogenic) | 3 |
| cold icy, subsurface ocean | 1 |
| giant, cloud layer | 3 |
| eccentric orbit | 1 |
| circumbinary | 1 |
| pulsar planet | 2 |
| youngest | 1 |

No rogue planet: the archive lists none (free-floating planets have no host, so they are not in `pscomppars`). The pulsar planets and the cold microlensing worlds fill the 'no sunlight' role.


## Considered and rejected
- **Kepler-186 f**: the archive sets `pl_controv_flag = 1` (its status is questioned in the literature). The brief asks for confirmed planets, so it was replaced by Kepler-1649 c.
- **Rogue planets** (OGLE-2016-BLG-1928 and others): they are not in `pscomppars`, so no archive data exists.
- **2MASS J1207 b**: not in `pscomppars` under that name.
- **TOI-1452 b, TOI-715 b, GJ 1132 b, Kepler-10 b, Barnard b, BD+05 4868 A b, TRAPPIST-1 b/c**: these are valid planets. They were left out to keep water-carbon worlds at or under 40% and no kind over 8, and they are good swaps for a later batch.
- **WASP-107 b**: kept, but the brief's label "temperate" does not fit. Its measured Teq is about 740 K, so it is filed as probably lifeless.
