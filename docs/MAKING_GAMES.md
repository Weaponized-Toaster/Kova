# Making a Kova game

**The easy way is [Kova Dev](KOVA_DEV.md)**, which makes these files for you and has an editor. To do it by hand:

Make a folder with the two files below. To try the game, copy them onto a floppy: hold Ctrl+T to leave Kova, drop the files
onto the computer's screen, then `cp main.lua disk` and `cp kova.cart disk`. When it works, share the folder with those files on the
[website](https://weaponized-toaster.github.io/Kova/share.html). It gets an ID that others can type into Kova.

`kova.cart` (raise `version` to offer an UPDATE button on older cartridges):

```lua
{ id = "me.mygame", title = "My Game", author = "Me", version = 1, main = "main.lua",
  icon = { "..55..", ".5555." } } -- optional, up to 38x36 hex colour digits
```

`main.lua`:

```lua
local x = 70
return {
  init = function() end, -- optional
  update = function()    -- 20 times a second
    if k.held("right") then x = x + 1 end
  end,
  draw = function(g)
    g.clear(15)
    g.rect(x, 50, 6, 6, 5)
  end,
}
```

**`k`**: `w`, `h`, `frame`, `pressed(button)`, `held(button)`, `presses()` (this frame's, in order),
`touch()` (`{x, y}` or nil), `play(tune)`, `music(tune, length)`, `save(table)`, `load()`,
`include(file)`, `exit()`. Buttons: `up down left right a b start` (`start` opens the pause menu).

**Any key**: `keyHeld(name)`, `keyPressed(name)`, `keys()` (names pressed this frame, in order), `typed()` (text typed
this frame). Names are those of CC's [`keys`](https://tweaked.cc/module/keys.html): `"q"`, `"one"`, `"leftShift"`, `"tab"`.
A floor mat only has buttons, so prefer those where they are enough.
Enter and P pause the game. To use them yourself, return another key next to `update` and `draw`: `pauseKey = "tab"`.
Esc, Alt and F1-F12 never arrive: they belong to Minecraft and the Keyboard block.

**Prompts**: write `"Press " .. k.label("a")`, not "Press A". It gives the real key, such as SPACE.

**`g`**: `clear`, `rect`, `frame`, `pixel`, `newSprite`, `sprite`, `print` (pixel font), `printCentre`,
`printWidth`, `text` (small font on a 79x38 grid), `textCentre`, `palette`, `capture`, `paste`.

Each 2x3 pixel block can show only two colours. Art lined up to that grid stays clean.
Draw big backgrounds once, `capture` them, and `paste` them every frame.

## Extras on a GPU screen

Every game works on both kinds of screen. On a GPU screen (see TOMS_PERIPHERALS.md) `k.gpu` adds a second
picture **underneath** `g`: 316x228 real pixels (`k.gpu.w`, `k.gpu.h`), any colour as `0xRRGGBB`.
On an Advanced Monitor `k.gpu` is nil, so check for it. Start `draw` with `g.clear(-1)`: colour -1 is
see-through, and black on an Advanced Monitor.

```lua
local ship, view
return {
  init = function()
    if not k.gpu then return end
    ship = k.gpu.loadImage("ship.png")       -- a PNG on the cartridge; has w and h
    view = k.gpu.view(60, 40, 200, 150)      -- a 3D picture inside this rectangle
    view.glFrustum(70, 0.1, 100)             -- field of view, nearest, furthest
  end,
  update = function() end,
  draw = function(g)
    g.clear(-1)
    if k.gpu then
      k.gpu.clear(0x101830)
      view.clear()
      view.glDirLight(0, 0, -1)              -- before moving anything
      view.glTranslate(0, 0, 4)              -- +z is away from you
      view.glRotate(k.frame * 3, 1, 1, 0)
      view.glBegin()                         -- triangles; seen from behind they are not drawn
      view.glColor(0xFF5030)
      view.glVertex(-1, -1, 0) view.glVertex(1, 1, 0) view.glVertex(1, -1, 0)
      view.glEnd()
      view.render()
      k.gpu.image(ship, 10, 10)
    end
    g.print("SCORE 0", 4, 4, 0)              -- on top, on both screens
  end,
}
```

**`k.gpu`**: `clear(rgb)`, `rect(x, y, w, h, rgb)`, `line(x1, y1, x2, y2, rgb)`, `text(string, x, y, rgb, size)`,
`textWidth(string, size)`, `loadImage(file)`, `image(image, x, y)`, `view(x, y, w, h)`. The picture stays until you draw over it.

**A view**: `clear`, `render`, `texture(image)` (makes and selects a texture; turn textures on with `glEnable(0xDE1)`),
and Tom's `gl` functions. A view fills its whole rectangle, black where nothing is drawn, so draw it before what goes on top.

The GPU has one light and nothing else, so faces turned away from it are black. That is fine for a lone object, but not
for a room or a tunnel. `src/kova/carts/tunnel` shows a way around it: work out the perspective and colours yourself and
give the GPU flat shapes facing the camera. The same shapes can then be drawn on an Advanced Monitor too.

If the screen is changed while a game is using `k.gpu`, the game starts again. `tests/gpucart/demo` is a complete example.

## The verifier

Games run locked in: only `k` and plain Lua exist, so `fs`, `http`, `peripheral`, `load` and the like are nil.
Kova also reads every game's files and warns players about code that tries to use those, never-ending loops, scrambled text,
compiled files, web addresses and `startup` files. Players can still go on. The website shows the same warnings when you share.
Your own variables may have those names: `local shell = {}` is fine.

Shared games can't have sensitive content: sexual or hateful words, strong swearing, self-harm or drugs. This covers the title,
description, text, comments and names in the code. Links and email addresses can't be in the title, author or description, and
compiled files can't be shared. The website says which line is the problem. Ordinary game violence is fine.

A shared game can be up to 110 KB and 40 files, with a title of up to 19 characters. `kova.cart` needs an `id` that nobody else uses, and
can only hold plain values. To update a shared game, share it again from the same GitHub account with the same `id`.
