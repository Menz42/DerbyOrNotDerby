/* dd_light_plugin.c - dd.enhancement.lighting.
 *
 * Tells the post-processing chain postfx/dd_eclairage where the cars, the sun
 * and "up" are, in view space, for the image on screen. The chain does the
 * lighting from the depth buffer; this file never writes guest memory. It also
 * gives trees and smoke their distance (dd_billboard.h).
 *
 * Car record (a0 of 0x8001B26C / 0x8001B64C): +08h world position (3 words),
 * +38h world rotation (9 halfwords, 4096 = 1). Camera: rotation at 0x801F6E2C,
 * minus its position at 0x801F6E40. View = R * (p - camera), y down.
 * Car space: x right (+-185), y forward (-515..485), z up from the ground.
 */
#include "mod_plugins.h"
#include "cpu_state.h"
#include "host_overlay.h"
#include "pgxp.h"
#include "dd_billboard.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define PLUGIN_ID "dd.lighting"
enum { MAX_CARS = 32, SENT = 7 };

typedef struct { uint32_t rec; float t[3], q[4]; } Car;
typedef struct { int n; float up[3], sun[3]; Car car[MAX_CARS]; } Scene;
static struct {
    int enabled, trace;
    uint32_t seen[MAX_CARS]; int nseen;
    Scene cur, prev;
    uint32_t ticks, flips;
    DDBillboard bb[DD_BB_MAX]; uint32_t nbb, bb_ok, bb_bad;
} s;

static uint32_t rd(uint32_t a) { return psx_mod_read_word(a); }
static void mat(uint32_t a, double m[9]) {
    for (int i = 0; i < 9; i++) {
        const uint32_t b = a + (uint32_t)i * 2u, w = rd(b & ~3u);
        m[i] = (int16_t)(b & 2u ? w >> 16 : w) / 4096.0;
    }
}

static void on_car(struct CPUState *cpu, uint32_t address) {
    (void)address;
    if (!s.enabled) return;
    const uint32_t rec = cpu->gpr[4];
    for (int i = 0; i < s.nseen; i++) if (s.seen[i] == rec) return;
    if (s.nseen < MAX_CARS) s.seen[s.nseen++] = rec;
}

static void quat(const double m[9], float q[4]) {
    const double tr = m[0] + m[4] + m[8];
    double w, x, y, z;
    if (tr > 0) { const double k = sqrt(tr + 1) * 2; w = k/4; x = (m[7]-m[5])/k; y = (m[2]-m[6])/k; z = (m[3]-m[1])/k; }
    else if (m[0] > m[4] && m[0] > m[8]) { const double k = sqrt(1+m[0]-m[4]-m[8])*2; w=(m[7]-m[5])/k; x=k/4; y=(m[1]+m[3])/k; z=(m[2]+m[6])/k; }
    else if (m[4] > m[8]) { const double k = sqrt(1+m[4]-m[0]-m[8])*2; w=(m[2]-m[6])/k; x=(m[1]+m[3])/k; y=k/4; z=(m[5]+m[7])/k; }
    else { const double k = sqrt(1+m[8]-m[0]-m[4])*2; w=(m[3]-m[1])/k; x=(m[2]+m[6])/k; y=(m[5]+m[7])/k; z=k/4; }
    const double l = sqrt(w*w+x*x+y*y+z*z), n = l > 1e-9 ? (w < 0 ? -1/l : 1/l) : 0;
    q[0] = (float)(x*n); q[1] = (float)(y*n); q[2] = (float)(z*n); q[3] = (float)(w*n);
}

static int nearer(const void *a, const void *b) {
    const float d = ((const Car *)a)->t[2] - ((const Car *)b)->t[2];
    return d < 0 ? -1 : d > 0;
}

static void on_billboard(struct CPUState *cpu, uint32_t address) {
    (void)address;
    if (!s.enabled || s.nbb >= DD_BB_MAX) return;
    const DDBillboard b = { cpu->gpr[4], cpu->gpr[5], rd(DD_BB_PACKETS) };
    s.bb[s.nbb++] = b;
}

/* Attach the exact position and distance to the packets' vertices, as the GTE
 * would have: the renderer then treats trees as part of the 3D scene. */
