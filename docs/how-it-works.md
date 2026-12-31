# How it works

The mod is about 2 MB of Lua that expects REFramework around it. On PS5 there is no REFramework, no DLL injection and no writable code. This page explains what replaces them.

```mermaid
flowchart LR
  subgraph P["Payload process (payload/)"]
    L["loader.c"]
  end
  subgraph G["Game process"]
    B["bridge.S<br/>called once per frame"] --> C["Core (ingame/, core/)<br/>Lua 5.4 + API"]
    C --> M["Co-op mod<br/>(user supplied)"]
    C <--> E["RE Engine"]
  end
  L -- "writes bridge, core and hooks" --> G
  C -- "logs, hook requests, files to save" --> L
  L <--> D["/data/re2core"]
```

Two sides cooperate through one shared block of memory (`ingame/arena.h`):

- The **core** runs inside the game. It never touches files or the system.
- The **payload** stays in its own process. It patches code, reads the log and does all the file work.

## 1. Loading

`payload/loader.c` runs in this order:

1. **Identify the build.** The type database header, its counts and the addresses of three functions must all match one of the entries in `core/builds.h`. If anything differs, it exits before writing.
2. **Attach the bridge.** A small assembly stub (`ingame/bridge.S`) goes into unused space at the end of the game's code, and the first 8 bytes of `InputSystem:update`, which runs once per frame, are replaced with a jump to it.
3. **Get memory.** The bridge makes the *game* call its own `mmap`. It asks for 64 MB and falls back to 40 and 16.
4. **Copy the core.** The core is a shared ELF relocated on the payload side, copied over, read back and compared. Only then is it made executable.
5. **Run.** From here on, the bridge calls the core once per frame.

Code pages are execute-only, so reads and writes to them go through the kernel's direct mapping of physical memory. Each patch is a single aligned 8 byte write, so no thread can ever see half of a jump.

Start-up is spread across frames: Lua self-test, then the type database, then one script per frame.

## 2. Reading the type database

RE Engine ships its own reflection data, the *TDB*: every type, method and field, with names, signatures and, once the game is running, function addresses. `core/tdb.c` reads version 69 and 70 from nothing but a pointer, so the same code works on a file on a PC and on the live game.

This is what makes names such as `app.ropeway.PlayerManager` usable from a script.

## 3. Calling the game

Managed methods on PS5 receive a thread context first: `(context, object, args...)`. Return values are the tricky part, since small structs come back in registers and others through memory, depending on details of the original C++ type.

Rather than guess, `ingame/game.c` calls methods through the **game's own invocation wrappers**, the table the engine uses for its scripts. Each wrapper knows where its arguments go and how its result returns.

Object lifetime follows the engine too: references are taken and released with its own functions, and releases are deferred to a quiet point of the main thread.

## 4. Hooks

A script can hook any method with a *pre* and a *post* function, as in REFramework: inspect or change arguments, skip the call, or replace the result.

- The core files a request in a table. The payload picks it up, relocates the start of the function (`payload/relocate.h`) and writes the jump. The relocator only accepts instructions it knows and refuses anything else.
- The compiler merges identical functions, so one address may belong to many methods. The core counts how many share it. A few are filtered by the object's class; an empty function shared by thousands is left alone.
- Lua is single threaded and the game is not. A lock lets one game thread in at a time, with a time limit so a busy thread skips its turn instead of freezing the game.
- When a hook skips a method that returns `bool`, the result is `true`, which is what scripts written for REFramework on PC end up seeing.

With a save loaded, the mod installs around 320 hooks.

## 5. Frame stages

The mod runs different parts at different moments: before rendering, after motion, and so on. The engine keeps a table with a function pointer per stage. The core replaces six of those pointers with wrappers that run the script's callbacks before and after the original.

## 6. Drawing

There is no ImGui on PS5. `ingame/draw.lua` turns each rectangle, circle and piece of text the mod asks for into an element of the **game's own GUI** (`via.gui.Rect`, `Circle`, `Text`).

