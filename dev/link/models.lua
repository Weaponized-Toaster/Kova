-- Building the 3D models of a KovaLink game, a layer at a time: up to 16 blocks each way, in Kova's 16 colours.
-- A model is a list of layers from the bottom up. Each layer is like a picture seen from above: its rows go from the
-- back to the front. While one is being built, it turns on the GPU screen.
local ui = require "dev.ui"
local THREE = require "dev.link.three"
local put, fill = ui.put, ui.fill
local WHITE, GREY, SILVER, CYAN, NAVY, GREEN, BLACK = 0, 7, 8, 9, 11, 13, 15
local HEX = "0123456789abcdef"

local models = {}
local LEFT, TOP, SIDE = 2, 3, 36
local colour = 5 -- stays chosen from one model to the next

local function empty(w, h, d)
  local layers = {}
  for y = 1, h do
    layers[y] = {}
    for z = 1, d do layers[y][z] = ("."):rep(w) end
  end
  return layers
end
local function copy(layers)
  local new = {}
  for y, layer in ipairs(layers) do new[y] = { table.unpack(layer) } end
  return new
end

-- Shows a model turning on the GPU screen, until o.stopPreview(). Does nothing without one.
local function preview(o, d, name)
  if not (o and o.preview) then return end
  local engine, mesh, built, turn = nil, nil, nil, 0
  o.preview(function(api)
    if not engine then
      local env = setmetatable({ k = { gpu = api }, g = { clear = function() end }, things = {}, models = {} }, { __index = _G })
      engine = assert(load(THREE .. "\nreturn { begin3d = begin3d, finish3d = finish3d, model3 = model3, box3 = box3, three = three }",
        "=preview", "t", env))()
    end
    local layers = d.models[name]
    if not layers then return end
    if built ~= d.version then -- made again only after a change
      built = d.version
      mesh = { w = #layers[1][1], h = #layers, d = #layers[1] }
      for i, layer in ipairs(layers) do mesh[i] = layer end
    end
    local size = math.max(mesh.w, mesh.h, mesh.d)
    local far, tilt = size * 1.7 + 2, 25
    local cam = engine.three
    cam.x, cam.y, cam.z, cam.turn, cam.tilt = 0, -far * math.sin(math.rad(tilt)), -far * math.cos(math.rad(tilt)), 0, -tilt
    cam.sky = 0x232849
    turn = turn + 2
    engine.begin3d()
    engine.box3(-size * 0.75, mesh.h / 2, -size * 0.75, size * 1.5, 0.1, size * 1.5, 7, turn) -- the ground it stands on
    engine.model3(mesh, -mesh.w / 2, -mesh.h / 2, -mesh.d / 2, 1, turn)
    engine.finish3d()
  end)
end

function models.edit(d, name, back, o)
  local v = { document = d }
  local buttons, painting
  local layer = 1

  local function leave()
    if o and o.stopPreview then o.stopPreview() end
    back()
  end
  local function layers() return d.models[name] end
  local function change(new)
    d:mark()
    d.models[name] = new
  end
  local function resize(dw, dh, dd)
    local old = layers()
    local w = math.max(1, math.min(16, #old[1][1] + dw))
    local h = math.max(1, math.min(16, #old + dh))
    local depth = math.max(1, math.min(16, #old[1] + dd))
    if w == #old[1][1] and h == #old and depth == #old[1] then return end
    local new = {}
    for y = 1, h do
      new[y] = {}
      for z = 1, depth do new[y][z] = (((old[y] or {})[z] or "") .. ("."):rep(w)):sub(1, w) end
    end
    change(new)
    layer = math.min(layer, h)
  end
  local function slide(dx, dz) -- the whole model; what leaves on one side comes back on the other
    local new = copy(layers())
    for _, rows in ipairs(new) do
      local moved = {}
      for z, row in ipairs(rows) do
        if dx ~= 0 then row = dx > 0 and row:sub(-1) .. row:sub(1, -2) or row:sub(2) .. row:sub(1, 1) end
        moved[(z - 1 + dz) % #rows + 1] = row
      end
      for z = 1, #rows do rows[z] = moved[z] end
    end
    change(new)
  end
  local function paint(x, y)
    local rows = layers()[layer]
    local px, pz = math.floor((x - LEFT) / 2) + 1, y - TOP + 1
    local row = rows[pz]
    if not row or px < 1 or px > #row then return false end
    local c = painting == 2 and "." or colour and HEX:sub(colour + 1, colour + 1) or "."
    if row:sub(px, px) ~= c then
      if not v.marked then
        d:mark()
        v.marked = true
      end
      rows[pz] = row:sub(1, px - 1) .. c .. row:sub(px + 1)
      d.changed, d.version = true, d.version + 1
    end
    return true
  end

  function v.draw()
    local all = layers()
    if not all then return leave() end -- undone
    layer = math.max(1, math.min(#all, layer))
    term.setCursorBlink(false)
    for y = 1, ui.height do fill(y, y == 1 and NAVY or BLACK) end
    buttons = {}
    local function button(x, y, label, action, fg, bg)
      put(x, y, label, fg or WHITE, bg or NAVY)
      buttons[#buttons + 1] = { x, y, x + #label - 1, action }
    end
    button(1, 1, " \17 Back ", leave, CYAN)
    put(10, 1, name, WHITE, NAVY)
    local where = ("layer %d of %d"):format(layer, #all)
    put(ui.width - #where, 1, where, SILVER, NAVY)
    -- this layer, from above; where it is empty, faint dots show the layer below
    local below = all[layer - 1]
    for z, row in ipairs(all[layer]) do
      for x = 1, #row do
        local c = tonumber(row:sub(x, x), 16)
        local under = below and tonumber(below[z]:sub(x, x), 16)
        if c then put(LEFT + x * 2 - 2, TOP + z - 1, "  ", GREY, c)
        elseif under then put(LEFT + x * 2 - 2, TOP + z - 1, "\183\183", under == BLACK and GREY or under, BLACK)
        else put(LEFT + x * 2 - 2, TOP + z - 1, "\183 ", GREY, BLACK) end
      end
    end
    put(LEFT, TOP + #all[layer], "back is at the top", GREY)
    for c = 0, 15 do
      local label = colour == c and " \7 " or "   "
      button(SIDE + c % 4 * 3, 3 + math.floor(c / 4), label, function() colour = c end, (c == 0 or c == 4 or c == 5 or c == 9) and BLACK or WHITE, c)
    end
    button(SIDE, 7, (colour and "  " or "\7 ") .. "rub out   ", function() colour = nil end, SILVER, GREY)
    local sizes = { { "width", #all[1][1], 1, 0, 0 }, { "depth", #all[1], 0, 0, 1 }, { "height", #all, 0, 1, 0 } }
    for i, s in ipairs(sizes) do
      put(SIDE, 8 + i, s[1], SILVER)
      button(SIDE + 7, 8 + i, " - ", function() resize(-s[3], -s[4], -s[5]) end)
      put(SIDE + 11 - (s[2] > 9 and 1 or 0), 8 + i, tostring(s[2]))
      button(SIDE + 12, 8 + i, " + ", function() resize(s[3], s[4], s[5]) end)
    end
    button(SIDE, 13, " \30 Up ", function() layer = math.min(#all, layer + 1) end)
    button(SIDE + 7, 13, " \31 Down ", function() layer = math.max(1, layer - 1) end)
    button(SIDE, 14, " Copy below ", function()
      if not below then return end
      local new = copy(all)
      new[layer] = { table.unpack(below) }
      change(new)
    end)
    button(SIDE, 15, " Wipe layer ", function()
      local new = copy(all)
      new[layer] = empty(#all[1][1], 1, #all[1])[1]
      change(new)
    end)
    put(SIDE, 16, "PgUp/Dn: layer", SILVER)
    put(SIDE, 17, "Right-click:", SILVER)
    put(SIDE, 18, "rub out", SILVER)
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
  function v.scroll(by) layer = math.max(1, math.min(#layers(), layer - by)) end
  function v.key(key, ctrl, shift)
    if ctrl and key == "z" then if shift then d:redo() else d:undo() end
    elseif ctrl and key == "y" then d:redo()
    elseif key == "pageUp" then layer = math.min(#layers(), layer + 1)
    elseif key == "pageDown" then layer = math.max(1, layer - 1)
    elseif key == "left" then slide(-1, 0) elseif key == "right" then slide(1, 0)
    elseif key == "up" then slide(0, -1) elseif key == "down" then slide(0, 1)
    elseif key == "enter" or key == "backspace" then leave() end
  end
  preview(o, d, name)
  ui.show(v)
end

-- The list of models. With choose, a click picks one instead of opening it. o: the view's hooks, for the preview.
function models.list(d, back, choose, o)
  local function again() models.list(d, back, choose, o) end
  local function ask(title, first, done)
    ui.ask(title, "Up to 12 letters.", first, again, function(name)
      if #name > 12 or name:find("[^ -~]") then return "Use at most 12 plain English letters." end
      if d.models[name] then return "There is already a model called that." end
      done(name)
    end)
  end
  local names = {}
  for name in pairs(d.models) do names[#names + 1] = name end
  table.sort(names)
  local rows = {}
  for i, name in ipairs(names) do
    local m = d.models[name]
    local open = function() models.edit(d, name, again, o) end
    rows[i] = { name, choose and function() choose(name) end or open, note = #m[1][1] .. "x" .. #m[1] .. "x" .. #m, more = function()
      ui.list { title = name, back = again, rows = {
        { "Build", open },
        { "Rename", function() ask("Rename " .. name, name, function(new)
          d:mark()
          d.models[new], d.models[name] = d.models[name], nil
          for _, n in ipairs(d.nodes) do
            if n.set.model == name then n.set.model = new end
            if n.type == "setprop" and n.set.name == "model" and n.set.value == name then n.set.value = new end
          end
          again()
        end) end },
        { "Copy", function() ask("What is the copy called?", name .. " 2", function(new)
          d:mark()
          d.models[new] = copy(d.models[name])
          models.edit(d, new, again, o)
        end) end },
        { "Delete", function()
          d:mark()
          d.models[name] = nil
          again()
        end, note = "Ctrl+Z in the nodes undoes it", colour = 14 },
      } }
    end }
  end
  local listed = {}
  for _, other in ipairs(choose and o.others and o.others() or {}) do -- the game's other files have models too
    for _, name in ipairs(other.doc:pictureNames("models")) do
      if not d.models[name] and not listed[name] then
        listed[name] = true
        rows[#rows + 1] = { name, function() choose(name) end, note = other.name }
      end
    end
  end
  rows[#rows + 1] = { "New model", function() ask("What is it a model of?", "", function(name)
    d:mark()
    d.models[name] = empty(6, 6, 6)
    models.edit(d, name, again, o)
  end) end, colour = GREEN }
  ui.list { title = choose and "Which model?" or "3D models", back = back, rows = rows,
    about = { choose and "Click ... to build one." or "Built a layer at a time. They turn on the GPU screen while you build." } }
  ui.view.document = d
end

return models
