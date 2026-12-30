/* dd_v8_plugin.c - dd.enhancement.v8: the cars get the sound of a modern
 * American V8. The game keeps one looping engine sample (SPU 0x0F630) and drives
 * its pitch and left/right volume for the player and the nearest rivals. Those
 * voices are silenced in the host mix only (g_spu_host_mute: the guest sees no
 * difference) and an engine is synthesised in their place: eight cylinders in GM
 * LS firing order, two headers, one tail pipe, intake, gearbox, backfires.
 * Crashes, crowd, voices and music stay the game's own. */
#include "mod_plugins.h"
#include "cpu_state.h"
#include "spu.h"
#include "dd_v8.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define PLUGIN_ID "dd.v8"
#define SAMPLE   0x0F630u
#define PLAYER   0x0E00u          /* volume the game gives the player's engine, both sides */
#define PI 3.14159265f
#define TUBE 2048
enum { RATE = 44100, FAR = 4 };

typedef struct { float b[TUBE]; int n, i; float lp; } Tube;
typedef struct { float a1, a2, b0, b1, b2, x1, x2, y1, y2; } Bq;
typedef struct {
    int os; float sr;
    Tube prim[8], col[2], ech[2], adm;
    Bq hp[2], g[2][6], a[2], m[2];
    double ph, pg;
    float amp[8], jit[8], pop, popg, gz, rpm, hold;
    int last, voice; float gl, gr;     /* smoothed gains */
    /* driving: what the engine is doing, from the speed of the car */
    float v, acc, gas, cut, rest, load, want; int gear;
    float t1, t2;                      /* time since lever / engagement noises, < 0: none */
    int far_away;
    /* backfires: a train of bangs heard straight from the tail pipe */
    float next, force, crack, boom, tail, fb, bp, lp1, lp2; int left; Bq cr[2];
    /* starting up on the grid: seconds since the order, when the key turns, when it fires; st < 0: running */
    float st, key, fire, live, whir;
} Eng;
static struct { int on; Eng me, far[FAR]; float vol[24][2]; int32_t pos[3]; int have; uint32_t stamp, seen; float speed; DDV8State out; } s;
static unsigned rs = 1;
static float rnd(void) { rs = rs * 1664525u + 1013904223u; return (float)(int)rs / 2147483648.f; }

static float tube(Tube *t, float x, float refl, float damp) {
    const float y = t->b[t->i]; t->lp += damp * (y - t->lp);
    t->b[t->i] = x + refl * t->lp + 1e-12f; if (++t->i >= t->n) t->i = 0; return y;
}
static void coef(Bq *q, float sr, int kind, float f, float Q, float dB) {     /* 0 low-pass, 1 high-pass, 2 peak */
    const float A = powf(10, dB / 40), w = 2 * PI * f / sr, al = sinf(w) / (2 * Q), c = cosf(w);
    const float a0 = kind == 2 ? 1 + al / A : 1 + al;
    memset(q, 0, sizeof *q);
    if (kind == 2) { q->b0 = (1 + al * A) / a0; q->b1 = -2 * c / a0; q->b2 = (1 - al * A) / a0; q->a2 = (1 - al / A) / a0; }
    else { const float k = kind ? 1 + c : 1 - c; q->b0 = q->b2 = k / 2 / a0; q->b1 = (kind ? -k : k) / a0; q->a2 = (1 - al) / a0; }
    q->a1 = -2 * c / a0;
}
static float bq(Bq *q, float x) {
    const float y = q->b0 * x + q->b1 * q->x1 + q->b2 * q->x2 - q->a1 * q->y1 - q->a2 * q->y2;
    q->x2 = q->x1; q->x1 = x; q->y2 = q->y1; q->y1 = y; return y;
}
static int len(const Eng *e, float metres, float c) { const int n = (int)(metres / c * 2 * e->sr); return n < 2 ? 2 : n >= TUBE ? TUBE - 1 : n; }
static void engine_init(Eng *e, int os, int far_away, float size) {
    memset(e, 0, sizeof *e); e->os = os; e->sr = (float)(RATE * os); e->last = -1; e->voice = -1; e->gear = 1; e->rpm = 800; e->t1 = e->t2 = -1; e->far_away = far_away; e->st = -1; e->live = 1;
    for (int i = 0; i < 8; i++) { e->prim[i].n = len(e, (0.62f + 0.05f * (float)((i * 5) % 8) / 8) * size, 520); e->amp[i] = 1; }
    e->col[0].n = len(e, 1.95f * size, 480); e->col[1].n = len(e, 2.12f * size, 480);
    e->ech[0].n = len(e, 0.83f * size, 440); e->ech[1].n = len(e, 0.90f * size, 440); e->adm.n = len(e, 0.38f * size, 345);
    for (int k = 0; k < 2; k++) {
        const float K = (float)k; Bq *g = e->g[k];
        coef(&e->hp[k], e->sr, 1, 34, 0.7f, 0); coef(&g[0], e->sr, 1, 32, 0.7f, 0); coef(&g[1], e->sr, 2, 74 + K * 9, 0.9f, 9); coef(&g[2], e->sr, 2, 168 + K * 17, 1.2f, 6);
        coef(&g[3], e->sr, 2, 620, 0.8f, -2); coef(&g[4], e->sr, 2, 2400, 0.7f, -4); coef(&g[5], e->sr, 0, far_away ? 2300.f : 3400.f, 0.6f, 0);
    }
    coef(&e->cr[0], e->sr, 1, 420, 0.7f, 0); coef(&e->cr[1], e->sr, 0, far_away ? 2200.f : 3600.f, 0.7f, 0);
    coef(&e->a[0], e->sr, 2, 310, 1.2f, 8); coef(&e->a[1], e->sr, 0, 2600, 0.7f, 0); coef(&e->m[0], e->sr, 1, 1800, 0.7f, 0); coef(&e->m[1], e->sr, 0, 7000, 0.7f, 0);
}

