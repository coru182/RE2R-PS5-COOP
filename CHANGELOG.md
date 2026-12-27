# Changelog

Numbers match the version `re2lua.elf` shows when it starts.

## 14

First public version.

- Fixed player 2 picking up the same item repeatedly: skipping a method that returns `bool` now answers `true`, as on PC. Not yet confirmed on console.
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
