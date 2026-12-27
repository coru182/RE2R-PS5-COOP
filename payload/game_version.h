/* Data for the supported build of RE2 (PPSA04288, 80165 types). */
#ifndef GAME_VERSION_H
#define GAME_VERSION_H
#include <string.h>
#include "platform.h"
#define TDB_AT   0x6f75be0ull
#define TDB_END  0x8c557c8ull                /* end of the data segment in the file */
#define N_TYPES  80165u
#define N_METH   536133u
#define SLOT_AT  (TDB_AT + 0xE8)             /* 8 bytes of padding, unused */
#define CAVE_AT  0x5a18400ull                /* free space at the end of the code */
#define UPDATE_AT 0x9cab80ull                /* InputSystem:update, once per frame */
#define UPDATE_ID 140325u
static const uint8_t UPDATE_HEAD[8] = {0x55, 0x48, 0x89, 0xE5, 0x41, 0x57, 0x41, 0x56};
static inline bool rd64(int pid, uint64_t a, uint64_t *v) { return plat_read(pid, a, v, 8); }
static inline bool same_game(int pid, uint64_t base) {
    uint32_t h[5]; uint64_t tab, fn;
    if (!plat_read(pid, base + TDB_AT, h, sizeof h) || memcmp(h, "TDB", 4) || h[1] != 70 || h[3] != N_TYPES || h[4] != N_METH) return false;
    if (!rd64(pid, base + TDB_AT + 0x70, &tab)) return false;
    if (tab < base) tab += base + TDB_AT;
    return rd64(pid, tab + UPDATE_ID * 16ull + 8, &fn) && fn == base + UPDATE_AT;
}
#endif
