/* dd_link_plugin.c - dd.enhancement.link: the running game, sent to the Godot
 * version over a local TCP connection (127.0.0.1:$DD_LIAISON, Godot listens).
 * Inert without that variable. Guest RAM and CPU state are only read.
 *
 * One message per image of the game, just before DrawOTag, when the memory
 * holds the complete state of that image; and in menus one per VBlank whose
 * picture changed. Message: "DDL1", u32 size, then sections {u32 tag, u32 size,
 * data}, little endian. Layouts are next to the code that writes them. */
#include "mod_plugins.h"
#include "cpu_state.h"
#include "gpu.h"
#include "dd_billboard.h"
#include "dd_v8.h"
#include "dd_hd.h"

#include <stdio.h>
#include <time.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <winsock2.h>
#include <ws2tcpip.h>
typedef SOCKET Sock;
#define NOSOCK INVALID_SOCKET
#define sock_close closesocket
#define sock_again() (WSAGetLastError() == WSAEWOULDBLOCK || WSAGetLastError() == WSAENOTCONN)
#else
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <sched.h>
#include <netinet/tcp.h>
#include <sys/socket.h>
#include <unistd.h>
typedef int Sock;
#define NOSOCK (-1)
#define sock_close close
#define sock_again() (errno == EAGAIN || errno == EWOULDBLOCK || errno == ENOTCONN || errno == EINPROGRESS)
#endif
#ifndef MSG_NOSIGNAL
#define MSG_NOSIGNAL 0
#endif

#define PLUGIN_ID "dd.link"
#define CARS      0x801E6328u
enum { NCARS = 20, CAR = 0x140, RAMW = 0x200000 >> 2, CAP = 24 << 20, MAXSH = 512, BLK = 256, MSGS = 12 };

typedef struct { uint32_t dst; int32_t v[9]; } Shard;
static struct {
    int port, enabled, up;
    Sock sock;
    uint8_t *buf; uint32_t len, sent, mark;     /* outgoing bytes */
    uint16_t *map, gen;                         /* RAM words written by the 3D routines */
    int race, idle, wait;
    uint32_t frame;
    DDBillboard bb[DD_BB_MAX]; uint32_t nbb;
    Shard sh[MAXSH]; uint32_t nsh;
    uint32_t car_sig[NCARS], car_hash[NCARS];
    uint32_t blk[BLK];
    uint32_t msg[MSGS], nmsg, sent_model[MSGS]; /* 3D lettering: GO!, 360!, Race over */
} s;

static uint32_t rd(uint32_t a) { return psx_mod_read_word(a); }
static uint32_t rh(uint32_t a) { return (rd(a & ~3u) >> ((a & 2u) * 8u)) & 0xFFFFu; }
static int is_ptr(uint32_t p) { return p >= 0x80010000u && p < 0x80200000u && !(p & 3u); }

/* ---- Outgoing buffer ---- */
static void put(const void *p, uint32_t n) {
    if (s.len + n <= CAP) { memcpy(s.buf + s.len, p, n); s.len += n; }
}
static void p32(uint32_t v) { put(&v, 4); }
static void p16(uint32_t v) { uint16_t h = (uint16_t)v; put(&h, 2); }
static uint32_t open_at(void) { p32(0); return s.len; }
static void close_at(uint32_t at) { const uint32_t n = s.len - at; memcpy(s.buf + at - 4, &n, 4); }
static uint32_t section(const char *tag) { put(tag, 4); return open_at(); }

extern void memcard_flush_all(void);
static void drop(void) {
    if (s.sock != NOSOCK) sock_close(s.sock);
    if (s.up) {      /* the Godot version closed: this hidden game must not stay behind */
        memcard_flush_all(); fflush(NULL); _Exit(0);
    }
    s.sock = NOSOCK; s.up = 0; s.len = s.sent = 0; s.wait = 25;
}
static void pump(void) {
    while (s.sent < s.len) {
        const int n = (int)send(s.sock, (const char *)s.buf + s.sent, (int)(s.len - s.sent), MSG_NOSIGNAL);
        if (n > 0) { s.sent += (uint32_t)n; continue; }
        if (n < 0 && sock_again()) break;
        drop(); return;
    }
    if (s.sent == s.len) s.len = s.sent = 0;
    else if (s.sent > (1u << 20)) { memmove(s.buf, s.buf + s.sent, s.len - s.sent); s.len -= s.sent; s.sent = 0; }
}
static void dial(void) {
    if (s.wait > 0) { s.wait--; return; }
    struct sockaddr_in a;
    memset(&a, 0, sizeof a);
    a.sin_family = AF_INET; a.sin_port = htons((uint16_t)s.port); a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    s.sock = socket(AF_INET, SOCK_STREAM, 0);
    if (s.sock == NOSOCK) { s.wait = 50; return; }
    if (connect(s.sock, (struct sockaddr *)&a, sizeof a) != 0) { drop(); return; }
    int one = 1, room = 4 << 20;
    setsockopt(s.sock, IPPROTO_TCP, TCP_NODELAY, (const char *)&one, sizeof one);
    setsockopt(s.sock, SOL_SOCKET, SO_SNDBUF, (const char *)&room, sizeof room);
#ifdef _WIN32
    u_long nb = 1; ioctlsocket(s.sock, FIONBIO, &nb);
#else
    fcntl(s.sock, F_SETFL, fcntl(s.sock, F_GETFL, 0) | O_NONBLOCK);
#endif
    s.up = 1; s.len = s.sent = 0;
    memset(s.car_sig, 0, sizeof s.car_sig); memset(s.car_hash, 0, sizeof s.car_hash); memset(s.blk, 0, sizeof s.blk); memset(s.sent_model, 0, sizeof s.sent_model);
    fprintf(stdout, "[dd-link] connected to port %d\n", s.port); fflush(stdout);
}
/* A receiver that lags (window being moved, effects being compiled...) misses
 * images, nothing more: a long queue would play back late, in fast motion. */
