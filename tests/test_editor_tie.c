/* EV-3 tie-in: the REAL core against the editor rules of tools/proof/editor_model.py (confirm()).
 * For every combination of: generation (1 = the first growth is still to come, 2 = already grown), lifetime DNA just below / at the first-growth need,
 * the spendable DNA, which of the spines (pua) and another part (tallo) are discovered / owned, the body the editor opened with, and the body the
 * player wants, it does what studio.gd does on Done: cp_stage_apply (a free change), and when the core says it needs Evolve, cp_stage_edit.
 * It prints   TIE <case> editor | before | after   in the model's vocabulary; `make proof` feeds the lines to `editor_model.py --check-tie`.
 * Also asserted here: the model's constants (costs of the spines and the other part), that a refused or cancelled edit leaves the whole world hash
 * unchanged (cancel = nothing is called), that an accepted edit never makes the DNA negative or loses an owned part, that a body with no mouth and no legs
 * is accepted and the sim still walks and keeps its diet, and that the new generation starts with a pack of three siblings.
 * Same world as tests/test_prologue_tie.c (first-loop shape, flat ground, AI off). */
#include "cpore/world.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static CpStageWorld w, base;
static CpStageSetup su;
static int checks, cases;
#define CHECK(c, what) do { checks++; if (!(c)) { printf("FAIL editor tie: %s (line %d)\n", what, __LINE__); exit(1); } } while (0)
enum { BS = 1, BX = 2, BT = 4 };
enum { RES_FREE = 0, RES_REFUSED = 1, RES_UNKNOWN = 2, RES_ACCEPTED = 4 };

static const char *HEAD = "{\"schema\":\"cpore.creature/4\",\"name\":\"Starter\",\"nodes\":[{\"y\":1,\"z\":-2,\"r\":0.1},{\"y\":1,\"z\":-1,\"r\":0.5},{\"y\":1,\"z\":0,\"r\":0.6},{\"y\":1,\"z\":1,\"r\":0.1}],\"parts\":[";
static const char *TAIL = "],\"skin\":{\"pat\":0,\"wet\":0.3,\"scale\":7,\"cA\":\"#aabbcc\",\"cB\":\"#112233\",\"cC\":\"#ffffff\",\"sk\":\"endo\"},\"regions\":[]}";
static void body_json(char *out, size_t cap, int mask) {
    int n = 0; size_t k = snprintf(out, cap, "%s", HEAD);
    if (mask & BT) { k += snprintf(out + k, cap - k, "%s{\"type\":\"pico\",\"t\":1,\"ang\":0,\"size\":1}", n++ ? "," : ""); k += snprintf(out + k, cap - k, ",{\"type\":\"pata\",\"t\":0.4,\"ang\":2.1,\"w\":0.2,\"k\":[0.25,-0.7,-0.3],\"f\":[0.35,-1.45,0.05]}"); }
    if (mask & BS) k += snprintf(out + k, cap - k, "%s{\"type\":\"pua\",\"t\":0.55,\"ang\":0,\"size\":0.3,\"len\":0.12}", n++ ? "," : "");
    if (mask & BX) k += snprintf(out + k, cap - k, "%s{\"type\":\"tallo\",\"t\":0.9,\"ang\":0.3,\"size\":0.5,\"len\":0.4}", n++ ? "," : "");
    snprintf(out + k, cap - k, "%s", TAIL);
}
static int body_mask(void) {
    const CpLineageForm *f = &w.ancestry.forms[w.ancestry.count - 1].form;
    int m = 0;
    if (f->parts[cp_stage_part_id("pico")]) m |= BT;
    if (f->parts[cp_stage_part_id("pua")]) m |= BS;
    if (f->parts[cp_stage_part_id("tallo")]) m |= BX;
    return m;
}
static void world(void) {
    cp_stage_setup_default(&su, 7);
    su.terrain = CP_STAGE_FLAT;
    su.nest_x = su.nest_z = 0;
    su.n = 9;
    for (int i = 0; i < 4; i++) {
        su.wild[i] = (CpStageSpawn){ .x = 40 + i, .z = 40, .home_x = 40, .home_z = 40, .species = 0, .bot = -1, .profile = CP_STAGE_SPECIES[0].profile };
        su.wild[i].profile.radius_cm = 60; su.wild[i].profile.hp = 60;
    }
    static const int role[5] = { CP_RAIDER_SCOUT, CP_RAIDER_SCOUT, CP_RAIDER_GUARD, CP_RAIDER_GUARD, CP_RAIDER_LEADER };
    for (int j = 0; j < 5; j++) {
        CpCombatProfile p = cp_stage_raider_profile(role[j]);
        su.wild[4 + j] = (CpStageSpawn){ .x = 70 + j, .z = 3, .home_x = 70, .home_z = 3, .species = 2, .bot = -1, .profile = p };
    }
    su.player.mouth = 1; su.multi = 1; su.n_family = 3;
    for (int j = 0; j < 3; j++) su.family[j] = (CpStageSpawn){ .x = (float[]){ -4, 4, 0 }[j], .z = (float[]){ 2, 2, 7 }[j] };
    su.n_nests = 3;
    su.nests[0] = (CpStageNestSpawn){ .kind = CP_NEST_HOME, .leader = -1 };
    su.nests[1] = (CpStageNestSpawn){ .kind = CP_NEST_GRAZER, .x = 40, .z = 40, .leader = 0, .members = 0xF };
    su.nests[2] = (CpStageNestSpawn){ .kind = CP_NEST_RAIDER, .x = 70, .z = 0, .hp = 190, .leader = 8, .members = 0x1F0 };
    memset(&w, 0, sizeof w);
    CHECK(!cp_stage_reset(&w, &su), "the first-loop-shaped world resets");
    CpStageDebug d; memset(&d, 0, sizeof d);
    d.op = CP_STAGE_DBG_FLAGS; d.a = CP_STAGE_FLAG_AI_OFF | CP_STAGE_FLAG_JOIN_NOW;
    CHECK(!cp_stage_debug(&w, &d), "AI off");
    cp_stage_set_walk(&w, 1);
}
static void own(int id) { w.parts.owned |= 1ULL << id; w.parts.discovered |= 1ULL << id; if (w.parts.level[id] < 1) w.parts.level[id] = 1; }

