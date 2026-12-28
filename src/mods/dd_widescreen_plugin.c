/* dd_widescreen_plugin.c - dd.enhancement.widescreen ("Ecran large").
 *
 * Native-wide widescreen for Destruction Derby (SCES-00008) races, after the
 * pattern of RidgeRacerType4Recomp's r4.enhancement.widescreen: psxrecomp's
 * native-wide renderer keeps the game's projection and rasterises the extra
 * columns into a wider surface. This plugin supplies the title-specific parts:
 *
 *   - activation: the View option (Fit to Window, 16:9, 21:9);
 *   - a world-scene predicate, so only 3D scenes (races and the attract
 *     replay) widen; menus, loading screens and movies stay 4:3;
 *   - HUD anchoring: at DrawOTag the frame's GPU list is walked and the HUD
 *     sprites are tagged left or right, so the compositor moves them to the
 *     edges of the wide frame.
 *
 * Evidence (4 Dec 2026, race frame 2959 of a GP0 dump, analysis/frames):
 *   - DrawOTag is 0x800A7AE0 (PsyQ libgpu: a1 = a0, then GEnv->addque(cwc,
 *     ot, 0); its debug branch calls 0x800AAE14). Game callers include
 *     0x800405F0, 0x8007311C and 0x800846D4.
 *   - A race frame is one list: a leading run of 12 backdrop sprites plus a
 *     fill (OT rank 0, sky and ground), 3D polygons (ranks 5..1019), then the
 *     HUD (last rank): sprites only ("Race Points", "Lap no.", the position
 *     counter, the damage icon) plus the polygons that render the damage car
 *     into an off-screen texture. Every sprite after the first polygon was
 *     HUD there. The "1st/2nd/3rd" markers over rival cars are sprites too,
 *     but the game depth-sorts them with the world (a wall hides them), so
 *     only the sprites in the last populated ordering-table entry are HUD.
 *   - The draw offset X is 0 in both buffers (E5 0x00000 / 0x40000 = y 256).
 *
 * The game's screen-X culling needs no widening: the revealed bands already
 * fill with scenery (the EXE has no slti/sltiu against 320).
 *
 * No guest memory is written and no guest code is patched. Everything is
 * inert unless the package is enabled: the entry hook runs only while the mod
 * plan activates this plugin, and activation is the only thing that sets
 * s_enabled.
 */
#include "mod_plugins.h"
#include "cpu_state.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define PKG       "dd.enhancement.widescreen"
#define FEATURE   "widescreen"
#define PLUGIN_ID "dd.widescreen"

#define DD_DRAW_OTAG_FN 0x800A7AE0u

/* A 3D scene draws hundreds of polygons per list (a race frame: 590). The
 * menus are sprite screens. */
#define DD_WORLD_MIN_POLYS   64u
/* VBlanks a world list keeps the scene wide (DD flips every 2 VBlanks;
 * loading pauses longer than this fall back to 4:3). */
#define DD_WORLD_HOLD_VBLANKS 8u

#define DD_WALK_MAX_NODES   32768
#define DD_HUD_MAX          512

typedef struct {
    uint32_t key;          /* the word before the GP0 command (role key) */
    int16_t x0, y0, x1, y1;
    int16_t group;
    uint32_t slot;         /* ordering-table entries walked before it */
} DDHudPrim;

static struct {
    int enabled, trace;
    uint32_t vblanks;
    uint32_t world_stamp;      /* vblank of the last world list */
    int world_seen;
    uint32_t prev_keys[DD_HUD_MAX];
    int nprev;
    /* diagnostics */
    uint32_t lists, tags, last_polys, last_sprites, last_hud, last_groups;
} s;

static uint32_t rd32(uint32_t a) { return psx_mod_read_word(0x80000000u | (a & 0x001FFFFFu)); }

/* ---- scene ----------------------------------------------------------------- */

/* Original mode, asked for by the Godot version: the plain 4:3 picture. */
static int plain;
void dd_widescreen_mode(int on) { plain = !on; }

static int dd_world_scene(void)
{
    return !plain && s.enabled && s.world_seen &&
           (uint32_t)(s.vblanks - s.world_stamp) <= DD_WORLD_HOLD_VBLANKS;
}

static void dd_vblank(void)
{
    s.vblanks++;
    if (s.trace && s.vblanks % 250u == 0u) {
        fprintf(stdout, "[dd-ws] margin=%d world=%d lists=%u polys=%u sprites=%u hud=%u groups=%u tags=%u\n",
                (int)psx_mod_widescreen_x_margin(), dd_world_scene(), (unsigned)s.lists,
                (unsigned)s.last_polys, (unsigned)s.last_sprites, (unsigned)s.last_hud, (unsigned)s.last_groups,
                (unsigned)s.tags);
        fflush(stdout);
    }
}

/* ---- GP0 decoding ------------------------------------------------------------ */