static int begin(void) {
    if (!s.up) return 0;
    pump();
    if (!s.up || s.len > (s.race ? 1u << 19 : 6u << 20)) return 0;
    put("DDL1", 4); s.mark = open_at();
    return 1;
}
static void end(void) { close_at(s.mark); pump(); }

/* ---- From Godot: 24-byte records, 12 x u16 ----
 * 1: keyboard, buttons (active-low, 0xFFFF = none).
 * 3: announcer: on, lower the game, mask of the lines replaced (2 words).
 * 4: original (1) or enhanced (0): original sends the game's own picture.
 * 5: memory wanted: at the next race image the game stops, sends its RAM
 *    (section RAMG, 2 MB), and waits. With 1 after it: waits, sends nothing
 *    (Godot warms up its first images). 6: go on.
 * 10: the settings page is open (1): the game hears no button; closed (0).
 * 2: texture wanted, id (2 words), tpage, clut, x, y, w, h, solid black. The
 *    answer is a message of its own, section TEXT: u32 id, w, h, RGBA8 pixels,
 *    four times finer (dd_hd.h). Worked out on side threads: the game never waits. */
enum { JOBS = 1024, HANDS = 3 };
typedef struct { uint32_t id; int w, h; uint8_t *in, *out; volatile int state; } Job;   /* 1 to do, 2 taken, 3 done */
static Job jobs[JOBS]; static uint32_t job_in, job_take, job_out;
#ifdef _WIN32
static CRITICAL_SECTION lock; static HANDLE wake;
#define LOCK() EnterCriticalSection(&lock)
#define UNLOCK() LeaveCriticalSection(&lock)
#else
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER; static pthread_cond_t wake = PTHREAD_COND_INITIALIZER;
#define LOCK() pthread_mutex_lock(&lock)
#define UNLOCK() pthread_mutex_unlock(&lock)
#endif
static void work(void) {
    for (;;) {
        LOCK();
#ifdef _WIN32
        while (job_take == job_in) { UNLOCK(); WaitForSingleObject(wake, 100); LOCK(); }
        Job *j = &jobs[job_take++ % JOBS]; if (job_take != job_in) SetEvent(wake);
#else
        while (job_take == job_in) pthread_cond_wait(&wake, &lock);
        Job *j = &jobs[job_take++ % JOBS];
#endif
        j->state = 2; UNLOCK();
        uint8_t *o = (uint8_t *)malloc((size_t)j->w * (size_t)j->h * 64u);
        if (o && !hd_x4(j->in, j->w, j->h, o, 22.f)) { free(o); o = NULL; }
        LOCK(); free(j->in); j->in = NULL; j->out = o; j->state = 3; UNLOCK();
    }
}
#ifdef _WIN32
static DWORD WINAPI hand(LPVOID a) { (void)a; work(); return 0; }
#else
static void *hand(void *a) { (void)a; work(); return NULL; }
#endif
static void nap(void) {
#ifdef _WIN32
    Sleep(2);
#else
    usleep(2000);
#endif
}
static uint32_t rgba(uint16_t c, int solid) {
    if (!c) return solid ? 0xFF000000u : 0;
    const uint32_t r = c & 31u, g = (c >> 5) & 31u, b = (c >> 10) & 31u;
    return ((r << 3) | (r >> 2)) | ((g << 3) | (g >> 2)) << 8 | ((b << 3) | (b >> 2)) << 16 | 0xFF000000u;
}
static void want(const uint16_t *m) {
    const int x = m[5], y = m[6], w = m[7], h = m[8], solid = m[9]; const uint32_t tp = m[3], cl = m[4];
    if (w < 1 || h < 1 || w > 256 || h > 256 || job_in - job_out >= JOBS) return;
    uint8_t *in = (uint8_t *)malloc((size_t)(w * h) * 4u); if (!in) return;
    const uint16_t *v = gpu_get_vram(); const uint32_t x0 = (tp & 15u) * 64u, y0 = ((tp >> 4) & 1u) * 256u, d = (tp >> 7) & 3u;
    const uint16_t *pal = v + ((cl >> 6) & 511u) * 1024u + (cl & 63u) * 16u;
    for (int j = 0; j < h; j++) for (int i = 0; i < w; i++) {
        const uint32_t U = (uint32_t)(x + i) & 255u; const uint16_t *l = v + (y0 + ((uint32_t)(y + j) & 255u)) * 1024u;
        const uint16_t t = l[(x0 + (d == 0 ? U >> 2 : d == 1 ? U >> 1 : U)) & 1023u];
        const uint32_t c = rgba(d == 0 ? pal[(t >> ((U & 3u) * 4u)) & 15u] : d == 1 ? pal[(t >> ((U & 1u) * 8u)) & 255u] : t, solid);
        memcpy(in + 4 * (j * w + i), &c, 4);
    }
    LOCK();
    Job *j = &jobs[job_in % JOBS]; j->id = (uint32_t)m[1] | (uint32_t)m[2] << 16; j->w = w; j->h = h; j->in = in; j->out = NULL; j->state = 1; job_in++;
    UNLOCK();
#ifdef _WIN32
    SetEvent(wake);
#else
    pthread_cond_signal(&wake);
#endif
}
extern void cdrom_set_speed(int); static int cd_speed; static int orig, hold, step, running;
/* The six tracks Godot can draw, by their number of chunks. Any other one (the
 * demo at start-up) is shown as the game draws it. */
