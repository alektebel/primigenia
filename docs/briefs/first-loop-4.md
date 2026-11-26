# Brief FL4: befriend the grazers in three beats; the friend fights (tracker test FL4; plan `docs/plans/first-loop.md` §3–4)

**A167 changes:** a bond with the slots full waits at its nest (FL7 recruit); the second friend is recruited after a disband; nest grazers flee only a **running** player (moved here from FL1, report item 2). Beats unchanged.

**Critical C: yes** (social, pack join rule). Builder: Sonnet 5.5 or Codex sol. Worktree `/home/diego/Desarrollo/cpore-wt/first-loop-4`, branch `sim/first-loop-4`, from main after FL3 merged.

## Tracker test FL4
- **How:** new game. Walk (do not run) up to the grazer leader and stay near it. Find the sap reeds near their nest, pick one and give it to the leader. When the leader calls three notes, answer the same three while it looks at you. Then run into it once to see them scatter. Earn a second friend: it waits at the nest; send a sibling home (disband) and call the grazer.
- **Pass if:** each beat is announced when done; a run or a bite near them scatters the herd and they come back about 20 s later with one beat lost; after the third beat one grazer follows you and, when a raider attacks you, fights it beside you instead of fleeing; the first friend takes about 5 minutes for a player who knows nothing; the second joins only after a slot is freed.

## Design (nest herds only; other species keep today's rules untouched)
- Beat state in the FL2 fields. **Beat 1** slow approach: player within 12 m of the leader for 50 ticks with no run order and no attack; a run (`sprint`) or a bite within 15 m fails the beat. **Beat 2** favourite food: the reed node (target 3300+1) placed at setup by the nest RNG 15–30 m from the grazer nest on dry walkable ground, 3 reeds; the eat verb in reach picks one (`food_left`−1; carried as a flag, not a new item, so `CP_ITEM_COUNT` is unchanged); a gift order of it to the leader completes the beat (+25 trust to every herd member, calm as a liked gift). **Beat 3** the call: when beat 2 is done and the player is within 15 m and inside the leader's 120° front, the leader calls `call_n` = 3 notes drawn from the nest RNG over `CP_SOC_SING..CP_SOC_POSE` (event 36 move 4, value = the notes packed); the player answers with `BEFRIEND` skill orders on the leader, one per note, each within 40 ticks of the previous; the beat window (`CP_SOC_WINDOW`) still multiplies trust as today. All three right while watched → the herd member with the highest trust that is not the leader bonds (trust set to `CP_SOC_BOND_TRUST`, existing `check_bond`, pack joins it); 36 move 6.
- **Failure** (wrong note, out of time, a run or bite within 15 m, leaving the leader's front mid-call): 36 move 5 scatter; members run 25–35 m from the nest for 200 ticks (`scatter_t`), then walk home; `beat` drops by one (floor 0). Mood unchanged.
- **Slots (A137, A167):** a beat-3 bond joins the pack only if a slot is free; otherwise it is bonded and waits at its nest (FL7 `CP_STAGE_RECRUIT` brings it). **More friends:** after the first, beat 3 again with `call_n` = 4; at most 2 grazers bond through beats per nest (starting value). The leader never bonds through beats.
- **Run-only flee:** nest grazers flee the player within 10 m only while the player runs (`running` or sprint gait); a walker is ignored (FL1 could not build it without C). Other timid species keep today's rule.
- **Helping (from FL3):** the nest's help flag completes the current beat (36 move 1–3) and clears.
- **Brave companions:** pack join rule (`sim/pack-defend`, `stage_world.c` "Who may join") exempts members of a grazer nest from the timid-flee branch; they still retreat under 30% hp. Rondo fights with its spit (profile spit 2).
- Order independence: a broken raider nest leaves the beats as they are; helping before the break counts.

## Ids and formats
Event **36 BEAT** (reserved in FL2). No snapshot change expected. Old social paths (skills, gifts, trust on non-nest creatures) bit-identical: goldens unchanged.

## Tests first (C, `tests/test_nest.c` + `tests/test_social*.c`)
1. Beat 1 completes after 50 calm ticks within 12 m; a sprint at 14 m fails it.
2. Reed node position on 50 seeds within 15–30 m, dry, walkable from the player nest; 3 picks then empty.
3. Call notes deterministic per seed; right answer bonds exactly one non-leader; wrong note → scatter, beat −1, herd home within 400 ticks.
4. Watched rule: an answer from behind the leader fails.
5. Second friend needs a 4-note call; with the slots full it bonds and waits at the nest; FL7 recruit after a disband takes it into the pack.
5b. A walking player at 5 m does not scatter the herd; a running one at 9 m does.
6. Bonded grazer joins a raider fight within `CP_PACK_JOIN_R` and does not flee; a bonded Rondo from outside the nest still flees (today's rule).
7. Rondo/Zanco outside nests, Garfio duel, pack-defend balance tests: unchanged.

## Gates
As FL2. E2E prints `beat1 beat2 beat3 friend` and checks **first friend 1800–3600 ticks** and **second grazer recruited 3000–4800 ticks** on 1/7/42 (the bot plays the beats as a player who knows the rules). Software GL, `--audio-driver Dummy`, `timeout`, `nice`. Commit WIP before stopping.
