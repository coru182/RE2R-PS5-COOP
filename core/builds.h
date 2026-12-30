/* Fixed addresses of each supported build of RE2 (PPSA04288), from the start of the executable.
 * The build is recognised by its type database: number of types and methods. */
#ifndef BUILDS_H
#define BUILDS_H
#include <stdint.h>
typedef struct {
    uint32_t types, methods;
    uint64_t tdb, tdb_end;                      /* type database; end of the data segment in the file */
    uint64_t data_seg;                          /* start of the segment holding it */
    uint64_t code_end;                          /* no function starts after this */
    uint64_t rodata, rodata_end;                /* read-only data: names */
    uint64_t bridge, hooks[2][2];               /* free space at the end of the code: 256 bytes, and the ranges for hooks */
    uint64_t update, gui_update, flow_update;   /* InputSystem:update (once per frame), GUIMaster:update, MainFlowManager:update */
    uint64_t f_context, f_addref, f_release, f_resource, f_res_addref, f_begin, f_locals, f_end;   /* engine functions */
    uint64_t g_app, g_vm, g_resmgr, g_types, g_wrappers;                                           /* engine data */
    uint32_t n_wrappers;
} GameBuild;
enum { UPDATE_ID = 140325, GUI_UPDATE_ID = 96705, FLOW_UPDATE_ID = 99107, BRIDGE_ROOM = 256 };     /* the same in every build */
#define SLOT_IN_TDB 0xE8                        /* 8 bytes of padding after the header, unused */
static const GameBuild BUILDS[] = {
    {.types = 80165, .methods = 536133, .tdb = 0x6f75be0, .tdb_end = 0x8c557c8, .data_seg = 0x6794000,
     .code_end = 0x5a18000, .rodata = 0x5a1c000, .rodata_end = 0x6698000,
     .bridge = 0x5a18400, .hooks = {{0x5a18500, 0x5a1c000}, {0x5a18060, 0x5a18400}},
     .update = 0x9cab80, .gui_update = 0xa1b8d0, .flow_update = 0xeb5480,
     .f_context = 0x1ed6670, .f_addref = 0x1ed4040, .f_release = 0x1ed4490, .f_resource = 0x1f00ff0,
     .f_res_addref = 0x1efcd10, .f_begin = 0x1eecc00, .f_locals = 0x1eed790, .f_end = 0x1eecc60,
     .g_app = 0x8cf34a0, .g_vm = 0x8cf34b0, .g_resmgr = 0x8cf34a8, .g_types = 0x8d333b0, .g_wrappers = 0x67e0010, .n_wrappers = 5510},
    /* version 01.000.003, addresses contributed in issue 1 */
    {.types = 80240, .methods = 536633, .tdb = 0x6fdf170, .tdb_end = 0x8cc5ad8, .data_seg = 0x67fc000,
     .code_end = 0x5a7d000, .rodata = 0x5a80000, .rodata_end = 0x6704000,
     .bridge = 0x5a7d780, .hooks = {{0x5a7d880, 0x5a80000}, {0, 0}},
     .update = 0xcef210, .gui_update = 0xd3f0c0, .flow_update = 0x11aa470,
     .f_context = 0x1f3af40, .f_addref = 0x1f38910, .f_release = 0x1f38d60, .f_resource = 0x1f658c0,
     .f_res_addref = 0x1f615e0, .f_begin = 0x1f514d0, .f_locals = 0x1f52060, .f_end = 0x1f51530,
     .g_app = 0x8d639f0, .g_vm = 0x8d63a00, .g_resmgr = 0x8d639f8, .g_types = 0x8da5470, .g_wrappers = 0x6848010, .n_wrappers = 5525},
};
enum { NBUILDS = sizeof BUILDS / sizeof *BUILDS };
#endif