/* Four gears over the speed of the car; the clutch cut, the lever and the dogs. */
/* Long gears and a low red line: a big lazy V8, pleasant for a whole race. */
static const float TOP[5] = { 0, 10.0f, 17.5f, 26.5f, 41.0f }, SHIFT = 4500;
static void bang(Eng *e, float f) { e->pop = 1; e->popg = f; e->crack = f; e->boom = f; e->tail = f; e->bp = 0; e->fb = 128 + 26 * rnd(); if (e == &s.me) { s.out.bangs++; s.out.bang = f; } }
/* n bangs, the first one now, the others 45 to 130 ms apart and never twice as loud */
static void volley(Eng *e, float f, int n) { bang(e, f); e->left = n - 1; e->force = f; e->next = 0.05f + 0.05f * fabsf(rnd()); e->rest = 0.30f + 0.45f * fabsf(rnd()); }
static void drive(Eng *e, float v, float dt) {
    const float a = (v - e->v) / dt; e->v = v;
    e->acc += (fmaxf(-25, fminf(25, a)) - e->acc) * (1 - expf(-dt * 7));
    e->rest = fmaxf(0, e->rest - dt); e->cut = fmaxf(0, e->cut - dt);
    if (e->left > 0 && (e->next -= dt) <= 0) { e->left--; bang(e, e->force * (0.45f + 0.50f * fabsf(rnd()))); e->next = 0.045f + 0.085f * fabsf(rnd()); }
    float want = v > 1 ? fmaxf(0, fminf(1, 0.46f + e->acc * 0.22f)) : 0.10f;
    if (e->cut > 0) want = 0;
    const float before = e->gas; e->gas += (want - e->gas) * (1 - expf(-dt * 16));
    e->load = e->gas > 0.6f ? e->load + dt : fmaxf(0, e->load - 2 * dt);
    float aim = fmaxf(780, SHIFT * v / TOP[e->gear]);
    if (e->gear == 1 && e->gas > 0.5f && aim < 1900) aim = 1900;
    if (e->cut <= 0) {
        int d = 0;
        if (aim > SHIFT - 40 && e->gear < 4) d = 1; else if (e->gear > 1 && v < TOP[e->gear - 1] * 0.62f) d = -1;
        if (d) { e->gear += d; e->cut = 0.19f; e->t1 = 0; e->t2 = -0.16f; if (d > 0) volley(e, 1.15f, 1 + (rnd() > 0)); else if (rnd() > 0) volley(e, 0.8f, 2); if (e == &s.me) s.out.shifts++; }
    }
    if (aim > 4800) aim = 4800;
    e->want = aim;
    if (e->st >= 0) {      /* silence, then the starter turns the engine over, then it catches, flares and settles */
        const float was = e->st; e->st += dt; const float t = e->st - e->fire;
        if (v > 2.5f || t > 2.6f) { e->st = -1; e->live = 1; return; }
        if (was < e->key && e->st >= e->key) { e->t1 = 0; e->t2 = -1; }
        e->live = e->st < e->key ? 0 : t < 0 ? 0.20f : 1; e->gas = t > 0 && t < 0.35f ? 0.75f : 0.10f; e->load = 0; e->gear = 1;
        e->want = e->st < e->key ? 0 : t < 0 ? 185 : 780 + 2100 * (1 - expf(-t * 16)) * expf(-t * 2.3f);
        if (e->st < e->key) e->rpm = 0;
        if (was < e->fire && t >= 0) bang(e, 0.55f);
        return;
    }
    if (e->rest <= 0 && e->rpm > 1900) {
        if (before > 0.45f && want < 0.2f && e->load > 0.3f) { volley(e, 1.5f, 3 + (int)(3 * fabsf(rnd()))); e->load = 0; }
        else if (e->gas < 0.2f && fabsf(rnd()) < dt * 4.0f) volley(e, 0.95f, 1 + (int)(3 * fabsf(rnd())));
        else if (e->gas > 0.92f && e->acc > 2.5f && fabsf(rnd()) < dt * 1.1f) volley(e, 1.1f, 2);
    }
}