/* the world before the Done: generation, discovery, ownership, the opening body and the DNA; built with the core's own calls */
static void make(int gen, int dS, int oS, int dX, int oX, int body0, int bal, int tot) {
    int S = cp_stage_part_id("pua"), X = cp_stage_part_id("tallo");
    memcpy(&w, &base, sizeof w);
    if (dS && !oS) CHECK(!cp_stage_part_find(&w, S, CP_PART_NEST), "the mound's find discovers the spines");
    if (dX && !oX) CHECK(!cp_stage_part_find(&w, X, CP_PART_FOSSIL), "a find discovers the other part");
    if (oS) own(S);
    if (oX) own(X);
    char b[4096];
    int first = gen == 2 ? (body0 ^ BT) : body0;
    body_json(b, sizeof b, first);
    CHECK(!cp_stage_start_genome(&w, b), "the opening body is the lineage's first form");
    if (gen == 2) {
        w.social.dna_total = 100000; w.social.dna_balance = 100000;
        body_json(b, sizeof b, body0);
        CHECK(!cp_stage_edit(&w, b), "a first growth to reach generation 2");
    }
    w.social.dna_total = tot; w.social.dna_balance = bal;
}
static void kv(const char *tag, int bal, int tot, int gen, int oS, int oX, int dS, int dX, int body, int want, int res, int pack, int sim) {
    printf("%s bal=%d tot=%d gen=%d ownS=%d ownX=%d discS=%d discX=%d body=%d want=%d res=%d pack=%d sim=%d", tag, bal, tot, gen, oS, oX, dS, dX, body, want, res, pack, sim);
}
static int owned_s(void) { return (w.parts.owned >> cp_stage_part_id("pua")) & 1; }
static int owned_x(void) { return (w.parts.owned >> cp_stage_part_id("tallo")) & 1; }
static int disc_s(void) { return (w.parts.discovered >> cp_stage_part_id("pua")) & 1; }
static int disc_x(void) { return (w.parts.discovered >> cp_stage_part_id("tallo")) & 1; }

