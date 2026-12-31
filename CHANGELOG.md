# Changelog

Numbers are the builds that `re2lua.elf` shows when it starts.

## 28

Will be released as 0.9.3. Not yet confirmed on console.

- On-screen messages show the published version (`re2lua 0.9.3: ...`). They used to show only the build number, and just in the first message. The first message, the log and the co-op menu show both.
- New option in the co-op menu, **Screen > Debug messages**: turns off the notices that tell what the mod is doing. Problems, and what to do about them, are always shown. The log is the same either way.
- The first time player 2's inventory opened, sample contents of the command list flashed over the items. They are not drawn any more.
- Walking into a door that needs its lever ran the door's opening effects on every frame of the push. They run once per push now.

## 27

Released as 0.9.2. Confirmed on console with the 80165 build, and in a short session with the 80240 build.

- The first time player 2's inventory opened, the weapon cross came up lower and moved to its place a second later. It is there from the first frame now.
- The first time the cross showed, sample contents of its layout (a knife and grenades) flashed for an instant. They are not drawn any more.

## 26

Confirmed on console.

- Player 2's inventory: the weapon cross covered the items while assigning a weapon to the d-pad. In split screen it now sits to the left of them and stays there while the inventory is open, the way the game does for player 1. The d-pad and the weapon's current direction light up while choosing.
- On a shared screen it shows in the same place, only while choosing.

## 25

Player 2's DualSense does what player 1's does. Confirmed on console.

- Adaptive triggers: the game's own code for the weapon in hand now runs for player 2 too, on player 2's controller and with the rounds in player 2's weapon. It used to be skipped.
- Vibration: what the mod keeps away from player 1's controller (player 2's shots, reloads, hits and falls) now plays on player 2's.
- Fine vibration: the game sends one signal to every controller. While only one player causes it, only that player feels it.
- Light bar: shows player 2's health instead of player 1's.

## 24

- Player 2's shots kick and shake their own view the way player 1's do, with the values of each weapon. Until now the view did not move at all. Confirmed on console.

## 23

Test release 0.9.2-beta.

- One `re2lua.elf` for two builds of the game: 80165 types, and 80240 types (version 01.000.003). It picks the addresses after recognising the build. `re2hook` and `re2dump` do the same. Addresses contributed by glvckoma in issue 1.
- Hooks take about half the free code space, since the newer build has less of it.
- Confirmed on console with the 80165 build. The 80240 build was confirmed later, with version 27.
- Tested on console: player 2's flamethrower and both rocket launchers, and all the characters in the menu.

## 22

Released as 0.9.1. Confirmed on console.

- Clearer messages when it cannot start: the game is closed, a different game is open, the build of RE2 is not supported, or the co-op mod is not version 1.6.1. All of them leave the game untouched.
- Warns when the mod's script was edited and a fix cannot be applied.

## 21

Released as 0.9. Player 2's items and ammo confirmed on console after saving, closing the game and loading.

- Player 1 no longer sees the icons of doors and items that only player 2 is next to. Not yet confirmed on console.

## 20

- Player 2's icons look and behave like player 1's: they appear only up close, sit on the door handle and use the game's own animations to appear, switch from marker to button and fade out. Confirmed on console.

## 19

- Player 2's icons are placed correctly and stay round in split screen. Icons behind walls and on open doors are hidden.
- A door pushed by player 2 opens all the way instead of stopping half open.

## 18

- Player 2 can push doors open, and burst through them when running. Confirmed on console.
- Player 2 gets icons on doors and items.
- `via.mat4` values can be multiplied and indexed from Lua, as in REFramework.
- Script fixes are applied in a single buffer, which lowers the memory needed at start-up from 57 to 32 MB.

## 17

- Player 2's camera no longer goes through walls. Confirmed on console.

## 16

- Player 2 can no longer pick up items through closed doors or walls. Confirmed on console with a locked door.

## 15

- Player 2's grenade launcher follows their own aim instead of player 1's camera. Confirmed on console. The rocket launcher and flamethrower get the same fix, confirmed later with version 23.

## 14

First public version.

- Fixed player 2 picking up the same item repeatedly: skipping a method that returns `bool` now answers `true`, as on PC. One item is now picked up once on console.
- Menu text is aligned with its rows and buttons.

## 13

- Correct drawing order, measured text widths, smoother lines and PlayStation button names.

## 10 to 12

- Mod menus and messages drawn with the game's own GUI, on a full or split screen.

## 9

- Settings and player 2's inventory are saved to the console, with backups.
- The payload stays with the game until it closes.

## 8

- Player 2 can shoot: adaptive triggers are handled per player.

## 7

- Game methods are called through the engine's own wrappers, which fixed a crash when creating the second camera.

## 6

- Split screen.

## 5

- First version to spawn player 2 with a second controller.
