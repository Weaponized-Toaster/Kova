# Kova 2.1: Repeat until

KovaLink has a new node in **Flow**: **Repeat until**.

It repeats the steps on its **each** arrow, once every frame, until a white wire sets off its **until** arrow. That can be an event, such as
*When pressed* or *When things touch*, or an *If* among its own steps. Then it goes on with the arrow in its title. The rest of the game
keeps running meanwhile.

## New to KovaLink?

KovaLink came with Kova 2.0. It makes games without code: you put nodes on the screen, link them with wires, and press F5 to play.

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
