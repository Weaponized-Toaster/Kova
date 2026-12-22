-- 3D for KovaLink games, on a GPU screen. This is Lua source that compile.lua puts into games that use it, and that the
-- model maker runs for its preview. It needs k, g, things and models from the game.
--
-- Places: x goes right, y goes down and z goes away from you, like Kova's 2D. A thing's x, y and z are its left, top
-- and near corner. Kova works out where every face is on the screen and the GPU fills them as flat shapes, furthest
-- first. The GPU would also light them, but its light leaves faces dark that point away, so Kova lights them itself.
return [[
local RGB = { [0] = 0xF4F4FA, 0xFF8A3D, 0xC04CF0, 0x6EC6FF, 0xFFD34E, 0x7CE38B, 0xFF6FAE, 0x3A3F5C,
  0x9AA3C7, 0x36E0D0, 0x8B5CF6, 0x232849, 0x8A5A3C, 0x2F9E62, 0xF0506E, 0x0E1022 }
local three = { x = 0, y = 0, z = 0, turn = 0, tilt = 0, sky = RGB[15] }
local view3, faces3, cs3, sn3, ct3, st3
local NEAR3, FOCUS3, TILE3 = 0.1, 1.4, 4 -- FOCUS3: about 70 degrees across. Faces are cut into tiles this big.
local SUN = { 0.33, -0.85, -0.41 } -- where the light comes from: above, a little left and in front
if k.gpu then -- in 3D, Fill the screen colours the sky, and 2D drawing goes on top
  local clear2d = g.clear
  g.clear = function(c)
    three.sky = RGB[c] or RGB[15]
    clear2d(-1)
  end
end

local function begin3d()
  if not k.gpu then error("This game needs a GPU screen.", 0) end
  if not view3 then
    view3 = k.gpu.view(0, 0, k.gpu.w, k.gpu.h)
    view3.glFrustum(90, 0.1, 100)
  end
  faces3 = {}
  local a, b = math.rad(three.turn), math.rad(three.tilt)
  cs3, sn3, ct3, st3 = math.cos(a), math.sin(a), math.cos(b), math.sin(b)
end

local function shade(rgb, light)
  local r, gr, b = math.floor(rgb / 65536) % 256, math.floor(rgb / 256) % 256, rgb % 256
  return math.floor(r * light) * 65536 + math.floor(gr * light) * 256 + math.floor(b * light)
end

-- p: the corners of a flat face in the world, x, y, z one after another, going round.
local function face3(p, rgb, light)
  local q, n = {}, #p / 3
  for i = 1, #p, 3 do -- as the camera sees it
    local x, y, z = p[i] - three.x, p[i + 1] - three.y, p[i + 2] - three.z
    x, z = x * cs3 - z * sn3, x * sn3 + z * cs3
    y, z = y * ct3 + z * st3, z * ct3 - y * st3
    q[i], q[i + 1], q[i + 2] = x, y, z
  end
  local out, depth = {}, 0 -- without what is behind the camera
  for i = 1, n do
    local a, b = i * 3 - 2, i % n * 3 + 1
    local az, bz = q[a + 2], q[b + 2]
    if az >= NEAR3 then
      out[#out + 1], out[#out + 2], out[#out + 3] = q[a], q[a + 1], az
      depth = depth + az
    end
    if (az >= NEAR3) ~= (bz >= NEAR3) then
      local t = (NEAR3 - az) / (bz - az)
      out[#out + 1], out[#out + 2], out[#out + 3] = q[a] + (q[b] - q[a]) * t, q[a + 1] + (q[b + 1] - q[a + 1]) * t, NEAR3
      depth = depth + NEAR3
    end
  end
  if #out < 9 then return end
  faces3[#faces3 + 1] = { out, shade(rgb, light), depth / (#out / 3) }
end

-- Faces of a solid, each { ox, oy, oz, ux, uy, uz, vx, vy, vz, nx, ny, nz, rgb }: a corner, two edges, and which way
-- it faces. They are in the solid's own units, from 0 to w, h and d. s: how big one unit is.
-- x, y, z: the left, top, near corner in the world. turn: degrees to the right, around its middle.
local function solid3(faces, w, h, d, s, x, y, z, turn)
  local hw, hh, hd = w * s / 2, h * s / 2, d * s / 2
  local mx, my, mz = x + hw, y + hh, z + hd
  local a = math.rad(turn or 0)
  local c, sn = math.cos(a), math.sin(a)
  local function at(px, py, pz) -- a point of the solid, in the world
    px, py, pz = px * s - hw, py * s - hh, pz * s - hd
    return mx + px * c + pz * sn, my + py, mz - px * sn + pz * c
  end
  for _, f in ipairs(faces) do
    local nx, ny, nz = f[10] * c + f[12] * sn, f[11], -f[10] * sn + f[12] * c
    local ox, oy, oz = at(f[1], f[2], f[3])
    local ex, ey, ez = at(f[1] + f[4] + f[7], f[2] + f[5] + f[8], f[3] + f[6] + f[9])
    -- Only faces that point towards the camera can be seen.
    if nx * ((ox + ex) / 2 - three.x) + ny * ((oy + ey) / 2 - three.y) + nz * ((oz + ez) / 2 - three.z) < 0 then
      local light = 0.5 + 0.5 * math.max(0, nx * SUN[1] + ny * SUN[2] + nz * SUN[3])
      local lu = math.sqrt(f[4] ^ 2 + f[5] ^ 2 + f[6] ^ 2) * s
      local lv = math.sqrt(f[7] ^ 2 + f[8] ^ 2 + f[9] ^ 2) * s
      local nu, nv = math.max(1, math.ceil(lu / TILE3 - 0.001)), math.max(1, math.ceil(lv / TILE3 - 0.001))
      for i = 0, nu - 1 do
        for j = 0, nv - 1 do
          local p = {}
          for _, corner in ipairs { { i, j }, { i + 1, j }, { i + 1, j + 1 }, { i, j + 1 } } do
            local u, v = corner[1] / nu, corner[2] / nv
            local px, py, pz = at(f[1] + f[4] * u + f[7] * v, f[2] + f[5] * u + f[8] * v, f[3] + f[6] * u + f[9] * v)
            p[#p + 1], p[#p + 2], p[#p + 3] = px, py, pz
          end
          face3(p, f[13], light)
        end
      end
    end
  end
end

-- The six faces of a box from 0 to 1.
local function boxFaces(rgb)
  return {
    { 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0, rgb }, { 0, 1, 0, 1, 0, 0, 0, 0, 1, 0, 1, 0, rgb },
    { 0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0, rgb }, { 1, 0, 0, 0, 0, 1, 0, 1, 0, 1, 0, 0, rgb },
    { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, -1, rgb }, { 0, 0, 1, 1, 0, 0, 0, 1, 0, 0, 0, 1, rgb },
  }
end
local function box3(x, y, z, w, h, d, colour, turn)
  if w <= 0 or h <= 0 or d <= 0 then return end
  local faces = boxFaces(RGB[colour] or RGB[0])
  for _, f in ipairs(faces) do
    f[1], f[4], f[7] = f[1] * w, f[4] * w, f[7] * w
    f[2], f[5], f[8] = f[2] * h, f[5] * h, f[8] * h
    f[3], f[6], f[9] = f[3] * d, f[6] * d, f[9] * d
  end
  solid3(faces, w, h, d, 1, x, y, z, turn)
end

local function triangle3(x1, y1, z1, x2, y2, z2, x3, y3, z3, colour)
  local ax, ay, az, bx, by, bz = x2 - x1, y2 - y1, z2 - z1, x3 - x1, y3 - y1, z3 - z1
  local nx, ny, nz = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
  local length = math.sqrt(nx * nx + ny * ny + nz * nz)
  if length == 0 then return end
  local light = 0.5 + 0.5 * math.abs(nx * SUN[1] + ny * SUN[2] + nz * SUN[3]) / length -- both sides can be seen
  face3({ x1, y1, z1, x2, y2, z2, x3, y3, z3 }, RGB[colour] or RGB[0], light)
end

-- A model's faces, made once. Neighbouring faces of one colour are joined, up to a tile long.
local function meshOf(m)
  if m.faces then return m.faces end
  local w, h, d = m.w, m.h, m.d
  local function at(x, y, z) -- the colour of a block, from 0; layer 1 is at the bottom, row 1 at the back
    if x < 0 or y < 0 or z < 0 or x >= w or y >= h or z >= d then return nil end
    local row = m[h - y][d - z]
    return tonumber(row:sub(x + 1, x + 1), 16)
  end
  local faces = {}
  -- which way, the neighbour to look at, a corner, the two edges, and the edge the joining goes along
  local SIDES = {
    { 0, -1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, "x" }, { 0, 1, 0, 0, 1, 0, 1, 0, 0, 0, 0, 1, "x" },
    { 0, 0, -1, 0, 0, 0, 1, 0, 0, 0, 1, 0, "x" }, { 0, 0, 1, 0, 0, 1, 1, 0, 0, 0, 1, 0, "x" },
    { -1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, "z" }, { 1, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 0, "z" },
  }
  for _, s in ipairs(SIDES) do
    local function open(x, y, z)
      local c = at(x, y, z)
      return c and not at(x + s[1], y + s[2], z + s[3]) and c or nil
    end
    for y = 0, h - 1 do
      for a = 0, (s[13] == "x" and d or w) - 1 do
        local b = 0
        local long = s[13] == "x" and w or d
        while b < long do
          local x, z = s[13] == "x" and b or a, s[13] == "x" and a or b
          local c = open(x, y, z)
          if c then
            local n = 1
            while n < TILE3 and b + n < long and open(s[13] == "x" and b + n or a, y, s[13] == "x" and a or b + n) == c do n = n + 1 end
            faces[#faces + 1] = { x + s[4], y + s[5], z + s[6], s[7] * n, s[8] * n, s[9] * n, s[10], s[11], s[12],
              s[1], s[2], s[3], RGB[c] }
            b = b + n
          else
            b = b + 1
          end
        end
      end
    end
  end
  m.faces = faces
  return faces
end
local function model3(m, x, y, z, size, turn) solid3(meshOf(m), m.w, m.h, m.d, size or 1, x, y, z, turn) end

local function drawThings3()
  for _, thing in ipairs(things) do
    local m = thing.model and models[thing.model]
    if m then model3(m, thing.x, thing.y, thing.z or 0, thing.size, thing.turn) end
  end
end

-- Fills the faces, furthest first, as flat cards facing the camera, each a little nearer than the last. Then the
-- GPU's light shines straight at every one of them, and the colour comes out as asked.
local function finish3d()
  local v, W, H = view3, k.gpu.w, k.gpu.h
  table.sort(faces3, function(a, b) return a[3] > b[3] end)
  v.clear()
  v.glDirLight(0, 0, -1)
  v.glBegin()
  local cz, step = 95, math.min(0.05, 80 / (#faces3 + 1))
  local function card(p, rgb) -- p: x, y one after another, as the GPU places them at distance cz
    -- A little bigger, so that the sky doesn't show through the seams between faces.
    local cx, cy, n = 0, 0, #p / 2
    for i = 1, #p, 2 do cx, cy = cx + p[i], cy + p[i + 1] end
    cx, cy = cx / n, cy / n
    local grow = 0.7 * 2 * cz / H -- most of a pixel
    for i = 1, #p, 2 do
      local dx, dy = p[i] - cx, p[i + 1] - cy
      local length = math.sqrt(dx * dx + dy * dy)
      if length > 0 then p[i], p[i + 1] = p[i] + dx / length * grow, p[i + 1] + dy / length * grow end
    end
    local area = 0
    for i = 1, #p, 2 do
      local x2, y2 = p[i + 2] or p[1], p[i + 3] or p[2]
      area = area + p[i] * y2 - x2 * p[i + 1]
    end
    v.glColor(rgb)
    for i = 3, #p - 3, 2 do
      v.glVertex(p[1], p[2], cz)
      if area > 0 then
        v.glVertex(p[i + 2], p[i + 3], cz)
        v.glVertex(p[i], p[i + 1], cz)
      else
        v.glVertex(p[i], p[i + 1], cz)
        v.glVertex(p[i + 2], p[i + 3], cz)
      end
    end
  end
  local sx, sy = cz * W / H, cz
  card({ -sx, -sy, sx, -sy, sx, sy, -sx, sy }, three.sky)
  for _, f in ipairs(faces3) do
    cz = cz - step
    local p, q = f[1], {}
    for i = 1, #p, 3 do
      local scale = FOCUS3 * cz * W / H / p[i + 2]
      q[#q + 1], q[#q + 2] = p[i] * scale, p[i + 1] * scale
    end
    card(q, f[2])
  end
  v.glEnd()
  v.render()
end
]]
