-- Draws Kova on Tom's Peripherals monitors through a GPU block, at two real pixels per Kova pixel.
-- gfx.lua keeps the picture; this file shows it, and gives cartridges the GPU-only extras (k.gpu).
local font = require "font"
local gpu = {}

local W, H, SCALE = 158, 114, 2
local CW = W / 2
local MAX_BLOCK = 64 -- the most pixels the GPU allows per monitor block
local FONT = "unicode_page_e4" -- one of the GPU's empty fonts

local floor, ceil, unpack = math.floor, math.ceil, table.unpack
local dev, devName, blocksX, blocksY, blockSize, left, top
local glyphs
local shown, shownChar, shownColour = {}, {}, {} -- what is on the screen now
local layer -- the cartridge's own full-resolution picture, under gfx's
local layerUsed, images = false, nil

---------------------------------------------------------------- finding a screen

local function loadFont()
  glyphs = {}
  dev.setFont(FONT)
  dev.clearChars()
  for ch, rows in pairs(font) do
    local bits = {}
    for i = 1, 16 do
      local n = (rows:byte(i) or 48) - 48
      bits[i] = floor(n / 4) + floor(n / 2) % 2 * 2 + n % 2 * 4 -- the GPU wants the left pixel lowest
    end
    glyphs[ch] = dev.addNewChar(ch, 3, unpack(bits))
  end
end

function gpu.redraw() shown, shownChar, shownColour = {}, {}, {} end

function gpu.detach()
  dev, devName, layer = nil, nil, nil
end

local function attach(p, name, x, y, size)
  if select(5, p.getSize()) ~= size then p.setSize(size) end
  dev, devName, blocksX, blocksY, blockSize = p, name, x, y, size
  left, top = floor((x * size - W * SCALE) / 2), floor((y * size - H * SCALE) / 2)
  loadFont()
  dev.fill(0)
  gpu.redraw()
end

-- Returns whether a screen is ready, whether it is a new one, and what is wrong if there is none.
-- Monitors are only noticed after refreshSize, which finishes later: call this again every so often.
function gpu.find()
  if dev then
    local ok, _, _, x, y, size = pcall(dev.getSize)
    if ok and peripheral.isPresent(devName) and x == blocksX and y == blocksY and size == blockSize then
      -- A replaced monitor starts out blank; sync sends it the picture again.
      return pcall(dev.refreshSize) and pcall(dev.sync), false
    end
    gpu.detach()
  end
  local problem
  for _, name in ipairs(peripheral.getNames()) do
    if peripheral.hasType(name, "tm_gpu") then
      local p = peripheral.wrap(name)
      local ok, err, _, x, y = pcall(p.getSize)
      pcall(p.refreshSize)
      if not ok then
        problem = "GPU: " .. tostring(err)
      elseif x == 0 or y == 0 then
        problem = "GPU: place it beside the bottom left monitor."
      else
        local size = math.max(16, ceil(W * SCALE / x), ceil(H * SCALE / y))
        if size > MAX_BLOCK then
          problem = "GPU screen too small: it needs 5 wide by 4 tall."
        elseif pcall(attach, p, name, x, y, size) then
          return true, true
        else
          gpu.detach()
          problem = "GPU: not ready yet."
        end
      end
    end
  end
  return false, false, problem
end

function gpu.name() return devName end
function gpu.describe() return ("Playing on the GPU screen, %d by %d."):format(blocksX, blocksY) end

-- GPU pixel (from 1,1) -> Kova pixel.
function gpu.fromPixel(x, y) return floor((x - 1 - left) / SCALE), floor((y - 1 - top) / SCALE) end

function gpu.blank()
  if dev then dev.fill(0) dev.sync() end
end

---------------------------------------------------------------- showing the picture

local row = {}
local function drawRow(buf, rgb, first, last, base, y)
  local n = 0
  for i = first, last do n = n + 1; row[n] = rgb[buf[i]] or rgb[15] end -- -1 is see-through, but there may be nothing behind
  dev.drawBuffer(left + (first - base - 1) * SCALE + 1, top + y * SCALE + 1, n, SCALE, unpack(row, 1, n))
end

local function drawGlyph(cell, ch, rgb)
  if ch == " " then return end
  local glyph = glyphs[ch:upper()] or glyphs["?"]
  dev.drawChar(left + (cell - 1) % CW * 4 + 1, top + floor((cell - 1) / CW) * 6 + 1, glyph, rgb, -1, 1)
