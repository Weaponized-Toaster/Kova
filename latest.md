# Kova 1.8: make your own games

There is now a second version of Kova, for making games: **Kova Dev**. To get it, hold Ctrl+T to leave Kova, then run:

```
wget https://raw.githubusercontent.com/Weaponized-Toaster/Kova/main/Installer.lua
Installer dev
```

You write a game on the computer's own screen and play it on the monitor.

- **Code editor:** Lua is coloured in, mistakes show up in red while you type, and it saves by itself.
- **F5 plays your game** on the monitor, and in a small view on the computer. If it crashes, the editor opens the line that did it.
- **Start from something:** an empty game, or a copy of Snake, Tunnel Runner or the cartridge in the drive.
- **Hints:** start typing `g.` or `k.` and the bottom line shows what you can use. Tab finishes the word.
- **Your own files:** drop pictures and code from your real computer onto the window.
- **Make a cartridge:** write the game to a floppy and play it on any Kova.

[How to use Kova Dev](docs/KOVA_DEV.md)

Only want to play? Nothing changes for you, and `Installer` still installs plain Kova. A visual way to make games, without writing
code, is being worked on.

All earlier changes are in [changelog.md](changelog.md).
