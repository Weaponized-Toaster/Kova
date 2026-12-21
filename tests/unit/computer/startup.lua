-- Snake rules, run against a fake console. Prints UNIT PASS or the failure.
local function run()
  local pressed, held, saved, rects = {}, {}, nil, 0
  local g = setmetatable({}, { __index = function(_, n)
    return function() if n == "capture" then return {} elseif n == "printWidth" then return 0 end end
  end })
  local texts = {}
  g.print = function(s) texts[#texts + 1] = s end
  g.textCentre = function(s) texts[#texts + 1] = s end
  local seq = {}
  local k = { g = g, frame = 0, label = function(b) return b end, play = function() end, music = function() end, exit = function() end,
    load = function() end, save = function(t) saved = textutils.unserialise(textutils.serialise(t)) end,
    presses = function() return pressed end, held = function(b) return held[b] end,
    pressed = function(b) for _, p in ipairs(pressed) do if p == b then return true end end end }
  -- Food placement: always the free tile picked by `pick`.
  local pick = 1
  local env = setmetatable({ k = k, math = setmetatable({ random = function() return pick end }, { __index = math }) }, { __index = _G })
  local f = fs.open("/kova/carts/snake/main.lua", "r") local src = f.readAll() f.close()
  local game = assert(load(src, "@snake", "t", env))()
  local function frame(...) pressed = { ... } game.update() pressed = {} texts = {} game.draw(g) end
  local function shows(s) for _, t in ipairs(texts) do if t:find(s, 1, true) then return true end end end
  local function untilDead(max) for i = 1, max do if shows("GAME") or shows("Score:") or shows("New best") then return i end frame() end end
  game.init()
  frame("a")
  assert(not shows("Score:"), "started")
  assert(untilDead(400), "wall kills")
  assert(saved == nil, "no save for score 0")
  -- wrap mode never dies going straight
  frame("b") frame("up") frame("a")
  assert(not untilDead(400), "wrap survives")
  -- reversing is ignored
  frame("left")
  assert(not untilDead(60), "no reverse suicide")
  -- Fresh cart, walls on, food at 12,8, straight ahead: 8 rows of 25, 12 tiles, minus the snake's 4.
  game = assert(load(src, "@snake", "t", env))()
  game.init()
  pick = 8 * 25 + 12 + 1 - 4
  frame("a")
  for i = 1, 30 do frame() end
  assert(not shows("SCORE 0"), "ate food")
  assert(untilDead(200), "died after eating")
  assert(saved and saved.walls and saved.walls >= 1, "best score saved")
  -- Holding A speeds the snake up.
  local function framesToDie(boost)
    pick = 1
    game = assert(load(src, "@snake", "t", env))()
    game.init()
    frame("a")
    held.a = boost
    local n = untilDead(400)
    held.a = nil
    return n
  end
  local slow, fast = framesToDie(false), framesToDie(true)
  -- Both counts include the 16 frames before the game over panel.
  assert(fast - 16 < (slow - 16) * 0.6, "boost: " .. slow .. " vs " .. fast)
end
-- Tunnel Runner, played by a bot: it steers with the four buttons, sees one gate ahead and reacts a quarter second late.
local function tunnel(seed, boost, frames)
  math.randomseed(seed)
  local held, pressed, saved = {}, "a", nil
  local none = function() return 0 end
  local k = { g = setmetatable({}, { __index = function() return none end }), w = 158, h = 114, frame = 0, play = none, music = none,
    exit = none, load = none, save = function(t) saved = t end, label = function(b) return b end,
    held = function(b) return held[b] end, pressed = function(b) return b == pressed end }
  local f = fs.open("/kova/carts/tunnel/main.lua", "r") local src = f.readAll() f.close()
  local game = assert(load(src, "@tunnel", "t", setmetatable({ k = k }, { __index = _G })))()
  game.init()
  game.update()
  pressed = nil
  -- The game keeps its state in local variables; read them the way a debugger would.
  local function peek(fn, want)
    for i = 1, 60 do
      local name, value = debug.getupvalue(fn, i)
      if not name then return nil end
      if name == want then return value end
    end
  end
  local move, blocked = peek(game.update, "move"), peek(game.update, "blocked")
  local waited, last, goal = 0, nil, nil
  for frame = 1, frames do
    if peek(game.update, "state") == "dead" then return frame, peek(game.update, "passed"), saved end
    local gate, ship, distance = peek(move, "gates")[1], peek(game.update, "ship"), peek(move, "distance")
    if gate ~= last then last, waited, goal = gate, 0, nil end
    waited = waited + 1
    if gate and waited > 5 then
      -- Aim for the nearest spot that will be open, with room around it, when the gate arrives.
      if not goal or waited % 5 == 0 then
        local there, nearest = setmetatable({ turn = gate.turn + gate.spin * (gate.s - 1.5 - distance) }, { __index = gate }), 1e9
        goal = nil
        for x = -7, 7 do for y = -7, 7 do
          local px, py = x / 10, y / 10
          local d = (px - ship.x) ^ 2 + (py - ship.y) ^ 2
          if px * px + py * py < 0.5 and d < nearest and not blocked(there, px, py) and not blocked(there, px + 0.1, py)
            and not blocked(there, px - 0.1, py) and not blocked(there, px, py + 0.1) and not blocked(there, px, py - 0.1) then
            goal, nearest = { px, py }, d
          end
        end end
      end
      if goal then
        held.left, held.right = ship.x > goal[1] + 0.05, ship.x < goal[1] - 0.05
        held.up, held.down = ship.y > goal[2] + 0.05, ship.y < goal[2] - 0.05
      end
    end
    held.a = boost
    game.update()
  end
  return nil, peek(game.update, "passed"), saved
end

local function runTunnel()
  -- Doing nothing ends the game, and saves a score.
  local lines = {}
  for _, boost in ipairs { false, true } do
    local survived, gates = 0, 0
    for seed = 1, 10 do
      local died, passed = tunnel(seed, boost, 2400) -- two minutes
      if not died then survived = survived + 1 end
      gates = gates + passed
      sleep(0)
    end
    lines[#lines + 1] = (boost and "boost" or "normal") .. ": " .. survived .. "/10 lasted 2 minutes, " .. gates / 10 .. " gates each"
    if not boost then assert(survived >= 9, lines[1]) end
  end
  return table.concat(lines, "\n")
end

local ok, err = pcall(run)
if ok then ok, err = pcall(runTunnel) end
term.clear() term.setCursorPos(1, 1)
if ok then print(err) end
print(ok and "UNIT PASS" or "UNIT FAIL " .. tostring(err))
