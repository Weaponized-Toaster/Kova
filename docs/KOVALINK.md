# KovaLink

KovaLink makes games without writing code. You put **nodes** on the screen and link them with **wires**. It is part of
[Kova Dev](KOVA_DEV.md).

![KovaLink](images/link.png)

Choose **New game**, then one of these. Press **F5** to play it.

- **An empty game, in KovaLink** has nothing in it. Right-click to add your first node.
- **A player to move, in KovaLink** is a template: a little creature that you can already walk around.
- **An example, in KovaLink** is a whole game, Star Catcher, to look at and change.

## How it works

- **White wires say what happens next.** They begin at an orange event, such as *When it starts* or *Every frame*, and go from step to step.
- **Coloured wires carry a value** from one node to another, such as a number (green), a text (pink), yes or no (yellow) or a thing (cyan).
- **Blanks** are the dark blue parts. Click one to fill it in. A wire into the dot beside it replaces the blank.
- **Things** are what you see in the game: the player, enemies, coins. Each has a picture, a place and a **kind**, which is its name.
  In a blank for a thing, type a kind: it means the first thing of that kind.
- **Variables** remember something, such as a score. They all start at 0.
- A node with a **dark title** isn't linked to an event yet, so it does nothing.

| Mouse and keys | |
|---|---|
| Right-click on nothing, or Space | Add a node. Type to search |
| Drag from a dot or arrow | Make a wire. Let go on another one, or on nothing to add a node that fits |
| Click a dot, then another | Also makes a wire |
| Right-click a wire, anywhere on its line | Delete it |
| Drag a wire off the dot or arrow it goes into | Unplug it, or move it to another one |
| Drag a node | Move it |
| Right-click a node | Copy, unplug or delete it |
| Drag the background, wheel, arrows | Look around. Shift+wheel goes sideways, Home goes back to the top |
| M | A map of the whole game, smaller. The lit part is what's on the screen; click a place or a node to go there |
| Ctrl+F | Find words in node titles and in what is filled in, such as `playeridle1`. Enter goes to the next one |
| Shift+click, Shift+drag | Choose several nodes |
| Delete, Ctrl+D | Delete, copy |
| Ctrl+C, Ctrl+X, Ctrl+V | Copy, cut and paste, also into another game |
| Ctrl+Z, Ctrl+Y | Undo, redo |
| F5, F1 | Play or stop, help |

**Art** at the top has the game's pictures. Paint them there, up to 16x16 pixels.

## Try it: something to catch

Start with the template, **A player to move, in KovaLink**.

1. **Art**: make a new picture called `coin` and paint it.
2. Drag from the arrow on the right of *Make a thing* to nothing, and choose **Make a thing**. Set its kind to `coin`, its picture to `coin`,
   x to 20 and y to 20.
3. Right-click on nothing and add **When things touch**. Set *one* to `player` and *other* to `coin`.
4. Drag from its arrow and choose **Put at**. Set its *thing* to `coin`.
5. Drag from the *x* dot of *Put at* to nothing and choose **Random number**, from 0 to 150. Do the same for *y*, from 0 to 106.
6. Drag from the arrow of *Put at* and choose **Change**. It adds 1 to `score`.
7. Drag from the arrow of *Draw all things* and choose **Write**. Drag from its *text* dot, choose **Get**, and pick `score`.
8. Press F5.

## The nodes

The bottom line explains the node you have chosen.

- **Events:** when it starts, every frame, when drawing, when pressed (a button), when key pressed, every so often, when things touch, when tapped, when called, when a thing is made, when a thing is removed
- **Flow:** if, repeat, repeat until, for each thing, wait, call, run a file, start again, leave the game
- **Things:** make, remove, move, move with buttons, move towards, flip, put at, keep on screen, set its, change its, get its, the first, how many, are
  they touching, is it off screen, distance
- **Drawing:** fill the screen, draw all things, write, write in the middle, write small, draw a box, draw an outline, draw a picture, move the camera
- **Values:** maths, compare, and / or, not, is it held down, is the key down, random number, join text, round and more, pick, seconds played
- **Variables:** set, change, get, save (keeps it on the cartridge), get saved
- **Lists:** make a list, add to list, change item on list, remove item from list, for each item on list, item on list, length of list,
  find on list
- **Sound:** play a sound, play a note
- **Other:** note (only for you to read), Lua, Lua value
- **3D** (only with a GPU, see below): make a 3D thing, draw all 3D things, 3D camera, draw a 3D box, draw a triangle

Good to know:

