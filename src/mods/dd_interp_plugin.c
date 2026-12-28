/* dd_interp_plugin.c - dd.enhancement.frame-interpolation ("50 i/s").
 *
 * Destruction Derby (SCES-00008) draws one image every two PAL VBlanks and
 * advances its physics by a fixed step per image, so it cannot simply run
 * faster. This plugin draws one more image halfway between two of the game's
 * own, for the second VBlank each image stays on screen: 25 -> 50 images/s.
 *
 * Timeline. The limiter 0x800993BC does VSync, VSync, PutDispEnv, PutDrawEnv,
 * DrawOTag(N): image N-1 goes on screen while list N is drawn into the other
 * buffer. Both lists are therefore complete when image N-1 is first shown, and
 * its second VBlank can show the halfway image with no added latency. That
 * image is drawn over the displayed buffer, which the game never reads and
 * redraws completely before showing it again.
 *
 * Drawing. List N is submitted again through gpu_submit_gp0_node (the
 * runtime's own packet entry) with moved vertices and the draw environment
 * shifted to the displayed buffer. PGXP, native-wide, texture LOD, depth and
 * the post-processing chain all apply exactly as to the game's own images.
 * GPU registers are checkpointed and restored around it. Guest RAM and CPU
 * state are never written.
 *
 * Correspondence never comes from screen positions of 3D geometry. Every
 * projected polygon goes through one of five libgte-style routines that take
 * the model vertex pointers and the packet addresses the screen coordinates go
 * to. Hooks at their entries record, per packet word, (object, vertex pointer)
 * and the exact homogeneous projection from the GTE registers. A vertex moves
 * between its two projections (linear in view space). When a vertex was not
 * projected last frame (backface-culled polygon, other detail level) the
 * object's previous transform is applied to it; an object that was off screen
 * uses the camera's motion. Sprites and the few CPU-placed polygons (backdrop,
 * position arrows, distant car billboards) pair up by identical texture and
 * nearest position.
 */
#include "mod_plugins.h"
#include "cpu_state.h"
#include "gpu.h"
#include "pgxp.h"
#include "dd_billboard.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define PLUGIN_ID "dd.frame-interpolation"

/* runtime/src/gpu.c; the linked-list DMA path brackets every list with these. */
extern void gpu_ws_begin_linked_list(void);
extern void gpu_ws_end_linked_list(void);
extern void gpu_ws_native_list_begin(void);
extern void gpu_ws_native_list_node(uint32_t addr, uint32_t header, const uint32_t *words);
extern void gpu_ws_native_list_end(void);

#define DD_DRAW_OTAG  0x800A7AE0u
#define DD_SHARDS     0x8001C510u
#define DD_SHARDS_END 0x8001CD70u

enum {
    MAX_VERTS = 32768, MAX_OWNERS = 1024, MAX_NODES = 16384, MAX_WORDS = 65536,
    MAX_LOOSE = 1024, HASH = 65536, OHASH = 4096, MIN_POLYS = 64
};

typedef struct { uint32_t owner, ptr; int16_t v[3]; double h[3]; } Vert;   /* h: x*z, y*z, z */
typedef struct {
    uint32_t key, obj;
    int scenery, has_view;
    int shard, life;                   /* flying debris: remaining life */
    double r[9], t[3];                 /* view = r * v + t */
    int spin;                          /* set per halfway image: use mr, mt */
    double mr[9], mt[3];
} Owner;
typedef struct { uint32_t addr, word, count; } Node;
typedef struct { uint32_t word, key; int16_t x, y; } Loose;
typedef struct {
    int valid;
    uint32_t nverts, nowners, nnodes, nwords, nloose, polys;
    double ofx, ofy, hh;
    int env_top, env_left, env_right, env_bottom, off_x, off_y;
    uint32_t env_mode, env_twin;
    Vert verts[MAX_VERTS];
    Owner owners[MAX_OWNERS];
    Node nodes[MAX_NODES];
    uint32_t words[MAX_WORDS];
    uint16_t ref[MAX_WORDS];           /* vertex record + 1 of a packet word */
    Loose loose[MAX_LOOSE];
    int32_t vhash[HASH], vnext[MAX_VERTS];
    int32_t ohash[OHASH], onext[MAX_OWNERS];
} Frame;

static struct {
    int enabled, trace, drawing;
    Frame *build, *cur, *prev;
    uint16_t *out;                     /* main-RAM word -> vertex record + 1 */
    uint32_t owner;                    /* index into build->owners */
    uint32_t ticks;
    int armed;
    DDBillboard bb[DD_BB_MAX]; uint32_t nbb;
    /* diagnostics */
    uint32_t flips, drawn, skipped, cuts, vblanks;
    uint32_t m_exact, m_owner, m_camera, m_none, m_loose, m_loose_none, m_spin;
    double step, alpha;                /* 0.5; DD_FI_ALPHA=1 must reproduce the next image */
} s;