- Elements are pooled, and only properties that changed are written.
- In split screen, each half is a separate render output, so there is one layer per half.
- Drawing order is reproduced with GUI priorities.
- Elements need unique names among siblings, or the engine silently rejects them.
- Text widths come from a table of the game font's glyph advances.

## 7. Controllers and triggers

- The Create button is reserved by the system, so the touchpad click is reported as *Back*.
- **Triggers.** The PS5 version adds a step PC does not have. Before firing, the game asks whether the adaptive trigger reached its firing point, and it always asks about player 1's controller. While the game's trigger code runs for player 2, `ingame/compat.lua` points it at player 2's controller and at the rounds in player 2's weapon.
- **Vibration.** The mod keeps player 2's shots and hits away from player 1's controller. Those requests now play on player 2's, with the game's own priorities and durations. Fine vibration is different: the game sends one signal to every controller, so while only one player causes it, it is silenced on the other one (`DualSenseDevice.set_VibrationWaveIndex`).
- **Light bar.** The game shows player 1's health on every controller. Player 2's gets the colour of their own.

## 8. Compatibility fixes

`compat.lua` also handles these cases outside the controllers:

- **Inlined methods.** The PS5 compiler inlined some small methods into their callers, so a hook on them installs correctly but never runs. `ShellGeneratorBase.generate` is one: firing a gun goes straight to `generateShellProcess`, which is hooked instead for grenades, rockets and flames. When a feature does nothing on PS5, check first that the hooked method has any callers.
- **Reach.** The mod picks up the nearest item by distance alone. Before accepting one, the runtime checks for a closed door between player 2 and the item, then casts rays to look for a wall.
- **Camera.** Player 2's camera starts from the body and casts a fan of rays, first towards the shoulder and then backwards, so it stops before a wall instead of crossing it.
- **Doors.** The opening speed is added every frame on PS5, so a value that is fine on PC opens a door instantly. Player 2 gets the game's own burst when running and the normal starting speed when walking, with a minimum speed until the door is fully open.
- **Icons.** The game only draws interaction icons for player 1. Player 2 gets copies of the same GUI, driven through the same states: `FADE_IN`, `OtoB` (marker to button), `BtoO` (button to marker) and `FADE_OUT`. Door icons use the position the game itself computes for the handle. The game also reacts to player 2 being near a door and shows that icon to player 1, so those are hidden while player 1 is far away.
- **Recoil.** Player 2's shots are kept from kicking player 1's camera, which left player 2's view still. The kick and the shake the game asks for are now applied to player 2's camera.
- **Weapon cross.** In split screen, player 2's weapon cross and inventory grid are both centred in their half, so one covered the other. The game keeps its own cross to the left of the items while the inventory is open, and marks the directions with the states `REGISTER`, `FOCUS` and `DECIDE`; player 2's copy does the same. Panels with `ResolutionAdjust` on apply the scale of their view twice, so it is off while the copy sits there.

The file also sets the defaults for the first run. Its fixes are applied to the script in memory; the mod's files are never changed.

## 9. Saving

Scripts read and write files in memory. When a `.json` file changes, the core offers it to the payload, one per frame. The payload writes a temporary file, keeps the previous version as `.bak` and renames the new one into place. A damaged file is replaced by its backup on the next start.

## 10. When something goes wrong

The core writes its log to the shared memory. The payload copies it to `re2lua.txt` and turns some lines into console notifications: the ones a script starts with `@`, and the mod's own news about player 2. Turning off **Debug messages** in the co-op menu leaves only the ones that report a problem or ask for something (`@!`).

The core installs handlers for fatal signals. On a crash they record the registers, part of the stack and which method, hook and stage were active, then wait briefly so the payload can copy it to the log. Addresses are printed relative to the executable or the core, so they can be looked up.

## Cost

Measured on a PS5 Pro in split screen, with a save loaded: about 0.7 to 2.8 ms per frame on average, 60 fps, and 15 to 22 MB of Lua heap. Isolated frames have reached 31 ms.
