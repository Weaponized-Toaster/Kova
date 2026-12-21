-- The text editor itself: lines, cursor, selection, undo and Lua colours. main.lua draws the bars around it.
local text = {}

local WHITE, ORANGE, SKY, LIME, PINK, GREY, SILVER, CYAN, NAVY, RED, BLACK = "0", "1", "3", "5", "6", "7", "8", "9", "b", "e", "f"
local MOST_UNDO = 300

---------------------------------------------------------------- colours

local words = {}
for w in ("and break do else elseif end for function goto if in local not or repeat return then until while"):gmatch("%a+") do words[w] = PINK end
for w in ("true false nil"):gmatch("%a+") do words[w] = ORANGE end
words.k, words.g = CYAN, CYAN

-- Colours one line. state: false, or what ends the comment or [[string]] that an earlier line began, such as "8]]".
-- Returns a colour digit for each character, and the state for the next line.
function text.colour(line, state)
  local out, at, size = {}, 1, #line
  while at <= size do
    local stop, colour
    if state then
      _, stop = line:find(state:sub(2), at, true)
      colour = state:sub(1, 1)
      if stop then state = false else stop = size end
    else
      local long = line:match("^%-%-%[(=*)%[", at)
      local level = long or line:match("^%[(=*)%[", at)
      if level then
        state = (long and SILVER or LIME) .. "]" .. level .. "]"
        stop = at + #level + (long and 3 or 1)
        colour = state:sub(1, 1)
      elseif line:find("^%-%-", at) then
        stop, colour = size, SILVER
      elseif line:find("^[\"']", at) then
        local quote, from = line:sub(at, at), at + 1
        colour = LIME
        while not stop do
          local hit = line:find("[\\" .. quote .. "]", from)
          if not hit then stop = size
          elseif line:sub(hit, hit) == "\\" then from = hit + 2
          else stop = hit end
        end
      else
        _, stop = line:find("^[%a_][%w_]*", at)
        if stop then
          colour = words[line:sub(at, stop)]
          if colour and at > 1 and line:sub(at - 1, at - 1) == "." and line:sub(at - 2, at - 2) ~= "." then colour = nil end
          colour = colour or line:find("^%s*%(", stop + 1) and SKY or WHITE
        else
          _, stop = line:find("^%d[%w.]*", at)
          colour = stop and ORANGE or WHITE
          stop = stop or at
        end
      end
    end
    out[#out + 1] = colour:rep(stop - at + 1)
    at = stop + 1
  end
  return table.concat(out):sub(1, size), state
end

---------------------------------------------------------------- text

local function split(str)
  local lines = {}
  for line in (str:gsub("\r\n?", "\n") .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
  return lines
end

local Editor = {}
Editor.__index = Editor

function text.new(str, isLua)
  return setmetatable({
    lines = split(str), isLua = isLua,
    x = 1, y = 1, goal = 1,     -- the cursor, and the column that up and down try to keep
    left = 0, top = 0,          -- scrolling
    mark = nil,                 -- where the selection began: { y, x }
    states = { false }, known = 1, -- states[i]: how line i starts, right up to line `known`
    undos = {}, redos = {},
    changed = false, version = 0,
  }, Editor)
end

function Editor:text() return table.concat(self.lines, "\n") end

-- Replaces everything between two places. Every change goes through here. Returns the old text.
function Editor:splice(y1, x1, y2, x2, new)
  local lines, old = self.lines, nil
  if y1 == y2 then old = lines[y1]:sub(x1, x2 - 1)
  else old = lines[y1]:sub(x1) .. "\n" .. (y2 > y1 + 1 and table.concat(lines, "\n", y1 + 1, y2 - 1) .. "\n" or "") .. lines[y2]:sub(1, x2 - 1) end
  local fresh = split(new)
  self.y, self.x = y1 + #fresh - 1, #fresh[#fresh] + (#fresh == 1 and x1 or 1)
  fresh[#fresh] = fresh[#fresh] .. lines[y2]:sub(x2)
  fresh[1] = lines[y1]:sub(1, x1 - 1) .. fresh[1]
  local count, grow = #lines, #fresh - (y2 - y1 + 1)
  if grow ~= 0 then
    table.move(lines, y2 + 1, count, y2 + 1 + grow)
    for i = count + 1 + grow, count do lines[i] = nil end
  end
  for i, line in ipairs(fresh) do lines[y1 + i - 1] = line end
  self.known = math.min(self.known, y1)
  self.goal, self.mark, self.auto = self.x, nil, nil
  self.changed, self.version = true, self.version + 1
  return old
end

function Editor:replace(y1, x1, y2, x2, new)
  new = new:gsub("\r\n?", "\n")
  local before = { self.y, self.x }
  local old = self:splice(y1, x1, y2, x2, new)
  if old == "" and new == "" then return end
  local last = self.undos[#self.undos]
  self.redos = {}
  if last and not last.closed and old == "" and #new == 1 and new:find("%S") and last.y2 == y1 and last.x2 == x1 and last.new ~= "" then
    last.new = last.new .. new -- a word is undone as one step
  elseif last and not last.closed and new == "" and last.new == "" and #old == 1 and y2 == last.y and x2 == last.x then
    last.old, last.y, last.x = old .. last.old, y1, x1
  else
    last = { y = y1, x = x1, old = old, new = new, before = before }
    self.undos[#self.undos + 1] = last
    if #self.undos > MOST_UNDO then table.remove(self.undos, 1) end
  end
  last.y2, last.x2 = self.y, self.x
end

local function ending(y, x, str)
  local lines = split(str)
  return y + #lines - 1, #lines[#lines] + (#lines == 1 and x or 1)
end

function Editor:undo()
  local step = table.remove(self.undos)
  if not step then return end
  local y2, x2 = ending(step.y, step.x, step.new)
  self:splice(step.y, step.x, y2, x2, step.old)
  self.y, self.x = step.before[1], step.before[2]
  self.goal, step.closed = self.x, true
  self.redos[#self.redos + 1] = step
end

function Editor:redo()
  local step = table.remove(self.redos)
  if not step then return end
  local y2, x2 = ending(step.y, step.x, step.old)
  self:splice(step.y, step.x, y2, x2, step.new)
  self.undos[#self.undos + 1] = step
end

---------------------------------------------------------------- cursor and selection

-- The selection in order, or nil.
function Editor:selection()
  local m = self.mark
  if not m or m[1] == self.y and m[2] == self.x then return nil end
  if m[1] < self.y or m[1] == self.y and m[2] < self.x then return m[1], m[2], self.y, self.x end
  return self.y, self.x, m[1], m[2]
end

function Editor:selected()
  local y1, x1, y2, x2 = self:selection()
  if not y1 then return nil end
  if y1 == y2 then return self.lines[y1]:sub(x1, x2 - 1) end
  return self.lines[y1]:sub(x1) .. "\n" .. (y2 > y1 + 1 and table.concat(self.lines, "\n", y1 + 1, y2 - 1) .. "\n" or "") .. self.lines[y2]:sub(1, x2 - 1)
end

function Editor:moveTo(y, x, select)
  if select then self.mark = self.mark or { self.y, self.x } else self.mark = nil end
  self.y = math.max(1, math.min(#self.lines, y))
  self.x = math.max(1, math.min(#self.lines[self.y] + 1, x))
  self.goal, self.auto = self.x, nil
  local last = self.undos[#self.undos]
  if last then last.closed = true end
end

function Editor:selectAll()
  self.mark = { 1, 1 }
  self.y, self.x = #self.lines, #self.lines[#self.lines] + 1
end

function Editor:insert(str)
  local y1, x1, y2, x2 = self:selection()
  if not y1 then y1, x1, y2, x2 = self.y, self.x, self.y, self.x end
  self:replace(y1, x1, y2, x2, str)
end

-- Finds text after the cursor, starting over at the top. Returns whether it is anywhere.
function Editor:find(want)
  want = want:lower()
  if want == "" then return false end
  for i = 0, #self.lines do
    local y = (self.y - 1 + i) % #self.lines + 1
    local x = self.lines[y]:lower():find(want, i == 0 and self.x or 1, true)
    if x then
      self:moveTo(y, x)
      self:moveTo(y, x + #want, true)
      return true
    end
  end
  return false
end

---------------------------------------------------------------- typing

local function opens(line)
  line = line:gsub("%-%-.*", "")
  return line:find("%f[%w_]then%s*$") or line:find("%f[%w_]do%s*$") or line:find("%f[%w_]else%s*$") or line:find("%f[%w_]repeat%s*$")
    or line:find("%f[%w_]function[^()]*%([^()]*%)%s*$") or line:find("[({]%s*$")
end
local CLOSERS = { ["end"] = true, ["else"] = true, ["elseif"] = true, ["until"] = true, ["}"] = true, [")"] = true }

function Editor:type(char)
  local auto = self.auto
  self:insert(char)
  -- "end" and the like move back under what they close, once, on a line that Enter made.
  local indent, word = self.lines[self.y]:match("^( +)(%S+)$")
  if auto == self.y and self.isLua then
    if indent and CLOSERS[word] and #indent >= 2 then
      local x = self.x - 2
      self:replace(self.y, 1, self.y, 3, "")
      self.x, self.goal = x, x
    else
      self.auto = auto
    end
  end
end

function Editor:newline()
  local line = self.lines[self.y]
  local before = line:sub(1, self.x - 1)
  local indent = before:match("^ *")
  if self.isLua and opens(before) then indent = indent .. "  " end
  self:insert("\n" .. indent)
  self.auto = self.y
end

-- Moves the selected lines, or this one, in or out by two spaces.
function Editor:indent(out)
  local y1, _, y2, x2 = self:selection()
  if not y1 then y1, y2 = self.y, self.y
  elseif x2 == 1 then y2 = y2 - 1 end
  local lines = {}
  for y = y1, y2 do lines[#lines + 1] = out and self.lines[y]:gsub("^  ?", "") or self.lines[y] == "" and "" or "  " .. self.lines[y] end
  local mark, x, shorter = self.mark, self.x, #self.lines[self.y]
  self:replace(y1, 1, y2, #self.lines[y2] + 1, table.concat(lines, "\n"))
  if mark then self.mark, self.y, self.x = { y1, 1 }, y2, #self.lines[y2] + 1
  else self.x = math.max(1, x + #self.lines[self.y] - shorter) end
  self.goal = self.x
end

local function wordLeft(line, x)
  local before = line:sub(1, x - 1)
  return #(before:match("^(.-)[%w_]+%s*$") or before:match("^(.-)[^%w_%s]+%s*$") or "") + 1
end
local function wordRight(line, x)
  local _, stop = line:find("^%s*[%w_]+", x)
  if not stop then _, stop = line:find("^%s*[^%w_%s]+", x) end
  return (stop or #line) + 1
end

-- page: how many lines a page is. Returns whether the key did something.
function Editor:key(name, ctrl, shift, page)
  local line = self.lines[self.y]
  if name == "left" then
    local y1, x1 = self:selection()
    if y1 and not shift then self:moveTo(y1, x1)
    elseif self.x == 1 then if self.y > 1 then self:moveTo(self.y - 1, math.huge, shift) else self:moveTo(1, 1, shift) end
    else self:moveTo(self.y, ctrl and wordLeft(line, self.x) or self.x - 1, shift) end
  elseif name == "right" then
    local y1, _, y2, x2 = self:selection()
    if y1 and not shift then self:moveTo(y2, x2)
    elseif self.x > #line then if self.y < #self.lines then self:moveTo(self.y + 1, 1, shift) else self:moveTo(self.y, self.x, shift) end
    else self:moveTo(self.y, ctrl and wordRight(line, self.x) or self.x + 1, shift) end
  elseif name == "up" or name == "down" or name == "pageUp" or name == "pageDown" then
    local goal = self.goal
    local by = (name == "up" or name == "down") and 1 or page
    self:moveTo(self.y + ((name == "up" or name == "pageUp") and -by or by), goal, shift)
    self.goal = goal
  elseif name == "home" then
    local first = #line:match("^%s*") + 1
    self:moveTo(ctrl and 1 or self.y, ctrl and 1 or self.x == first and 1 or first, shift)
  elseif name == "end" then
    self:moveTo(ctrl and #self.lines or self.y, math.huge, shift)
  elseif name == "enter" or name == "numPadEnter" then
    self:newline()
  elseif name == "tab" then
    if shift or self:selection() then self:indent(shift) else self:insert((" "):rep(2 - (self.x - 1) % 2)) end
  elseif name == "backspace" or name == "delete" then
    if self:selection() then self:insert("")
    elseif name == "backspace" then
      if self.x == 1 then
        if self.y > 1 then self:replace(self.y - 1, #self.lines[self.y - 1] + 1, self.y, 1, "") end
      else
        local spaces = not line:sub(1, self.x - 1):find("%S") and self.x % 2 == 1
        self:replace(self.y, ctrl and wordLeft(line, self.x) or self.x - (spaces and 2 or 1), self.y, self.x, "")
      end
    elseif self.x <= #line then self:replace(self.y, self.x, self.y, ctrl and wordRight(line, self.x) or self.x + 1, "")
    elseif self.y < #self.lines then self:replace(self.y, self.x, self.y + 1, 1, "") end
  else
    return false
  end
  return true
end

---------------------------------------------------------------- drawing

function Editor:gutter() return #tostring(#self.lines) + 1 end

-- Scrolls so that the cursor can be seen in a space of this size.
function Editor:follow(w, h)
  w = w - self:gutter()
  self.top = math.max(self.y - h, math.min(self.top, self.y - 1))
  self.left = math.max(self.x - w, math.min(self.left, math.max(0, self.x - 4)))
  if self.x < w - 1 then self.left = 0 end
end

function Editor:scroll(by, h) self.top = math.max(0, math.min(self.top + by, math.max(0, #self.lines - h))) end

-- The place in the text under a spot of the window, counted from 1,1.
function Editor:at(px, py)
  local y = math.max(1, math.min(#self.lines, self.top + py))
  return y, math.max(1, math.min(#self.lines[y] + 1, self.left + px - self:gutter()))
end

-- badLine: a line number to show in red. Returns where the cursor is, if it can be seen.
function Editor:draw(px, py, w, h, badLine)
  while self.known <= math.min(self.top + h, #self.lines) do
    local i = self.known
    local _
    if self.isLua then _, self.states[i + 1] = text.colour(self.lines[i], self.states[i]) end
    self.known = i + 1
  end
  local gutter = self:gutter()
  local room = w - gutter
  local y1, x1, y2, x2 = self:selection()
  for row = 1, h do
    local y = self.top + row
    local line = self.lines[y]
    term.setCursorPos(px, py + row - 1)
    if not line then
      term.blit((" "):rep(w), WHITE:rep(w), BLACK:rep(w))
    else
      local colour = self.isLua and text.colour(line, self.states[y]) or WHITE:rep(#line)
      local back = (y == self.y and NAVY or BLACK):rep(room)
      if y1 and y >= y1 and y <= y2 then
        local from = math.max(1, (y == y1 and x1 or 1) - self.left)
        local to = math.min(room, (y == y2 and x2 - 1 or #line + 1) - self.left)
        if to >= from then back = back:sub(1, from - 1) .. GREY:rep(to - from + 1) .. back:sub(to + 1) end
      end
      local shown = line:sub(self.left + 1, self.left + room):gsub("%c", " ")
      local pad = room - #shown
      local number = ("%" .. gutter - 1 .. "d "):format(y)
      term.blit(number .. shown .. (" "):rep(pad),
        (y == badLine and RED or y == self.y and WHITE or GREY):rep(gutter) .. colour:sub(self.left + 1, self.left + room) .. WHITE:rep(pad),
        BLACK:rep(gutter) .. back)
    end
  end
  local cx, cy = self.x - self.left, self.y - self.top
  if cx >= 1 and cx <= room and cy >= 1 and cy <= h then return px + gutter + cx - 1, py + cy - 1 end
end

return text
