# Kova Keyboard addon

One block for CC: Tweaked 1.122 on Minecraft 26.3 (Fabric). Source in `addon/`.

Right-click it to type. Your view stays still, nothing covers the screen, and:

- **Hold Alt** to look around
- **Esc** to let go
- F1-F12 still go to Minecraft

It also lets go if you walk away, open a menu, or switch windows. One player at a time.

## Connecting

Touching the computer, or anywhere along networking cable with a wired modem.
To put a wired modem on the keyboard, **sneak and right-click** any part of it: the modem goes underneath, so the
space below must be empty or hold networking cable. Then right-click the modem to connect it; it needs cable in its block.

Kova uses every keyboard it finds; there is nothing to set up.

Recipe: three stone buttons above stone, redstone, stone.

## For other programs

Peripheral type `keyboard`, method `isInUse()`. Key codes match the `keys` API.

| Event | Arguments |
|---|---|
| `keyboard_key` | name, key, is_held |
| `keyboard_key_up` | name, key |
| `keyboard_char` | name, character |

## Working on it

- `python addon/build.py` builds the jar (plain javac, no Gradle).
- `python addon/test/run.py` tests it in real Minecraft on a copy of the world. Leave its window focused.
- `python tools/deploy.py` installs it and Kova.
