-- Tests for src/music/agincourt.lua: the creatures' arrangement of the
-- Agincourt Carol.
--   lua tests/unit/agincourt_test.lua   (from the repo root)

---@diagnostic disable-next-line: undefined-global -- desktop Lua
package.path = "tests/unit/?.lua;" .. package.path
---@diagnostic disable-next-line: undefined-global -- desktop Lua
local T = require("support")

T.load("music/song.lua")
T.load("music/agincourt.lua")

local function eighths(notes)
    local n = 0
    for i = 2, #notes, 2 do n = n + notes[i] end
    return n
end

-- every bar of the tune and the tenor is a full bar of 3/4, with a known
-- chord on each beat
T.eq(#Agincourt.BARS, 36, "36 bars: opening chorus, verse, refrain, chorus")
for i, bar in ipairs(Agincourt.BARS) do
    T.check(math.abs(eighths(bar[1]) - 6) < 1e-9, "tune bar " .. i .. " is 6 eighths")
    T.check(math.abs(eighths(bar[2]) - 6) < 1e-9, "tenor bar " .. i .. " is 6 eighths")
    for _, name in ipairs(bar[3]) do T.check(Agincourt.CHORDS[name] ~= nil, "bar " .. i .. ": chord " .. name) end
end
T.eq(Agincourt.LENGTH, 36 * Agincourt.BAR, "song length")
T.eq(Agincourt.BAR, 6 * Agincourt.EIGHTH, "3/4")

-- "De-o gra-ci-as": C C C D C C
local melody = Agincourt.melody()
local opening = {}
for i = 1, 6 do opening[i] = melody[i].note end
T.eq(table.concat(opening, " "), "60 60 60 62 60 60", "Deo gracias: C C C D C C")
-- the opening chorus closes on C with a B natural leading into it
local before
for _, n in ipairs(melody) do
    if n.step < 7 * Agincourt.BAR then before = n end
end
T.eq(before.note, 59, "...vic-to-ri-a: B natural")
local verseStart = 7 * Agincourt.BAR + 4 * Agincourt.EIGHTH   -- (on the pickup)
-- "Owre kynge went forth to Normandy": C Eb D C G Ab G F G
local verse = {}
for _, n in ipairs(melody) do
    if n.step >= verseStart and #verse < 9 then verse[#verse + 1] = n.note end
end
T.eq(table.concat(verse, " "), "60 63 62 60 67 68 67 65 67", "Owre kynge went forth to Normandy")
-- the triplet lands on whole steps
for _, n in ipairs(melody) do T.check(n.length % 1 == 0 and n.length > 0, "whole steps at " .. n.step) end
-- the last notes: the chorus ends on G, then the pickup C back to the top
T.eq(melody[#melody - 1].note, 67, "chorus ends on G")
T.eq(melody[#melody].note, 60, "then the pickup into the opening chorus")
T.eq(melody[#melody].step + melody[#melody].length, Agincourt.LENGTH, "right up to the loop")
-- the tenor ends the chorus on C under the tune's G
local tenor = Agincourt.tenor()
T.eq(tenor[#tenor - 1].note, 48, "tenor: C")

-- the band: the same eleven players
local parts = Agincourt.build()
T.eq(#parts, 11, "a part for each")
for i, part in ipairs(parts) do
    T.eq(part.instrument, Song.PARTS[i].instrument, "same instrument order: " .. part.instrument)
    T.check(#part.notes > 0, part.instrument .. " has notes")
    for _, n in ipairs(part.notes) do
        if n[1] < 0 or n[1] >= Agincourt.LENGTH or n[3] <= 0 or n[2] < 28 or n[2] > 108 or n[4] <= 0 or n[4] > 1
                or n[1] + n[3] > Agincourt.LENGTH or n[1] % 1 ~= 0 or n[3] % 1 ~= 0 then
            T.check(false, ("%s: bad note step %s note %s length %s vel %s"):format(part.instrument, n[1], n[2], n[3], n[4]))
            break
        end
    end
end
T.eq(#parts[11].notes, #melody, "recorder plays every note of the tune")
T.eq(parts[11].notes[1][2], 72, "an octave up")
T.eq(#parts[4].notes, #tenor, "hurdy-gurdy: the carol's tenor")
-- the shawm stays under the tune
local melodyAt = {}
for _, n in ipairs(melody) do melodyAt[n.step] = n.note end
for _, n in ipairs(parts[9].notes) do
    local m = melodyAt[n[1]]
    T.check(m and n[2] < m and m - n[2] <= 9, "harmony below the tune at step " .. n[1])
end

T.done()