static int known(void) { switch (rh(0x801C9B64u)) { case 68: case 59: case 102: case 112: case 86: case 27: return 1; default: return 0; } }
static uint32_t keys = 0xFFFFu; static int closed;      /* closed: Godot's own menu is open, the game hears nothing */
static void drop(void);
/* Models go out only when they change: Godot starts from nothing after a track
 * was built or after the original mode, so every car is sent again. */
extern void dd_widescreen_mode(int);
static void resend(void) { memset(s.car_sig, 0, sizeof s.car_sig); memset(s.car_hash, 0, sizeof s.car_hash); memset(s.sent_model, 0, sizeof s.sent_model); }
static void listen_godot(void) {
    static uint8_t in[24 * 256]; static uint32_t have;
    for (int turn = 0; turn < 8; turn++) {
        const int n = (int)recv(s.sock, (char *)in + have, (int)(sizeof in - have), 0);
        if (n == 0 || (n < 0 && !sock_again())) { drop(); return; }
        if (n < 0) return;
        have += (uint32_t)n; uint32_t p = 0;
        for (; p + 24 <= have; p += 24) { uint16_t m[12]; memcpy(m, in + p, 24); if (m[0] == 1) keys = m[1]; else if (m[0] == 2) want(m); else if (m[0] == 3) dd_speech_mode(m[1], m[2], (uint32_t)m[3] | (uint32_t)m[4] << 16);
            else if (m[0] == 4) { orig = m[1] != 0; running = 0; dd_v8_mode(!orig); dd_widescreen_mode(!orig); resend(); } else if (m[0] == 5) hold = m[1] ? 2 : 1; else if (m[0] == 6) { if (m[1] == 1) step = 1; else hold = 0; if (m[1] != 2) resend(); } else if (m[0] == 7) dd_v8_start(); else if (m[0] == 8) dd_v8_room(m[1]); else if (m[0] == 9) dd_v8_level(m[1]); else if (m[0] == 10) closed = m[1] != 0; }
        memmove(in, in + p, have - p); have -= p;
    }
}
static void answers(void) {
    while (s.up && job_out != job_take && s.len < (2u << 20)) {
        LOCK(); Job *j = &jobs[job_out % JOBS]; const int done = j->state == 3; UNLOCK();
        if (!done) return;
        const uint32_t n = (uint32_t)(j->w * j->h) * 64u;
        if (j->out) { put("DDL1", 4); s.mark = open_at(); const uint32_t at = section("TEXT"); p32(j->id); p32((uint32_t)j->w * 4u); p32((uint32_t)j->h * 4u); put(j->out, n); close_at(at); close_at(s.mark); }
        free(j->out); j->out = NULL; j->state = 0; job_out++; pump();
    }
}
/* The keyboard is read by Godot, the only visible window; the gamepad here.
 * With a gamepad: its buttons, the left stick as D-pad (the game predates
 * sticks), right trigger = cross, left trigger = square. Without one, the
 * keyboard takes the port so that the game does not see it as unplugged. */
static int gamepad = -1, sourced;
/* Start + Select belongs to Godot (original picture on the fly). Fingers never land
 * together: Start waits a tenth of a second for Select before the game hears it. */
static uint32_t chord(uint32_t b) {
    static int held, late, tap; const int select = !(b & 1u), start = !(b & 8u);
    if (select && start) held = 1;
    if (held) { late = tap = 0; if (!select && !start) held = 0; return b | 9u; }
    if (start) { if (late < 6) { late++; b |= 8u; } }
    else { if (late > 0 && late < 6) tap = 4; late = 0; if (tap > 0) { tap--; b &= ~8u; } }
    return b;
}
static int pad(const PSXModPadFrame *f, PSXModPadOutput *o) {
    uint32_t b = keys;
    gamepad = (f->host_flags & PSX_MOD_PAD_HOST_GAMEPAD) != 0;
    if (gamepad) {
        /* Steering is all or nothing: a stick at rest is rarely centred, so it takes
         * a third of its travel to turn and it lets go a little below that. */
        static int turn; const int x = (int)f->lx - 0x80, a = x < 0 ? -x : x, side = x < 0 ? -1 : 1;
        if (turn && (side != turn || a < 32)) turn = 0;
        if (!turn && a > 44) turn = side;
        if (turn < 0) b &= ~(1u << 7); else if (turn > 0) b &= ~(1u << 5);
        if (s.idle >= 6) { if (f->ly < 0x38) b &= ~(1u << 4); else if (f->ly > 0xC8) b &= ~(1u << 6); }
        if ((f->host_flags & PSX_MOD_PAD_HOST_RT) && f->host_rt > 60) b &= ~(1u << 14);
        if ((f->host_flags & PSX_MOD_PAD_HOST_LT) && f->host_lt > 60) b &= ~(1u << 15);
    }
    /* f->buttons, not o->buttons: the latter already holds the stick turned into a
     * D-pad with a 10 % dead zone, which made the car pull to one side by itself. */
    o->buttons = (gamepad ? chord(f->buttons) : o->buttons) & b; if (closed) o->buttons = 0xFFFFu; return 1;
}
static int keyboard(PSXModControllerState *st) {
    memset(st, 0, sizeof *st); st->struct_size = sizeof *st; st->buttons = 0xFFFFu; st->lx = st->ly = st->rx = st->ry = 0x80; st->analog = 0; return 1;
}
static void plug(void) {
    if (gamepad < 0 || sourced == !gamepad) return;
    sourced = !gamepad; (void)psx_mod_set_controller_source(0, sourced ? keyboard : NULL);
    fprintf(stdout, "[dd-link] %s\n", sourced ? "keyboard" : "gamepad"); fflush(stdout);
}

