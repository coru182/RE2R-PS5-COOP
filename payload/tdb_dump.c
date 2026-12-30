/* re2dump: reads (read only) RE2's type database while the game is running,
 * saves a snapshot to /data/re2core and exits. It does not modify the game. */
#include "platform.h"
#include <errno.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include "builds.h"
#include "tdb.h"

#define CHUNK (1u << 20)
/* Data area to search in an unknown build. It starts after the code of every known one: code is never read. */
#define SCAN_FROM 0x5a80000ull
#define SCAN_TO   0x8cc6000ull

static FILE *flog;
static char why[160] = "no running game recognised";  /* reason, for the notification */
void say(const char *f, ...) {
    va_list a; char s[512];
    va_start(a, f); vsnprintf(s, sizeof s, f, a); va_end(a);
    printf("%s\n", s); fflush(stdout);
    if (flog) { fprintf(flog, "%s\n", s); fflush(flog); fsync(fileno(flog)); }   /* survives an abrupt end */
}

/* The type database at the place of a known build: its address, or 0. */
static uint64_t known(int pid, uint64_t base, const GameBuild *g, uint8_t head[0x100]) {
    uint64_t at = base + g->tdb;
    return plat_read(pid, at, head, 0x100) && tdb_measure(head, at) ? at : 0;
}

/* If the system does not say where the executable is (or gets it wrong), try each memory region. */
static uint64_t find_base(int pid, uint64_t *at, uint8_t head[0x100]) {
    enum { MAX = 8192 };
    Region *r = malloc(MAX * sizeof *r);
    int n = r ? plat_regions(pid, r, MAX) : -1;
    uint64_t base = 0;
    say("  memory regions: %d", n);
    for (int i = 0; i < n && !base; i++)
        for (int k = 0; k < 2 * NBUILDS && !base; k++) {
            const GameBuild *g = &BUILDS[k / 2];
            uint64_t b = k & 1 ? r[i].start - g->data_seg : r[i].start, want = b + g->tdb;
            if (b > r[i].start) continue;
            for (int j = 0; j < n; j++)                   /* only read if the region exists and is readable */
                if (want >= r[j].start && want + 0x100 <= r[j].end && (r[j].prot & 1)) { if ((*at = known(pid, b, g, head))) base = b; break; }
        }
    for (int i = 0, m = 0; i < n && !base && m < 40; i++)
        if (r[i].end - r[i].start >= 0x100000) { say("    0x%llx-0x%llx protection %d", (unsigned long long)r[i].start, (unsigned long long)r[i].end, r[i].prot); m++; }
    free(r);
    return base;
}

static uint64_t scan_tdb(int pid, uint64_t base, uint8_t head[0x100]) {
    say("  not at the known offset; searching the data");
    uint8_t *b = malloc(CHUNK);
    uint64_t found = 0;
    for (uint64_t o = SCAN_FROM; b && !found && o < SCAN_TO; o += CHUNK) {
        size_t n = SCAN_TO - o < CHUNK ? (size_t)(SCAN_TO - o) : CHUNK;
        if (!plat_read(pid, base + o, b, n)) continue;
        for (size_t i = 0; i + 8 <= n; i += 4)
            if (!memcmp(b + i, "TDB", 4) && plat_read(pid, base + o + i, head, 0x100) && tdb_measure(head, base + o + i)) { found = base + o + i; break; }
    }
    free(b);
    return found;
}

static bool save(const char *path, const DumpHeader *h, const uint8_t *d) {
    FILE *f = fopen(path, "wb");
    if (!f) return false;
    bool ok = fwrite(h, sizeof *h, 1, f) == 1 && fwrite(d, 1, h->size, f) == h->size;
    ok = !fflush(f) && !fsync(fileno(f)) && ok;
    return !fclose(f) && ok;
}

/* Functions the mod needs to hook or call. */
static const char *const key[][2] = {
    {"app.ropeway.InputSystem", "getStick"}, {"app.ropeway.InputSystem", "isOn"}, {"app.ropeway.InputUnit", "update"},
    {"app.ropeway.HitPointController", "addDamage"}, {"app.ropeway.PlayerManager", "get_CurrentPlayer"},
    {"app.ropeway.survivor.Inventory", "equipMainSlot"}, {"app.ropeway.camera.CameraSystem", "get_CameraYaw"},
    {"app.ropeway.EnemyManager", "update"}, {"via.SceneManager", "get_CurrentScene"}, {"via.Application", "get_ElapsedSecond"}};

