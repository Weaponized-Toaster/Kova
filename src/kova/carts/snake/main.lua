-- Snake for Kova. Tiles are 6x6 pixels so they line up with the monitor's colour cells.
local g = k.g
local COLS, ROWS, TILE, OX, OY = 25, 16, 6, 4, 15
local DIRS = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
local BONUS_TIME = 120 -- frames

local WHITE, GOLD, GREEN, DARK, HEAD, RED, STEM = 0, 4, 5, 13, 3, 14, 12
local FIELD_A, FIELD_B, WALL, DIM, BG = 11, 7, 10, 8, 15

local EAT = { { 0, "bit", 12, 1 }, { 1, "bit", 17, 1 } }
local BONUS = { { 0, "pling", 12, 1 }, { 2, "pling", 16, 1 }, { 4, "pling", 19, 1 }, { 6, "pling", 24, 1 } }
local DIE = { { 0, "didgeridoo", 12, 1.5 }, { 3, "didgeridoo", 8, 1.5 }, { 6, "didgeridoo", 3, 1.5 }, { 0, "snare", 6, 1 } }
local BASS = {}
for i, p in ipairs { 6, 6, 9, 6, 11, 9, 6, 4 } do BASS[i] = { (i - 1) * 8, "bass", p, 0.6 } end

local best, state, mode, field = {}, "title", "walls", nil
local snake, dir, turns, grow, food, bonus, score, eaten, clock, deadFor, newBest

local function at(x, y, skipTail)
  for i = 1, #snake - (skipTail and 1 or 0) do
    if snake[i][1] == x and snake[i][2] == y then return true end
  end
  return false
end

