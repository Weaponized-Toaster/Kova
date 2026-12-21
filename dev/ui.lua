-- The computer's own screen: drawing, lists to choose from, messages and questions.
-- ui.view is what it shows: a table with draw, and any of tick, key, char, paste, click, drag, up and scroll.
local ui = { dirty = true }
ui.width, ui.height = term.getSize()

local WHITE, GREY, SILVER, CYAN, NAVY, RED, BLACK = 0, 7, 8, 9, 11, 14, 15
local HEX = "0123456789abcdef"

function ui.show(view) ui.view, ui.dirty = view, true end
function ui.resize() ui.width, ui.height = term.getSize() end

function ui.put(x, y, str, colour, back)
  if x > ui.width then return end
  colour, back = colour or WHITE, back or BLACK
  str = str:sub(1, ui.width - x + 1)
  term.setCursorPos(x, y)
  term.blit(str, HEX:sub(colour + 1, colour + 1):rep(#str), HEX:sub(back + 1, back + 1):rep(#str))
end
local put = ui.put
function ui.fill(y, back) put(1, y, (" "):rep(ui.width), WHITE, back) end

local function wrap(str, w)
  if #str <= w then return { str } end -- keeps its spaces
  local lines, line = {}, ""
  for word in str:gmatch("%S+") do
    if line ~= "" and #line + 1 + #word > w then
      lines[#lines + 1] = line
      line = ""
    end
    line = line == "" and word or line .. " " .. word
    while #line > w do
      lines[#lines + 1] = line:sub(1, w)
      line = line:sub(w + 1)
    end
  end
  lines[#lines + 1] = line
  return lines
end

local function header(back, corner)
  for y = 1, ui.height do ui.fill(y, y == 1 and NAVY or BLACK) end
  put(2, 1, back and "\17 Back" or "KOVA DEV", CYAN, NAVY)
  if corner then put(ui.width - #corner, 1, corner, SILVER, NAVY) end
end

-- o: title, back (what "Back" does), corner, about (paragraphs), rows ({ label, action, note =, colour =, more = action }).
function ui.list(o)
  local v = { at = 1, top = 0 }
  local rows = o.rows
  local lines, first, room

  local function layout()
    lines = {}
    for _, part in ipairs(o.about or {}) do
      for _, line in ipairs(wrap(part, ui.width - 4)) do lines[#lines + 1] = line end
    end
    first = math.min(4 + #lines + (#lines > 0 and 1 or 0), ui.height - 1)
    room = math.min(#rows, ui.height - first)
  end
  local function clamp()
    v.at = math.max(1, math.min(#rows, v.at))
    v.top = math.max(v.at - room, math.min(v.top, v.at - 1), 0)
  end

  function v.draw()
    layout()
    term.setCursorBlink(false)
    header(o.back, o.corner)
    put(3, 3, o.title, WHITE)
    for i, line in ipairs(lines) do put(3, 3 + i, line, SILVER) end
    for i = 1, room do
      local row, y = rows[v.top + i], first + i - 1
      local on = v.top + i == v.at
      local back = on and NAVY or BLACK
      ui.fill(y, back)
      put(3, y, (on and "\16 " or "  ") .. row[1], row.colour or on and WHITE or SILVER, back)
      if row.note then put(ui.width - #row.note - (row.more and 5 or 1), y, row.note, SILVER, back) end
      if row.more then put(ui.width - 4, y, "...", CYAN, back) end
    end
    if #rows > room then put(3, ui.height, v.top + room < #rows and "\25 more" or "\24 more", GREY) end
  end
  function v.key(name)
    local row = rows[v.at]
    if name == "up" or name == "down" then
      v.at = v.at + (name == "up" and -1 or 1)
      clamp()
    elseif name == "backspace" and o.back then o.back()
    elseif (name == "delete" or name == "tab") and row.more then row.more()
    elseif name == "enter" or name == "numPadEnter" or name == "space" then row[2]() end
  end
  function v.click(button, x, y)
    if y == 1 and x <= 8 and o.back then return o.back() end
    local row = y >= first and y < first + room and rows[y - first + 1 + v.top]
    if not row then return end
    v.at = y - first + 1 + v.top
    if row.more and (button == 2 or x >= ui.width - 4) then row.more() else row[2]() end
  end
  function v.scroll(by)
    v.top = math.max(0, math.min(#rows - room, v.top + by))
    v.at = math.max(v.top + 1, math.min(v.top + room, v.at))
  end
  layout()
  ui.show(v)
end

function ui.message(title, about, done)
  ui.list { title = title, about = type(about) == "table" and about or { about }, back = done, rows = { { "OK", done } } }
end

-- Asks for a line of text. done(answer) may return what is wrong with it.
function ui.ask(title, about, value, back, done)
  local v = {}
  local problem
  local function finish()
    local answer = value:match("^%s*(.-)%s*$")
    problem = answer == "" and "Type something first." or done(answer)
  end
  function v.draw()
    header(true)
    put(3, 3, title, WHITE)
    for i, line in ipairs(wrap(about, ui.width - 4)) do put(3, 3 + i, line, SILVER) end
    local shown = value:sub(-(ui.width - 7))
    put(3, 8, (" "):rep(ui.width - 4), WHITE, NAVY)
    put(4, 8, shown, WHITE, NAVY)
    put(3, 10, " OK ", BLACK, CYAN)
    if problem then for i, line in ipairs(wrap(problem, ui.width - 4)) do put(3, 11 + i, line, RED) end end
    term.setTextColour(2 ^ WHITE)
    term.setCursorPos(4 + #shown, 8)
    term.setCursorBlink(true)
  end
  function v.char(c) value, problem = value .. c, nil end
  v.paste = v.char
  function v.key(name)
    if name == "backspace" then value, problem = value:sub(1, -2), nil
    elseif name == "enter" or name == "numPadEnter" then finish() end
  end
  function v.click(_, x, y)
    if y == 1 and x <= 8 then back() elseif y == 10 and x >= 3 and x <= 6 then finish() end
  end
  ui.show(v)
end

return ui