static uint32_t rd(uint32_t a) { return psx_mod_read_word(a); }
static uint32_t ram(uint32_t a) { return a & 0x001FFFFFu; }
static int in_ram(uint32_t a) { a &= 0x1FFFFFFFu; return a < 0x00800000u; }
static int16_t sx11(uint32_t v) { return (int16_t)(((int32_t)(v << 21)) >> 21); }

static uint32_t mix(uint32_t a, uint32_t b) {
    uint32_t h = a * 0x9E3779B1u ^ (b + 0x7F4A7C15u) * 0x85EBCA77u;
    h ^= h >> 15; h *= 0xC2B2AE3Du; h ^= h >> 13;
    return h;
}

static void frame_reset(Frame *f) {
    f->valid = 0;
    f->nverts = f->nowners = f->nnodes = f->nwords = f->nloose = f->polys = 0;
    memset(f->vhash, 0xFF, sizeof f->vhash);
    memset(f->ohash, 0xFF, sizeof f->ohash);
}

/* ---- Recording: which object, which vertices ------------------------------ */

static int find_owner(const Frame *f, uint32_t key) {
    for (int32_t i = f->ohash[key & (OHASH - 1)]; i >= 0; i = f->onext[i])
        if (f->owners[i].key == key) return i;
    return -1;
}

static void begin_owner(uint32_t obj, int scenery) {
    Frame *f = s.build;
    uint32_t n = 0, key;
    do key = mix(obj, n++); while (find_owner(f, key) >= 0 && n < 8u);
    if (f->nowners >= MAX_OWNERS) return;
    s.owner = f->nowners;
    Owner *o = &f->owners[f->nowners];
    memset(o, 0, sizeof *o);
    o->key = key; o->obj = obj; o->scenery = scenery;
    f->onext[f->nowners] = f->ohash[key & (OHASH - 1)];
    f->ohash[key & (OHASH - 1)] = (int32_t)f->nowners++;
}

static void on_scenery(struct CPUState *cpu, uint32_t address) {
    (void)address;
    if (s.enabled && !s.drawing) begin_owner(cpu->gpr[4], 1);
}
static void on_object(struct CPUState *cpu, uint32_t address) {
    (void)address;
    if (s.enabled && !s.drawing) begin_owner(cpu->gpr[4], 0);
}

static void project(const double r[9], const double t[3], const double v[3],
                    double ofx, double ofy, double hh, double h[3]) {
    double p[3];
    for (int i = 0; i < 3; i++) p[i] = r[i*3]*v[0] + r[i*3+1]*v[1] + r[i*3+2]*v[2] + t[i];
    h[0] = ofx * p[2] + hh * p[0];
    h[1] = ofy * p[2] + hh * p[1];
    h[2] = p[2];
}

static void record(struct CPUState *cpu, int n, const uint32_t *src, const uint32_t *dst) {
    Frame *f = s.build;
    if (!s.enabled || s.drawing) return;
    if (!f->nowners) begin_owner(0, 0);
    const uint32_t *c = cpu->gte_ctrl;
    double r[9], t[3];
    const int16_t m[9] = {
        (int16_t)c[0], (int16_t)(c[0] >> 16), (int16_t)c[1], (int16_t)(c[1] >> 16),
        (int16_t)c[2], (int16_t)(c[2] >> 16), (int16_t)c[3], (int16_t)(c[3] >> 16), (int16_t)c[4] };
    for (int i = 0; i < 9; i++) r[i] = m[i] / 4096.0;
    for (int i = 0; i < 3; i++) t[i] = (double)(int32_t)c[5 + i];
    f->ofx = (int32_t)c[24] / 65536.0; f->ofy = (int32_t)c[25] / 65536.0; f->hh = (double)(uint16_t)c[26];
    Owner *o = &f->owners[s.owner];
    if (!o->has_view) { memcpy(o->r, r, sizeof r); memcpy(o->t, t, sizeof t); o->has_view = 1; }
    for (int i = 0; i < n; i++) {
        if (f->nverts >= MAX_VERTS - 1) return;
        const uint32_t xy = rd(src[i]), zz = rd(src[i] + 4u);
        Vert *v = &f->verts[f->nverts];
        v->owner = s.owner; v->ptr = src[i];
        v->v[0] = (int16_t)xy; v->v[1] = (int16_t)(xy >> 16); v->v[2] = (int16_t)zz;
        const double p[3] = { v->v[0], v->v[1], v->v[2] };
        project(r, t, p, f->ofx, f->ofy, f->hh, v->h);
        const uint32_t h = mix(o->key, src[i]) & (HASH - 1);
        f->vnext[f->nverts] = f->vhash[h];
        f->vhash[h] = (int32_t)f->nverts++;
        if (in_ram(dst[i])) s.out[ram(dst[i]) >> 2] = (uint16_t)f->nverts;
    }
}

