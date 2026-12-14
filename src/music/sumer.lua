-- Sumer is icumen in (the Reading rota, 13th century), arranged for the
-- creatures' band: the same eleven players (Song.PARTS), so
-- the band can switch songs. It's a round over a ground bass: the pes
-- ("Sing cuccu nu, sing cuccu") comes first, then drone, drum and chords,
-- and the last three play the round itself, each two bars behind the one
-- before, with the phoenix leading.
--
-- Notes after the modern transcription on Wikipedia (F major, 6/8),
-- checked against two MIDI editions (mfiles.co.uk, flutetunes.com). Pure
-- data, no Playdate calls: unit-tested on desktop.

import 'music/song'

Sumer = {}

local EIGHTH <const> = 12
local BEAT <const> = 3 * EIGHTH        -- a dotted quarter
local BAR <const> = 2 * BEAT           -- 6/8
Sumer.EIGHTH, Sumer.BAR = EIGHTH, BAR
Sumer.STEPS_PER_SECOND = 112 * 3 / 60 * EIGHTH   -- dotted quarter = 112 bpm
Sumer.TITLE = "Sumer is icumen in"

local R <const> = false
local E4, F4, G4, A4, Bb4, C5, D5, E5, F5 = 64, 65, 67, 69, 70, 72, 74, 76, 77

-- the round's tune, {note, eighths} bar by bar (24 bars of 6/8)
local TUNE <const> = {
    {F5, 2, E5, 1, D5, 2, E5, 1},         -- Su-mer is i-
    {F5, 2, F5, 1, E5, 1, D5, 1, C5, 1},  -- cu-men in
    {A4, 2, A4, 1, Bb4, 2, G4, 1},        -- Lhu-de sing cuc-
    {A4, 3, R, 3},                        -- cu!
    {F4, 2, A4, 1, G4, 2, Bb4, 1},        -- Gro-weth sed and
    {A4, 2, A4, 1, G4, 2, F4, 1},         -- blo-weth med and
    {A4, 2, C5, 1, D5, 2, D5, 1},         -- springth the wu-de
    {C5, 3, R, 3},                        -- nu.
    {F5, 3, D5, 3},                       -- Sing cuc-
    {F5, 3, R, 3},                        -- cu!
    {C5, 2, A4, 1, Bb4, 2, G4, 1},        -- A-we ble-teth
    {A4, 2, C5, 1, Bb4, 2, A4, 1},        -- af-ter lomb, lhouth
    {F4, 2, A4, 1, G4, 2, E4, 1},         -- af-ter cal-ue
    {F4, 3, R, 3},                        -- cu.
    {A4, 2, A4, 1, G4, 2, Bb4, 1},        -- Bul-luc ster-teth,
    {C5, 2, C5, 1, D5, 2, E5, 1},         -- buc-ke uer-teth,
    {F5, 2, E5, 1, D5, 2, E5, 1},         -- mur-ie sing cuc-
    {F5, 3, R, 3},                        -- cu!
    {C5, 3, D5, 3},                       -- Cuc-cu,
    {C5, 3, Bb4, 2, A4, 1},               -- cuc-cu,
    {F4, 2, A4, 1, Bb4, 2, G4, 1},        -- Wel sing-es thu
    {A4, 3, Bb4, 2, C5, 1},               -- cuc-cu ne
    {A4, 2, C5, 1, G4, 2, E4, 1},         -- swik thu na-uer
    {F4, 3, R, 3},                        -- nu.
}
-- the pes, four bars over and over; pes II is pes I with its halves swapped
local PES <const> = {
    {F4, 3, G4, 3},                       -- Sing cuc-
    {F4, 3, G4, 2, A4, 1},                -- cu nu,
    {C5, 3, Bb4, 3},                      -- sing cuc-
    {C5, 3, R, 3},                        -- cu.
}
Sumer.TUNE, Sumer.PES = TUNE, PES
Sumer.LENGTH = #TUNE * BAR
local ROUND_GAP <const> = 2 * BAR      -- each voice of the round comes in this far behind

