<p align="center">
  <img src="docs/images/banner.jpg" alt="RE2R PS5 Co-op: two players, one couch, split screen">
</p>

<p align="center">
  <b>Local split-screen co-op for the Resident Evil 2 remake, running natively on PS5.</b><br>
  One console, two controllers, no PC in the middle.
</p>

<p align="center">
  <a href="LICENSE"><img alt="License: GPL-3.0" src="https://img.shields.io/badge/license-GPL--3.0-b3262b"></a>
  <img alt="Platform: PS5" src="https://img.shields.io/badge/platform-PS5-2b2d33">
  <img alt="Firmware tested: 14.23" src="https://img.shields.io/badge/firmware%20tested-14.23-2b2d33">
  <img alt="Status: experimental" src="https://img.shields.io/badge/status-experimental-c98a1b">
</p>

<p align="center">
  <a href="#getting-started">Getting started</a> ·
  <a href="#controls">Controls</a> ·
  <a href="docs/how-it-works.md">How it works</a> ·
  <a href="docs/building.md">Building</a> ·
  <a href="README.es.md">Español</a>
</p>

---

Remember when "do you want to play?" meant handing over the second controller? This project brings that back to Raccoon City. Player 1 plays the campaign as usual, player 2 joins as HUNK, or another character picked in the menu, with their own camera, weapons and inventory, and the screen splits in two.

<p align="center">
  <img src="docs/images/split-screen.webp" width="880" alt="Split-screen gameplay captured on PS5: Leon on the left, HUNK on the right">
  <br><sub>Captured on a PS5 Pro. Brightness raised for readability.</sub>
</p>

## What this is

