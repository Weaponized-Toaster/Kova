if fs or os or peripheral or require then error("sandbox leak") end
local n = 0
return { update = function() n = n + 1 if n > 10 then local x = nil; x.y = 1 end end, draw = function(g) g.clear(3) end }