-- {step, note, length} for a list of bars, rests left out
local function notesOf(bars, startBar)
    local out = {}
    for i, bar in ipairs(bars) do
        local step = (startBar + i - 1) * BAR
        for j = 1, #bar, 2 do
            if bar[j] then out[#out + 1] = {step = step, note = bar[j], length = bar[j + 1] * EIGHTH} end
            step += bar[j + 1] * EIGHTH
        end
    end
    return out
end

function Sumer.melody()
    return notesOf(TUNE, 0)
end

-- pes I (or II: shifted two bars) all the way through the song
function Sumer.pes(second)
    local bars = {}
    for i = 1, #TUNE do bars[i] = PES[(i - 1 + (second and 2 or 0)) % #PES + 1] end
    return notesOf(bars, 0)
end

-- The harmony is two sonorities taking turns over the pes: F major and
-- G minor. A beat whose pes note is G or Bb is G minor; otherwise F.
local F <const> = {5, 9, 0}
local Gm <const> = {7, 10, 2}
local function chordAt(pesNotes, step)
    local note
    for _, n in ipairs(pesNotes) do
        if n.step <= step then note = n.note else break end
    end
    local pc = note and note % 12
    return (pc == 7 or pc == 10) and Gm or F
end

local function pitch(pc, octave) return 12 * (octave + 1) + pc end

-- ------------------------------------------------------------ the parts

-- Each builder returns {step, note, length, velocity} events.
local BUILD = {}

local function eachBeat(fn)
    for s = 0, Sumer.LENGTH - 1, BEAT do fn(s) end
end

-- Bigfoot's pan flute: the pes, an octave up. On its own it's just a
-- little tune going round, so the round stays hidden for a while.
BUILD.panflute = function(ctx)
    local out = {}
    for _, n in ipairs(ctx.pes1) do out[#out + 1] = {n.step, n.note + 12, n.length - 2, 0.8} end
    return out
end

-- bagpipe: F and C held all the way
BUILD.bagpipe = function()
    local out = {}
    for s = 0, Sumer.LENGTH - 1, BAR do
        out[#out + 1] = {s, pitch(5, 2), BAR, 0.8}
        out[#out + 1] = {s, pitch(0, 3), BAR, 0.6}
    end
    return out
end

-- tabor: a 6/8 lilt: boom on each beat, taps on the third and sixth eighths
BUILD.tabor = function()
    local out = {}
    for s = 0, Sumer.LENGTH - 1, BAR do
        out[#out + 1] = {s, 40, 6, 1}
        out[#out + 1] = {s + 2 * EIGHTH, 55, 3, 0.5}
        out[#out + 1] = {s + BEAT, 40, 6, 0.8}
        out[#out + 1] = {s + BEAT + 2 * EIGHTH, 55, 3, 0.6}
    end
    return out
end

-- hurdy-gurdy: pes II, an octave down, buzzing under pes I
BUILD.hurdygurdy = function(ctx)
    local out = {}
    for _, n in ipairs(ctx.pes2) do out[#out + 1] = {n.step, n.note - 12, n.length - 2, 0.7} end
    return out
end

-- lute: the chord strummed on each beat
BUILD.lute = function(ctx)
    local out = {}
    eachBeat(function(s)
        for k, pc in ipairs(chordAt(ctx.pes1, s)) do
            out[#out + 1] = {s + (k - 1), pitch(pc, 4), EIGHTH, 0.7}
        end
    end)
    return out
end

-- crumhorn: the chord's root, low, on each beat
BUILD.crumhorn = function(ctx)
    local out = {}
    eachBeat(function(s)
        out[#out + 1] = {s, pitch(chordAt(ctx.pes1, s)[1], 2), BEAT - 6, 0.8}
    end)
    return out
end

-- harp: the chord rolled up and down in eighths
local ARP <const> = {1, 2, 3, 4, 3, 2}
BUILD.harp = function(ctx)
    local out = {}
    eachBeat(function(s)
        local chord = chordAt(ctx.pes1, s)
        local root = pitch(chord[1], 4)
        local tones = {root}
        for t = 2, 3 do
            local p = pitch(chord[t], 4)
            if p < root then p += 12 end
            tones[t] = p
        end
        tones[4] = root + 12
        for k = 0, 2 do
            local i = ARP[(s // BEAT % 2) * 3 + k + 1]
            out[#out + 1] = {s + k * EIGHTH, tones[i], EIGHTH - 2, 0.5}
        end
    end)
    return out
end

-- tambourine: jingles on the second and third eighths of each beat
BUILD.tambourine = function()
    local out = {}
    eachBeat(function(s)
        out[#out + 1] = {s + EIGHTH, 96, 3, 0.5}
        out[#out + 1] = {s + 2 * EIGHTH, 96, 3, 0.7}
    end)
    return out
end

-- the round: the tune, starting `delay` steps late and wrapping around the
-- end of the song (a round never really starts or stops)
local function roundVoice(melody, delay, transpose, velocity)
    local out = {}
    for _, n in ipairs(melody) do
        out[#out + 1] = {(n.step + delay) % Sumer.LENGTH, n.note + transpose, n.length - 2, velocity}
    end
    table.sort(out, function(a, b) return a[1] < b[1] end)
    return out
end

-- shawm: the third voice of the round, an octave down
BUILD.shawm = function(ctx) return roundVoice(ctx.melody, 2 * ROUND_GAP, -12, 0.6) end

-- psaltery: the second voice
BUILD.psaltery = function(ctx) return roundVoice(ctx.melody, ROUND_GAP, 0, 0.7) end

-- recorder: the first voice, leading the round, an octave up
BUILD.recorder = function(ctx) return roundVoice(ctx.melody, 0, 12, 0.9) end

-- every part's notes, in band order: {{instrument=..., notes={...}}, ...}
function Sumer.build()
    local ctx = {melody = Sumer.melody(), pes1 = Sumer.pes(false), pes2 = Sumer.pes(true)}
    local parts = {}
    for i, part in ipairs(Song.PARTS) do
        parts[i] = {instrument = part.instrument, notes = BUILD[part.instrument](ctx)}
    end
    return parts
end