/* ---- Sections ---- */
/* ETAT: u32 frame, race, display x, y, w, h, depth24, disabled; camera 9 x i16
 * + i16 0, minus position 3 x i32; track chunks: count, position of the first. */
static void etat(void) {
    GpuDisplayInfo d; gpu_get_display_info(&d);
    const uint32_t at = section("ETAT");
    p32(s.frame); p32((uint32_t)s.race); p32(d.display_x); p32(d.display_y); p32(d.width); p32(d.height);
    p32((uint32_t)d.depth24); p32((uint32_t)d.disabled);
    for (uint32_t i = 0; i < 9; i++) p16(rh(0x801F6E2Cu + 2 * i));
    p16(0);
    for (uint32_t i = 0; i < 3; i++) p32(rd(0x801F6E40u + 4 * i));
    p32(rh(0x801C9B64u)); for (uint32_t i = 0; i < 3; i++) p32(rd(0x800D1C3Cu + 4 * i));
    close_at(at);
}
/* VRAM: { u16 x, y; 64 x 32 x u16 } per block that changed. In a race the two
 * picture buffers are left out: Godot draws them. */
static void vram(void) {
    const uint16_t *v = gpu_get_vram();
    GpuDrawArea a; gpu_get_draw_area(&a);
    const uint32_t at = section("VRAM"); const int own = s.race && known();
    for (uint32_t b = 0; b < BLK; b++) {
        const uint32_t x = (b & 15u) * 64u, y = (b >> 4) * 32u;
        if (own && x < 320u) { s.blk[b] = 0; continue; }
        uint64_t h = 0x9E3779B97F4A7C15ull;
        for (uint32_t l = 0; l < 32; l++) {
            uint64_t w[16]; memcpy(w, v + (y + l) * 1024u + x, 128);
            for (int i = 0; i < 16; i++) { h = (h ^ w[i]) * 0x9FB21C651E98DF25ull; h ^= h >> 32; }
        }
        const uint32_t k = (uint32_t)(h | 1u);
        if (k == s.blk[b]) continue;
        s.blk[b] = k; p16(x); p16(y);
        for (uint32_t l = 0; l < 32; l++) put(v + (y + l) * 1024u + x, 128);
    }
    if (s.len == at) s.len -= 8; else close_at(at);
}
static uint32_t nearest(uint32_t d) {
    for (int g = 0; g < 8 && is_ptr(rd(d + 0x1Cu)); g++) d = rd(d + 0x1Cu);
    return d;
}
/* MOTE: the player's engine: f32 rpm, gas, last bang; u32 gear, on, bangs, shifts. */
static void moteur(void) {
    const DDV8State *m = dd_v8_state();
    if (!m) return;
    const uint32_t at = section("MOTE");
    put(&m->rpm, 4); put(&m->gas, 4); put(&m->bang, 4); p32((uint32_t)m->gear); p32((uint32_t)m->on); p32(m->bangs); p32(m->shifts);
    close_at(at);
}
/* VOIX: u32 per announcer or driver line the game has just started.
 * RANG: u16 place of each of the 20 cars (1 = first). */
static void paroles(void) {
    uint32_t id, at = section("VOIX");
    while (dd_speech_next(&id)) p32(id);
    if (s.len == at) s.len -= 8; else close_at(at);
    if (!s.race) return;
    at = section("RANG"); for (uint32_t k = 0; k < NCARS; k++) p16(rh(CARS + k * CAR + 0x13Cu)); close_at(at);
}
/* AUTO: per car u32 k, position 3 x i32, rotation 9 x i16, i16 0.
 * MODL (when its model changes): u32 k, vertices, faces; per face u16 tpage,
 *      clut, 4 x (u16 vertex, u8 u, v); a triangle repeats its last corner.
 * SOMM (when it is dented): u32 k, count, 3 x i16 per vertex. */
