# Changelog

Numbers match the version `re2lua.elf` shows when it starts.

## 16

- Player 2 can no longer pick up items through closed doors or walls. Confirmed on console with a locked door.

## 15

- Player 2's grenade launcher follows their own aim instead of player 1's camera. Confirmed on console. The rocket launcher and flamethrower get the same fix, not yet tested on console.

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
