-- The KovaLink screen: nodes that can be dragged around, and wires between them.
local ui = require "dev.ui"
local nodes = require "dev.link.nodes"
local pictures = require "dev.link.pictures"
local models = require "dev.link.models"
local put, fill = ui.put, ui.fill

local WHITE, LIME, GREY, SILVER, CYAN, NAVY, RED, BLACK = 0, 5, 7, 8, 9, 11, 14, 15
local HEX = "0123456789abcdef"
local COLOURS = { [0] = "white", "orange", "magenta", "sky", "yellow", "lime", "pink", "grey", "silver", "cyan", "purple", "navy", "brown", "green", "red", "black" }
local FIELD = 14 -- the most letters shown of what is filled in
local view = {}
local clip -- copied nodes, which can also go to another game

---------------------------------------------------------------- the shape of a node

local function shown(pin, v)
  if pin.type == "yes" then return v and "yes" or "no" end
  if pin.type == "colour" then return COLOURS[v] or "?" end
  if type(v) == "boolean" then return v and "yes" or "no" end
  if type(v) == "number" then return ("%.14g"):format(v) end
  if pin.type == "choice" then return nodes.shown[v] or v end
  return v == "" and "..." or v
end

-- Returns { w =, h =, rows = { { pin =, side = "in" or "out", x =, w = } } }. Row 1 is under the title. x and w are those of the field.
local function shape(n)
  local def = nodes.by[n.type]
  local s = { rows = {}, w = #def.title + 4 }
  local label = 0
  for _, pin in ipairs(def.ins) do label = math.max(label, #pin.label) end
  for _, pin in ipairs(def.ins) do
    local text = not n.from[pin.key] and pin.type ~= "flow" and shown(pin, n.set[pin.key]) or nil
    if text and #text > FIELD and not def.remark and not def.lua then text = text:sub(1, FIELD - 2) .. ".." end
    if text and #text > 40 then text = text:sub(1, 38) .. ".." end
    local x = label > 0 and label + 2 or 1
    s.rows[#s.rows + 1] = { pin = pin, side = "in", x = x, w = text and math.max(3, #text + (pin.type == "colour" and 2 or 0)), text = text }
    s.w = math.max(s.w, x + (text and math.max(3, #text + (pin.type == "colour" and 2 or 0)) or 0) + 1)
  end
  for _, pin in ipairs(def.outs) do
    if pin.label ~= "" then
      s.rows[#s.rows + 1] = { pin = pin, side = "out" }
      s.w = math.max(s.w, #pin.label + 3)
    end
  end
  s.h = #s.rows + 1
  return s
end

-- The pin on the right of the title: the next step, or the only value.
local function titleOut(def)
  local pin = def.outs[1]
  return pin and pin.label == "" and pin or nil
end

---------------------------------------------------------------- the menu to add a node

-- fits(def) leaves out what can't be used here. done(def) gets the choice.
local group = 1 -- stays open where it was
local show3d = false -- the 3D group is last, and only there with a GPU screen, or in a game that has it already
local function menu(back, fits, done)
  local count = show3d and #nodes.groups or #nodes.groups - 1
  group = math.min(group, count)
  local v = { at = 1, top = 0 }
  local query, found = "", {}

  local function search()
    found = {}
    local words = query:lower():match("^%s*(.-)%s*$")
    for _, def in ipairs(nodes.list) do
      local wanted
      if words ~= "" then wanted = (def.title .. " " .. def.about .. " " .. def.group[1]):lower():find(words, 1, true)
      else wanted = fits or def.group == nodes.groups[group] end
      if def.group.gpu and not show3d then wanted = false end
      if wanted and (not fits or fits(def)) then found[#found + 1] = def end
    end
    if words ~= "" then -- those with the words in their title come first
      local first, rest = {}, {}
      for _, def in ipairs(found) do table.insert(def.title:lower():find(words, 1, true) and first or rest, def) end
      for _, def in ipairs(rest) do first[#first + 1] = def end
      found = first
    end
    v.at, v.top = 1, 0
  end
  local function room() return ui.height - 4 end

  function v.draw()
    for y = 1, ui.height do fill(y, (y == 1 or y == ui.height) and NAVY or BLACK) end
    put(2, 1, "\17 Back", CYAN, NAVY)
    put(10, 1, "Type to search: " .. query, query == "" and SILVER or WHITE, NAVY)
    local plain = not fits and query:match("^%s*$")
    for i = 1, count do
      local g = nodes.groups[i]
      local on = plain and i == group
      put(2, i + 2, " " .. g[1] .. (" "):rep(10 - #g[1]), on and BLACK or g[2], on and g[2] or BLACK)
    end
    v.top = math.max(v.at - room(), math.min(v.top, v.at - 1), 0)
    for i = 1, room() do
      local def = found[v.top + i]
      if def then
        local on = v.top + i == v.at
        put(14, i + 2, (on and " \16 " or "   ") .. def.title .. (" "):rep(26 - #def.title), on and WHITE or def.group[2], on and NAVY or BLACK)
      end
    end
    if #found == 0 then put(17, 3, "Nothing found", SILVER) end
    if found[v.at] then put(2, ui.height, found[v.at].about, WHITE, NAVY) end
    term.setTextColour(2 ^ WHITE)
    term.setCursorPos(math.min(ui.width, 26 + #query), 1)
    term.setCursorBlink(true)
  end
  function v.char(c)
    if query == "" and c == " " then return end -- from the space bar that opened this
    query = query .. c
    search()
  end
  function v.key(key)
    if key == "backspace" then
      if query == "" then return back() end
      query = query:sub(1, -2)
      search()
    elseif key == "up" or key == "down" then v.at = math.max(1, math.min(#found, v.at + (key == "up" and -1 or 1)))
    elseif (key == "left" or key == "right" or key == "tab") and not fits then
      group, query = (group - 1 + (key == "left" and -1 or 1)) % count + 1, ""
      search()
    elseif (key == "enter" or key == "numPadEnter") and found[v.at] then done(found[v.at]) end
  end
  function v.click(_, x, y)
    if y == 1 then if x <= 8 then back() end return end
    if x < 13 then
      local i = y - 2
      if i >= 1 and i <= count and not fits then
        group, query = i, ""
        search()
      end
    elseif found[y - 2 + v.top] and y < ui.height - 1 then done(found[y - 2 + v.top]) end
  end
  function v.scroll(by)
    v.top = math.max(0, math.min(#found - room(), v.top + by * 2))
    v.at = math.max(v.top + 1, math.min(v.top + room(), v.at))
  end
  search()
  ui.show(v)
end

---------------------------------------------------------------- the nodes

-- d: the document. o: { file, title, down, problem(), check(), home, files, disk, run, lua, help, at = node id,
--   others() -> the game's other KovaLink files as { name =, doc = }, runnable() -> names for Run a file, newFile(done(name), back) }
function view.open(d, o)
  local v = { document = d }
  local cam = d.cam or { x = 0, y = 0 } -- the place in the top left corner
  d.cam = cam
  local chosen = {}                     -- [id] = true
  local mode                            -- what the mouse is doing: { kind = "pan", "move", "box" or "wire", ... }
  local typing                          -- { n =, pin =, text =, fresh = } while a blank is being filled in
  local finding                         -- { text =, hits =, at = } for Ctrl+F; hits is nil while it is being typed
  local say                             -- a line for the bottom bar
  local buttons = {}
  local wireAt = {}                     -- [character on the screen] = the wire drawn there: { id, pin, "from" or "to" }
  local shapes, shapesOf = {}, nil      -- worked out again after each change
  local checked, seen, wait = nil, nil, 0 -- versions: last checked for mistakes, and last looked at

  local function shapeOf(n)
    if shapesOf ~= d.version then shapes, shapesOf = {}, d.version end
    shapes[n.id] = shapes[n.id] or shape(n)
    return shapes[n.id]
  end
  local function touch() d.changed, d.version = true, d.version + 1 end
  local function change(fn, ...)
    d:mark()
    fn(...)
    touch()
  end
  local function onlyChosen() local id = next(chosen) return id and not next(chosen, id) and d.by[id] or nil end
  local function back()
    ui.show(v)
    mode = nil
  end

  -- Where a pin is, in canvas places.
  local function pinPlace(n, key, side)
    local s, def = shapeOf(n), nodes.by[n.type]
    local x = side == "in" and n.x or n.x + s.w - 1
    if key == "flow" then return x, n.y end
    local title = titleOut(def)
    if side == "out" and title and title.key == key then return x, n.y end
    for i, row in ipairs(s.rows) do if row.side == side and row.pin.key == key then return x, n.y + i end end
    return x, n.y
  end

  local function nodeAt(x, y)
    for i = #d.nodes, 1, -1 do
      local n = d.nodes[i]
      local s = shapeOf(n)
      if x >= n.x and x < n.x + s.w and y >= n.y and y < n.y + s.h then return n, x - n.x, y - n.y, s end
    end
  end
  -- The pin at a place: node, key, side. A pin can also be hit just next to the node.
  local function pinAt(x, y)
    local function look(px)
      local n, dx, dy, s = nodeAt(px, y)
      if not n then return end
      local def = nodes.by[n.type]
      if dy == 0 then
        local title = titleOut(def)
        if dx == 0 and def.step then return n, "flow", "in" end
        if dx == s.w - 1 and title then return n, title.key, "out" end
      else
        local row = s.rows[dy]
        if row.side == "in" and dx == 0 and row.pin.pin then return n, row.pin.key, "in" end
        if row.side == "out" and dx >= s.w - 1 - #row.pin.label then return n, row.pin.key, "out" end
      end
    end
    local n, key, side = look(x)
    if n or nodeAt(x, y) then return n, key, side end
    n, key, side = look(x + 1)
    if n and side == "in" then return n, key, side end
    n, key, side = look(x - 1)
    if n and side == "out" then return n, key, side end
  end

  local function show(n) -- moves the view so that the node can be seen
    local s = shapeOf(n)
    local w, h = ui.width, ui.height - 2
    cam.x = math.min(math.max(cam.x, n.x + s.w + 3 - w), n.x - 2)
    cam.y = math.min(math.max(cam.y, n.y + s.h + 1 - h), n.y - 1)
  end
  local function goTo(id)
    local n = d.by[id]
    if not n then return end
    chosen = { [id] = true }
    show(n)
  end

  ---------------------------------------------------------------- wires

  local function connect(from, out, to, key)
    if not d:canConnect(from, out, to, key) then
      say = "These two don't fit together."
      return false
    end
    change(d.connect, d, from, out, to, key)
    return true
  end
  -- Joins the wire being dragged to a pin, or to the best pin of a node.
  local function plug(n, key, side, dy)
    local w = mode
    if w.side == "out" then -- it needs an in
      if key and side == "in" then return connect(w.n, w.key, n, key) end
      local row = dy and dy > 0 and shapeOf(n).rows[dy]
      if row and row.side == "in" and d:canConnect(w.n, w.key, n, row.pin.key) then return connect(w.n, w.key, n, row.pin.key) end
      if nodes.by[n.type].step and d:canConnect(w.n, w.key, n, "flow") then return connect(w.n, w.key, n, "flow") end
      for _, exact in ipairs { true, false } do -- a pin of the same type before one that merely accepts it
        for _, pin in ipairs(nodes.by[n.type].ins) do
          if not n.from[pin.key] and d:canConnect(w.n, w.key, n, pin.key) and (not exact or pin.type == nodes.by[w.n.type].outs[w.key].type) then
            return connect(w.n, w.key, n, pin.key)
          end
        end
      end
    else
      if key and side == "out" then return connect(n, key, w.n, w.key) end
      for _, pin in ipairs(nodes.by[n.type].outs) do
        if d:canConnect(n, pin.key, w.n, w.key) then return connect(n, pin.key, w.n, w.key) end
      end
    end
    say = "These two don't fit together."
  end

  -- What an unfinished wire could be joined to, for the menu.
  local function wireFits(w)
    local fake = { id = -1, set = {}, from = {}, to = {} }
    return function(def)
      fake.type = def.type
      if w.side == "out" then
        if def.step and d:canConnect(w.n, w.key, fake, "flow") then return true end
        for _, pin in ipairs(def.ins) do if d:canConnect(w.n, w.key, fake, pin.key) then return true end end
      else
        for _, pin in ipairs(def.outs) do if d:canConnect(fake, pin.key, w.n, w.key) then return true end end
      end
      return false
    end
  end

  local function has3d()
    if o.gpu and o.gpu() or next(d.models) then return true end
    for _, n in ipairs(d.nodes) do if nodes.by[n.type].group.gpu then return true end end
    return false
  end
  local function addAt(x, y, wire)
    show3d = has3d()
    menu(back, wire and wireFits(wire), function(def)
      d:mark()
      local n = d:add(def.type, x, y)
      if def.ins.picture and def.ins.picture.type == "pic" then n.set.picture = next(d.pictures) or "" end
      if def.ins.model then n.set.model = next(d.models) or "" end
      touch()
      back()
      if wire then
        local count = #d.undos
        mode = wire
        if wire.side == "in" then n.x = x - shapeOf(n).w + 1 end
        plug(n)
        mode, say = nil, nil
        while #d.undos > count do table.remove(d.undos) end -- adding and joining are undone together
        touch()
      end
      chosen = { [n.id] = true }
      show(n)
    end)
  end

  ---------------------------------------------------------------- filling in

  local function finish()
    if not typing then return end
    local n, pin, text = typing.n, typing.pin, typing.text
    typing = nil
    if not d.by[n.id] then return end
    local value = text
    if pin.type == "num" then
      value = tonumber(text)
      if not value or value ~= value or math.abs(value) > 1e9 then
        say = "That is not a number."
        return
      end
    elseif pin.type == "any" then
      local number = tonumber(text)
      if number and number == number and math.abs(number) <= 1e9 then value = number elseif text == "yes" then value = true elseif text == "no" then value = false end
    elseif pin.type ~= "text" then
      value = text:match("^%s*(.-)%s*$")
      if value == "" then return end
    end
    if value ~= n.set[pin.key] then change(function() n.set[pin.key] = value end) end
  end
  local function startTyping(n, pin, text)
    typing = { n = n, pin = pin, text = text or shown(pin, n.set[pin.key]), fresh = true }
    if n.set[pin.key] == "" then typing.text = "" end
  end
  local function others() return o.others and o.others() or {} end
  local function choose(n, pin)
    local rows, about = {}, nil
    local function row(label, value, colour)
      rows[#rows + 1] = { label, function()
        if n.set[pin.key] ~= value then change(function() n.set[pin.key] = value end) end
        back()
      end, colour = colour, note = n.set[pin.key] == value and "now" or nil }
    end
    if pin.type == "colour" then
      for i = 0, 15 do row("\127\127 " .. COLOURS[i], i, (i == 15 or i == 11) and SILVER or i) end
    elseif pin.choices then
      for _, c in ipairs(pin.choices) do row(shown(pin, c), c) end
    elseif pin.type == "file" then
      for _, name in ipairs(o.runnable()) do row(name, name) end
      about = { "Its events join the game when it is run." }
      rows[#rows + 1] = { "New file", function()
        o.newFile(function(name)
          change(function() n.set[pin.key] = name end)
          back()
        end, back)
      end, colour = LIME }
    else
      local type, listed = pin.type == "thing" and "kind" or pin.type, {}
      for _, name in ipairs(d:names(type)) do
        listed[name] = true
        row(name, name)
      end
      for _, other in ipairs(others()) do -- files share their kinds, variables, lists and blocks
        for _, name in ipairs(other.doc:names(type)) do
          if not listed[name] then
            listed[name] = true
            row(name, name)
            rows[#rows].note = rows[#rows].note or other.name
          end
        end
      end
      rows[#rows + 1] = { "Another name", function()
        back()
        startTyping(n, pin, "")
      end, colour = LIME }
    end
    ui.list { title = nodes.by[n.type].title .. (pin.label ~= "" and ": " .. pin.label or ""), back = back, rows = rows, about = about }
  end
  local LISTS = { colour = true, choice = true, var = true, list = true, kind = true, block = true, prop = true, thing = true, file = true }
  -- Set its picture and Set its kind are chosen from a list, as typing a name wrong is easy.
  local function namedBy(n, pin)
    if n.type == "setprop" and pin.key == "value" and (n.set.name == "picture" or n.set.name == "kind" or n.set.name == "model") then return n.set.name end
  end
  local function fillIn(n, pin)
    local named = namedBy(n, pin)
    if named == "picture" or pin.type == "pic" then
      pictures.list(d, back, function(name)
        change(function() n.set[pin.key] = name end)
        back()
      end, nil, others())
    elseif named == "kind" then choose(n, { key = pin.key, label = pin.label, type = "kind" })
    elseif named == "model" or pin.type == "model" then
      models.list(d, back, function(name)
        change(function() n.set[pin.key] = name end)
        back()
      end, o)
    elseif pin.type == "yes" then change(function() n.set[pin.key] = not n.set[pin.key] end)
    elseif LISTS[pin.type] then choose(n, pin)
    else startTyping(n, pin) end
  end
  local function nextField()
    local n, pin = typing.n, typing.pin
    finish()
    local rows = shapeOf(n).rows
    for step = 1, #rows do
      local row = rows[(pin.at + step - 1) % #rows + 1]
      if row.side == "in" and row.text and not LISTS[row.pin.type] and row.pin.type ~= "yes" and row.pin.type ~= "pic" and row.pin.type ~= "model" and not namedBy(n, row.pin) then return startTyping(n, row.pin) end
    end
  end

  ---------------------------------------------------------------- drawing

  local function drawWires(put2)
    local this -- the wire being drawn
    local function line(x1, y1, x2, y2, c)
      if y1 == y2 then for x = math.max(0, math.min(x1, x2)), math.min(ui.width * 2 - 1, math.max(x1, x2)) do put2(x, y1, c, this) end
      else for y = math.max(0, math.min(y1, y2)), math.min((ui.height - 2) * 3 - 1, math.max(y1, y2)) do put2(x1, y, c, this) end end
    end
    -- From a place to the right of an out, to one to the left of an in. The offset keeps wires side by side apart.
    local function wire(x1, y1, x2, y2, c, offset)
      x1, y1, x2, y2 = (x1 - cam.x) * 2, (y1 - cam.y) * 3 + 1, (x2 - cam.x) * 2 + 1, (y2 - cam.y) * 3 + 1
      if x2 >= x1 then
        local mid = math.max(x1, math.min(x2, math.floor((x1 + x2) / 2) + offset))
        line(x1, y1, mid, y1, c)
        line(mid, y1, mid, y2, c)
        line(mid, y2, x2, y2, c)
      else -- back to the left: around
        local right, left, mid = x1 + 1, x2 - 1, math.floor((y1 + y2) / 2)
        line(x1, y1, right, y1, c)
        line(right, y1, right, mid, c)
        line(right, mid, left, mid, c)
        line(left, mid, left, y2, c)
        line(left, y2, x2, y2, c)
      end
    end
    for _, n in ipairs(d.nodes) do
      local def = nodes.by[n.type]
      for i, pin in ipairs(def.ins) do
        local w = n.from[pin.key]
        if w then
          this = { n.id, pin.key, "from" }
          local s = d.by[w[1]]
          local x1, y1 = pinPlace(s, w[2], "out")
          local x2, y2 = pinPlace(n, pin.key, "in")
          wire(x1 + 1, y1, x2 - 1, y2, nodes.pins[nodes.by[s.type].outs[w[2]].type], (i % 3 - 1) * 2)
        end
      end
      for i, pin in ipairs(def.outs) do
        local to = n.to[pin.key] and d.by[n.to[pin.key]]
        if to then
          this = { n.id, pin.key, "to" }
          local x1, y1 = pinPlace(n, pin.key, "out")
          local x2, y2 = pinPlace(to, n.into[pin.key] or "flow", "in")
          wire(x1 + 1, y1, x2 - 1, y2, WHITE, (1 - i) * 2)
        end
      end
    end
    this = nil
    if mode and mode.kind == "wire" then
      local x, y = pinPlace(mode.n, mode.key, mode.side)
      if mode.side == "out" then wire(x + 1, y, mode.x, mode.y, mode.colour, 0) else wire(mode.x, mode.y, x - 1, y, mode.colour, 0) end
    end
  end

  function v.draw()
    local width, height = ui.width, ui.height
    local room = height - 2
    local chars, fore, behind = {}, {}, {}
    for y = 0, room - 1 do
      chars[y], fore[y], behind[y] = {}, {}, {}
      for x = 0, width - 1 do
        local dot = (x + cam.x) % 6 == 0 and (y + cam.y) % 3 == 0
        chars[y][x], fore[y][x], behind[y][x] = dot and "\183" or " ", NAVY, BLACK
      end
    end

    -- the wires, as 2x3 pixels in every character
    local bits, colours = {}, {}
    wireAt = {}
    drawWires(function(x, y, c, wire)
      if x < 0 or y < 0 or x >= width * 2 or y >= room * 3 then return end
      local cell = math.floor(y / 3) * width + math.floor(x / 2)
      local bit = 2 ^ (y % 3 * 2 + x % 2)
      local old = bits[cell] or 0
      if math.floor(old / bit) % 2 == 0 then bits[cell] = old + bit end
      colours[cell], wireAt[cell] = c, wire
    end)
    for cell, n in pairs(bits) do
      local x, y, c = cell % width, math.floor(cell / width), colours[cell]
      if n >= 32 then chars[y][x], fore[y][x], behind[y][x] = string.char(128 + 63 - n), BLACK, c
      else chars[y][x], fore[y][x], behind[y][x] = string.char(128 + n), c, BLACK end
    end

    local function write(x, y, str, colour, back)
      x, y = x - cam.x, y - cam.y
      if y < 0 or y >= room then return end
      for i = 1, #str do
        local at = x + i - 1
        if at >= 0 and at < width then chars[y][at], fore[y][at], behind[y][at] = str:sub(i, i), colour, back end
      end
    end
    local problem = o.problem()
    local live = d.live
    for _, n in ipairs(d.nodes) do
      local def, s = nodes.by[n.type], shapeOf(n)
      if n.x + s.w > cam.x and n.x < cam.x + width and n.y + s.h > cam.y and n.y < cam.y + room then
        local fg, bg = BLACK, def.group[2]
        if live and not live[n.id] and not def.remark then fg, bg = def.group[2], NAVY end -- nothing runs it yet
        if chosen[n.id] then fg, bg = BLACK, WHITE end
        if problem and problem.node == n.id then fg, bg = WHITE, RED end
        write(n.x, n.y, (def.step and "\16 " or "  ") .. def.title .. (" "):rep(s.w - #def.title - 2), fg, bg)
        local out = titleOut(def)
        if out then
          local pinColour = out.type == "flow" and fg or nodes.pins[out.type]
          write(n.x + s.w - 1, n.y, out.type == "flow" and "\16" or "\7", pinColour, out.type == "flow" and bg or GREY)
        end
        for i, row in ipairs(s.rows) do
          local y, pin = n.y + i, row.pin
          write(n.x, y, (" "):rep(s.w), WHITE, GREY)
          if row.side == "in" then
            if pin.pin then write(n.x, y, pin.type == "flow" and "\16" or "\7", nodes.pins[pin.type], GREY) end
            write(n.x + 1, y, pin.label, WHITE, GREY)
            if row.text then
              local w = s.w - row.x - 1
              write(n.x + row.x, y, row.text .. (" "):rep(w - #row.text), WHITE, NAVY)
              if pin.type == "colour" then write(n.x + s.w - 3, y, "  ", WHITE, n.set[pin.key]) end
            end
          else
            write(n.x + s.w - 1 - #pin.label, y, pin.label, WHITE, GREY)
            write(n.x + s.w - 1, y, pin.type == "flow" and "\16" or "\7", nodes.pins[pin.type], GREY)
          end
        end
      end
    end
    if mode and mode.kind == "box" then
      local x1, x2 = math.min(mode.x, mode.x2), math.max(mode.x, mode.x2)
      local y1, y2 = math.min(mode.y, mode.y2), math.max(mode.y, mode.y2)
      for y = y1, y2 do for x = x1, x2 do if y == y1 or y == y2 or x == x1 or x == x2 then write(x, y, "\127", WHITE, BLACK) end end end
    end
    for y = 0, room - 1 do
      local f, b = {}, {}
      for x = 0, width - 1 do f[x + 1], b[x + 1] = HEX:sub(fore[y][x] + 1, fore[y][x] + 1), HEX:sub(behind[y][x] + 1, behind[y][x] + 1) end
      term.setCursorPos(1, y + 2)
      term.blit(table.concat(chars[y], "", 0, width - 1), table.concat(f), table.concat(b))
    end

    fill(1, NAVY)
    buttons = {}
    local function button(x, label, action, colour, back)
      put(x, 1, label, colour or SILVER, back or NAVY)
      buttons[#buttons + 1] = { x, x + #label - 1, action }
    end
    local file = o.file
    if #file > width - 41 then file = file:sub(1, width - 43) .. ".." end
    button(1, " \17 Games ", o.home, CYAN)
    button(10, file .. " \31", o.files, WHITE)
    button(width - 29, " Add ", function() addAt(cam.x + 18, cam.y + 5) end, LIME)
    local function art() -- 3D models are under the pictures, and go back to them
      pictures.list(d, back, nil, has3d() and function() models.list(d, art, nil, o) end)
    end
    button(width - 24, " Art ", art)
    button(width - 19, " Lua ", o.lua)
    button(width - 14, " Disk ", o.disk)
    button(width - 8, " \16 Run F5", o.run, BLACK, LIME)

    fill(height, NAVY)
    term.setCursorBlink(false)
    local one = onlyChosen()
    if finding and not finding.hits then
      local text = finding.text:sub(-(width - 9))
      put(2, height, "Find: ", SILVER, NAVY)
      put(8, height, text, WHITE, NAVY)
      term.setTextColour(2 ^ WHITE)
      term.setCursorPos(8 + #text, height)
      term.setCursorBlink(true)
    elseif finding then
      put(2, height, ("%d of %d with \"%s\". Enter: next."):format(finding.at, #finding.hits, finding.text):sub(1, width - 2), WHITE, NAVY)
    elseif typing then
      local label = typing.pin.label ~= "" and typing.pin.label or nodes.by[typing.n.type].title
      local text = typing.text:sub(-(width - #label - 6))
      put(2, height, label .. ": ", SILVER, NAVY)
      put(#label + 4, height, text, typing.fresh and BLACK or WHITE, typing.fresh and CYAN or NAVY)
      term.setTextColour(2 ^ WHITE)
      term.setCursorPos(#label + 4 + #text, height)
      term.setCursorBlink(true)
    elseif say then put(2, height, say, WHITE, NAVY)
    elseif problem then put(2, height, problem.text:sub(1, width - 2), RED, NAVY)
    elseif mode and mode.kind == "wire" then put(2, height, "Let go on another dot, or on nothing for a menu.", WHITE, NAVY)
    elseif one then
      local dead = checked == d.version and live and not live[one.id] and not nodes.by[one.type].remark
      put(2, height, dead and "Not joined to an event yet, so it does nothing." or nodes.by[one.type].about, WHITE, NAVY)
    else put(2, height, #d.nodes == 0 and "Right-click to add your first node." or "Right-click: add or cut. M: map. F1: help.", SILVER, NAVY) end
  end

  ---------------------------------------------------------------- finding

  -- The nodes with the words in their title or in what is filled in, from the top left.
  local function search(text)
    local words, hits = text:lower(), {}
    for _, n in ipairs(d.nodes) do
      local def = nodes.by[n.type]
      local found = def.title:lower():find(words, 1, true)
      for _, pin in ipairs(def.ins) do
        if not found and n.set[pin.key] ~= nil and not n.from[pin.key] then found = tostring(shown(pin, n.set[pin.key])):lower():find(words, 1, true) end
      end
      if found then hits[#hits + 1] = n end
    end
    table.sort(hits, function(a, b)
      if a.y ~= b.y then return a.y < b.y end
      return a.x < b.x
    end)
    return hits
  end
  local function findNext()
    local alive = {}
    for _, n in ipairs(finding.hits) do if d.by[n.id] then alive[#alive + 1] = n end end -- some may be deleted since
    if not alive[1] then
      finding = nil
      return
    end
    finding.hits = alive
    finding.at = finding.at % #alive + 1
    goTo(alive[finding.at].id)
  end

  ---------------------------------------------------------------- the map

  -- The whole game, smaller, with the part on the screen lit. Clicking a place goes there.
  local function map()
    local m = {}
    local W, H = ui.width, ui.height - 2
    local spots -- { n =, x =, y =, w =, h = } on the map, the front one last
    local k, ox, oy
    local function work()
      local x1, y1, x2, y2 = cam.x, cam.y, cam.x + W, cam.y + H
      for _, n in ipairs(d.nodes) do
        local s = shapeOf(n)
        x1, y1, x2, y2 = math.min(x1, n.x - 1), math.min(y1, n.y - 1), math.max(x2, n.x + s.w + 1), math.max(y2, n.y + s.h + 1)
      end
      k = math.max(1, math.ceil((x2 - x1) / W), math.ceil((y2 - y1) / H))
      ox = x1 - math.floor((W * k - (x2 - x1)) / 2)
      oy = y1 - math.floor((H * k - (y2 - y1)) / 2)
      spots = {}
      for _, n in ipairs(d.nodes) do
        local s = shapeOf(n)
        local x, y = math.floor((n.x - ox) / k), math.floor((n.y - oy) / k)
        spots[#spots + 1] = { n = n, x = x, y = y, w = math.max(2, math.floor((n.x + s.w - ox) / k) - x), h = math.max(1, math.floor((n.y + s.h - oy) / k) - y) }
      end
    end
    function m.draw()
      work()
      local chars, fore, behind = {}, {}, {}
      local lit = { math.floor((cam.x - ox) / k), math.floor((cam.y - oy) / k), math.ceil((cam.x + W - ox) / k) - 1, math.ceil((cam.y + H - oy) / k) - 1 }
      for y = 0, H - 1 do
        chars[y], fore[y], behind[y] = {}, {}, {}
        for x = 0, W - 1 do
          local on = x >= lit[1] and x <= lit[3] and y >= lit[2] and y <= lit[4]
          chars[y][x], fore[y][x], behind[y][x] = " ", WHITE, on and NAVY or BLACK
        end
      end
      local problem = o.problem()
      local live = d.live
      for _, spot in ipairs(spots) do
        local n = spot.n
        local def = nodes.by[n.type]
        local fg, bg = BLACK, def.group[2]
        if live and not live[n.id] and not def.remark then fg, bg = def.group[2], GREY end
        if chosen[n.id] then fg, bg = BLACK, WHITE end
        if problem and problem.node == n.id then fg, bg = WHITE, RED end
        local title = def.remark and tostring(n.set.text or def.title) or def.title
        for dy = 0, spot.h - 1 do
          for dx = 0, spot.w - 1 do
            local x, y = spot.x + dx, spot.y + dy
            if x >= 0 and x < W and y >= 0 and y < H then
              chars[y][x] = dy == 0 and title:sub(dx + 1, dx + 1) or " "
              if chars[y][x] == "" then chars[y][x] = " " end
              fore[y][x], behind[y][x] = fg, dy == 0 and bg or GREY
            end
          end
        end
      end
      for y = 0, H - 1 do
        local f, b = {}, {}
        for x = 0, W - 1 do f[x + 1], b[x + 1] = HEX:sub(fore[y][x] + 1, fore[y][x] + 1), HEX:sub(behind[y][x] + 1, behind[y][x] + 1) end
        term.setCursorPos(1, y + 2)
        term.blit(table.concat(chars[y], "", 0, W - 1), table.concat(f), table.concat(b))
      end
      fill(1, NAVY)
      put(1, 1, " \17 Back ", CYAN, NAVY)
      put(10, 1, "Map" .. (k > 1 and " (1/" .. k .. " size)" or ""), WHITE, NAVY)
      fill(ui.height, NAVY)
      put(2, ui.height, "Click a place to go there. Lit: the screen now.", SILVER, NAVY)
      term.setCursorBlink(false)
    end
    function m.click(_, x, y)
      if y == 1 then
        if x <= 8 then back() end
        return
      end
      if y == ui.height then return end
      local mx, my = x - 1, y - 2
      for i = #spots, 1, -1 do
        local s = spots[i]
        if mx >= s.x and mx < s.x + s.w and my >= s.y and my < s.y + s.h then
          back()
          return goTo(s.n.id)
        end
      end
      cam.x = ox + mx * k + math.floor(k / 2) - math.floor(W / 2)
      cam.y = oy + my * k + math.floor(k / 2) - math.floor(H / 2)
      back()
    end
    function m.key(key)
      if key == "m" or key == "backspace" or key == "enter" or key == "numPadEnter" or key == "tab" then back() end
    end
    ui.show(m)
  end

  ---------------------------------------------------------------- mouse and keys

  -- Looks for mistakes and saves, once nothing has changed for half a second.
  function v.tick()
    -- CC doesn't say when the button is let go outside this window, so a drag that stands still for long is over.
    if mode and mode.kind ~= "wire" then
      mode.still = (mode.still or 0) + 1
      if mode.still > 40 then
        if mode.moved then touch() end
        mode = nil
      end
    end
    if checked == d.version or mode and mode.moved and mode.kind == "move" then return end
    wait = seen == d.version and wait + 1 or 0
    seen = d.version
    if checked and wait < 10 then return end
    checked = d.version
    o.check()
    ui.dirty = true
  end

  local function delete()
    if not next(chosen) then return end
    change(d.remove, d, chosen)
    chosen = {}
  end
  local function paste(list, dx, dy)
    if not list or #list == 0 then return end
    d:mark()
    chosen = d:put(list, dx, dy)
    touch()
  end
  local function nodeMenu(n)
    if not chosen[n.id] then chosen = { [n.id] = true } end
    local def = nodes.by[n.type]
    local several = not onlyChosen()
    local rows = {
      { "Make a copy", function() back() paste(d:copy(chosen), 2, 2) end, note = "Ctrl+D" },
      { "Unplug all its wires", function()
        change(function()
          for id in pairs(chosen) do
            local c = d.by[id]
            c.from, c.to = {}, {}
            for _, other in ipairs(d.nodes) do
              for key, w in pairs(other.from) do if w[1] == id then other.from[key] = nil end end
              for key, to in pairs(other.to) do if to == id then other.to[key] = nil end end
            end
          end
        end)
        back()
      end },
      { "Delete", function() back() delete() end, note = "Delete", colour = RED },
    }
    ui.list { title = several and "The chosen nodes" or def.title, about = { several and "" or def.about }, back = back, rows = rows }
  end

  function v.click(button, x, y)
    say, finding = nil, nil
    if #buttons == 0 then v.draw() end -- clicked before it was ever drawn
    finish()
    if y == 1 then
      mode = nil
      for _, b in ipairs(buttons) do if x >= b[1] and x <= b[2] then return b[3]() end end
      return
    elseif y == ui.height then
      local problem = o.problem()
      if problem and problem.node then goTo(problem.node) end
      return
    end
    local cx, cy = x - 1 + cam.x, y - 2 + cam.y
    local n, _, dy, s = nodeAt(cx, cy)
    local pinNode, key, side = pinAt(cx, cy)
    if mode and mode.kind == "wire" then -- the second click of a wire made by clicking twice
      if button ~= 1 then mode = nil return end
      mode.again = true
      mode.x, mode.y = cx, cy
      return
    end
    if button ~= 1 then
      local wire = wireAt[(y - 2) * ui.width + x - 1]
      if n then nodeMenu(n)
      elseif wire and d.by[wire[1]] then
        change(function() d.by[wire[1]][wire[3]][wire[2]] = nil end)
        say = "Wire deleted. Ctrl+Z brings it back."
      else addAt(cx, cy) end
      return
    end
    if pinNode then
      mode = { kind = "wire", n = pinNode, key = key, side = side, x = cx, y = cy, fromX = cx, fromY = cy }
      local def = nodes.by[pinNode.type]
      if side == "out" then
        mode.colour = nodes.pins[def.outs[key].type]
        if pinNode.to[key] and def.outs[key].type == "flow" then mode.replaces = true end
      elseif key == "flow" or def.ins[key].type == "flow" then
        mode.colour = WHITE
        for _, other in ipairs(d.nodes) do -- take a wire out of this arrow
          for out, id in pairs(other.to) do
            if id == pinNode.id and (other.into[out] or "flow") == key and not mode.loose then mode.n, mode.key, mode.side, mode.loose = other, out, "out", true end
          end
        end
        if mode.loose then change(function() mode.n.to[mode.key] = nil end) end
      elseif pinNode.from[key] then -- take the wire out of this pin
        local w = pinNode.from[key]
        change(function() pinNode.from[key] = nil end)
        local source = d.by[w[1]]
        mode.n, mode.key, mode.side, mode.loose = source, w[2], "out", true
        mode.colour = nodes.pins[nodes.by[source.type].outs[w[2]].type]
      else
        mode.colour = nodes.pins[def.ins[key].type]
      end
    elseif n then
      if o.down.shift or o.down.ctrl then chosen[n.id] = not chosen[n.id] or nil
      elseif not chosen[n.id] then chosen = { [n.id] = true } end
      for i, other in ipairs(d.nodes) do -- to the front
        if other == n then
          table.remove(d.nodes, i)
          d.nodes[#d.nodes + 1] = n
          break
        end
      end
      local row = dy > 0 and s.rows[dy]
      mode = { kind = "move", x = cx, y = cy, n = n, field = row and row.side == "in" and row.text and row.pin or nil }
    elseif o.down.shift then mode = { kind = "box", x = cx, y = cy, x2 = cx, y2 = cy }
    else
      chosen = {}
      mode = { kind = "pan", x = x, y = y, camX = cam.x, camY = cam.y }
    end
  end

  function v.drag(x, y)
    if not mode then return end
    mode.still = 0
    local cx, cy = x - 1 + cam.x, y - 2 + cam.y
    if mode.kind == "pan" then cam.x, cam.y = mode.camX + mode.x - x, mode.camY + mode.y - y
    elseif mode.kind == "wire" then mode.x, mode.y, mode.moved = cx, cy, mode.moved or cx ~= mode.fromX or cy ~= mode.fromY
    elseif mode.kind == "box" then mode.x2, mode.y2 = cx, cy
    elseif mode.kind == "move" and (cx ~= mode.x or cy ~= mode.y) then
      if not mode.moved then d:mark() end
      mode.moved = true
      for id in pairs(chosen) do
        local n = d.by[id]
        n.x, n.y = n.x + cx - mode.x, n.y + cy - mode.y
      end
      mode.x, mode.y = cx, cy
    end
  end

  function v.up()
    local m = mode
    if not m then return end
    if m.kind == "wire" then
      if not m.moved and not m.again then return end -- clicked: the wire follows until the next click
      local n, _, dy = nodeAt(m.x, m.y)
      local pinNode, key, side = pinAt(m.x, m.y)
      if pinNode then plug(pinNode, key, side)
      elseif n then plug(n, nil, nil, dy)
      elseif not m.loose then
        mode = nil
        return addAt(m.side == "out" and m.x + 1 or m.x - 1, m.y, m)
      end
      mode = nil
    elseif m.kind == "move" then
      mode = nil
      if m.moved then touch() elseif m.field and not o.down.shift then fillIn(m.n, m.field) end
    elseif m.kind == "box" then
      for _, n in ipairs(d.nodes) do
        local s = shapeOf(n)
        if n.x <= math.max(m.x, m.x2) and n.x + s.w > math.min(m.x, m.x2) and n.y <= math.max(m.y, m.y2) and n.y + s.h > math.min(m.y, m.y2) then chosen[n.id] = true end
      end
      mode = nil
    else mode = nil end
  end

  function v.scroll(by)
    if o.down.shift then cam.x = cam.x + by * 4 else cam.y = cam.y + by * 2 end
  end

  function v.char(c)
    if finding and not finding.hits then finding.text = finding.text .. c return end
    if not typing then return end
    typing.text, typing.fresh = (typing.fresh and "" or typing.text) .. c, false
  end
  function v.paste(str)
    if finding and not finding.hits then finding.text = finding.text .. str:gsub("[^ -~]", " ") return end
    v.char((str:gsub("[^ -~]", " ")))
  end

  function v.key(key, ctrl, shift)
    if finding and not finding.hits then
      if key == "enter" or key == "numPadEnter" then
        local hits = finding.text ~= "" and search(finding.text) or {}
        if hits[1] then
          finding.hits, finding.at = hits, 0
          findNext()
        else
          say = finding.text ~= "" and ("Nothing has \"" .. finding.text .. "\" in it."):sub(1, ui.width - 2) or nil
          finding = nil
        end
      elseif key == "backspace" then finding.text = finding.text:sub(1, -2)
      elseif key == "tab" then finding = nil end
      return
    end
    if finding and (key == "enter" or key == "numPadEnter" or key == "f3") then return findNext() end
    finding = nil
    if typing then
      if key == "enter" or key == "numPadEnter" then finish()
      elseif key == "tab" then nextField()
      elseif key == "backspace" then typing.text, typing.fresh = typing.fresh and "" or typing.text:sub(1, -2), false
      elseif key == "left" or key == "right" or key == "end" then typing.fresh = false end
      return
    end
    say = nil
    mode = nil
    if ctrl then
      if key == "z" or key == "y" then
        if key == "y" or shift then d:redo() else d:undo() end
        for id in pairs(chosen) do if not d.by[id] then chosen[id] = nil end end
      elseif key == "a" then for _, n in ipairs(d.nodes) do chosen[n.id] = true end
      elseif key == "d" then paste(d:copy(chosen), 2, 2)
      elseif (key == "c" or key == "x") and next(chosen) then
        clip = d:copy(chosen)
        if key == "x" then delete() end
        say = #clip .. (#clip == 1 and " node" or " nodes") .. " copied. Ctrl+V puts them back in."
      elseif key == "o" then o.files()
      elseif key == "f" then
        finish()
        finding = { text = "" }
      elseif key == "s" then
        o.check()
        say = "Saved. Kova also saves by itself."
      end
    elseif key == "delete" or key == "backspace" then delete()
    elseif key == "space" or key == "tab" or key == "insert" then addAt(cam.x + 18, cam.y + 5)
    elseif key == "left" then cam.x = cam.x - 4 elseif key == "right" then cam.x = cam.x + 4
    elseif key == "up" then cam.y = cam.y - 2 elseif key == "down" then cam.y = cam.y + 2
    elseif key == "pageUp" then cam.y = cam.y - 12 elseif key == "pageDown" then cam.y = cam.y + 12
    elseif key == "home" and d.nodes[1] then
      local first = d.nodes[1]
      for _, n in ipairs(d.nodes) do if n.y < first.y or n.y == first.y and n.x < first.x then first = n end end
      cam.x, cam.y = first.x - 2, first.y - 1
    elseif key == "m" then map()
    elseif key == "f1" then o.help(back) end
  end
  -- Ctrl+V arrives as a paste, but only if the real clipboard has text in it.
  local typed = v.paste
  function v.paste(str)
    if typing or finding and not finding.hits then return typed(str) end
    if not clip then return end
    local left, top = math.huge, math.huge
    for _, c in ipairs(clip) do left, top = math.min(left, c.x), math.min(top, c.y) end
    paste(clip, cam.x + 12 - left, cam.y + 4 - top)
  end

  if o.at then goTo(o.at) end
  ui.show(v)
end

return view
