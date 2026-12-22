-- KovaLink without its screen: every node becomes Lua that works. Prints LINK PASS or the failure.
package.path = package.path .. ";/kova/?.lua"
local doc = require "dev.link.doc"
local nodes = require "dev.link.nodes"
local compile = require "dev.link.compile"
local verify = require "verify"
local gfx = require "gfx"

local function is(got, want, what) if got ~= want then error(("%s: got %q, want %q"):format(what, tostring(got), tostring(want)), 2) end end
local function read(name) local f = assert(fs.open(name, "r")) local s = f.readAll() f.close() return s end
local function new() return assert(doc.open("{ kovalink = 1 }")) end

local pressed, held, saved, tap = {}, {}, nil, nil
-- A GPU that only counts what it is given: { cards, colours, frames }.
local drawn3d
local function fakeGpu()
  drawn3d = { cards = 0, colours = {}, frames = 0, corners = {} }
  local function view()
    local v = {}
    for _, name in ipairs { "glFrustum", "glDirLight", "glBegin", "glEnd", "clear" } do v[name] = function() end end
    function v.glColor(c) drawn3d.colours[#drawn3d.colours + 1] = c end
    function v.glVertex(x, y, z) drawn3d.corners[#drawn3d.corners + 1] = { x, y, z } end
    function v.render() drawn3d.frames = drawn3d.frames + 1 end
    return v
  end
  return { w = 316, h = 228, view = view }
end
local others, luas = {}, {} -- the game's other files: [name] = a document, or what a Lua file returns
local function lookup(name) return others[name] or luas[name] and true end
local function play(d)
  local r = compile(d, "main.link", lookup)
  if r.problem then error("did not compile: " .. r.problem.text .. " (" .. tostring(r.problem.node) .. ")", 2) end
  is(#verify.check { ["main.lua"] = r.code, ["main.link"] = d:text() }, 0, "warnings")
  local k = { w = 158, h = 114, frame = 0, g = setmetatable({}, { __index = gfx }), gpu = fakeGpu(), exit = function() end, play = function(t) assert(t[1][2]) end,
    pressed = function(b) return pressed[b] end, held = function(b) return held[b] end, keyPressed = function(b) return pressed[b] end,
    keyHeld = function(b) return held[b] end, touch = function() return tap end, load = function() return saved end, save = function(t) saved = t end,
    include = function(name) return luas[name]() end }
  local env = setmetatable({ k = k, print = nil }, { __index = _G })
  local peek = r.code:gsub("return {\n", "return { peek = function() return var, things end,\n", 1)
  -- the first match may be inside a helper, so use the last one
  local at = 0
  while r.code:find("\nreturn {\n", at + 1, true) do at = r.code:find("\nreturn {\n", at + 1, true) end
  peek = r.code:sub(1, at) .. "return { peek = function() return var, things end,\n" .. r.code:sub(at + 10)
  local game = assert(load(peek, "@main.lua", "t", env))()
  game.init()
  return function(frames)
    for _ = 1, frames or 1 do k.frame = k.frame + 1 game.update() game.draw(gfx) end
    return game.peek()
  end, r
end
local function problem(d) local r = compile(d, "main.link", lookup) return r.problem and r.problem.text or "none", r.problem and r.problem.node end

local function run()
  -- the starter games: the file reads back as it was, and they play
  for _, name in ipairs { "player", "example" } do
    local source = read("/kova/dev/link/" .. name .. ".link")
    local d = assert(doc.open(source))
    is(d:text(), source, name .. " reads back the same")
    local step, r = play(d)
    for _, n in ipairs(d.nodes) do assert(r.live[n.id] or n.type == "remark", name .. ": node " .. n.id .. " is unused") end
    held.right = true
    local _, things = step(5)
    is(things[1].x, name == "player" and 85 or 93, name .. " moves") held.right = nil
    if name == "example" then
      math.randomseed(1)
      local var
      for _ = 1, 400 do
        var, things = step()
        held.left, held.right = nil, nil
        if things[2] then held[things[2].x < things[1].x + 3 and "left" or "right"] = true end
      end
      assert(var.score > 5, "catches stars: " .. var.score)
      held = { left = true }
      for _ = 1, 3000 do var = step() if var.score == 0 then break end end
      is(var.score, 0, "starts again after three misses") held = {}
    end
  end

  -- an empty game has nothing in it, and still runs
  local source = read("/kova/dev/link/empty.link")
  local empty = assert(doc.open(source))
  is(empty:text(), source, "empty reads back the same")
  is(#empty.nodes, 0, "an empty game has no nodes")
  is(next(empty.pictures), nil, "an empty game has no pictures")
  play(empty)(3)

  -- every step and value, one by one, with what it starts with
  for _, def in ipairs(nodes.list) do
    local d = new()
    d.pictures.dot = { "55", "55" }
    d.models.cube = { { "5" } }
    local a, m, e = d:add("start", 0, 0), d:add("make", 0, 5), d:add("make", 0, 10)
    m.set.picture, e.set.kind, e.set.picture = "dot", "enemy", "dot"
    d:connect(a, "then", m, "flow") d:connect(m, "then", e, "flow")
    local b = d:add("called", 0, 20) -- so that Call has something to call
    if def.type ~= "called" then
      local n = d:add(def.type, 0, 30)
      if n.set.picture == "" then n.set.picture = "dot" end
      if n.set.model == "" then n.set.model = "cube" end
      if n.set.file == "" then n.set.file, others["other.link"] = "other.link", new() end
      local all = def.ins.sound or def.ins.op or def.ins.ways
      for _, choice in ipairs(all and all.choices or { false }) do
        if choice then n.set[all.key] = choice end
        if def.step then
          d:connect(def.draws and d:add("draw", 0, 40) or d:add("frame", 0, 40), "then", n, "flow")
        elseif def.outs[1] and not def.event then
          local s = d:add("set", 9, 9)
          d:connect(d:add("frame", 0, 40), "then", s, "flow")
          d:connect(n, def.outs[1].key, s, "value")
        end
        play(d)(3)
      end
    end
    is(assert(doc.open(d:text())):text(), d:text(), def.type .. " saves")
    is(b.type, "called", "")
    assert(#def.about <= 49, def.title .. " explains itself too long: " .. #def.about)
    assert(#def.title <= 24, def.title .. " is too long")
  end

  -- steps that several wires lead to, waiting, repeating, blocks with a value
  local d = new()
  local start, rep, call, block, change = d:add("start", 0, 0), d:add("repeat", 1, 0), d:add("call", 2, 0), d:add("called", 0, 9), d:add("change", 1, 9)
  local wait, late, iff = d:add("wait", 3, 0), d:add("change", 4, 0), d:add("if", 5, 0)
  rep.set.times, late.set.name, late.set.by, wait.set.seconds, iff.set.test = 4, "late", 5, 0.5, false
  d:connect(start, "then", rep, "flow") d:connect(rep, "each", call, "flow") d:connect(rep, "count", call, "value")
  d:connect(block, "then", change, "flow") d:connect(block, "value", change, "by")
  d:connect(rep, "then", wait, "flow") d:connect(wait, "later", late, "flow") d:connect(wait, "then", iff, "flow")
  d:connect(iff, "no", late, "flow") d:connect(iff, "yes", late, "flow")
  local step = play(d)
  local var = step(5) is(var.score, 10, "repeat, call and value") is(var.late, 5, "if no")
  var = step(10) is(var.late, 10, "later")
  is(#d:copy { [rep.id] = true, [call.id] = true }, 2, "copy")
  local ids = d:put(d:copy { [rep.id] = true, [call.id] = true }, 1, 1)
  local count = 0
  for id in pairs(ids) do count = count + 1 assert(d.by[id].type ~= "repeat" or ids[d.by[id].to.each], "copies keep their wires") end
  is(count, 2, "copies")

  -- Repeat until: a round every frame, until its arrow is set off; from another event or from its own steps
  for _, own in ipairs { false, true } do
    d = new()
    local go, loop, tick, after, stop = d:add("start", 0, 0), d:add("until", 9, 0), d:add("change", 19, 0), d:add("change", 19, 9), d:add("press", 0, 9)
    after.set.name = "done"
    d:connect(go, "then", loop, "flow") d:connect(loop, "each", tick, "flow") d:connect(loop, "then", after, "flow")
    is(d:canConnect(stop, "then", loop, "until"), true, "until takes white wires")
    if own then
      local iff, cmp, get = d:add("if", 29, 0), d:add("compare", 20, 5), d:add("get", 20, 9)
      cmp.set.op, cmp.set.b = ">=", 7
      d:connect(get, "value", cmp, "a") d:connect(cmp, "value", iff, "test")
      d:connect(tick, "then", iff, "flow") d:connect(iff, "yes", loop, "until")
    else d:connect(stop, "then", loop, "until") end
    is(assert(doc.open(d:text())):text(), d:text(), "until is saved")
    local copy, all = new(), {}
    for _, n in ipairs(d.nodes) do all[n.id] = true end
    copy:put(d:copy(all), 0, 0)
    step = play(copy)
    var = step(5) is(var.score, 5, "rounds") is(var.done, 0, "not done yet")
    if own then
      var = step(5) is(var.score, 7, "stops itself")
    else
      pressed.a = true var = step() pressed.a = nil
      is(var.score, 5, "stops at once") var = step(5) is(var.score, 5, "stays stopped")
    end
    is(var.done, 1, "goes on once")
    d:remove { [loop.id] = true } is(problem(d), "none", "without the loop")
  end
  d = new() -- drawing inside it can't work, even from When drawing
  local dr, un, bx = d:add("draw", 0, 0), d:add("until", 0, 0), d:add("box", 0, 0)
  d:connect(dr, "then", un, "flow") d:connect(un, "each", bx, "flow") is(problem(d), "This only works in When drawing.", "drawing in a loop")

  -- lists: a tail like Snake's, with new places at the start and the oldest taken off the end
  d = new()
  local tick, add, cut, each, sum, item, len, find, setit = d:add("frame", 0, 0), d:add("additem", 0, 0), d:add("removeitem", 0, 0), d:add("eachitem", 0, 0),
    d:add("change", 0, 0), d:add("item", 0, 0), d:add("length", 0, 0), d:add("finditem", 0, 0), d:add("setitem", 0, 0)
  local secs, many, first, last, where = d:add("seconds", 0, 0), d:add("set", 0, 0), d:add("set", 0, 0), d:add("set", 0, 0), d:add("set", 0, 0)
  add.set.list, add.set.where, cut.set.list, cut.set.number, each.set.list, sum.set.name = "tail", "start", "tail", -1, "tail", "sum"
  many.set.name, first.set.name, last.set.name, where.set.name = "many", "first", "last", "where"
  item.set.list, len.set.list, find.set.list, find.set.value, setit.set.list, setit.set.number, setit.set.value = "tail", "tail", "tail", 3, "tail", -1, 99
  d:connect(tick, "then", add, "flow") d:connect(secs, "value", add, "value")
  local iff, cmp, lenB = d:add("if", 0, 0), d:add("compare", 0, 0), d:add("length", 0, 0)
  lenB.set.list, cmp.set.op, cmp.set.b = "tail", ">", 3
  d:connect(lenB, "value", cmp, "a") d:connect(cmp, "value", iff, "test")
  d:connect(add, "then", iff, "flow") d:connect(iff, "yes", cut, "flow") d:connect(iff, "then", each, "flow")
  d:connect(each, "each", sum, "flow") d:connect(each, "item", sum, "by") sum.to = {}
  d:connect(each, "then", many, "flow") d:connect(len, "value", many, "value")
  d:connect(many, "then", first, "flow") d:connect(item, "value", first, "value")
  d:connect(first, "then", where, "flow") d:connect(find, "value", where, "value")
  d:connect(where, "then", setit, "flow") d:connect(setit, "then", last, "flow")
  local lastItem = d:add("item", 0, 0) lastItem.set.list, lastItem.set.number = "tail", -1 d:connect(lastItem, "value", last, "value")
  step = play(d)
  var = step(100)
  is(var.many, 3, "the tail stays 3 long") is(var.first, 5, "newest first") is(var.where, 0, "3 is gone") is(var.last, 99, "change the last")
  var = step(1) is(var.where, 0, "find")
  assert(var.sum > 0, "for each item adds them up")
  d = new()
  local get, set = d:add("item", 0, 0), d:add("set", 0, 0)
  get.set.list, get.set.number = "none", 5
  d:connect(d:add("start", 0, 0), "then", set, "flow") d:connect(get, "value", set, "value") set.set.name = "x"
  is(play(d)().x, 0, "an empty place is 0")

  -- falling until standing on something, with the sides of Are they touching?
  d = new()
  d.pictures.box = { "5555", "5555", "5555", "5555" }
  d.pictures.floor = { ("5"):rep(16) }
  local go, me, ground = d:add("start", 0, 0), d:add("make", 0, 0), d:add("make", 0, 0)
  me.set.picture, me.set.x, me.set.y = "box", 20, 10
  ground.set.kind, ground.set.picture, ground.set.x, ground.set.y = "ground", "floor", 10, 50
  d:connect(go, "then", me, "flow") d:connect(me, "then", ground, "flow")
  local fall, touch, iff, record = d:add("move", 0, 0), d:add("touching", 0, 0), d:add("if", 0, 0), d:add("set", 0, 0)
  fall.set.x, fall.set.y, touch.set.other, record.set.name = 0, 1.5, "ground", "y"
  d:connect(d:add("frame", 0, 0), "then", iff, "flow") d:connect(touch, "down", iff, "test") d:connect(iff, "no", fall, "flow")
  local where = d:add("prop", 0, 0) where.set.name = "y"
  d:connect(iff, "then", record, "flow") d:connect(where, "value", record, "value")
  for _, side in ipairs { "up", "left", "right", "value" } do
    local s = d:add("set", 0, 0) s.set.name = side
    d:connect(touch, side, s, "value") d:connect(record, "then", s, "flow") record = s
  end
  var = play(assert(doc.open(d:text())))(60)
  assert(var.y >= 46 and var.y <= 46.5, "stands on the floor: " .. var.y)
  is(var.value, true, "touching") is(var.up, false, "not up") is(var.left, false, "not left") is(var.right, false, "not right")

  -- things being made and removed are events; flipping; moving the camera
  d = new()
  d.pictures.p = { "5f", "ff" }
  local go, mk, made, gone, rm, count, minus = d:add("start", 0, 0), d:add("make", 0, 0), d:add("made", 0, 0), d:add("removed", 0, 0), d:add("remove", 0, 0), d:add("change", 0, 0), d:add("change", 0, 0)
  mk.set.kind, mk.set.picture, mk.set.x, mk.set.y, made.set.kind, gone.set.kind, rm.set.thing = "enemy", "p", 20, 30, "enemy", "enemy", "enemy"
  count.set.name, minus.set.name = "made", "gone"
  d:connect(go, "then", mk, "flow") d:connect(made, "then", count, "flow") d:connect(gone, "then", minus, "flow")
  local fl, cam = d:add("flip", 0, 0), d:add("camera", 0, 0)
  fl.set.thing, cam.set.by = "enemy", 10
  d:connect(made, "thing", fl, "thing") d:connect(count, "then", fl, "flow")
  local press = d:add("press", 0, 0)
  d:connect(press, "then", rm, "flow") d:connect(d:add("start", 0, 0), "then", cam, "flow")
  step = play(d)
  var = step(1) is(var.made, 1, "made") is(var.gone, 0, "not gone yet")
  local buf = gfx.picture()
  is(buf[30 * 158 + 10 + 1], 15, "flipped and moved left by the camera") is(buf[30 * 158 + 11 + 1], 5, "")
  pressed.a = true var = step(1) pressed.a = nil is(var.gone, 1, "removed")
  var = step(1) is(var.gone, 1, "once")

  -- a Repeat waits for a Wait in its steps before it goes round again, and before it goes on
  d = new()
  local go, rep, count, wt, done, fin = d:add("start", 0, 0), d:add("repeat", 0, 0), d:add("change", 0, 0), d:add("wait", 0, 0), d:add("change", 0, 0), d:add("set", 0, 0)
  rep.set.times, count.set.name, wt.set.seconds, done.set.name, fin.set.name, fin.set.value = 3, "count", 0.5, "done", "finished", 1
  d:connect(go, "then", rep, "flow") d:connect(rep, "each", count, "flow") d:connect(count, "then", wt, "flow")
  d:connect(wt, "later", done, "flow") d:connect(rep, "then", fin, "flow")
  step = play(d)
  var = step(1) is(var.count, 1, "one round") is(var.finished, 0, "not yet")
  var = step(14) is(var.count, 2, "the second round after the wait") is(var.done, 1, "")
  var = step(25) is(var.count, 3, "three rounds") is(var.done, 3, "every wait done") is(var.finished, 1, "then it goes on")
  var = step(40) is(var.count, 3, "and stops")
  -- with no Wait, it is all done at once
  wt.to = {} d:connect(count, "then", d:add("frame", 0, 0) and done, "flow")
  var = play(d)(1) is(var.count, 3, "at once") is(var.finished, 1, "")
  -- Repeat until too
  d = new()
  local loopy, n, w2 = d:add("until", 0, 0), d:add("change", 0, 0), d:add("wait", 0, 0)
  n.set.name, w2.set.seconds = "n", 0.25
  d:connect(d:add("start", 0, 0), "then", loopy, "flow") d:connect(loopy, "each", n, "flow") d:connect(n, "then", w2, "flow")
  var = play(d)(21)
  assert(var.n >= 3 and var.n <= 5, "Repeat until waits too: " .. var.n)

  -- 3D: things made from models, the sky, only the faces the camera can see, and touching in depth
  local function crates(z)
    d = new()
    d.models.crate = { { "55", "55" }, { "55", "55" } } -- two layers of 2 by 2
    local go, a, b = d:add("start", 0, 0), d:add("make3d", 0, 0), d:add("make3d", 0, 0)
    a.set.model, b.set.kind, b.set.model, b.set.z = "crate", "enemy", "crate", z
    d:connect(go, "then", a, "flow") d:connect(a, "then", b, "flow")
    local drawE, sky, all3 = d:add("draw", 0, 0), d:add("clear", 0, 0), d:add("draw3d", 0, 0)
    sky.set.colour = 3
    d:connect(drawE, "then", sky, "flow") d:connect(sky, "then", all3, "flow")
    local touch, hit, front = d:add("touching", 0, 0), d:add("set", 0, 0), d:add("set", 0, 0)
    touch.set.other, hit.set.name, front.set.name = "enemy", "hit", "up"
    d:connect(d:add("frame", 0, 0), "then", hit, "flow") d:connect(touch, "value", hit, "value")
    d:connect(hit, "then", front, "flow") d:connect(touch, "up", front, "value")
    return play(d)(1)
  end
  var = crates(20)
  is(var.hit, false, "far apart in depth")
  is(compile(d, "main.link").gpu, true, "it needs a GPU")
  is(drawn3d.colours[1], 0x6EC6FF, "Fill the screen colours the sky")
  is(#drawn3d.colours, 5, "the sky, and the front of each crate in two rows")
  is(drawn3d.frames, 1, "")
  var = crates(6) is(var.hit, true, "inside each other") is(var.up, false, "")
  var = crates(7) is(var.hit, true, "face to face") is(var.up, false, "touching in front isn't up")
  var = crates(7.01) is(var.hit, false, "apart")

  -- mistakes name the node
  d = new()
  d.pictures.p = { "55", "55" }
  local mk2, sp = d:add("make", 0, 0), d:add("setprop", 0, 0)
  mk2.set.picture, sp.set.name, sp.set.value = "p", "picture", "pp"
  d:connect(d:add("start", 0, 0), "then", mk2, "flow") d:connect(mk2, "then", sp, "flow")
  is(problem(d), 'There is no picture called "pp".', "a picture name typed wrong in Set its")
  sp.set.value = "p" is(problem(d), "none", "the right one")
  sp.set.name, sp.set.value = "size", 2 is(problem(d), "none", "other things aren't pictures")
  d = new()
  local f, box = d:add("frame", 0, 0), d:add("box", 5, 0)
  d:connect(f, "then", box, "flow")
  local text, id = problem(d) is(text, "This only works in When drawing.", "drawing") is(id, box.id, "its node")
  f.to = {} is(problem(d), "none", "unused nodes don't matter")
  local move = d:add("move", 0, 0)
  d:connect(f, "then", move, "flow")
  is(problem(d), 'Nothing makes a "player". Use Make a thing.', "typing mistakes in kinds")
  d:connect(move, "then", move, "flow") is(problem(d), "This goes round in a circle. Try Repeat.", "circle")
  move.to = {}
  local m = d:add("make", 0, 20)
  d:connect(m, "thing", move, "thing") is(problem(d), 'Put "Make a thing" before this on the wire.', "too early")
  d:connect(f, "then", m, "flow") is(problem(d), "Choose a picture.", "picture") d.pictures.p, m.set.picture = { "5" }, "p"
  d:connect(m, "then", move, "flow") is(problem(d), "none", "fixed")
  local other = d:add("start", 0, 0) d:connect(other, "then", move, "flow")
  is(problem(d), 'Put "Make a thing" before this on the wire.', "another way in skips it")
  other.to = {} is(problem(d), "none", "fixed again")
  local sum = d:add("math", 0, 0) d:connect(sum, "value", sum, "a") d:connect(sum, "value", move, "x")
  is(problem(d), "This value needs itself.", "value circle")
  sum.from = {}
  local lua = d:add("lua", 0, 0) d:connect(move, "then", lua, "flow")
  for code, want in pairs { ["x = = 1"] = false, ["var.score = 7 % 4 -- $a @b %1"] = true, ["if x then"] = false } do
    lua.set.code = code
    text, id = problem(d)
    is(text == "none", want, code) if not want then is(id, lua.id, "the Lua node") end
  end
  lua.set.code = "var.score = 7 % 4 -- $a @b %1" is(play(d)().score, 3, "own Lua")

  -- a crash leads back to its node
  d = new()
  local make, gone
  f, make, gone, move = d:add("start", 0, 0), d:add("make", 0, 0), d:add("remove", 0, 0), d:add("move", 0, 0)
  d.pictures.p, make.set.picture = { "5" }, "p"
  d:connect(f, "then", make, "flow") d:connect(make, "then", gone, "flow") d:connect(gone, "then", move, "flow")
  local r = compile(d, "x")
  local ok, err = pcall(play, d) assert(not ok, "should crash")
  local line = tonumber(err:match("main.lua:(%d+):")) is(line and r.lines[line], move.id, "crash: " .. err)

  -- odd text is safe, and strange files are refused
  d = new()
  local set = d:add("set", 0, 0)
  d:connect(d:add("start", 0, 0), "then", set, "flow")
  for _, odd in ipairs { '"]] .. x', "a\\", "end", "$a @x %d %%", "my score", "\\n", "'" } do
    set.set.name, set.set.value = odd, odd
    is(play(assert(doc.open(d:text())))()[odd], odd, "text " .. odd)
  end
  for _, bad in ipairs { "", "junk", "{}", "{ kovalink = 2 }", "{ kovalink = 1, nodes = { { type = \"no\", id = 1 } } }", "{ kovalink = 1, x = os.exit() }" } do
    assert(not doc.open(bad), "accepts " .. bad)
  end
  assert(doc.open('{ kovalink = 1, nodes = { { id = 1, type = "set", to = { ["then"] = 9 }, from = { value = { 5, "x" } }, set = { name = 4 } } } }'), "leaves out bad wires")

  -- undo and redo
  d = new()
  for i = 1, 5 do d:mark() d:add("set", i, 0) end
  local full = d:text()
  for _ = 1, 5 do d:undo() end is(#d.nodes, 0, "undo") for _ = 1, 9 do d:redo() end is(d:text(), full, "redo")

  -- a file that runs others: they join in once they are run, and share everything
  others = {}
  d = new()
  local main, go, press, again = d:add("start", 0, 0), d:add("runfile", 1, 0), d:add("press", 0, 9), d:add("runfile", 1, 9)
  local hero = d:add("make", 2, 0)
  d.pictures.hero, hero.set.picture = { "55", "55" }, "hero"
  go.set.file, again.set.file = "one.link", "two.link"
  d:connect(main, "then", hero, "flow") d:connect(hero, "then", go, "flow") d:connect(press, "then", again, "flow")
  local one, two = new(), new()
  local s1, c1, f1, m1 = one:add("start", 0, 0), one:add("change", 1, 0), one:add("frame", 0, 9), one:add("move", 1, 9) -- moves main's player
  local e1, r1, call1 = one:add("start", 0, 20), one:add("runfile", 1, 20), one:add("call", 2, 20)
  c1.set.name, r1.set.file, call1.set.name = "ones", "main.link", "in two" -- back to main, which must not go round for ever
  one:connect(s1, "then", c1, "flow") one:connect(f1, "then", m1, "flow") one:connect(e1, "then", r1, "flow") one:connect(r1, "then", call1, "flow")
  local s2, c2, f2, t2, b2, bc2 = two:add("start", 0, 0), two:add("change", 1, 0), two:add("frame", 0, 9), two:add("change", 1, 9), two:add("called", 0, 20), two:add("change", 1, 20)
  local mk2, on2, onc2 = two:add("make", 2, 0), two:add("made", 0, 30), two:add("change", 1, 30)
  c2.set.name, t2.set.name, bc2.set.name, onc2.set.name = "twos", "ticks", "blocks", "coins"
  b2.set.name = "in two"
  mk2.set.kind, mk2.set.picture, on2.set.kind = "coin", "hero", "coin" -- with main's picture
  two:connect(s2, "then", c2, "flow") two:connect(c2, "then", mk2, "flow") two:connect(f2, "then", t2, "flow")
  two:connect(b2, "then", bc2, "flow") two:connect(on2, "then", onc2, "flow")
  others["one.link"], others["two.link"] = one, two
  local step2, r2 = play(d)
  local var, things = step2(4)
  is(var.ones, 1, "one.link started") is(things[1].x, 79, "it moves main's player") is(#things, 1, "one player")
  is(var.blocks, 1, "a block in another file") is(var.twos, 0, "two.link has not started") is(var.ticks, 0, "its frames wait")
  pressed.a = true var, things = step2(1) pressed.a = false
  var, things = step2(2)
  is(var.twos, 1, "two.link started") is(var.ticks, 3, "its frames run") is(things[2].kind, "coin", "its thing") is(var.coins, 1, "it saw its coin")
  pressed.a = true var = step2(1) pressed.a = false
  is(var.twos, 2, "run again: it starts again") is(var.ticks, 4, "but its frames run once each")
  assert(r2.parts["two.link"][c2.id] and r2.parts["one.link"][m1.id] and r2.live[hero.id] and not r2.live[99], "live, file by file")
  others["two.link"].pictures.hero = { "4" }
  local r = compile(d, "main.link", lookup)
  is(r.problem.text, 'main.link has another picture called "hero". Rename one.', "two pictures") is(r.problem.file, "two.link", "where")
  two.pictures.hero = nil
  mk2.set.picture = "nope"
  r = compile(d, "main.link", lookup)
  is(r.problem.file .. r.problem.node, "two.link" .. mk2.id, "a mistake in another file")
  mk2.set.picture = "hero"
  local broken = two:add("lua", 3, 0)
  two:connect(mk2, "then", broken, "flow")
  broken.set.code = 'error("oops")'
  step2, r2 = play(d) step2(1)
  pressed.a = true
  ok, err = pcall(step2, 1)
  pressed.a = false
  local file, id = r2.where(r2.lines[tonumber(err:match("main.lua:(%d+):"))])
  is(file .. id, "two.link" .. broken.id, "a crash in another file: " .. err)
  broken.set.code = 'shell.run("setup.link")'
  r = compile(d, "main.link", lookup)
  is(r.problem.text, "Games have no shell. Use Run a file.", "shell")
  others = {}
  is(problem(d), "one.link: there is no such file.", "a missing file")
  go.set.file = "" is(problem(d), "Choose a file.", "no file")

  -- a dark Run a file: nothing of that file runs
  d, one = new(), new()
  d:add("runfile", 0, 0).set.file = "one.link"
  c1 = one:add("change", 1, 0)
  one:connect(one:add("frame", 0, 0), "then", c1, "flow")
  others["one.link"] = one
  is(play(d)(3).score, 0, "a file that nothing runs")

  -- Lua files: a plain one, and one like a game
  local did = {}
  luas["a.lua"] = function() did.a = (did.a or 0) + 1 end
  luas["b.lua"] = function()
    return { init = function() did.init = true end, update = function() did.update = (did.update or 0) + 1 end, draw = function(g) did.draw = g end }
  end
  d = new()
  local a, b = d:add("runfile", 1, 0), d:add("runfile", 2, 0)
  a.set.file, b.set.file = "a.lua", "b.lua"
  d:connect(d:add("start", 0, 0), "then", a, "flow") d:connect(a, "then", b, "flow")
  play(d)(3)
  assert(did.a == 1 and did.init and did.update == 3 and did.draw, "Lua files run")
  others, luas = {}, {}

  -- a big game stays quick
  d = assert(doc.open(read("/kova/dev/link/example.link")))
  local all = {}
  for _, n in ipairs(d.nodes) do all[n.id] = true end
  local copy = d:copy(all)
  for i = 1, 9 do d:put(copy, 0, i * 50) end
  local began = os.epoch("utc")
  local big = compile(d, "x") assert(not big.problem) d:text()
  return #d.nodes .. " nodes, " .. os.epoch("utc") - began .. " ms"
end

local ok, err = pcall(run)
term.clear() term.setCursorPos(1, 1)
print(ok and "LINK PASS " .. err or "LINK FAIL " .. tostring(err))
