-- Kova: a cartridge game console for CC: Tweaked.
local gfx = require "gfx"
local gpu = require "gpu"
local input = require "input"
local sound = require "sound"
local cart = require "cart"
local verify = require "verify"
local store = require "store"

-- The development version has an editor, which takes over the computer's own screen. See dev/main.lua.
local studio = fs.exists("/kova/dev/main.lua") and require "dev.main"
local newVersion = ... -- from startup.lua, if there is one
local VERSION = (cart.readFile("/kova/version.txt") or "?"):gsub("%s", "")
local FRAME = 0.05
local DATA = "/kova_data"

---------------------------------------------------------------- settings

local config = textutils.unserialise(fs.exists(DATA) and cart.readFile(DATA) or "")
if type(config) ~= "table" then config = {} end
if type(config.mat) ~= "table" then config.mat = {} end
if type(config.trusted) ~= "table" then config.trusted = {} end
if config.sound == nil then config.sound = true end
if not config.token then
  config.token = ("%08x%08x"):format(math.random(0, 2 ^ 31 - 1), os.epoch("utc") % 2 ^ 31)
end
local function saveConfig() cart.writeFile(DATA, textutils.serialise(config)) end
saveConfig()
sound.enabled = config.sound
input.configure(config.mat, config.token)

---------------------------------------------------------------- look and sound

local WHITE, ORANGE, SKY, YELLOW, LIME, PINK = 0, 1, 3, 4, 5, 6
local GREY, SILVER, CYAN, PURPLE, NAVY, RED, BLACK = 7, 8, 9, 10, 11, 14, 15
local PALETTE = {
  [0] = 0xF4F4FA, 0xFF8A3D, 0xC04CF0, 0x6EC6FF, 0xFFD34E, 0x7CE38B, 0xFF6FAE, 0x3A3F5C,
  0x9AA3C7, 0x36E0D0, 0x8B5CF6, 0x232849, 0x8A5A3C, 0x2F9E62, 0xF0506E, 0x0E1022,
}
local MOVE = { { 0, "hat", 12, 0.6 } }
local OK = { { 0, "bit", 12, 0.8 }, { 2, "bit", 19, 0.8 } }
local BACK = { { 0, "bit", 12, 0.6 }, { 2, "bit", 7, 0.6 } }
local LAND = { { 0, "basedrum", 8, 1.2 }, { 0, "hat", 6, 1 }, { 3, "bit", 12, 0.8 }, { 5, "bit", 19, 0.8 }, { 7, "bit", 24, 0.8 } }
local EJECT = { { 0, "hat", 6, 1 }, { 1, "bit", 12, 0.6 }, { 3, "bit", 5, 0.6 } }
local LAUNCH = { { 0, "bit", 12, 0.8 }, { 2, "bit", 16, 0.8 }, { 4, "bit", 19, 0.8 }, { 6, "bit", 24, 1 } }
local ERROR = { { 0, "didgeridoo", 6, 1 }, { 4, "didgeridoo", 3, 1 } }
local JINGLE = {
  { 0, "pling", 6, 1 }, { 4, "pling", 10, 1 }, { 8, "pling", 13, 1 }, { 12, "pling", 18, 1.2 },
  { 12, "bell", 6, 0.8 }, { 18, "bell", 18, 0.8 },
}

---------------------------------------------------------------- state

local app = { running = true, frame = 0, media = { kind = "nodrive" }, keyboard = false }
local monitorName, monitorProblem
local screens = {}
local current

local function go(screen)
  local project = current and current.project
  app.wipe = nil
  input.setPauseKey(nil)
  current = screen
  input.flush()
  if project and not screen.project then studio.stopped() end
end

-- Like go, but the new screen opens up from the middle.
local WIPE = 5 -- frames
local function open(screen)
  go(screen)
  app.wipe = WIPE
end

-- from: what was in the drive before, to animate the change.
local function goHome(from)
  sound.stopAll()
  gpu.release()
  gfx.palette(PALETTE)
  open(screens.home(from))
end

-- Status on the computer's own screen; games only appear on the monitor.
local lastStatus
local function status()
  if studio then return studio.draw() end
  local line = monitorProblem or (gpu.name() and gpu.describe() or "Playing on the monitor.")
  local key = line .. tostring(app.keyboard) .. input.padCount() .. tostring(input.hasMat()) .. tostring(sound.hasSpeaker())
  if key == lastStatus then return end
  lastStatus = key
  term.setBackgroundColour(colours.black)
  term.clear()
  local function at(y, colour, text)
    term.setCursorPos(2, y)
    term.setTextColour(colour)
    term.write(text)
  end
  at(2, colours.cyan, "KOVA " .. VERSION)
  at(4, monitorProblem and colours.orange or colours.white, line)
  at(5, colours.lightGrey, "Keyboard:  " .. (app.keyboard and "yes" or "none"))
  at(6, colours.lightGrey, "Gamepads:  " .. input.padCount())
  at(7, colours.lightGrey, "Floor mat: " .. (input.hasMat() and "set up" or "not set up"))
  at(8, colours.lightGrey, "Speaker:   " .. (sound.hasSpeaker() and "yes" or "none"))
  at(10, colours.white, "Keys (Keyboard block, or here):")
  at(11, colours.lightGrey, "Move   WASD or arrows")
  at(12, colours.lightGrey, "OK     Space or Z")
  at(13, colours.lightGrey, "Back   X or Backspace")
  at(14, colours.lightGrey, "Pause  Enter or P")
  at(17, colours.grey, "Hold Ctrl+T to quit to CraftOS")
