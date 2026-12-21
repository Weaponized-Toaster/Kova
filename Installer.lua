-- Installs or updates Kova on this computer, then deletes itself.
--   Installer        Kova, for playing games
--   Installer dev    Kova Dev, for making them too
-- Kova also runs this to update itself, and passes { progress = function(done, total), dev = true or nil }.
local option = ...
local kova = type(option) == "table" and option or nil
local dev
if kova then dev = kova.dev else dev = option and option:lower() == "dev" end
local BASE = "https://raw.githubusercontent.com/Weaponized-Toaster/Kova/main/"

local function say(text, colour)
  if kova then return end
  term.setTextColour(colour or colours.white)
  print(text)
  term.setTextColour(colours.white)
end

local function stop(text)
  if kova then error(text .. " Nothing was changed.", 0) end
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

if not kova then
  term.clear()
  term.setCursorPos(1, 1)
end
say("KOVA INSTALLER", colours.cyan)
say("")
if pocket or turtle or not term.isColour() then stop("Kova needs an Advanced Computer.") end
if option and not kova and not dev then stop("There is no \"" .. option .. "\" version. Use: Installer dev") end
if not http then stop("Kova needs the internet, but HTTP is turned off in the CC: Tweaked settings.") end

-- What Kova Dev adds comes first, because the files that start Kova must be written last.
local files = {}
local function addList(folder, target)
  local list, err = download(folder == "src/" and "files.txt" or folder .. "files.txt")
  if not list then stop("Could not reach GitHub: " .. tostring(err)) end
  local before = #files
  for sum, size, path in list:gmatch("(%d+) (%d+) ([^\r\n]+)") do
    files[#files + 1] = { sum = tonumber(sum), size = tonumber(size), from = folder .. path, path = target .. path }
  end
  if #files == before then stop("The file list from GitHub was empty.") end
end
if dev then addList("dev/", "kova/dev/") end
addList("src/", "")

-- Everything is downloaded and checked before anything is written.
local _, row = term.getCursorPos()
local width, done = term.getSize(), 0
local function progress()
  if kova then return kova.progress(done, #files) end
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
    file.data, why = download(file.from)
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
if not kova then term.setCursorPos(1, row + 2) end
say("")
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

-- Installing plain Kova takes the editor away again. Games in /kova_games stay.
if not dev and fs.exists("/kova/dev") then fs.delete("/kova/dev") end

for _, file in ipairs(files) do
  local f, why = fs.open("/" .. file.path, "wb")
  if not f then
    if kova then error("Could not write " .. file.path .. ". Kova is only partly updated. Try again.", 0) end
    say("Could not write " .. file.path .. ": " .. tostring(why), colours.red)
    say("Kova is only partly installed. Run this again.", colours.red)
    error()
  end
  f.write(file.data)
  f.close()
end

if kova then return end -- the running program is Kova itself, so do not delete it

-- With "wget run" there is no file to delete.
local me = "/" .. shell.getRunningProgram()
if not fs.isReadOnly(me) then fs.delete(me) end

say(dev and "Kova Dev is installed!" or "Kova is installed!", colours.lime)
say("")
say("Now reboot: type reboot, or hold Ctrl+R.", colours.cyan)