/* RotTransPers4 family: a0..a3 vertices, sp+10h..1Ch screen words. */
static void on_rtp4(struct CPUState *cpu, uint32_t address) {
    (void)address;
    const uint32_t sp = cpu->gpr[29];
    const uint32_t src[4] = { cpu->gpr[4], cpu->gpr[5], cpu->gpr[6], cpu->gpr[7] };
    const uint32_t dst[4] = { rd(sp + 0x10u), rd(sp + 0x14u), rd(sp + 0x18u), rd(sp + 0x1Cu) };
    record(cpu, 4, src, dst);
}
/* RotTransPers3 family: a0..a2 vertices, a3, sp+10h, sp+14h screen words. */
static void on_rtp3(struct CPUState *cpu, uint32_t address) {
    (void)address;
    const uint32_t sp = cpu->gpr[29];
    const uint32_t src[3] = { cpu->gpr[4], cpu->gpr[5], cpu->gpr[6] };
    const uint32_t dst[3] = { cpu->gpr[7], rd(sp + 0x10u), rd(sp + 0x14u) };
    /* The debris loop 0x8001C510 projects every shard and its shadow from
     * shared shape tables (one entry per angle): the shard record in s0, which
     * also holds its packets, is the identity; +6Ah is its remaining life. */
    if (s.enabled && !s.drawing && cpu->gpr[31] >= DD_SHARDS && cpu->gpr[31] < DD_SHARDS_END) {
        const uint32_t shard = cpu->gpr[16];
        begin_owner(shard | (dst[0] - shard >= 0x40u ? 1u : 0u), 0);
        s.build->owners[s.owner].shard = 1;
        s.build->owners[s.owner].life = (int)(rd((shard + 0x6Au) & ~3u) >> 16);
    }
    record(cpu, 3, src, dst);
}

static void on_billboard(struct CPUState *cpu, uint32_t address) {
    (void)address;
    if (!s.enabled || s.drawing || s.nbb >= DD_BB_MAX) return;
    const DDBillboard b = { cpu->gpr[4], cpu->gpr[5], rd(DD_BB_PACKETS) };
    s.bb[s.nbb++] = b;
}

/* Their quads become ordinary recorded vertices: view = position + (x, y). */
static void record_billboards(void) {
    Frame *f = s.build;
    f->ofx = DD_BB_OFX; f->ofy = DD_BB_OFY; f->hh = DD_BB_HH;
    for (uint32_t i = 0; i < s.nbb; i++) {
        const DDBillboard *b = &s.bb[i];
        const uint32_t n = rd(b->shape + 0x14u), quads = rd(b->shape + 0x10u);
        const double t[3] = { (int32_t)rd(b->obj + 0x2Cu), (int32_t)rd(b->obj + 0x30u), (int32_t)rd(b->obj + 0x34u) };
        if (!in_ram(b->packets) || n > DD_BB_QUADS || t[2] < 1 || f->nowners >= MAX_OWNERS) continue;
        begin_owner(b->obj, 0);
        Owner *o = &f->owners[s.owner];
        o->r[0] = 1; o->r[4] = -DD_BB_YS; o->r[8] = 1;
        memcpy(o->t, t, sizeof t); o->has_view = 1;
        for (uint32_t k = 0; k < n * 4u && f->nverts < MAX_VERTS - 1; k++) {
            const uint32_t src = quads + (k >> 2) * 0x24u + 0x14u + (k & 3u) * 4u, xy = rd(src);
            Vert *v = &f->verts[f->nverts];
            v->owner = s.owner; v->ptr = src;
            v->v[0] = (int16_t)xy; v->v[1] = (int16_t)(xy >> 16); v->v[2] = 0;
            const double p[3] = { v->v[0], v->v[1], 0 };
            project(o->r, o->t, p, f->ofx, f->ofy, f->hh, v->h);
            const uint32_t h = mix(o->key, src) & (HASH - 1);
            f->vnext[f->nverts] = f->vhash[h];
            f->vhash[h] = (int32_t)f->nverts++;
            s.out[ram(b->packets + (k >> 2) * 0x28u + 8u + (k & 3u) * 8u) >> 2] = (uint16_t)f->nverts;
        }
    }
    s.nbb = 0;
}

/* ---- GP0 packets ---------------------------------------------------------- */

static int cmd_words(uint32_t op, uint32_t avail) {
    if (op >= 0x20u && op <= 0x3Fu) {
        const int nv = (op & 8u) ? 4 : 3;
        return 1 + nv * (1 + ((op & 4u) != 0) + ((op & 16u) != 0)) - ((op & 16u) != 0);
    }
    if (op >= 0x60u && op <= 0x7Fu) return 2 + ((op & 4u) != 0) + (((op >> 3) & 3u) == 0);
    if (op >= 0x40u && op <= 0x5Fu) return (op & 8u) ? (int)avail : (op & 16u) ? 4 : 3;
    if (op == 0x02u) return 3;
    if (op >= 0x80u && op <= 0xDFu) return -1;   /* VRAM transfer */
    return 1;
}
static int poly_stride(uint32_t op) { return 1 + ((op & 4u) != 0) + ((op & 16u) != 0); }