- **Drawing nodes only work in *When drawing*.** Without that event, Kova draws all things on black by itself.
- A thing has `x`, `y`, `size`, `picture` and `kind`. *Set its* can also give it anything else, such as `health`.
- The dots that a step gives out, such as *thing* on *Make a thing*, only work further along the same white wire.
- *If*, *Repeat*, *Repeat until* and *For each thing* have more than one arrow. The one in the title goes on after they are done.
- If the steps of *Repeat* or *Repeat until* start a *Wait*, the next round waits until it is done, and so does the arrow in the
  title. That counts Waits started by other Waits, and repeats inside it too. Without a Wait, *Repeat* does all its rounds at once.
- *Repeat until* does its steps once every frame, so the rest of the game goes on meanwhile. It stops when a white wire sets off its
  **until** arrow. That wire can come from an event, such as *When pressed*, or from an *If* among its own steps. Starting it again while it
  is still going does nothing.
- **Move the camera** shows another part of the world, so it can be bigger than the screen. Things, pictures, boxes and outlines move
  with it; text and *Fill the screen* stay put, so a score stays in its corner. *Start again* puts the camera back. For a smooth pan,
  move it a little at a time, for example in *Repeat until*.
- **Flip** mirrors a thing's picture left to right, or upside down. Set *flipped* to no to turn it back.
- In *Set its*, when **what** is `picture` or `kind`, **to** is chosen from a list, so a name can't be typed wrong. A picture
  name that doesn't exist is shown as a mistake.
- **Lists** keep many values in order, such as the places of a snake's tail. Like variables, they have names and start empty.
  Item 1 is the first one, -1 the last, -2 the one before it. An item that isn't there is 0.
- *Are they touching?* also says which side of *thing* touches *other*: **up**, **down**, **left** or **right**. Things count as touching
  when they share an edge, so a player standing on a floor touches it with **down**. To make something fall, move it down every frame
  unless it touches the floor with **down**.
- *When called* and *Call* make your own block, so that you can use the same nodes in several places.

## Several files

Click the file's name at the top, then **New file**, and end its name in `.link`. **Run a file** starts it from another file.

- Its *When it starts* runs right away, and from then on its other events, such as *Every frame* and *When drawing*, are part of the
  game. Until then they do nothing. Running it again only runs its *When it starts* again. *Start again* begins with just the first file.
- All the files share their things, variables, lists, pictures, 3D models and blocks. *Call* works across files, also before a file is run.
- Two files can't have different pictures with the same name.
- It can run a `.lua` file too. That file can return a table with `init`, `update` and `draw`, like a game.
- All of it ends up in one Lua file, `main.lua`.

Games are locked in for safety, so there is no `shell`, `require` or `dofile` in a **Lua** node either.

## 3D, with Tom's GPU

When Kova Dev's computer has Tom's GPU with a big enough wall of its monitors (5 wide by 4 tall), KovaLink gets a **3D** group of
nodes, and the Art page gets **3D models**. A game that already has them shows them anyway.

- **3D models** are built a layer at a time, like pictures seen from above, up to 16 blocks each way. The top of the grid is the
  back. Where a layer is empty, faint dots show the one below. PgUp and PgDn change the layer. While you build, the model turns on
  the GPU screen.
- **Make a 3D thing** makes a thing from a model. It is a thing like any other: *Move*, *Set its*, *Remove*, *For each thing*,
  *When a thing is made* and *Are they touching?* all work with it. It also has `z`, how far away it is, and `turn`, in degrees to
  the right. *Are they touching?* checks depth too, and *up*, *down*, *left* and *right* are no when they touch in front or behind.
- Places work like in 2D: x goes right, y goes **down**, and z goes away from you. A thing's x, y and z are its left, top and near
  corner. One block of a model is 1 across.
- **3D camera** says where you see from. *Turn* looks right, *tilt* looks up. Use - for left and down.
- In *When drawing*: **Draw all 3D things**, **Draw a 3D box** and **Draw a triangle**. *Fill the screen* colours the sky, and 2D
  drawing such as *Write* goes on top of the 3D picture, so a score stays in front.
- A game with 3D says so in its kova.cart (`gpu = true`, which Kova Dev writes for you). Kova then won't start it on an Advanced
  Monitor, and the website shows it needs a GPU.

## The Lua behind it

KovaLink turns `main.link` into `main.lua`, and Kova plays that. The **Lua** button shows it. You can't change it there, because it is
written again each time. To go on in Lua instead, delete `main.link` on the files page: `main.lua` stays.

The *Lua* and *Lua value* nodes run a line of your own. Variables are in `var`, so the score is `var.score`, and `k` and `g` do
what they do in [any game](MAKING_GAMES.md).

If the game stops with an error, KovaLink shows the node that did it in red.