end

-- A GPU screen if there is a big enough one, otherwise an advanced monitor.
-- With gpuOnly, an advanced monitor that is already in use is left alone.
local function findScreen(gpuOnly)
  local ready, new, gpuProblem = gpu.find()
  if ready then
    monitorName, monitorProblem = nil, nil
    gfx.attachGpu()
    -- What a game drew or loaded on the old GPU screen is gone.
    if new and gpu.inUse() and current.playing then current.restart() end
    return
  end
  if gpuOnly and monitorName then return end
  gfx.detach()
  monitorName = nil
  monitorProblem = gpuProblem or "Connect an advanced monitor, 4 wide by 3 tall."
  for _, name in ipairs(peripheral.getNames()) do
    if peripheral.hasType(name, "monitor") then
      local m = peripheral.wrap(name)
      if m.isColour() then
        if m.getTextScale() ~= 0.5 then m.setTextScale(0.5) end
        local w, h = m.getSize()
        if w >= gfx.cw and h >= gfx.ch then
          monitorName, monitorProblem = name, nil
          gfx.attach(m)
          if gpu.inUse() and current.playing then current.restart() end
          return
        end
        monitorProblem = gpuProblem or "Monitor too small: Kova needs 4 wide by 3 tall."
      end
    end
  end
end

---------------------------------------------------------------- drawing helpers

local function stars()
  for i = 1, 26 do
    local speed = 1 + i % 3
    local x = (i * 47 + app.frame * speed * 0.25) % gfx.w
    gfx.pixel(x, (i * 31) % gfx.h, i % 3 == 0 and SILVER or GREY)
  end
end

local function header()
  gfx.print("KOVA", 6, 4, CYAN, 2)
  gfx.text("KEYBOARD", 47, 2, app.keyboard and LIME or GREY)
  gfx.text("GAMEPAD", 57, 2, input.padCount() > 0 and LIME or GREY)
  gfx.text("MAT", 66, 2, input.hasMat() and LIME or GREY)
  gfx.text("SOUND", 71, 2, sound.hasSpeaker() and sound.enabled and LIME or GREY)
  gfx.rect(0, 17, gfx.w, 1, GREY)
end