The co-op gameplay comes from [**Local Couch Co-op**](https://www.nexusmods.com/residentevil22019/mods/2938) by **Shopcreeper01**, a PC mod written in Lua for [REFramework](https://github.com/praydog/REFramework). REFramework does not exist on PS5.

This repository is the missing piece: a **from-scratch runtime for PS5** that loads into the running game, embeds Lua, and provides the parts of the REFramework scripting API that the mod uses.

> [!IMPORTANT]
> The mod is **not included** here and this project is not affiliated with its author. Download it from its [official page](https://www.nexusmods.com/residentevil22019/mods/2938) and respect its permissions. No game files are included either.

## Features

- **Real split screen**, with an independent camera per player, at 60 fps in the sessions measured so far
- **Second controller** as a full player: move, aim, shoot, reload, switch weapons, use the inventory
- **Adaptive triggers handled per player**, so player 2 fires with their own trigger
- **Door and item icons for each player**, on their own half of the screen
- **In-game co-op menu** drawn with the game's own GUI, with PlayStation button names
- **Settings and player 2's inventory** written to the console, with a backup of every file
- **Memory only:** no game file is modified; closing the game removes everything
- **Crash report:** if the game goes down, the log says where

<table>
  <tr>
    <td><img src="docs/images/menu-play.jpg" alt="Co-op menu, Play tab"></td>
    <td><img src="docs/images/menu-player2.jpg" alt="Co-op menu, Player 2 tab"></td>
  </tr>
  <tr>
    <td colspan="2"><img src="docs/images/player2-inventory.jpg" alt="Player 2 browsing their inventory while player 1 keeps playing"></td>
  </tr>
</table>

## Status

Experimental. It is playable, but expect rough edges, and **use a save you can afford to lose**.

| Area | State |
|---|---|
| Spawning player 2, split screen, cameras | Works on console |
| Moving, aiming, shooting, reloading | Works on console |
| Playing as HUNK or Claire | Works on console |
| Player 2 as any other character | All the characters in the menu were tried on console and seem to work. Less tested than HUNK and Claire |
| Player 2 pushing or bursting doors open | Works on console since version 18 |
| Door and item icons for player 2 | Work on console since version 20, with the game's own look and animations |
| Player 2's camera near walls | Works on console since version 17 |
| Co-op menu and on-screen messages | Works on console |
| Item pick-ups by player 2 | Works on console. Items behind closed doors and walls are out of reach since version 16 |
| Player 2's grenade launcher | Works on console since version 15 |
| Player 2's flamethrower and both rocket launchers | Work on console |
| Player 2's recoil | Confirmed on console: same camera kick and shake as player 1 since version 24 |
| Player 2's DualSense | Works on console since version 25: adaptive triggers for player 2's weapon and ammo, their own vibration, and the light bar with their health. The controller's speaker is not handled |
| Weapon cross next to player 2's inventory | Works on console since version 27: left of the items, like player 1's |
| Player 2's inventory after saving and reloading | Works on console: items and ammo are kept, also after closing and reopening the game |
| Top/bottom split, Shared Screen | Untested |
| AI Companion, Biohazard Babysitting | Untested |
| Fixed Camera, Dual Monitor, generic USB pads | Not supported (they need extra PC mods or plugins) |
| Long sessions, bosses, cutscenes | Lightly tested |

## Requirements

| | |
|---|---|
| **Console** | A PS5 that can already run ELF payloads. Tested on a PS5 Pro with firmware 14.23. Also reported working on firmware 14.40 |
| **Game** | Resident Evil 2, PS5 version, `PPSA04288`, in one of the two supported builds (see below) |
| **Mod** | [Local Couch Co-op](https://www.nexusmods.com/residentevil22019/mods/2938) **1.6.1** |
| **Controllers** | Two, each signed in to a different user (a guest is fine) |

The runtime uses fixed addresses, so it only works with known builds of the game. They are told apart by the number of types in their type database:

| Build | State |
|---|---|
| **80165 types** | Works on console. Every result under [Status](#status) comes from this one |
| **80240 types** (version 01.000.003) | Works on console since release 0.9.2. Confirmed in a short session on firmware 14.40: player 2 joined, shot, reloaded and opened doors without errors ([issue 1](../../issues/1)) |

It checks the build before writing anything, and on any other it exits without touching the game.

## Getting started

1. **Get the payload.** Take `re2lua.elf` from [Releases](../../releases), or [build it](docs/building.md).
2. **Copy the mod.** From the mod's download, copy these two files to `/data/re2core/mod/` on the console:
   - `reframework/autorun/re2coop_check.lua`
   - `reframework/autorun/re2coop_main.lua`
3. **Open the game** with both controllers on, and stay in the main menu.
4. **Send `re2lua.elf`** to your ELF loader (usually port 9021):
   ```sh
   nc -w 3 <console-ip> 9021 < re2lua.elf
   ```
5. **Wait for "Mod ready"** and load a save.
6. **Player 2 joins** by holding the **touchpad** and pressing **Options**.

Repeat steps 3 to 6 each time you start the game.

## Controls

The rest of player 2's controls are the game's own.

| Action | Who | Buttons |
|---|---|---|
| Join / leave | Player 2 | Hold **touchpad**, press **Options** |
| Co-op menu | Either | Hold **L3 + R3** for one second |
| Change tab / close the menu | Either | **L1 / R1** / **Circle** |
| Player 2 menu | Player 2 | **Options** |
| Inventory | Player 2 | **Triangle** |
| Bring player 2 next to player 1 | Player 2 | Tap **L3 + R3** |

Games never receive the Create button, so the touchpad takes the place of *Back* in the original mod.

## Settings

Most options are in the co-op menu. They are stored in `/data/re2core/datos/re2coop_hunk_config.json`, created on first use, which you can also edit with the game closed:

| Key | Values |
|---|---|
| `p2_model` | `"hunk"`, `"leon"`, `"claire"`, `"ada"`, and others |
| `split_layout` | `1` side by side, `2` top and bottom |
| `inv_inf` | `true` for infinite ammo with player 2's own inventory |
| `ps5_debug` | From release 0.9.3 on. `false` turns off the console notifications that tell what the mod is doing. In the menu: **Screen > Debug messages**. Problems are always shown |

## Troubleshooting

Every run writes a log to `/data/re2core/re2lua.txt`. Start there.

| Message | What to do |
|---|---|
| *supported version of RE2 not found* | Release 0.9 and earlier. The game is not running, or it is a different build |
| *RE2 is not open* | Open the game, wait for the main menu and send the payload again |
| *this version of RE2 is not supported* | The installed build is not one of the [supported ones](#requirements) |
| *the open game (...) is not the supported RE2* | Another game is open, or it is an RE2 release with a different ID |
| *this needs version 1.6.1 of the co-op mod* | Download that version from the mod's page and copy its two files again |
| *mod missing from /data/re2core/mod* | Copy the two `.lua` files from step 2 |
| *the mod's script is not the original one* | The file was edited or damaged. Copy the original again |
| *the core is already loaded* | Close the game, open it again and resend the payload |
| *Second controller missing* | Turn it on and sign in with another user |
| *HUNK could not be created here* | Move to a more open room and try again |
| *the game crashed* | Open an issue and attach the log |

## Repository layout

| Path | Contents |
|---|---|
| `core/` | Type database reader and the REFramework-compatible Lua API |
| `ingame/` | Code that runs inside the game: calls, hooks, drawing, C runtime |
| `payload/` | PS5 programs: the loader and two diagnostic tools |
| `host/` | Runs a Lua mod against the type database on a PC |
| `tests/` | Test suite and simulated game |
| `third_party/lua/` | Lua 5.4.7 |

## Credits

- **glvckoma**, for the addresses of the build with 80240 types and the packed hooks, and **JhoanMancilla**, for checking them on a second console
- **Shopcreeper01**, author of [Local Couch Co-op](https://www.nexusmods.com/residentevil22019/mods/2938), the mod this runtime was written to run
- **praydog** and contributors, for [REFramework](https://github.com/praydog/REFramework), whose API and data structures this follows
- **John Törnblom** and contributors, for [ps5-payload-sdk](https://github.com/ps5-payload-dev/sdk)
- **Lua.org, PUC-Rio**, for [Lua](https://www.lua.org/)

## License

[GPL-3.0](LICENSE). Third-party components keep their own licenses, listed in [THIRD_PARTY.md](THIRD_PARTY.md).

Unofficial fan project, not affiliated with or endorsed by Capcom or Sony Interactive Entertainment. Resident Evil is a trademark of Capcom. Screenshots belong to their respective owners. Use at your own risk.
