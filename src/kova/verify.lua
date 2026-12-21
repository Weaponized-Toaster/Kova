-- The verifier: reads a game's files, without running them, and lists anything that could be malicious.
-- docs/kova.js does the same on the website. tests/verify/cases.txt keeps the two in step.
local verify = {}

local FILES, NET, RUN = "tries to use this computer's files", "tries to use the internet", "tries to run other programs"
local OUT, CODE = "tries to control other devices", "tries to load hidden code"
local NAMES = {
  fs = FILES, io = FILES, http = NET, socket = NET, shell = RUN, multishell = RUN, os = "tries to control the computer",
  peripheral = OUT, rednet = OUT, redstone = OUT, rs = OUT, disk = OUT, turtle = OUT, pocket = OUT, commands = OUT, gps = OUT,
  settings = "tries to change the computer's settings",
  load = CODE, loadstring = CODE, loadfile = CODE, dofile = CODE, require = CODE, package = CODE,
  getfenv = "tries to get around Kova's protection", setfenv = "tries to get around Kova's protection",
  debug = "tries to get around Kova's protection",
}
local HARMLESS_OS = { clock = true, time = true, date = true, day = true, epoch = true }

-- Returns a list of { kind, text, line }. kind: name, number, string or symbol. Comments are left out.
local function tokens(src)
  local list, at, line, size = {}, 1, 1, #src
  while at <= size do
    local kind, stop
    local _, space = src:find("^%s+", at)
    if space then
      stop = space
    elseif src:find("^%-%-", at) then
      local _, open, level = src:find("^%-%-%[(=*)%[", at)
      if open then
        _, stop = src:find("]" .. level .. "]", open + 1, true)
        stop = stop or size
      else
        stop = (src:find("\n", at, true) or size + 1) - 1
      end
    elseif src:find("^%[=*%[", at) then
      local _, open, level = src:find("^%[(=*)%[", at)
      _, stop = src:find("]" .. level .. "]", open + 1, true)
      kind, stop = "string", stop or size
    elseif src:find("^[\"']", at) then
      local quote, from = src:sub(at, at), at + 1
      kind = "string"
      while not stop do
        local hit = src:find("[\\\n" .. quote .. "]", from)
        if not hit then stop = size
        elseif src:sub(hit, hit) == "\\" then from = hit + 2
        else stop = hit end
      end
    else
      _, stop = src:find("^[%a_][%w_]*", at)
      if stop then kind = "name"
      else
        _, stop = src:find("^%d[%w.]*", at)
        if stop then kind = "number"
        else
          kind = "symbol"
          _, stop = src:find("^%.%.%.?", at)
          if not stop then _, stop = src:find("^[=~<>]=", at) end
          stop = stop or at
        end
      end
    end
    local text = src:sub(at, stop)
    if kind then list[#list + 1] = { kind, text, line } end
    for _ in text:gmatch("\n") do line = line + 1 end
    at = stop + 1
  end
  return list
end

-- True if the text is only a table of values, so reading it cannot run anything.
function verify.isData(src)
  local list = tokens(src)
  for _, t in ipairs(list) do
    if t[1] == "name" and t[2] == "function" then return false end
    if t[1] == "symbol" and not t[2]:find("^[{}%[%]=,;%-+/]$") then return false end
  end
  return #list > 0
end

local function checkCode(src, report)
  local list = tokens(src)
  local own = {} -- names the game made itself: a variable called "shell" is no threat
  local function text(i) return list[i] and list[i][2] end
  local function isName(i) return list[i] and list[i][1] == "name" end
  for i, t in ipairs(list) do
    local kind, word, line = t[1], t[2], t[3]
    if kind == "string" then
      if word:lower():find("https?://") then report(line, "contains a web address") end
      local _, codes = word:gsub("\\[%dx]", "")
      if codes > 50 and codes * 8 > #word then report(line, "contains scrambled text") end
    elseif kind == "name" then
      local before = text(i - 1)
      if word == "local" and text(i + 1) ~= "function" then
        local j = i + 1
        while isName(j) do
          if not (text(j + 1) == "=" and text(j + 2) == text(j)) then own[text(j)] = true end
          if text(j + 1) ~= "," then break end
          j = j + 2
        end
      elseif word == "for" then
        local j = i + 1
        while isName(j) do
          own[text(j)] = true
          if text(j + 1) ~= "," then break end
          j = j + 2
        end
      elseif word == "function" then
        local j = i + 1
        if isName(j) and text(j + 1) == "(" then own[text(j)] = true end
        while list[j] and text(j) ~= "(" do j = j + 1 end
        j = j + 1
        while isName(j) do
          own[text(j)] = true
          if text(j + 1) ~= "," then break end
          j = j + 2
        end
      elseif word == "while" and text(i + 1) == "true" and text(i + 2) == "do" then
        local depth, j, ends = 1, i + 3, false
        while list[j] and depth > 0 do
          local w = isName(j) and text(j)
          if w == "do" or w == "function" or w == "if" or w == "repeat" then depth = depth + 1
          elseif w == "end" or w == "until" then depth = depth - 1
          elseif w == "break" or w == "return" or w == "goto" or w == "error" then ends = true end
          j = j + 1
        end
        if not ends then report(line, "has a loop that never ends, which freezes Kova") end
      elseif before ~= "." and before ~= ":" then
        local after = text(i + 1)
        local field = after == "=" and (before == "{" or before == "," or before == ";")
        if word == "_G" or word == "_ENV" then
          local name = after == "." and text(i + 2)
          if not name then report(line, "hides which functions it uses (" .. word .. ")")
          elseif NAMES[name] then report(line, NAMES[name] .. " (" .. name .. ")") end
        elseif NAMES[word] and not own[word] and not field then
          if after == "=" and text(i + 2) ~= word then
            own[word] = true
          elseif word == "os" and after == "." then
            if not HARMLESS_OS[text(i + 2)] then report(line, NAMES.os .. " (os." .. tostring(text(i + 2)) .. ")") end
          else
            report(line, NAMES[word] .. " (" .. word .. ")")
          end
        end
      end
    end
  end
end

-- files: name -> contents. Returns a list of lines to show, empty if nothing was found.
function verify.check(files)
  local names, found = {}, {}
  for name in pairs(files) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do
    local data, seen = files[name], {}
    local function report(line, what)
      if seen[what] then return end
      seen[what] = true
      found[#found + 1] = name .. (line and " line " .. line or "") .. ": " .. what
    end
    local lower = name:lower()
    if lower == "startup" or lower == "startup.lua" or lower:find("^startup/") then
      report(nil, "runs by itself, unprotected, if the computer turns on with this disk in")
    end
    if data:sub(1, 4) == "\27Lua" then
      report(nil, "is compiled, so it cannot be checked")
    elseif name ~= "kova.cart" and name ~= "save.dat" and not data:find("\0", 1, true) then -- pictures contain zeros
      checkCode(data, report)
    end
  end
  return found
end

return verify
