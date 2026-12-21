local text, last = "", ""
return {
  pauseKey = "tab",
  update = function()
    text = text .. k.typed()
    for _, name in ipairs(k.keys()) do last = last .. name .. " " end
    if k.keyPressed("return") then last = last .. "(return is enter) " end
  end,
  draw = function(g)
    g.clear(15)
    g.text("typed [" .. text .. "]", 1, 1, 0)
    g.text("pressed [" .. last .. "]", 1, 3, 0)
    g.text("shift " .. (k.keyHeld("leftShift") and "down" or "up"), 1, 5, 0)
    g.text("button up " .. (k.held("up") and "down" or "off"), 1, 7, 0)
    g.text("ok is " .. k.label("a"), 1, 9, 0)
  end,
}
