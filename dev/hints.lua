-- What a game can use, shown at the bottom of the editor while typing. See docs/MAKING_GAMES.md.
local HINTS = {
  "k.w  the screen's width, 158", "k.h  the screen's height, 114", "k.frame  counts up 20 times a second",
  "k.held(button)  is it down now?", "k.pressed(button)  was it just pressed?", "k.presses()  all buttons just pressed",
  "k.keyHeld(name)  any key, such as \"q\"", "k.keyPressed(name)  any key, such as \"q\"", "k.keys()  names of keys just pressed",
  "k.typed()  text just typed", "k.touch()  {x, y} or nil", "k.label(button)  the key to show, like SPACE",
  "k.play(tune)  {{frame, \"bit\", 0-24, volume}}", "k.music(tune, length)  loops; no tune stops it",
  "k.save(table)  keeps it on the cartridge", "k.load()  what was saved, or nil",
  "k.include(file)  runs another Lua file", "k.exit()  back to Kova's menu", "k.gpu  extra drawing, nil on normal monitors",
  "k.gpu.clear(rgb)", "k.gpu.rect(x, y, w, h, rgb)", "k.gpu.line(x1, y1, x2, y2, rgb)", "k.gpu.text(string, x, y, rgb, size)",
  "k.gpu.textWidth(string, size)", "k.gpu.loadImage(file)  a PNG", "k.gpu.image(image, x, y)", "k.gpu.view(x, y, w, h)  for 3D",
  "g.clear(colour)", "g.rect(x, y, w, h, colour)", "g.frame(x, y, w, h, colour)", "g.pixel(x, y, colour)",
  "g.newSprite(rows)  rows of 0-f, . is see-through", "g.sprite(sprite, x, y, scale)", "g.print(string, x, y, colour, scale)",
  "g.printCentre(string, y, colour, scale)", "g.printWidth(string, scale)", "g.text(string, column, row, colour)  79x38",
  "g.textCentre(string, row, colour)", "g.palette({[0-15] = 0xRRGGBB})", "g.capture()  copies the picture", "g.paste(copy)",
  "math.random(from, to)", "math.floor(x)", "math.abs(x)", "math.min(a, b)", "math.max(a, b)", "math.sin(x)", "math.cos(x)",
  "string.format(format, ...)", "table.insert(list, value)", "table.remove(list, index)", "table.concat(list, between)",
}

local hints = {}
local names = {}
for i, hint in ipairs(HINTS) do names[i] = hint:match("^[%w.]+") end

-- before: the line up to the cursor. Returns a line to show, and the rest of the word that Tab would add.
function hints.get(before)
  local word = before:match("[%a_][%w_.]*$")
  if word and word:find(".", 1, true) then
    local found, common = {}, nil
    for i, name in ipairs(names) do
      if name:sub(1, #word) == word then
        found[#found + 1] = i
        common = common or name
        while name:sub(1, #common) ~= common do common = common:sub(1, -2) end
      end
    end
    if #found == 1 then return HINTS[found[1]], common:sub(#word + 1) end
    if #found > 1 then
      local list = {}
      for _, i in ipairs(found) do list[#list + 1] = names[i]:match("[^.]+$") end
      return table.concat(list, " "), common:sub(#word + 1)
    end
  end
  local call = before:match("([%a_][%w_.]*)%([^()]*$")
  for i, name in ipairs(names) do if name == call then return HINTS[i] end end
end

return hints