static void autos(void) {
    uint32_t at = section("AUTO");
    for (uint32_t k = 0; k < NCARS; k++) {
        const uint32_t o = CARS + CAR * k;
        if (!is_ptr(rd(o + 0x58u))) continue;
        p32(k); for (uint32_t i = 0; i < 3; i++) p32(rd(o + 8u + 4u * i));
        for (uint32_t i = 0; i < 9; i++) p16(rh(o + 0x38u + 2u * i));
        p16(0);
    }
    close_at(at);
    for (uint32_t k = 0; k < NCARS; k++) {
        uint32_t d = rd(CARS + CAR * k + 0x58u);
        if (!is_ptr(d)) { s.car_sig[k] = 0; continue; }
        d = nearest(d);
        const uint32_t vt = rd(d), nv = rd(d + 4u), q = rd(d + 0x10u), nq = rh(d + 0x2Au), nt = rh(d + 0x2Cu);
        if (!is_ptr(vt) || !is_ptr(q) || nv > 900u || nq + nt > 900u) continue;
        uint32_t sig = 2166136261u ^ d;
        for (uint32_t f = 0; f < nq + nt; f++) {
            const uint32_t n = f < nq ? 8u : 6u, c = q + 4u * (f < nq ? 8u * f : 8u * nq + 6u * (f - nq));
            if (((rd(c + 8u) >> 16) & 31u) == 13u) continue;    /* wheels: their texture turns at every image */
            for (uint32_t i = 1; i < n; i++) sig = (sig ^ rd(c + 4u * i)) * 16777619u;
        }
        sig |= 1u;
        if (sig != s.car_sig[k]) {
            s.car_sig[k] = sig; s.car_hash[k] = 0;
            at = section("MODL"); p32(k); p32(nv); p32(nq + nt);
            for (uint32_t f = 0; f < nq + nt; f++) {
                const int tri = f >= nq;
                const uint32_t a = tri ? q + 0x20u * nq + 0x18u * (f - nq) : q + 0x20u * f, ix = a + (tri ? 0x12u : 0x16u);
                p16(rd(a + 8u) >> 16); p16(rd(a + 4u) >> 16);
                for (uint32_t j = 0; j < 4; j++) { const uint32_t c = tri && j == 3u ? 2u : j; p16(rh(ix + 2u * c)); p16(rd(a + 4u + 4u * c)); }
            }
            close_at(at);
        }
        uint32_t h = 2166136261u;
        for (uint32_t i = 0; i < nv * 2u; i++) h = (h ^ (i & 1u ? rd(vt + 4u * i) & 0xFFFFu : rd(vt + 4u * i))) * 16777619u;
        h |= 1u;
        if (h == s.car_hash[k]) continue;
        s.car_hash[k] = h;
        at = section("SOMM"); p32(k); p32(nv);
        for (uint32_t i = 0; i < nv; i++) { p32(rd(vt + 8u * i)); p16(rd(vt + 8u * i + 4u)); }
        close_at(at);
    }
}
/* FIGU: the player has just spun a car: u32 quarter turns (1 to 4), points won.
 * The game (0x8002B050) keeps per hit car: turn at +0, scorer at +0xC, 99 once
 * counted; the points are at +0x13B of the scorer's record. */
static void figures(void) {
    static uint8_t by[NCARS]; static uint32_t pts;
    const uint32_t me = rd(0x800BC1BCu) >> 8 & 0xFFu, p = me < NCARS ? rd(CARS + me * CAR + 0x138u) >> 24 : 0;
    uint32_t q = 0;
    for (uint32_t k = 0; k < NCARS; k++) {
        const uint32_t e = 0x800DC610u + 0x18u * k, w = rd(e + 0xCu) & 0xFFu;
        if (w == 99u && by[k] == me && k != me) { const int32_t a = (int32_t)rd(e), t = (a * 9 + (a < 0 ? 0x1FFF : 0)) >> 13; if (t > (int32_t)q) q = t > 4 ? 4u : (uint32_t)t; }
        by[k] = (uint8_t)w;
    }
    if (q && p > pts && p - pts < 60u) { const uint32_t at = section("FIGU"); p32(q); p32(p - pts); close_at(at); }
    pts = p;
}
/* LETM (once per model): u32 model, vertices, faces; 3 x i16 per vertex; 4 x u16
 *      per face, a triangle repeats its last corner.
 * LETT: the lettering in front of the camera, per piece: u32 object, u32 model,
 *      view matrix 9 x i16, i16 0, view position 3 x i32. */
static void lettres(void) {
    for (uint32_t i = 0; i < s.nmsg; i++) {
        const uint32_t d = rd(s.msg[i] + 0x58u); int k = 0;
        if (!is_ptr(d)) continue;
        while (k < MSGS && s.sent_model[k] && s.sent_model[k] != d) k++;
        if (k == MSGS) { memset(s.sent_model, 0, sizeof s.sent_model); k = 0; }
        if (s.sent_model[k] == d) continue;
        const uint32_t vt = rd(d), nv = rd(d + 4u), q = rd(d + 0x10u), nq = rh(d + 0x2Au), nt = rh(d + 0x2Cu);
        if (!is_ptr(vt) || !is_ptr(q) || nv > 900u || nq + nt > 900u) continue;
        s.sent_model[k] = d;
        const uint32_t at = section("LETM"); p32(d); p32(nv); p32(nq + nt);
        for (uint32_t j = 0; j < nv; j++) { p32(rd(vt + 8u * j)); p16(rd(vt + 8u * j + 4u)); }
        for (uint32_t f = 0; f < nq + nt; f++) {
            const int tri = f >= nq; const uint32_t ix = tri ? q + 0x20u * nq + 0x18u * (f - nq) + 0x12u : q + 0x20u * f + 0x16u;
            for (uint32_t j = 0; j < 4; j++) p16(rh(ix + 2u * (tri && j == 3u ? 2u : j)));
        }
        close_at(at);
    }
    const uint32_t at = section("LETT");
    for (uint32_t i = 0; i < s.nmsg; i++) {
        const uint32_t o = s.msg[i]; if (!is_ptr(rd(o + 0x58u))) continue;
        p32(o); p32(rd(o + 0x58u)); for (uint32_t j = 0; j < 9; j++) p16(rh(o + 0x18u + 2u * j)); p16(0);
        for (uint32_t j = 0; j < 3; j++) p32(rd(o + 0x2Cu + 4u * j));
    }
    close_at(at);
}
/* FUME: smoke, per quad: view position 3 x i32, type u32, colour/opcode u32,
 *       tpage u16, clut u16, 4 x (i16 x, y), 4 x (u8 u, v).
 * ECLT: debris, per triangle: 9 x i32 view position (x256), 3 packet words. */
