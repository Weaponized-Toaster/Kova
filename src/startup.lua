-- Starts Kova when the computer turns on. If the website has a newer version, Kova asks about it on the monitor.
local LATEST = "https://raw.githubusercontent.com/Weaponized-Toaster/Kova/main/src/kova/version.txt"

local function number(version)
  local major, minor = tostring(version):match("^%s*(%d+)%.(%d+)")
  return major and major * 100000 + minor or 0
end

local current, latest = "", nil
local f = fs.open("/kova/version.txt", "r")
if f then
  current = f.readAll()
  f.close()
end
if http then
  print("Checking for a new Kova...")
  local ok, response = pcall(http.get, { url = LATEST, timeout = 3 })
  if ok and response then
    latest = response.readAll():match("%d+%.%d+")
    response.close()
  end
end
if number(latest) > number(current) then
  shell.run("/kova/main.lua", latest)
else
  shell.run("/kova/main.lua")
end
