-- Kova's picture, and how it reaches an advanced monitor. gpu.lua shows the same picture on a GPU screen.
-- Coordinates are pixels from 0,0. Colours are 0-15, matching blit's hex digits, or -1 for see-through:
-- that shows the cartridge's GPU layer, and is black on an advanced monitor.
local font = require "font"
local gpu = require "gpu"
local gfx = {}

local W, H = 158, 114
local CW, CH = W / 2, H / 3
local SIZE = W * H
gfx.w, gfx.h, gfx.cw, gfx.ch = W, H, CW, CH

local move, concat, floor = table.move, table.concat, math.floor
local hex, blocks = {}, {}
for i = 0, 15 do hex[i] = ("0123456789abcdef"):sub(i + 1, i + 1) end
hex[-1] = "f"
for i = 0, 31 do blocks[i] = string.char(128 + i) end

local buf, solid = {}, {}
for i = 1, SIZE do buf[i] = 15 end
local textChar, textColour, hasText = {}, {}, false
local sent = {}
local mon, offX, offY
local useGpu = false
local palette = {}

local function sendPalette()
  if not mon then return end
  for i, rgb in pairs(palette) do mon.setPaletteColour(2 ^ i, rgb) end
end

-- Attach to a monitor already checked to be large enough.
function gfx.attach(m)
  mon, useGpu = m, false
  local w, h = m.getSize()
  offX, offY = floor((w - CW) / 2), floor((h - CH) / 2)
  m.setBackgroundColour(colours.black)
  m.setCursorBlink(false)
  m.clear()
  sent = {}
  sendPalette()
end

function gfx.attachGpu() mon, useGpu = nil, true end
function gfx.detach() mon, useGpu = nil, false end

-- Monitor character position -> pixel position.
function gfx.fromCell(cx, cy) return (cx - 1 - offX) * 2, (cy - 1 - offY) * 3 end

-- {[index] = 0xRRGGBB}
function gfx.palette(p)
  local changed = false
  for i = 0, 15 do
    if p[i] and p[i] ~= palette[i] then palette[i], changed = p[i], true end
  end
  if changed then
    sendPalette()
    gpu.redraw()
  end
end

function gfx.clear(c)
  c = c or 15
  local s = solid[c]
  if not s then
    s = {}
    for i = 1, SIZE do s[i] = c end
    solid[c] = s
  end
  move(s, 1, SIZE, 1, buf)
  if hasText then textChar, hasText = {}, false end
end

-- Save the current pixels, then paste them back later. Much faster than redrawing a background.
function gfx.capture() return move(buf, 1, SIZE, 1, {}) end
function gfx.paste(image)
  move(image, 1, SIZE, 1, buf)
  if hasText then textChar, hasText = {}, false end
end

function gfx.pixel(x, y, c)
  x, y = floor(x), floor(y)
  if x >= 0 and x < W and y >= 0 and y < H then buf[y * W + x + 1] = c end
end

function gfx.rect(x, y, w, h, c)
  x, y = floor(x), floor(y)
  local x2, y2 = x + floor(w) - 1, y + floor(h) - 1
  if x < 0 then x = 0 end
  if y < 0 then y = 0 end
  if x2 >= W then x2 = W - 1 end
  if y2 >= H then y2 = H - 1 end
  for row = y, y2 do
    local base = row * W + 1
    for i = base + x, base + x2 do buf[i] = c end
  end
  if hasText then -- text fully underneath is covered too
    for cy = math.ceil(y / 3), floor((y2 + 1) / 3) - 1 do
      for cx = math.ceil(x / 2), floor((x2 + 1) / 2) - 1 do textChar[cy * CW + cx + 1] = nil end
    end
  end
end

function gfx.frame(x, y, w, h, c)
  gfx.rect(x, y, w, 1, c)
  gfx.rect(x, y + h - 1, w, 1, c)
  gfx.rect(x, y, 1, h, c)
  gfx.rect(x + w - 1, y, 1, h, c)
end

