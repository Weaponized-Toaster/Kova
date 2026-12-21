-- Runs Kova while writing its status line, GPU events and frames per second to /results.txt.
local out = fs.open("/results.txt", "w")
local function log(s) out.writeLine(("%.1f "):format(os.clock()) .. s) out.flush() end
local write = term.write
term.write = function(s)
  if s:find("monitor") or s:find("GPU") then log("status " .. s) end
  return write(s)
end
local frames = 0
local start = os.startTimer
os.startTimer = function(t) if t == 0.05 then frames = frames + 1 end return start(t) end
parallel.waitForAny(function() shell.run("/kova/main.lua") end, function()
  while true do
    local ev = { os.pullEventRaw() }
    if ev[1]:find("^tm_") then log("event " .. textutils.serialise(ev, { compact = true })) end
  end
end, function()
  while true do
    local before, at = frames, os.epoch("utc")
    sleep(2)
    log(("fps %.1f"):format((frames - before) * 1000 / (os.epoch("utc") - at)))
  end
end)
log("Kova stopped")
