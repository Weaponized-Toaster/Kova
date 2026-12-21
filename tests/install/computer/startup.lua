-- Runs the installer against a pretend GitHub made from this project's files (/server).
local BASE = "https://raw.githubusercontent.com/Weaponized-Toaster/Kova/main/"
local mode, tries = "offline", {}
local function read(path)
  local f = fs.open(path, "rb")
  local data = f.readAll()
  f.close()
  return data
end
_G.http = { get = function(url)
  assert(url:sub(1, #BASE) == BASE, url)
  local path = "/server/" .. url:sub(#BASE + 1)
  tries[path] = (tries[path] or 0) + 1
  sleep(0)
  if mode == "offline" or mode == "flaky" and tries[path] == 1 then return nil, "no connection" end
  if not fs.exists(path) then return nil, "Not Found" end
  local data = read(path)
  if mode == "damaged" and path:find("gfx") then data = data:sub(1, -2) .. "?" end
  return { readAll = function() return data end, close = function() end }
end }
local realSleep = sleep
_G.sleep = function(t) realSleep(math.min(t, 0.05)) end

local function install(newMode)
  mode, tries = newMode, {}
  if not fs.exists("/Installer.lua") then fs.copy("/server/Installer.lua", "/Installer.lua") end
  return shell.run("Installer")
end
local function same()
  for path in read("/server/files.txt"):gmatch("%d+ %d+ ([^\n]+)") do
    assert(read("/" .. path) == read("/server/src/" .. path), path .. " differs")
  end
end

local ok, err = pcall(function()
  fs.delete("/kova")
  fs.copy("/startup.lua", "/mine")
  for _, bad in ipairs { "offline", "damaged" } do
    assert(not install(bad), bad .. " should fail")
    assert(not fs.exists("/kova") and fs.exists("/Installer.lua") and read("/startup.lua") == read("/mine"), bad .. " changed something")
  end
  local isColour = term.isColour
  term.isColour = function() return false end
  assert(not install("good") and not fs.exists("/kova"), "installed on a basic computer")
  term.isColour = isColour

  assert(install("flaky"), "a lost request should be retried")
  same()
  assert(not fs.exists("/Installer.lua"), "installer still there")
  assert(read("/old_startup.lua") == read("/mine"), "old startup lost")

  -- Updating keeps settings and repairs changed files, and does not set Kova's own startup aside.
  local f = fs.open("/kova_data", "w") f.write("{ sound = false }") f.close()
  f = fs.open("/kova/gfx.lua", "w") f.write("old") f.close()
  assert(install("good"), "update failed")
  same()
  assert(read("/kova_data") == "{ sound = false }" and not fs.exists("/old_startup2.lua"), "update touched other files")
end)
print(ok and "INSTALL PASS" or "INSTALL FAIL " .. tostring(err))
if ok then
  realSleep(1)
  os.reboot()
end
