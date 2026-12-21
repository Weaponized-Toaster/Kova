-- Starts Kova's real startup (/server/src/startup.lua) with a pretend GitHub. Each boot tries something else.
-- 1: the website is older. 2: newer, but the player says later. 3: a damaged download. 4: updates /kova/main.lua and the rest.
local BASE = "https://raw.githubusercontent.com/Weaponized-Toaster/Kova/main/"
local function read(path) local f = fs.open(path, "rb") local s = f.readAll() f.close() return s end
local function write(path, s) local f = fs.open(path, "wb") f.write(s) f.close() end
local boot = fs.exists("/boots") and tonumber(read("/boots")) + 1 or 1
write("/boots", tostring(boot))
local version = boot == 1 and "0.9" or "99.1"
local sum = 0
for i = 1, #version do sum = (sum * 31 + version:byte(i)) % 4294967296 end
write("/server/src/kova/version.txt", version)
write("/server/files.txt", (read("/server/files.txt"):gsub("%d+ %d+ (kova/version.txt)", ("%.0f %d %%1"):format(sum, #version))))
_G.http = { get = function(options)
  local url = type(options) == "table" and options.url or options
  assert(url:sub(1, #BASE) == BASE, url)
  sleep(0)
  local data = read("/server/" .. url:sub(#BASE + 1))
  if boot == 3 and url:find("gfx.lua") then data = data .. " " end
  return { readAll = function() return data end, close = function() end }
end }
shell.run("/server/src/startup.lua")