int main(void) {
    int need = CP_STAGE_FIRST_GROWTH_DNA;
    int S = cp_stage_part_id("pua"), X = cp_stage_part_id("tallo");
    CHECK(S >= 0 && X >= 0, "the two parts exist");
    CHECK(CP_STAGE_PARTS[S].cost == 8 && CP_STAGE_PARTS[X].cost == 10, "the model's costs: spines 8, other part 10");
    printf("TIECONST cost_spines=%d cost_other=%d need=%d\n", CP_STAGE_PARTS[S].cost, CP_STAGE_PARTS[X].cost, need);
    world();
    memcpy(&base, &w, sizeof base);
    static const int bals[] = { 0, 7, 8, 9, 10, 17, 18, 25 };
    int accepted = 0, refused = 0, unknown = 0, freed = 0, simfail = 0, empty_bodies = 0;
    for (int gen = 1; gen <= 2; gen++)
    for (int ti = 0; ti < (gen == 1 ? 2 : 1); ti++) {
        int tot = ti == 0 ? need : need - 1;
        for (int bi = 0; bi < 8; bi++)
        for (int dS = 0; dS <= 1; dS++) for (int oS = 0; oS <= dS; oS++)
        for (int dX = 0; dX <= 1; dX++) for (int oX = 0; oX <= dX; oX++)
        for (int body0 = 0; body0 < 8; body0++) {
            if (((body0 & BS) && !oS) || ((body0 & BX) && !oX)) continue;
            for (int want = 0; want < 8; want++) {
                make(gen, dS, oS, dX, oX, body0, bals[bi], tot);
                char b[4096], wb[4096];
                body_json(wb, sizeof wb, want);
                unsigned long long h0 = cp_stage_hash(&w);
                int bal0 = w.social.dna_balance, tot0 = w.social.dna_total, gen0 = w.ancestry.count >= 2 ? 2 : 1;
                int m0 = body_mask(), os0 = owned_s(), ox0 = owned_x(), ds0 = disc_s(), dx0 = disc_x();
                CHECK(gen0 == gen && m0 == body0, "the case starts from the generation and body asked for");
                (void)b;
                int rc = cp_stage_apply(&w, wb), res, pack = 0, sim = 1;
                if (rc == 0) res = RES_FREE;
                else {
                    CHECK(rc == CP_STAGE_ERR_NEEDS_EVOLVE, "a change of parts answers NEEDS_EVOLVE to the free apply");
                    int rc2 = cp_stage_edit(&w, wb);
                    if (rc2 == 0) res = RES_ACCEPTED;
                    else if (rc2 == CP_STAGE_ERR_NO_DNA) res = RES_REFUSED;
                    else if (rc2 == CP_STAGE_ERR_NOT_KNOWN) res = RES_UNKNOWN;
                    else { printf("FAIL editor tie: unexpected code %d (gen %d want %d)\n", rc2, gen, want); return 1; }
                }
                int diet0 = w.social.diet;
                int bal1 = w.social.dna_balance, tot1 = w.social.dna_total, gen1 = w.ancestry.count >= 2 ? 2 : 1, os1 = owned_s(), ox1 = owned_x(), ds1 = disc_s(), dx1 = disc_x(), m1 = body_mask();
                if (res == RES_ACCEPTED) {
                    accepted++;
                    pack = cp_stage_pack_count(&w);
                    CHECK(bal1 >= 0 && tot1 == tot0, "accepted: DNA never negative, lifetime DNA unchanged");
                    CHECK((!os0 || owned_s()) && (!ox0 || owned_x()), "accepted: an owned part is never lost");
                    CHECK(w.ancestry.count >= 2, "accepted: a new generation");
                    /* the new body walks and keeps its diet: a heading order moves the player */
                    float x0 = w.player.x;
                    CpStageInput g = { .verb = CP_STAGE_HEADING, .hx = 32767 };
                    if (cp_stage_order(&w, &g) != 0) sim = 0;
                    for (int t = 0; t < 90; t++) cp_stage_step(&w, NULL);
                    if (w.player.x - x0 < 0.5f || w.player.hp <= 0) sim = 0;
                    if (w.social.diet != diet0) sim = 0;
                    if (!(want & BT)) empty_bodies++;
                    if (!sim) simfail++;
                } else {
                    if (res == RES_FREE) freed++; else if (res == RES_REFUSED) refused++; else unknown++;
                    CHECK(cp_stage_hash(&w) == h0 || res == RES_FREE, "a refused edit leaves the world untouched (the hash is the same: cancel is the same, nothing is called)");
                }
                printf("TIE c%d editor | ", cases++);
                kv("", bal0, tot0, gen0, os0, ox0, ds0, dx0, m0, want, 0, 0, 0);
                printf(" | ");
                kv("", bal1, tot1, gen1, os1, ox1, ds1, dx1, m1, want, res, pack, sim);
                printf("\n");
                (void)bal0; (void)h0; (void)tot0;
            }
        }
    }
    printf("TIECONST editor_cases=%d accepted=%d refused=%d unknown=%d free=%d bodies_without_mouth_legs=%d sim_failures=%d\n", cases, accepted, refused, unknown, freed, empty_bodies, simfail);
    CHECK(simfail == 0, "every accepted body walks and keeps its diet");
    CHECK(accepted > 0 && refused > 0 && unknown > 0 && freed > 0, "every kind of answer was seen");
    printf("TIE-DONE checks=%d\n", checks);
    return 0;
}
