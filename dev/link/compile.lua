-- Turns a KovaLink document into a Lua game.
local nodes = require "dev.link.nodes"
local doc = require "dev.link.doc"
local quote, literal, sorted = doc.quote, doc.literal, doc.sorted
local THREE = require "dev.link.three"

-- Lua that games get only if a node needs it: { name, what it needs itself, code }, in the order they are written.
-- need() blames the line that called the helper, which leads back to the node.
local HELPERS = {
  { "need", {}, [[
local function need(thing)
  if not thing then error("This thing is not in the game", 3) end
end]] },
  { "things", {}, [[
local function make(kind, picture, x, y, z, model)
  local thing = { kind = kind, picture = picture, x = x, y = y, z = z, model = model, size = 1 }
  things[#things + 1] = thing
  if on.made then on.made(thing) end
  return thing
end]] },
  { "all", {}, [[
local function all(kind)
  local found = {}
  for _, thing in ipairs(things) do if thing.kind == kind then found[#found + 1] = thing end end
  return found
end]] },
  { "the", {}, [[
local function the(kind)
  for _, thing in ipairs(things) do if thing.kind == kind then return thing end end
end]] },
  { "area", {}, [[
-- How big a thing is across, down, and deep. Only 3D things are deep.
local function area(thing)
  local m = thing.model and models[thing.model]
  if m then return m.w * thing.size, m.h * thing.size, m.d * thing.size end
  local picture = pictures[thing.picture] or { w = 0, h = 0 }
  return picture.w * thing.size, picture.h * thing.size, 0
end]] },
  { "three", {}, THREE },
  { "remove", {}, [[
local function remove(thing)
  if not thing or thing.gone then return end
  thing.gone = true
  for i = #things, 1, -1 do if things[i] == thing then table.remove(things, i) end end
  if on.removed then on.removed(thing) end
end]] },
  { "flip", { "need" }, [[
local function flip(thing, way, on)
  need(thing)
  if way == "upside down" then thing.flipY = on else thing.flipX = on end
end]] },
  { "camera", {}, [[
local function moveCamera(way, by)
  if way == "left" or way == "up" then by = -by end
  if way == "left" or way == "right" then camera.x = camera.x + by else camera.y = camera.y + by end
end]] },
  { "move", { "need" }, [[
local function move(thing, x, y)
  need(thing)
  thing.x, thing.y = thing.x + x, thing.y + y
end]] },
  { "steer", { "need" }, [[
local function steer(thing, speed, ways)
  need(thing)
  if ways ~= "up and down" then
    if k.held("left") then thing.x = thing.x - speed end
    if k.held("right") then thing.x = thing.x + speed end
  end
  if ways ~= "left and right" then
    if k.held("up") then thing.y = thing.y - speed end
    if k.held("down") then thing.y = thing.y + speed end
  end
end]] },
  { "distance", {}, [[
local function distance(a, b)
  if not a or not b then return 1000 end
  return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end]] },
  { "follow", { "need", "distance" }, [[
local function follow(thing, to, speed)
  need(thing)
  local far = distance(thing, to)
  if not to or far == 0 then return end
  local part = math.min(1, speed / far)
  thing.x, thing.y = thing.x + (to.x - thing.x) * part, thing.y + (to.y - thing.y) * part
end]] },
  { "place", { "need" }, [[
local function place(thing, x, y)
  need(thing)
  thing.x, thing.y = x, y
end]] },
  { "stay", { "need", "area" }, [[
local function stay(thing)
  need(thing)
  local w, h = area(thing)
  thing.x = math.max(camera.x, math.min(camera.x + k.w - w, thing.x))
  thing.y = math.max(camera.y, math.min(camera.y + k.h - h, thing.y))
end]] },
  { "setProp", { "need" }, [[
local function setProp(thing, name, value)
  need(thing)
  thing[name] = value
end]] },
  { "changeProp", { "need" }, [[
local function changeProp(thing, name, by)
  need(thing)
  thing[name] = (thing[name] or 0) + by
end]] },
  { "prop", { "need" }, [[
local function prop(thing, name)
  need(thing)
  return thing[name] or 0
end]] },
  { "touching", { "area" }, [[
-- Things touch if they overlap, or share part of an edge.
local function touching(a, b)
  if not a or not b or a == b then return false end
  local aw, ah, ad = area(a)
  local bw, bh, bd = area(b)
  local across = math.min(a.x + aw, b.x + bw) - math.max(a.x, b.x)
  local down = math.min(a.y + ah, b.y + bh) - math.max(a.y, b.y)
  if ad > 0 and bd > 0 then -- 3D: they also have to meet in depth, and share more than an edge
    local deep = math.min(a.z + ad, b.z + bd) - math.max(a.z, b.z)
    local sharing = (across > 0 and 1 or 0) + (down > 0 and 1 or 0) + (deep > 0 and 1 or 0)
    return across >= 0 and down >= 0 and deep >= 0 and sharing >= 2
  end
  return across >= 0 and down >= 0 and (across > 0 or down > 0)
end
-- Does a touch b with its up, down, left or right side? The side that went in least is the one.
local function side(a, b, which)
  if not touching(a, b) then return false end
  local aw, ah, ad = area(a)
  local bw, bh, bd = area(b)
  local depth = { down = a.y + ah - b.y, up = b.y + bh - a.y, right = a.x + aw - b.x, left = b.x + bw - a.x }
  local least = math.min(depth.down, depth.up, depth.right, depth.left)
  if ad > 0 and bd > 0 then least = math.min(least, a.z + ad - b.z, b.z + bd - a.z) end -- touching in front or behind
  return depth[which] == least
end]] },
  { "outside", { "area" }, [[
local function outside(thing)
  if not thing then return true end
  local w, h = area(thing)
  local x, y = thing.x - camera.x, thing.y - camera.y
  return x + w <= 0 or y + h <= 0 or x >= k.w or y >= k.h
end]] },
  { "drawThings", {}, [[
local mirrored = {}
local function look(thing) -- its picture, flipped if it should be
  local picture = pictures[thing.picture]
  if not picture or not (thing.flipX or thing.flipY) then return picture end
  local key = thing.picture .. (thing.flipX and " x" or "") .. (thing.flipY and " y" or "")
  if not mirrored[key] then
    local copy = { w = picture.w, h = picture.h }
    for i, p in ipairs(picture) do
      copy[i] = { thing.flipX and picture.w - 1 - p[1] or p[1], thing.flipY and picture.h - 1 - p[2] or p[2], p[3] }
    end
    mirrored[key] = copy
  end
  return mirrored[key]
end
local function drawThings()
  for _, thing in ipairs(things) do
    local picture = look(thing)
    if picture then g.sprite(picture, thing.x - camera.x, thing.y - camera.y, thing.size) end
  end
end]] },
  { "small", {}, [[
local function small(text, x, y, colour)
  g.text(text, math.floor(x / 2), math.floor(y / 3), colour)
end]] },
  { "random", {}, [[
local function random(a, b)
  a, b = math.floor(a), math.floor(b)
  return math.random(math.min(a, b), math.max(a, b))
end]] },
  { "pick", {}, [[
local function pick(test, a, b)
  if test then return a else return b end
end]] },
  { "save", {}, [[
local saved = k.load() or {}
local function save(name, value)
  saved[name] = value
  k.save(saved)
end]] },
  { "jobs", {}, [[
-- A Repeat or Repeat until doesn't go round again, or go on, while a Wait its steps started is still waiting.
local owner -- the repeat whose steps are running now
local function join(job) -- job belongs to the repeat that is running
  job.parent, job.pending = owner, 0
  if owner then owner.pending = owner.pending + 1 end
end
local function leave(job) -- job is done
  local parent = job.parent
  if not parent then return end
  parent.pending = parent.pending - 1
  if parent.pending == 0 and parent.resume then
    local resume = parent.resume
    parent.resume = nil
    resume()
  end
end
local function as(job, f, ...)
  local was = owner
  owner = job
  f(...)
  owner = was
end]] },
  { "repeat", { "jobs" }, [[
local function repeatTimes(times, val, each, done)
  local job, i = {}, 0
  join(job)
  local function go()
    while i + 1 <= times do
      i = i + 1
      as(job, each, val, i)
      if job.pending > 0 then -- a Wait is going: go on when it is done
        job.resume = go
        return
      end
    end
    as(job.parent, done, val)
    leave(job)
  end
  go()
end]] },
  { "loop", { "jobs" }, [[
-- One round every frame, so that other events can stop it.
local function loop(id, val, each, done)
  for _, l in ipairs(loops) do if l.id == id then return end end -- it is already going
  local copy = {}
  for name, value in pairs(val) do copy[name] = value end
  local l = { id = id }
  join(l)
  l.each = function() as(l, each, copy) end
  l.done = function() as(l.parent, done, copy) leave(l) end
  loops[#loops + 1] = l
end
local function stop(id)
  for _, l in ipairs(loops) do if l.id == id then l.stop = true end end
end
local function runLoops()
  for _, l in ipairs { table.unpack(loops) } do
    if not l.stop and l.pending == 0 then l.each() end
    if l.stop and l.pending == 0 then
      for i = #loops, 1, -1 do if loops[i] == l then table.remove(loops, i) end end
      l.done()
    end
  end
end]] },
  { "lists", {}, [[
local function listOf(name)
  if not lists[name] then lists[name] = {} end
  return lists[name]
end
local function spot(list, number) -- -1 is the last item
  number = math.floor(number)
  if number < 0 then number = #list + number + 1 end
  return number
end
local function addItem(name, value, where)
  local list = listOf(name)
  table.insert(list, where == "start" and 1 or #list + 1, value)
end
local function setItem(name, number, value)
  local list = listOf(name)
  number = spot(list, number)
  if number >= 1 and number <= #list then list[number] = value end
end
local function removeItem(name, number)
  local list = listOf(name)
  number = spot(list, number)
  if number >= 1 and number <= #list then table.remove(list, number) end
end
local function itemOf(name, number)
  local list = listOf(name)
  local found = list[spot(list, number)]
  if found == nil then return 0 end
  return found
end
local function findItem(name, value)
  for number, item in ipairs(listOf(name)) do if item == value then return number end end
  return 0
end]] },
  { "files", {}, [[
local running, starting = {}, {} -- which files have been run, by number. 1 is the first file]] },
  { "luaFiles", {}, [[
-- Lua files that were run. Like a game, one can return init, update and draw.
local added = {}
local function runLua(file)
  local game = k.include(file)
  if type(game) ~= "table" then return end
  for i = #added, 1, -1 do if added[i].file == file then table.remove(added, i) end end
  added[#added + 1] = { file = file, game = game }
  if game.init then game.init() end
end
local function runAdded(what, ...)
  for _, a in ipairs { table.unpack(added) } do if a.game[what] then a.game[what](...) end end
end]] },
  { "wait", { "jobs" }, [[
local function wait(seconds, val, later)
  local copy = {}
  for name, value in pairs(val) do copy[name] = value end
  local w = { frames = seconds * 20 }
  join(w)
  w.run = function()
    as(w.parent, later, copy)
    leave(w)
  end
  waiting[#waiting + 1] = w
end
local function countDown()
  local now = waiting
  waiting = {}
  for _, w in ipairs(now) do
    w.frames = w.frames - 1
    if w.frames <= 0 then w.run() else waiting[#waiting + 1] = w end
  end
end]] },
}

-- Fills result, or stops with a mistake: error({ node =, text = }).
local function shownValue(v)
  if type(v) == "boolean" then return v and "yes" or "no" end
  return tostring(v)
end

-- Puts a document together with those of all the files it runs. Their nodes get new ids, after its own.
-- lookup(name): the document of a .link file, true for another file, or nil if there is none.
-- Returns the document, and { name =, first = what was added to its ids, doc = } for each file.
local function gather(d, source, lookup)
  local files, known, last = { { name = source, doc = d, first = 0 } }, { [source] = 1 }, d.last
  local i = 1
  while files[i] do
    for _, n in ipairs(files[i].doc.nodes) do
      local name = n.type == "runfile" and n.set.file
      if name and name:find("%.link$") and not known[name] then
        local other = lookup(name)
        if other then
          files[#files + 1] = { name = name, doc = other, first = last }
          known[name], last = #files, last + other.last
        end
      end
    end
    i = i + 1
  end
  if #files == 1 then return d, files, known end
  local all, from = { nodes = {}, by = {}, pictures = {}, models = {} }, {}
  for number, file in ipairs(files) do
    for _, n in ipairs(file.doc.nodes) do
      local copy = { id = n.id + file.first, type = n.type, x = n.x, y = n.y, set = n.set, into = n.into, from = {}, to = {}, file = number }
      for key, w in pairs(n.from) do copy.from[key] = { w[1] + file.first, w[2] } end
      for key, id in pairs(n.to) do copy.to[key] = id + file.first end
      all.nodes[#all.nodes + 1], all.by[copy.id] = copy, copy
    end
    for _, what in ipairs { "pictures", "models" } do
      for name, rows in pairs(file.doc[what]) do
        local same = all[what][name]
        if same and textutils.serialise(same) ~= textutils.serialise(rows) then
          error({ file = file.name, text = ("%s has another %s called \"%s\". Rename one."):format(from[what .. name], what:sub(1, -2), name) }, 0)
        end
        all[what][name], from[what .. name] = rows, from[what .. name] or file.name
      end
    end
  end
  return all, files, known
end

local function translate(d, source, result, lookup)
  local files, known
  d, files, known = gather(d, source, lookup)
  result.files = files
  local out, blame, depth, now = {}, {}, 0, nil -- lines, whose they are, indenting, and the step being written
  local used, live = {}, result.live

  local function fail(n, text) error({ node = n and n.id, text = text }, 0) end
  local function put(text) out[#out + 1], blame[#out + 1] = ("  "):rep(depth) .. text, now and now.id end
  local function use(names)
    for _, name in ipairs(names or {}) do
      used[name] = true
      for _, h in ipairs(HELPERS) do if h[1] == name then use(h[2]) end end
    end
  end

  -- who leads to whom, over the white wires
  local before, events = {}, {}
  local list = {}
  for i, n in ipairs(d.nodes) do list[i] = n end
  table.sort(list, function(a, b) -- the order on screen, one file after the other
    if (a.file or 1) ~= (b.file or 1) then return a.file < b.file end
    if a.y ~= b.y then return a.y < b.y end
    if a.x ~= b.x then return a.x < b.x end
    return a.id < b.id
  end)
  local kinds, anyKind = {}, false
  for _, n in ipairs(list) do
    if nodes.by[n.type].event then events[#events + 1] = n end
    for key, id in pairs(n.to) do
      if not n.into[key] then
        before[id] = before[id] or {}
        table.insert(before[id], n.id)
      end
    end
    if n.type == "make" or n.type == "make3d" then kinds[n.set.kind] = true end
    if (n.type == "setprop" and n.set.name == "kind") or nodes.by[n.type].lua then anyKind = true end
  end

  local state = {}
  local function walk(n) -- finds circles, and what is used at all
    state[n.id], live[n.id] = "open", true
    for key, id in pairs(n.to) do
      if not n.into[key] then
        if state[id] == "open" then fail(n, "This goes round in a circle. Try Repeat.") end
        if not state[id] then walk(d.by[id]) end
      end
    end
    state[n.id] = "done"
  end
  for _, n in ipairs(events) do walk(n) end

  -- Did step `id` run before n, whichever way the white wires got to n?
  local function ranBefore(id, n)
    local known = {}
    local function every(x) -- does every way back from x pass through id?
      if x == id then return true end
      if known[x] ~= nil then return known[x] end
      known[x] = true -- a way that goes round in a circle doesn't count
      local ways = 0
      for _, b in ipairs(before[x] or {}) do
        if live[b] then
          ways = ways + 1
          if not every(b) then
            known[x] = false
            return false
          end
        end
      end
      known[x] = ways > 0
      return known[x]
    end
    return n.id ~= id and every(n.id)
  end

  local function blocks(n)
    local ids = {}
    for _, e in ipairs(events) do if e.type == "called" and e.set.name == n.set.name then ids[#ids + 1] = e.id end end
    if #ids == 0 then fail(n, "There is no When called for \"" .. n.set.name .. "\".") end
    return ids
  end

  -- Drawing only works while Kova is asking for a picture.
  local function noDrawing(from)
    local seen = {}
    local function look(id)
      if seen[id] then return end
      seen[id] = true
      local n = d.by[id]
      if nodes.by[n.type].draws then fail(n, "This only works in When drawing.") end
      for key, to in pairs(n.to) do if not n.into[key] then look(to) end end
      if n.type == "call" then for _, to in ipairs(blocks(n)) do look(to) end end
    end
    look(from)
  end
  for _, e in ipairs(events) do if e.type ~= "draw" and e.type ~= "called" then noDrawing(e.id) end end
  for _, n in ipairs(list) do -- these go on after the picture is done
    if live[n.id] and n.type == "until" then noDrawing(n.id) end
    if live[n.id] and n.type == "wait" and n.to.later and not n.into.later then noDrawing(n.to.later) end
  end

  local fill
  local busy = {}
  local function kind(n, name)
    if name == "" then fail(n, "Fill in the name of a kind.") end
    if not anyKind and not kinds[name] and n.type ~= "make" and n.type ~= "make3d" then fail(n, "Nothing makes a \"" .. name .. "\". Use Make a thing.") end
    return quote(name)
  end
  -- The Lua for what goes into a pin.
  local function input(n, key)
    local pin = nodes.by[n.type].ins[key]
    local wire, v = n.from[key], n.set[key]
    if wire then
      local s = d.by[wire[1]]
      local def = nodes.by[s.type]
      local code
      if def.event or def.step then
        if not ranBefore(s.id, now) then
          fail(n, ("Put \"%s\" before this on the wire."):format(def.title))
        end
        code = "val." .. wire[2] .. s.id
      else
        if busy[s.id] then fail(s, "This value needs itself.") end
        busy[s.id], live[s.id] = true, true
        use(def.use)
        local v = def.values and def.values[wire[2]] or def.value
        code = fill(s, type(v) == "function" and v(s) or v)
        busy[s.id] = nil
      end
      if #code > 20000 then fail(n, "This is too much for one value. Use Set to split it up.") end
      return pin.type == "text" and def.outs[wire[2]].type ~= "text" and "tostring(" .. code .. ")" or code
    end
    if pin.type == "choice" then return v end
    if n.type == "setprop" and pin.key == "value" and n.set.name == "picture" and not d.pictures[v] then
      fail(n, "There is no picture called \"" .. shownValue(v) .. "\".")
    end
    if pin.type == "thing" then
      use { "the" }
      return "the(" .. kind(n, v) .. ")"
    elseif pin.type == "kind" then return kind(n, v)
    elseif pin.type == "model" then
      if not d.models[v] then fail(n, v == "" and "Choose a model." or "There is no model called \"" .. v .. "\".") end
    elseif pin.type == "pic" then
      if not d.pictures[v] then fail(n, v == "" and "Choose a picture." or "There is no picture called \"" .. v .. "\".") end
    elseif pin.type == "num" and v < 0 then return "(" .. literal(v) .. ")"
    elseif v == "" and pin.type ~= "text" and pin.type ~= "any" then fail(n, "Fill in " .. pin.label .. ".") end
    return literal(v)
  end
  function fill(n, code)
    local def = nodes.by[n.type]
    if def.lua then
      local fn, err = load(def.lua:format(n.set.code), "=lua", "t", {})
      if not fn then fail(n, (tostring(err):gsub("^lua:%d+: ", ""))) end
      for _, word in ipairs { "shell%s*%.%s*%a", "dofile%s*[(\"']", "loadfile%s*[(\"']", "require%s*[(\"']" } do -- games don't have these
        local found = n.set.code:match("%f[%w_]" .. word)
        if found then fail(n, ("Games have no %s. Use Run a file."):format(found:match("^%a+"))) end
      end
    end
    return (code:gsub("(%%?)([$@])(%w*)", function(plain, sign, key)
      if plain ~= "" then return sign .. key end -- from a player's own Lua
      if sign == "@" then return "val." .. key .. n.id end
      return input(n, key)
    end))
  end

  local steps, queued = {}, {}
  local c = {}
  local function target(n, out) -- a wire to another arrow doesn't run that node, but stops its loop
    return n.to[out] and n.into[out] and "stop(" .. n.to[out] .. ")" or n.to[out]
  end
  local function chain(id) -- writes a step and all that follow it
    while id do
      if type(id) == "string" then
        use { "loop" }
        return put(id)
      end
      if #before[id] > 1 and not queued[id] then queued[id], steps[#steps + 1] = true, id end
      if queued[id] and not (queued[id] == now) then return put("on.step_" .. id .. "(val)") end
      local n = d.by[id]
      local def = nodes.by[n.type]
      now = n
      use(def.use)
      if type(def.run) == "function" then def.run(c, n) else put(fill(n, def.run)) end
      id = not def.later and target(n, "then") or nil
    end
  end
  function c.put(code) put(fill(now, code)) end
  function c.inside(out, first)
    local n = now
    depth = depth + 1
    if first then c.put(first) end
    chain(target(n, out))
    now, depth = n, depth - 1
  end
  c.blocks = blocks
  function c.file(n) -- the Lua that runs a file
    local name = n.set.file
    if name == "" then fail(n, "Choose a file.") end
    if known[name] then
      use { "files" }
      return "on.file_" .. known[name] .. "()"
    end
    local found, wrong = lookup(name)
    if not found then fail(n, name .. ": " .. (wrong or "there is no such file.")) end
    use { "luaFiles" }
    return "runLua(" .. quote(name) .. ")"
  end

  -- Each event becomes a function. val holds what its steps give out, such as val.thing5 from node 5.
  for _, e in ipairs(events) do
    now = e
    put("function on." .. e.type .. "_" .. e.id .. "(val)")
    depth = 1
    chain(target(e, "then"))
    now, depth = e, 0
    put("end")
  end
  local i = 1
  while steps[i] do -- steps that several wires lead to
    local id = steps[i]
    now = d.by[id]
    put("function on.step_" .. id .. "(val)")
    depth = 1
    queued[id] = now
    chain(id)
    queued[id], now, depth = true, d.by[id], 0
    put("end")
    i = i + 1
  end
  now = nil
  local function first(e) return (e.file or 1) == 1 end
  if used.files then -- what Run a file calls
    for number, file in ipairs(files) do
      put("function on.file_" .. number .. "() -- " .. file.name)
      depth = 1
      put("if starting[" .. number .. "] then return end")
      put(("running[%d], starting[%d] = true, true"):format(number, number))
      for _, e in ipairs(events) do if e.type == "start" and (e.file or 1) == number then put("on.start_" .. e.id .. "({})") end end
      put("starting[" .. number .. "] = false")
      depth = 0
      put("end")
    end
  end
  put("")

  -- Writes something for every event of a type. Those in other files only count once their file has been run.
  local function each(type, write)
    for _, e in ipairs(events) do
      if e.type == type and (first(e) or used.files) then
        now = e
        use(nodes.by[type].use)
        if not first(e) then put("if running[" .. e.file .. "] then") end
        write(e, "on." .. type .. "_" .. e.id)
        if not first(e) then put("end") end
      end
    end
    now = nil
  end
  local function has(type)
    for _, e in ipairs(events) do if e.type == type and (first(e) or used.files) then return true end end
  end
  local function plain(before, after)
    return function(e, name) put(fill(e, before) .. name .. "({})" .. (after or "")) end
  end

  local names = {}
  for _, n in ipairs(d.nodes) do if live[n.id] and nodes.by[n.type].ins.name and nodes.by[n.type].ins.name.type == "var" and n.type ~= "save" and n.type ~= "saved" then names[n.set.name] = 0 end end
  local vars = {}
  for _, name in ipairs(sorted(names)) do vars[#vars + 1] = "[" .. quote(name) .. "] = 0" end
  for _, type in ipairs { "made", "removed" } do -- make() and remove() call these
    local any = has(type)
    if any then put("function on." .. type .. "(thing)") end
    each(type, function(e, name)
      put(fill(e, "  if thing.kind == $kind then ") .. name .. "({ thing" .. e.id .. " = thing }) end")
    end)
    if any then put("end") end
  end
  put("local function start()")
  depth = 1
  put("var = {" .. (#vars > 0 and " " .. table.concat(vars, ", ") .. " " or "") .. "}")
  put("things, waiting, loops, lists, again = {}, {}, {}, {}, false")
  put("camera = { x = 0, y = 0 }")
  if used.luaFiles then put("added = {}") end
  if used.files then put("running, starting = { true }, { true }") end
  each("start", function(e, name) if first(e) then put(name .. "({})") end end)
  if used.files then put("starting[1] = false") end
  depth = 0
  put("end")
  put("")
  put("return {")
  put("  init = start,")
  put("  update = function()")
  depth = 2
  put("if again then start() end")
  local countAt = #out + 1
  put("") -- countDown, if anything waits
  each("touch", function(e, name) put(("if k.touch() then %s({ x%d = k.touch().x, y%d = k.touch().y }) end"):format(name, e.id, e.id)) end)
  each("press", plain('if k.pressed("$button") then ', " end"))
  each("key", plain("if k.keyPressed($key) then ", " end"))
  each("timer", plain("if k.frame % math.max(1, math.floor($seconds * 20 + 0.5)) == 0 then ", " end"))
  each("frame", plain(""))
  each("hit", function(e, name)
    put(fill(e, "for _, a in ipairs(all($a)) do for _, b in ipairs(all($b)) do"))
    put(("  if not a.gone and not b.gone and touching(a, b) then %s({ one%d = a, other%d = b }) end"):format(name, e.id, e.id))
    put("end end")
  end)
  if used.luaFiles then put('runAdded("update")') end
  if used.loop then put("runLoops()") end
  if used.wait then out[countAt] = "    countDown()" else
    table.remove(out, countAt)
    for line = countAt, #out do blame[line] = blame[line + 1] end
  end
  depth = 0
  put("  end,")
  put("  draw = function()")
  depth = 2
  local drawAt = #out + 1
  local draws = false
  for _, e in ipairs(events) do draws = draws or e.type == "draw" and first(e) end
  if not draws then -- so that a new game shows something
    use { "drawThings" }
    put("g.clear(15)")
    put("drawThings()")
  end
  each("draw", function(_, name) put(name .. "({})") end)
  if used.luaFiles then put('runAdded("draw", g)') end
  if used.three then -- all 3D drawing is collected, and shown at the end
    for line = #out, drawAt, -1 do blame[line + 1] = blame[line] end -- it may have gaps, so not table.insert
    blame[drawAt] = nil
    table.insert(out, drawAt, "    begin3d()")
    put("finish3d()")
  end
  result.gpu = used.three
  depth = 0
  put("  end,")
  put("}")

  local head = {
    "-- Made by KovaLink from " .. source .. ". Change it there: this file is written again every time.",
    "local g = k.g", "local var, things, waiting, loops, lists, again", "local camera = { x = 0, y = 0 }", "local on = {}", "local pictures = {",
  }
  for _, name in ipairs(sorted(d.pictures)) do
    head[#head + 1] = "  [" .. quote(name) .. "] = g.newSprite {"
    for _, row in ipairs(d.pictures[name]) do head[#head + 1] = "    " .. quote(row) .. "," end
    head[#head + 1] = "  },"
  end
  head[#head + 1] = "}"
  head[#head + 1] = "local models = {" -- each { w =, h =, d =, layers from the bottom up, each with rows from the back }
  for _, name in ipairs(sorted(d.models)) do
    local m = d.models[name]
    head[#head + 1] = ("  [%s] = { w = %d, h = %d, d = %d,"):format(quote(name), #m[1][1], #m, #m[1])
    for _, layer in ipairs(m) do
      local rows = {}
      for i, row in ipairs(layer) do rows[i] = quote(row) end
      head[#head + 1] = "    { " .. table.concat(rows, ", ") .. " },"
    end
    head[#head + 1] = "  },"
  end
  head[#head + 1] = "}\n"
  for _, h in ipairs(HELPERS) do if used[h[1]] then head[#head + 1] = h[3] .. "\n" end end
  local top = table.concat(head, "\n") .. "\n"
  local _, above = top:gsub("\n", "\n")
  result.lines = {}
  for line in ipairs(out) do result.lines[above + line] = blame[line] end
  result.code = top .. table.concat(out, "\n") .. "\n"

  local fn, wrong = load(result.code, "=game", "t", {})
  if not fn then
    local line, text = tostring(wrong):match(":(%d+): ([^\n]*)")
    error({ node = result.lines[tonumber(line)], text = text or tostring(wrong) }, 0)
  end
end

-- source: the name of the .link file. lookup: see gather. It can be left out for a file that runs no others.
-- Returns { code =, lines = {line -> node id}, live = {ids that are used}, problem = { file =, node =, text = } or nil,
--   parts = {file name -> its own live, for it and all it runs}, where = function(node id) -> file name, its id there }.
local function compile(d, source, lookup)
  local result = { live = {}, parts = {}, files = { { name = source, first = 0 } } }
  local ok, err = pcall(translate, d, source, result, lookup or function() end)
  function result.where(id)
    for i = #result.files, 1, -1 do
      local file = result.files[i]
      if id > file.first or i == 1 then return file.name, id - file.first end
    end
  end
  for _, file in ipairs(result.files) do result.parts[file.name] = {} end
  for id in pairs(result.live) do
    local file, own = result.where(id)
    result.parts[file][own] = true
  end
  result.live = result.parts[source]
  if not ok then
    if type(err) ~= "table" then error(err, 0) end
    result.problem = err
    if err.node then err.file, err.node = result.where(err.node) end
    err.file = err.file or source
  end
  return result
end

return compile