/* Words in a GP0 drawing command (0 for anything this walker does not draw:
 * environment, transfer and fill commands are handled by the caller). */
static int gp0_poly_words(uint32_t op)
{
    /* 0x20-0x3F polygons: bit 3 quad, bit 2 textured, bit 4 gouraud. */
    int verts = (op & 0x08u) ? 4 : 3;
    int per = 1 + ((op & 0x04u) ? 1 : 0) + ((op & 0x10u) ? 1 : 0);
    return 1 + verts * per - ((op & 0x10u) ? 1 : 0);
}

static int gp0_rect_words(uint32_t op)
{
    /* 0x60-0x7F rectangles: bit 2 textured; size bits 3-4: 0 variable. */
    int w = 2 + ((op & 0x04u) ? 1 : 0);
    if (((op >> 3) & 3u) == 0u) w++;
    return w;
}

static int16_t sx11(uint32_t v) { v &= 0x7FFu; return (int16_t)(v & 0x400u ? (int)v - 0x800 : (int)v); }

/* ---- HUD grouping ------------------------------------------------------------ */

static int dd_find(DDHudPrim *p, int i)
{
    while (p[i].group != i) i = p[i].group = p[p[i].group].group;
    return i;
}

static int dd_near(const DDHudPrim *a, const DDHudPrim *b)
{
    /* Same row (vertical overlap) and horizontally touching within 6 px:
     * pieces of one widget ("Lap no." label + digits) move together. */
    if (a->y1 <= b->y0 || b->y1 <= a->y0) return 0;
    return a->x0 <= b->x1 + 6 && b->x0 <= a->x1 + 6;
}

/* ---- DrawOTag hook ------------------------------------------------------------ */

static void dd_draw_otag(struct CPUState *cpu, uint32_t address)
{
    (void)address;
    if (!s.enabled) return;

    /* Untag last list's HUD packets first: the buffer they live in is
     * reused for other packets. */
    for (int i = 0; i < s.nprev; i++) psx_mod_tag_hud_primitive(s.prev_keys[i], 0);
    s.nprev = 0;

    static DDHudPrim hud[DD_HUD_MAX];
    int nhud = 0;
    uint32_t polys = 0, sprites = 0;
    int16_t off_x = 0;
    uint32_t slot = 0;
    uint32_t node = cpu->gpr[4] & 0x00FFFFFFu;

    for (int n = 0; n < DD_WALK_MAX_NODES && node != 0x00FFFFFFu; n++) {
        if (node >= 0x00200000u) break;                 /* outside main RAM */
        uint32_t tag = rd32(node);
        uint32_t len = tag >> 24;
        uint32_t w = 0;
        if (len == 0u) slot++;                         /* an ordering-table entry */
        while (w < len) {
            uint32_t addr = node + 4u + 4u * w;
            uint32_t cmd = rd32(addr);
            uint32_t op = cmd >> 24;
            int words = 1;
            if (op >= 0x20u && op <= 0x3Fu) {
                words = gp0_poly_words(op);
                polys++;
            } else if (op >= 0x60u && op <= 0x7Fu) {
                words = gp0_rect_words(op);
                sprites++;
                /* Leading backdrop sprites (before any polygon) are world. */
                if (polys > 0 && nhud < DD_HUD_MAX && w + (uint32_t)words <= len) {
                    uint32_t xy = rd32(addr + 4u);
                    int16_t x = (int16_t)(xy & 0xFFFFu), y = (int16_t)(xy >> 16);
                    int16_t ww, hh;
                    switch ((op >> 3) & 3u) {
                    case 1: ww = hh = 1; break;
                    case 2: ww = hh = 8; break;
                    case 3: ww = hh = 16; break;
                    default: {
                        uint32_t wh = rd32(addr + 4u * (uint32_t)(words - 1));
                        ww = (int16_t)(wh & 0x3FFu); hh = (int16_t)((wh >> 16) & 0x1FFu);
                    }
                    }
                    DDHudPrim *h = &hud[nhud];
                    h->key = 0x80000000u | (addr - 4u);
                    h->x0 = (int16_t)(x + off_x); h->x1 = (int16_t)(x + off_x + ww);
                    h->y0 = y; h->y1 = (int16_t)(y + hh);
                    h->group = (int16_t)nhud;
                    h->slot = slot;
                    nhud++;
                }
            } else if (op == 0xE5u) {
                off_x = sx11(cmd);
            } else if (op >= 0x40u && op <= 0x5Fu) {
                /* lines: polyline terminated by 0x5xxx5xxx; skip conservatively */
                words = (op & 0x08u) ? (int)(len - w) : ((op & 0x10u) ? 4 : 3);
            } else if (op == 0x02u) {
                words = 3;
            } else if (op >= 0x80u && op <= 0x9Fu) {
                words = 4;
            } else if (op >= 0xA0u && op <= 0xBFu) {
                words = (int)(len - w);                /* CPU->VRAM data follows */
            } else if (op >= 0xC0u && op <= 0xDFu) {
                words = 3;
            }
            if (words < 1) words = 1;
            w += (uint32_t)words;
        }
        node = tag & 0x00FFFFFFu;
    }

    s.lists++;
    s.last_polys = polys;
    s.last_sprites = sprites;
    if (polys >= DD_WORLD_MIN_POLYS) {
        s.world_stamp = s.vblanks;
        s.world_seen = 1;
    }
    if (psx_mod_widescreen_x_margin() <= 0 || !dd_world_scene() || nhud == 0) {
        s.last_groups = 0;
        return;
    }

    /* The HUD is the last thing drawn: keep only the sprites linked from the
     * same ordering-table entry as the last one (world-sorted sprites such as
     * the position markers sit in earlier entries). */
    {
        uint32_t hud_slot = hud[nhud - 1].slot;
        int k = 0;
        for (int i = 0; i < nhud; i++)
            if (hud[i].slot == hud_slot) {
                hud[k] = hud[i];
                hud[k].group = (int16_t)k;
                k++;
            }
        nhud = k;
        s.last_hud = (uint32_t)k;
    }

    /* Group touching pieces, then anchor each group by its centre: left
     * third -> left edge, right third -> right edge, middle stays centred. */
    for (int i = 0; i < nhud; i++)
        for (int j = i + 1; j < nhud; j++)
            if (dd_near(&hud[i], &hud[j])) {
                int a = dd_find(hud, i), b = dd_find(hud, j);
                if (a != b) hud[b].group = (int16_t)a;
            }
    int32_t width = (int32_t)psx_mod_display_width();
    if (width <= 0) width = 320;
    int groups = 0;
    for (int i = 0; i < nhud; i++) {
        int r = dd_find(hud, i);
        if (r != i) continue;
        groups++;
        int16_t gx0 = hud[i].x0, gx1 = hud[i].x1;
        for (int j = 0; j < nhud; j++)
            if (dd_find(hud, j) == r) {
                if (hud[j].x0 < gx0) gx0 = hud[j].x0;
                if (hud[j].x1 > gx1) gx1 = hud[j].x1;
            }
        int32_t c2 = (int32_t)gx0 + gx1;            /* 2 * centre */
        int edge = 3 * c2 < 2 * width ? -1 : 3 * c2 > 4 * width ? 1 : 0;
        if (!edge) continue;
        for (int j = 0; j < nhud; j++)
            if (dd_find(hud, j) == r) {
                psx_mod_tag_hud_primitive(hud[j].key, edge);
                if (s.nprev < DD_HUD_MAX) s.prev_keys[s.nprev++] = hud[j].key;
                s.tags++;
            }
    }
    s.last_groups = (uint32_t)groups;
}