/* Texture identity of a sprite or CPU-placed polygon: all but positions. */
static uint32_t loose_key(const uint32_t *w, int n) {
    const uint32_t op = w[0] >> 24;
    uint32_t k = mix(op, 0x1234u);
    for (int i = 1; i < n; i++) {
        const int vertex = op < 0x40u ? (i - 1) % poly_stride(op) == 0 : i == 1;
        if (!vertex) k = mix(k, w[i]);
    }
    return k;
}

/* DrawOTag(a0): the build frame is complete. Copy its list. */
static void on_draw_otag(struct CPUState *cpu, uint32_t address) {
    (void)address;
    if (!s.enabled || s.drawing) return;
    Frame *f = s.build;
    record_billboards();
    uint32_t node = cpu->gpr[4] & 0x00FFFFFFu;
    int ok = 1, ended = 0;
    for (uint32_t guard = 0; guard < 0x8000u; guard++) {
        if (node >= 0x00800000u) { ok = 0; break; }
        node = ram(node);                       /* RAM mirrors: some links go through one */
        const uint32_t tag = rd(0x80000000u | node), len = tag >> 24;
        if (len) {
            if (f->nnodes >= MAX_NODES || f->nwords + len > MAX_WORDS) { ok = 0; break; }
            Node *n = &f->nodes[f->nnodes++];
            n->addr = node; n->word = f->nwords; n->count = len;
            for (uint32_t i = 0; i < len; i++) {
                const uint32_t a = node + 4u + i * 4u;
                f->words[f->nwords + i] = rd(0x80000000u | a);
                f->ref[f->nwords + i] = s.out[ram(a) >> 2];
            }
            for (uint32_t i = 0; i < len;) {
                const uint32_t *w = &f->words[f->nwords + i], op = w[0] >> 24;
                const int c = cmd_words(op, len - i);
                if (c < 0 || (uint32_t)c > len - i) { ok = 0; break; }
                const int poly = op >= 0x20u && op <= 0x3Fu, rect = op >= 0x60u && op <= 0x7Fu;
                if (poly) f->polys++;
                if ((poly && !f->ref[f->nwords + i + 1]) || rect) {
                    if (f->nloose < MAX_LOOSE) {
                        Loose *l = &f->loose[f->nloose++];
                        l->word = f->nwords + i; l->key = loose_key(w, c);
                        l->x = (int16_t)(w[1] & 0xFFFFu); l->y = (int16_t)(w[1] >> 16);
                    }
                }
                i += (uint32_t)c;
            }
            f->nwords += len;
        }
        if (!ok) break;
        if ((tag & 0x00FFFFFFu) == 0x00FFFFFFu) { ended = 1; break; }
        node = tag & 0x00FFFFFFu;
    }
    /* Release the RAM-word map for the next frame. */
    memset(s.out, 0, (0x200000u >> 2) * sizeof *s.out);

    GpuDrawingEnvironment e;
    gpu_get_drawing_environment(&e);
    f->env_left = (int)e.area.left; f->env_top = (int)e.area.top;
    f->env_right = (int)e.area.right; f->env_bottom = (int)e.area.bottom;
    f->off_x = e.area.offset_x; f->off_y = e.area.offset_y;
    f->env_mode = e.mode; f->env_twin = e.texture_window;
    f->valid = ok && ended && f->polys >= MIN_POLYS && f->nverts > 64u;

    Frame *old = s.prev;
    s.prev = s.cur; s.cur = f; s.build = old;
    frame_reset(old);
    s.owner = 0;
    s.ticks = 0;
    s.armed = s.cur->valid && s.prev->valid;
    s.flips++;
}

static double clampd(double v, double lo, double hi) { return v < lo ? lo : v > hi ? hi : v; }

/* ---- Motion --------------------------------------------------------------- */

static int inverse(const double m[9], double o[9]) {
    const double a = m[4]*m[8]-m[5]*m[7], b = m[5]*m[6]-m[3]*m[8], c = m[3]*m[7]-m[4]*m[6];
    const double d = m[0]*a + m[1]*b + m[2]*c;
    if (!(fabs(d) > 1e-6)) return 0;
    o[0]=a/d; o[1]=(m[2]*m[7]-m[1]*m[8])/d; o[2]=(m[1]*m[5]-m[2]*m[4])/d;
    o[3]=b/d; o[4]=(m[0]*m[8]-m[2]*m[6])/d; o[5]=(m[2]*m[3]-m[0]*m[5])/d;
    o[6]=c/d; o[7]=(m[1]*m[6]-m[0]*m[7])/d; o[8]=(m[0]*m[4]-m[1]*m[3])/d;
    return 1;
}

