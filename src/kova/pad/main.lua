-- Kova gamepad, for a pocket computer with a wireless modem.
local dir = fs.getDir(shell.getRunningProgram())
local keymap = dofile(fs.combine("/", dir, "keymap.lua"))
local PROTOCOL = "kova.pad"

local f = fs.open(fs.combine("/", dir, "config"), "r")
local config = f and textutils.unserialise(f.readAll())
if f then f.close() end
if type(config) ~= "table" then
  printError("Not paired. Put this pocket computer in Kova's disk drive.")
  return
end

local colour = term.isColour()
local held = {}     -- buttons, for the picture
local heldKeys = {} -- every key, for games
local lastAck

local function openModem()
  peripheral.find("modem", function(name, modem)
    if modem.isWireless() then rednet.open(name) end
  end)
  return rednet.isOpen()
end

local function send(hello, char)
  if rednet.isOpen() then
    rednet.send(config.console, { token = config.token, held = held, keys = heldKeys, char = char, hello = hello }, PROTOCOL)
  end
end

local function key(x, y, label, button)
  local on = held[button]
  term.setCursorPos(x, y)
  term.setBackgroundColour(on and (colour and colours.cyan or colours.white) or colours.grey)
  term.setTextColour(on and colours.black or colours.white)
  term.write(label)
  term.setBackgroundColour(colours.black)
end

local function draw()
  term.setBackgroundColour(colours.black)
  term.clear()
  term.setCursorPos(2, 2)
  term.setTextColour(colour and colours.cyan or colours.white)
  term.write("KOVA GAMEPAD")
  term.setCursorPos(2, 4)
  local linked = lastAck and os.clock() - lastAck < 3
  term.setTextColour(colours.white)
  term.write(not rednet.isOpen() and "Needs a wireless modem" or linked and "Connected" or "Looking for Kova...")
  key(6, 8, " ^ ", "up")
  key(2, 10, " < ", "left")
  key(10, 10, " > ", "right")
  key(6, 12, " v ", "down")
  key(17, 9, " SPACE ", "a")
  key(17, 11, " X ", "b")
  key(9, 15, " ENTER ", "start")
  term.setTextColour(colours.lightGrey)
  term.setCursorPos(2, 17) term.write("Move: WASD or arrows")
  term.setCursorPos(2, 18) term.write("Games get every key")
end

openModem()
send(true)
draw()
local timer = os.startTimer(1)
while true do
  local ev = { os.pullEvent() }
  if ev[1] == "key" and not ev[3] or ev[1] == "key_up" then
    local down = ev[1] == "key" or nil
    heldKeys[ev[2]] = down
    if keymap[ev[2]] then held[keymap[ev[2]]] = down end
    send()
    draw()
  elseif ev[1] == "char" then
    send(false, ev[2])
  elseif ev[1] == "timer" and ev[2] == timer then
    send(true)
    draw()
    timer = os.startTimer(1)
  elseif ev[1] == "rednet_message" and ev[2] == config.console and ev[4] == PROTOCOL then
    lastAck = os.clock()
  elseif ev[1] == "peripheral" then
    openModem()
  end
end
