# Kova

A cartridge game console for [CC: Tweaked](https://tweaked.cc). Games live on floppy disks and play on a wall of monitors,
with real held-down buttons.

**[Find and share games on the website](https://weaponized-toaster.github.io/Kova/)**

| ![Home screen](docs/images/home.png) | ![Tunnel Runner](docs/images/tunnel.png) |
|---|---|

## Install

On an **Advanced Computer** in your world, run these two commands:

```
wget https://raw.githubusercontent.com/Weaponized-Toaster/Kova/main/Installer.lua
Installer
```

The installer downloads Kova, puts everything in place and deletes itself. Then type `reboot`.
If the computer already had a `startup` file, it is kept as `old_startup.lua`.

**Want to make games too?** Run `Installer dev` instead of `Installer`. That adds [Kova Dev](docs/KOVA_DEV.md): write games in Lua, or make them without code in [KovaLink](docs/KOVALINK.md).

**Updates:** when Kova starts and there is a newer version, it asks on the monitor whether to update. Settings and cartridges are kept.
Versions before 1.7 cannot do this yet: hold Ctrl+T to leave Kova and run the same two commands.

See [what's new](latest.md) or [every change so far](changelog.md).

## Build

- An Advanced Computer and a disk drive.
- A screen: Advanced Monitors **4 wide and 3 tall**, or a [GPU wall](docs/TOMS_PERIPHERALS.md) of at least 5 by 4 for a sharper picture.
- Something to play with (below).
- A speaker, if you want sound.

Parts can touch the computer or be connected with wired modems.

### Controllers

- **Keyboard block:** the best way to play. Right-click it and type; your view stays on the monitor. Needs one of the mods below.
- **Pocket computer:** a wireless gamepad, without mods. Needs a wireless modem on both. Put it in the disk drive to set it up.
- **Floor mat:** pressure plates connected with redstone, without mods. Set it up in Settings.
- The computer's own keyboard also works, but its window covers your view.

### Mods (optional)

An installer inside the game cannot add mods. Download these and put them in your `mods` folder yourself. Both are for
**Minecraft 26.3 with Fabric** and CC: Tweaked 1.122.

- [Kova Keyboard](https://github.com/Weaponized-Toaster/Kova/raw/main/addon/build/kova-keyboard-1.0.0.jar): just the keyboard block. [More](docs/KEYBOARD.md)
- [Tom's Peripherals, unofficial 26.3 port](https://github.com/Weaponized-Toaster/Kova/raw/main/toms-peripherals/build/toms_peripherals_fabric-26.3-1.3.1-kova.jar):
  the GPU, its monitors and another keyboard. [More](docs/TOMS_PERIPHERALS.md)

## Play

Put in a blank floppy and choose a game: one of Kova's own, or **Install New Game** to type the ID of one from the
[website](https://weaponized-toaster.github.io/Kova/). The floppy is then a cartridge, and keeps its own saves.
**Delete Game** makes it blank again.

Games run locked in, away from your files, the internet and other devices. Kova also checks each one and warns you about
anything suspicious. Playing it anyway is up to you.

| Button | Keys |
|---|---|
| Move | WASD or arrows |
| OK | Space or Z |
| Back | X or Backspace |
| Pause | Enter or P |

- **Snake**
- **Tunnel Runner:** 3D, on both kinds of screen.

Want to make your own? Use [Kova Dev](docs/KOVA_DEV.md), and see [Making games](docs/MAKING_GAMES.md) for what a game can do.

## Running the website

GitHub Pages serves `docs/`. The header and footer are the same in every `.html` file there, so change them in all of them.
After changing the website, run `python tools/manifest.py` before pushing, so that browsers don't mix old and new files.
A game shared there arrives as an issue, which `.github/workflows/games.yml` checks.
Games with sensitive words are blocked and their issue is closed.
The words are in `docs/words.js`. Pictures can't be checked, so the comment on the issue lists them.
**To publish a game, add the `approved` label.** To remove a game, delete `games/<id>.json` and its line in `games/index.json`.

## Credits

Kova is under the [MIT license](LICENSE). `toms-peripherals/` is a port of
[Tom's Peripherals](https://github.com/tom5454/Toms-Peripherals) by tom5454, also under the [MIT license](toms-peripherals/LICENSE).
Please report problems with the port here, not to tom5454.
