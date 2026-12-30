/* Game textures enlarged four times: dither removed, edges followed instead of
 * squared (super-xBR family filter), contrast of the result restored. Works on
 * the original texels only: nothing is invented. One image = one rectangle of a
 * texture page, so neighbours on the page never bleed in. RGBA8, alpha 0 = hole. */
#ifndef DD_HD_H
#define DD_HD_H
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
typedef struct { float r, g, b, a, y; } HdPx;
static float hd_y(const HdPx *p) { return 0.299f * p->r + 0.587f * p->g + 0.114f * p->b + 60.f * p->a; }
static int hd_c(int v, int n) { return v < 0 ? 0 : v >= n ? n - 1 : v; }
static float hd_d(const HdPx *a, const HdPx *b) { return fabsf(a->y - b->y) + 0.35f * (fabsf(a->r - b->r) + fabsf(a->b - b->b)); }

static float hd_edge(const HdPx *m[4][4], const float *w) {
#define D(a, b, c, d) hd_d(m[a][b], m[c][d])
    const float d1 = w[0] * (D(0,2,1,1) + D(1,1,2,0) + D(1,3,2,2) + D(2,2,3,1)) + w[1] * (D(0,3,1,2) + D(2,1,3,0)) + w[2] * (D(0,3,2,1) + D(1,2,3,0)) +
                     w[3] * D(1,2,2,1) + w[4] * (D(0,2,2,0) + D(1,3,3,1)) + w[5] * (D(0,1,1,0) + D(2,3,3,2));
    const float d2 = w[0] * (D(0,1,1,2) + D(1,2,2,3) + D(1,0,2,1) + D(2,1,3,2)) + w[1] * (D(0,0,1,1) + D(2,2,3,3)) + w[2] * (D(0,0,2,2) + D(1,1,3,3)) +
                     w[3] * D(1,1,2,2) + w[4] * (D(1,0,3,2) + D(0,1,2,3)) + w[5] * (D(0,2,1,3) + D(2,0,3,1));
#undef D
    return d1 - d2;
}
/* m: 4 x 4 neighbours, the new pixel in the middle. */
static HdPx hd_new(const HdPx *m[4][4], const float *wp, float wg) {
    const float e = hd_edge(m, wp), k = 1.f / (1.f + expf(e * 0.045f));   /* 1: along the 0,3 - 3,0 diagonal */
    HdPx o; float *q = &o.r;
    for (int c = 0; c < 4; c++) {
#define V(a, b) ((const float *)m[a][b])[c]
        const float u = (0.5f + wg) * (V(1,2) + V(2,1)) - wg * (V(0,3) + V(3,0)), v = (0.5f + wg) * (V(1,1) + V(2,2)) - wg * (V(0,0) + V(3,3));
        float x = u * k + v * (1 - k), lo = V(1,1), hi = lo;
        const float n[3] = { V(1,2), V(2,1), V(2,2) };
        for (int i = 0; i < 3; i++) { if (n[i] < lo) lo = n[i]; if (n[i] > hi) hi = n[i]; }
        q[c] = x < lo ? lo : x > hi ? hi : x;
#undef V
    }
    o.y = hd_y(&o); return o;
}
static HdPx *hd_x2(const HdPx *s, int w, int h) {
    static const float W1[6] = { 2, 1, -1, 4, -1, 1 }, W2[6] = { 2, 0, 0, 0, 0, 0 };
    const int W = 2 * w, H = 2 * h; HdPx *o = (HdPx *)malloc((size_t)(W * H) * sizeof *o); if (!o) return NULL;
    /* 1: originals on even texels, new ones at the centre of each square */
    for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
        o[2 * y * W + 2 * x] = s[y * w + x];
        const HdPx *m[4][4]; for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) m[j][i] = &s[hd_c(y - 1 + j, h) * w + hd_c(x - 1 + i, w)];
        o[(2 * y + 1) * W + 2 * x + 1] = hd_new(m, W1, 0.129633f);
    }
    /* 2: the two others, on the lattice turned by 45 degrees */
    for (int y = 0; y < H; y++) for (int x = !(y & 1); x < W; x += 2) {
        const HdPx *m[4][4];
        for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) {
            const int a = i - 1, b = j - 1;      /* m[1][1] left, [1][2] up, [2][1] down, [2][2] right */
            int X = x - 1 + a + b, Y = y - a + b;
            X = X < 0 ? X + 2 * ((1 - X) / 2) : X >= W ? X - 2 * ((X - W + 2) / 2) : X; Y = Y < 0 ? Y + 2 * ((1 - Y) / 2) : Y >= H ? Y - 2 * ((Y - H + 2) / 2) : Y;
            m[j][i] = &o[hd_c(Y, H) * W + hd_c(X, W)];
        }
        o[y * W + x] = hd_new(m, W2, 0.175068f);
    }
    /* 3: the grid shifted by half a texel: back to pixel centres, light smoothing along edges */
    HdPx *t = (HdPx *)malloc((size_t)(W * H) * sizeof *t); if (!t) { free(o); return NULL; }
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
        const HdPx *m[4][4]; for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) m[j][i] = &o[hd_c(y - 2 + j, H) * W + hd_c(x - 2 + i, W)];
        t[y * W + x] = hd_new(m, W1, 0.129633f);
    }
    free(o); return t;
}
/* Dither and palette noise out; real edges stay. */
static HdPx *hd_clean(const uint8_t *s, int w, int h, float th) {
    HdPx *a = (HdPx *)malloc((size_t)(w * h) * sizeof *a), *b = (HdPx *)malloc((size_t)(w * h) * sizeof *b); if (!a || !b) { free(a); free(b); return NULL; }
    for (int i = 0; i < w * h; i++) { a[i].r = s[4 * i]; a[i].g = s[4 * i + 1]; a[i].b = s[4 * i + 2]; a[i].a = s[4 * i + 3] / 255.f; }
    /* colour of the holes: nearest opaque texels, so contours do not go dark */
    for (int p = 0; p < 6; p++) { int left = 0;
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) { HdPx *q = &a[y * w + x]; if (q->a > 0) continue; float r = 0, g = 0, l = 0, n = 0;
            for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { const int X = x + i, Y = y + j; if (X < 0 || Y < 0 || X >= w || Y >= h) continue; const HdPx *z = &a[Y * w + X]; if (z->a > 0 || z->a < -(float)(1) + 0.f) { r += z->r; g += z->g; l += z->b; n += 1; } }
            if (n > 0) { q->r = r / n; q->g = g / n; q->b = l / n; q->a = -0.001f; } else left = 1; }
        for (int i = 0; i < w * h; i++) if (a[i].a < 0) a[i].a = p == 5 ? 0 : 1e-6f;
        if (!left) break; }
    for (int i = 0; i < w * h; i++) { if (a[i].a < 0.01f) a[i].a = 0; a[i].y = hd_y(&a[i]); }
    for (int pass = 0; pass < (th > 0 ? 2 : 0); pass++) {
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
            const HdPx *c = &a[y * w + x]; float r = 0, g = 0, l = 0, n = 0;
            for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
                const HdPx *z = &a[hd_c(y + j, h) * w + hd_c(x + i, w)]; const float d = hd_d(c, z) / th, k = (i && j ? 0.6f : i || j ? 0.85f : 1.f) * expf(-d * d);
                r += z->r * k; g += z->g * k; l += z->b * k; n += k;
            }
            HdPx *o = &b[y * w + x]; o->r = r / n; o->g = g / n; o->b = l / n; o->a = c->a; o->y = hd_y(o);
        }
        HdPx *t = a; a = b; b = t;
    }
    free(b); return a;
}
/* Edges pulled tight: near a contour each texel takes its colour a little further
 * from it, on its own side. A slope of five texels becomes one of one or two. */