end

-- Over the cartridge's own layer: everything opaque, every frame.
local function presentOver(buf, chars, colours, rgb)
  layer.sync()
  for y = 0, H - 1 do
    local base = y * W
    local i, stop = base + 1, base + W
    while i <= stop do
      if buf[i] < 0 then
        i = i + 1
      else
        local first = i
        repeat i = i + 1 until i > stop or buf[i] < 0
        drawRow(buf, rgb, first, i - 1, base, y)
      end
    end
  end
  for cell, ch in pairs(chars) do drawGlyph(cell, ch, rgb[colours[cell]]) end
  dev.sync()
end

-- buf: colour index per pixel. chars, colours: text by cell. rgb: colour index -> 0xRRGGBB.
function gpu.present(buf, chars, colours, rgb)
  if layerUsed and layer then return presentOver(buf, chars, colours, rgb) end
  -- Where text went away or changed, the pixels behind it have to be drawn again.
  for cell, ch in pairs(shownChar) do
    if chars[cell] ~= ch or colours[cell] ~= shownColour[cell] then
      local i = floor((cell - 1) / CW) * 3 * W + (cell - 1) % CW * 2 + 1
      for r = i, i + 2 * W, W do shown[r], shown[r + 1] = nil, nil end
    end
  end
  local changed = false
  local from, to = {}, {}
  for y = 0, H - 1 do
    local base = y * W
    local first, last = base + 1, base + W
    while first <= last and buf[first] == shown[first] do first = first + 1 end
    if first <= last then
      while buf[last] == shown[last] do last = last - 1 end
      drawRow(buf, rgb, first, last, base, y)
      table.move(buf, first, last, first, shown)
      from[y], to[y] = first - base - 1, last - base - 1
      changed = true
    end
  end
  local newChar, newColour = {}, {}
  for cell, ch in pairs(chars) do
    local colour = colours[cell]
    newChar[cell], newColour[cell] = ch, colour
    local draw = shownChar[cell] ~= ch or shownColour[cell] ~= colour
    if not draw and changed then
      local x, y = (cell - 1) % CW * 2, floor((cell - 1) / CW) * 3
      for r = y, y + 2 do
        if from[r] and from[r] <= x + 1 and to[r] >= x then draw = true end
      end
    end
    if draw then
      drawGlyph(cell, ch, rgb[colour])
      changed = true
    end
  end
  shownChar, shownColour = newChar, newColour
  if changed then dev.sync() end
end

---------------------------------------------------------------- what cartridges get

function gpu.inUse() return layerUsed end

-- Forget the last cartridge's layer and pictures.
function gpu.release()
  layer, layerUsed = nil, false
  for _, raw in pairs(images or {}) do pcall(raw.free) end
  images = nil
  gpu.redraw()
end

