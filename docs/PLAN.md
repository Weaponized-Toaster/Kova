# Kova design

Decisions: games play on the monitor (an Advanced Monitor, or Tom's monitors through a GPU), cartridges only, Snake first, one small addon.

- **Main controller**: the Keyboard block from our own addon (see KEYBOARD.md) or from our port of Tom's Peripherals (see TOMS_PERIPHERALS.md).
- **Fallbacks**: pocket computer gamepad, pressure-plate floor mat, and the computer's own keyboard.
- **Menus** also work by right-clicking the monitor.
- **Cartridges** are floppies. The console writes Snake onto a blank one. Saves live on the cartridge.
- **Cartridge code is sandboxed**: it gets the `k` API and plain Lua, not files or peripherals.

| File | Job |
|---|---|
| `src/startup.lua` | Starts Kova at boot, and looks for a newer version |
| `src/kova/version.txt` | The version. Raise it to offer an update to everyone, and describe the update in `changelog.md` and `latest.md` |
| `src/kova/main.lua` | Main loop, home screen, settings, pause and crash screens |
| `src/kova/gfx.lua`, `font.lua` | 158x114 pixel graphics |
| `src/kova/gpu.lua` | Shows the same picture on a GPU screen, and gives cartridges `k.gpu` |
| `src/kova/input.lua`, `keymap.lua` | All controllers |
| `src/kova/sound.lua` | Note-based sound and music |
| `src/kova/cart.lua` | Reads, writes and loads disks |
| `src/kova/verify.lua`, `docs/kova.js` | The verifier, in Kova and on the website |
| `src/kova/store.lua` | Downloads games by ID from `games/` |
| `docs/words.js` | The sensitive words that shared games cannot have |
| `tools/robot.mjs` | Checks and publishes shared games, on GitHub |
| `dev/main.lua`, `ui.lua` | Kova Dev, installed as `/kova/dev`. Kova's main loop gives it every event first |
| `dev/text.lua`, `hints.lua` | Its text editor, and what it knows about `k` and `g` |
| `dev/link/` | KovaLink. `nodes.lua` lists every node and its Lua, `compile.lua` turns a `.link` file into Lua, `view.lua` is the screen |
| `src/kova/pad/main.lua` | Program installed on pocket computers |
| `src/kova/carts/` | Games the console can write to blank disks |
| `tools/test.py` | Tests on the real CC:T engine, outside Minecraft |
| `tests/ingame/run.py` | Plays Kova on both kinds of screen in real Minecraft, on a copy of the world. With `dev`, makes a game in Kova Dev |
| `Installer.lua` | Installs the published version on any computer, using `files.txt` and, for Kova Dev, `dev/files.txt` |
| `tools/manifest.py` | Writes both lists. Runs with every `tools/test.py`, so test before pushing |
| `tools/deploy.py` | Installs to computer 0 |
