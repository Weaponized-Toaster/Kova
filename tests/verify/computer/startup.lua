package.path = "/kova/?.lua;" .. package.path
local verify = require "verify"
local function read(path) local f = fs.open(path, "rb") local s = f.readAll() f.close() return s end
local ok, err = pcall(function()
  local out = {}
  for name, code, want in read("/cases.txt"):gsub("\r", ""):gmatch("### ([^\n]+)\n(.-)\n=== (%d+)") do
    local found = verify.check({ [name] = code })
    out[#out + 1] = table.concat(found, "\n")
    assert(#found == tonumber(want), name .. ": " .. #found .. " " .. table.concat(found, " | "))
  end
  assert(#out == 13, #out)
  for _, game in ipairs(fs.list("/kova/carts")) do
    local files = {}
    for _, name in ipairs(fs.list("/kova/carts/" .. game)) do files[name] = read("/kova/carts/" .. game .. "/" .. name) end
    local found = verify.check(files)
    assert(#found == 0, table.concat(found, " | "))
    assert(verify.isData(files["kova.cart"]) and not verify.isData(files["main.lua"]))
  end
  assert(#verify.check({ ["startup.lua"] = "" }) == 1 and #verify.check({ x = "\27Lua\0" }) == 1 and #verify.check({ x = ("\\65"):rep(3) }) == 0)
  assert(#verify.check({ x = 'x = "' .. ("\\065"):rep(80) .. '"' }) == 1)
  assert(verify.isData(textutils.serialise({ 1, -2.5, 1e20, "a\nb(", { x = true } })))
  for _, bad in ipairs { "(function() while true do end end)()", '("x"):rep(9)', "{ f() }", "" } do assert(not verify.isData(bad), bad) end
  local f = fs.open("/found.txt", "w") f.write(table.concat(out, "\n")) f.close()
  local t = os.epoch("utc")
  for _ = 1, 10 do verify.check({ x = read("/kova/carts/tunnel/main.lua") }) end
  print("18 KB takes " .. (os.epoch("utc") - t) / 10 .. " ms")
end)
print(ok and "VERIFY PASS" or "VERIFY FAIL " .. tostring(err))
