/* Fake game for re2hook: real executable memory and a thread calling a function.
 * MODE: ok | second | none | dataonly | perm | kernel | codekernel | silent | other (different build) | busy */
#include <errno.h>
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>
#include "builds.h"
#include "hook_probe.h"
#include "platform.h"
static uint8_t *g;
static const char *mode = "ok";
static volatile unsigned long calls, bad;
static const GameBuild *V = &BUILDS[0];                  /* BUILD: which one to simulate */
static uint64_t at[3];
static const uint32_t me[3] = {140325, 96705, 99107};
static void *loop(void *a) {
    (void)a;
    int k = !strcmp(mode, "second") ? 1 : 0;
    long (*f)(long) = (long (*)(long))(void *)(g + at[k]);
    for (long i = 0;; i++) {
        if (strcmp(mode, "none") && f(i) != i + 7) bad++;
        calls++;
        usleep(200);
    }
    return NULL;
}
static void init(void) {
    if (g) return;
    if (getenv("MODE")) mode = getenv("MODE");
    if (getenv("BUILD")) V = &BUILDS[atoi(getenv("BUILD"))];
    at[0] = V->update; at[1] = V->gui_update; at[2] = V->flow_update;
    g = mmap(NULL, 0x7000000 + 0x900000, PROT_READ | PROT_WRITE | PROT_EXEC, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
    uint32_t h[5] = {0x424454, 70, 0, V->types, V->methods};
    if (!strcmp(mode, "other")) h[3]++;
    memcpy(g + V->tdb, h, sizeof h);
    uint64_t tab = 0x100; memcpy(g + V->tdb + 0x70, &tab, 8);
    for (int i = 0; i < 3; i++) {
        static const uint8_t tail[] = {0x48, 0x8D, 0x47, 0x07, 0x41, 0x5E, 0x41, 0x5F, 0x5D, 0xC3};  /* lea rax,[rdi+7]; pops; ret */
        uint64_t f = (uint64_t)(uintptr_t)g + at[i];
        memcpy(g + at[i], PROLOGUE, 8); memcpy(g + at[i] + 8, tail, sizeof tail);
        memcpy(g + V->tdb + 0x100 + me[i] * 16ull + 8, &f, 8);
    }
    if (!strcmp(mode, "busy")) g[V->tdb + 0xE8] = 1;
    pthread_t t; pthread_create(&t, NULL, loop, NULL);
}
int plat_games(Proc *o, int max) { (void)max; init(); o->pid = 5; strcpy(o->title, "PPSA04288"); return 1; }
uint64_t plat_mapbase(int pid) { (void)pid; return (uint64_t)(uintptr_t)g; }
int plat_regions(int p, Region *o, int m) { (void)p; (void)o; (void)m; return -1; }
bool plat_read(int pid, uint64_t a, void *b, size_t n) { (void)pid; memcpy(b, (void *)(uintptr_t)a, n); return true; }
int plat_write(int how, int pid, uint64_t a, const void *b, size_t n) {
    (void)pid;
    bool text = a < (uint64_t)(uintptr_t)g + V->rodata;
    if (!strcmp(mode, "dataonly") && text) return EFAULT;
    if (!strcmp(mode, "perm") && text && how == 1) return EPERM;       /* writes must be enabled first */
    if (!strcmp(mode, "kernel") && how != 3) return EPERM;                /* mdbg fully blocked */
    if (!strcmp(mode, "codekernel") && how != 3 && text) return EPERM;
    if (!strcmp(mode, "silent")) return 0;                                  /* claims success without writing */
    if (n == 8) __atomic_store_n((uint64_t *)(uintptr_t)a, *(const uint64_t *)b, __ATOMIC_SEQ_CST); else memcpy((void *)(uintptr_t)a, b, n);
    return 0;
}
bool plat_peek(int pid, uint64_t a, void *b, size_t n) { return plat_read(pid, a, b, n); }
int plat_protection(int p, uint64_t a) { (void)p; (void)a; return 4; }
const char *plat_reader(void) { return "sim"; }
uint32_t plat_firmware(void) { return 0x14230000; }
void plat_notify(const char *m) { printf("[notify] %s\n", m); if (g && bad) { printf("BAD RESULTS %lu\n", bad); _exit(99); } }
const char *plat_dir(void) { return getenv("OUT"); }