local function freeTile()
  local free = {}
  for y = 0, ROWS - 1 do
    for x = 0, COLS - 1 do
      if not at(x, y) and not (food and food[1] == x and food[2] == y) then free[#free + 1] = { x, y } end
    end
  end
  return free[1] and free[math.random(#free)]
end

local function newGame()
  snake = {}
  for i = 0, 3 do snake[i + 1] = { 8 - i, 8 } end
  dir, turns, grow, score, eaten, clock = "right", {}, 0, 0, 0, 0
  food, bonus, newBest = nil, nil, false
  food = freeTile()
  state = "play"
  k.music(BASS, 64)
end

local function die()
  state, deadFor = "dead", 0
  k.music()
  k.play(DIE)
  if score > (best[mode] or 0) then
    best[mode], newBest = score, true
    k.save(best)
  end
end

local function step()
  if turns[1] then dir = table.remove(turns, 1) end
  local d = DIRS[dir]
  local x, y = snake[1][1] + d[1], snake[1][2] + d[2]
  if mode == "wrap" then
    x, y = x % COLS, y % ROWS
  elseif x < 0 or y < 0 or x >= COLS or y >= ROWS then
    return die()
  end
  -- The tail moves out of the way unless the snake is growing.
  if at(x, y, grow == 0) then return die() end
  table.insert(snake, 1, { x, y })
  if grow > 0 then grow = grow - 1 else table.remove(snake) end
  if food and x == food[1] and y == food[2] then
    score, eaten, grow = score + 1, eaten + 1, grow + 1
    k.play(EAT)
    food = nil
    food = freeTile()
    if eaten % 5 == 0 and not bonus then
      local tile = freeTile()
      if tile then bonus = { tile[1], tile[2], BONUS_TIME } end
    end
    if not food then return die() end -- board full
  elseif bonus and x == bonus[1] and y == bonus[2] then
    score, bonus = score + 5, nil
    k.play(BONUS)
  end
end

local function steer()
  for _, b in ipairs(k.presses()) do
    if DIRS[b] and #turns < 2 then
      local last = turns[#turns] or dir
      if DIRS[b][1] ~= -DIRS[last][1] or DIRS[b][2] ~= -DIRS[last][2] then
        if b ~= last then turns[#turns + 1] = b end
      end
    end
  end
end

local function tile(x, y, c)
  g.rect(OX + x * TILE, OY + y * TILE, TILE, TILE, c)
end

local function drawField()
  g.clear(BG)
  g.rect(OX - 2, OY - 3, COLS * TILE + 4, ROWS * TILE + 6, mode == "walls" and WALL or DARK)
  for y = 0, ROWS - 1 do
    for x = 0, COLS - 1 do tile(x, y, (x + y) % 2 == 0 and FIELD_A or FIELD_B) end
  end
  return g.capture()
end

local function drawGame()
  g.paste(field)
  if food then
    local x, y = OX + food[1] * TILE, OY + food[2] * TILE
    g.rect(x + 1, y + 1, 4, 5, RED)
    g.rect(x, y + 2, 6, 3, RED)
    g.rect(x + 3, y, 1, 1, STEM)
  end
  if bonus and (bonus[3] > 40 or bonus[3] % 6 < 3) then
    local x, y = OX + bonus[1] * TILE, OY + bonus[2] * TILE
    g.rect(x + 2, y, 2, 6, GOLD)
    g.rect(x, y + 2, 6, 2, GOLD)
    g.rect(x + 1, y + 1, 4, 4, GOLD)
  end
  local flash = state == "dead" and deadFor < 20 and deadFor % 6 < 3
  for i = #snake, 1, -1 do
    local colour = i == 1 and HEAD or i % 2 == 0 and GREEN or DARK
    tile(snake[i][1], snake[i][2], flash and WHITE or colour)
  end
  -- Two eyes towards the front of the head.
  local d = DIRS[dir]
  local x, y = OX + snake[1][1] * TILE, OY + snake[1][2] * TILE
  if d[1] == 0 then
    y = y + (d[2] < 0 and 1 or 3)
    g.rect(x + 1, y, 1, 2, BG)
    g.rect(x + 4, y, 1, 2, BG)
  else
    x = x + (d[1] < 0 and 1 or 3)
    g.rect(x, y + 1, 2, 1, BG)
    g.rect(x, y + 4, 2, 1, BG)
  end
  g.print("SCORE " .. score, 4, 1, WHITE, 2)
  local text = "BEST " .. (best[mode] or 0)
  g.print(text, 154 - g.printWidth(text), 4, GOLD)
end

local game = {}

function game.init()
  best = k.load()
  if type(best) ~= "table" then best = {} end
end

function game.update()
  if state == "title" then
    if k.pressed("left") or k.pressed("right") or k.pressed("up") or k.pressed("down") then
      mode = mode == "walls" and "wrap" or "walls"
    end
    if k.pressed("a") then
      field = drawField()
      newGame()
    elseif k.pressed("b") then
      k.exit()
    end
  elseif state == "play" then
    steer()
    if bonus then
      bonus[3] = bonus[3] - 1
      if bonus[3] <= 0 then bonus = nil end
    end
    -- Tiles per second: speeds up with length, doubles while A is held.
    local speed = math.min(12, 6 + eaten * 0.15)
    if k.held("a") then speed = math.min(20, speed * 2) end
    clock = clock + speed / 20
    if clock >= 1 then
      clock = clock - 1
      step()
    end
  else
    deadFor = deadFor + 1
    if deadFor > 15 then
      if k.pressed("a") then newGame() elseif k.pressed("b") then state = "title" end
    end
  end
end

function game.draw()
  if state == "title" then
    g.clear(BG)
    for i = 0, 25 do
      local y = 57 + math.floor(math.sin((i + k.frame / 4) / 3) * 2 + 0.5) * 3
      g.rect(i * 6, y, 6, 6, i == 25 and HEAD or i % 2 == 0 and GREEN or DARK)
    end
    g.printCentre("SNAKE", 15, GREEN, 5)
    g.textCentre(mode == "walls" and "<   WALLS: hitting the edge ends the game   >"
      or "<   WRAP: leave one side, enter the other   >", 26, WHITE)
    g.textCentre("Best: " .. (best[mode] or 0), 28, GOLD)
    if k.frame % 20 < 14 then g.printCentre("PRESS " .. k.label("a"), 93, HEAD, 2) end
    g.textCentre("Hold " .. k.label("a") .. " while playing to speed up", 36, DIM)
    return
  end
  drawGame()
  if state == "dead" and deadFor > 15 then
    g.rect(28, 36, 102, 45, BG)
    g.frame(28, 36, 102, 45, newBest and GOLD or RED)
    g.printCentre("GAME OVER", 42, newBest and GOLD or RED, 2)
    g.textCentre(newBest and "New best: " .. score .. "!" or "Score: " .. score, 19, WHITE)
    g.textCentre(k.label("a") .. "  Play again      " .. k.label("b") .. "  Menu", 23, DIM)
  end
end

return game