/* Previous view space from this one, for the static world: x' = R x + T. */
static int camera_motion(const Frame *p, const Frame *n, double R[9], double T[3]) {
    int best = -1, bestp = -1;
    double depth = 1e18;
    for (uint32_t i = 0; i < n->nowners; i++) {
        const Owner *o = &n->owners[i];
        if (!o->scenery || !o->has_view) continue;
        const int j = find_owner(p, o->key);
        if (j < 0 || !p->owners[j].has_view) continue;
        if (fabs(o->t[2]) < depth) { depth = fabs(o->t[2]); best = (int)i; bestp = j; }
    }
    if (best < 0) return 0;
    double inv[9];
    const Owner *a = &n->owners[best], *b = &p->owners[bestp];
    if (!inverse(a->r, inv)) return 0;
    for (int i = 0; i < 3; i++) {
        for (int j = 0; j < 3; j++)
            R[i*3+j] = b->r[i*3]*inv[j] + b->r[i*3+1]*inv[3+j] + b->r[i*3+2]*inv[6+j];
        T[i] = b->t[i] - (R[i*3]*a->t[0] + R[i*3+1]*a->t[1] + R[i*3+2]*a->t[2]);
    }
    return 1;
}

typedef struct { int ok; double R[9], T[3]; } Camera;

/* Where this frame's vertex was in the previous frame. */
static int previous(const Vert *v, const Camera *cam, double h[3]) {
    const Frame *n = s.cur, *p = s.prev;
    const Owner *o = &n->owners[v->owner];
    for (int32_t i = p->vhash[mix(o->key, v->ptr) & (HASH - 1)]; i >= 0; i = p->vnext[i])
        if (p->verts[i].ptr == v->ptr && p->owners[p->verts[i].owner].key == o->key) {
            memcpy(h, p->verts[i].h, 3 * sizeof *h);
            s.m_exact++;
            return 1;
        }
    if (o->shard) return 0;                             /* new debris */
    const double x[3] = { v->v[0], v->v[1], v->v[2] };
    const int j = find_owner(p, o->key);
    if (j >= 0 && p->owners[j].has_view) {
        project(p->owners[j].r, p->owners[j].t, x, p->ofx, p->ofy, p->hh, h);
        s.m_owner++;
        return 1;
    }
    if (cam->ok) {                                  /* just came into view */
        const double q[3] = { (v->h[0] - n->ofx * v->h[2]) / n->hh,
                              (v->h[1] - n->ofy * v->h[2]) / n->hh, v->h[2] };
        project(cam->R, cam->T, q, p->ofx, p->ofy, p->hh, h);
        s.m_camera++;
        return 1;
    }
    s.m_none++;
    return 0;
}

/* An object that turns a lot in one image (tumbling debris, a spinning car)
 * cannot have its vertices moved in straight lines: they would collapse
 * towards the axis. Turn it instead: view' = Q^alpha * previous rotation, with
 * the translation still moving linearly. Q is a rotation up to a change of
 * basis (the projection may scale rows), so its powers come from Q and its
 * inverse, not from its transpose. */
static void prepare_spin(void) {
    static const double id[9] = { 1,0,0, 0,1,0, 0,0,1 };
    for (uint32_t i = 0; i < s.cur->nowners; i++) {
        Owner *o = &s.cur->owners[i];
        o->spin = 0;
        const int j = o->has_view ? find_owner(s.prev, o->key) : -1;
        if (j < 0 || !s.prev->owners[j].has_view) continue;
        const Owner *p = &s.prev->owners[j];
        double inv[9], q[9], qi[9];
        if (o->shard) {                 /* keep this image's shape, move its position */
            const int same = p->life >= o->life;          /* else the record was reused */
            memcpy(o->mr, o->r, sizeof o->mr);
            for (int c = 0; c < 3; c++) o->mt[c] = same ? p->t[c] + (o->t[c] - p->t[c]) * s.alpha : o->t[c];
            o->spin = 1;
            s.m_spin++;
            continue;
        }
        if (!inverse(p->r, inv)) continue;
        for (int r = 0; r < 3; r++) for (int c = 0; c < 3; c++)
            q[r*3+c] = o->r[r*3]*inv[c] + o->r[r*3+1]*inv[3+c] + o->r[r*3+2]*inv[6+c];
        const double cs = clampd((q[0] + q[4] + q[8] - 1) / 2, -1, 1), th = acos(cs), sn = sin(th);
        if (th < 0.25 || !inverse(q, qi)) continue;
        for (int c = 0; c < 3; c++) o->mt[c] = p->t[c] + (o->t[c] - p->t[c]) * s.alpha;
        if (sn < 0.05) memcpy(o->mr, o->r, sizeof o->mr);      /* half a turn: no defined axis */
        else {
            const double a = sin(s.alpha * th) / (2 * sn), b = (1 - cos(s.alpha * th)) / (2 * (1 - cs));
            double m[9];
            for (int k = 0; k < 9; k++) m[k] = id[k] + a * (q[k] - qi[k]) + b * (q[k] + qi[k] - 2 * id[k]);
            for (int r = 0; r < 3; r++) for (int c = 0; c < 3; c++)
                o->mr[r*3+c] = m[r*3]*p->r[c] + m[r*3+1]*p->r[3+c] + m[r*3+2]*p->r[6+c];
        }
        o->spin = 1;
        s.m_spin++;
    }
}

