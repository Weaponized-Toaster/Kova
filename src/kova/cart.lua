-- Finds, writes and runs whatever is in the disk drive.
local cart = {}
local MASTERS = "/kova/carts"
local MANIFEST = "kova.cart"

local function readFile(path)
  local f = fs.open(path, "rb")
  if not f then return nil end
  local s = f.readAll()
  f.close()
  return s
end
cart.readFile = readFile

function cart.writeFile(path, text)
  local ok, err = pcall(function()
    local f = assert(fs.open(path, "w"))
    f.write(text)
    f.close()
  end)
  return ok, err
end

local function safeName(p) return type(p) == "string" and p ~= "" and not p:find("..", 1, true) end

function cart.manifest(dir)
  local path = fs.combine(dir, MANIFEST)
  if not fs.exists(path) or fs.isDir(path) or fs.getSize(path) > 16384 then return nil end
  local m = textutils.unserialise(readFile(path) or "")
  if type(m) ~= "table" or type(m.title) ~= "string" or not safeName(m.main) then return nil end
  if type(m.icon) ~= "table" then m.icon = nil end
  if type(m.version) ~= "number" then m.version = 0 end
  m.author = type(m.author) == "string" and m.author or "Unknown"
  return m
end

-- Cartridges that this console can write.
function cart.masters()
  local list = {}
  if fs.isDir(MASTERS) then
    for _, name in ipairs(fs.list(MASTERS)) do
      local m = cart.manifest(fs.combine(MASTERS, name))
      if m then list[#list + 1] = { dir = fs.combine(MASTERS, name), manifest = m } end
    end
  end
  return list
end

-- kind: nodrive, none, cart, blank, computer (a pocket computer) or other
function cart.scan()
  local result = { kind = "nodrive" }
  for _, name in ipairs(peripheral.getNames()) do
    if peripheral.hasType(name, "drive") then
      local drive = peripheral.wrap(name)
      if not drive.isDiskPresent() then
        result = { kind = "none" }
      else
        local path = drive.hasData() and drive.getMountPath()
        local r = { kind = "other", drive = drive, path = path }
        if path then
          r.manifest = cart.manifest(path)
          if r.manifest then
            r.kind = "cart"
            for _, m in ipairs(cart.masters()) do
              if m.manifest.id and m.manifest.id == r.manifest.id and m.manifest.version > r.manifest.version then
                r.update = m
              end
            end
          elseif not fs.isReadOnly(path) then
            if not drive.getDiskID() then r.kind = "computer"
            elseif #fs.list(path) == 0 then r.kind = "blank" end
          end
        end
        return r
      end
    end
  end
  return result
end

-- Copy a master onto the disk. An existing save.dat is left alone.
function cart.write(master, media)
  local ok, err = pcall(function()
    for _, name in ipairs(fs.list(master.dir)) do
      local to = fs.combine(media.path, name)
      if fs.exists(to) then fs.delete(to) end
      fs.copy(fs.combine(master.dir, name), to)
    end
  end)
  if ok then pcall(media.drive.setDiskLabel, "Kova: " .. master.manifest.title) end
  return ok, err
end

-- Install the gamepad program on a pocket computer sitting in the drive.
function cart.installPad(media, consoleId, token)
  local autostart = 'shell.run("/kovapad/main.lua")\n'
  local startup = fs.combine(media.path, "startup.lua")
  local ok, err = pcall(function()
    local dir = fs.combine(media.path, "kovapad")
    if fs.exists(dir) then fs.delete(dir) end
    fs.makeDir(dir)
    fs.copy("/kova/pad/main.lua", fs.combine(dir, "main.lua"))
    fs.copy("/kova/keymap.lua", fs.combine(dir, "keymap.lua"))
    assert(cart.writeFile(fs.combine(dir, "config"), textutils.serialise({ console = consoleId, token = token })))
  end)
  if not ok then return false, err end
  if fs.exists(startup) or fs.exists(fs.combine(media.path, "startup")) then
    return true, readFile(startup) == autostart -- never replace someone's own startup
  end
  return true, (cart.writeFile(startup, autostart))
end

-- Any file on the cartridge, for the cartridge's own use.
function cart.asset(media, file)
  local data = safeName(file) and readFile(fs.combine(media.path, file))
  if not data then error("Missing file: " .. tostring(file), 3) end
  return data
end

-- Cartridge code gets the Kova API and plain Lua only: no files, peripherals or network.
function cart.load(media, api)
  local env = { k = api }
  for _, name in ipairs { "assert", "error", "ipairs", "next", "pairs", "pcall", "select", "tonumber",
    "tostring", "type", "unpack", "setmetatable", "rawget", "rawset" } do env[name] = _G[name] end
  for _, name in ipairs { "math", "string", "table" } do
    env[name] = {}
    for key, value in pairs(_G[name]) do env[name][key] = value end
  end
  env._G = env
  local function run(file)
    local fn, err = load(cart.asset(media, file), "@" .. file, "t", env)
    if not fn then error(err, 0) end
    return fn()
  end
  api.include = run
  local game = run(media.manifest.main)
  if type(game) ~= "table" or type(game.update) ~= "function" or type(game.draw) ~= "function" then
    error("Game must return a table with update and draw", 0)
  end
  return game
end

return cart
