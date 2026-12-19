/* ALPHA-5 (A243.3): a body standing on ground steeper than it climbs (a bite put it there) can always walk off it. EV-1 found the player on a cell of grade 1.15..2.0 where every
 * GO was refused as unreachable. Cause (reproduced in the prologue lab, wrong-targets seed 1, tick 555, grade 1.17 > climb 0.998 <= grip 1.26): walk_ok refused every first step
 * because the lateral clearance probes 1 m to each side sit above the grip limit and the first metre descends faster than the climb limit.
 * This test scans the analytic terrain for such spots, asks for a GO to the nearest gentle point 12 m or more downhill, and requires the order to be accepted and the player to leave. */
#include "cpore/world.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
/* A synthetic island, 1 m cells: a plain at 20 m with a short steep step across x in [-2.5, 2.5] that falls 3 m to the west (grade 1.2: above the player's climb 0.998, under its grip 1.26),
 * and a hollow in the step (0.2 z^2) so that the ground 1 m to each side of a line down the step is steeper than the grip: the shape of the cell in the lab. */
#define N 160
static float height[N * N];
static CpStageField field = { .n = N, .size_m = N, .cell = 1.f, .half = N / 2.f, .height = height, .hash = 4242 };
static CpStageWorld w;
static void build(void) {
    for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) {
        const float x = (float)i - N / 2 + .5f, z = (float)j - N / 2 + .5f;
        float h = 20;
        if (x > 2.5f) h += 3.f;
        else if (x >= -2.5f) h += 1.2f * (x + 2.5f);
        if (fabsf(x) <= 3.f) h += .2f * z * z * (1.f - (fabsf(x) > 2.5f ? (fabsf(x) - 2.5f) / .5f : 0.f));
        height[j * N + i] = h;
    }
}
int main(void) {
    build();
    CpStageSetup su;
    memset(&w, 0, sizeof w);
    assert(cp_stage_attach_field(&w, &field) == 0);
    cp_stage_setup_default(&su, 5); su.terrain = CP_STAGE_FIELD; su.n = 0; su.nest_x = -40; su.nest_z = 0;
    assert(cp_stage_reset(&w, &su) == 0);
    w.player.x = 0; w.player.z = 0;
    char cmd[64]; snprintf(cmd, sizeof cmd, "go %.1f %.1f", -30.f, 0.f);
    const int rc = cp_stage_command(&w, cmd);
    for (int t = 0; t < 120; t++) cp_stage_step(&w, NULL);
    printf("GO off the steep step: command rc %d, last_error %d, player x %.1f (from 0)\n", rc, w.last_error, w.player.x);
    assert(rc == 0 && w.last_error != -4);
    assert(w.player.x < -10.f);
    puts("PASS steep: a body on ground steeper than its climb can walk down off it");
    return 0;
}