-- Rows of hex digits; any other character is transparent.
function gfx.newSprite(rows)
  local s = { w = 0, h = #rows }
  for y, row in ipairs(rows) do
    if #row > s.w then s.w = #row end
    for x = 1, #row do
      local c = tonumber(row:sub(x, x), 16)
      if c then s[#s + 1] = { x - 1, y - 1, c } end
    end
  end
  return s
end

function gfx.sprite(s, x, y, scale)
  x, y, scale = floor(x), floor(y), scale or 1
  for i = 1, #s do
    local p = s[i]
    if scale == 1 then
      local px, py = x + p[1], y + p[2]
      if px >= 0 and px < W and py >= 0 and py < H then buf[py * W + px + 1] = p[3] end
    else
      gfx.rect(x + p[1] * scale, y + p[2] * scale, scale, scale, p[3])
    end
  end
end

-- Pixel font. Returns the drawn width.
function gfx.print(str, x, y, c, scale)
  scale = scale or 1
  local cx = floor(x)
  for i = 1, #str do
    local g = font[str:sub(i, i):upper()]
    if g then
      for row = 1, 5 do
        local bits = g:byte(row) - 48
        for col = 0, 2 do
          if floor(bits / 2 ^ (2 - col)) % 2 == 1 then
            gfx.rect(cx + col * scale, y + (row - 1) * scale, scale, scale, c)
          end
        end
      end
    end
    cx = cx + 4 * scale
  end
  return #str * 4 * scale - scale
end

function gfx.printWidth(str, scale) return (#str * 4 - 1) * (scale or 1) end

function gfx.printCentre(str, y, c, scale)
  gfx.print(str, floor((W - gfx.printWidth(str, scale)) / 2), y, c, scale)
end

-- Minecraft-font text, placed on the 79x38 character grid (from 0,0). Always over pixels.
function gfx.text(str, cx, cy, c)
  if cy < 0 or cy >= CH then return end
  hasText = true
  for i = 1, #str do
    local x = cx + i - 1
    if x >= 0 and x < CW then
      local cell = cy * CW + x + 1
      textChar[cell], textColour[cell] = str:sub(i, i), c
    end
  end
end

function gfx.textCentre(str, cy, c) gfx.text(str, floor((CW - #str) / 2), cy, c) end

-- The picture as it is now, for the development version.
function gfx.picture() return buf, textChar, textColour, palette end

-- On a monitor, characters 128-159 are 2x3 block patterns: each cell holds six pixels but only two colours.
local T, F, B = {}, {}, {}
function gfx.present()
  if useGpu then return gpu.present(buf, textChar, textColour, palette) end
  if not mon then return end
  for cy = 0, CH - 1 do
    local p1 = cy * 3 * W + 1
    local p2, p3 = p1 + W, p1 + 2 * W
    local row = cy * CW
    for x = 1, CW do
      local a, b, c, d, e, f = buf[p1], buf[p1 + 1], buf[p2], buf[p2 + 1], buf[p3], buf[p3 + 1]
      p1, p2, p3 = p1 + 2, p2 + 2, p3 + 2
      local ch = hasText and textChar[row + x]
      if ch then
        T[x], F[x], B[x] = ch, hex[textColour[row + x]], hex[f]
      elseif a == f and b == f and c == f and d == f and e == f then
        T[x], F[x], B[x] = " ", "0", hex[f]
      else
        -- Bottom-right is always background; everything else that differs is foreground.
        local n, fg = 0, nil
        if e ~= f then n = 16; fg = e end
        if d ~= f then n = n + 8; fg = d end
        if c ~= f then n = n + 4; fg = c end
        if b ~= f then n = n + 2; fg = b end
        if a ~= f then n = n + 1; fg = a end
        T[x], F[x], B[x] = blocks[n], hex[fg], hex[f]
      end
    end
    local t, fg, bg = concat(T, "", 1, CW), concat(F, "", 1, CW), concat(B, "", 1, CW)
    local old = sent[cy]
    if not old or old[1] ~= t or old[2] ~= fg or old[3] ~= bg then
      sent[cy] = { t, fg, bg }
      mon.setCursorPos(offX + 1, offY + cy + 1)
      mon.blit(t, fg, bg)
    end
  end
end

return gfx
