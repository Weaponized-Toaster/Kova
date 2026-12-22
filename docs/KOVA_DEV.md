# Kova Dev

Kova Dev is Kova with a workshop for making games. You make the game on the computer's own screen and play it on the monitor.
Write it in Lua, or use [KovaLink](KOVALINK.md) to make it without code.

![The editor](images/dev.png)

## Install

On an Advanced Computer, run:

```
wget https://raw.githubusercontent.com/Weaponized-Toaster/Kova/main/Installer.lua
Installer dev
```

If the computer already runs Kova, hold Ctrl+T first to leave it. Your settings are kept. `Installer` without `dev` goes back to
plain Kova; your games stay in `/kova_games`.

## Make a game

1. Open the computer and choose **New game**. Start empty (nothing at all in it), in Lua or in [KovaLink](KOVALINK.md), with a template, or with a copy of Snake, Tunnel Runner or the cartridge in the drive.
2. Write code. Kova saves by itself, and shows the first mistake in red at the bottom. Click it to go to its line.
3. Press **F5** to play. The game runs on the monitor, and at half size in the computer's window so you can test without closing it.
   Press Esc to look at the monitor, and use the Keyboard block to play there. F5 stops the game.
4. If the game crashes, the editor opens the line that did it.
5. **Disk** writes the game to a floppy. It keeps the saves if the floppy already had this game.

It works without a monitor or disk drive too.

[Making games](MAKING_GAMES.md) lists what a game can do. While typing, the bottom line shows how to use the function you are in.

| Keys | |
|---|---|
| F5 | Play or stop |
| Tab | Finish a word (`g.printC` becomes `g.printCentre`), or indent |
| Ctrl+Z, Ctrl+Y | Undo, redo |
| Ctrl+C, Ctrl+X, Ctrl+V | Copy, cut, paste. Without a selection, copy and cut take the whole line |
| Ctrl+D | Copy the line down |
| Ctrl+F | Find; Enter goes to the next one |
| Ctrl+O | The game's files |
| Shift with the arrows, or drag | Select |

## Files

Click the file's name to see all the game's files. The `...` next to one renames or deletes it.

**To use files from your real computer, drop them onto the computer's window** while a game is open. That is the way to add pictures,
and long code: Minecraft's paste stops at the first line, and at 512 characters.

## Share a game

1. Choose **Disk**, then **Make a file to share**. The whole game goes into one file, such as `My Game.kova`.
2. Drop that file on the [Share yours](https://weaponized-toaster.github.io/Kova/share.html) page. Nothing else is needed: not the
   computer, not your world, and not your saved scores.

Minecraft can't hand files to your real computer, so you have to fetch it: it is in your world's folder, in
`computercraft/computer/(computer's ID)`. On a server, ask its owner.

You can also send the file to a friend. Dropped onto the Kova Dev window, it becomes one of their games.