static const int ORDER[8] = { 1, 8, 7, 2, 6, 5, 4, 3 };
static void run(Eng *e, float *mix, uint32_t frames, float tl, float tr, float gain) {
    const float dt = 1.f / e->sr, kr = 1 - expf(-dt * 14), kg = 1 - expf(-dt * 60), kv = 1 - expf(-dt * 40);
    float hl = 0, hr = 0, vib = 0;
    for (uint32_t i = 0; i < frames * (uint32_t)e->os; i++) {
        e->rpm += (e->want - e->rpm) * kr; e->gz += (e->gas - e->gz) * kg; e->gl += (tl - e->gl) * kv; e->gr += (tr - e->gr) * kv;
        const float g = e->gz; float rpm = e->rpm, idle = fmaxf(0, fminf(1, 1 - (rpm - 650) / 1500));
        if ((i & 63u) == 0) {
            static double T; if (e == &s.me) T += 64 * dt;
            vib = 1 + 0.030f * idle * sinf(2 * PI * 1.7f * (float)fmod(T, 10)) + 0.012f * idle * sinf(2 * PI * 4.3f * (float)fmod(T, 10));
            if (e->t2 > 0 && e->t2 < 0.7f) vib *= 1 + 0.030f * sinf(2 * PI * 8.5f * e->t2) * expf(-e->t2 * 7);
        }
        rpm *= vib;
        e->ph += rpm / 120 * dt; if (e->ph >= 1) e->ph -= 1;
        const int c = (int)(e->ph * 8);
        if (c != e->last) { e->last = c; e->amp[c & 7] = (0.62f + 0.38f * g) * (1 + rnd() * (0.07f + 0.42f * idle)); e->jit[c & 7] = rnd() * 0.012f * (0.3f + idle); }
        float bank[2] = { 0, 0 }, in = 0;
        for (int k = 0; k < 8; k++) {
            float q = (float)e->ph - (float)k / 8 - e->jit[k]; q -= floorf(q);
            const float d = q * 720; float x = 0;
            if (d < 230) {
                const float r = d / 230; const float ex = expf(-r * 4);
                x = e->amp[k] * (expf(-r * 7) * (1 - expf(-r * 120)) * 1.75f + 0.22f * sinf(PI * r) - 0.12f * sinf(2 * PI * r)) + e->amp[k] * rnd() * (0.08f + 0.15f * g) * ex;
            }
            x *= e->live; const int cy = ORDER[k] - 1; const float o = tube(&e->prim[cy], x, -0.42f, 0.45f); bank[cy & 1] += x * 0.6f + o * 0.6f;
            float qa = q + 0.5f; if (qa >= 1) qa -= 1; if (qa < 0.33f) in -= sinf(PI * qa / 0.33f) * (0.25f + 0.75f * g);
        }
        e->pop *= e->os == 2 ? 0.9978f : 0.9956f; const float pp = e->pop * e->popg * rnd(); float out[2], y[2];
        for (int b = 0; b < 2; b++) {
            const float o = tube(&e->col[b], bank[b] + (b ? pp : pp * 0.6f), -0.55f, 0.30f); float w = bank[b] * 0.5f + o * 0.8f;
            const float o2 = tube(&e->ech[b], w, -0.45f, 0.35f); y[b] = w * 0.45f + o2 * 0.75f + pp * 0.5f;
        }
        float a = tube(&e->adm, in * 0.25f, -0.5f, 0.5f); a = bq(&e->a[1], bq(&e->a[0], a + in * 0.1f)) * (0.15f + 0.9f * g);
        const float mec = bq(&e->m[1], bq(&e->m[0], rnd() * 0.03f * (0.4f + rpm / 6000) * (1 + 0.8f * sinf((float)e->ph * 2 * PI * 16)))) + 0.008f * sinf((float)e->ph * 2 * PI * 42);
        for (int b = 0; b < 2; b++) {
            float w = y[b] * 0.93f + y[1 - b] * 0.07f;
            for (int k = 0; k < 6; k++) w = bq(&e->g[b][k], w);
            w = tanhf(w * (0.8f + 0.75f * g) + 0.12f) - 0.1194f; out[b] = bq(&e->hp[b], w * (0.95f - 0.12f * g + 0.10f * rpm / 6000) + a * 0.55f + mec);
        }
        if (e->t1 >= 0) { e->t1 += dt; if (e->t1 > 0.9f) e->t1 = -1; }
        if (e->t1 >= 0 || e->t2 > 0) e->t2 += dt;
        if (e->t2 > 0.9f) e->t2 = -1;
        if (!e->far_away) {
            static const float fr[8] = { 64, 143, 287, 612, 1180, 1960, 3150, 4700 }, de[8] = { 16, 26, 38, 55, 75, 110, 170, 240 };
            static const float g1[8] = { 0, .05f, .10f, .16f, .20f, .16f, .12f, .07f }, g2[8] = { .95f, .42f, .30f, .26f, .24f, .17f, .10f, .05f };
            float cl = 0;
            for (int j = 0; j < 2; j++) {
                const float d = j ? e->t2 : e->t1; if (d < 0 || d > 0.3f) continue;
                for (int m = 0; m < 8; m++) cl += (j ? g2 : g1)[m] * expf(-d * de[m]) * sinf(2 * PI * fr[m] * d);
                cl += rnd() * (j ? 0.55f * expf(-d * 210) : 0.35f * expf(-d * 330));
                if (j && d > 0.021f) cl += 0.30f * expf(-(d - 0.021f) * 120) * sinf(2 * PI * 1420 * (d - 0.021f)) + rnd() * 0.18f * expf(-(d - 0.021f) * 260);
            }
            e->pg += rpm / 60 * 11.3 * dt; if (e->pg > 1) e->pg -= 1;
            cl += 0.010f * (0.3f + g) * (rpm / 6000) * sinf(2 * PI * (float)e->pg);
            out[0] += cl * 0.62f; out[1] += cl * 0.55f;
        }
        if (e->st >= e->key && e->st < e->fire + 0.12f) {      /* starter: a geared whine that sags on every compression */
            const float c1 = 0.5f + 0.5f * sinf((float)e->ph * 2 * PI * 8), fade = e->st < e->fire ? fminf(1, (e->st - e->key) * 14) : fmaxf(0, 1 - (e->st - e->fire) * 9);
            e->whir += (430 - 95 * c1) * dt; if (e->whir > 1) e->whir -= 1;
            const float p = 2 * PI * e->whir, t = fade * (0.55f + 0.45f * (1 - c1)) * (0.16f * sinf(p) + 0.10f * sinf(2 * p + 0.6f) + 0.07f * sinf(3 * p) + 0.05f * sinf(5 * p) + 0.05f * rnd()) + fade * 0.22f * c1 * c1 * sinf((float)e->ph * 2 * PI * 8);
            out[0] += t * 1.7f; out[1] += t * 1.7f;
        }
        if (e->tail > 1e-3f) {      /* the bang itself: a dry crack, a deep thump, and its breath in the pipe */
            const float n = rnd(); e->crack *= 1 - dt * 95; e->boom *= 1 - dt * 21; e->tail *= 1 - dt * 11;
            e->fb += (52 - e->fb) * dt * 17; e->bp += e->fb * dt; if (e->bp > 1) e->bp -= 1;
            e->lp1 += (n - e->lp1) * fminf(1, dt * 3200); e->lp2 += (e->lp1 - e->lp2) * fminf(1, dt * 3200);
            const float k = bq(&e->cr[1], bq(&e->cr[0], n)) * e->crack * 2.4f, t = tanhf(k + 1.35f * e->boom * sinf(2 * PI * e->bp) + 3.0f * e->tail * e->lp2) * 1.75f;
            out[0] += t; out[1] += t * 0.94f;
        }
        hl += out[0]; hr += out[1];
        if ((int)(i % (uint32_t)e->os) == e->os - 1) {
            const float l = hl / (float)e->os, r = hr / (float)e->os; hl = hr = 0;
            if (e->far_away) { const float m = (l + r) * 0.5f; mix[0] += m * e->gl * gain; mix[1] += m * e->gr * gain; }
            else { mix[0] += l * e->gl * gain; mix[1] += r * e->gr * gain; }
            mix += 2;
        }
    }
}