static void hd_warp(uint8_t *o, int W, int H, float force) {
    float *y = (float *)malloc((size_t)(W * H) * sizeof *y); uint8_t *s = (uint8_t *)malloc((size_t)(W * H) * 4u);
    if (!y || !s) { free(y); free(s); return; }
    memcpy(s, o, (size_t)(W * H) * 4u);
    for (int i = 0; i < W * H; i++) y[i] = (0.299f * s[4 * i] + 0.587f * s[4 * i + 1] + 0.114f * s[4 * i + 2]) / 255.f;
    for (int j = 0; j < H; j++) for (int i = 0; i < W; i++) {
        const int l = hd_c(i - 1, W), r = hd_c(i + 1, W), u = hd_c(j - 1, H) * W, m = j * W, d = hd_c(j + 1, H) * W;
        const float a = y[u + l], b = y[u + i], c = y[u + r], e = y[m + l], f = y[m + i], g = y[m + r], h = y[d + l], k = y[d + i], n = y[d + r];
        float gx = (c + 2 * g + n - a - 2 * e - h) / 8, gy = (h + 2 * k + n - a - 2 * b - c) / 8; const float q = sqrtf(gx * gx + gy * gy);
        if (q < 0.010f) continue;
        gx /= q; gy /= q;
        const float xx = (e + g - 2 * f) * .5f + (a + c - 2 * b + h + n - 2 * k) * .25f, yy = (b + k - 2 * f) * .5f + (a + h - 2 * e + c + n - 2 * g) * .25f, xy = (a + n - c - h) * .25f;
        float t = (gx * gx * xx + 2 * gx * gy * xy + gy * gy * yy) / q * 3.f; t = t < -1 ? -1 : t > 1 ? 1 : t;
        float z = (q - 0.010f) / 0.035f; t *= (z > 1 ? 1 : z) * force;
        float X = i - gx * t, Y = j - gy * t; X = X < 0 ? 0 : X > W - 1 ? W - 1 : X; Y = Y < 0 ? 0 : Y > H - 1 ? H - 1 : Y;
        const int x0 = (int)X, y0 = (int)Y, x1 = hd_c(x0 + 1, W), y1 = hd_c(y0 + 1, H); const float fx = X - x0, fy = Y - y0;
        for (int p = 0; p < 3; p++) o[4 * (m + i) + p] = (uint8_t)((s[4 * (y0 * W + x0) + p] * (1 - fx) + s[4 * (y0 * W + x1) + p] * fx) * (1 - fy) + (s[4 * (y1 * W + x0) + p] * (1 - fx) + s[4 * (y1 * W + x1) + p] * fx) * fy + 0.5f);
    }
    free(y); free(s);
}
/* rgba: w x h; out: 4w x 4h. */
static int hd_x4(const uint8_t *rgba, int w, int h, uint8_t *out, float th) {
    HdPx *a = hd_clean(rgba, w, h, th); if (!a) return 0;
    HdPx *b = hd_x2(a, w, h); free(a); if (!b) return 0;
    HdPx *c = hd_x2(b, 2 * w, 2 * h); free(b); if (!c) return 0;
    const int W = 4 * w, H = 4 * h;
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {      /* sharpen, bounded by the neighbourhood */
        const HdPx *p = &c[y * W + x]; const float *q = &p->r; uint8_t *o = out + 4 * (y * W + x);
        const HdPx *n[4] = { &c[hd_c(y - 2, H) * W + x], &c[hd_c(y + 2, H) * W + x], &c[y * W + hd_c(x - 2, W)], &c[y * W + hd_c(x + 2, W)] };
        for (int k = 0; k < 3; k++) {
            float m = 0, lo = q[k], hi = q[k]; for (int i = 0; i < 4; i++) { const float v = (&n[i]->r)[k]; m += v / 4; if (v < lo) lo = v; if (v > hi) hi = v; }
            float v = q[k] + (q[k] - m) * 0.9f; v = v < lo - 6 ? lo - 6 : v > hi + 6 ? hi + 6 : v; o[k] = (uint8_t)(v < 0 ? 0 : v > 255 ? 255 : v + 0.5f);
        }
        float al = (p->a - 0.5f) * 2.2f + 0.5f; o[3] = (uint8_t)(al < 0 ? 0 : al > 1 ? 255 : al * 255 + 0.5f);
    }
    free(c); hd_warp(out, W, H, 1.1f); hd_warp(out, W, H, 0.7f); return 1;
}
#endif