static void volants(void) {
    uint32_t at = section("FUME");
    for (uint32_t i = 0; i < s.nbb; i++) {
        const DDBillboard *b = &s.bb[i];
        const uint32_t n = rd(b->shape + 0x14u), quads = rd(b->shape + 0x10u);
        for (uint32_t j = 0; j < n && j < DD_BB_QUADS; j++) {
            const uint32_t p = b->packets + 0x28u * j, q = quads + 0x24u * j;
            for (uint32_t w = 0; w < 10; w++) s.map[((p + 4u * w) & 0x1FFFFFu) >> 2] = s.gen;
            if (rd(b->obj + 0x60u) == 1u) continue;     /* trees and signs are part of the track */
            for (uint32_t w = 0; w < 3; w++) p32(rd(b->obj + 0x2Cu + 4u * w));
            p32(rd(b->obj + 0x60u)); p32(rd(p + 4u)); p16(rd(q + 8u) >> 16); p16(rd(q + 4u) >> 16);
            for (uint32_t w = 0; w < 4; w++) p32(rd(q + 0x14u + 4u * w));
            for (uint32_t w = 0; w < 4; w++) p16(rd(q + 4u + 4u * w));
        }
    }
    close_at(at);
    at = section("ECLT");
    for (uint32_t i = 0; i < s.nsh; i++) {
        put(s.sh[i].v, 36);
        p32(rd(s.sh[i].dst - 4u)); p32(rd(s.sh[i].dst + 4u)); p32(rd(s.sh[i].dst + 12u));
    }
    close_at(at);
}
static int cmd_words(uint32_t op) {
    if (op == 0x02u) return 3;
    if (op >= 0x20u && op <= 0x3Fu) { const int n = (op & 8u) ? 4 : 3; return 1 + n + ((op & 4u) ? n : 0) + ((op & 16u) ? n - 1 : 0); }
    if (op >= 0x40u && op <= 0x5Fu) return op & 16u ? 4 : 3;
    if (op >= 0x60u && op <= 0x7Fu) return 2 + ((op & 4u) != 0) + ((op & 0x18u) == 0);
    if (op >= 0x80u && op <= 0x9Fu) return 4;
    return 1;
}
/* PRIM: what the game places on screen by itself, in drawing order. Per piece:
 * u32 colour/opcode, u16 tpage, clut, 4 x (i16 x, y), 4 x (u8 u, v). */
static void ecran(uint32_t node, int all) {      /* all: menus, where the turning blocks are part of the picture */
    GpuDrawingEnvironment e; gpu_get_drawing_environment(&e);
    uint32_t mode = e.mode;
    const uint32_t at = section("PRIM");
    node &= 0xFFFFFFu;
    for (uint32_t guard = 0; guard < 0x8000u; guard++) {
        node &= 0x1FFFFFu;
        const uint32_t tag = rd(0x80000000u | node), len = tag >> 24;
        for (uint32_t i = 0; i < len;) {
            const uint32_t a = 0x80000000u | (node + 4u + i * 4u), w0 = rd(a), op = w0 >> 24;
            const int c = cmd_words(op);
            if (op == 0xE1u) mode = w0;
            else if (op >= 0x60u && op <= 0x7Fu) {
                static const uint32_t side[4] = { 0, 1, 8, 16 };
                const uint32_t xy = rd(a + 4u), t = (op & 4u) ? rd(a + 8u) : 0, k = (op >> 3) & 3u;
                const uint32_t wh = k ? side[k] | side[k] << 16 : rd(a + ((op & 4u) ? 12u : 8u));
                const uint32_t x = xy & 0xFFFFu, y = xy >> 16, W = wh & 0x3FFu, H = (wh >> 16) & 0x1FFu, u = t & 255u, v = (t >> 8) & 255u;
                p32(w0); p16(mode & 0x9FFu); p16(t >> 16);
                p16(x); p16(y); p16(x + W); p16(y); p16(x); p16(y + H); p16(x + W); p16(y + H);
                p16(u | v << 8); p16(W); p16(H); p16(0xFFFFu);     /* rectangles: u v, then width and height */
            } else if (op >= 0x20u && op <= 0x3Fu && (all || s.map[((a + 4u) & 0x1FFFFFu) >> 2] != s.gen)) {
                const uint32_t n = (op & 8u) ? 4 : 3, st = 1u + ((op & 4u) != 0) + ((op & 16u) != 0);
                const int tx = (op & 4u) != 0;
                p32(w0); p16(tx ? rd(a + 4u * (2u + st)) >> 16 : 0); p16(tx ? rd(a + 8u) >> 16 : 0);
                for (uint32_t j = 0; j < 4; j++) p32(rd(a + 4u + 4u * st * (j < n ? j : n - 1u)));
                for (uint32_t j = 0; j < 4; j++) p16(tx ? rd(a + 8u + 4u * st * (j < n ? j : n - 1u)) : 0);
            }
            i += (uint32_t)c;
        }
        if ((tag & 0xFFFFFFu) == 0xFFFFFFu) break;
        node = tag & 0xFFFFFFu;
    }
    close_at(at);
}

/* ---- Hooks ---- */
static void on_scenery(struct CPUState *cpu, uint32_t a) { (void)cpu; (void)a; s.race = 1; }
static void on_billboard(struct CPUState *cpu, uint32_t a) {
    (void)a;
    if (!s.enabled || s.nbb >= DD_BB_MAX) return;
    const DDBillboard b = { cpu->gpr[4], cpu->gpr[5], rd(DD_BB_PACKETS) };
    s.bb[s.nbb++] = b;
}
/* Objects drawn by the game's own callers for lettering, all in camera space:
 * points (0x800831D4), GO! (0x800847B4), 360! (0x800849E4), Race over (0x80084C9C). */