/* A camera cut is not motion: median-like test on a sample of vertices. */
static int is_cut(const Camera *cam) {
    uint32_t seen = 0, far_ = 0;
    double sum = 0;
    const uint32_t step = s.cur->nverts / 256u + 1u;
    for (uint32_t i = 0; i < s.cur->nverts; i += step) {
        const Vert *v = &s.cur->verts[i];
        double h[3];
        if (v->h[2] < 256 || !previous(v, cam, h) || h[2] < 256) continue;
        const double dx = v->h[0] / v->h[2] - h[0] / h[2], dy = v->h[1] / v->h[2] - h[1] / h[2];
        const double d = sqrt(dx * dx + dy * dy);
        sum += d > 200 ? 200 : d;
        seen++;
        if (d > 90) far_++;
    }
    s.step = seen ? sum / seen : 0;
    return seen < 16u || far_ * 2u > seen;
}

/* The packet word and PGXP receipt the GTE would have produced for h. */
static uint32_t vertex_word(uint32_t addr, const double h[3]) {
    const Frame *n = s.cur;
    const double z = floor(h[2]), hh = n->hh;
    double x, y;
    if (h[2] >= 1 && hh < 2 * z) {
        x = h[0] / h[2]; y = h[1] / h[2];
    } else {                                        /* divide overflow, near or behind */
        const double q = z > 0 ? clampd(hh / z, 0, 1.99998) : 1.99998;
        x = n->ofx + clampd((h[0] - n->ofx * h[2]) / hh, -32768, 32767) * q;
        y = n->ofy + clampd((h[1] - n->ofy * h[2]) / hh, -32768, 32767) * q;
    }
    const int ix = (int)clampd(floor(x), -1024, 1023), iy = (int)clampd(floor(y), -1024, 1023);
    const uint32_t word = ((uint32_t)(uint16_t)(int16_t)iy << 16) | (uint16_t)(int16_t)ix;
    PGXPNativeWord w;
    memset(&w, 0, sizeof w);
    const uint32_t a = 0x80000000u | addr;
    if (pgxp_capture_word_shadow(a, word, &w.word) && pgxp_enabled()) {
        w.word.valid = 1;
        w.word.x16 = (int32_t)(clampd(x, -30000, 30000) * 65536.0);
        w.word.y16 = (int32_t)(clampd(y, -30000, 30000) * 65536.0);
        w.word.z = (uint16_t)clampd(z, 0, 65535);
        w.word.flags = (uint16_t)(PGXP_F_VXY | PGXP_F_PROJECTION | (w.word.z ? PGXP_F_VZ : 0));
        w.word.projection.x = (float)h[0]; w.word.projection.y = (float)h[1];
        w.word.projection.z = (float)h[2]; w.word.projection.near_z = (float)(hh / 2);
        (void)pgxp_native_publish_words(&a, &w, 1);
    }
    return word;
}

/* Nearest same-texture primitive of the previous list, within one step. */
static int loose_previous(uint32_t key, int x, int y, const uint32_t **words) {
    const Frame *p = s.prev;
    int best = 64 * 64;
    *words = NULL;
    for (uint32_t i = 0; i < p->nloose; i++) {
        const Loose *l = &p->loose[i];
        if (l->key != key) continue;
        const int dx = l->x - x, dy = l->y - y, d = dx * dx + dy * dy;
        if (d < best) { best = d; *words = &p->words[l->word]; }
    }
    return *words != NULL;
}

static uint32_t mid_xy(uint32_t a, uint32_t b) {
    const double bx = (int16_t)b, by = (int16_t)(b >> 16);      /* a: this list, b: previous */
    const int x = (int)floor(bx + ((int16_t)a - bx) * s.alpha + 0.5);
    const int y = (int)floor(by + ((int16_t)(a >> 16) - by) * s.alpha + 0.5);
    return ((uint32_t)(uint16_t)(int16_t)y << 16) | (uint16_t)(int16_t)x;
}

/* ---- The halfway image ----------------------------------------------------- */

