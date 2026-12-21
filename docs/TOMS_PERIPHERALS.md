# Tom's Peripherals on Minecraft 26.3

`toms-peripherals/` is an unofficial port of [Tom's Peripherals](https://github.com/tom5454/Toms-Peripherals) 1.3.1
by tom5454 (MIT, see `toms-peripherals/LICENSE`), from 1.21.1 Fabric to 26.3 Fabric.
Sources: branch `main` at `52c5a0a` and branch `api` at `97dd091`.
Lua functions and block names are unchanged, so the
[wiki](https://github.com/tom5454/Toms-Peripherals/wiki) and [examples](https://github.com/tom5454/Toms-Peripherals/tree/api/examples) apply.

## Kova on a GPU screen
Build a wall of Tom's monitors at least **5 wide by 4 tall**, up to 16 by 16. Put the GPU beside the **bottom-left**
monitor (seen from the front), touching the computer or on a wired modem. Kova finds it within a second, and uses it
instead of an Advanced Monitor when there are both. Without one, Kova plays on a 4x3 Advanced Monitor as before.

The menus are clickable. Small text is in capitals.

## Using the GPU from your own programs
Build a wall of Tom's monitors. Put the GPU beside the **bottom-left** monitor, touching the computer or on a wired modem.

    local gpu = peripheral.find("tm_gpu")
    gpu.refreshSize()   -- after changing the monitors
    gpu.setSize(64)     -- pixels per monitor block, 16 to 64
    gpu.fill(0x101830)
    gpu.drawText(4, 4, "HELLO", 0xFFFFFF)
    gpu.sync()          -- show it

`gpu.createWindow3D(x, y, width, height)` gives a 3D view; `toms-peripherals/test/test.lua` has a small spinning cube.

## Changes from the original
- Settings are in `config/toms_peripherals.properties`, so no config library is needed.
- The Jade tooltips and the NeoForge version are left out.
- Keys held on the keyboard are released when you walk away or switch windows. The original could leave them stuck.

## Building and testing
- `python toms-peripherals/build.py`, then `python tools/deploy.py`.
- `python toms-peripherals/test/run.py` plays through the blocks in the real game on a copy of the world. Keep its window focused.