/* ---- activation ------------------------------------------------------------- */

static void dd_widescreen_activate(void)
{
    char choice[16];
    const char *env = getenv("DD_WS_TRACE");
    memset(&s, 0, sizeof s);
    s.enabled = 1;
    s.trace = env && env[0] == '1';

    if (!psx_mod_option_value(PKG, FEATURE, "aspect", choice, sizeof choice))
        strcpy(choice, "Fit");
    if (!strcmp(choice, "21:9")) {
        (void)psx_mod_set_fixed_display_aspect(21u, 9u);
    } else {
        (void)psx_mod_set_fixed_display_aspect(16u, 9u);
        if (strcmp(choice, "16:9") != 0)          /* Fit (and anything unknown) */
            (void)psx_mod_set_adaptive_display_aspect(0u, 0u);
    }
    psx_mod_set_world_scene_predicate(dd_world_scene);
    /* Camera-plane clipping (docs/ENHANCEMENTS.md, NATIVE-WIDE-PROJECTION.md):
     * the near-object renderers drop a polygon whose last vertex is behind the
     * camera (game.toml [widescreen.cull] branch_keep_sites keeps them while
     * widened); the renderer clips those faces at depth 1 instead, from PGXP's
     * signed projection, so grandstands and walls next to the camera stay
     * whole. Render-only; 4:3 keeps the original path. */
    psx_mod_set_native_wide_projection_correction(1);
    if (s.trace)
        fprintf(stdout, "[dd-ws] active: view=%s\n", choice);
}

PSX_MOD_CONSTRUCTOR(dd_register_widescreen)
{
    if (!psx_mod_register_function_entry_plugin(PLUGIN_ID, DD_DRAW_OTAG_FN, dd_draw_otag))
        fprintf(stderr, "[dd-ws] DrawOTag hook not registered\n");
    (void)psx_mod_register_activation_plugin(PLUGIN_ID, dd_widescreen_activate);
    (void)psx_mod_register_vblank_plugin(PLUGIN_ID, dd_vblank);
}
