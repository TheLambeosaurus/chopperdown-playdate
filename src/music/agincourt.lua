-- The Agincourt Carol ("Deo gracias Anglia", England, about 1415),
-- arranged for the creatures' band: the same eleven players
-- (Song.PARTS), so the band can switch songs.
--
-- Notes after Aaron Pavao's public-domain edition (the soprano and the
-- tenor/bass), checked against the flutetunes.com transcription. 3/4,
-- quarter = 144: the opening chorus, the verse ("Owre kynge went forth to
-- Normandy"), its "Deo gracias" refrain and the full chorus, then round
-- again. The tune ends each time on the pickup into the opening chorus,
-- so the loop has no seam. Pure data, no Playdate calls: unit-tested on
-- desktop.

import 'music/song'

Agincourt = {}

local EIGHTH <const> = 12
local BEAT <const> = 2 * EIGHTH        -- a quarter
local BAR <const> = 3 * BEAT           -- 3/4
Agincourt.EIGHTH, Agincourt.BAR = EIGHTH, BAR
Agincourt.STEPS_PER_SECOND = 144 / 60 * BEAT   -- quarter = 144 bpm
Agincourt.TITLE = "The Agincourt Carol"

local R <const> = false
local T <const> = 2 / 3                -- a triplet eighth
local Bb2 = 46
local C3, D3, Eb3, F3, G3, Ab3, A3, Bb3, B3 = 48, 50, 51, 53, 55, 56, 57, 58, 59
local C4, D4, Eb4, E4, F4, Fs4, G4, Ab4, A4, Bb4, C5 = 60, 62, 63, 64, 65, 66, 67, 68, 69, 70, 72

-- Three bars to a line: {melody (soprano), tenor/bass, chord per beat}.
-- Notes are {note, eighths, ...}; a chord name for each of the 3 beats.
local BARS <const> = {
    -- Introduction (the first chorus): De-o gra-ci-as An-gli-a, red-de pro vic-to-ri-a
    {{C4, 4, C4, 2}, {C4, 4, C4, 2}, {"Cm"}},
    {{C4, 2, D4, 3, C4, 1}, {C4, 2, D4, 3, C4, 1}, {"Cm"}},
    {{C4, 2, Bb3, 1, A3, 1, C4, 1, Bb3, 1}, {C4, 2, Bb3, 1, A3, 1, C4, 1, Bb3, 1}, {"Cm"}},
    {{G3, 2, R, 2, G3, 2}, {G3, 2, R, 2, G3, 2}, {"Gm"}},
    {{Bb3, 1, C4, 1, D4, 3, C4, 1}, {G3, 2, F3, 4}, {"Gm", "F", "F"}},
    {{C4, 2, D4, 1, F4, 1, Eb4, 1, C4, 1}, {Eb3, 4, F3, 2}, {"Cm", "Bb", "F"}},
    {{C4, T, Bb3, T, C4, T, D4, 1, A3, 1, B3, 2}, {Eb3, 4, D3, 2}, {"Cm", "Cm", "G"}},
    -- Verse: Owre kynge went forth to Nor-man-dy
    {{C4, 4, C4, 2}, {C3, 4, C4, 2}, {"Cm"}},
    {{Eb4, 4, D4, 2}, {C4, 4, Bb3, 2}, {"Cm", "Cm", "Bb"}},
    {{C4, 2, G4, 2, Ab4, 2}, {C4, 4, Bb3, 2}, {"Cm", "Cm", "Bb"}},
    {{G4, 4, F4, 2}, {Bb3, 2, Ab3, 4}, {"Gm", "Fm", "Fm"}},
    -- With grace and myght of chy-val-ry
    {{G4, 2, R, 2, Eb4, 2}, {G3, 2, R, 2, C4, 2}, {"Cm"}},
    {{C4, 2, Eb4, 3, D4, 1}, {C4, 2, Bb3, 2, G3, 2}, {"Cm", "Eb", "Gm"}},
    {{F4, 2, Eb4, 2, C4, 1, D4, 1}, {F3, 2, G3, 2, F3, 1, C3, 1}, {"F", "Eb", "F"}},
    {{C4, 3, B3, 1, Bb3, 1, A3, 1}, {Eb3, 2, D3, 4}, {"Cm", "G", "Gm"}},
    -- Ther God for hym wrought mer-ve-lus-ly
    {{C4, 2, R, 2, Eb4, 2}, {C3, 2, R, 2, G3, 2}, {"Cm"}},
    {{D4, 1, Eb4, 1, F4, 2, G4, 2}, {Bb3, 4, Bb3, 2}, {"Bb", "Bb", "Gm"}},
    {{Eb4, 2, F4, 1, Ab4, 1, G4, 1, Eb4, 1}, {C4, 2, Bb3, 2, Ab3, 2}, {"Cm", "Bb", "Ab"}},
    {{D4, 1, Eb4, 1, F4, 1, C4, 1, D4, 2}, {G3, 2, F3, 4}, {"Gm", "F", "Bb"}},
    -- Wher-fore Eng-lond may calle and cry
    {{Eb4, 2, R, 2, Eb4, 2}, {Eb3, 2, R, 2, Eb3, 2}, {"Eb"}},
    {{Eb4, 2, D4, 2, Bb3, 2}, {G3, 4, G3, 2}, {"Eb", "Gm", "Gm"}},
    {{D4, 1, Eb4, 1, F4, 1, Eb4, 1, D4, 1, Eb4, 1}, {F3, 4, F3, 2}, {"Bb"}},
    {{C4, 4, B3, 2}, {Eb3, 2, D3, 4}, {"Cm", "G", "G"}},
    -- De-o gra-ci-as
    {{C4, 2, R, 2, Eb4, 1, F4, 1}, {C3, 2, R, 2, G3, 1, A3, 1}, {"Cm", "Cm", "F"}},
    {{G4, 2, F4, 1, Bb4, 2, A4, 1}, {Bb3, 1, C4, 2, Bb3, 1, F3, 2}, {"Gm", "Bb", "F"}},
    {{F4, 1, G4, 2, E4, 2, D4, 1}, {A3, 2, Bb3, 1, A3, 1, G3, 2}, {"F", "C", "C"}},
    -- Chorus: De-o gra-ci-as An-gli-a, red-de pro vic-to-ri-a
    {{F4, 2, R, 2, G4, 2}, {F3, 2, R, 2, C3, 2}, {"F", "F", "C"}},
    {{G4, 2, A4, 2, F4, 2}, {C3, 4, F3, 2}, {"Cm", "F", "F"}},
    {{A4, 2, Bb4, 2, R, 2}, {F3, 2, Eb3, 4}, {"F", "Eb", "Eb"}},
    {{Bb4, 4, F4, 2}, {G3, 1, Ab3, 1, Bb3, 2, A3, 2}, {"Gm", "Bb", "F"}},
    {{Bb4, 2, C5, 1, A4, 2, G4, 1}, {G3, 2, F3, 4}, {"Gm", "F", "F"}},
    {{Bb4, 4, Bb4, 2}, {Eb3, 4, G3, 2}, {"Eb", "Eb", "Gm"}},
    {{C5, 2, A4, 1, F4, 1, A4, 2}, {F3, 4, F3, 2}, {"F"}},
    {{G4, 3, F4, 1, A4, 1, Bb4, 1}, {Eb3, 2, Bb2, 2, F3, 1, G3, 1}, {"Eb", "Bb", "F"}},
    {{G4, 3, A4, 1, Fs4, 1, E4, 1}, {Eb3, 2, C3, 2, D3, 2}, {"Eb", "C", "D"}},
    -- (and the pickup back into the opening chorus)
    {{G4, 4, C4, 2}, {C3, 4, C4, 2}, {"C", "C", "Cm"}},
}
Agincourt.BARS = BARS
Agincourt.LENGTH = #BARS * BAR

-- chords as pitch classes, root first
local CHORDS <const> = {
    C = {0, 4, 7}, Cm = {0, 3, 7}, D = {2, 6, 9}, Eb = {3, 7, 10}, F = {5, 9, 0}, Fm = {5, 8, 0},
    G = {7, 11, 2}, Gm = {7, 10, 2}, Ab = {8, 0, 3}, Bb = {10, 2, 5},
}
Agincourt.CHORDS = CHORDS

-- {step, note, length} for one line of every bar (1: melody, 2: tenor), rests left out
local function line(which)
    local out = {}
    for i, bar in ipairs(BARS) do
        local notes = bar[which]
        local step = (i - 1) * BAR
        for j = 1, #notes, 2 do
            local length = math.floor(notes[j + 1] * EIGHTH + 0.5)
            if notes[j] then out[#out + 1] = {step = step, note = notes[j], length = length} end
            step += length
        end
    end
    return out
end

function Agincourt.melody() return line(1) end
function Agincourt.tenor() return line(2) end

-- the chord on the beat a step falls in
function Agincourt.chordAt(step)
    local bar = BARS[step // BAR + 1]
    local names = bar[3]
    return CHORDS[names[step % BAR // BEAT + 1] or names[1]]
end

local function pitch(pc, octave) return 12 * (octave + 1) + pc end

local function eachBeat(fn)
    for s = 0, Agincourt.LENGTH - 1, BEAT do fn(s, Agincourt.chordAt(s)) end
end

-- ------------------------------------------------------------ the parts

-- Each builder returns {step, note, length, velocity} events.
local BUILD = {}

-- Bigfoot's pan flute: the first note of each bar, long, an octave up. A
-- hint of the tune.
BUILD.panflute = function(ctx)
    local out, lastBar = {}, -1
    for _, n in ipairs(ctx.melody) do
        local bar = n.step // BAR
        if bar ~= lastBar then
            lastBar = bar
            out[#out + 1] = {n.step, n.note + 12, math.min(2 * BEAT, BAR - n.step % BAR), 0.8}
        end
    end
    return out
end

-- bagpipe: C and G held all the way
BUILD.bagpipe = function()
    local out = {}
    for s = 0, Agincourt.LENGTH - 1, BAR do
        out[#out + 1] = {s, C3, BAR, 0.8}
        out[#out + 1] = {s, G3, BAR, 0.6}
    end
    return out
end

-- tabor: boom on one, taps on two and three
BUILD.tabor = function()
    local out = {}
    for s = 0, Agincourt.LENGTH - 1, BAR do
        out[#out + 1] = {s, 40, 6, 1}
        out[#out + 1] = {s + BEAT, 55, 3, 0.5}
        out[#out + 1] = {s + 2 * BEAT, 55, 3, 0.6}
        out[#out + 1] = {s + 2 * BEAT + EIGHTH, 55, 3, 0.4}
    end
    return out
end

-- hurdy-gurdy: the carol's own tenor line, buzzing under the tune
BUILD.hurdygurdy = function(ctx)
    local out = {}
    for _, n in ipairs(ctx.tenor) do out[#out + 1] = {n.step, n.note, n.length - 2, 0.7} end
    return out
end

-- lute: the chord strummed on two and three (the "pah-pah")
BUILD.lute = function()
    local out = {}
    eachBeat(function(s, chord)
        if s % BAR ~= 0 then
            for k, pc in ipairs(chord) do out[#out + 1] = {s + (k - 1), pitch(pc, 4), EIGHTH, 0.7} end
        end
    end)
    return out
end

-- crumhorn: the chord's root, low, on one (the "oom")
BUILD.crumhorn = function()
    local out = {}
    eachBeat(function(s, chord)
        if s % BAR == 0 then out[#out + 1] = {s, pitch(chord[1], 2), BEAT - 4, 0.8} end
    end)
    return out
end

-- harp: the chord rolled up and down in eighths
local ARP <const> = {1, 2, 3, 4, 3, 2}
BUILD.harp = function()
    local out = {}
    eachBeat(function(s, chord)
        local root = pitch(chord[1], 4)
        local tones = {root}
        for t = 2, 3 do
            local p = pitch(chord[t], 4)
            if p < root then p += 12 end
            tones[t] = p
        end
        tones[4] = root + 12
        for k = 0, 1 do
            local i = ARP[(s % BAR) // BEAT * 2 + k + 1]
            out[#out + 1] = {s + k * EIGHTH, tones[i], EIGHTH - 2, 0.5}
        end
    end)
    return out
end

-- tambourine: jingles on the off-beats
BUILD.tambourine = function()
    local out = {}
    eachBeat(function(s)
        out[#out + 1] = {s + EIGHTH, 96, 3, s % BAR == 0 and 0.5 or 0.7}
    end)
    return out
end

-- shawm: a harmony line under the tune, from the chord
BUILD.shawm = function(ctx)
    local out = {}
    for _, n in ipairs(ctx.melody) do
        local chord = Agincourt.chordAt(n.step)
        local harmony
        for p = n.note - 3, n.note - 9, -1 do
            for _, pc in ipairs(chord) do
                if p % 12 == pc then harmony = p break end
            end
            if harmony then break end
        end
        if harmony then out[#out + 1] = {n.step, harmony, n.length - 1, 0.6} end
    end
    return out
end

-- psaltery: the tune's notes that land on a beat, plucked high
BUILD.psaltery = function(ctx)
    local out = {}
    for _, n in ipairs(ctx.melody) do
        if n.step % BEAT == 0 then out[#out + 1] = {n.step, n.note + 12, EIGHTH, 0.7} end
    end
    return out
end

-- recorder: the whole tune, an octave up
BUILD.recorder = function(ctx)
    local out = {}
    for _, n in ipairs(ctx.melody) do out[#out + 1] = {n.step, n.note + 12, n.length - 1, 0.9} end
    return out
end

-- every part's notes, in band order: {{instrument=..., notes={...}}, ...}
function Agincourt.build()
    local ctx = {melody = Agincourt.melody(), tenor = Agincourt.tenor()}
    local parts = {}
    for i, part in ipairs(Song.PARTS) do
        parts[i] = {instrument = part.instrument, notes = BUILD[part.instrument](ctx)}
    end
    return parts
end
