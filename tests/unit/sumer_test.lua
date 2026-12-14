-- Tests for src/music/sumer.lua: the creatures' arrangement of Sumer is
-- icumen in, a round over a ground bass.
--   lua tests/unit/sumer_test.lua   (from the repo root)

---@diagnostic disable-next-line: undefined-global -- desktop Lua
package.path = "tests/unit/?.lua;" .. package.path
---@diagnostic disable-next-line: undefined-global -- desktop Lua
local T = require("support")

T.load("music/song.lua")
T.load("music/sumer.lua")

local function eighths(bar)
    local n = 0
    for i = 2, #bar, 2 do n = n + bar[i] end
    return n
end

-- every bar of the tune and the pes is a full bar of 6/8
T.eq(#Sumer.TUNE, 24, "the round's tune is 24 bars")
for i, bar in ipairs(Sumer.TUNE) do T.eq(eighths(bar), 6, "tune bar " .. i .. " is 6 eighths") end
T.eq(#Sumer.PES, 4, "the pes is 4 bars")
for i, bar in ipairs(Sumer.PES) do T.eq(eighths(bar), 6, "pes bar " .. i .. " is 6 eighths") end
T.eq(Sumer.LENGTH, 24 * Sumer.BAR, "song length")
T.eq(Sumer.BAR, 6 * Sumer.EIGHTH, "6/8")

-- "Su-mer is i-cu-men in": F E D E F F E D C; "nu" at the end on F
local melody = Sumer.melody()
local opening = {}
for i = 1, 9 do opening[i] = melody[i].note end
T.eq(table.concat(opening, " "), "77 76 74 76 77 77 76 74 72", "Sumer is icumen in: F E D E F F E D C")
T.eq(#melody, 73, "73 notes in the tune (as in the MIDI edition)")
T.eq(melody[#melody].note, 65, "ends on F (nu)")
T.eq(melody[#melody].step + melody[#melody].length + 3 * Sumer.EIGHTH, Sumer.LENGTH, "then a rest to the end")
-- every B is flat (F major)
for _, n in ipairs(melody) do T.check(n.note % 12 ~= 11, "no B natural at step " .. n.step) end

-- pes I: F G F G-A C Bb C; pes II is its halves swapped
local pes1, pes2 = Sumer.pes(false), Sumer.pes(true)
local first = {}
for i = 1, 8 do first[i] = pes1[i].note end
T.eq(table.concat(first, " "), "65 67 65 67 69 72 70 72", "pes I: Sing cuccu nu, sing cuccu")
T.eq(pes2[1].note, 72, "pes II starts on C")

-- the band: the same eleven players
local parts = Sumer.build()
T.eq(#parts, 11, "a part for each")
for i, part in ipairs(parts) do
    T.eq(part.instrument, Song.PARTS[i].instrument, "same instrument order: " .. part.instrument)
    T.check(#part.notes > 0, part.instrument .. " has notes")
    for _, n in ipairs(part.notes) do
        if n[1] < 0 or n[1] >= Sumer.LENGTH or n[3] <= 0 or n[2] < 28 or n[2] > 108 or n[4] <= 0 or n[4] > 1
                or n[1] + n[3] > Sumer.LENGTH then
            T.check(false, ("%s: bad note step %s note %s length %s vel %s"):format(part.instrument, n[1], n[2], n[3], n[4]))
            break
        end
    end
end

-- the round: the phoenix leads with the whole tune; the mermaid and the
-- griffin follow it two and four bars behind
local recorder, psaltery, shawm = parts[11].notes, parts[10].notes, parts[9].notes
T.eq(#recorder, #melody, "recorder plays every note of the tune")
T.eq(recorder[1][2], 77 + 12, "an octave up")
local function startingAt(notes, step)
    for _, n in ipairs(notes) do
        if n[1] == step then return n[2] end
    end
end
T.eq(startingAt(psaltery, 2 * Sumer.BAR), 77, "the second voice comes in two bars later with Su-")
T.eq(startingAt(shawm, 4 * Sumer.BAR), 77 - 12, "the third two bars after that, an octave down")
-- the pan flute plays only the pes (a hint, not the tune)
T.eq(#parts[1].notes, #pes1, "pan flute: the pes")

T.done()
