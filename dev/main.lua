-- Kova Dev: write games on the computer's own screen, while they play on the monitor.
-- Kova's main.lua runs this if it is installed, and gives it every event first.
local cart = require "cart"
local gfx = require "gfx"
local gpu = require "gpu"
local verify = require "verify"
local store = require "store"
local ui = require "dev.ui"
local text = require "dev.text"
local hints = require "dev.hints"
local link = { doc = require "dev.link.doc", compile = require "dev.link.compile", view = require "dev.link.view" }

local studio = {}
local GAMES = "/kova_games"
local WHITE, YELLOW, LIME, SILVER, CYAN, NAVY, RED, BLACK = 0, 4, 5, 8, 9, 11, 14, 15
local put, fill, list, message, ask = ui.put, ui.fill, ui.list, ui.message, ui.ask

local host                -- what Kova lends us, see studio.start
local down = {}           -- "ctrl", "shift" and "alt" while they are held
local project             -- { dir, name, open = {file name -> editor}, file, problem, say }
local clip, clipSeen      -- text copied here, and what the real clipboard held when it was last pasted
local running = {}        -- the view while a game plays

local home, edit, files, run, cartridge -- screens

---------------------------------------------------------------- files

local function path(name) return fs.combine(project.dir, name) end

-- The website has the same rules.
local function badName(name)
  if #name > 80 or name:find("..", 1, true) then return "That name can't be used." end
  for part in (name .. "/"):gmatch("(.-)/") do
    if not part:find("^[%w_-][%w_. -]*$") then return "Use letters, numbers, spaces, - _ and . only." end
  end
  local lower = name:lower()
  if lower == "startup" or lower == "startup.lua" or lower:find("^startup/") then return "Games can't have a startup file." end
  if lower == "save.dat" then return "Kova keeps saves in save.dat." end
end

local function allFiles()
  local found = cart.files { path = project.dir } or {}
  found["save.dat"] = nil
  return found
end

-- The KovaLink file that a Lua file is made from, or nil: main.link makes main.lua.
local function linkOf(name)
  local from = name:match("^(.+)%.lua$")
  from = from and from .. ".link"
  return from and fs.exists(path(from)) and from or nil
end

local openEditor
-- A game with 3D says so in kova.cart, so that Kova knows it needs a GPU screen.
local function needsGpu(name, need)
  project.gpu = project.gpu or {}
  project.gpu[name] = need or nil
  need = next(project.gpu) ~= nil
  local text = cart.readFile(path("kova.cart"))
  if not text then return end
  local line = "\n%s*gpu%s*=%s*true%s*,?"
  if need == (text:find(line) ~= nil) then return end
  if need then text = text:gsub("^(%s*{)", "%1\n  gpu = true,", 1) else text = text:gsub(line, "", 1) end
  if cart.writeFile(path("kova.cart"), text) then project.open["kova.cart"] = nil end
end

---------------------------------------------------------------- KovaLink files that run each other

