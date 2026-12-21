-- Note-based sound. Does nothing if there is no speaker.
-- A tune is a list of {frame, instrument, pitch 0-24, volume 0-3}, in frame order (20 per second).
local sound = {}
local speaker
local voices, music = {}, nil
sound.enabled = true

function sound.rescan() speaker = peripheral.find("speaker") end
function sound.hasSpeaker() return speaker ~= nil end

function sound.play(tune) voices[#voices + 1] = { tune = tune, i = 1, frame = 0 } end
-- Loops every `length` frames. Call with no arguments to stop.
function sound.music(tune, length)
  music = tune and { tune = tune, i = 1, frame = 0, length = length } or nil
end
function sound.stopAll() voices, music = {}, nil end

local function advance(v)
  while v.tune[v.i] and v.tune[v.i][1] <= v.frame do
    local n = v.tune[v.i]
    if speaker and sound.enabled then pcall(speaker.playNote, n[2], n[4] or 1, n[3]) end
    v.i = v.i + 1
  end
  v.frame = v.frame + 1
end

function sound.tick()
  for i = #voices, 1, -1 do
    advance(voices[i])
    if not voices[i].tune[voices[i].i] then table.remove(voices, i) end
  end
  if music then
    if music.frame >= music.length then music.i, music.frame = 1, 0 end
    advance(music)
  end
end

return sound
