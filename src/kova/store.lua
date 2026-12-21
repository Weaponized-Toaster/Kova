-- Downloads games from the website by their ID.
local verify = require "verify"
local store = {}
store.SITE = "weaponized-toaster.github.io/Kova"
local BASE = "https://raw.githubusercontent.com/Weaponized-Toaster/Kova/main/games/"
local MOST = 300000 -- bytes; a full floppy is about 170,000 when packed

local waiting -- { url, done }

local function decode(text)
  local values, out = {}, {}
  for i = 1, 64 do values[("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"):byte(i)] = i - 1 end
  for i = 1, #text, 4 do
    local a, b, c, d = text:byte(i, i + 3)
    a, b = values[a], values[b]
    if not a or not b then return nil end
    local last = c == 61 and 1 or d == 61 and 2 or 3 -- "=" fills up the end
    c, d = last > 1 and values[c] or 0, last > 2 and values[d] or 0
    local n = a * 262144 + b * 4096 + c * 64 + d
    out[#out + 1] = string.char(math.floor(n / 65536), math.floor(n / 256) % 256, n % 256):sub(1, last)
  end
  return table.concat(out)
end

-- Names come from the internet, so nothing may point outside the disk or run when the computer starts.
local function safeName(name)
  return type(name) == "string" and #name <= 80 and name:find("^[%w_-][%w_. /-]*$") and not name:find("..", 1, true)
    and not name:find("//", 1, true) and not name:lower():find("^ *startup")
end

local function read(text)
  local game = #text <= MOST and textutils.unserialiseJSON(text)
  if type(game) ~= "table" or type(game.files) ~= "table" then return nil end
  local files = {}
  for name, data in pairs(game.files) do
    files[name] = safeName(name) and type(data) == "string" and decode(data) or nil
    if not files[name] then return nil end
  end
  if not files["kova.cart"] or not verify.isData(files["kova.cart"]) then return nil end
  return { title = tostring(game.title):sub(1, 19), author = tostring(game.author):sub(1, 40), files = files }
end

-- Calls done(game) or done(nil, problem) later. site: where to look instead of the usual place.
function store.fetch(id, site, done)
  if not http then return done(nil, "The internet is turned off in the CC: Tweaked settings, so games cannot be downloaded.") end
  local url = (site or BASE) .. id .. ".json"
  waiting = { url = url, id = id, done = done }
  local ok, sent = pcall(http.request, { url = url, binary = true, timeout = 15 })
  if not ok or sent == false then store.handle({ "http_failure", url, "not allowed" }) end
end

function store.cancel() waiting = nil end

function store.handle(ev)
  local name, url, response, failed = ev[1], ev[2], ev[3], ev[4]
  local body = name == "http_success" and response or failed
  local text = body and waiting and waiting.url == url and body.readAll()
  local missing = name == "http_failure" and failed and failed.getResponseCode() == 404
  if body then body.close() end
  if not waiting or waiting.url ~= url then return end
  local request = waiting
  waiting = nil
  if missing then return request.done(nil, "There is no game with the ID " .. request.id .. ". Check the number on the website.") end
  if name == "http_failure" then return request.done(nil, "Could not reach the website: " .. tostring(response)) end
  local game = read(text or "")
  if not game then return request.done(nil, "The download was damaged. Try again.") end
  request.done(game)
end

return store
