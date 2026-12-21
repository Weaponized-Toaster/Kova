-- Installs or updates Kova on this computer, then deletes itself.
local BASE = "https://raw.githubusercontent.com/Weaponized-Toaster/Kova/main/"

local function say(text, colour)
  term.setTextColour(colour or colours.white)
  print(text)
  term.setTextColour(colours.white)
end

local function stop(text)
  say(text, colours.red)
  say("Nothing was changed. Run this again to retry.", colours.lightGrey)
  error()
end

local function download(path)
  local problem
  for _ = 1, 3 do
    local response, err = http.get(BASE .. path, nil, true)
    if response then
      local data = response.readAll()
      response.close()
      return data or ""
    end
    problem = err
    sleep(1)
  end
  return nil, problem
end

-- The same sum as tools/manifest.py, to notice damaged or outdated downloads.
local function checksum(data)
  local sum = 0
  for i = 1, #data do sum = (sum * 31 + data:byte(i)) % 4294967296 end
  return sum
end

term.clear()
term.setCursorPos(1, 1)
say("KOVA INSTALLER", colours.cyan)
print()
if pocket or turtle or not term.isColour() then stop("Kova needs an Advanced Computer.") end
if not http then stop("Kova needs the internet, but HTTP is turned off in the CC: Tweaked settings.") end

local list, err = download("files.txt")
if not list then stop("Could not reach GitHub: " .. tostring(err)) end
local files = {}
for sum, size, path in list:gmatch("(%d+) (%d+) ([^\r\n]+)") do
  files[#files + 1] = { sum = tonumber(sum), size = tonumber(size), path = path }
end
if #files == 0 then stop("The file list from GitHub was empty.") end

-- Everything is downloaded and checked before anything is written.
local _, row = term.getCursorPos()
local width, done = term.getSize(), 0
local function progress()
  term.setCursorPos(1, row)
  term.write("Downloading " .. done .. "/" .. #files)
  term.setCursorPos(1, row + 1)
  term.setBackgroundColour(colours.cyan)
  term.write((" "):rep(math.floor(width * done / #files)))
  term.setBackgroundColour(colours.black)
end
progress()
local problem
local function worker()
  while not problem do
    local file
    for _, f in ipairs(files) do
      if not f.taken then file = f break end
    end
    if not file then return end
    file.taken = true
    local why
    file.data, why = download("src/" .. file.path)
    if not file.data then
      problem = "Could not download " .. file.path .. ": " .. tostring(why)
    elseif #file.data ~= file.size or checksum(file.data) ~= file.sum then
      problem = file.path .. " did not arrive correctly. If Kova was updated just now, wait 5 minutes."
    else
      done = done + 1
      progress()
    end
  end
end
parallel.waitForAll(worker, worker, worker, worker)
term.setCursorPos(1, row + 2)
print()
if problem then stop(problem) end

local needed = 0
for _, file in ipairs(files) do
  local target = "/" .. file.path
  needed = needed + file.size + 500 - (fs.exists(target) and fs.getSize(target) or 0)
end
if needed > fs.getFreeSpace("/") then stop("Not enough space. Kova needs " .. math.ceil(needed / 1000) .. " KB more.") end

-- Another program's startup file is kept under a new name.
for _, name in ipairs { "startup", "startup.lua" } do
  local path = "/" .. name
  if fs.exists(path) and not fs.isDir(path) then
    local f = fs.open(path, "r")
    local text = f.readAll() or ""
    f.close()
    if not text:find("/kova/main.lua", 1, true) then
      local new, n = "old_startup.lua", 1
      while fs.exists("/" .. new) do
        n = n + 1
        new = "old_startup" .. n .. ".lua"
      end
      fs.move(path, "/" .. new)
      say("Your " .. name .. " is now called " .. new, colours.yellow)
    end
  end
end

for _, file in ipairs(files) do
  local f, why = fs.open("/" .. file.path, "wb")
  if not f then
    say("Could not write " .. file.path .. ": " .. tostring(why), colours.red)
    say("Kova is only partly installed. Run this again.", colours.red)
    error()
  end
  f.write(file.data)
  f.close()
end

-- With "wget run" there is no file to delete.
local me = "/" .. shell.getRunningProgram()
if not fs.isReadOnly(me) then fs.delete(me) end

say("Kova is installed!", colours.lime)
print()
say("Now reboot: type reboot, or hold Ctrl+R.", colours.cyan)
