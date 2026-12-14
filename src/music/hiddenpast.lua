-- Hidden Past, by Kevin MacLeod (incompetech.com), arranged for the
-- creatures' band. Licensed under Creative Commons: By Attribution 4.0
-- (creativecommons.org/licenses/by/4.0/). Changes: transcribed by ear (with
-- a pitch tracker) from the recording, cut to 24 bars and arranged for the
-- band's eleven parts.
--
-- D minor over a D drone, quarter = 70: a slow tune that circles A with
-- G and Bb on either side, a second part that climbs to F, and a last one
-- that goes up to A before settling back on D. It uses the shared 4/4
-- parts (Song.arrange), with a drone for the
-- bagpipe and a slower drum. Pure data, no Playdate calls: unit-tested on
-- desktop.

import 'music/song'

HiddenPast = {}

local BAR <const> = Song.BAR
local EIGHTH <const> = Song.EIGHTH
local QUARTER <const> = 2 * EIGHTH
local SIXTEENTH <const> = EIGHTH // 2
HiddenPast.BAR = BAR
HiddenPast.STEPS_PER_SECOND = 70 / 60 * QUARTER   -- quarter = 70 bpm
HiddenPast.TITLE = "Hidden Past"
HiddenPast.CREDIT = "Kevin MacLeod"

local R <const> = false
local D4, E4, F4, G4, A4, Bb4, C5, D5, E5, F5, G5, A5 = 62, 64, 65, 67, 69, 70, 72, 74, 76, 77, 79, 81

-- {note, sixteenths} bar by bar
local BARS <const> = {
    -- the tune: up to A, around it, and down
    a = {D4, 2, A4, 2, A4, 3, A4, 1, A4, 2, G4, 1, A4, 1, Bb4, 2, G4, 2},
    b1 = {A4, 2, F4, 2, F4, 2, G4, 2, F4, 1, F4, 2, F4, 1, E4, 3, E4, 1},
    b2 = {A4, 3, F4, 1, F4, 2, F4, 2, F4, 1, F4, 2, G4, 1, F4, 2, E4, 2},
    c = {A4, 2, D5, 2, C5, 12},
    d = {A4, 4, D5, 4, E5, 8},
    -- the second part, higher
    e1 = {R, 1, F5, 1, D5, 2, A4, 2, A4, 3, A4, 2, Bb4, 1, A4, 1, G4, 1, F4, 1, G4, 1},
    e2 = {A4, 6, D5, 6, C5, 2, A4, 2},
    e3 = {D5, 2, F5, 4, E5, 2, E5, 6, D5, 2},
    e4 = {C5, 2, C5, 2, D5, 2, D5, 8, D5, 2},
    e5 = {A4, 2, A4, 2, D5, 4, D5, 6, D5, 2},
    e6 = {F5, 2, D5, 2, A4, 2, G4, 4, A4, 6},
    e7 = {A4, 1, Bb4, 1, G4, 1, G4, 1, A4, 2, F4, 4, G4, 2, A4, 2, E4, 2},
    e8 = {D4, 16},
    -- the climb to the top
    x1 = {A4, 1, Bb4, 1, C5, 8, Bb4, 1, A4, 1, Bb4, 2, A4, 2},
    x2 = {Bb4, 1, C5, 1, D5, 2, D5, 4, D5, 2, C5, 1, D5, 1, E5, 2, D5, 2},
    x3 = {E5, 2, F5, 2, G5, 2, G5, 2, A5, 4, G5, 2, F5, 2},
    x4 = {F5, 1, E5, 10, F5, 1, E5, 2, C5, 2},
    x5 = {C5, 1, D5, 15},
}
-- (in sequencer steps, as Song.melodyOf wants)
local STEPS = {}
for name, bar in pairs(BARS) do
    local out = {}
    for j = 1, #bar, 2 do
        out[j], out[j + 1] = bar[j], bar[j + 1] * SIXTEENTH
    end
    STEPS[name] = out
end
HiddenPast.BAR_NOTES = STEPS

-- chords as pitch classes, root first
local Dm <const> = {2, 5, 9}
local C <const> = {0, 4, 7}
local F <const> = {5, 9, 0}
local Gm <const> = {7, 10, 2}
local Bb <const> = {10, 2, 5}
local Am <const> = {9, 0, 4}

-- each bar with its chord for the first and second half
local FORM <const> = {
    {"a", Dm, Dm}, {"b1", Dm, Dm}, {"a", Dm, Dm}, {"c", Dm, C},
    {"a", Dm, Dm}, {"b2", Dm, Dm}, {"a", Dm, Dm}, {"d", Dm, Am},
    {"e1", Dm, Dm}, {"e2", Dm, Dm}, {"e3", Dm, C}, {"e4", C, Dm},
    {"e5", Dm, Dm}, {"e6", Dm, Dm}, {"e7", Gm, Am}, {"e8", Dm, Dm},
    {"a", Dm, Dm}, {"c", Dm, C}, {"a", Dm, Dm}, {"x1", F, Bb},
    {"x2", Bb, C}, {"x3", C, Dm}, {"x4", C, Am}, {"x5", Dm, Dm},
}
HiddenPast.BAR_NAMES = {}
for i, entry in ipairs(FORM) do HiddenPast.BAR_NAMES[i] = entry[1] end
HiddenPast.LENGTH = #FORM * BAR

function HiddenPast.melody()
    return Song.melodyOf(FORM, STEPS)
end

-- overrides for the shared parts
local OVERRIDES <const> = {
    -- bagpipe: D and A held all the way, as in the recording
    bagpipe = function()
        local out = {}
        for s = 0, HiddenPast.LENGTH - 1, BAR do
            out[#out + 1] = {s, 38, BAR, 0.8}
            out[#out + 1] = {s, 45, BAR, 0.6}
        end
        return out
    end,
    -- tabor: slow and heavy, boom on 1, the "and" of 2 and on 3, taps on 4
    tabor = function()
        local out = {}
        for s = 0, HiddenPast.LENGTH - 1, BAR do
            out[#out + 1] = {s, 40, 6, 1}
            out[#out + 1] = {s + QUARTER + EIGHTH, 40, 6, 0.6}
            out[#out + 1] = {s + 2 * QUARTER, 40, 6, 0.9}
            out[#out + 1] = {s + 3 * QUARTER, 55, 3, 0.5}
            out[#out + 1] = {s + 3 * QUARTER + EIGHTH, 55, 3, 0.4}
        end
        return out
    end,
}

-- every part's notes, in band order: {{instrument=..., notes={...}}, ...}
function HiddenPast.build()
    return Song.arrange(HiddenPast.melody(), FORM, OVERRIDES)
end