/* Speed of the player's car, one step per image of the game. */
static void on_vblank(void) {
    if (!s.on) return;
    s.stamp++;
    int32_t p[3]; for (int i = 0; i < 3; i++) p[i] = (int32_t)psx_mod_read_word(0x801E6330u + 4u * (uint32_t)i);
    const float dx = (float)(p[0] - s.pos[0]), dz = (float)(p[2] - s.pos[2]), d = sqrtf(dx * dx + dz * dz) / 220.f;
    if (d > 0 || s.stamp - s.seen >= 4) {
        const float n = (float)(s.stamp - s.seen); if (d < 6 && n > 0) s.speed += (d / (n / 50.f) - s.speed) * 0.45f;
        s.seen = s.stamp; memcpy(s.pos, p, sizeof p);
    }
}
/* The announcer and the rival drivers: 29 speech samples at fixed SPU addresses.
 * When Godot asks for it, each one is reported when it starts and silenced in
 * the host mix; Godot answers with its own recordings. Order: voix/ordre.json. */
static const uint32_t SPEECH[] = { 0x00FE0u, 0x14A10u, 0x18C40u, 0x1F720u, 0x260C0u, 0x2B540u, 0x2D210u, 0x2F820u, 0x32430u, 0x38320u, 0x3E830u, 0x42690u, 0x46510u, 0x4BC30u, 0x4E5E0u, 0x4F790u, 0x53FD0u, 0x557D0u, 0x57D60u, 0x59330u, 0x5D180u, 0x5F3E0u, 0x61190u, 0x649F0u, 0x6B660u, 0x6DDF0u, 0x73B30u, 0x76580u, 0x78590u };
enum { NSPEECH = sizeof SPEECH / sizeof *SPEECH };
static volatile int sp_on, sp_duck, v8_off; static volatile uint32_t sp_mask = ~0u; static volatile uint32_t sp_head, sp_tail; static uint32_t sp_ring[32];
void dd_speech_mode(int on, int duck, uint32_t mask) { sp_on = on; sp_duck = duck; sp_mask = mask; }      /* mask: lines Godot has a recording for */
void dd_v8_mode(int on) { v8_off = !on; }      /* off: the original engine sample */
int dd_speech_next(uint32_t *id) { if (sp_tail == sp_head) return 0; *id = sp_ring[sp_tail & 31u]; sp_tail++; return 1; }
static uint32_t speech(const SpuVoiceState *st) {
    static uint32_t was[24], cur[24]; uint32_t mute = 0;
    for (int v = 0; v < 24; v++) {
        const uint32_t a = (uint32_t)st[v].start_lo * 8u; int k = -1;
        for (int i = 0; i < NSPEECH; i++) if (SPEECH[i] == a) { k = i; break; }
        if (k < 0 || !st[v].active) { was[v] = 0; continue; }
        if (was[v] != a || st[v].cur_addr < cur[v]) if (sp_head - sp_tail < 32) { sp_ring[sp_head & 31u] = (uint32_t)k; sp_head++; }
        was[v] = a; cur[v] = st[v].cur_addr; if (sp_on && (sp_mask >> k & 1u)) mute |= 1u << v;
    }
    return mute;
}
static float level(uint16_t raw) { return raw & 0x8000u ? 0.f : (float)(raw & 0x3FFFu) / 16383.f * ((raw & 0x4000u) ? 0.f : 1.f); }
static float duck_from = 1, duck_to = 1;
/* Walls answer: short echoes when the track is closed in (bridges, grandstands, the arena). Level sent by Godot, 0 to 1. */
static volatile int moteur_pct = 100; void dd_v8_level(int pct) { moteur_pct = pct < 0 ? 0 : pct > 200 ? 200 : pct; }
static volatile int ouvert_pct; void dd_v8_room(int pct) { ouvert_pct = pct < 0 ? 0 : pct > 100 ? 100 : pct; }
static void room(float *mix, uint32_t n) {
    static float d[2][8192], lp[2], lv; static uint32_t w; static const int T[2][4] = { { 1499, 2741, 4177, 6473 }, { 1787, 3067, 4651, 7019 } };
    const float want = (float)ouvert_pct * 0.01f;
    for (uint32_t i = 0; i < n; i++, w++) {
        lv += (want - lv) * 0.0004f; if (lv < 0.002f) { d[0][w & 8191] = mix[2 * i]; d[1][w & 8191] = mix[2 * i + 1]; continue; }
        float o[2];
        for (int c = 0; c < 2; c++) o[c] = d[c][(w - (uint32_t)T[c][0]) & 8191] * 0.50f + d[1 - c][(w - (uint32_t)T[c][1]) & 8191] * 0.38f + d[c][(w - (uint32_t)T[c][2]) & 8191] * 0.28f + d[1 - c][(w - (uint32_t)T[c][3]) & 8191] * 0.20f;
        for (int c = 0; c < 2; c++) { lp[c] += (o[c] - lp[c]) * 0.30f; d[c][w & 8191] = mix[2 * i + c] + lp[c] * 0.42f; mix[2 * i + c] += lp[c] * lv * 0.85f; }
    }
}
static void on_pcm(int16_t *stereo, uint32_t frames) {
    static float mix[4096];
    if (!s.on) return;
    uint32_t mute = 0; int me = -1; float loud[24][2]; SpuVoiceState st[24];
    if (v8_off) { for (int v = 0; v < 24; v++) spu_get_voice_state(v, &st[v]); g_spu_host_mute = speech(st); s.out.on = 0; return; }
    for (int v = 0; v < 24; v++) {
        loud[v][0] = loud[v][1] = 0; spu_get_voice_state(v, &st[v]);
        if ((uint32_t)st[v].start_lo * 8u != SAMPLE) continue;
        mute |= 1u << v;
        if (!st[v].active) continue;
        loud[v][0] = level(st[v].vol_ctrl_l); loud[v][1] = level(st[v].vol_ctrl_r);
        if (st[v].vol_ctrl_l == PLAYER && st[v].vol_ctrl_r == PLAYER && (me < 0 || v == s.me.voice)) me = v;
    }
    g_spu_host_mute = mute | speech(st);
    s.me.voice = me;
    /* rivals: each synthesiser keeps its voice while it is among the loudest */
    int taken[24] = { 0 }; if (me >= 0) taken[me] = 1;
    for (int k = 0; k < FAR; k++) { Eng *e = &s.far[k]; if (e->voice >= 0 && loud[e->voice][0] + loud[e->voice][1] > 0.02f && !taken[e->voice]) taken[e->voice] = 1; else if (e->gl + e->gr < 0.002f) e->voice = -1; else e->voice = -2; }
    for (int k = 0; k < FAR; k++) {
        Eng *e = &s.far[k]; if (e->voice != -1) continue;
        int best = -1; for (int v = 0; v < 24; v++) if (!taken[v] && loud[v][0] + loud[v][1] > 0.03f && (best < 0 || loud[v][0] + loud[v][1] > loud[best][0] + loud[best][1])) best = v;
        if (best >= 0) { e->voice = best; taken[best] = 1; e->v = ((float)st[best].pitch - 1536.f) / 135.f; }
    }
    { static float g = 1; const float want = sp_duck ? 0.62f : 1.f; const uint32_t f0 = frames; int16_t *q = stereo; duck_from = g; g += (want - g) * (1 - expf(-(float)f0 / RATE * 7)); duck_to = g; (void)q; }
    const uint32_t total = frames; int16_t *const first = stereo;
    while (frames) {
        const uint32_t n = frames > 512 ? 512 : frames; const float dt = (float)n / RATE;
        memset(mix, 0, n * 2 * sizeof *mix); int any = 0;
        if (me >= 0 || s.me.gl > 1e-4f) { s.me.v += (s.speed - s.me.v) * 0; drive(&s.me, s.me.v + (s.speed - s.me.v) * (1 - expf(-dt * 12)), dt); run(&s.me, mix, n, me >= 0 ? 1.f : 0.f, me >= 0 ? 1.f : 0.f, 0.19f); any = 1; }
        for (int k = 0; k < FAR; k++) {
            Eng *e = &s.far[k]; if (e->voice == -1) continue;
            const float tl = e->voice >= 0 ? loud[e->voice][0] : 0, tr = e->voice >= 0 ? loud[e->voice][1] : 0;
            const float v = e->voice >= 0 ? fmaxf(0, ((float)st[e->voice].pitch - 1536.f) / 135.f) : e->v;
            drive(e, e->v + (v - e->v) * (1 - expf(-dt * 8)), dt); run(e, mix, n, tl, tr, 0.70f); any = 1;
        }
        if (moteur_pct != 100) for (uint32_t i = 0; i < 2 * n; i++) mix[i] *= 0.01f * (float)moteur_pct;
        room(mix, n); if (any || ouvert_pct) for (uint32_t i = 0; i < 2 * n; i++) {
            float x = (float)stereo[i] / 32768.f + mix[i]; if (x > 0.8f) x = 0.8f + 0.2f * tanhf((x - 0.8f) * 5); else if (x < -0.8f) x = -0.8f + 0.2f * tanhf((x + 0.8f) * 5);
            stereo[i] = (int16_t)(x * 32767.f);
        }
        stereo += 2 * n; frames -= n;
    }
    if (duck_from < 0.999f || duck_to < 0.999f) for (uint32_t i = 0; i < total; i++) { const float g = duck_from + (duck_to - duck_from) * (float)i / (float)total; first[2 * i] = (int16_t)(first[2 * i] * g); first[2 * i + 1] = (int16_t)(first[2 * i + 1] * g); }
    s.out.rpm = s.me.rpm; s.out.gear = s.me.gear; s.out.gas = s.me.gas; s.out.on = me >= 0;
}
/* The cars wait on the grid: every engine starts, one after the other. */
void dd_v8_start(void) {
    static const float at[FAR] = { 0.10f, 1.25f, 1.75f, 2.30f };
    for (int k = -1; k < FAR; k++) {
        Eng *e = k < 0 ? &s.me : &s.far[k]; e->key = k < 0 ? 0.65f : at[k] + 0.15f * fabsf(rnd()); e->fire = e->key + (k < 0 ? 0.80f : 0.55f + 0.45f * fabsf(rnd())); e->live = 0; e->rpm = 0; e->want = 0; e->left = 0; e->st = 0;
    }
}
const DDV8State *dd_v8_state(void) { return s.on ? &s.out : NULL; }

static void restart(void) { if (!s.on) return; s.speed = 0; s.me.gear = 1; for (int k = 0; k < FAR; k++) s.far[k].voice = -1; g_spu_host_mute = 0; }
static void deactivate(void) { s.on = 0; g_spu_host_mute = 0; }
static void activate(void) {
    const char *env = getenv("DD_V8"); if (env && env[0] == '0') return;
    if (!s.on) { engine_init(&s.me, 2, 0, 1); for (int k = 0; k < FAR; k++) engine_init(&s.far[k], 1, 1, 0.92f + 0.055f * (float)k); }
    s.on = 1; restart();
}
PSX_MOD_CONSTRUCTOR(dd_register_v8)
{
    (void)psx_mod_register_activation_plugin(PLUGIN_ID, activate);
    (void)psx_mod_register_session_reset_plugin(PLUGIN_ID, deactivate);
    (void)psx_mod_register_savestate_plugin(PLUGIN_ID, restart);
    (void)psx_mod_register_vblank_plugin(PLUGIN_ID, on_vblank);
    (void)psx_mod_register_pcm_plugin(PLUGIN_ID, on_pcm);
}
