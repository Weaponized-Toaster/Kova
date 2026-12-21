-- Tunnel Runner for Kova: a 3D game that works on both kinds of screen.
-- The scene is a list of flat shapes, worked out here and drawn furthest first. On a GPU screen the GPU fills them
-- at full resolution; on an Advanced Monitor they are filled one row at a time.
local g = k.g
local sin, cos, floor, max, min, pi = math.sin, math.cos, math.floor, math.max, math.min, math.pi

local WHITE, SILVER, CYAN, GOLD, BG = 0, 8, 9, 14, 15
local SIDES = 8          -- the tunnel is an octagon, one unit from middle to corner
local RING = 1.6         -- length of a tunnel piece
local FAR = 25           -- how far you can see; less on an Advanced Monitor
local SHIP = 1.5         -- how far the ship is ahead of the camera
local REACH = 0.72       -- how far the ship can get from the middle
local BACKGROUND = 0x0E1022

local THUD = { { 0, "basedrum", 4, 1.5 }, { 0, "didgeridoo", 8, 1.5 }, { 4, "didgeridoo", 3, 1.5 }, { 2, "snare", 4, 1 } }
local PASS = { { 0, "hat", 16, 0.6 } }
local BOOST = { { 0, "bit", 8, 0.7 }, { 1, "bit", 13, 0.7 }, { 2, "bit", 18, 0.7 } }
local MUSIC = {}
for i, p in ipairs { 6, 6, 18, 6, 9, 9, 21, 9, 4, 4, 16, 4, 11, 11, 23, 11 } do
  MUSIC[#MUSIC + 1] = { (i - 1) * 4, "bass", p, 0.7 }
  if i % 4 == 1 then MUSIC[#MUSIC + 1] = { (i - 1) * 4, "basedrum", 6, 0.7 } end
  if i % 4 == 3 then MUSIC[#MUSIC + 1] = { (i - 1) * 4, "hat", 12, 0.5 } end
end

---------------------------------------------------------------- colours

-- The tunnel's two colours change as you go.
local THEMES = { { 0x4458FF, 0xA030F0 }, { 0x10A8C8, 0x3050E0 }, { 0x20C080, 0x1078B0 }, { 0xD03090, 0x6030D0 } }
local materials = { a = 0, b = 0, gate = 0xFF8A30, edge = 0xFFE070, hull = 0xE8ECFF, wing = 0xF0406A, flame = 0x60F0FF, glow = 0x60F0FF }
-- An Advanced Monitor has 16 colours, so each material gets a few steps from bright to dark.
-- 0, 8, 9, 11 and 15 keep their usual colours, because Kova's pause menu uses them.
local STEPS = { a = { 1, 2, 3, 15 }, b = { 4, 5, 6, 15 }, gate = { 7, 10, 12 }, edge = { 14, 7, 10, 12 }, hull = { 0, 8 },
  wing = { 13 }, flame = { 9 }, glow = { 9, 1, 2, 3, 15 } }
local LEVELS = { 0.9, 0.55, 0.28 }

local function mix(from, to, t)
  t = max(0, min(1, t))
  local r1, g1, b1 = floor(from / 65536), floor(from / 256) % 256, from % 256
  local r2, g2, b2 = floor(to / 65536), floor(to / 256) % 256, to % 256
  return floor(r1 + (r2 - r1) * t) * 65536 + floor(g1 + (g2 - g1) * t) * 256 + floor(b1 + (b2 - b1) * t)
end

local lastTheme
local function setTheme(distance)
  local at = distance / 150
  local step = floor(at % 1 * 40) -- change over the first quarter, then stay
  local now = floor(at) * 40 + min(step, 10)
  if now == lastTheme then return end
  lastTheme = now
  local old, new = THEMES[(floor(at) - 1) % #THEMES + 1], THEMES[floor(at) % #THEMES + 1]
  materials.a, materials.b = mix(old[1], new[1], step / 10), mix(old[2], new[2], step / 10)
  local palette = { [13] = materials.wing, [14] = materials.edge }
  for _, name in ipairs { "a", "b", "gate" } do
    for i, level in ipairs(LEVELS) do palette[STEPS[name][i]] = mix(BACKGROUND, materials[name], level) end
  end
  g.palette(palette)
end

---------------------------------------------------------------- drawing shapes

local view, W, H, zoom
local shapes = 0

-- p: x1, y1, x2, y2, ... on screen, going round a shape without dents. level: 0 is lost in the dark, 1 is bright.
local function fillGpu(p, material, level)
  -- Each shape is a flat card facing the camera, a little nearer than the one before. That way the GPU's
  -- light always shines straight at it, and the colour comes out exactly as asked.
  shapes = shapes + 1
  local z = 60 - shapes * 0.05
  local area = 0
  for i = 1, #p, 2 do
    local x2, y2 = p[i + 2] or p[1], p[i + 3] or p[2]
    area = area + p[i] * y2 - x2 * p[i + 1]
  end
  local function corner(i)
    view.glVertex((p[i] * 2 / W - 1) * z * W / H, (p[i + 1] * 2 / H - 1) * z, z)
  end
  view.glColor(mix(BACKGROUND, materials[material], level))
  for i = 3, #p - 3, 2 do
    corner(1)
    if area > 0 then corner(i + 2) corner(i) else corner(i) corner(i + 2) end
  end
end

local function fillMonitor(p, material, level)
  local steps = STEPS[material]
  local colour = steps[min(#steps, floor((1 - level) * #steps) + 1)]
  local top, bottom = p[2], p[2]
  for i = 4, #p, 2 do top, bottom = min(top, p[i]), max(bottom, p[i]) end
  for y = max(0, floor(top + 0.5)), min(H - 1, floor(bottom - 0.5)) do
    local middle, left, right = y + 0.5, 1e9, -1e9
    local x1, y1 = p[#p - 1], p[#p]
    for i = 1, #p, 2 do
      local x2, y2 = p[i], p[i + 1]
      if (y1 <= middle) ~= (y2 <= middle) then
        local x = x1 + (middle - y1) / (y2 - y1) * (x2 - x1)
        if x < left then left = x end
        if x > right then right = x end
      end
      x1, y1 = x2, y2
    end
    local x = floor(left + 0.5)
    if right > 0 and left < W then g.rect(x, y, floor(right + 0.5) - x, 1, colour) end
  end
end

local fill

---------------------------------------------------------------- the world

local best = 0
local state, distance, speed, score, passed, deadFor, newBest, boosting
local ship, camera, gates, nextGate, shards, shake

-- The middle of the tunnel, a distance along it.
local function middle(s) return 2.4 * sin(s * 0.075) + 1.1 * sin(s * 0.13 + 1), 1.9 * cos(s * 0.062) + 0.9 * sin(s * 0.11) end

local cameraX, cameraY, slopeX, slopeY
local function placeCamera()
  cameraX, cameraY = middle(distance)
  local x, y = middle(distance + 0.1)
  slopeX, slopeY = (x - cameraX) * 10, (y - cameraY) * 10
end

-- x, y: from the tunnel's middle. z: in front of the camera. y goes down, like everything on screen.
local function project(x, y, z)
  local mx, my = middle(distance + z)
  x = x + mx - cameraX - slopeX * z - camera.x
  y = y + my - cameraY - slopeY * z - camera.y
  return W / 2 + x / z * zoom + shake * W * 0.02, H / 2 + y / z * zoom
end

local function fog(z) return max(0, 1 - z / FAR) ^ 1.6 end

local function drawTunnel(from, to)
  -- Rings of corners from near to far, then the pieces between them from far to near.
  local rings = {}
  local function ring(z, number)
    local r = { z = z, number = number }
    for i = 0, SIDES - 1 do
      local angle = (i + 0.5) * 2 * pi / SIDES
      r[i * 2 + 1], r[i * 2 + 2] = project(cos(angle), sin(angle), z)
    end
    rings[#rings + 1] = r
  end
  local number = floor((distance + from) / RING)
  ring(from, number)
  for n = number + 1, floor((distance + to) / RING) do
    local z = n * RING - distance
    if z > from + 0.01 then ring(z, n) end
  end
  if rings[#rings].z < to - 0.01 then ring(to, 0) end
  for r = #rings - 1, 1, -1 do
    local near, far = rings[r], rings[r + 1]
    local light = fog((near.z + far.z) / 2)
    for i = 0, SIDES - 1 do
      local a, b = i * 2 + 1, (i + 1) % SIDES * 2 + 1
      local level = light * (0.82 + 0.18 * sin((i + 1) * 2 * pi / SIDES)) -- the floor is a little brighter
      if near.number % 2 == 0 then level = level * 0.78 end
      local material = i % 2 == 0 and "a" or "b"
      fill({ near[a], near[a + 1], near[b], near[b + 1], far[b], far[b + 1], far[a], far[a + 1] }, material, level)
    end
    -- A thin line of light now and then. It fades as it reaches you, so it never flashes over the whole screen.
    if near.number % 4 == 0 and near.z > 1.6 then
      local level = light * min(1, (near.z - 1.6) / 2)
      for i = 0, SIDES - 1 do
        local a, b = i * 2 + 1, (i + 1) % SIDES * 2 + 1
        local function along(n) return near[n] + (far[n] - near[n]) * 0.12 end
        fill({ near[a], near[a + 1], near[b], near[b + 1], along(b), along(b + 1), along(a), along(a + 1) }, "glow", level)
      end
    end
  end
end

---------------------------------------------------------------- gates

-- Each kind: which points are blocked, and the shapes that show it. u, v are turned with the gate.
local function eighth(u, v) return floor(math.atan2(v, u) / (2 * pi) * SIDES + 0.5) % SIDES end
local function onRim(i, r)
  local angle = (i - 0.5) * 2 * pi / SIDES
  return cos(angle) * r, sin(angle) * r
end
local KINDS = {
  fan = { -- some slices of the circle
    blocks = function(gate, u, v) return eighth(u, v) < gate.size end,
    shapes = function(gate)
      local list = {}
      for i = 0, gate.size - 1 do
        local x1, y1 = onRim(i, 0.98)
        local x2, y2 = onRim(i + 1, 0.98)
        list[#list + 1] = { 0, 0, x1, y1, x2, y2 }
      end
      return list
    end,
  },
  hole = { -- only the middle is open
    blocks = function(_, u, v) return u * u + v * v > 0.5 ^ 2 end,
    shapes = function()
      local list = {}
      for i = 0, SIDES - 1 do
        local x1, y1 = onRim(i, 0.98)
        local x2, y2 = onRim(i + 1, 0.98)
        list[#list + 1] = { x1, y1, x2, y2, x2 * 0.5, y2 * 0.5, x1 * 0.5, y1 * 0.5 }
      end
      return list
    end,
  },
  plug = { -- only the middle is blocked
    blocks = function(_, u, v) return u * u + v * v < 0.48 ^ 2 end,
    shapes = function()
      local p = {}
      for i = 0, SIDES - 1 do p[#p + 1], p[#p + 2] = onRim(i, 0.52) end
      return { p }
    end,
  },
  bar = {
    blocks = function(_, _, v) return math.abs(v) < 0.24 end,
    shapes = function() return { { -0.95, -0.24, 0.95, -0.24, 0.95, 0.24, -0.95, 0.24 } } end,
  },
}

local function turned(gate) return gate.turn + gate.spin * distance end

local function addGate()
  local n = passed + #gates
  local names = n < 2 and { "plug", "bar" } or { "fan", "fan", "bar", "hole", "plug" }
  local gate = { s = nextGate, turn = math.random() * 2 * pi, spin = 0, kind = KINDS[names[math.random(#names)]] }
  gate.size = math.random(4, n < 12 and 4 or 6)
  if n >= 6 and math.random() < 0.5 then gate.spin = (math.random() - 0.5) * 0.16 end
  gate.shapes = gate.kind.shapes(gate)
  gates[#gates + 1] = gate
  nextGate = nextGate + max(8, speed * 27)
end

local function blocked(gate, x, y)
  local a = turned(gate)
  return gate.kind.blocks(gate, x * cos(a) + y * sin(a), y * cos(a) - x * sin(a))
end

local function drawGate(gate, z)
  local a = turned(gate)
  local c, s = cos(a), sin(a)
  local light = max(0.12, fog(z))
  -- The back is drawn first, a little further away, to make the gate look thick.
  for _, layer in ipairs { { z + 0.3, "gate", light * 0.5 }, { z, "edge", light }, { z, "gate", light, 0.86 } } do
    for _, shape in ipairs(gate.shapes) do
      local p, mx, my = {}, 0, 0
      local shrink = layer[4] or 1
      if shrink < 1 then -- pulled in towards its own middle, to leave a bright edge
        for i = 1, #shape, 2 do mx, my = mx + shape[i] * 2 / #shape, my + shape[i + 1] * 2 / #shape end
      end
      for i = 1, #shape, 2 do
        local u, v = mx + (shape[i] - mx) * shrink, my + (shape[i + 1] - my) * shrink
        p[i], p[i + 1] = project(u * c - v * s, u * s + v * c, layer[1])
      end
      fill(p, layer[2], layer[3])
    end
  end
end

---------------------------------------------------------------- the ship

-- Corners as right, down, forward.
local NOSE, TOP, LEFT, RIGHT = { 0, 0.02, 0.34 }, { 0, -0.09, -0.12 }, { -0.09, 0.03, -0.12 }, { 0.09, 0.03, -0.12 }
local HULL = { -- furthest from the camera first
  { { -0.05, -0.05, 0.1 }, { -0.07, 0.05, -0.12 }, { -0.28, 0.05, -0.2 }, "wing", 0.85 },
  { { 0.05, -0.05, 0.1 }, { 0.07, 0.05, -0.12 }, { 0.28, 0.05, -0.2 }, "wing", 1 },
  { NOSE, TOP, LEFT, "hull", 0.8 }, { NOSE, TOP, RIGHT, "hull", 1 },
  { LEFT, TOP, RIGHT, "hull", 0.45 },
  { { -0.045, 0, -0.13 }, { 0.045, 0, -0.13 }, { 0, 0.01, -0.13 }, "flame", 1 }, -- its last corner moves with the engine
}

local function drawShip()
  local roll, pitch = ship.vx * 9, ship.vy * 5
  local c, s = cos(roll), sin(roll)
  for number, face in ipairs(HULL) do
    local p = {}
    for i = 1, 3 do
      local x, y, z = face[i][1], face[i][2], face[i][3]
      if number == #HULL and i == 3 then z = z - (boosting and 0.55 or 0.2) * (0.7 + math.random() * 0.3) end
      y = y + z * pitch
      p[i * 2 - 1], p[i * 2] = project(ship.x + x * c - y * s, ship.y + x * s + y * c, SHIP + z)
    end
    fill(p, face[4], face[5])
  end
end

local function drawShards()
  for _, d in ipairs(shards) do
    if d.z > 0.3 then
      local p = {}
      for i = 0, 2 do
        local angle = d.turn + i * 2.1
        p[#p + 1], p[#p + 2] = project(d.x + cos(angle) * 0.06, d.y + sin(angle) * 0.06, d.z)
      end
      fill(p, d.material, 1)
    end
  end
end

---------------------------------------------------------------- playing

local function reset(newState)
  state, speed, score, passed, deadFor, newBest, boosting = newState, 0.27, 0, 0, 0, false, false
  distance, gates, nextGate, shards, shake = 0, {}, 22, {}, 0
  ship, camera = { x = 0, y = 0.25, vx = 0, vy = 0 }, { x = 0, y = 0 }
  placeCamera()
end

local function crash()
  state, deadFor, shake = "dead", 0, 1
  k.music()
  k.play(THUD)
  for i = 1, 14 do
    local angle = math.random() * 2 * pi
    shards[i] = { x = ship.x, y = ship.y, z = SHIP, turn = angle, vx = cos(angle) * 0.03 * math.random(), vy = sin(angle) * 0.03 * math.random(),
      vz = (math.random() - 0.6) * 0.06, material = i % 3 == 0 and "flame" or i % 2 == 0 and "wing" or "hull" }
  end
  if floor(score) > best then
    best, newBest = floor(score), true
    k.save({ best = best })
  end
end

local function steer()
  local x = (k.held("right") and 1 or 0) - (k.held("left") and 1 or 0)
  local y = (k.held("down") and 1 or 0) - (k.held("up") and 1 or 0)
  if x ~= 0 and y ~= 0 then x, y = x * 0.71, y * 0.71 end
  ship.vx, ship.vy = ship.vx + (x * 0.085 - ship.vx) * 0.4, ship.vy + (y * 0.085 - ship.vy) * 0.4
  ship.x, ship.y = ship.x + ship.vx, ship.y + ship.vy
  local far = (ship.x ^ 2 + ship.y ^ 2) ^ 0.5
  if far > REACH then ship.x, ship.y = ship.x * REACH / far, ship.y * REACH / far end
end

local function move(amount)
  local before = distance + SHIP
  distance = distance + amount
  camera.x, camera.y = camera.x + (ship.x * 0.6 - camera.x) * 0.3, camera.y + (ship.y * 0.6 - 0.2 - camera.y) * 0.3
  placeCamera()
  while state == "play" and nextGate < distance + FAR + 5 do addGate() end
  while gates[1] and gates[1].s <= before do table.remove(gates, 1) end
  local gate = gates[1]
  return gate and gate.s <= distance + SHIP and gate
end

local game = {}

function game.init()
  local saved = k.load()
  if type(saved) == "table" and type(saved.best) == "number" then best = saved.best end
  lastTheme = nil
  if k.gpu then
    W, H, fill = k.gpu.w, k.gpu.h, fillGpu
    view = k.gpu.view(0, 0, W, H)
    view.glFrustum(90, 0.1, 100)
  else
    W, H, fill, FAR = k.w, k.h, fillMonitor, 18
  end
  reset("title")
end

function game.update()
  shake = -shake * 0.8
  if state == "title" then
    ship.vx, ship.vy = cos(k.frame / 14) * 0.02, sin(k.frame / 19) * 0.012
    ship.x, ship.y = sin(k.frame / 14) * 0.3, 0.42 - cos(k.frame / 19) * 0.15
    move(0.25)
    if k.pressed("a") then
      reset("play")
      k.music(MUSIC, 64)
    elseif k.pressed("b") then
      k.exit()
    end
  elseif state == "play" then
    steer()
    local boost = k.held("a")
    if boost and not boosting then k.play(BOOST) end
    boosting = boost
    speed = min(0.6, speed + 0.00022)
    local amount = speed * (boost and 1.5 or 1)
    score = score + amount * (boost and 2 or 1)
    local gate = move(amount)
    if gate then
      if blocked(gate, ship.x, ship.y) then return crash() end
      passed = passed + 1
      k.play(PASS)
    end
  else
    deadFor = deadFor + 1
    speed = speed * 0.88
    move(speed * 0.3)
    for _, d in ipairs(shards) do
      d.x, d.y, d.z, d.turn = d.x + d.vx, d.y + d.vy, d.z + d.vz, d.turn + 0.3
    end
    if deadFor > 18 then
      if k.pressed("a") then
        reset("play")
        k.music(MUSIC, 64)
      elseif k.pressed("b") then
        reset("title")
      end
    end
  end
end

function game.draw()
  setTheme(distance)
  zoom = H * (boosting and state == "play" and 0.52 or 0.64)
  g.clear(k.gpu and -1 or BG)
  if view then
    shapes = 0
    view.clear()
    view.glDirLight(0, 0, -1)
    view.glBegin()
  end
  -- Furthest first: the tunnel is drawn whole, because nothing in it can hide behind a wall you can see.
  drawTunnel(0.35, FAR)
  for i = #gates, 1, -1 do
    local z = gates[i].s - distance
    if z > SHIP - 0.2 and z < FAR then drawGate(gates[i], z) end
  end
  if state == "dead" then drawShards() else drawShip() end
  if view then
    view.glEnd()
    view.render()
  end

  if state == "title" then
    g.printCentre("TUNNEL", 12, CYAN, 5)
    g.printCentre("RUNNER", 42, WHITE, 5)
    g.textCentre("Best: " .. best, 25, GOLD)
    if k.frame % 20 < 14 then g.printCentre("PRESS " .. k.label("a"), 93, CYAN, 2) end
    g.textCentre("Steer through the gaps. Hold " .. k.label("a") .. " to boost for double points", 36, SILVER)
    return
  end
  g.print(tostring(floor(score)), 4, 4, WHITE, 2)
  local text = "BEST " .. best
  g.print(text, 154 - g.printWidth(text), 4, GOLD)
  if state == "play" and boosting then g.printCentre("BOOST X2", 102, CYAN, 2) end
  if state == "play" and distance < 12 then g.printCentre("GET READY", 30, WHITE, 2) end
  if state == "dead" and deadFor > 18 then
    g.rect(28, 36, 102, 45, BG)
    g.frame(28, 36, 102, 45, newBest and GOLD or 13)
    g.printCentre("GAME OVER", 42, newBest and GOLD or 13, 2)
    g.textCentre(newBest and "New best: " .. best .. "!" or "Score: " .. floor(score), 19, WHITE)
    g.textCentre(k.label("a") .. "  Play again      " .. k.label("b") .. "  Menu", 23, SILVER)
  end
end

return game
