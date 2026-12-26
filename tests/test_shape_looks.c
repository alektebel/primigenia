/* A261.3: in the prologue's family the shape of the body is looks only. Twenty random shapes inside the creator's limits (godot/studio/shape_limits.gd) go
 * through the free apply, through the evolve and through a second of each, and the C profile never moves: radius, contact traits, safe fall, and the speeds,
 * jumps and turns that come from them. The same shapes in a world without a family do change it, so the test would notice. Also: the kept safe fall is part of
 * the state (it survives a snapshot and moves the hash) and an unchanged spine leaves everything as it was before this rule, to the bit. */
#include "cpore/world.h"
#include "cpore/steer.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static CpStageWorld w, base, w2;
static CpStageSetup su;
static int checks;
#define CHECK(c, what) do { checks++; if (!(c)) { printf("FAIL shape looks: %s (line %d)\n", what, __LINE__); exit(1); } } while (0)
/* Starter E (godot/game/data/starters/e_first.json) */
static const double Y[8] = {.464,.48,.504,.528,.544,.576,.704,.784}, Z[8] = {-.56,-.416,-.256,-.08,.096,.24,.352,.464}, R[8] = {.03,.0368,.0736,.096,.092,.0696,.048,.0696};
typedef struct { double tail, tail_up, head, head_up, back, fat, lift; } Shape;
static unsigned seed = 7;
static double draw(double lo, double hi) { seed = seed * 1664525u + 1013904223u; return lo + (hi - lo) * ((seed >> 8) % 10001) / 10000.; }
static void body(char *o, size_t cap, const Shape *s, int spike) {
    size_t k = snprintf(o, cap, "{\"schema\":\"cpore.creature/5\",\"name\":\"Starter\",\"nodes\":[");
    for (int i = 0; i < 8; i++) {
        double y = Y[i] + s->lift + s->back * exp(-.5 * pow((i - 3.5) / 1.45, 2)), z = Z[i], r = R[i] * (i < 7 ? s->fat : 1);
        if (i == 0) { y += s->tail_up; z -= s->tail; }
        if (i == 7) { y += s->head_up; z += s->head; }
        k += snprintf(o + k, cap - k, "%s{\"y\":%.6f,\"z\":%.6f,\"r\":%.6f}", i ? "," : "", y, z, r < .03 ? .03 : r);
    }
    double h = 1 + s->lift / .5;
    k += snprintf(o + k, cap - k, "],\"parts\":[{\"type\":\"fauces\",\"t\":1,\"ang\":0,\"size\":0.16,\"level\":1,\"tier\":0},"
        "{\"type\":\"pata\",\"t\":0.36,\"ang\":2.1,\"w\":0.04,\"k\":[0.04,%.6f,%.6f],\"f\":[0.056,%.6f,-0.016],\"level\":1,\"tier\":0},"
        "{\"type\":\"pata\",\"t\":0.62,\"ang\":2.1,\"w\":0.04,\"k\":[0.04,%.6f,%.6f],\"f\":[0.056,%.6f,0.016],\"level\":1,\"tier\":0}",
        -.224 * h, .112 * h, -.464 - s->lift, -.24 * h, -.096 * h, -.496 - s->lift);
    if (spike) k += snprintf(o + k, cap - k, ",{\"type\":\"pua\",\"t\":0.5,\"ang\":0,\"size\":0.3,\"len\":0.12,\"level\":%d,\"tier\":0}", spike);
    snprintf(o + k, cap - k, "],\"skin\":{\"pat\":2,\"cA\":\"#b98f5a\",\"cB\":\"#5a4026\",\"cC\":\"#eadfc4\",\"wet\":0.08,\"scale\":8},\"regions\":[]}");
}
static void world(int family) {
    cp_stage_setup_default(&su, 7);
    su.terrain = CP_STAGE_FLAT; su.nest_x = su.nest_z = 0; su.n = 0; su.player.mouth = 1; su.multi = 1; su.n_family = family;
    for (int j = 0; j < family; j++) su.family[j] = (CpStageSpawn){ .x = (float[]){ -4, 4, 0 }[j], .z = (float[]){ 2, 2, 7 }[j] };
    su.n_nests = 1; su.nests[0] = (CpStageNestSpawn){ .kind = CP_NEST_HOME, .leader = -1 };
    memset(&w, 0, sizeof w);
    CHECK(!cp_stage_reset(&w, &su), "the world resets");
    CpStageDebug d; memset(&d, 0, sizeof d); d.op = CP_STAGE_DBG_FLAGS; d.a = CP_STAGE_FLAG_AI_OFF;
    CHECK(!cp_stage_debug(&w, &d), "AI off");
    cp_stage_set_walk(&w, 1);
    int S = cp_stage_part_id("pua"), J = cp_stage_part_id("fauces"), P = cp_stage_part_id("pata");
    w.parts.discovered |= 1ULL << S | 1ULL << J | 1ULL << P; w.parts.owned |= 1ULL << J | 1ULL << P; w.parts.level[J] = w.parts.level[P] = 1;
    char b[4096]; Shape none = { .fat = 1 }; body(b, sizeof b, &none, 0);
    CHECK(!cp_stage_start_genome(&w, b), "the starter is the first body of the line");
    w.social.dna_total = w.social.dna_balance = 1000;
    memcpy(&base, &w, sizeof w);
}
static int spined(const CpStageWorld *x) { return (x->player.profile.grip_traits & CP_GRIP_THORNS) != 0; }
typedef struct { int radius, traits, legs; float drop, speed, mouth; CpSteerBody steer; } Moves;
static Moves moves(const CpStageWorld *x) {
    Moves m; memset(&m, 0, sizeof m);
    const CpCombatProfile *p = &x->player.profile;
    m.radius = p->radius_cm; m.traits = p->grip_traits & ~CP_GRIP_THORNS;   /* the spines mark is the spike's, not the shape's (A265.4): checked apart */ m.legs = p->grip_legs; m.speed = p->speed;
    m.drop = cp_stage_safe_drop(x); m.mouth = cp_stage_grip_deg(p, 4);
    cp_steer_creature(&x->motion, &x->player, &m.steer);
    return m;
}
static int same(const Moves *a, const Moves *b) { return !memcmp(a, b, sizeof *a); }
static int profile_is_everywhere(int family) {
    const CpCombatProfile *p = &w.player.profile, *l = &w.ancestry.forms[w.ancestry.count - 1].form.profile;
    if (p->radius_cm != l->radius_cm || p->radius_cm != w.setup.player.radius_cm || p->grip_traits != l->grip_traits || p->grip_traits != w.setup.player.grip_traits) return 0;
    for (int i = 0; i < w.setup.n && family && w.ancestry.count > 1; i++) if (cp_stage_family(&w, i) && w.wild[i].profile.radius_cm != p->radius_cm) return 0;
    return 1;
}
int main(void) {
    char b[4096], c[4096]; int moved = 0, drops = 0;
    size_t cap = cp_stage_snapshot_size(); uint8_t *bytes = malloc(cap);
    for (int family = 3; family >= 0; family -= 3) {
        world(family);
        const Moves first = moves(&w);
        for (int n = 0; n < 20; n++) {
            Shape s = { draw(-.1,.4), draw(-.1,.3), draw(-.1,.1), draw(-.05,.1), draw(0,.06), draw(.9,1.5), draw(0,.1) }, t = { draw(-.1,.4), draw(-.1,.3), draw(-.1,.1), draw(-.05,.1), draw(0,.06), draw(.9,1.5), draw(0,.1) };
            memcpy(&w, &base, sizeof w);
            Moves m[4];
            body(b, sizeof b, &s, 0); CHECK(!cp_stage_apply(&w, b), "a free apply of the shape"); m[0] = moves(&w); CHECK(!spined(&w), "no spike, no spines mark");
            CHECK(!strcmp(w.ancestry.forms[0].form.body, b), "the look is the one asked for");
            CHECK(profile_is_everywhere(family), "one profile in the player, the setup and the line");
            if (family) {
                CHECK(cp_stage_snapshot(&w, bytes, cap) > 0 && !cp_stage_restore(&w2, bytes, cap, NULL), "snapshot and restore");
                CHECK(cp_stage_safe_drop(&w2) == first.drop && cp_stage_hash(&w2) == cp_stage_hash(&w), "the kept fall is in the snapshot");
                int32_t kept = w2.ancestry.forms[0].home_x; if (kept) { drops++; w2.ancestry.forms[0].home_x = 0; CHECK(cp_stage_hash(&w2) != cp_stage_hash(&w), "and in the hash"); }
            }
            body(b, sizeof b, &t, 1); CHECK(!cp_stage_edit(&w, b), "an evolve with a spike and another shape"); m[1] = moves(&w); CHECK(spined(&w), "the spike of an evolve hurts what bites it");
            CHECK(w.ancestry.count == 2 && profile_is_everywhere(family), "the siblings hatch with the same profile");
            body(b, sizeof b, &s, 1); CHECK(!cp_stage_apply(&w, b), "another free apply"); m[2] = moves(&w); CHECK(spined(&w), "and still after a free apply");
            body(b, sizeof b, &t, 2); CHECK(!cp_stage_edit(&w, b), "a second evolve"); m[3] = moves(&w); CHECK(spined(&w), "and after a second evolve");
            for (int k = 0; k < 4; k++) {
                if (family) CHECK(same(&first, &m[k]), "the profile is that of the first body");
                else moved += !same(&first, &m[k]);
            }
            for (int k = 0; k < 20; k++) cp_stage_step(&w, NULL);
        }
    }
    CHECK(moved >= 70, "without a family the same shapes do move the profile");
    CHECK(drops == 20, "every one of the shapes has other legs than the starter");
    /* back to the first body: nothing kept, the line is as if it had never been touched */
    world(3); { Shape none = { .fat = 1 }, long_legs = { .fat = 1, .lift = .1 };
        body(c, sizeof c, &none, 0); body(b, sizeof b, &long_legs, 0); uint64_t h = cp_stage_hash(&w);
        CHECK(!cp_stage_apply(&w, b) && w.ancestry.forms[0].home_x != 0, "long legs keep the first fall");
        CHECK(!cp_stage_apply(&w, c) && w.ancestry.forms[0].home_x == 0 && cp_stage_hash(&w) == h, "the first body again is the first world again"); }
    printf("PASS shape looks: 20 shapes, apply, evolve, apply, evolve: radius %d cm, safe fall %.3f m, the same; %d of 80 differ without a family; %d checks\n",
        moves(&w).radius, moves(&w).drop, moved, checks);
    return 0;
}