-- A row or column of buttons, driven by buttons or monitor touch.
local function menu(items, vertical)
  local m = { items = items, selected = 1 }
  local function layout()
    local boxes = {}
    if vertical then
      for i, item in ipairs(m.items) do
        boxes[i] = { x = 28, y = vertical + (i - 1) * 12, w = 102, h = 9, item = item }
      end
    else
      local total = -6
      for _, item in ipairs(m.items) do total = total + #item[1] * 2 + 8 + 6 end
      local x = math.floor((gfx.w - total) / 4) * 2
      for i, item in ipairs(m.items) do
        boxes[i] = { x = x, y = 99, w = #item[1] * 2 + 8, h = 9, item = item }
        x = x + boxes[i].w + 6
      end
    end
    return boxes
  end
  function m.update()
    if m.selected > #m.items then m.selected = #m.items end
    local back, forward = vertical and "up" or "left", vertical and "down" or "right"
    for _, b in ipairs(input.presses()) do
      if b == back or b == forward then
        m.selected = (m.selected - 1 + (b == forward and 1 or -1)) % #m.items + 1
        sound.play(MOVE)
      elseif b == "a" or b == "start" then
        sound.play(OK)
        return m.items[m.selected][2]()
      end
    end
    local t = input.touch()
    if t then
      for i, box in ipairs(layout()) do
        if t.x >= box.x and t.x < box.x + box.w and t.y >= box.y and t.y < box.y + box.h then
          m.selected = i
          sound.play(OK)
          return box.item[2]()
        end
      end
    end
  end
  -- offset moves the whole menu down, in steps of 3 pixels.
  function m.draw(offset)
    offset = offset or 0
    local boxes = layout()
    local goal = boxes[math.min(m.selected, #boxes)]
    local at = m.highlight or { x = goal.x, y = goal.y, w = goal.w }
    m.highlight = at
    for _, axis in ipairs { "x", "y", "w" } do
      at[axis] = at[axis] + (goal[axis] - at[axis]) * 0.55
      if math.abs(goal[axis] - at[axis]) < 2 then at[axis] = goal[axis] end
    end
    for _, box in ipairs(boxes) do gfx.rect(box.x, box.y + offset, box.w, box.h, NAVY) end
    -- Kept on the 2x3 grid, where an advanced monitor can show it cleanly.
    gfx.rect(math.floor(at.x / 2) * 2, math.floor(at.y / 3) * 3 + offset, math.floor(at.w / 2) * 2, goal.h, CYAN)
    for _, box in ipairs(boxes) do
      local on = box == goal and math.abs(at.x - goal.x) + math.abs(at.y - goal.y) < 6
      gfx.text(box.item[1], box.x / 2 + 2, (box.y + offset) / 3 + 1, on and BLACK or SILVER)
    end
  end
  return m
end

-- Break a message into lines that fit the screen.
local function wrap(message, width)
  local lines, line = {}, ""
  for word in tostring(message):gmatch("%S+") do
    while #word > width do
      if line ~= "" then lines[#lines + 1] = line; line = "" end
      lines[#lines + 1] = word:sub(1, width)
      word = word:sub(width + 1)
    end
    if line == "" then line = word
    elseif #line + 1 + #word <= width then line = line .. " " .. word
    else lines[#lines + 1] = line; line = word end
  end
  if line ~= "" then lines[#lines + 1] = line end
  return lines
end

-- text: a string, or a list of them. items: buttons. B presses the first, or the one numbered items.back.
function screens.message(title, text, colour, items)
  local lines = {}
  for _, part in ipairs(type(text) == "table" and text or { tostring(text) }) do
    for _, line in ipairs(part == "" and { "" } or wrap(part, 74)) do lines[#lines + 1] = line end
  end
  local m = menu(items or { { "OK", goHome } })
  return {
    media = items ~= nil and not items.stay, -- a question about the disk goes away with it
    update = function()
      if input.pressed("b") then sound.play(BACK) return m.items[items and items.back or 1][2]() end
      return m.update()
    end,
    draw = function()
      gfx.clear(BLACK)
      header()
      gfx.printCentre(title, 30, colour or WHITE, 2)
      for i = 1, math.min(#lines, 14) do gfx.textCentre(lines[i], 15 + i, SILVER) end
      m.draw()
    end,
  }
end

---------------------------------------------------------------- updating

-- Runs the newest installer, which checks every download before it changes anything.
local function update()
  local function show(done, total)
    gfx.clear(BLACK)
    header()
    gfx.printCentre("UPDATING", 39, WHITE, 2)
    gfx.rect(30, 57, 98, 6, NAVY)
    gfx.rect(30, 57, math.floor(49 * done / total) * 2, 6, CYAN)
    gfx.textCentre(done < total and "Keep the computer on" or "Done! Restarting", 24, SILVER)
    pcall(gfx.present)
    if studio then studio.updating(done, total) end
  end
  sound.stopAll()
  show(0, 1)
  local ok, err = pcall(function()
    local response = assert(http.get({ url = "https://raw.githubusercontent.com/Weaponized-Toaster/Kova/main/Installer.lua", timeout = 15 }))
    local code = response.readAll()
    response.close()
    assert(load(code, "@Installer", "t", _ENV))({ progress = show, dev = studio and true })
  end)
  if ok then
    show(1, 1)
    sleep(1)
    os.reboot()
  end
  -- Anything could have been plugged in or let go of meanwhile.
  app.rescan = true
  findScreen()
  input.flush()
  sound.play(ERROR)
  open(screens.message("UPDATE FAILED", { tostring(err), "You can keep playing. Kova asks again the next time it starts." }, RED))
end

local function afterBoot()
  goHome()
  if not newVersion then return end
  open(screens.message("UPDATE KOVA?", { "Kova " .. newVersion .. " is out. You have " .. VERSION .. ".", "", "Your settings and cartridges are kept." }, CYAN,
    { { "UPDATE", update }, { "LATER", goHome }, back = 2, stay = true }))
  newVersion = nil
end

---------------------------------------------------------------- boot

function screens.boot()
  local letters = { { "K", CYAN }, { "O", SKY }, { "V", PURPLE }, { "A", PINK } }
  local frame = 0
  return {
    update = function()
      if frame == 6 then sound.play(JINGLE) end
      frame = frame + 1
      if frame > 55 or #input.presses() > 0 or input.touch() then afterBoot() end
    end,
    draw = function()
      gfx.clear(BLACK)
      stars()
      for i, l in ipairs(letters) do
        local t = math.min(1, math.max(0, (frame - i * 4) / 10))
        local y = 36 - (1 - t) ^ 3 * 80
        gfx.print(l[1], 25 + (i - 1) * 28, math.floor(y / 3) * 3, l[2], 8)
      end
      local w = math.min(108, math.max(0, (frame - 26) * 9))
      gfx.rect(25, 84, w, 3, WHITE)
      if frame > 36 then gfx.textCentre("INSERT  .  PLAY  .  REPEAT", 31, SILVER) end
    end,
  }
end

---------------------------------------------------------------- home

local SLOT = 21 -- where a cartridge rests
local ABOVE = -39 -- out of sight behind the header

local function hasDisk(media) return media.kind ~= "none" and media.kind ~= "nodrive" end

-- An advanced monitor needs whole rows of cells; a GPU screen can move by single pixels.
local function smooth(y) return gpu.name() and math.floor(y) or math.floor(y / 3 + 0.5) * 3 end

local function drawCartridge(y, media)
  y = smooth(y)
  local x = 48
  gfx.rect(x, y, 62, 54, SILVER)
  gfx.rect(x, y, 62, 3, WHITE)
  gfx.rect(x + 8, y + 48, 46, 6, GREY)
  for i = 0, 6 do gfx.rect(x + 10 + i * 6, y + 51, 4, 3, YELLOW) end
  gfx.rect(x + 10, y + 6, 42, 39, NAVY)
  if media.icon then
    local s = media.icon
    local scale = math.max(1, math.floor(math.min(38 / s.w, 36 / s.h)))
    gfx.sprite(s, x + 31 - s.w * scale / 2, y + 25 - s.h * scale / 2, scale)
  end
end

local function refreshMedia()
  local media = cart.scan()
  if media.manifest and media.manifest.icon then
    local ok, sprite = pcall(gfx.newSprite, media.manifest.icon)
    if ok and sprite.w > 0 and sprite.w <= 38 and sprite.h <= 36 then media.icon = sprite end
  end
  if media.kind == "cart" then
    local files = cart.files(media)
    media.warnings = files and verify.check(files) or { "The disk has too much on it to check" }
    media.fingerprint = files and #media.warnings > 0 and cart.fingerprint(files)
    media.canErase = not fs.isReadOnly(media.path)
  end
  app.media = media
end

local function trust(fingerprint)
  if not fingerprint then return end
  table.insert(config.trusted, 1, fingerprint)
  config.trusted[51] = nil
  saveConfig()
end

local function isTrusted(media)
  for _, f in ipairs(config.trusted) do if f == media.fingerprint then return true end end
  return #media.warnings == 0
end

-- The player decides. What was found is shown, never hidden.
local function warn(warnings, no, yes)
  local lines = { "Kova checked this game's files and found things that could be malicious:", "" }
  for i, w in ipairs(warnings) do
    if i > 6 then
      lines[#lines + 1] = "and " .. #warnings - 6 .. " more"
      break
    end
    lines[#lines + 1] = "- " .. w
  end
  sound.play(ERROR)
  open(screens.message("WARNING", lines, ORANGE, { no, yes }))
end

local function writeCartridge(master)
  local media = app.media
  local ok, err = cart.write(master, media)
  refreshMedia()
  if ok then goHome() else open(screens.message("WRITE FAILED", err, RED)) end
end

local function deleteGame()
  open(screens.message("DELETE GAME?", { "This erases " .. app.media.manifest.title .. " and its saved scores,",
    "along with anything else on the disk.",
    "It cannot be undone." }, RED, {
    { "KEEP IT", goHome },
    { "DELETE", function()
      local ok, err = cart.erase(app.media)
      refreshMedia()
      if ok then goHome() else open(screens.message("DELETE FAILED", err, RED)) end
    end },
  }))
end

-- Type a game's ID with number keys, or pick the digits on screen.
function screens.install()
  local PAD = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "DEL", "0", "OK" }
  local id, at, busy = "", 1, nil
  local screen = { media = true }

  local function finish(game, problem)
    if current ~= screen then return end
    if not game then return open(screens.message("NOT INSTALLED", problem, RED, { { "BACK", function() open(screens.install()) end } })) end
    local function install()
      local ok, err = cart.install(game, app.media)
      refreshMedia()
      if not ok then return open(screens.message("INSTALL FAILED", err, RED)) end
      goHome()
      sound.play(LAND)
    end
    local warnings = verify.check(game.files)
    if #warnings == 0 then return install() end
    warn(warnings, { "CANCEL", goHome }, { "INSTALL ANYWAY", function()
      trust(cart.fingerprint(game.files))
      install()
    end })
  end

  local function press(key)
    if key == "DEL" then id = id:sub(1, -2)
    elseif key ~= "OK" then id = id .. key
    elseif id ~= "" then
      sound.play(OK)
      busy = 0
      return store.fetch(id:match("^0*(%d+)$"), config.site, finish)
    end
    sound.play(MOVE)
  end
  local function box(i) return 42 + (i - 1) % 3 * 26, 57 + math.floor((i - 1) / 3) * 12, 22, 9 end

  function screen.update()
    if busy then
      busy = busy + 1
      if input.pressed("b") then store.cancel() busy = nil sound.play(BACK) end
      return
    end
    for digit in input.typed():gmatch("%d") do
      press(digit)
      at = 12 -- so that Space goes on
    end
    if input.keyPressed("backspace") then return press("DEL") end
    for _, b in ipairs(input.presses()) do
      if b == "b" then store.cancel() sound.play(BACK) return goHome() end
      if b == "start" then return press("OK") end
      if b == "a" then
        press(PAD[at])
        if busy then return end
      else
        local x, y = (at - 1) % 3, math.floor((at - 1) / 3)
        x = (x + (b == "right" and 1 or b == "left" and -1 or 0)) % 3
        y = (y + (b == "down" and 1 or b == "up" and -1 or 0)) % 4
        at = y * 3 + x + 1
        sound.play(MOVE)
      end
    end
    local t = input.touch()
    for i = 1, t and #PAD or 0 do
      local x, y, w, h = box(i)
      if t.x >= x and t.x < x + w and t.y >= y and t.y < y + h then
        at = i
        return press(PAD[i])
      end
    end
  end

  function screen.draw()
    gfx.clear(BLACK)
    stars()
    header()
    gfx.printCentre("GAME ID", 21, SILVER, 1)
    -- Long IDs are drawn smaller. Past 38 digits, only the end shows.
    local size = 4
    while size > 1 and gfx.printWidth(id, size) > gfx.w - 4 do size = size - 1 end
    gfx.printCentre(id == "" and "?" or id:sub(-38), 30 + math.floor((20 - size * 5) / 6) * 3, id == "" and GREY or YELLOW, size)
    if busy then
      gfx.printCentre("DOWNLOADING", 63, WHITE, 2)
      gfx.rect(30, 78, 98, 6, NAVY)
      gfx.rect(30 + math.floor((math.sin(busy / 6) + 1) * 19) * 2, 78, 22, 6, CYAN)
      gfx.textCentre(input.label("b") .. "  Cancel", 32, GREY)
      return
    end
    for i, key in ipairs(PAD) do
      local x, y, w, h = box(i)
      gfx.rect(x, y, w, h, i == at and CYAN or NAVY)
      gfx.text(key, math.floor((x + w / 2) / 2 - #key / 2 + 0.5), y / 3 + 1, i == at and BLACK or SILVER)
    end
    gfx.textCentre("Find games at " .. store.SITE, 36, SILVER)
  end
  return screen
end

local function installPad()
  local ok, detail = cart.installPad(app.media, os.getComputerID(), config.token)
  if not ok then return open(screens.message("INSTALL FAILED", detail, RED)) end
  open(screens.message("GAMEPAD READY", (detail
    and "Take the pocket computer out of the drive and open it. The gamepad starts when it turns on."
    or "It already has its own startup file, which was left alone. Run kovapad/main on it to start the gamepad.")
    .. " It needs a wireless modem, and so does this console.", LIME))
end

-- Shutters close over the home screen, then the game starts.
local function launch(media, home)
  local frame = 0
  sound.play(LAUNCH)
  go({
    media = true,
    update = function()
      frame = frame + 1
      if frame > 16 then screens.play(media) end
    end,
    draw = function()
      home.draw()
      local h = math.min(19, math.max(0, frame - 3) * 2) * 3
      if h == 0 then return end
      gfx.rect(0, 0, gfx.w, h, BLACK)
      gfx.rect(0, gfx.h - h, gfx.w, h, BLACK)
      if h < gfx.h / 2 then
        gfx.rect(0, h - 3, gfx.w, 3, CYAN)
        gfx.rect(0, gfx.h - h, gfx.w, 3, CYAN)
      end
    end,
  })
end

-- Frames of the insert animation. The wait leaves time to look up from the disk drive.
local WAIT, FALL, SETTLE = 14, 11, 9

function screens.home(from)
  local media = app.media
  local items, title, hint = {}, nil, nil
  local screen
  local inserting = from and hasDisk(media)
  local ejecting = from and hasDisk(from) and not hasDisk(media)
  local frame = 0
  local landed = WAIT + FALL
  if media.kind == "cart" then
    local count = #media.warnings
    title = media.manifest.title
    hint = "by " .. media.manifest.author:sub(1, 40) .. (count == 0 and "  -  checked" or "  -  " .. count .. (count == 1 and " warning" or " warnings"))
    items[1] = { "PLAY", function()
      if media.manifest.gpu and not gpu.name() then
        return open(screens.message("NEEDS A GPU", { media.manifest.title .. " draws in 3D, which needs Tom's GPU and its monitors.",
          "It can't be played on an Advanced Monitor." }))
      end
      if isTrusted(media) then return launch(media, screen) end
      warn(media.warnings, { "BACK", goHome }, { "PLAY ANYWAY", function()
        trust(media.fingerprint)
        launch(media, screens.home())
      end })
    end }
    if media.update then items[#items + 1] = { "UPDATE", function() writeCartridge(media.update) end } end
    if media.canErase then items[#items + 1] = { "DELETE GAME", deleteGame } end
  elseif media.kind == "blank" then
    title, hint = "BLANK DISK", "Choose a game to write onto it"
    for _, m in ipairs(cart.masters()) do
      items[#items + 1] = { m.manifest.title:upper(), function() writeCartridge(m) end }
    end
    items[#items + 1] = { "INSTALL NEW GAME", function() open(screens.install()) end }
  elseif media.kind == "computer" then
    title, hint = "POCKET COMPUTER", "Turn it into a wireless Kova gamepad"
    items[1] = { "INSTALL GAMEPAD", installPad }
  elseif media.kind == "other" then
    title, hint = "NOT A CARTRIDGE", "This disk has something else on it, so Kova left it alone"
  elseif media.kind == "nodrive" then
    title, hint = "NO DISK DRIVE", "Place a disk drive next to the computer"
  else
    title, hint = "INSERT CARTRIDGE", "Put a floppy disk in the drive"
  end
  items[#items + 1] = { "SETTINGS", function() open(screens.settings()) end }
  local m = menu(items)
  local done = inserting and landed + SETTLE or ejecting and 9 or 0
  local emptyY = app.cartY or SLOT -- an ejected cartridge leaves from wherever it was
  if ejecting then sound.play(EJECT) end

  screen = { media = true } -- rebuilt when the disk changes
  function screen.update()
    frame = frame + 1
    if inserting and frame < done then
      local skip = #input.presses() > 0 or input.touch()
      if frame == landed or skip and frame < landed then sound.play(LAND) end
      if skip then frame = done end
      return
    end
    return m.update()
  end

  local function emptySlot()
    app.cartY = nil
    gfx.frame(48, SLOT, 62, 54, GREY)
  end

  function screen.draw()
    gfx.clear(BLACK)
    stars()
    local waiting = inserting and frame < landed
    if inserting and frame < done then
      emptySlot()
      if frame >= WAIT then
        local t = math.min(1, (frame - WAIT) / FALL)
        local bump = (frame == landed or frame == landed + 1) and 3 or 0
        app.cartY = ABOVE + (SLOT - ABOVE) * t * t + bump
        drawCartridge(app.cartY, media)
        if bump > 0 then gfx.frame(44, SLOT - 3, 70, 63, WHITE) end
      end
    elseif hasDisk(media) then
      app.cartY = SLOT
      drawCartridge(SLOT, media)
      -- A glint runs over it now and then.
      local glint = (frame - done) % 120
      if glint < 16 then gfx.rect(48 + glint * 4, SLOT, 2, 54, WHITE) end
    else
      emptySlot()
      if ejecting and frame < done then
        app.cartY = emptyY + (ABOVE - emptyY) * (frame / done) ^ 2
        drawCartridge(app.cartY, from)
      end
    end
    if waiting and frame < WAIT or not hasDisk(media) and frame >= done then
      local y = 33 + math.floor(math.sin(app.frame / 6) * 2 + 0.5) * 3
      gfx.rect(76, y, 6, 15, CYAN)
      for i = 0, 2 do gfx.rect(70 + i * 2, y + 15 + i * 3, 18 - i * 4, 3, CYAN) end
    end
    gfx.rect(0, 0, gfx.w, 17, BLACK) -- cartridges come and go behind the header
    header()
    if waiting then
      gfx.printCentre("INSERT CARTRIDGE", 78, frame < WAIT and WHITE or GREY, 2)
    else
      local full = title:sub(1, 19)
      local shown = inserting and (frame - landed + 1) * 3 or #full
      gfx.print(full:sub(1, shown), math.floor((gfx.w - gfx.printWidth(full, 2)) / 2), 78, WHITE, 2)
      local line = hint
      if media.kind == "cart" and media.manifest.gpu and not gpu.name() then line = "Needs Tom's GPU and its monitors" end -- one can be added meanwhile
      if not inserting or frame >= done then gfx.textCentre(line:sub(1, 76), 30, SILVER) end
      m.draw(inserting and math.max(0, done - frame - 3) * 3 or 0)
    end
  end
  return screen
end

---------------------------------------------------------------- settings

function screens.settings()
  local m
  local function label() return "Sound: " .. (config.sound and "on" or "off") end
  m = menu({
    { label(), function()
      config.sound = not config.sound
      sound.enabled = config.sound
      saveConfig()
      m.items[1][1] = label()
    end },
    { input.hasMat() and "Floor mat: set up again" or "Floor mat: set up", function() open(screens.matSetup()) end },
    { "Gamepad: how to connect", function()
      open(screens.message("GAMEPAD", "Put a wireless modem on this computer and craft one onto a pocket computer. "
        .. "Open the pocket computer once so it gets an ID, close it, then put it in the disk drive and choose "
        .. "INSTALL GAMEPAD. Aim beside the monitor before opening it, so its window does not cover the game."))
    end },
    { "Back", goHome },
  }, 42)
  return {
    update = function()
      if input.pressed("b") then sound.play(BACK) return goHome() end
      return m.update()
    end,
    draw = function()
      gfx.clear(BLACK)
      header()
      gfx.printCentre("SETTINGS", 24, WHITE, 2)
      m.draw()
      gfx.textCentre("Kova " .. VERSION, 35, GREY)
    end,
  }
end

-- Learn which redstone input belongs to which button by watching for one to switch on.
function screens.matSetup()
  local names = { up = "UP", down = "DOWN", left = "LEFT", right = "RIGHT", a = "A", b = "B", start = "START" }
  local step, learned, used = 1, {}, {}
  local function scan()
    local now = {}
    for _, r in ipairs(input.redstoneInputs()) do now[r[1] .. ":" .. r[2]] = input.readRedstone(r[1], r[2]) end
    return now
  end
  local before = scan()
  input.configure({}, config.token)
  local function finish()
    if next(learned) then config.mat = learned; saveConfig() end
    input.configure(config.mat, config.token)
    goHome()
  end
  local function advance()
    step = step + 1
    if step > #input.buttons then finish() end
  end
  local m = menu({ { "SKIP THIS ONE", advance }, { "CANCEL", function() learned = {}; finish() end } })
  return {
    update = function()
      local old = before
      before = scan()
      for _, r in ipairs(input.redstoneInputs()) do
        local key = r[1] .. ":" .. r[2]
        if before[key] and old[key] == false and not used[key] then
          used[key] = true
          learned[input.buttons[step]] = r
          sound.play(OK)
          return advance()
        end
      end
      return m.update()
    end,
    draw = function()
      gfx.clear(BLACK)
      header()
      gfx.printCentre("FLOOR MAT", 24, WHITE, 2)
      gfx.textCentre("Step on the plate for", 15, SILVER)
      gfx.printCentre(names[input.buttons[step] or "start"], 54, YELLOW, 4)
      gfx.textCentre(("%d of %d"):format(math.min(step, #input.buttons), #input.buttons), 28, GREY)
      m.draw()
    end,
  }
end

---------------------------------------------------------------- playing

-- Run cartridge code. On error, show it and return false.
local function guard(fn, ...)
  if not fn then return true end
  local ok, err = pcall(fn, ...)
  if ok then return true end
  local project = current.project
  goHome()
  sound.play(ERROR)
  open(screens.message("GAME CRASHED", err, RED))
  if project then studio.crashed(err) end
  return false
end

function screens.play(media)
  local game, g = nil, nil
  local wantExit, paused = false, nil
  local savePath = fs.combine(media.path, "save.dat")

  local function start()
    sound.stopAll()
    input.flush()
    gpu.release()
    gfx.palette(PALETTE)
    wantExit, paused = false, nil
    local api = {
      w = gfx.w, h = gfx.h, frame = 0,
      presses = input.presses, pressed = input.pressed, held = input.held, touch = input.touch,
      keys = input.keys, keyPressed = input.keyPressed, keyHeld = input.keyHeld, typed = input.typed,
      label = input.label,
      play = sound.play, music = sound.music,
      exit = function() wantExit = true end,
      load = function() return cart.readTable(savePath) end,
      save = function(data)
        -- With the disk gone, this path would be on the computer itself.
        if not media.project and (not fs.exists(media.path) or fs.getDrive(media.path) == "hdd") then return false end
        return (cart.writeFile(savePath, textutils.serialise(data)))
      end,
    }
    g = {}
    for _, name in ipairs { "palette", "clear", "capture", "paste", "pixel", "rect", "frame", "newSprite", "sprite",
      "print", "printWidth", "printCentre", "text", "textCentre" } do g[name] = gfx[name] end
    api.g = g
    api.gpu = gpu.api(function(file) return cart.asset(media, file) end) -- nil on an advanced monitor
    game = nil
    return guard(function()
      game = cart.load(media, api)
      game.api = api
      if game.init then game.init() end
    end)
  end

  local screen = { playing = true, project = media.project, restart = start }
  function screen.update()
    if paused then
      if input.pressed("b") then paused = nil else paused.update() end
      return
    end
    input.setPauseKey(game.pauseKey)
    if input.pressed("start") then
      input.setPauseKey(nil) -- so Enter works in the menu
      paused = menu({
        { "RESUME", function() paused = nil end },
        { "RESTART", start },
        { "QUIT", goHome },
      })
      return
    end
    game.api.frame = game.api.frame + 1
    if guard(game.update) and wantExit then goHome() end
  end
  function screen.draw()
    if not guard(game.draw, g) then return end
    if paused then
      gfx.rect(30, 87, 98, 24, 15)
      gfx.frame(30, 87, 98, 24, 0)
      gfx.printCentre("PAUSED", 91, 0, 1)
      paused.draw()
    end
  end
  go(screen)
  start()
end

---------------------------------------------------------------- main loop

local function handle(ev)
  local name = ev[1]
  if studio and studio.handle(ev) then return end
  if name == "terminate" then
    app.running = false
  elseif name == "monitor_touch" then
    if ev[2] == monitorName then input.touched(gfx.fromCell(ev[3], ev[4])) end
  elseif name == "tm_monitor_touch" or name == "tm_monitor_mouse_click" then
    if ev[2] == gpu.name() then input.touched(gpu.fromPixel(ev[3], ev[4])) end
  elseif name == "disk" or name == "disk_eject" then
    app.rescan = true
    if name == "disk_eject" then app.ejected = true end
  elseif name == "peripheral" or name == "peripheral_detach" then
    app.rescan = true
    input.handle(ev)
    input.openModems()
    app.keyboard = input.hasKeyboard()
    sound.rescan()
    findScreen()
  elseif name == "http_success" or name == "http_failure" then
    store.handle(ev)
  elseif name == "monitor_resize" then
    findScreen()
  elseif name == "term_resize" then
    lastStatus = nil
  else
    input.handle(ev)
  end
end

local function rescan()
  local stopGame = current.playing and app.ejected
  local from = app.media
  if app.ejected and hasDisk(from) then
    -- Swapped so fast that the empty drive was never seen: still animate the new disk.
    from = { kind = from.kind, icon = from.icon, swapped = true }
  end
  app.rescan, app.ejected = false, false
  refreshMedia()
  local changed = from.swapped or hasDisk(from) ~= hasDisk(app.media)
  if current.project then return end -- it does not play from the disk
  if stopGame or (current.playing and app.media.kind ~= "cart") then
    goHome(changed and from)
  elseif current.media then
    go(screens.home(changed and from))
  end
end

local function watchGpu()
  for _, name in ipairs(peripheral.getNames()) do
    if peripheral.hasType(name, "tm_gpu") then return findScreen(true) end
  end
end

local function run()
  input.openModems()
  input.readMat()
  app.keyboard = input.hasKeyboard()
  sound.rescan()
  findScreen()
  sleep(0.2) -- a GPU needs a moment to count its monitors
  findScreen()
  refreshMedia()
  gfx.palette(PALETTE)
  go(screens.boot())
  if studio then
    studio.start {
      version = VERSION, newVersion = newVersion, update = update, palette = PALETTE, config = config, saveConfig = saveConfig,
      media = function() return app.media end,
      rescan = function()
        refreshMedia()
        if current.media or current.playing then goHome() end
      end,
      play = function(media) screens.play(media) end, stop = function() goHome() end, touch = input.touched,
      -- Kova Dev's model maker draws on the GPU screen with this, until stop. Returns false without a GPU.
      preview = function(draw)
        sound.stopAll()
        gpu.release()
        local api = gpu.api(function() end)
        if not api then return false end
        go({ update = function() end, draw = function()
          gfx.clear(-1)
          local ok, err = pcall(draw, api)
          if not ok then gfx.print("PREVIEW: " .. tostring(err):sub(1, 30), 2, 2, 14) end
        end })
        return true
      end,
    }
  end
  while app.running do
    app.frame = app.frame + 1
    input.nextFrame()
    if app.rescan then rescan() end
    -- Nothing announces a GPU's monitors changing, so look: often while there is no screen.
    if app.frame % (monitorProblem and 5 or 20) == 0 then watchGpu() end
    if not monitorProblem or current.project then
      current.update()
      current.draw()
      if app.wipe then
        -- Drawn in the background colour, so the screen seems to grow out of the middle.
        local h = app.wipe * 9
        gfx.rect(0, 18, gfx.w, h, BLACK)
        gfx.rect(0, gfx.h - h, gfx.w, h, BLACK)
        app.wipe = app.wipe > 1 and app.wipe - 1 or nil
      end
      -- The monitor can vanish mid-frame if someone breaks it.
      if not pcall(gfx.present) then findScreen() end
    end
    sound.tick()
    status()
    -- Started after the work, so a call that swallows events can never eat the timer.
    local timer = os.startTimer(FRAME)
    repeat
      local ev = { os.pullEventRaw() }
      handle(ev)
    until not app.running or (ev[1] == "timer" and ev[2] == timer)
  end
end

local ok, err = pcall(run)

sound.stopAll()
pcall(gpu.blank)
if monitorName and peripheral.isPresent(monitorName) then
  local m = peripheral.wrap(monitorName)
  for i = 0, 15 do m.setPaletteColour(2 ^ i, term.nativePaletteColour(2 ^ i)) end
  m.setBackgroundColour(colours.black)
  m.clear()
end
for i = 0, 15 do term.setPaletteColour(2 ^ i, term.nativePaletteColour(2 ^ i)) end
term.setCursorBlink(false)
term.setBackgroundColour(colours.black)
term.setTextColour(colours.white)
term.clear()
term.setCursorPos(1, 1)
if not ok then printError("Kova stopped: " .. tostring(err)) end
