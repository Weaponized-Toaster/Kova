-- Runs on computer 0 in the test world. Writes results for run.py to read.
local out = fs.open("/results.txt", "w")
local function say(ok, what) out.writeLine((ok and "ok " or "FAIL ") .. what) out.flush() end
local function check(what, fn)
  local r = table.pack(pcall(fn))
  if r[1] and r[2] ~= false then say(true, what) else say(false, what .. ": " .. tostring(r[2])) end
end
local function waitFor(name) while not peripheral.find(name) do sleep(0.1) end return peripheral.find(name) end
-- The world may have a GPU of its own at first, so look for it only once the test has built everything.
local port, wdt = waitFor("tm_rsPort"), waitFor("tm_wdt")
sleep(1)
local gpu, kb = waitFor("tm_gpu"), waitFor("tm_keyboard")
sleep(1)
gpu.refreshSize() sleep(0.3) gpu.setSize(64) sleep(0.3)
local w, h, mx, my, size = gpu.getSize()
check("GPU sees 3x2 monitors at 64px", function() return w == 192 and h == 128 and mx == 3 and my == 2 and size == 64 end)

check("draws shapes and text", function()
  gpu.fill(0x101830)
  gpu.filledRectangle(1, 1, 16, 16, 0xFF0000)
  gpu.filledRectangle(w - 15, 1, 16, 16, 0x00FF00)
  gpu.filledRectangle(1, h - 15, 16, 16, 0x0000FF)
  gpu.filledRectangle(w - 15, h - 15, 16, 16, 0xFFFF00)
  gpu.drawText(24, 6, "KOVA ON TOM'S GPU", 0xFFFFFF)
  gpu.line(20, 20, 172, 20, 0xFFFFFF)
  gpu.sync()
end)
check("decodes and draws a PNG", function()
  local f = fs.open("/tile.png", "rb") local data = f.readAll() f.close()
  local image = gpu.decodeImage(data:byte(1, -1))
  gpu.drawImage(24, 60, image.ref())
  gpu.sync()
end)

check("redstone port outputs", function()
  port.setOutput("up", true) sleep(0.3)
  return port.getOutput("up") and port.getAnalogOutput("up") == 15
end)
check("redstone port reads input", function() return port.getAnalogInput("down") == 15 end)
check("watchdog accepts settings", function()
  wdt.setTimeout(6000) sleep(0.2) wdt.setEnabled(true) sleep(0.2) local on = wdt.isEnabled() wdt.setEnabled(false)
  return on and wdt.getTimeout() == 6000
end)

local frames, worst, begun = 0, 0, nil
local function cube()
  local faces = {
    {0xFF4040, {0,0,0, 0,1,0, 1,1,0}, {0,0,0, 1,1,0, 1,0,0}}, {0x40FF40, {1,0,1, 1,1,1, 0,1,1}, {1,0,1, 0,1,1, 0,0,1}},
    {0x4080FF, {1,0,0, 1,1,0, 1,1,1}, {1,0,0, 1,1,1, 1,0,1}}, {0xFFFF40, {0,0,1, 0,1,1, 0,1,0}, {0,0,1, 0,1,0, 0,0,0}},
    {0xFF40FF, {0,1,0, 0,1,1, 1,1,1}, {0,1,0, 1,1,1, 1,1,0}}, {0x40FFFF, {1,0,1, 0,0,1, 0,0,0}, {1,0,1, 0,0,0, 1,0,0}},
  }
  local gl = gpu.createWindow3D(70, 28, 96, 96)
  gl.glFrustum(90, 0.1, 1000) gl.glDirLight(0, 0, -1)
  local rot = 0
  begun = os.epoch("utc")
  while true do
    local t = os.epoch("utc")
    gl.clear() gl.glDisable(0xDE1) gl.glTranslate(0, 0, 2.2) gl.glRotate(rot, 0, 1, 0) gl.glRotate(rot, 0, 0, 1)
    rot = rot + 3
    gl.glBegin()
    for _, f in ipairs(faces) do
      gl.glColor(bit32.rshift(f[1], 16), bit32.band(bit32.rshift(f[1], 8), 255), bit32.band(f[1], 255))
      for i = 2, 3 do for v = 1, 9, 3 do gl.glVertex(f[i][v], f[i][v + 1], f[i][v + 2]) end end
    end
    gl.glEnd() gl.render() gl.sync() gpu.sync()
    frames = frames + 1 worst = math.max(worst, os.epoch("utc") - t)
    sleep(0)
  end
end
local function events()
  while true do
    local ev = { os.pullEvent() }
    if ev[1]:find("^tm_") then out.writeLine("event " .. textutils.serialise(ev, { compact = true })) out.flush() end
    if ev[1] == "tm_monitor_mouse_click" or ev[1] == "tm_monitor_touch" then
      gpu.filledRectangle(math.min(w - 3, ev[3]), math.min(h - 3, ev[4]), 4, 4, 0xFF8000)
    end
  end
end
local function report()
  sleep(5)
  out.writeLine(("perf %d frames, %.1f fps, worst draw %d ms"):format(frames, frames * 1000 / (os.epoch("utc") - begun), worst)) out.flush()
  while true do sleep(10) end
end
local ok, err = pcall(parallel.waitForAny, cube, events, report)
say(false, "stopped: " .. tostring(err))
