# Kova 2.7: games of several files

KovaLink games can now be split over several files, with the new node **Run a file** (under Flow).

- Make a file such as `setup.link`: click the file's name at the top, then *New file*. Then choose it in *Run a file*.
- Its *When it starts* runs right away, and its other events join the game from then on.
- Files share their things, variables, lists, pictures, models and blocks.
- It can run `.lua` files too.
- There is no `shell` in a game, as games are locked in for safety. A Lua node that tries it now says so before you play.

**An empty game, in Lua** is now really empty as well. The old start is a template: **A player to move, in Lua**.

## Kova 2.6.1: empty means empty

**An empty game, in KovaLink** now starts with nothing in it: no nodes and no pictures.

The little creature you can walk around is still there, as a template: choose **A player to move, in KovaLink** under **New game**.
Games you already made stay as they are.

## Kova 2.6: 3D in KovaLink

If Kova Dev's computer has **Tom's GPU** and a wall of its monitors, KovaLink can now make **3D games**.

- **3D models**, on the Art page. Build them a layer at a time, like pictures seen from above. While you build, the model turns on
  the GPU screen, so you can see it from every side.
- A new **3D** group of nodes: *Make a 3D thing*, *Draw all 3D things*, *3D camera*, *Draw a 3D box* and *Draw a triangle*.
- **3D things are things.** Move them, turn them, remove them and check if they touch, with the nodes you already know. They also
  have `z` (how far away) and `turn`.
- *Fill the screen* colours the sky, and 2D drawing goes on top, so a score stays in front.

The 3D group only shows when a GPU is there. Games with 3D need a GPU to play: on an Advanced Monitor, Kova says so instead of
starting them, and the website marks them too.

## Kova 2.5: map, find, and no more typos

KovaLink is easier to find your way around:

- **M** shows a **map** of the whole game, smaller, with the part on your screen lit. Click a place or a node to go there.
- **Ctrl+F** finds words in your nodes, in their titles and in what you filled in, such as `playeridle1`. Enter goes to the next one.
- In **Set its**, when *what* is `picture` or `kind`, you now choose *to* from a list instead of typing it. A picture name that
  doesn't exist shows up as a mistake, and renaming a picture renames it in Set its too.

## Kova 2.4: repeats wait for Wait

In KovaLink, **Repeat** and **Repeat until** now wait for a **Wait** in their steps. While one is still waiting, they don't go round
again, and the arrow in their title doesn't go on yet. So *Repeat 10 times: move right 1, wait 0.1 seconds* moves smoothly for one
second, then goes on.

Without a Wait inside, *Repeat* still does all its rounds at once, in one frame.

## Kova 2.3: the camera, flipping, and two events

New in KovaLink:

- **Move the camera** shows another part of the world, so a game can be bigger than the screen. Move it some pixels up, down, left or
  right. Text stays put, so a score stays in its corner. For a smooth pan, move it a little at a time.
- **Flip** mirrors a thing's picture left to right, or upside down. Handy for a player who turns around.
- **When a thing is made** and **When a thing is removed**: events for every thing of a kind, such as giving each new enemy its
  speed, or playing a sound when one is gone.

## Kova 2.2: lists, and which side

Two new things in KovaLink:

- **Lists**, a new group of nodes. A list keeps many values in order, such as the places of a snake's tail or a row of high scores.
  Make a list, add to it at the start or the end, change, find or remove an item, get its length, and go through every item.
  Item -1 is the last one.
- **Are they touching?** now also says **which side** of the thing touches the other one: up, down, left or right. To make a player fall,
  move it down every frame, unless it touches the ground with its **down** side.

Things that only share an edge now count as touching, so a player standing exactly on a floor touches it.

Also new since 2.0: **Repeat until**, which repeats every frame until a white wire sets off its **until** arrow, and right-clicking a wire
deletes it.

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
