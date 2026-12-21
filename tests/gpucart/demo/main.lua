local view, picture, angle
local FACES = { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }
local COLOURS = { 0xFF3030, 0xFF9030, 0xFFFFFF, 0xFFFF30, 0x30C030, 0x3060FF }

local function cube(v)
  v.glBegin()
  for i, n in ipairs(FACES) do
    v.glColor(COLOURS[i])
    local a, b = { n[2], n[3], n[1] }, { n[3], n[1], n[2] }
    local function corner(s, t)
      v.glVertex(n[1] + a[1] * s + b[1] * t, n[2] + a[2] * s + b[2] * t, n[3] + a[3] * s + b[3] * t)
    end
    -- Counter-clockwise seen from outside; faces seen from behind are not drawn.
    local d = n[1] + n[2] + n[3]
    corner(-d, -1) corner(d, 1) corner(d, -1)
    corner(-d, -1) corner(-d, 1) corner(d, 1)
  end
  v.glEnd()
end

return {
  init = function()
    angle = 0
    if not k.gpu then return end
    if fs or peripheral or k.gpu.drawBuffer then error("sandbox leak") end
    assert(k.gpu.w == 316 and k.gpu.h == 228)
    assert(not pcall(k.gpu.loadImage, "../kova/main.lua") and not pcall(k.gpu.loadImage, "main.lua"))
    picture = k.gpu.loadImage("picture.png")
    assert(picture.w == 12 and picture.h == 12)
    view = k.gpu.view(120, 40, 180, 140)
    view.glFrustum(70, 0.1, 100)
  end,
  update = function() angle = angle + 3 end,
  draw = function(g)
    g.clear(-1)
    if not k.gpu then return g.text("No GPU here", 2, 2, 0) end
    k.gpu.clear(0x123456)
    view.clear()
    view.glDirLight(0, 0, -1)
    view.glTranslate(0, 0, 4)
    view.glRotate(angle, 1, 1, 0)
    cube(view)
    view.render()
    k.gpu.rect(-5, 60, 40, 20, 0x00FF00)
    k.gpu.rect(400, 60, 40, 20, 0x00FF00)
    k.gpu.line(-50, 100, 1e6, 130, 0xFFFF00)
    k.gpu.text("Real pixels!", 8, 140, 0xFFFFFF)
    k.gpu.text("Big", 8, 160, 0xFF6FAE, 3)
    k.gpu.text("off the edge of the screen", 250, 200, 0xFFFFFF)
    k.gpu.image(picture, 10, 10)
    k.gpu.image(picture, -6, 220)
    g.textCentre("Overlay text", 1, 4)
    g.print("SCORE", 60, 100, 5, 2)
  end,
}
