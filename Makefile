# RE2R-PS5-COOP
#
#   make test        PC build + test suite (no console, no game files)
#   make test-core   in-game core inside the simulated game (needs the PS5 SDK)
#   make payloads    PS5 payloads (needs the PS5 SDK)

CC              ?= gcc
OBJDUMP         ?= llvm-objdump-18
PS5_PAYLOAD_SDK ?= /opt/ps5-payload-sdk
PS5_CC          := $(PS5_PAYLOAD_SDK)/bin/prospero-clang
PS5_HOST        ?= ps5
PS5_PORT        ?= 9021
WAIT            ?= 80

LUA_DIR := third_party/lua
CFLAGS  ?= -O2 -g
CFLAGS  += -std=c11 -D_GNU_SOURCE -Wall -Wextra -Icore -I$(LUA_DIR) -Ipayload
LUA     := $(filter-out $(addprefix $(LUA_DIR)/,lua.c luac.c onelua.c ltests.c),$(wildcard $(LUA_DIR)/*.c))
HEADERS := $(wildcard core/*.h host/*.h payload/*.h)
OBJ     := $(patsubst %.c,build/%.o,core/tdb.c core/recore.c host/image.c host/main.c $(LUA)) build/prelude.o

.PHONY: all test test-core payloads send clean
all: re2host

# ---- PC -------------------------------------------------------------------
re2host: $(OBJ)
	$(CC) $(CFLAGS) -o $@ $^ -lm
build/%.o: %.c $(HEADERS)
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c -o $@ $<
build/prelude.c: core/prelude.lua
	@mkdir -p build
	python3 -c "d=open('core/prelude.lua','rb').read();print('#include <stddef.h>\nconst char recore_prelude[]={'+','.join(map(str,d))+',0};\nconst size_t recore_prelude_len=%d;'%len(d))" > $@
build/prelude.o: build/prelude.c
	$(CC) $(CFLAGS) -c -o $@ $<

# The console programs, running against a simulated game.
re2dump_pc: payload/tdb_dump.c payload/plat_pc.c core/tdb.c host/image.c $(HEADERS)
	$(CC) $(CFLAGS) -Ihost -o $@ $(filter %.c,$^)
re2hook_pc: payload/hook_probe.c tests/sim_hook.c payload/hook_probe.h payload/platform.h payload/game_version.h core/builds.h
	$(CC) $(CFLAGS) -o $@ $(filter %.c,$^) -lpthread

test: re2host re2dump_pc re2hook_pc
	python3 tests/test.py
	python3 tests/test_hook.py

# ---- core that runs inside the game ---------------------------------------
# Always built with the PS5 SDK; the simulator loads the very same binary.
CORE_FLAGS := -c -O2 -fPIC -march=x86-64-v2 -fvisibility=hidden -fno-stack-protector -Wall \
              -Icore -I$(LUA_DIR) -Iingame -D_GNU_SOURCE -DNDEBUG
CORE_SRC   := $(filter-out $(addprefix $(LUA_DIR)/,liolib.c loadlib.c linit.c),$(LUA)) \
              core/tdb.c core/recore.c ingame/ingame.c ingame/game.c ingame/hook.c build/prelude.c
build/ingame.so: $(CORE_SRC) ingame/runtime.c $(wildcard core/*.h ingame/*.h)
	@mkdir -p build/ig
	@for f in $(CORE_SRC); do $(PS5_CC) $(CORE_FLAGS) $$f -o build/ig/$$(basename $$f .c).o || exit 1; done
	$(PS5_CC) $(CORE_FLAGS) -fno-builtin ingame/runtime.c -o build/ig/runtime.o
	ld.lld -shared -Bsymbolic -z norelro -z now -e core_frame -o $@ build/ig/*.o

LOADER_SRC := payload/loader.c payload/blob.S ingame/bridge.S
LOADER_DEP := build/ingame.so $(wildcard ingame/*.lua core/*.h payload/*.h ingame/*.h)
re2lua_pc: $(LOADER_SRC) tests/sim_lua.c host/image.c $(LOADER_DEP)
	$(CC) $(CFLAGS) -DWAIT_S=$(WAIT) -DDETACH=1 -DNO_BLACK_BOX -Ihost -Iingame -o $@ $(LOADER_SRC) tests/sim_lua.c host/image.c -lpthread -lm -ldl
test-core: re2lua_pc
	python3 tests/test_lua.py

# ---- PS5 payloads ---------------------------------------------------------
PS5_FLAGS := -std=gnu11 -O2 -Wall -Wextra -Icore -Ipayload -Iingame
# Older SDKs build fine but do not know this firmware: fail instead of shipping that payload.
CHECK_SDK = @$(OBJDUMP) -d $@ --no-show-raw-insn | grep -q '0x14230000' || { echo "ERROR: this SDK does not support firmware 14.23, use a newer one"; exit 1; }
.DELETE_ON_ERROR:

payloads: re2lua.elf re2hook.elf re2dump.elf
re2lua.elf: $(LOADER_SRC) payload/plat_ps5.c $(LOADER_DEP)
	$(PS5_CC) $(PS5_FLAGS) -o $@ $(LOADER_SRC) payload/plat_ps5.c
	$(CHECK_SDK)
re2hook.elf: payload/hook_probe.c payload/plat_ps5.c $(wildcard payload/*.h) core/builds.h
	$(PS5_CC) $(PS5_FLAGS) -o $@ $(filter %.c,$^)
	$(CHECK_SDK)
re2dump.elf: payload/tdb_dump.c payload/plat_ps5.c core/tdb.c $(HEADERS)
	$(PS5_CC) $(PS5_FLAGS) -o $@ $(filter %.c,$^)
	$(CHECK_SDK)
send: re2lua.elf
	nc -w 3 $(PS5_HOST) $(PS5_PORT) < $<

clean:
	rm -rf build re2host re2dump_pc re2hook_pc re2lua_pc re2lua.elf re2hook.elf re2dump.elf
