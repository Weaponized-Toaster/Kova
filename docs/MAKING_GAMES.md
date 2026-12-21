# Making a Kova game

Make a folder in `src/kova/carts/` with two files, then run `python tools/deploy.py`. The game
appears as a WRITE button when a blank floppy is in the drive.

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