static void place_billboards(void) {
    for (uint32_t i = 0; pgxp_enabled() && i < s.nbb; i++) {
        const DDBillboard *b = &s.bb[i];
        const uint32_t n = rd(b->shape + 0x14u), quads = rd(b->shape + 0x10u);
        const double tx = (int32_t)rd(b->obj + 0x2Cu), ty = (int32_t)rd(b->obj + 0x30u), z = (int32_t)rd(b->obj + 0x34u);
        if (n > DD_BB_QUADS || z < 1 || z > 65535) continue;
        for (uint32_t k = 0; k < n * 4u; k++) {
            const uint32_t xy = rd(quads + (k >> 2) * 0x24u + 0x14u + (k & 3u) * 4u);
            const uint32_t a = b->packets + (k >> 2) * 0x28u + 8u + (k & 3u) * 8u, word = rd(a);
            const double hx = DD_BB_OFX * z + DD_BB_HH * (tx + (int16_t)xy);
            const double hy = DD_BB_OFY * z + DD_BB_HH * (ty - DD_BB_YS * (int16_t)(xy >> 16));
            const double x = hx / z, y = hy / z;
            PGXPNativeWord w;
            memset(&w, 0, sizeof w);
            /* not the packet expected here (clipped, or another layout): leave it */
            if (fabs(x - (int16_t)word) > 6 || fabs(y - (int16_t)(word >> 16)) > 6) { s.bb_bad++; continue; }
            if (!pgxp_capture_word_shadow(a, word, &w.word)) continue;
            w.word.valid = 1;
            w.word.x16 = (int32_t)(x * 65536.0); w.word.y16 = (int32_t)(y * 65536.0);
            w.word.z = (uint16_t)z;
            w.word.flags = (uint16_t)(PGXP_F_VXY | PGXP_F_PROJECTION | PGXP_F_VZ);
            w.word.projection.x = (float)hx; w.word.projection.y = (float)hy;
            w.word.projection.z = (float)z; w.word.projection.near_z = (float)(DD_BB_HH / 2);
            (void)pgxp_native_publish_words(&a, &w, 1);
            s.bb_ok++;
        }
    }
    if (s.trace && s.flips % 50u == 0u) { fprintf(stdout, "[dd-lt] billboards=%u vertices=%u rejected=%u\n", (unsigned)s.nbb, (unsigned)s.bb_ok, (unsigned)s.bb_bad); fflush(stdout); }
    s.bb_ok = s.bb_bad = 0;
    s.nbb = 0;
}

static void on_draw_otag(struct CPUState *cpu, uint32_t address) {
    (void)cpu; (void)address;
    if (!s.enabled) return;
    place_billboards();
    double c[9];
    mat(0x801F6E2Cu, c);
    /* The camera's y row carries the pixel aspect (x 1.176): undo it, so that
     * lengths and angles are true. The shaders divide y by the same factor. */
    const double ys = sqrt(c[3]*c[3] + c[4]*c[4] + c[5]*c[5]);
    if (!(ys > 0.5)) return;
    for (int i = 3; i < 6; i++) c[i] /= ys;
    s.prev = s.cur;
    Scene *f = &s.cur;
    f->n = 0;
    static const double sun[3] = { -0.62, -0.62, 0.48 };     /* world, y down */
    for (int r = 0; r < 3; r++) {
        f->up[r] = (float)-c[r*3+1];
        f->sun[r] = (float)(c[r*3]*sun[0] + c[r*3+1]*sun[1] + c[r*3+2]*sun[2]);
    }
    for (int i = 0; i < s.nseen; i++) {
        const uint32_t a = s.seen[i];
        double p[3], w[9], v[9];
        Car *k = &f->car[f->n];
        for (int j = 0; j < 3; j++)
            p[j] = (double)(int32_t)rd(a + 8u + 4u*(uint32_t)j) + (double)(int32_t)rd(0x801F6E40u + 4u*(uint32_t)j);
        mat(a + 0x38u, w);
        for (int r = 0; r < 3; r++) {
            k->t[r] = (float)(c[r*3]*p[0] + c[r*3+1]*p[1] + c[r*3+2]*p[2]);
            for (int j = 0; j < 3; j++) v[r*3+j] = c[r*3]*w[j] + c[r*3+1]*w[3+j] + c[r*3+2]*w[6+j];
        }
        if (k->t[2] < -400) continue;
        k->rec = a;
        quat(v, k->q);
        if (s.trace && s.flips % 50u == 0u && i < 2) {
            fprintf(stdout, "[dd-lt] car %08X t=%.0f %.0f %.0f q=%.2f %.2f %.2f %.2f rows=%.3f %.3f %.3f cam=%.3f %.3f %.3f",
                    (unsigned)a, k->t[0], k->t[1], k->t[2], k->q[0], k->q[1], k->q[2], k->q[3],
                    sqrt(w[0]*w[0]+w[1]*w[1]+w[2]*w[2]), sqrt(w[3]*w[3]+w[4]*w[4]+w[5]*w[5]), sqrt(w[6]*w[6]+w[7]*w[7]+w[8]*w[8]),
                    sqrt(c[0]*c[0]+c[1]*c[1]+c[2]*c[2]), sqrt(c[3]*c[3]+c[4]*c[4]+c[5]*c[5]), sqrt(c[6]*c[6]+c[7]*c[7]+c[8]*c[8]));
            fprintf(stdout, " game_t=%d %d %d corners", (int)rd(a+0x2Cu), (int)rd(a+0x30u), (int)rd(a+0x34u));
            for (uint32_t j = 0; j < 4; j++) { const uint32_t xy = rd(a+0xD0u+j*8u); fprintf(stdout, " (%d,%d,%d)", (int16_t)xy, (int16_t)(xy>>16), (int16_t)rd(a+0xD4u+j*8u)); }
            fputc('\n', stdout); fflush(stdout);
        }
        f->n++;
    }
    qsort(f->car, (size_t)f->n, sizeof f->car[0], nearer);
    s.nseen = 0;
    s.ticks = 0;
    s.flips++;
}

