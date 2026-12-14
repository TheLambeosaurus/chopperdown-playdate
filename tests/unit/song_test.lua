-- Tests for the shared timing and eleven-part arrangement.
--   lua tests/unit/song_test.lua   (from the repo root)

---@diagnostic disable-next-line: undefined-global -- desktop Lua
package.path = "tests/unit/?.lua;" .. package.path
---@diagnostic disable-next-line: undefined-global -- desktop Lua
local T = require("support")

T.load("music/song.lua")

-- A synthetic timing fixture with a rest and a chord change.
local triad, dominant = {0,4,7}, {7,11,2}
local form = {{"one",triad,dominant},{"two",dominant,triad}}
local melody = Song.melodyOf(form, {
    one={64,24,false,24,67,48}, two={71,48,72,48}
})
T.eq(#melody,4,"skip rests")
T.eq(melody[2].step,48,"rest advances time")
T.eq(melody[3].step,Song.BAR,"second bar begins on time")
T.eq(melody[4].step+melody[4].length,2*Song.BAR,"last note ends the phrase")

-- the band: eleven players, eleven instruments, Bigfoot on pan flute first,
-- and the full melody comes last
T.eq(#Song.PARTS, 11, "eleven parts")
T.eq(Song.PARTS[1].creature, "bigfoot", "bigfoot first")
T.eq(Song.PARTS[1].instrument, "panflute", "on the pan flute")
T.eq(Song.PARTS[11].instrument, "recorder", "the whole tune comes in last")
local seen = {}
for _, p in ipairs(Song.PARTS) do
    T.check(not seen[p.instrument], "instrument used once: " .. p.instrument)
    T.check(not seen[p.creature], "creature used once: " .. p.creature)
    seen[p.instrument], seen[p.creature] = true, true
end

local parts = Song.arrange(melody,form)
T.eq(#parts, 11, "a part for each")
for i, part in ipairs(parts) do
    T.check(#part.notes > 0, part.instrument .. " has notes")
    for _, n in ipairs(part.notes) do
        if n[1] < 0 or n[1] >= #form * Song.BAR or n[3] <= 0 or n[2] < 28 or n[2] > 108 or n[4] <= 0 or n[4] > 1 then
            T.check(false, ("%s: bad note step %s note %s length %s vel %s"):format(part.instrument, n[1], n[2], n[3], n[4]))
            break
        end
    end
end
-- the recorder is the melody an octave up; the pan flute only hints at it
T.eq(#parts[11].notes, #melody, "recorder plays every melody note")
T.eq(parts[11].notes[1][2], 64 + 12, "an octave up")
T.check(#parts[1].notes <= #form, "pan flute: one note a bar at most")
-- the shawm's harmony stays under the melody and in the chord
local melodyAt = {}
for _, n in ipairs(melody) do melodyAt[n.step] = n.note end
for _, n in ipairs(parts[9].notes) do
    local m = melodyAt[n[1]]
    T.check(m and n[2] < m and m - n[2] <= 9, "harmony below the melody at step " .. n[1])
end

T.done()
