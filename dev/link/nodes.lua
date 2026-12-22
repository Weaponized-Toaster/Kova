-- Every KovaLink node: what it looks like and the Lua it becomes. docs/KOVALINK.md explains them to players.
--
-- A node has ins (what goes in) and outs. An in is { key, label, type, first value, choices }.
-- Types with a pin, so a wire can go in:  num text yes thing any colour
--   flow: another arrow for white wires, besides the one in the title
-- Types that are only filled in:          kind pic model var list block prop key choice file
-- run: the Lua of a step.  value (or values, one for each out): the Lua of a value.
--   values: for a node with several outs, the Lua of each one but the first.
--   $key is replaced by what goes in, and @key by the place that keeps this step's own out.
--   Instead of text they can be functions. c is the writer from compile.lua.
-- use: the helpers it needs, from compile.lua.
local nodes = { list = {}, by = {} }

local ORANGE, MAGENTA, SKY, YELLOW, LIME, PINK, SILVER, CYAN, PURPLE, GREEN = 1, 2, 3, 4, 5, 6, 8, 9, 10, 13
nodes.groups = {
  { "Events", ORANGE }, { "Flow", SKY }, { "Things", CYAN }, { "Drawing", PINK }, { "Values", LIME },
  { "Variables", YELLOW }, { "Lists", MAGENTA }, { "Sound", PURPLE }, { "Other", SILVER },
  { "3D", GREEN, gpu = true }, -- only shown with a GPU screen, or in a game that has it already
}
nodes.pins = { flow = 0, num = LIME, text = PINK, yes = YELLOW, thing = CYAN, any = SILVER, colour = ORANGE }

local BUTTONS = { "up", "down", "left", "right", "a", "b" }
nodes.shown = { a = "a (Space)", b = "b (X)" } -- how a choice is shown, if not as itself

local EFFECTS = {
  coin = '{ { 0, "bit", 17, 1 }, { 2, "bit", 22, 1 } }',
  jump = '{ { 0, "bit", 8, 0.8 }, { 1, "bit", 13, 0.8 }, { 2, "bit", 18, 0.8 } }',
  hurt = '{ { 0, "didgeridoo", 10, 1.5 }, { 3, "didgeridoo", 5, 1.5 } }',
  shoot = '{ { 0, "snare", 18, 0.8 }, { 1, "bit", 10, 0.6 } }',
  boom = '{ { 0, "basedrum", 4, 2 }, { 1, "snare", 2, 1.5 }, { 3, "basedrum", 1, 1.5 } }',
  win = '{ { 0, "bit", 12, 1 }, { 3, "bit", 16, 1 }, { 6, "bit", 19, 1 }, { 9, "bit", 24, 1 } }',
  lose = '{ { 0, "bit", 12, 1 }, { 4, "bit", 8, 1 }, { 8, "bit", 5, 1 }, { 12, "bit", 1, 1 } }',
}

