# Kova 2.0.1: make games without code

**New in 2.0.1:** right-click a KovaLink wire anywhere on its line to delete it. White wires can now be pulled off their arrow too.

The rest came with Kova 2.0:

Kova Dev now has **KovaLink**. You put nodes on the screen, link them with wires, and press F5 to play.

![KovaLink](docs/images/link.png)

- **About 50 nodes:** events, things that move and bump into each other, drawing, sounds, scores, timers and more.
- **Quick to use:** drag a wire to an empty spot, and a menu shows only the nodes that fit there.
- **Pictures:** paint your own in the new **Art** page.
- **Mistakes** turn a node red and say what is wrong. If the game crashes, the node that did it turns red too.
- **Star Catcher** is an example to look at and change.
- **It becomes real Lua.** You can read it with the **Lua** button, and games go on cartridges and the website like any other.

To start, open Kova Dev, choose **New game**, then **An empty game, in KovaLink**. The [guide](docs/KOVALINK.md) explains everything and
helps you make a first game.

Don't have Kova Dev yet? Hold Ctrl+T to leave Kova, then run:

```
wget https://raw.githubusercontent.com/Weaponized-Toaster/Kova/main/Installer.lua
Installer dev
```

Only play games? Nothing changes for you.

All earlier changes are in [changelog.md](changelog.md).