local function linkNames()
  local names = {}
  for name in pairs(allFiles()) do if name:find("%.link$") then names[#names + 1] = name end end
  table.sort(names)
  return names
end
-- For the compiler: the document of a .link file, true for any other file, or nil and what is wrong.
local function lookup(name)
  if badName(name) or not fs.exists(path(name)) then return nil end
  if name:find("%.link$") then return openEditor(name) end
  return true
end
-- Does this file run that one, itself or through others?
local function runs(from, to, seen)
  seen = seen or {}
  seen[from] = true
  local d = lookup(from)
  for _, n in ipairs(d and d.nodes or {}) do
    local file = n.type == "runfile" and n.set.file
    if file == to then return true end
    if file and file:find("%.link$") and not seen[file] and runs(file, to, seen) then return true end
  end
  return false
end
-- A file that is run by another becomes part of its Lua. Returns the file whose Lua that is: often main.link, or the file itself.
local function ownerOf(name)
  local m = cart.manifest(project.dir)
  local main = linkOf(m and m.main or "main.lua") or "main.link"
  if name == main or runs(main, name) then return main end
  for _, other in ipairs(linkNames()) do
    if other ~= name and runs(other, name) and (other < name or not runs(name, other)) then return ownerOf(other) end
  end
  return name
end

-- Writes the Lua for a KovaLink file, with all the files it runs. Returns the mistake that stopped it, or nil.
local function build(name)
  local own, wrong = openEditor(name)
  if not own then return { file = name, text = wrong or "This file can't be read." } end
  local owner = ownerOf(name)
  local d = openEditor(owner)
  local r = link.compile(d, owner, lookup)
  for part, live in pairs(r.parts) do openEditor(part).live = live end
  if r.problem then return r.problem end
  for part in pairs(r.parts) do
    if part ~= owner then -- its own Lua, from before it was part of another, is no longer used
      if project.gpu then project.gpu[part] = nil end
      local lua = part:gsub("%.link$", ".lua")
      local old = cart.readFile(path(lua))
      if old and old:find("^%-%- Made by KovaLink from ") then
        fs.delete(path(lua))
        project.open[lua] = nil
      end
    end
  end
  needsGpu(owner, r.gpu)
  local lua = owner:gsub("%.link$", ".lua")
  if cart.readFile(path(lua)) ~= r.code then
    local ok, err = cart.writeFile(path(lua), r.code)
    project.open[lua] = nil
    if not ok then return { file = name, text = "Not saved: " .. tostring(err) } end
  end
end
local function buildAll()
  local bad
  for _, name in ipairs(linkNames()) do if not openEditor(name) or ownerOf(name) == name then bad = bad or build(name) end end
  return bad
end

local function saveOne(name, ed)
  if not ed.changed then return end
  local ok, err = cart.writeFile(path(name), ed:text())
  if ok then ed.changed = false else project.problem = { file = name, text = "Not saved: " .. tostring(err), keep = ed.version } end
  ui.dirty = true
end
local function save() if project then for name, ed in pairs(project.open) do saveOne(name, ed) end end end

-- What is wrong with a file, as { file =, line =, text = }, or nil.
local function mistake(name, source)
  local function from(err)
    local line, what = tostring(err):match(":(%d+): ([^\n]*)")
    return { file = name, line = tonumber(line), text = what or tostring(err):match("[^\n]*") }
  end
  if name:find("%.link$") then return build(name) end
  if name:find("%.lua$") then
    local fn, err = load(source, "@" .. name, "t", {})
    return not fn and from(err) or nil
  elseif name == "kova.cart" then
    local fn, err = load("return " .. source, "@" .. name, "t", {})
    if not fn then return from(err) end
    local m = verify.isData(source) and textutils.unserialise(source)
    if type(m) ~= "table" then return { file = name, text = "Only a table of plain values can be in here." } end
    for _, key in ipairs { "id", "title", "author", "main" } do
      if type(m[key]) ~= "string" or m[key] == "" then return { file = name, text = "It needs " .. key .. ' = "..."' } end
    end
    if #m.title > 19 then return { file = name, text = "The title can be at most 19 letters long." } end
  end
end

---------------------------------------------------------------- the editor

function openEditor(name)
  local ed = project.open[name]
  if ed then return ed end
  local data = cart.readFile(path(name))
  if not data or data:find("\0", 1, true) or #data > 200000 then return nil end
  if name:find("%.link$") then
    local d, wrong = link.doc.open(data)
    project.open[name] = d
    return d, wrong
  end
  ed = text.new(data, name:find("%.lua$") or name:find("%.cart$"))
  project.open[name] = ed
  return ed
end

local editLink, newFile
function editLink(name, d, node)
  link.view.open(d, {
    file = name, down = down, at = node,
    problem = function() return project.problem and project.problem.file == name and project.problem or nil end,
    check = function()
      saveOne(name, d)
      local bad = build(name)
      if not (project.problem and project.problem.keep == d.version) then project.problem = bad end
    end,
    home = function() home() end, files = function() files() end, disk = function() cartridge() end, run = function() run() end,
    lua = function()
      save()
      local bad = build(name)
      if bad then
        project.problem = bad
        return edit(bad.file, bad.node)
      end
      edit((ownerOf(name):gsub("%.link$", ".lua")))
    end,
    help = function(back) studio.linkHelp(back) end,
    others = function()
      local found = {}
      for _, other in ipairs(linkNames()) do
        local doc = other ~= name and openEditor(other)
        if doc then found[#found + 1] = { name = other, doc = doc } end
      end
      return found
    end,
    runnable = function()
      local found = {}
      for file in pairs(allFiles()) do
        if file ~= name and (file:find("%.link$") or file:find("%.lua$") and not linkOf(file)) then found[#found + 1] = file end
      end
      table.sort(found)
      return found
    end,
    newFile = function(done, back) newFile(back, done) end,
    gpu = function() return gpu.name() ~= nil end,
    preview = function(draw) return host.preview(draw) end, stopPreview = function() host.stop() end,
  })
end

-- line: for a KovaLink file, the id of a node.
local MOVES = { left = true, right = true, up = true, down = true, pageUp = true, pageDown = true, home = true, ["end"] = true }
function edit(name, line)
  local ed, wrong = openEditor(name)
  if not ed then return message(name, wrong or "This file isn't text, so it can't be edited here.", function() files() end) end
  project.file = name
  if ed.isLink then return editLink(name, ed, line) end
  local from = linkOf(name) -- then KovaLink writes this file, and it can only be read here
  local function locked()
    if from then project.say = "KovaLink wrote this. Click Nodes to edit." end
    return from
  end
  if line then ed:moveTo(line, 1) end
  local v = { editor = ed }
  local find              -- what is being searched for, while the find bar is open
  local checked, seen, wait = nil, nil, 0 -- versions of the text: last checked for mistakes, and last looked at
  local buttons = {}

  local function rows() return ui.height - 2 end
  local function follow() ed:follow(ui.width, rows()) end
  local function problem() return project.problem and project.problem.file == name and project.problem or nil end
  local function startFind()
    local part = ed:selected()
    find = part and not part:find("\n") and part or ""
  end

  function v.draw()
    local width, height = ui.width, ui.height
    fill(1, NAVY)
    buttons = {}
    local function button(x, label, action, colour, back)
      put(x, 1, label, colour or SILVER, back or NAVY)
      buttons[#buttons + 1] = { x, x + #label - 1, action }
    end
    if from then button(1, " \17 Nodes ", function() edit(from) end, CYAN) else button(1, " \17 Games ", function() home() end, CYAN) end
    local shown = #name > 16 and name:sub(1, 14) .. ".." or name
    button(10, " " .. shown .. (ed.changed and "*" or "") .. " \31 ", function() files() end, WHITE)
    button(width - 21, " Find ", function() if find then find = nil else startFind() end end)
    button(width - 15, " Disk ", function() cartridge() end)
    button(width - 8, " \16 Run F5", function() run() end, BLACK, LIME)

    local bad = problem()
    local cx, cy = ed:draw(1, 2, width, rows(), bad and bad.line)
    fill(height, NAVY)
    local place = ed.y .. ":" .. ed.x
    put(width - #place, height, place, SILVER, NAVY)
    local space = width - #place - 3
    if find then
      local bar = ("Find: " .. find):sub(-(space - 1))
      put(2, height, bar, YELLOW, NAVY)
      cx, cy = 2 + #bar, height
    elseif bad then
      put(2, height, ((bad.line and "Line " .. bad.line .. ": " or "") .. bad.text):sub(1, space), RED, NAVY)
    else
      local empty = name == "main.lua" and #ed.lines == 1 and ed.lines[1] == "" and "Needs: return { update = ..., draw = ... }"
      local hint = project.say or empty or ed.isLua and hints.get(ed.lines[ed.y]:sub(1, ed.x - 1))
      if hint then put(2, height, hint:sub(1, space), SILVER, NAVY) end
    end
    term.setTextColour(2 ^ WHITE)
    if cx then term.setCursorPos(cx, cy) end
    term.setCursorBlink(cx ~= nil)
  end

  -- Saves, and looks for mistakes, once the typing stops for half a second.
  function v.tick()
    if from or checked == ed.version then return end
    wait = seen == ed.version and wait + 1 or 0
    seen = ed.version
    if checked and wait < 10 then return end
    checked = ed.version
    saveOne(name, ed)
    if not (project.problem and project.problem.keep == ed.version) then project.problem = mistake(name, ed:text()) end
    ui.dirty = true
  end

  function v.char(c)
    project.say = nil
    if find then find = find .. c elseif not locked() then ed:type(c) follow() end
  end
  function v.paste(str)
    if not find and locked() then return end
    if clip and (clipSeen == nil or clipSeen == str) then
      clipSeen, str = str, clip -- something was copied in here more recently
    else
      clip = nil
    end
    if find then find = find .. str:match("[^\n]*") else ed:insert(str) follow() end
  end
  function v.key(key, ctrl, shift)
    project.say = nil
    if find then
      if key == "backspace" then
        if find == "" then find = nil else find = find:sub(1, -2) end
        return
      elseif key == "enter" or key == "numPadEnter" then
        if not ed:find(find) then project.say = "Not found: " .. find find = nil end
        return follow()
      elseif not ctrl and (#key == 1 or key == "space") or key:find("Shift") or key:find("Ctrl") or key:find("Alt") then return end
      find = nil
      if ctrl and key == "f" then return end
    end
    if from and not MOVES[key] and not (ctrl and (key == "c" or key == "a" or key == "f" or key == "o")) and key ~= "f1" then
      if #key == 1 or key:find("Shift") or key:find("Ctrl") then return end -- letters are handled as they are typed
      return locked()
    end
    if ctrl and (key == "c" or key == "x") then
      local part = ed:selected()
      if not part then -- the whole line
        part = ed.lines[ed.y] .. "\n"
        if key == "x" then
          local last = ed.y == #ed.lines
          ed:replace(ed.y, 1, last and ed.y or ed.y + 1, last and #ed.lines[ed.y] + 1 or 1, "")
        end
      elseif key == "x" then ed:insert("") end
      clip, clipSeen = part, nil
    elseif ctrl and key == "a" then return ed:selectAll()
    elseif ctrl and key == "z" then if shift then ed:redo() else ed:undo() end
    elseif ctrl and key == "y" then ed:redo()
    elseif ctrl and key == "d" then
      local line, y, x = ed.lines[ed.y], ed.y, ed.x
      ed:replace(y, #line + 1, y, #line + 1, "\n" .. line)
      ed:moveTo(y + 1, x)
    elseif ctrl and key == "f" then return startFind()
    elseif ctrl and key == "s" then
      save()
      project.say = "Saved. Kova also saves by itself."
    elseif ctrl and key == "o" then return files()
    elseif key == "f1" then return studio.help(function() edit(name) end)
    else
      local rest
      if key == "tab" and not shift and not ed:selection() and ed.isLua then
        local _
        _, rest = hints.get(ed.lines[ed.y]:sub(1, ed.x - 1))
      end
      if rest and rest ~= "" then ed:insert(rest)
      elseif not ed:key(key, ctrl, shift, rows() - 1) then return end
    end
    follow()
  end
  function v.click(button, x, y)
    if y == 1 then
      if #buttons == 0 then v.draw() end -- clicked before it was ever drawn
      for _, b in ipairs(buttons) do if x >= b[1] and x <= b[2] then return b[3]() end end
    elseif y == ui.height then
      local bad = problem()
      if bad and bad.line and not find then
        ed:moveTo(bad.line, 1)
        follow()
      end
    elseif button == 1 then
      find = nil
      local ty, tx = ed:at(x, y - 1)
      ed:moveTo(ty, tx, down.shift)
      v.dragging = true
    end
  end
  function v.drag(x, y)
    if not v.dragging then return end
    if y < 2 then ed:scroll(-1, rows()) elseif y >= ui.height then ed:scroll(1, rows()) end
    local ty, tx = ed:at(x, math.max(1, math.min(rows(), y - 1)))
    ed:moveTo(ty, tx, true)
  end
  function v.up() v.dragging = nil end
  function v.scroll(by) ed:scroll(by * 3, rows()) end

  follow()
  ui.show(v)
end

---------------------------------------------------------------- games

function studio.help(back)
  list { title = "How it works", back = back, about = {
    "Kova saves while you type, and points out mistakes in red.",
    "",
    "F5      play or stop       Ctrl+F  find",
    "Ctrl+Z  undo               Ctrl+Y  redo",
    "Ctrl+C  copy               Ctrl+X  cut",
    "Ctrl+V  paste              Ctrl+D  copy line",
    "Tab     finish a word      Ctrl+O  files",
    "",
    "To add files from your real computer, or a whole .kova game, drop them onto this window.",
    "What games can do: docs/MAKING_GAMES.md at github.com/Weaponized-Toaster/Kova",
  }, rows = { { "OK", back } } }
end

function studio.linkHelp(back)
  list { title = "How KovaLink works", back = back, about = {
    "Join nodes with wires to make a game. White wires say what happens next, coloured ones carry values. It starts at an orange event.",
    "Right-click   add a node, or what to do with one",
    "Drag a dot    make a wire. Right-click it to delete",
    "Click a blank fill it in     Drag a title   move it",
    "Drag or wheel look around    Home   back to the top",
    "M  a map of it all           Ctrl+F find words",
    "Shift+drag    choose more    Delete  remove them",
    "Ctrl+Z undo   Ctrl+Y redo    Ctrl+D  copy",
    "Dark titles aren't joined to an event yet.",
    "More: docs/KOVALINK.md at github.com/ Weaponized-Toaster/Kova",
  }, rows = { { "OK", back } } }
end

-- Back to the file that was open, or else to the game's main file.
local function editAgain(otherwise)
  local m = cart.manifest(project.dir)
  for _, name in ipairs { project.file or "main.lua", m and m.main or "main.lua" } do
    if name ~= project.file then name = linkOf(name) or name end
    if fs.exists(path(name)) and openEditor(name) then return edit(name) end
  end
  otherwise()
end

local function openGame(name)
  project = { dir = fs.combine(GAMES, name), name = name, open = {} }
  editAgain(files)
end

-- The template for a game in Lua.
local PLAYER = [[
-- A player to move. Press F5 to play it.
local x, y = 76, 54

return {
  -- 20 times a second: move things
  update = function()
    if k.held("left") then x = x - 2 end
    if k.held("right") then x = x + 2 end
    if k.held("up") then y = y - 2 end
    if k.held("down") then y = y + 2 end
    if k.pressed("a") then k.play({ { 0, "bit", 12, 1 } }) end
  end,

  -- then draw the whole picture again
  draw = function(g)
    g.clear(15)
    g.printCentre("HELLO KOVA", 12, 9, 2)
    g.rect(x, y, 6, 6, 5)
    g.textCentre("Move with WASD or the arrows", 35, 8)
  end,
}
]]
local ICON = { "....99....", "...9999...", "..995599..", ".99555599.", "..995599..", "...9999...", "....99...." }

local function newCart(id, title, author, main, icon)
  local lines = { "{", ("  id = %q,"):format(id), ("  title = %q,"):format(title), ("  author = %q,"):format(author), "  version = 1,", ("  main = %q,"):format(main) }
  if icon then
    lines[#lines + 1] = "  icon = {"
    for _, row in ipairs(icon) do lines[#lines + 1] = ("    %q,"):format(tostring(row)) end
    lines[#lines + 1] = "  },"
  end
  return table.concat(lines, "\n") .. "\n}\n"
end

-- from: a game to start from, as { files =, title = }, or nil.
local function newGame(from)
  local function make(title, folder, author)
    if #author > 40 or author:find("[^ -~]") then return "Use at most 40 plain English letters." end
    host.config.author = author
    host.saveConfig()
    local id = (author:gsub("%W", "") .. "." .. title:gsub("%W", "")):lower()
    if id:find("^kova%.") then id = "my" .. id end
    local all = from and from.files or { ["main.lua"] = "" }
    local m = all["kova.cart"] and textutils.unserialise(all["kova.cart"]) or { main = "main.lua", icon = ICON }
    all["kova.cart"] = newCart(id, title, author, m.main, type(m.icon) == "table" and m.icon)
    for name, data in pairs(all) do
      local ok, err = cart.writeFile(fs.combine(GAMES, folder, name), data)
      if not ok then
        fs.delete(fs.combine(GAMES, folder))
        return "Could not save it: " .. tostring(err)
      end
    end
    openGame(folder)
  end
  ask("What is it called?", "This is the title on the cartridge. You can change it later in kova.cart.",
    from and from.title and from.title:sub(1, 14) .. " Copy" or "", home, function(title)
      if #title > 19 then return "Use at most 19 letters." end
      if title:find("[^ -~]") then return "Use plain English letters, numbers and symbols." end
      local folder = title:gsub("[^%w _-]", ""):gsub("^[ -]+", ""):gsub("%s+$", "")
      if folder == "" then return "Use at least one letter or number." end
      if fs.exists(fs.combine(GAMES, folder)) then return "You already have a game with that name." end
      if host.config.author then return make(title, folder, host.config.author) end
      ask("Who are you?", "Your name goes on every game you make.", "", home, function(author) return make(title, folder, author) end)
    end)
end

local function chooseStart()
  local function example(file) return function() newGame { files = { ["main.link"] = assert(cart.readFile("/kova/dev/link/" .. file)) } } end end
  local rows = {
    { "An empty game, in Lua", function() newGame() end },
    { "An empty game, in KovaLink", example("empty.link"), note = "no code" },
    { "A player to move, in Lua", function() newGame { files = { ["main.lua"] = PLAYER } } end, note = "template" },
    { "A player to move, in KovaLink", example("player.link"), note = "template" },
    { "An example, in KovaLink", example("example.link"), note = "Star Catcher" },
  }
  local function add(dir, title, note)
    rows[#rows + 1] = { "A copy of " .. title, function()
      local all = cart.files { path = dir }
      if not all then return message("Too big", "There is too much on that disk.", home) end
      all["save.dat"] = nil
      newGame { files = all, title = title }
    end, note = note }
  end
  for _, m in ipairs(cart.masters()) do add(m.dir, m.manifest.title) end
  local media = host.media()
  if media.kind == "cart" then add(media.path, media.manifest.title, "in the drive") end
  list { title = "Start with", back = home, rows = rows }
end

function home()
  save()
  project = nil
  local rows = { { "New game", chooseStart, colour = LIME } }
  for _, name in ipairs(fs.isDir(GAMES) and fs.list(GAMES) or {}) do
    if fs.isDir(fs.combine(GAMES, name)) then
      rows[#rows + 1] = { name, function() openGame(name) end, more = function()
        list { title = "Delete " .. name .. "?", back = home,
          about = { "This deletes the game and all its files from this computer. It cannot be undone. Cartridges you made of it keep working." },
          rows = { { "Keep it", home }, { "Delete it", function() fs.delete(fs.combine(GAMES, name)) home() end, colour = RED } } }
      end }
    end
  end
  rows[#rows + 1] = { "How it works", function() studio.help(home) end }
  if host.newVersion then rows[#rows + 1] = { "Update to Kova " .. host.newVersion, host.update, colour = YELLOW } end
  list { title = "Your games", corner = "Kova " .. host.version, rows = rows }
end

local function fileName(title, value, back, done)
  ask(title, "End its name in .lua for code, or .link for KovaLink. Use / to put it in a folder.", value, back, function(new)
    local bad = badName(new)
    if bad then return bad end
    if fs.exists(path(new)) then return "There is already a file with that name." end
    local ok, err = pcall(done, new)
    if not ok then return tostring(err) end
  end)
end
function newFile(back, done)
  fileName("What is the file called?", "", back, function(new)
    assert(cart.writeFile(path(new), new:find("%.link$") and "{ kovalink = 1 }\n" or ""))
    done(new)
  end)
end

function files()
  save()
  local function back() editAgain(home) end
  local function more(file)
    local actions = { { "Edit", function() edit(file) end } }
    if file ~= "kova.cart" then
      actions[2] = { "Rename", function()
        fileName("Rename " .. file, file, files, function(new)
          fs.move(path(file), path(new))
          project.open[file] = nil
          for _, other in ipairs(linkNames()) do -- Run a file goes on running it
            local d, marked = openEditor(other), false
            for _, n in ipairs(d and d.nodes or {}) do
              if n.type == "runfile" and n.set.file == file then
                if not marked then d:mark() end
                marked, n.set.file = true, new
              end
            end
          end
          save()
          if project.file == file then project.file = new end
          files()
        end)
      end }
      actions[3] = { "Delete", function()
        list { title = "Delete " .. file .. "?", back = files, about = { "This cannot be undone.",
          file:find("%.link$") and "The Lua that was made from it stays, and you can go on with that instead." or nil }, rows = { { "Keep it", files },
          { "Delete it", function()
            fs.delete(path(file))
            project.open[file] = nil
            files()
          end, colour = RED } } }
      end, colour = RED }
    end
    list { title = file, back = files, rows = actions }
  end
  local names, rows = {}, {}
  for file in pairs(allFiles()) do names[#names + 1] = file end
  table.sort(names)
  for i, file in ipairs(names) do
    rows[i] = { file, function() edit(file) end, more = function() more(file) end, note = ("%.1f KB"):format(math.max(0.1, fs.getSize(path(file)) / 1000)) }
  end
  rows[#rows + 1] = { "New file", function() newFile(files, edit) end, colour = LIME }
  list { title = project.name, back = back, rows = rows }
end

---------------------------------------------------------------- the disk

function cartridge()
  save()
  local function back() editAgain(files) end
  local source = cart.readFile(path("kova.cart"))
  if not source then return message("No kova.cart", "Every game needs a file called kova.cart, with its title and author.", files) end
  local m = not mistake("kova.cart", source) and cart.manifest(project.dir)
  if not m then return edit("kova.cart") end
  local bad = buildAll()
  if bad then
    edit(bad.file, bad.node)
    project.problem = bad
    return
  end
  local media, all = host.media(), allFiles()
  local rows, about = {}, {}

  local function write()
    media = host.media()
    if media.kind ~= "blank" and media.kind ~= "cart" then return cartridge() end
    local saved = media.kind == "cart" and media.manifest.id == m.id and cart.readFile(fs.combine(media.path, "save.dat"))
    local size = saved and #saved + 500 or 0
    for _, data in pairs(all) do size = size + #data + 500 end
    if size > fs.getCapacity(media.path) then
      return message("It does not fit", "The game is " .. math.ceil(size / 1000) .. " KB, which is more than the disk can hold.", back)
    end
    local ok, err = true, nil
    if media.kind == "cart" then ok, err = cart.erase(media) end
    if ok then ok, err = cart.install({ files = all, title = m.title }, media) end
    if ok and saved then cart.writeFile(fs.combine(media.path, "save.dat"), saved) end
    host.rescan()
    if not ok then return message("It did not work", tostring(err), back) end
    message("Done!", m.title .. " is on the cartridge. It is ready to play on any Kova.", back)
  end

  if media.kind == "blank" then
    rows[1] = { "Put " .. m.title .. " on the blank disk", write }
  elseif media.kind == "cart" and media.canErase and media.manifest.id == m.id then
    about[1] = "The disk in the drive already has this game. Its saved scores are kept."
    rows[1] = { "Update the game on the disk", write }
  elseif media.kind == "cart" and media.canErase then
    about[1] = "The disk in the drive has " .. media.manifest.title .. " on it."
    rows[1] = { "Replace it with " .. m.title, function()
      list { title = "Replace " .. media.manifest.title .. "?", back = back, about = { "This erases " .. media.manifest.title .. " and its saves. It cannot be undone." },
        rows = { { "Keep it", back }, { "Replace it", write, colour = RED } } }
    end, colour = RED }
  else
    about[1] = "Put a blank floppy in the drive to make a cartridge of this game, then open this page again."
  end

  local found = verify.check(all)
  rows[#rows + 1] = { "Safety check: " .. (#found == 0 and "nothing suspicious" or #found .. (#found == 1 and " warning" or " warnings")), function()
    message("Safety check", #found == 0 and "Players won't see any warnings." or { "Players will see these warnings:", "", table.unpack(found, 1, 6) }, cartridge)
  end }
  rows[#rows + 1] = { "Make a file to share", function()
    local file = project.name .. ".kova"
    local ok, err = cart.writeFile("/" .. file, store.pack(m.title, m.author, all))
    if not ok then return message("It did not work", tostring(err), cartridge) end
    message("Made " .. file, { "The whole game is in this one file. Nothing else is needed: drop it on the Share yours page of", "weaponized-toaster.github.io/Kova", "",
      "It is in your world's folder, under", "computercraft/computer/" .. os.getComputerID(), "On a server, its owner has to get it for you." }, cartridge)
  end }
  list { title = m.title, back = back, about = about, rows = rows }
end

---------------------------------------------------------------- playing

-- The game's picture at half size, so it can be seen without closing the computer.
local PW, PH = 40, 19
local HEX = "0123456789abcdef"

function running.draw()
  local width, height = ui.width, ui.height
  term.setCursorBlink(false)
  local buf, chars, colours, palette = gfx.picture()
  for i = 0, 15 do term.setPaletteColour(2 ^ i, palette[i]) end
  local w, h, cw = gfx.w, gfx.h, gfx.cw
  -- One pixel for every four. Thin lines survive, because the odd one out wins.
  local function pixel(x, y)
    if x >= w or y >= h then return 15 end
    local at = y * w + x + 1
    local a, b, c, d = buf[at], buf[at + 1], buf[at + w], buf[at + w + 1]
    local p = a == b and b == c and d or a ~= d and a or b ~= d and b or c
    return p < 0 and 15 or p
  end
  for cy = 0, PH - 1 do
    local t, f, b = {}, {}, {}
    for cx = 0, PW - 1 do
      local x, y = cx * 4, cy * 6
      local last, n, fg = pixel(x + 2, y + 4), 0, nil
      for i = 4, 0, -1 do
        local p = pixel(x + i % 2 * 2, y + math.floor(i / 2) * 2)
        if p ~= last then n, fg = n + 2 ^ i, p end
      end
      local back = HEX:sub(last + 1, last + 1)
      t[cx + 1], f[cx + 1], b[cx + 1] = fg and string.char(128 + n) or " ", fg and HEX:sub(fg + 1, fg + 1) or "0", back
    end
    -- Letters keep their size, centred on where they belong.
    for row = cy * 2 + 1, cy * 2, -1 do
      local x = 0
      while x < cw do
        local from = x
        while x < cw and chars[row * cw + x + 1] do x = x + 1 end
        local n = x - from
        local to = math.max(0, math.min(PW - n, math.floor((from + n / 2) / 2 - n / 2 + 0.5)))
        for i = 1, math.min(n, PW) do
          local cell = row * cw + from + i
          local c = colours[cell]
          t[to + i], f[to + i] = chars[cell], HEX:sub(c + 1, c + 1)
        end
        x = x + 1
      end
    end
    term.setCursorPos(1, cy + 1)
    term.blit(table.concat(t, "", 1, PW), table.concat(f, "", 1, PW), table.concat(b, "", 1, PW))
  end
  local lines = { [2] = "(F5)", [height - 3] = "Press Esc", [height - 2] = "to see the", [height - 1] = "monitor" }
  if gpu.inUse() then lines[5], lines[6], lines[7], lines[8] = "The rest", "is on the", "monitor", "only" end
  for y = 1, height do
    if y > PH then fill(y) else put(PW + 1, y, "\149" .. (" "):rep(width - PW - 1), 7) end
    if lines[y] then put(PW + 2, y, lines[y]) end
  end
  put(PW + 2, 1, " Stop ", BLACK, WHITE)
end
function running.key(name) if name == "f5" then host.stop() end end
function running.click(_, x, y)
  if x <= PW then host.touch(x * 4 - 2, y * 6 - 3)
  elseif y <= 2 then host.stop() end
end

local function editPalette() for i = 0, 15 do term.setPaletteColour(2 ^ i, host.palette[i]) end end

function run()
  save()
  local unbuilt = buildAll()
  local all = allFiles()
  if not all["kova.cart"] then return message("No kova.cart", "Every game needs a file called kova.cart, with its title and author.", files) end
  local bad = mistake("kova.cart", all["kova.cart"])
  bad = bad or unbuilt
  for name, source in pairs(all) do if not name:find("%.link$") then bad = bad or mistake(name, source) end end
  local m = not bad and cart.manifest(project.dir)
  if not bad and not m then bad = { file = "kova.cart", text = "Kova can't read this file." } end
  if not bad and not all[m.main] then bad = { file = "kova.cart", text = "There is no file called " .. m.main } end
  if bad then
    edit(bad.file, bad.node or bad.line)
    local open = ui.view.editor or ui.view.document
    if open then bad.keep = open.version end
    project.problem = bad
    return
  end
  project.problem, project.say = nil, nil
  ui.show(running)
  host.play { path = project.dir, manifest = m, project = true }
end

-- Kova calls these when the game that run started ends, or stops with an error.
function studio.stopped()
  if ui.view ~= running then return end
  editPalette()
  editAgain(files)
end

function studio.crashed(err)
  err = tostring(err)
  local file, line, what = err:match("^(.-):(%d+): ([^\n]*)")
  if not file or not fs.exists(path(file)) then file, line, what = project.file, nil, err:match("[^\n]*") end
  line = tonumber(line)
  local from, node = linkOf(file), nil
  if from and openEditor(from) then -- show the node that this line came from
    local r = link.compile(openEditor(from), from, lookup)
    local id = line and r.lines and r.lines[line]
    file, node, line = from, nil, nil
    if id then file, node = r.where(id) end
  end
  edit(file, node or line)
  local open = ui.view.editor or ui.view.document
  project.problem = { file = file, line = line, node = node, text = what, keep = open and open.version }
end

---------------------------------------------------------------- events

-- h: version, newVersion, update(), palette, config, saveConfig(), media(), rescan(), play(media), stop(), touch(x, y)
function studio.start(h)
  host = h
  editPalette()
  home()
end

function studio.draw()
  if ui.view.tick then ui.view.tick() end
  if ui.dirty or ui.view == running then
    ui.dirty = false
    ui.view.draw()
  end
end

function studio.updating(done, total)
  for y = 1, ui.height do fill(y) end
  put(3, 3, "Updating Kova", WHITE)
  put(3, 5, (" "):rep(ui.width - 4), WHITE, NAVY)
  put(3, 5, (" "):rep(math.floor((ui.width - 4) * done / total)), WHITE, CYAN)
  ui.dirty = true
end

-- Someone's .kova file becomes a game of its own.
local function addGame(text)
  local game = store.unpack(text)
  if not game then return "This is not a Kova game." end
  local folder = game.title:gsub("[^%w _-]", ""):gsub("^[ -]+", ""):gsub("%s+$", "")
  if folder == "" then folder = "Game" end
  local name, n = folder, 1
  while fs.exists(fs.combine(GAMES, name)) do
    n = n + 1
    name = folder .. " " .. n
  end
  for file, data in pairs(game.files) do
    local ok, err = cart.writeFile(fs.combine(GAMES, name, file), data)
    if not ok then
      fs.delete(fs.combine(GAMES, name))
      return tostring(err)
    end
  end
  openGame(name)
end

local function addFiles(dropped)
  if ui.view == running then return end
  if #dropped == 1 and dropped[1].getName():lower():find("%.kova$") then
    save()
    local problem = addGame(dropped[1].readAll() or "")
    return problem and message("Not added", problem, home)
  end
  if not project then return message("Open a game first", "Then drop the files here to add them to it. A whole game in a .kova file can be dropped here.", home) end
  save()
  local added, problem = 0, nil
  for _, file in ipairs(dropped) do
    local name = file.getName()
    local bad = badName(name)
    if not bad then
      local ok, err = cart.writeFile(path(name), file.readAll() or "")
      if ok then added, project.open[name] = added + 1, nil else bad = tostring(err) end
    end
    if bad then problem = name .. ": " .. bad end
  end
  message(added .. (added == 1 and " file added" or " files added"), problem or "Now in the game's folder.", files)
end

local MODIFIERS = { leftCtrl = "ctrl", rightCtrl = "ctrl", leftShift = "shift", rightShift = "shift", leftAlt = "alt", rightAlt = "alt" }

-- Returns true if Kova should not see the event.
function studio.handle(ev)
  local name, view = ev[1], ui.view
  if not view then return false end
  if name == "term_resize" then
    ui.resize()
  elseif name == "terminate" then
    save()
    return false
  elseif name == "key_up" then
    local modifier = MODIFIERS[keys.getName(ev[2])]
    if modifier then down[modifier] = nil end
    return false -- Kova may still think this key is held
  elseif name == "key" then
    local key = keys.getName(ev[2]) or ""
    if MODIFIERS[key] then down[MODIFIERS[key]] = true end
    if view == running then
      if not ev[3] then view.key(key) end
      return key == "f5"
    end
    if key == "f5" then
      if project and not ev[3] then run() end
    elseif view.key and not (down.ctrl and down.alt) then -- together they are AltGr, which types symbols
      view.key(key, down.ctrl, down.shift)
    end
  elseif name == "char" or name == "paste" then
    if view == running then return false end
    if view[name] then view[name](ev[2]) end
  elseif name == "mouse_click" then
    if view.click then view.click(ev[2], ev[3], ev[4]) end
  elseif name == "mouse_drag" then
    if view.drag then view.drag(ev[3], ev[4]) end
  elseif name == "mouse_scroll" then
    if view.scroll then view.scroll(ev[2]) end
  elseif name == "mouse_up" then
    if view.up then view.up() end
  elseif name == "file_transfer" then
    addFiles(ev[2].getFiles())
  else
    return false
  end
  ui.dirty = true
  return true
end

return studio
