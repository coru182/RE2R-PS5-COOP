/* Recognises the running build of RE2 before anything is written. */
#ifndef GAME_VERSION_H
#define GAME_VERSION_H
#include <string.h>
#include "builds.h"
#include "platform.h"
#define BUILDS_TEXT "80165 or 80240 types"
static const uint8_t UPDATE_HEAD[8] = {0x55, 0x48, 0x89, 0xE5, 0x41, 0x57, 0x41, 0x56};
static inline bool rd64(int pid, uint64_t a, uint64_t *v) { return plat_read(pid, a, v, 8); }
static inline bool is_build(int pid, uint64_t base, const GameBuild *g) {
    uint32_t h[5]; uint64_t tab;
    if (!plat_read(pid, base + g->tdb, h, sizeof h) || memcmp(h, "TDB", 4) || h[1] != 70 || h[3] != g->types || h[4] != g->methods) return false;
    if (!rd64(pid, base + g->tdb + 0x70, &tab)) return false;
    if (tab < base) tab += base + g->tdb;
    const struct { uint32_t id; uint64_t at; } f[] = {{UPDATE_ID, g->update}, {GUI_UPDATE_ID, g->gui_update}, {FLOW_UPDATE_ID, g->flow_update}};
    for (int i = 0; i < 3; i++) { uint64_t fn; if (!rd64(pid, tab + f[i].id * 16ull + 8, &fn) || fn != base + f[i].at) return false; }
    return true;
}
/* The supported build running in the process, or NULL. */
static inline const GameBuild *game_build(int pid, uint64_t base) {
    for (int i = 0; i < NBUILDS; i++) if (is_build(pid, base, &BUILDS[i])) return &BUILDS[i];
    return NULL;
}
#endif