/* 0 = RE2 and it went well, 1 = not RE2, 2 = RE2 but it failed */
static int inspect(const Proc *p) {
    uint8_t head[0x100];
    say("Game %s (pid %d)", p->title, p->pid);
    uint64_t base = plat_mapbase(p->pid);
    say("  executable according to the system: 0x%llx", (unsigned long long)base);
    uint64_t at = 0;
    for (int i = 0; base && !at && i < NBUILDS; i++) at = known(p->pid, base, &BUILDS[i], head);
    if (!at) {
        uint64_t b2 = find_base(p->pid, &at, head);
        if (b2) { base = b2; say("  executable found through the memory map: 0x%llx", (unsigned long long)base); }
        else if (base) at = scan_tdb(p->pid, base, head);
    }
    say("  read method: %s", plat_reader());
    if (!at) {
        snprintf(why, sizeof why, "%s running, base 0x%llx, read method %s", p->title, (unsigned long long)base, plat_reader());
        say("  no known RE Engine TDB");
        return 1;
    }
    DumpHeader h = {.mapbase = base, .tdb = at, .size = tdb_measure(head, at), .fw = plat_firmware(), .pid = (uint32_t)p->pid};
    memcpy(h.magic, DUMP_MAGIC, 8);
    memcpy(h.title, p->title, sizeof h.title);
    say("  TDB at executable+0x%llx, %.1f MB", (unsigned long long)(at - base), h.size / 1048576.0);

    uint8_t *d = malloc(h.size);
    if (!d) { say("  out of memory for the copy"); return 2; }
    for (uint64_t o = 0; o < h.size; o += CHUNK) {
        size_t n = h.size - o < CHUNK ? (size_t)(h.size - o) : CHUNK;
        if (!plat_read(p->pid, at + o, d + o, n)) { say("  read failed at +0x%llx", (unsigned long long)o); free(d); return 2; }
    }
    Tdb t;
    const char *e = tdb_open_at(&t, d, h.size, at);
    if (e) { say("  the copy cannot be read: %s", e); free(d); return 2; }
    if (!tdb_find_type(&t, "app.ropeway.InputSystem")) { say("  RE Engine, but not RE2"); tdb_close(&t); free(d); return 1; }

    uint32_t have = 0, in = 0, vt = 0;
    uint64_t sample = 0;
    for (uint32_t m = 1; m < t.nmethods; m++) {
        uint64_t f = (uintptr_t)tdb_method_function(&t, m);
        have += f != 0;
        if (f >= base && f < at) { in++; if (!sample) sample = f; }
    }
    for (uint32_t i = 1; i < t.ntypes; i++) vt += tdb_type_vt(&t, i) != NULL;
    say("  version %u: %u types (%u already created), %u methods", t.version, t.ntypes, vt, t.nmethods);
    say("  methods with an address: %u, inside the executable: %u", have, in);
    for (size_t i = 0; i < sizeof key / sizeof *key; i++) {
        uint32_t m = tdb_find_method(&t, tdb_find_type(&t, key[i][0]), key[i][1]);
        uint64_t f = m ? (uintptr_t)tdb_method_function(&t, m) : 0;
        say("    %s:%s -> %s0x%llx", key[i][0], key[i][1], f >= base && f < at ? "executable+" : "",
            (unsigned long long)(f >= base && f < at ? f - base : f));
    }
    char path[256];
    snprintf(path, sizeof path, "%s/tdb_live.bin", plat_dir());
    bool ok = save(path, &h, d);
    say(ok ? "  snapshot saved: %s" : "  could NOT save %s", path);
    /* Last, with everything saved: the protection of a function's page. */
    if (sample) {
        int pr = plat_protection(p->pid, sample);
        if (pr < 0) say("  code protection: unavailable");
        else say("  code protection: %s%s%s (0x%x)", pr & 1 ? "read " : "", pr & 2 ? "write " : "", pr & 4 ? "execute" : "", pr);
    }
    char msg[200];
    snprintf(msg, sizeof msg, "re2dump: %s\n%u of %u functions located", ok ? "done" : "read, but not saved", have, t.nmethods);
    plat_notify(msg);
    tdb_close(&t); free(d);
    return ok ? 0 : 2;
}

int main(void) {
    char path[256];
    plat_notify("re2dump 5: starting, reading RE2...");
    if (mkdir(plat_dir(), 0777) && errno != EEXIST) say("could not create %s", plat_dir());
    snprintf(path, sizeof path, "%s/re2dump.txt", plat_dir());
    flog = fopen(path, "w");
    say("re2dump 5 (read only), firmware 0x%08x", plat_firmware());
    Proc ps[16];
    int n = plat_games(ps, 16), r = 1;
    say("running games: %d", n);
    for (int i = 0; i < n && r == 1; i++) r = inspect(&ps[i]);
    if (r == 1) {
        char msg[256];
        snprintf(msg, sizeof msg, "re2dump 5: could not read RE2.\n%s", why);
        plat_notify(msg);
    }
    if (r == 2) plat_notify("re2dump: found RE2 but the read failed.\nDetails in /data/re2core/re2dump.txt");
    say("RESULT: %s", r == 0 ? "OK" : r == 1 ? "RE2 not found" : "failed");
    if (flog) fclose(flog);
    return r;
}
