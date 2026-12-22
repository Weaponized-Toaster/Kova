-- A .link file: nodes, the wires between them, pictures and 3D models. Has the same text(), changed and version as the text editor.
-- node: { id, type, x, y, set = {in -> value}, from = {in -> {node id, out}}, to = {out -> node id}, into = {out -> in} }
-- White wires are kept in `to`, because each goes to one step. Coloured ones are in `from`, because each pin takes one value.
-- `into` is only for white wires that don't go to the arrow in the title.
local verify = require "verify"
local nodes = require "dev.link.nodes"

local Doc = {}
Doc.__index = Doc
local UNDOS = 100

local function quote(str)
  return '"' .. str:gsub('[%c"\\\127-\255]', function(c) return c == '"' and '\\"' or c == "\\" and "\\\\" or ("\\%03d"):format(c:byte()) end) .. '"'
end
local function literal(v)
  if type(v) == "number" then return ("%.14g"):format(v) end
  return type(v) == "string" and quote(v) or tostring(v)
end
local doc = { quote = quote, literal = literal }

local function sorted(t)
  local names = {}
  for name in pairs(t) do names[#names + 1] = name end
  table.sort(names)
  return names
end
doc.sorted = sorted

function Doc:text()
  local out = { "{", "  kovalink = 1,", "  pictures = {" }
  for _, name in ipairs(sorted(self.pictures)) do
    out[#out + 1] = "    [" .. quote(name) .. "] = {"
    for _, row in ipairs(self.pictures[name]) do out[#out + 1] = "      " .. quote(row) .. "," end
    out[#out + 1] = "    },"
  end
  out[#out + 1] = "  },"
  if next(self.models) then -- a model is its layers from the bottom up, each with its rows from the back
    out[#out + 1] = "  models = {"
    for _, name in ipairs(sorted(self.models)) do
      out[#out + 1] = "    [" .. quote(name) .. "] = {"
      for _, layer in ipairs(self.models[name]) do
        local rows = {}
        for i, row in ipairs(layer) do rows[i] = quote(row) end
        out[#out + 1] = "      { " .. table.concat(rows, ", ") .. " },"
      end
      out[#out + 1] = "    },"
    end
    out[#out + 1] = "  },"
  end
  out[#out + 1] = "  nodes = {"
  for _, n in ipairs(self.nodes) do
    local parts = { ("id = %d, type = %s, x = %d, y = %d"):format(n.id, quote(n.type), n.x, n.y) }
    local function add(name, t, write)
      if not next(t) then return end
      local list = {}
      for _, key in ipairs(sorted(t)) do list[#list + 1] = "[" .. quote(key) .. "] = " .. write(t[key]) end
      parts[#parts + 1] = name .. " = { " .. table.concat(list, ", ") .. " }"
    end
    add("set", n.set, literal)
    add("from", n.from, function(w) return ("{ %d, %s }"):format(w[1], quote(w[2])) end)
    add("to", n.to, tostring)
    local into = {}
    for key, pin in pairs(n.into) do if n.to[key] then into[key] = pin end end
    add("into", into, quote)
    out[#out + 1] = "    { " .. table.concat(parts, ", ") .. " },"
  end
  out[#out + 1] = "  },\n}\n"
  return table.concat(out, "\n")
end

local GOOD = { num = "number", colour = "number", yes = "boolean", any = true }
local function goodValue(pin, v)
  local want = GOOD[pin.type] or "string"
  if want == true then return type(v) == "number" or type(v) == "string" or type(v) == "boolean" end
  if type(v) ~= want or v ~= v then return false end
  if pin.type == "colour" then return v >= 0 and v <= 15 and v % 1 == 0 end
  if pin.choices then
    for _, c in ipairs(pin.choices) do if c == v then return true end end
    return false
  end
  return true
end

-- Fills self from the text of a file. Whatever doesn't fit together is left out. Returns what is wrong with it, or nil.
function Doc:read(source)
  local data = verify.isData(source) and textutils.unserialise(source)
  if type(data) ~= "table" or not data.kovalink then return "This is not a KovaLink file." end
  if data.kovalink ~= 1 then return "This was made with a newer Kova. Update yours to open it." end
  local list, by, pictures, last = {}, {}, {}, 0
  for name, rows in pairs(type(data.pictures) == "table" and data.pictures or {}) do
    if type(name) == "string" and type(rows) == "table" and type(rows[1]) == "string" then
      local clean, w = {}, math.max(1, math.min(16, #rows[1]))
      for y = 1, math.min(16, #rows) do clean[y] = (tostring(rows[y]):gsub("[^0-9a-f]", ".") .. ("."):rep(w)):sub(1, w) end
      pictures[name] = clean
    end
  end
  local models = {}
  for name, layers in pairs(type(data.models) == "table" and data.models or {}) do
    local first = type(layers) == "table" and type(layers[1]) == "table" and layers[1]
    if type(name) == "string" and first and type(first[1]) == "string" then
      local w, d, clean = math.max(1, math.min(16, #first[1])), math.max(1, math.min(16, #first)), {}
      for y = 1, math.min(16, #layers) do
        local layer = type(layers[y]) == "table" and layers[y] or {}
        clean[y] = {}
        for z = 1, d do clean[y][z] = (tostring(layer[z] or ""):gsub("[^0-9a-f]", ".") .. ("."):rep(w)):sub(1, w) end
      end
      models[name] = clean
    end
  end
  for _, n in ipairs(type(data.nodes) == "table" and data.nodes or {}) do
    local def = type(n) == "table" and nodes.by[n.type]
    if not def then return "It has a node this Kova doesn't know. Update Kova to open it." end
    if type(n.id) ~= "number" or by[n.id] then return "Its nodes are mixed up." end
    local new = { id = n.id, type = n.type, x = tonumber(n.x) or 0, y = tonumber(n.y) or 0, set = {}, from = {}, to = {}, into = {} }
    for _, pin in ipairs(def.ins) do
      local v = type(n.set) == "table" and n.set[pin.key]
      if goodValue(pin, v) then new.set[pin.key] = v else new.set[pin.key] = pin.first end
    end
    list[#list + 1], by[n.id], last = new, new, math.max(last, n.id)
  end
  for _, n in ipairs(data.nodes or {}) do
    local new = by[n.id]
    local function out(id, key) return by[id] and nodes.by[by[id].type].outs[key] end
    for key, w in pairs(type(n.from) == "table" and n.from or {}) do
      local pin, source = nodes.by[n.type].ins[key], type(w) == "table" and out(w[1], w[2])
      if pin and pin.pin and pin.type ~= "flow" and source and nodes.fits(source.type, pin.type) then new.from[key] = { w[1], w[2] } end
    end
    for key, id in pairs(type(n.to) == "table" and n.to or {}) do
      local pin = nodes.by[n.type].outs[key]
      if pin and pin.type == "flow" and by[id] and nodes.by[by[id].type].step then
        local into = type(n.into) == "table" and n.into[key]
        local arrow = into and nodes.by[by[id].type].ins[into]
        if not into or arrow and arrow.type == "flow" then new.to[key], new.into[key] = id, into or nil end
      end
    end
  end
  self.nodes, self.by, self.pictures, self.models, self.last = list, by, pictures, models, last
end

-- Returns a document, or nil and what is wrong.
function doc.open(source)
  local self = setmetatable({ undos = {}, redos = {}, changed = false, version = 0, isLink = true }, Doc)
  local bad = self:read(source)
  if bad then return nil, bad end
  return self
end

---------------------------------------------------------------- changes

-- Call this before every change, so that it can be undone.
function Doc:mark()
  self.undos[#self.undos + 1] = self:text()
  if #self.undos > UNDOS then table.remove(self.undos, 1) end
  self.redos = {}
  self.changed, self.version = true, self.version + 1
end

local function back(self, from, to)
  if #from == 0 then return end
  to[#to + 1] = self:text()
  self:read(table.remove(from))
  self.changed, self.version = true, self.version + 1
end
function Doc:undo() back(self, self.undos, self.redos) end
function Doc:redo() back(self, self.redos, self.undos) end

function Doc:add(type, x, y)
  self.last = self.last + 1
  local n = { id = self.last, type = type, x = x, y = y, set = {}, from = {}, to = {}, into = {} }
  for _, pin in ipairs(nodes.by[type].ins) do n.set[pin.key] = pin.first end
  self.nodes[#self.nodes + 1], self.by[n.id] = n, n
  return n
end

-- ids: {[id] = true}
function Doc:remove(ids)
  for i = #self.nodes, 1, -1 do
    local n = self.nodes[i]
    if ids[n.id] then
      table.remove(self.nodes, i)
      self.by[n.id] = nil
    else
      for key, w in pairs(n.from) do if ids[w[1]] then n.from[key] = nil end end
      for key, id in pairs(n.to) do if ids[id] then n.to[key] = nil end end
    end
  end
end

-- Copies nodes as they are now, with the wires between them. Doc:put adds such a copy and returns the new ids.
function Doc:copy(ids)
  local list = {}
  for _, n in ipairs(self.nodes) do
    if ids[n.id] then
      local c = { id = n.id, type = n.type, x = n.x, y = n.y, set = {}, from = {}, to = {}, into = {} }
      for k, v in pairs(n.set) do c.set[k] = v end
      for k, w in pairs(n.from) do if ids[w[1]] then c.from[k] = { w[1], w[2] } end end
      for k, id in pairs(n.to) do if ids[id] then c.to[k], c.into[k] = id, n.into[k] end end
      list[#list + 1] = c
    end
  end
  return list
end
function Doc:put(list, dx, dy)
  local new, ids = {}, {}
  for _, c in ipairs(list) do new[c.id] = self:add(c.type, c.x + dx, c.y + dy) end
  for _, c in ipairs(list) do
    local n = new[c.id]
    ids[n.id] = true
    for k, v in pairs(c.set) do n.set[k] = v end
    for k, w in pairs(c.from) do n.from[k] = { new[w[1]].id, w[2] } end
    for k, id in pairs(c.to) do n.to[k], n.into[k] = new[id].id, c.into[k] end
  end
  return ids
end

-- Would a wire from this out to that in be allowed?
function Doc:canConnect(from, out, to, key)
  if from == to then return false end
  local a, b = nodes.by[from.type].outs[out], nodes.by[to.type]
  if key == "flow" then return a.type == "flow" and b.step end
  return b.ins[key].pin and nodes.fits(a.type, b.ins[key].type)
end
function Doc:connect(from, out, to, key)
  if key == "flow" then from.to[out], from.into[out] = to.id, nil
  elseif nodes.by[to.type].ins[key].type == "flow" then from.to[out], from.into[out] = to.id, key else to.from[key] = { from.id, out } end
end

-- what: "pictures" or "models".
function Doc:pictureNames(what) return sorted(self[what]) end

-- Names already used for a type of blank, such as "var", to choose from.
function Doc:names(type)
  local found = {}
  for _, n in ipairs(self.nodes) do
    for _, pin in ipairs(nodes.by[n.type].ins) do
      local v = n.set[pin.key]
      if v ~= "" and (pin.type == type or type == "kind" and pin.type == "thing" and not n.from[pin.key]) then found[v] = true end
    end
  end
  if type == "prop" then
    for _, name in ipairs { "x", "y", "size", "picture", "kind" } do found[name] = true end
    if next(self.models) then for _, name in ipairs { "z", "turn", "model" } do found[name] = true end end
  end
  return sorted(found)
end

return doc