local group
local function node(type, title, about, o)
  o.type, o.title, o.about, o.group = type, title, about, group
  o.ins, o.outs = o.ins or {}, o.outs or {}
  -- Steps have a white wire in and, unless they end things, one out.
  if group[1] == "Events" then o.event = true end
  o.step = not o.event and (o.run ~= nil)
  if (o.event or o.step) and not o.ends then table.insert(o.outs, 1, { "then", "", "flow" }) end
  for _, side in ipairs { "ins", "outs" } do
    for i, pin in ipairs(o[side]) do
      pin.key, pin.label, pin.type, pin.first, pin.choices, pin.at = pin[1], pin[2], pin[3], pin[4], pin[5], i
      pin.pin = nodes.pins[pin.type] ~= nil
      o[side][pin.key] = pin
    end
  end
  nodes.list[#nodes.list + 1] = o
  nodes.by[type] = o
end

-- Can a wire carry this type of value into that type of pin?
function nodes.fits(from, to)
  if from == to then return true end
  if from == "flow" or to == "flow" then return false end
  return from == "any" or to == "any" or to == "text" and (from == "num" or from == "yes")
    or to == "colour" and from == "num" or to == "num" and from == "colour"
end

---------------------------------------------------------------- events

group = nodes.groups[1]
node("start", "When it starts", "Runs once, when the game starts.", {})
node("frame", "Every frame", "Runs 20 times a second. Move things here.", {})
node("draw", "When drawing", "Runs 20 times a second. Draw the picture here.", {})
node("press", "When pressed", "Runs once each time the button goes down.", { ins = { { "button", "button", "choice", "a", BUTTONS } } })
node("key", "When key pressed", "Any key, by name: q, one, tab, leftShift.", { ins = { { "key", "key", "key", "q" } } })
node("timer", "Every so often", "Runs again and again, with a pause in between.", { ins = { { "seconds", "seconds", "num", 1 } } })
node("hit", "When things touch", "Runs every frame that they overlap.",
  { ins = { { "a", "one", "kind", "player" }, { "b", "other", "kind", "enemy" } }, outs = { { "one", "one", "thing" }, { "other", "other", "thing" } }, use = { "touching", "all" } })
node("made", "When a thing is made", "Runs for each new thing of a kind.",
  { ins = { { "kind", "kind", "kind", "enemy" } }, outs = { { "thing", "thing", "thing" } }, use = { "things" } })
node("removed", "When a thing is removed", "Runs when a thing of a kind is taken out.",
  { ins = { { "kind", "kind", "kind", "enemy" } }, outs = { { "thing", "thing", "thing" } }, use = { "remove" } })
node("touch", "When tapped", "Runs when a player taps the monitor.", { outs = { { "x", "x", "num" }, { "y", "y", "num" } } })
node("called", "When called", "Your own block. Run it with Call.", { ins = { { "name", "name", "block", "my block" } }, outs = { { "value", "value", "any" } } })

---------------------------------------------------------------- flow

group = nodes.groups[2]
node("if", "If", "Runs yes or no, and then what comes after.", {
  ins = { { "test", "is it so?", "yes", true } }, outs = { { "yes", "yes", "flow" }, { "no", "no", "flow" } },
  run = function(c, n)
    local no = n.to.no
    if n.to.yes or not no then
      c.put("if $test then")
      c.inside("yes")
      if no then c.put("else") c.inside("no") end
    else
      c.put("if not $test then")
      c.inside("no")
    end
    c.put("end")
  end,
})
node("repeat", "Repeat", "Runs each a number of times. Count starts at 1.", {
  ins = { { "times", "times", "num", 10 } }, outs = { { "each", "each", "flow" }, { "count", "count", "num" } }, use = { "repeat" },
  later = true, -- what follows it is inside its Lua, so it can wait for a Wait in each
  run = function(c, n)
    c.put("repeatTimes($times, val, function(val, i)")
    c.inside("each", "@count = i")
    c.put("end, function(val)")
    c.inside("then")
    c.put("end)")
  end,
})
node("until", "Repeat until", "Repeats every frame. A wire into until stops it.", {
  ins = { { "until", "until", "flow" } }, outs = { { "each", "each", "flow" } }, use = { "loop" },
  later = true, -- what follows it is inside its Lua
  run = function(c, n)
    c.put("loop(" .. n.id .. ", val, function(val)")
    c.inside("each")
    c.put("end, function(val)")
    c.inside("then")
    c.put("end)")
  end,
})
node("each", "For each thing", "Runs each for every thing of one kind.", {
  ins = { { "kind", "kind", "kind", "enemy" } }, outs = { { "each", "each", "flow" }, { "thing", "thing", "thing" } }, use = { "all" },
  run = function(c, n)
    c.put("for _, thing in ipairs(all($kind)) do if not thing.gone then")
    c.inside("each", "@thing = thing")
    c.put("end end")
  end,
})
node("wait", "Wait", "Runs later after a while. The rest goes on now.", {
  ins = { { "seconds", "seconds", "num", 1 } }, outs = { { "later", "later", "flow" } }, use = { "wait" },
  run = function(c, n)
    c.put("wait($seconds, val, function(val)")
    c.inside("later")
    c.put("end)")
  end,
})
node("call", "Call", "Runs your own block, made with When called.", {
  ins = { { "name", "name", "block", "my block" }, { "value", "value", "any", 0 } },
  run = function(c, n) for _, id in ipairs(c.blocks(n)) do c.put("on.called_" .. id .. "({ value" .. id .. " = $value })") end end,
})
node("runfile", "Run a file", "Starts another file. Its events join the game.", {
  ins = { { "file", "file", "file", "" } }, run = function(c, n) c.put((c.file(n):gsub("[$@]", "%%%0"))) end,
})
node("again", "Start again", "Starts the whole game again.", { ends = true, run = "again = true" })
node("exit", "Leave the game", "Goes back to Kova's menu.", { ends = true, run = "k.exit()" })

---------------------------------------------------------------- things

group = nodes.groups[3]
local THING = { "thing", "thing", "thing", "player" }
local function thing() return { table.unpack(THING) } end
node("make", "Make a thing", "Puts a new thing in the game. Kind is its name.", {
  ins = { { "kind", "kind", "kind", "player" }, { "picture", "picture", "pic", "" }, { "x", "x", "num", 75 }, { "y", "y", "num", 53 } },
  outs = { { "thing", "thing", "thing" } }, use = { "things" }, run = "@thing = make($kind, $picture, $x, $y)",
})
node("remove", "Remove a thing", "Takes it out of the game.", { ins = { thing() }, use = { "remove" }, run = "remove($thing)" })
node("move", "Move", "Moves a thing. Use - for left and up.",
  { ins = { thing(), { "x", "right", "num", 1 }, { "y", "down", "num", 0 } }, use = { "move" }, run = "move($thing, $x, $y)" })
node("steer", "Move with buttons", "Moves a thing with the arrows or WASD.", {
  ins = { thing(), { "speed", "speed", "num", 2 }, { "ways", "ways", "choice", "all", { "all", "left and right", "up and down" } } },
  use = { "steer" }, run = 'steer($thing, $speed, "$ways")',
})
node("follow", "Move towards", "Moves a thing towards another thing.",
  { ins = { { "thing", "thing", "thing", "enemy" }, { "to", "towards", "thing", "player" }, { "speed", "speed", "num", 1 } }, use = { "follow" }, run = "follow($thing, $to, $speed)" })
node("flip", "Flip", "Mirrors the picture of a thing, or turns it back.", {
  ins = { thing(), { "way", "way", "choice", "left to right", { "left to right", "upside down" } }, { "on", "flipped", "yes", true } },
  use = { "flip" }, run = 'flip($thing, "$way", $on)',
})
node("place", "Put at", "Puts a thing somewhere. 0, 0 is the top left.",
  { ins = { thing(), { "x", "x", "num", 75 }, { "y", "y", "num", 53 } }, use = { "place" }, run = "place($thing, $x, $y)" })
node("stay", "Keep on screen", "Stops a thing at the edges.", { ins = { thing() }, use = { "stay" }, run = "stay($thing)" })
node("setprop", "Set its", "Changes x, y, size, picture, kind or your own.",
  { ins = { thing(), { "name", "what", "prop", "size" }, { "value", "to", "any", 2 } }, use = { "setProp" }, run = "setProp($thing, $name, $value)" })
node("changeprop", "Change its", "Adds to a number of a thing. Use - to take away.",
  { ins = { thing(), { "name", "what", "prop", "x" }, { "by", "by", "num", 1 } }, use = { "changeProp" }, run = "changeProp($thing, $name, $by)" })
node("prop", "Get its", "x, y, size, picture, kind or your own.",
  { ins = { thing(), { "name", "what", "prop", "x" } }, outs = { { "value", "", "any" } }, use = { "prop" }, value = "prop($thing, $name)" })
node("first", "The first", "The oldest thing of a kind.", { ins = { { "kind", "kind", "kind", "player" } }, outs = { { "thing", "", "thing" } }, use = { "the" }, value = "the($kind)" })
node("count", "How many", "Counts the things of a kind.", { ins = { { "kind", "kind", "kind", "enemy" } }, outs = { { "value", "", "num" } }, use = { "all" }, value = "#all($kind)" })
node("touching", "Are they touching?", "Yes if they touch, and on which side of thing.", {
  ins = { thing(), { "other", "other", "thing", "enemy" } },
  outs = { { "value", "", "yes" }, { "up", "up", "yes" }, { "down", "down", "yes" }, { "left", "left", "yes" }, { "right", "right", "yes" } },
  use = { "touching" }, value = "touching($thing, $other)",
  values = { up = 'side($thing, $other, "up")', down = 'side($thing, $other, "down")', left = 'side($thing, $other, "left")', right = 'side($thing, $other, "right")' },
})
node("outside", "Is it off screen?", "Yes if no part of the thing can be seen.", { ins = { thing() }, outs = { { "value", "", "yes" } }, use = { "outside" }, value = "outside($thing)" })
node("distance", "Distance", "How far apart two things are.",
  { ins = { thing(), { "other", "other", "thing", "enemy" } }, outs = { { "value", "", "num" } }, use = { "distance" }, value = "distance($thing, $other)" })

---------------------------------------------------------------- drawing

group = nodes.groups[4]
local X, Y = { "x", "x", "num", 4 }, { "y", "y", "num", 4 }
local function at() return { table.unpack(X) }, { table.unpack(Y) } end
local function colour(c) return { "colour", "colour", "colour", c } end
local function drawing(type, title, about, ins, run, use) node(type, title, about, { ins = ins, run = run, use = use, draws = true }) end
local x, y = at()
drawing("clear", "Fill the screen", "Wipes the picture with a colour. Do it first.", { colour(15) }, "g.clear($colour)")
drawing("things", "Draw all things", "Draws every thing with its picture.", {}, "drawThings()", { "drawThings" })
drawing("write", "Write", "Big letters. The screen is 158 by 114.",
  { { "text", "text", "text", "HELLO" }, x, y, colour(0), { "size", "size", "num", 1 } }, "g.print($text, $x, $y, $colour, $size)")
_, y = at()
drawing("middle", "Write in the middle", "Big letters, halfway across the screen.",
  { { "text", "text", "text", "HELLO" }, y, colour(0), { "size", "size", "num", 2 } }, "g.printCentre($text, $y, $colour, $size)")
x, y = at()
drawing("small", "Write small", "Minecraft's letters. Always on top.", { { "text", "text", "text", "Hello" }, x, y, colour(0) }, "small($text, $x, $y, $colour)", { "small" })
x, y = at()
drawing("box", "Draw a box", "A filled box.", { x, y, { "w", "width", "num", 20 }, { "h", "height", "num", 10 }, colour(5) }, "g.rect($x - camera.x, $y - camera.y, $w, $h, $colour)")
x, y = at()
drawing("frame2", "Draw an outline", "The edge of a box.", { x, y, { "w", "width", "num", 20 }, { "h", "height", "num", 10 }, colour(5) }, "g.frame($x - camera.x, $y - camera.y, $w, $h, $colour)")
x, y = at()
drawing("picture", "Draw a picture", "Only shows it. To move it about, make a thing.",
  { { "picture", "picture", "pic", "" }, x, y, { "size", "size", "num", 1 } }, "g.sprite(pictures[$picture], $x - camera.x, $y - camera.y, $size)")
node("camera", "Move the camera", "Shows another part of the world. Text stays put.", {
  ins = { { "way", "way", "choice", "right", { "right", "left", "down", "up" } }, { "by", "by", "num", 1 } },
  use = { "camera" }, run = 'moveCamera("$way", $by)',
})

---------------------------------------------------------------- values

group = nodes.groups[5]
local function value(type, title, about, out, ins, code, use) node(type, title, about, { ins = ins, outs = { { "value", "", out } }, value = code, use = use }) end
value("math", "Maths", "Adds, takes away, multiplies or divides.", "num",
  { { "a", "", "num", 1 }, { "op", "", "choice", "+", { "+", "-", "*", "/", "remainder" } }, { "b", "", "num", 1 } },
  function(n) return "($a " .. (n.set.op == "remainder" and "%" or n.set.op) .. " $b)" end)
value("compare", "Compare", "Yes if it is so.", "yes",
  { { "a", "", "any", 0 }, { "op", "", "choice", "=", { "=", "is not", "<", ">", "<=", ">=" } }, { "b", "", "any", 0 } },
  function(n) return "($a " .. (({ ["="] = "==", ["is not"] = "~=" })[n.set.op] or n.set.op) .. " $b)" end)
value("both", "And / or", "Puts two yes or no answers together.", "yes",
  { { "a", "", "yes", true }, { "op", "", "choice", "and", { "and", "or" } }, { "b", "", "yes", true } }, "($a $op $b)")
value("not", "Not", "Turns yes into no, and no into yes.", "yes", { { "a", "", "yes", true } }, "(not $a)")
value("held", "Is it held down?", "Yes while the button is down.", "yes", { { "button", "button", "choice", "a", BUTTONS } }, 'k.held("$button")')
value("heldkey", "Is the key down?", "Any key, by name: q, one, tab, leftShift.", "yes", { { "key", "key", "key", "q" } }, "k.keyHeld($key)")
value("random", "Random number", "A whole number. New each time it is used.", "num", { { "a", "from", "num", 1 }, { "b", "to", "num", 6 } }, "random($a, $b)", { "random" })
value("join", "Join text", "Puts two texts, or a text and a number, together.", "text", { { "a", "", "text", "SCORE " }, { "b", "", "text", "" } }, "($a .. $b)")
value("round", "Round and more", "Changes a number.", "num",
  { { "op", "do", "choice", "round", { "round", "round down", "without -", "square root", "sine", "cosine" } }, { "a", "", "num", 0 } },
  function(n)
    return ({ round = "math.floor($a + 0.5)", ["round down"] = "math.floor($a)", ["without -"] = "math.abs($a)",
      ["square root"] = "math.sqrt($a)", sine = "math.sin(math.rad($a))", cosine = "math.cos(math.rad($a))" })[n.set.op]
  end)
value("pick", "Pick", "The first one for yes, the second one for no.", "any",
  { { "test", "is it so?", "yes", true }, { "a", "yes", "any", 1 }, { "b", "no", "any", 0 } }, "pick($test, $a, $b)", { "pick" })
value("seconds", "Seconds played", "How long the game has been on.", "num", {}, "math.floor(k.frame / 20)")

---------------------------------------------------------------- variables

group = nodes.groups[6]
node("set", "Set", "Remembers something under a name.", { ins = { { "name", "name", "var", "score" }, { "value", "to", "any", 0 } }, run = "var[$name] = $value" })
node("change", "Change", "Adds to a variable. Use - to take away.", { ins = { { "name", "name", "var", "score" }, { "by", "by", "num", 1 } }, run = "var[$name] = var[$name] + $by" })
node("get", "Get", "What the variable is now. They all start at 0.", { ins = { { "name", "name", "var", "score" } }, outs = { { "value", "", "any" } }, value = "var[$name]" })
node("save", "Save", "Keeps it on the cartridge, for next time.", { ins = { { "name", "name", "var", "best" }, { "value", "as", "any", 0 } }, use = { "save" }, run = "save($name, $value)" })
node("saved", "Get saved", "What was saved, or 0.", { ins = { { "name", "name", "var", "best" } }, outs = { { "value", "", "any" } }, use = { "save" }, value = "(saved[$name] or 0)" })

---------------------------------------------------------------- sound

group = nodes.groups[7]
-- Item numbers start at 1. -1 is the last item, -2 the one before it.
local LIST = { "list", "list", "list", "items" }
local function list() return { table.unpack(LIST) } end
local NUMBER = { "number", "number", "num", 1 }
local function number() return { table.unpack(NUMBER) } end
node("makelist", "Make a list", "Starts a list with nothing on it.", { ins = { list() }, use = { "lists" }, run = "lists[$list] = {}" })
node("additem", "Add to list", "Puts it on the end of a list, or the start.", {
  ins = { list(), { "value", "add", "any", 1 }, { "where", "at the", "choice", "end", { "end", "start" } } },
  use = { "lists" }, run = 'addItem($list, $value, "$where")' })
node("setitem", "Change item on list", "Puts something else in an item's place.",
  { ins = { list(), number(), { "value", "to", "any", 1 } }, use = { "lists" }, run = "setItem($list, $number, $value)" })
node("removeitem", "Remove item from list", "Takes it out. The ones after it move up.",
  { ins = { list(), number() }, use = { "lists" }, run = "removeItem($list, $number)" })
node("eachitem", "For each item on list", "Runs each for every item, from the first.", {
  ins = { list() }, outs = { { "each", "each", "flow" }, { "item", "item", "any" }, { "number", "number", "num" } }, use = { "lists" },
  run = function(c, n)
    c.put("for number, item in ipairs { table.unpack(listOf($list)) } do")
    c.inside("each", "@item, @number = item, number")
    c.put("end")
  end,
})
node("item", "Item on list", "What is in that place, or 0 if nothing is.",
  { ins = { list(), number() }, outs = { { "value", "", "any" } }, use = { "lists" }, value = "itemOf($list, $number)" })
node("length", "Length of list", "How many items are on the list.", { ins = { list() }, outs = { { "value", "", "num" } }, use = { "lists" }, value = "#listOf($list)" })
node("finditem", "Find on list", "Where it first is on the list, or 0.",
  { ins = { list(), { "value", "find", "any", 1 } }, outs = { { "value", "", "num" } }, use = { "lists" }, value = "findItem($list, $value)" })

group = nodes.groups[8]
node("effect", "Play a sound", "Plays a ready-made sound. Needs a speaker.", {
  ins = { { "sound", "sound", "choice", "coin", { "coin", "jump", "hurt", "shoot", "boom", "win", "lose" } } },
  run = function(c, n) c.put("k.play(" .. (EFFECTS[n.set.sound] or EFFECTS.coin) .. ")") end,
})
node("note", "Play a note", "Pitch goes from 0, low, to 24, high.", {
  ins = { { "sound", "sound", "choice", "bit", { "bit", "harp", "bell", "pling", "flute", "guitar", "bass", "chime", "xylophone", "banjo", "didgeridoo", "basedrum", "snare", "hat" } },
    { "pitch", "pitch", "num", 12 } },
  run = 'k.play({ { 0, "$sound", math.max(0, math.min(24, $pitch)), 1 } })',
})

---------------------------------------------------------------- other

group = nodes.groups[9]
node("remark", "Note", "Only for you to read. It does nothing.", { ins = { { "text", "", "text", "write here" } }, remark = true })
nodes.by.remark.ins.text.pin = false
node("lua", "Lua", "Runs a line of Lua. Variables are in var.", { ins = { { "code", "", "text", "var.score = 0" } }, run = function(c, n) c.put((n.set.code:gsub("[$@]", "%%%0"))) end, lua = "%s" })
nodes.by.lua.ins.code.pin = false
node("luavalue", "Lua value", "The answer to some Lua, such as var.score * 2.", {
  ins = { { "code", "", "text", "1 + 1" } }, outs = { { "value", "", "any" } }, value = function(n) return "(" .. n.set.code:gsub("[$@]", "%%%0") .. ")" end, lua = "return (%s)" })
nodes.by.luavalue.ins.code.pin = false


---------------------------------------------------------------- 3D, on a GPU screen

group = nodes.groups[10]
local function num(key, label, first) return { key, label, "num", first } end
node("make3d", "Make a 3D thing", "Puts a new thing in the game, made from a model.", {
  ins = { { "kind", "kind", "kind", "player" }, { "model", "model", "model", "" }, num("x", "x", 0), num("y", "y", 0), num("z", "z", 5) },
  outs = { { "thing", "thing", "thing" } }, use = { "things", "three" }, run = "@thing = make($kind, nil, $x, $y, $z, $model)",
})
node("draw3d", "Draw all 3D things", "Draws every thing that has a model.", { use = { "three" }, run = "drawThings3()", draws = true })
node("camera3d", "3D camera", "Where you see from. Turn: right. Tilt: up.", {
  ins = { num("x", "x", 0), num("y", "y", 0), num("z", "z", 0), num("turn", "turn", 0), num("tilt", "tilt", 0) }, use = { "three" },
  run = "three.x, three.y, three.z, three.turn, three.tilt = $x, $y, $z, $turn, $tilt",
})
node("box3d", "Draw a 3D box", "A solid box, from its left, top and near corner.", {
  ins = { num("x", "x", 0), num("y", "y", 0), num("z", "z", 5), num("w", "width", 1), num("h", "height", 1), num("d", "depth", 1),
    { "colour", "colour", "colour", 5 }, num("turn", "turn", 0) },
  use = { "three" }, run = "box3($x, $y, $z, $w, $h, $d, $colour, $turn)", draws = true,
})
node("tri3d", "Draw a triangle", "Three corners, in 3D.", {
  ins = { num("x1", "x1", 0), num("y1", "y1", 0), num("z1", "z1", 5), num("x2", "x2", 1), num("y2", "y2", 0), num("z2", "z2", 5),
    num("x3", "x3", 0), num("y3", "y3", 1), num("z3", "z3", 5), { "colour", "colour", "colour", 5 } },
  use = { "three" }, run = "triangle3($x1, $y1, $z1, $x2, $y2, $z2, $x3, $y3, $z3, $colour)", draws = true,
})
return nodes
