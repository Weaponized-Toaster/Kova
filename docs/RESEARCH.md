# CC: Tweaked research for Kova

Target: CC:T 1.122.0, Minecraft 26.3, Fabric. Facts come from the mod jar, this world's
config and save, or tweaked.cc, as marked.

## The hardware in the world (save file)

- Advanced Computer, ID 0, terminal 51x19 characters
- Disk drive directly next to it, empty
- Advanced monitor directly on the other side, 4 wide x 3 tall
- No speaker, no modem

## Graphics

- There is no pixel mode in the `term` API. Everything is a character grid.
- Characters 128-159 are 2x3 block patterns, so each character can act as 6 pixels,
  but only 2 colours fit in one character cell.
- 16 colours at once. Each can be redefined to any RGB with `setPaletteColour`.
- Pixel sizes:

| Screen | Characters | Pixels |
|---|---|---|
| Computer | 51x19 | 102x57 |
| Monitor, text scale 0.5 | 79x38 | 158x114 |

Monitor size uses the mod's own formula: `round((blocks - 0.3125) / (scale * 6/64))` wide,
`9/64` for height.

## Speed (measured in the mod's own engine, outside Minecraft)

- Timers round up to 0.05 s, so **20 fps is the ceiling**.
- Converting and drawing a full 158x114 frame: about 1.4-1.9 ms. Loop reached 19.8 fps.
- Filling all 18,012 pixels one by one in Lua: about 5.5 ms, so avoid full clears where possible.
- Not measured: Minecraft's own cost of sending the monitor to the client.

## Input

- `key` (with an `is_held` repeat flag) and `key_up` give proper held-button controls,
  **but only while the computer's screen is open**, and that window covers the view.
- `monitor_touch` fires on right-clicking an advanced monitor. **Holding right-click repeats it every
  4 ticks (5 times a second)**, each time with the crosshair's current position (from the game's and
  mod's code, not yet tried in the world). There is no release event, so a release has to be
  inferred from the touches stopping. Not while sneaking, and only within reach (4.5 blocks).
- `mouse_click`, `mouse_drag`, `mouse_up` work on the advanced computer's own screen.
- `sleep` throws away events that arrive while sleeping, so the game loop must use timers.

## Sound

- Needs a speaker block, which the world does not have yet.
- `playNote`: 8 notes per tick, 16 instruments, pitch 0-24. Good for chiptune effects.
- `playAudio`: 48 kHz 8-bit samples, up to 128x1024 per call.

## Storage and limits (this world's config, mod bytecode)

- Computer: 1,000,000 bytes. Floppy disk: 125,000 bytes. A floppy makes a good cartridge.
- Inserting a disk fires `disk`; it mounts at `disk`, `disk2` and so on.
- Event queue: 256 events, extra ones are dropped.
- "Too long without yielding" after 7 seconds.
- `/startup.lua` runs at boot. A `startup` on an inserted disk **replaces** it by default
  (`shell.allow_disk_startup`), so cartridges must not contain one.

## Testing

The mod's Lua engine and CraftOS boot outside Minecraft with a simulated monitor, so Kova can
be tested without touching the world.