static void draw_halfway(void) {
    Frame *n = s.cur;
    GpuDisplayInfo di;
    gpu_get_display_info(&di);
    const int dy = (int)di.display_y - n->env_top;
    if (di.disabled || (int)di.display_x != n->env_left || (dy != 256 && dy != -256) ||
        n->env_bottom + dy > 511 || n->env_top + dy < 0) { s.skipped++; return; }
    s.m_exact = s.m_owner = s.m_camera = s.m_none = s.m_loose = s.m_loose_none = 0;
    Camera cam;
    cam.ok = camera_motion(s.prev, n, cam.R, cam.T);
    if (n->hh != s.prev->hh || is_cut(&cam)) { s.cuts++; return; }
    s.m_exact = s.m_owner = s.m_camera = s.m_none = s.m_spin = 0;
    prepare_spin();
    if (!gpu_pass_checkpoint_save()) { s.skipped++; return; }
    s.drawing = 1;

    gpu_ws_native_list_begin();
    for (uint32_t i = 0; i < n->nnodes; i++)
        gpu_ws_native_list_node(n->nodes[i].addr, (n->nodes[i].count << 24) | 0x00FFFFFFu,
                                &n->words[n->nodes[i].word]);
    gpu_ws_native_list_end();
    gpu_ws_begin_linked_list();
    {
        const uint32_t env[6] = {
            0xE3000000u | (uint32_t)n->env_left | ((uint32_t)(n->env_top + dy) << 10),
            0xE4000000u | (uint32_t)n->env_right | ((uint32_t)(n->env_bottom + dy) << 10),
            0xE5000000u | ((uint32_t)n->off_x & 0x7FFu) | (((uint32_t)(n->off_y + dy) & 0x7FFu) << 11),
            0xE1000000u | (n->env_mode & 0x3FFFu), 0xE2000000u | (n->env_twin & 0xFFFFFu), 0xE6000000u };
        for (int i = 0; i < 6; i++) { gpu_set_gp0_source(0xFFFFFFFFu); gpu_write_gp0(env[i]); }
    }
    int offscreen = 0;                  /* drawing into a texture page */
    static uint32_t out[256];
    for (uint32_t i = 0; i < n->nnodes; i++) {
        const Node *nd = &n->nodes[i];
        const uint32_t *w = &n->words[nd->word];
        memcpy(out, w, nd->count * sizeof *out);
        for (uint32_t k = 0; k < nd->count;) {
            const uint32_t op = w[k] >> 24;
            const int c = cmd_words(op, nd->count - k);
            if (op == 0xE3u) {
                const int x = (int)(w[k] & 0x3FFu), y = (int)((w[k] >> 10) & 0x1FFu);
                offscreen = !(y >= n->env_top && y <= n->env_bottom && x >= n->env_left && x <= n->env_right);
                out[k] = offscreen ? 0 : (w[k] & ~(0x1FFu << 10)) | ((uint32_t)(y + dy) << 10);
            } else if (op == 0xE4u) {
                const int y = (int)((w[k] >> 10) & 0x1FFu);
                out[k] = offscreen ? 0 : (w[k] & ~(0x1FFu << 10)) | ((uint32_t)clampd(y + dy, 0, 511) << 10);
            } else if (op == 0xE5u) {
                const int y = sx11((w[k] >> 11) & 0x7FFu);
                out[k] = offscreen ? 0 : (w[k] & ~(0x7FFu << 11)) | (((uint32_t)(y + dy) & 0x7FFu) << 11);
            } else if (op == 0x02u) {
                const int y = (int)((w[k + 1] >> 16) & 0x1FFu), x = (int)(w[k + 1] & 0x3FFu);
                if (y >= n->env_top && y <= n->env_bottom && x <= n->env_right)
                    out[k + 1] = (w[k + 1] & 0xFFFFu) | ((uint32_t)(y + dy) << 16);
                else out[k] = out[k + 1] = out[k + 2] = 0;
            } else if (offscreen && op >= 0x20u && op <= 0x7Fu) {
                memset(&out[k], 0, (size_t)c * sizeof *out);    /* that texture is already drawn */
            } else if (op >= 0x20u && op <= 0x3Fu && n->ref[nd->word + k + 1]) {
                const int nv = (op & 8u) ? 4 : 3, st = poly_stride(op);
                double h[4][3];
                int all = 1;
                for (int v = 0; v < nv; v++) {
                    const uint16_t r = n->ref[nd->word + k + 1 + (uint32_t)(v * st)];
                    double q[3];
                    if (!r) { all = 0; break; }
                    const Vert *cv = &n->verts[r - 1];
                    const Owner *co = &n->owners[cv->owner];
                    if (co->spin) {
                        const double x[3] = { cv->v[0], cv->v[1], cv->v[2] };
                        project(co->mr, co->mt, x, n->ofx, n->ofy, n->hh, h[v]);
                    } else if (previous(cv, &cam, q))
                        for (int j = 0; j < 3; j++) h[v][j] = q[j] + (cv->h[j] - q[j]) * s.alpha;
                    else memcpy(h[v], cv->h, sizeof h[v]);
                }
                if (all) for (int v = 0; v < nv; v++) {
                    const uint32_t at = k + 1 + (uint32_t)(v * st);
                    out[at] = vertex_word(nd->addr + 4u + at * 4u, h[v]);
                }
            } else if ((op >= 0x20u && op <= 0x3Fu) || (op >= 0x60u && op <= 0x7Fu)) {
                const uint32_t *pw;
                if (loose_previous(loose_key(&w[k], c), (int16_t)w[k + 1], (int16_t)(w[k + 1] >> 16), &pw)) {
                    const int poly = op <= 0x3Fu, nv = poly ? ((op & 8u) ? 4 : 3) : 1;
                    const int st = poly ? poly_stride(op) : 1;
                    for (int v = 0; v < nv; v++)
                        out[k + 1 + (uint32_t)(v * st)] = mid_xy(w[k + 1 + (uint32_t)(v * st)], pw[1 + v * st]);
                    s.m_loose++;
                } else s.m_loose_none++;
            }
            k += (uint32_t)(c < 1 ? 1 : c);
        }
        gpu_submit_gp0_node(nd->addr, nd->count, out);
    }
    gpu_ws_end_linked_list();
    gpu_pass_checkpoint_restore();
    s.drawing = 0;
    s.drawn++;
}

