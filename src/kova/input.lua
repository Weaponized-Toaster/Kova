-- Every controller feeds the same seven buttons: up, down, left, right, a, b, start.
-- Games can also read any single key, and typed text.
-- Sources: Keyboard blocks (the Kova addon's or Tom's Peripherals'), this computer's own keyboard, pocket gamepads (rednet) and a redstone floor mat.
local keymap = require "keymap"
local input = {}

input.buttons = { "up", "down", "left", "right", "a", "b", "start" }
input.PROTOCOL = "kova.pad"
local PAD_TIMEOUT = 2.5 -- seconds without a message before a pad's buttons are released

local KEY_NAMES = { up = "W", down = "S", left = "A", right = "D", a = "SPACE", b = "X", start = "ENTER" }

local sources = {}               -- source name -> {[key code, or a mat's button] = its button, or false}
local pending, presses = {}, {}  -- button presses in order
local pendingKeys, keyPresses = {}, {} -- names of the keys pressed, in order
local pendingText, text = "", ""
local pauseKey                   -- a key code that replaces the usual start keys
local lastWasMat = false
local pendingTouch, touch
local pads = {}                  -- pad computer id -> last message time
local mat, token = {}, nil

function input.configure(matBindings, padToken) mat, token = matBindings or {}, padToken end

local function buttonFor(code)
  local button = keymap[code]
  if pauseKey then
    if code == pauseKey then return "start" end
    if button == "start" then return false end
  end
  return button or false
end

-- id: a key code, or a button's own name. Its button is remembered, so releasing it always lets go of the right one.
local function set(source, id, down)
  local s = sources[source]
  if not s then s = {}; sources[source] = s end
  if not down then
    s[id] = nil
  elseif s[id] == nil then
    local isKey = type(id) == "number"
    local button = isKey and buttonFor(id) or not isKey and id
    s[id] = button
    lastWasMat = source == "mat"
    if button then pending[#pending + 1] = button end
    if isKey then pendingKeys[#pendingKeys + 1] = keys.getName(id) end
  end
end

-- Pause with this key instead of Enter and P, so a game can use those. nil puts them back.
function input.setPauseKey(name) pauseKey = name and keys[name] or nil end

function input.openModems()
  peripheral.find("modem", function(name, modem)
    if modem.isWireless() and not rednet.isOpen(name) then rednet.open(name) end
  end)
end

-- Redstone inputs a floor mat could use, as {device, side}. "computer" means this computer.
function input.redstoneInputs()
  local list = {}
  for _, side in ipairs(redstone.getSides()) do list[#list + 1] = { "computer", side } end
  for _, name in ipairs(peripheral.getNames()) do
    if peripheral.hasType(name, "redstone_relay") then
      for _, side in ipairs(redstone.getSides()) do list[#list + 1] = { name, side } end
    end
  end
  return list
end

function input.readRedstone(device, side)
  if device == "computer" then return redstone.getInput(side) end
  local ok, on = pcall(peripheral.call, device, "getInput", side)
  return ok and on or false
end

function input.readMat()
  for button, bind in pairs(mat) do set("mat", button, input.readRedstone(bind[1], bind[2])) end
end

function input.hasKeyboard() return (peripheral.find("keyboard") or peripheral.find("tm_keyboard")) ~= nil end
function input.hasMat() return next(mat) ~= nil end
function input.padCount()
  local n = 0
  for _ in pairs(pads) do n = n + 1 end
  return n
end

local function padMessage(id, msg, protocol)
  if protocol ~= input.PROTOCOL or type(msg) ~= "table" then return end
  if not token or msg.token ~= token or type(msg.held) ~= "table" then return end
  pads[id] = os.clock()
  local source = "pad" .. id
  if type(msg.keys) == "table" then
    for code in pairs(sources[source] or {}) do
      if not msg.keys[code] then set(source, code, false) end
    end
    for code in pairs(msg.keys) do
      if type(code) == "number" and keys.getName(code) then set(source, code, true) end
    end
    if type(msg.char) == "string" then pendingText = pendingText .. msg.char:sub(1, 1) end
  else -- a gamepad installed by Kova 1.2 or older
    for _, button in ipairs(input.buttons) do set(source, button, msg.held[button] == true) end
  end
  if msg.hello then rednet.send(id, { ack = true }, input.PROTOCOL) end
end

function input.handle(ev)
  local name = ev[1]:gsub("^tm_keyboard_", "keyboard_") -- Tom's keyboard sends the same events with this prefix
  if name == "key" then
    if not ev[3] then set("keyboard", ev[2], true) end
  elseif name == "key_up" then
    set("keyboard", ev[2], false)
  elseif name == "char" then
    pendingText = pendingText .. ev[2]
  elseif name == "keyboard_key" then
    if not ev[4] then set("keyboard:" .. ev[2], ev[3], true) end
  elseif name == "keyboard_key_up" then
    set("keyboard:" .. ev[2], ev[3], false)
  elseif name == "keyboard_char" then
    pendingText = pendingText .. ev[3]
  elseif name == "peripheral_detach" then
    sources["keyboard:" .. ev[2]] = nil -- its key_up events will never arrive
  elseif name == "rednet_message" then
    padMessage(ev[2], ev[3], ev[4])
  elseif name == "redstone" then
    input.readMat()
  end
end

function input.touched(x, y) pendingTouch = { x = x, y = y } end

-- Call once at the start of each frame.
function input.nextFrame()
  presses, pending = pending, {}
  keyPresses, pendingKeys = pendingKeys, {}
  text, pendingText = pendingText, ""
  touch, pendingTouch = pendingTouch, nil
  for id, seen in pairs(pads) do
    if os.clock() - seen > PAD_TIMEOUT then pads[id] = nil; sources["pad" .. id] = nil end
  end
end

-- Forget this frame's presses, so a menu press does not also reach the next screen.
function input.flush()
  presses, pending, touch, pendingTouch = {}, {}, nil, nil
  keyPresses, pendingKeys, text, pendingText = {}, {}, "", ""
end

function input.presses() return presses end
function input.touch() return touch end
function input.pressed(button)
  for _, b in ipairs(presses) do if b == button then return true end end
  return false
end
function input.held(button)
  for _, s in pairs(sources) do
    for _, b in pairs(s) do if b == button then return true end end
  end
  return false
end

-- Keys by their name in CC's keys API: "q", "one", "leftShift", "tab".
function input.keys() return keyPresses end
function input.keyPressed(name)
  for _, key in ipairs(keyPresses) do if keys[key] == keys[name] then return true end end
  return false
end
function input.keyHeld(name)
  local code = keys[name]
  if type(code) ~= "number" then return false end
  for _, s in pairs(sources) do if s[code] ~= nil then return true end end
  return false
end
function input.typed() return text end

-- What to call a button on screen: the key to press, or the button itself for someone on a floor mat.
function input.label(button) return lastWasMat and button:upper() or KEY_NAMES[button] or button:upper() end

return input
