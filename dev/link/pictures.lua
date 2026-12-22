-- Painting the pictures of a KovaLink game: up to 16x16 pixels in Kova's 16 colours.
local ui = require "dev.ui"
local put, fill = ui.put, ui.fill
local WHITE, SILVER, CYAN, NAVY, GREY, BLACK = 0, 8, 9, 11, 7, 15
local HEX = "0123456789abcdef"

local pictures = {}
local LEFT, TOP, SIDE = 2, 3, 36
local colour = 5 -- stays chosen from one picture to the next

local function clearOf(w, h)
  local rows = {}
  for y = 1, h do rows[y] = ("."):rep(w) end
  return rows
end

function pictures.edit(d, name, back)
  local v = { document = d }
  local buttons, painting

  local function rows() return d.pictures[name] end
  local function change(new)
    d:mark()
    d.pictures[name] = new
  end
  local function resize(dw, dh)
    local old = rows()
    local w, h = math.max(1, math.min(16, #old[1] + dw)), math.max(1, math.min(16, #old + dh))
    if w == #old[1] and h == #old then return end
    local new = {}
    for y = 1, h do new[y] = ((old[y] or "") .. ("."):rep(w)):sub(1, w) end
    change(new)
  end
  local function slide(dx, dy) -- what leaves on one side comes back on the other
    local old, new = rows(), {}
    for y, row in ipairs(old) do
      if dx ~= 0 then row = dx > 0 and row:sub(-1) .. row:sub(1, -2) or row:sub(2) .. row:sub(1, 1) end
      new[(y - 1 + dy) % #old + 1] = row
    end
    change(new)
  end
  local function paint(x, y)
    local old = rows()
    local px, py = math.floor((x - LEFT) / 2) + 1, y - TOP + 1
    local row = old[py]
    if not row or px < 1 or px > #row then return false end
    local c = painting == 2 and "." or colour and HEX:sub(colour + 1, colour + 1) or "."
    if row:sub(px, px) ~= c then
      if not v.marked then
        d:mark()
        v.marked = true
      end
      d.pictures[name][py] = row:sub(1, px - 1) .. c .. row:sub(px + 1)
      d.changed, d.version = true, d.version + 1
    end
    return true
  end

  function v.draw()
    if not rows() then return back() end -- undone
    term.setCursorBlink(false)
    for y = 1, ui.height do fill(y, y == 1 and NAVY or BLACK) end
    buttons = {}
    local function button(x, y, label, action, fg, bg)
      put(x, y, label, fg or WHITE, bg or NAVY)
      buttons[#buttons + 1] = { x, y, x + #label - 1, action }
    end
    button(1, 1, " \17 Back ", back, CYAN)
    put(10, 1, name, WHITE, NAVY)
    local picture = rows()
    for y, row in ipairs(picture) do
      for x = 1, #row do
        local c = tonumber(row:sub(x, x), 16)
        put(LEFT + x * 2 - 2, TOP + y - 1, c and "  " or "\183 ", GREY, c or BLACK)
      end
    end
    for c = 0, 15 do
      local label = colour == c and " \7 " or "   "
      button(SIDE + c % 4 * 3, 3 + math.floor(c / 4), label, function() colour = c end, (c == 0 or c == 4 or c == 5 or c == 9) and BLACK or WHITE, c)
    end
    button(SIDE, 7, (colour and "  " or "\7 ") .. "rub out   ", function() colour = nil end, SILVER, GREY)
    put(SIDE, 9, "width", SILVER)
    put(SIDE, 10, "height", SILVER)
    for i, size in ipairs { #picture[1], #picture } do
      local dw, dh = i == 1 and 1 or 0, i == 2 and 1 or 0
      button(SIDE + 7, 8 + i, " - ", function() resize(-dw, -dh) end)
      put(SIDE + 11 - (size > 9 and 1 or 0), 8 + i, tostring(size))
      button(SIDE + 12, 8 + i, " + ", function() resize(dw, dh) end)
    end
    button(SIDE, 12, " Mirror ", function()
      local new = {}
      for y, row in ipairs(rows()) do new[y] = row:reverse() end
      change(new)
    end)
    button(SIDE + 9, 12, " Wipe ", function() change(clearOf(#rows()[1], #rows())) end)
    put(SIDE, 14, "Arrows: slide", SILVER)
    put(SIDE, 15, "Ctrl+Z: undo", SILVER)
    put(SIDE, 16, "Right-click:", SILVER)
    put(SIDE, 17, "rub out", SILVER)
  end

  function v.click(button, x, y)
    if not buttons then v.draw() end
    v.marked = nil
    for _, b in ipairs(buttons) do if y == b[2] and x >= b[1] and x <= b[3] then return b[4]() end end
    painting = button
    if not paint(x, y) then painting = nil end
  end
  function v.drag(x, y) if painting then paint(x, y) end end
  function v.up() painting, v.marked = nil, nil end
  function v.key(key, ctrl, shift)
    if ctrl and key == "z" then if shift then d:redo() else d:undo() end
    elseif ctrl and key == "y" then d:redo()
    elseif key == "left" then slide(-1, 0) elseif key == "right" then slide(1, 0)
    elseif key == "up" then slide(0, -1) elseif key == "down" then slide(0, 1)
    elseif key == "enter" or key == "backspace" then back() end
  end
  ui.show(v)
end

-- The list of pictures. With choose, a click picks one instead of opening it.
-- more3d: opens the 3D models, if this game can have them.
-- others: the game's other KovaLink files, as { name =, doc = }. Their pictures can be chosen too.
function pictures.list(d, back, choose, more3d, others)
  local function again() pictures.list(d, back, choose, more3d, others) end
  local function ask(title, first, done)
    ui.ask(title, "Up to 12 letters.", first, again, function(name)
      if #name > 12 or name:find("[^ -~]") then return "Use at most 12 plain English letters." end
      if d.pictures[name] then return "There is already a picture called that." end
      done(name)
    end)
  end
  local names = {}
  for name in pairs(d.pictures) do names[#names + 1] = name end
  table.sort(names)
  local rows = {}
  for i, name in ipairs(names) do
    local open = function() pictures.edit(d, name, again) end
    rows[i] = { name, choose and function() choose(name) end or open, note = #d.pictures[name][1] .. "x" .. #d.pictures[name], more = function()
      ui.list { title = name, back = again, rows = {
        { "Paint", open },
        { "Rename", function() ask("Rename " .. name, name, function(new)
          d:mark()
          d.pictures[new], d.pictures[name] = d.pictures[name], nil
          for _, n in ipairs(d.nodes) do
            if n.set.picture == name then n.set.picture = new end
            if n.type == "setprop" and n.set.name == "picture" and n.set.value == name then n.set.value = new end
          end
          again()
        end) end },
        { "Copy", function() ask("What is the copy called?", name .. " 2", function(new)
          d:mark()
          d.pictures[new] = { table.unpack(d.pictures[name]) }
          pictures.edit(d, new, again)
        end) end },
        { "Delete", function()
          d:mark()
          d.pictures[name] = nil
          again()
        end, note = "Ctrl+Z in the nodes undoes it", colour = 14 },
      } }
    end }
  end
  local listed = {}
  for _, other in ipairs(choose and others or {}) do
    for _, name in ipairs(other.doc:pictureNames("pictures")) do
      if not d.pictures[name] and not listed[name] then
        listed[name] = true
        rows[#rows + 1] = { name, function() choose(name) end, note = other.name }
      end
    end
  end
  rows[#rows + 1] = { "New picture", function() ask("What is it a picture of?", "", function(name)
    d:mark()
    d.pictures[name] = clearOf(8, 8)
    pictures.edit(d, name, again)
  end) end, colour = 5 }
  if more3d and not choose then rows[#rows + 1] = { "3D models", more3d, colour = 13 } end
  ui.list { title = choose and "Which picture?" or "Pictures", back = back, rows = rows, about = choose and { "Click ... to paint one." } or nil }
  ui.view.document = d
end

return pictures
