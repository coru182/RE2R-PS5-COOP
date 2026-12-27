# Building and testing

## Tests on a PC

Needs Linux (or WSL), GCC, Make and Python 3. No console, SDK or game files.

```sh
make test
```

This builds the core for PC and checks it against a small synthetic type database, then runs the hook tool against a simulated game with real executable memory and a second thread calling the function while it is patched and restored.

## Payloads

Needs clang 18, lld, `llvm-objdump-18` and [ps5-payload-sdk](https://github.com/ps5-payload-dev/sdk). Firmware 14.23 needs SDK commit `dfcd88c` or newer.

```sh
git clone https://github.com/ps5-payload-dev/sdk
make -C sdk DESTDIR=/opt/ps5-payload-sdk install

make payloads PS5_PAYLOAD_SDK=/opt/ps5-payload-sdk
make send PS5_HOST=<console-ip>
```

The build stops with an error if the SDK does not support firmware 14.23.

| Payload | Purpose |
|---|---|
| `re2lua.elf` | The co-op runtime |
| `re2dump.elf` | Read-only. Checks the game build and saves a snapshot of its type database to `/data/re2core/tdb_live.bin` |
| `re2hook.elf` | Hooks one harmless function for four seconds, counts its calls and restores it. Tells whether hooks work on a given firmware |

On an untested firmware, run `re2dump.elf` first, then `re2hook.elf`, and only then `re2lua.elf`.

## Testing the in-game core

```sh
make test-core PS5_PAYLOAD_SDK=/opt/ps5-payload-sdk
```

This loads the same core binary that goes to the console into a simulated game, and covers low memory, an unsupported build and missing system functions.

## Running a script against the type database

`re2host` runs any REFramework script on a PC and reports which types, methods and API functions it could not find. It accepts a decrypted `eboot.bin` from your own copy of the game, or a snapshot made with `re2dump.elf`:

```sh
make
./re2host -o report.txt tdb_live.bin path/to/script.lua
```

## Supporting another build of the game

The fixed addresses are in:

- `payload/game_version.h`: type database, counts, free space, `InputSystem:update`
- `payload/loader.c`: space used by the hook trampolines
- `payload/hook_probe.c`: functions used by the hook test
- `ingame/game.c`: engine functions and globals, invocation wrappers
- `ingame/hook.c`: application object and frame stage table

Never bypass the build check: a wrong address will crash the game.