static void on_object(struct CPUState *cpu, uint32_t a) {
    (void)a; const uint32_t ra = cpu->gpr[31];
    if (!s.enabled || ra < 0x800831D4u || ra >= 0x80084E00u || s.nmsg >= MSGS) return;
    s.msg[s.nmsg++] = cpu->gpr[4];
}
static void touch(uint32_t a) { s.map[(a & 0x1FFFFFu) >> 2] = s.gen; }
static void on_rtp4(struct CPUState *cpu, uint32_t a) {
    (void)a; if (!s.enabled) return;
    for (uint32_t i = 0; i < 4; i++) touch(rd(cpu->gpr[29] + 0x10u + 4u * i));
}
static void on_rtp3(struct CPUState *cpu, uint32_t a) {
    (void)a; if (!s.enabled) return;
    const uint32_t dst = cpu->gpr[7], sp = cpu->gpr[29];
    touch(dst); touch(rd(sp + 0x10u)); touch(rd(sp + 0x14u));
    if (cpu->gpr[31] < 0x8001C510u || cpu->gpr[31] >= 0x8001CD70u || dst - cpu->gpr[16] >= 0x40u || s.nsh >= MAXSH) return;
    const uint32_t *c = cpu->gte_ctrl;
    const int16_t m[9] = { (int16_t)c[0], (int16_t)(c[0] >> 16), (int16_t)c[1], (int16_t)(c[1] >> 16),
        (int16_t)c[2], (int16_t)(c[2] >> 16), (int16_t)c[3], (int16_t)(c[3] >> 16), (int16_t)c[4] };
    Shard *h = &s.sh[s.nsh++]; h->dst = dst;
    for (int j = 0; j < 3; j++) {
        const uint32_t p = cpu->gpr[4 + j], xy = rd(p), z = rd(p + 4u);
        const int v[3] = { (int16_t)xy, (int16_t)(xy >> 16), (int16_t)z };
        for (int i = 0; i < 3; i++) h->v[j * 3 + i] = ((m[i*3] * v[0] + m[i*3+1] * v[1] + m[i*3+2] * v[2]) >> 4) + (int32_t)c[5 + i] * 256;
    }
}
static void on_menu(struct CPUState *cpu, uint32_t a) {      /* development: DD_MENU=1 lists what the menus draw */
    static int log = -1; if (log < 0) log = getenv("DD_MENU") != NULL; if (!log || !s.enabled) return;
    const uint32_t *g = cpu->gpr, r = g[4], w0 = rd(r), w1 = rd(r + 4u); a |= 0x80000000u;
    if (a == 0x800A7A5Cu) fprintf(stdout, "MENU P %08X %08X %08X %08X %08X %08X %08X ra %08X\n", r, rd(r + 4u), rd(r + 8u), rd(r + 12u), rd(r + 16u), rd(r + 20u), rd(r + 24u), g[31]);
    else fprintf(stdout, "MENU %c %d,%d %dx%d %08X %08X ra %08X\n", a == 0x800A78ECu ? 'L' : 'M', (int)(w0 & 0xFFFF), (int)(w0 >> 16), (int)(w1 & 0xFFFF), (int)(w1 >> 16), g[5], g[6], g[31]);
    fflush(stdout);
}
/* The game stands still until Godot is ready to show the race: it stops by
 * itself on the first image. 5: wants the RAM (RAMG, first visit of a track),
 * 6 1: one more image, then stop again, 6: go, 6 2: go, the same race goes on. */