static void on_vblank(void) {
    if (!s.enabled) return;
    s.vblanks++;
    if (++s.ticks == 2u && s.armed) { s.armed = 0; draw_halfway(); }
    if (s.trace && s.vblanks % 100u == 0u) {
        struct timespec now; static double last;
        timespec_get(&now, TIME_UTC);
        const double at = (double)now.tv_sec + now.tv_nsec * 1e-9;
        fprintf(stdout, "[dd-fi] %.1f/s vblanks=%u flips=%u drawn=%u skipped=%u cuts=%u step=%.1f "
                "exact=%u owner=%u camera=%u none=%u loose=%u loose_none=%u spin=%u\n",
                last > 0 ? 100.0 / (at - last) : 0.0, (unsigned)s.vblanks, (unsigned)s.flips, (unsigned)s.drawn, (unsigned)s.skipped,
                (unsigned)s.cuts, s.step, (unsigned)s.m_exact, (unsigned)s.m_owner,
                (unsigned)s.m_camera, (unsigned)s.m_none, (unsigned)s.m_loose, (unsigned)s.m_loose_none, (unsigned)s.m_spin);
        last = at;
        fflush(stdout);
    }
}

/* ---- Activation ------------------------------------------------------------ */

static void restart(void) {
    if (!s.enabled) return;
    frame_reset(s.build); frame_reset(s.cur); frame_reset(s.prev);
    memset(s.out, 0, (0x200000u >> 2) * sizeof *s.out);
    s.owner = 0; s.ticks = 0; s.armed = 0; s.nbb = 0;
}
static void deactivate(void) { s.enabled = 0; s.armed = 0; }
static void activate(void) {
    const char *env = getenv("DD_FI_TRACE");
    if (!s.build) s.build = (Frame *)calloc(1, sizeof(Frame));
    if (!s.cur) s.cur = (Frame *)calloc(1, sizeof(Frame));
    if (!s.prev) s.prev = (Frame *)calloc(1, sizeof(Frame));
    if (!s.out) s.out = (uint16_t *)calloc(0x200000u >> 2, sizeof *s.out);
    s.enabled = s.build && s.cur && s.prev && s.out && !getenv("DD_LIAISON");   /* the Godot version draws by itself */
    s.trace = env && env[0] == '1';
    env = getenv("DD_FI_ALPHA");
    s.alpha = env && *env ? atof(env) : 0.5;
    restart();
}

PSX_MOD_CONSTRUCTOR(dd_register_interp)
{
    static const struct { uint32_t address; PSXModFunctionEntryCallback fn; } hooks[] = {
        { DD_DRAW_OTAG, on_draw_otag }, { DD_BILLBOARD, on_billboard },
        { 0x80089C40u, on_scenery },                    /* scenery and track objects */
        { 0x8001A850u, on_object },                        /* trees, signs, debris */
        { 0x8001B26Cu, on_object }, { 0x8001B64Cu, on_object },
        { 0x800A3A78u, on_rtp4 }, { 0x800A3B48u, on_rtp4 }, { 0x800A3E4Cu, on_rtp4 },
        { 0x800A3D24u, on_rtp3 }, { 0x800A5B54u, on_rtp3 },
    };
    (void)psx_mod_register_activation_plugin(PLUGIN_ID, activate);
    (void)psx_mod_register_session_reset_plugin(PLUGIN_ID, deactivate);
    (void)psx_mod_register_savestate_plugin(PLUGIN_ID, restart);
    (void)psx_mod_register_vblank_plugin(PLUGIN_ID, on_vblank);
    for (size_t i = 0; i < sizeof hooks / sizeof hooks[0]; i++)
        if (!psx_mod_register_function_entry_plugin(PLUGIN_ID, hooks[i].address, hooks[i].fn))
            fprintf(stderr, "[dd-fi] hook %08X not registered\n", (unsigned)hooks[i].address);
}
