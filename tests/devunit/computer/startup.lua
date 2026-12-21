-- The text editor without its screen. Prints DEV PASS or the failure.
package.path = package.path .. ";/kova/?.lua"
local text = require "dev.text"
local hints = require "dev.hints"

local function is(got, want, what) if got ~= want then error(("%s: got %q, want %q"):format(what, tostring(got), tostring(want)), 2) end end
local function typed(ed, str) for c in str:gmatch(".") do if c == "\n" then ed:key("enter") else ed:type(c) end end end

local function run()
  -- colours: pink words, green strings, silver comments, orange numbers, blue calls
  is((text.colour([[if x == 10 then f("a\"b") end -- hi]], false)), "66000000110666603055555500666088888", "colours")
  local c, state = text.colour("a = [==[ x", false)
  is(c, "0000555555", "long string") is(state, "5]==]", "its state")
  c, state = text.colour("y ]] ]==] --[[ z", state)
  is(c, "5555555550888888", "long string goes on") is(state, "8]]", "long comment begins")
  is((text.colour("g.print(k.w, t.k, 1.5)", false)), "9033333090000000001110", "names")

  -- typing with automatic indenting
  local ed = text.new("", true)
  typed(ed, "local function f(a)\nif a then\nreturn 1\nelse\nreturn 2\nend\nend")
  is(ed:text(), "local function f(a)\n  if a then\n    return 1\n  else\n    return 2\n  end\nend", "indenting")
  local whole = ed:text()

  -- undo everything, then redo it
  local steps = 0
  while #ed.undos > 0 do ed:undo() steps = steps + 1 end
  is(ed:text(), "", "undo") assert(steps < 40, "undo works in words, not letters: " .. steps)
  while #ed.redos > 0 do ed:redo() end
  is(ed:text(), whole, "redo")

  -- selecting, replacing, pasting several lines
  ed = text.new("one\r\ntwo\nthree", true)
  is(#ed.lines, 3, "Windows line endings")
  ed:moveTo(1, 2) ed:moveTo(3, 3, true)
  is(ed:selected(), "ne\ntwo\nth", "selection")
  ed:insert("X\nY") is(ed:text(), "oX\nYree", "replace") is(ed.y .. ":" .. ed.x, "2:2", "cursor")
  ed:undo() is(ed:text(), "one\ntwo\nthree", "undo replace")
  ed:selectAll() ed:key("tab") is(ed:text(), "  one\n  two\n  three", "indent")
  ed:key("tab", false, true) is(ed:text(), "one\ntwo\nthree", "outdent")
  ed:selectAll() ed:key("delete") is(ed:text(), "", "delete all")
  ed:key("backspace") ed:key("delete") ed:key("up") ed:key("left") is(ed:text(), "", "nothing left to delete")

  -- moving
  ed = text.new("    abc.def(1)\n\nlast", true)
  ed:key("end") is(ed.x, 15, "end") ed:key("home") is(ed.x, 5, "home") ed:key("home") is(ed.x, 1, "home again")
  ed:key("right", true) is(ed.x, 8, "word right") ed:key("left", true) is(ed.x, 5, "word left")
  ed:key("backspace") is(ed.lines[1], "  abc.def(1)", "backspace takes a whole indent")
  ed:key("end") ed:key("down") ed:key("down") is(ed.y .. ":" .. ed.x, "3:5", "keeps its column")
  ed:key("delete") ed:key("home", true) is(ed.y, 1, "top") ed:key("end", true) is(ed.y, 3, "bottom")
  assert(ed:find("ABC") and ed.y == 1 and ed:selected() == "abc", "find goes round") assert(not ed:find("zzz"), "find nothing")

  -- random edits: undoing them all always gives back the start
  math.randomseed(5)
  for round = 1, 30 do
    local start = "a b\n  c\n\nif x then\nend"
    ed = text.new(start, true)
    local ops = { "left", "right", "up", "down", "enter", "backspace", "delete", "tab", "home", "end" }
    for _ = 1, 60 do
      local op = math.random(1, 14)
      if op <= 10 then ed:key(ops[op], math.random(4) == 1, math.random(3) == 1, 5)
      elseif op == 11 then ed:insert("q\nw") else ed:type(("ab "):sub(math.random(1, 3)):sub(1, 1)) end
      assert(ed.lines[ed.y] and ed.x >= 1 and ed.x <= #ed.lines[ed.y] + 1, "cursor is outside the text")
    end
    local final = ed:text()
    while #ed.undos > 0 do ed:undo() end
    is(ed:text(), start, "round " .. round)
    while #ed.redos > 0 do ed:redo() end
    is(ed:text(), final, "redo of round " .. round)
  end

  -- hints
  local hint, rest = hints.get("  g.re") is(hint, "g.rect(x, y, w, h, colour)", "hint") is(rest, "ct", "completion")
  hint, rest = hints.get("x = k.key") is(hint, "keyHeld keyPressed keys", "choices") is(rest, "", "no single completion")
  is(hints.get("g.rect(1, 2"), "g.rect(x, y, w, h, colour)", "inside a call") is(hints.get("local x"), nil, "no hint")

  -- a .kova file gives back exactly what went in, for every kind of byte
  local store = require "store"
  local bytes = {}
  for i = 0, 255 do bytes[i + 1] = string.char(i) end
  local all = { ["kova.cart"] = '{ title = "T" }', ["a.png"] = table.concat(bytes), ["b"] = "x", ["lib/c.lua"] = "xy", ["empty"] = "" }
  local game = store.unpack(store.pack("T", "A", all))
  is(game.title .. game.author, "TA", "title and author")
  for name, data in pairs(all) do assert(game.files[name] == data, name .. " changed") end
  assert(not store.unpack("junk") and not store.unpack(store.pack("T", "A", { ["startup.lua"] = "x", ["kova.cart"] = "{ }" })), "bad files are refused")

  -- a long file stays quick
  local lines = {}
  for i = 1, 3000 do lines[i] = "local v" .. i .. " = g.rect(1, 2, 'x') -- [[ note" end
  ed = text.new(table.concat(lines, "\n"), true)
  local began = os.epoch("utc")
  ed:moveTo(3000, 1) ed:follow(51, 17) ed:draw(1, 1, 51, 17)
  for _ = 1, 20 do ed:type("a") ed:follow(51, 17) ed:draw(1, 1, 51, 17) end
  local ms = os.epoch("utc") - began
  assert(ms < 1500, "slow: " .. ms .. " ms")
  return ms
end

local ok, err = pcall(run)
term.clear() term.setCursorPos(1, 1)
print(ok and "DEV PASS " .. err .. " ms" or "DEV FAIL " .. tostring(err))