/* One vec4 per car: view position, and the rotation quaternion packed in one
 * float (three 8-bit components, w >= 0). z = 0 means none. */
static void send(const Scene *a, const Scene *b) {
    psx_host_set_post_uniform("u_up", a->up[0], a->up[1], a->up[2], 0);
    psx_host_set_post_uniform("u_sun", a->sun[0], a->sun[1], a->sun[2], 0);
    for (int i = 0; i < SENT; i++) {
        char name[8];
        snprintf(name, sizeof name, "u_k%d", i);
        if (i >= a->n) { psx_host_set_post_uniform(name, 0, 0, 0, -1); continue; }
        const Car *k = &a->car[i];
        float t[3] = { k->t[0], k->t[1], k->t[2] };
        if (b) for (int j = 0; j < b->n; j++) if (b->car[j].rec == k->rec)
            for (int c = 0; c < 3; c++) t[c] = 0.5f * (t[c] + b->car[j].t[c]);
        float w = 0;
        for (int c = 2; c >= 0; c--) w = w * 256.0f + floorf((k->q[c] * 0.5f + 0.5f) * 255.0f + 0.5f);
        psx_host_set_post_uniform(name, t[0], t[1], t[2], w);
    }
}

/* Image N-1 is on screen for the first VBlank after DrawOTag(N), the halfway
 * image of dd.frame-interpolation for the second. */
static void on_vblank(void) {
    if (!s.enabled) return;
    s.ticks++;
    if (s.ticks == 1u) send(&s.prev, NULL);
    else if (s.ticks == 2u) send(&s.cur, &s.prev);
    else if (s.ticks == 10u) { s.cur.n = s.prev.n = 0; send(&s.cur, NULL); }
}

static void restart(void) { s.nseen = 0; s.nbb = 0; s.cur.n = s.prev.n = 0; s.ticks = 0; }
static void deactivate(void) { s.enabled = 0; restart(); send(&s.cur, NULL); }
static void activate(void) {
    const char *env = getenv("DD_LT_TRACE");
    s.trace = env && env[0] == '1';
    s.enabled = !getenv("DD_LIAISON");
    restart();
}

PSX_MOD_CONSTRUCTOR(dd_register_light)
{
    /* The renderer keeps triangles nearer than 1024 out of the depth buffer (a
     * decal problem of another game). Here that is the road under the player's
     * car, which needs its depth for the shadows. Read once, at the first draw. */
    if (!getenv("PSX_PGXP_DEPTH_NEAR")) {
#ifdef _WIN32
        _putenv_s("PSX_PGXP_DEPTH_NEAR", "64");
#else
        setenv("PSX_PGXP_DEPTH_NEAR", "64", 1);
#endif
    }
    (void)psx_mod_register_activation_plugin(PLUGIN_ID, activate);
    (void)psx_mod_register_session_reset_plugin(PLUGIN_ID, deactivate);
    (void)psx_mod_register_savestate_plugin(PLUGIN_ID, restart);
    (void)psx_mod_register_vblank_plugin(PLUGIN_ID, on_vblank);
    if (!psx_mod_register_function_entry_plugin(PLUGIN_ID, 0x800A7AE0u, on_draw_otag) ||
        !psx_mod_register_function_entry_plugin(PLUGIN_ID, DD_BILLBOARD, on_billboard) ||
        !psx_mod_register_function_entry_plugin(PLUGIN_ID, 0x8001B26Cu, on_car) ||
        !psx_mod_register_function_entry_plugin(PLUGIN_ID, 0x8001B64Cu, on_car))
        fprintf(stderr, "[dd-lt] hooks not registered\n");
}