static void memoire(void) {
    step = 0;
    while (s.up && hold && !orig && !step) {
        if (hold == 1 && !s.len && begin()) {
            const uint32_t at = section("RAMG");
            for (uint32_t a = 0; a < 0x200000u; a += 4u) p32(rd(0x80000000u + a));
            close_at(at); end(); hold = 2;
        }
        listen_godot(); if (s.up) { pump(); answers(); nap(); }
    }
}
static void on_draw_otag(struct CPUState *cpu, uint32_t address) {
    (void)address;
    if (!s.enabled) return;
    s.frame++;
    if (getenv("DD_MENU")) { static uint32_t n; static time_t t0; n++; if (time(NULL) != t0) { t0 = time(NULL); fprintf(stdout, "OT %u race %d ra %08X\n", (unsigned)n, s.race, cpu->gpr[31]); fflush(stdout); n = 0; } }
    if (s.race) {
        s.idle = 0;
        if (!orig && begin()) { etat(); vram(); moteur(); paroles(); autos(); figures(); lettres(); volants(); ecran(cpu->gpr[4], 0); end(); }
        if (!running && !orig && s.up && known()) hold = 2;
        running = 1;
        if (hold && !orig && s.up) memoire();
    } else if (!orig && s.up && begin()) { s.idle = 0; running = 0; etat(); vram(); paroles(); ecran(cpu->gpr[4], 1); end(); }      /* a menu: its pieces, on their own */
    s.race = 0; s.nbb = s.nsh = s.nmsg = 0;
    if (!++s.gen) { memset(s.map, 0, RAMW * sizeof *s.map); s.gen = 1; }
}
static void on_vblank(void) {
    if (!s.enabled) return;
    if (!s.up) { dial(); return; }
    { static uint32_t n; if ((n++ & 31u) == 0) cdrom_set_speed(cd_speed); }
    plug(); listen_godot(); if (!s.up) return;
    answers();
    if (++s.idle < 6 && !orig) { pump(); return; }
    if (begin()) { const int r = s.race; s.race = 0; running = 0; etat(); vram(); paroles(); s.race = r; end(); }
}
static void restart(void) { s.race = 0; s.nbb = s.nsh = s.nmsg = 0; memset(s.car_sig, 0, sizeof s.car_sig); }
static void deactivate(void) { restart(); }      /* the plan is activated again right after */
static void activate(void) {
    const char *env = getenv("DD_LIAISON");
    s.port = env ? atoi(env) : 0;
    if (s.port <= 0) return;
    static const PSXModPadTransform xf = { sizeof xf, PSX_MOD_PAD_TYPE_BIT(PSX_MOD_PAD_DIGITAL) | PSX_MOD_PAD_TYPE_BIT(PSX_MOD_PAD_DUALSHOCK), PSX_MOD_PAD_DUALSHOCK, pad };
    (void)psx_mod_set_pad_transform(0, &xf); sourced = 0; gamepad = -1;
    if (s.enabled) return;
    s.buf = (uint8_t *)malloc(CAP); s.map = (uint16_t *)calloc(RAMW, sizeof *s.map);
#ifdef _WIN32
    WSADATA w; WSAStartup(MAKEWORD(2, 2), &w);
    /* Windows slows down programs without a visible window: coarse timers,
     * low-power cores. This one is the game itself. */
    { typedef struct { ULONG v, mask, state; } Throttle; Throttle t = { 1, 1 | 4, 0 };
      typedef BOOL(WINAPI * Set)(HANDLE, int, LPVOID, DWORD); typedef UINT(WINAPI * Tick)(UINT);
      Set f = (Set)(void *)GetProcAddress(GetModuleHandleA("kernel32.dll"), "SetProcessInformation"); if (f) f(GetCurrentProcess(), 4, &t, sizeof t);
      HMODULE mm = LoadLibraryA("winmm.dll"); Tick b = mm ? (Tick)(void *)GetProcAddress(mm, "timeBeginPeriod") : NULL; if (b) b(1);
      SetPriorityClass(GetCurrentProcess(), ABOVE_NORMAL_PRIORITY_CLASS); }
    InitializeCriticalSection(&lock); wake = CreateEventA(NULL, FALSE, FALSE, NULL);
    for (int i = 0; i < HANDS; i++) { HANDLE h = CreateThread(NULL, 0, hand, NULL, 0, NULL); if (h) { SetThreadPriority(h, THREAD_PRIORITY_BELOW_NORMAL); CloseHandle(h); } }
#else
    for (int i = 0; i < HANDS; i++) { pthread_t t; if (!pthread_create(&t, NULL, hand, NULL)) pthread_detach(t); }
#endif
    /* Loads: the emulated drive reads faster; the game itself, its films and its
     * music keep their speed. DD_CD=1 gives the original drive. */
    env = getenv("DD_CD"); cd_speed = env ? atoi(env) : 8;
    s.gen = 1; s.sock = NOSOCK; s.enabled = s.buf && s.map;
}

/* A broken front wheel pulls the car to its side by a third of the full lock, for
 * the rest of the race: with a pad it feels like a car that steers by itself. The
 * player keeps a light pull only. Rivals and the original mode are untouched. */
static void on_wheel(struct CPUState *cpu, int32_t pull) {
    if (!s.enabled || orig || (rd(cpu->gpr[29] + 0x50u) & 0xFFu) != (rd(0x800BC1BCu) >> 8 & 0xFFu)) return;
    cpu->gpr[17] = (uint32_t)((int32_t)cpu->gpr[17] + pull);
}
static void on_wheel_left(struct CPUState *cpu, uint32_t a) { (void)a; on_wheel(cpu, 0x64 - 0x0C); }
static void on_wheel_right(struct CPUState *cpu, uint32_t a) { (void)a; on_wheel(cpu, 0x0C - 0x64); }

PSX_MOD_CONSTRUCTOR(dd_register_link)
{
    static const struct { uint32_t address; PSXModFunctionEntryCallback fn; } hooks[] = {
        { 0x800A7AE0u, on_draw_otag }, { DD_BILLBOARD, on_billboard }, { 0x80089C40u, on_scenery },
        { 0x800A3A78u, on_rtp4 }, { 0x800A3B48u, on_rtp4 }, { 0x800A3E4Cu, on_rtp4 },
        { 0x8001A850u, on_object }, { 0x800A3D24u, on_rtp3 }, { 0x800A5B54u, on_rtp3 },
        { 0x800A78ECu, on_menu }, { 0x800A7964u, on_menu }, { 0x800A7A5Cu, on_menu },
    };
    if (!psx_mod_register_instruction_plugin(PLUGIN_ID, 0x8009A108u, 0x2631FF9Cu, on_wheel_left) ||
        !psx_mod_register_instruction_plugin(PLUGIN_ID, 0x8009A11Cu, 0x26310064u, on_wheel_right)) fprintf(stderr, "[dd-link] steering hook not registered\n");
    (void)psx_mod_register_activation_plugin(PLUGIN_ID, activate);
    (void)psx_mod_register_session_reset_plugin(PLUGIN_ID, deactivate);
    (void)psx_mod_register_savestate_plugin(PLUGIN_ID, restart);
    (void)psx_mod_register_vblank_plugin(PLUGIN_ID, on_vblank);
    for (size_t i = 0; i < sizeof hooks / sizeof hooks[0]; i++)
        if (!psx_mod_register_function_entry_plugin(PLUGIN_ID, hooks[i].address, hooks[i].fn))
            fprintf(stderr, "[dd-link] hook %08X not registered\n", (unsigned)hooks[i].address);
}