-- k.gpu. Pixels from 0,0 and colours 0xRRGGBB. readFile reads a file on the cartridge.
function gpu.api(readFile)
  if not dev then return nil end
  local w, h = W * SCALE, H * SCALE
  local api = { w = w, h = h }
  images = {}

  local function target()
    if not layer then
      layer = dev.createWindow(left + 1, top + 1, w, h)
      layer.setFont("ascii")
      layer.fill(0)
    end
    layerUsed = true
    return layer
  end

  function api.clear(rgb) target().fill(rgb or 0) end

  function api.rect(x, y, rw, rh, rgb)
    x, y = floor(x), floor(y)
    local x2, y2 = math.min(w, x + floor(rw)), math.min(h, y + floor(rh))
    x, y = math.max(0, x), math.max(0, y)
    if x2 > x and y2 > y then target().filledRectangle(x + 1, y + 1, x2 - x, y2 - y, rgb) end
  end

  function api.line(x1, y1, x2, y2, rgb)
    -- Pixels off the screen are ignored, but far away ones would still take time to walk through.
    local dx, dy, t1, t2 = x2 - x1, y2 - y1, 0, 1
    for _, e in ipairs { { -dx, x1 }, { dx, w - 1 - x1 }, { -dy, y1 }, { dy, h - 1 - y1 } } do
      if e[1] == 0 then
        if e[2] < 0 then return end
      elseif e[1] < 0 then t1 = math.max(t1, e[2] / e[1])
      else t2 = math.min(t2, e[2] / e[1]) end
    end
    if t1 > t2 then return end
    target().line(floor(x1 + t1 * dx) + 1, floor(y1 + t1 * dy) + 1, floor(x1 + t2 * dx) + 1, floor(y1 + t2 * dy) + 1, rgb)
  end

  function api.textWidth(str, size)
    return str == "" and 0 or target().getTextLength(str, size or 1) - (size or 1)
  end

  -- Letters that do not fit on the screen are left out.
  function api.text(str, x, y, rgb, size)
    size = size or 1
    x, y = floor(x), floor(y)
    local t = target()
    if y < 0 or y + 8 * size > h then return end
    for i = 1, #str do
      local ch = str:sub(i, i)
      local cw = t.getTextLength(ch, size)
      if x >= 0 and x + cw <= w then t.drawText(x + 1, y + 1, ch, rgb, -1, size) end
      x = x + cw
    end
  end

  -- A PNG on the cartridge. Pixels that are more than half see-through are skipped when drawn.
  function api.loadImage(file)
    local data = readFile(file)
    local buffer = dev.newBuffer()
    for i = 1, #data, 4096 do buffer.write(data:byte(i, i + 4095)) end
    local ok, raw = pcall(dev.decodeImage, buffer.ref())
    buffer.free()
    if not ok then error("Not a picture: " .. file, 2) end
    local image = { w = raw.getWidth(), h = raw.getHeight() }
    images[image] = raw
    local pixels, runs, solid = { raw.getAsBuffer() }, {}, true
    for y = 0, image.h - 1 do
      local run
      for x = 0, image.w - 1 do
        local argb = pixels[y * image.w + x + 1] % 2 ^ 32
        if argb >= 2 ^ 31 then
          if not run then
            run = { x = x, y = y }
            runs[#runs + 1] = run
          end
          run[#run + 1] = argb % 2 ^ 24
        else
          run, solid = nil, false
        end
      end
    end
    if not solid then image.runs = runs end
    return image
  end

  function api.image(image, x, y)
    x, y = floor(x), floor(y)
    local t = target()
    if not image.runs then return t.drawImage(x + 1, y + 1, images[image].ref()) and nil end
    for _, run in ipairs(image.runs) do
      local rx, ry = x + run.x, y + run.y
      local first, last = math.max(1, 1 - rx), math.min(#run, w - rx)
      if ry >= 0 and ry < h and first <= last then
        t.drawBuffer(rx + first, ry + 1, last - first + 1, 1, unpack(run, first, last))
      end
    end
  end

  -- A 3D picture inside this rectangle, with Tom's gl functions. Make it once, in init.
  function api.view(x, y, vw, vh)
    if x < 0 or y < 0 or vw < 1 or vh < 1 or x + vw > w or y + vh > h then error("View is off the screen", 2) end
    local raw = target().createWindow3D(x + 1, y + 1, vw, vh)
    local view = { w = vw, h = vh, clear = raw.clear }
    for name, fn in pairs(raw) do
      if name:sub(1, 2) == "gl" then view[name] = fn end
    end
    -- The GPU skews the shape if the axis is not one long.
    function view.glRotate(degrees, rx, ry, rz)
      local length = math.sqrt(rx * rx + ry * ry + rz * rz)
      if length > 0 then raw.glRotate(degrees, rx / length, ry / length, rz / length) end
    end
    -- The GPU also applies a new colour to the corner before it. Ending the list after each run of whole
    -- triangles keeps them apart. A list is only opened for its first corner: the GPU cannot end an empty one.
    local building, corners = false, 0
    local function finish()
      if corners > 0 then raw.glEnd() end
      corners = 0
    end
    function view.glBegin() building = true end
    function view.glVertex(...)
      if not building then error("glVertex needs glBegin first", 2) end
      if corners == 0 then raw.glBegin() end
      corners = corners + 1
      raw.glVertex(...)
    end
    function view.glColor(...)
      if corners % 3 == 0 then finish() end
      raw.glColor(...)
    end
    function view.glEnd()
      finish()
      building = false
    end
    function view.render()
      raw.render()
      raw.sync()
    end
    function view.texture(image)
      local id = raw.glGenTextures(1)
      raw.glBindTexture(id)
      raw.glTexImage(images[image].ref())
      return id
    end
    return view
  end

  return api
end

return gpu
