-- More songs for the creatures' band, written short: a tune as bars of
-- note names and lengths, and a form saying which bar comes when and what
-- chords go under it. Tunes.define turns that into a song the band can
-- play (the same eleven parts, Song.PARTS), in any meter.
-- Pure data, no Playdate calls: unit-tested on desktop.
--
--   Tunes.define{
--       key = "mountain king",              -- Settings "bandSong" name
--       title = "In the Hall of the Mountain King",
--       bpm = 138,                          -- beats a minute
--       beat = 4,                           -- sixteenths in a beat (4 a quarter, 6 a dotted quarter)
--       beats = 4,                          -- beats in a bar
--       swing = false,                      -- (optional) nothing yet
--       bars = {
--           a = "B3:2 C#4:2 D4:2 E4:2 F#4:2 D4:2 F#4:4",
--       },
--       form = {{"a", "Bm"}, {"a", "Bm", "F#"}, ...},   -- bar, chord, chord from mid-bar
--   }
--
-- Notes: a letter, # or b, an octave ("C#5", "Bb3"), or R for a rest;
-- after the colon the length in sixteenths, or with a t in triplet
-- eighths ("C5:t" is a third of a quarter). Chords: a root and m, 7, m7,
-- dim or nothing ("F#m", "Bb", "E7").

Tunes = {}
Tunes.LIST = {}

local SIXTEENTH <const> = Song.EIGHTH // 2   -- steps
local TRIPLET <const> = Song.EIGHTH * 2 // 3

local LETTERS <const> = {C = 0, D = 2, E = 4, F = 5, G = 7, A = 9, B = 11}

-- "C#5" -> 73
function Tunes.pitch(name)
    local letter, accidental, octave = name:match("^([A-G])([#b]?)(%-?%d)$")
    assert(letter, "bad note " .. name)
    local pc = LETTERS[letter] + (accidental == "#" and 1 or (accidental == "b" and -1 or 0))
    return 12 * (tonumber(octave) + 1) + pc
end

local QUALITIES <const> = {[""] = {0, 4, 7}, m = {0, 3, 7}, ["7"] = {0, 4, 7, 10}, m7 = {0, 3, 7, 10},
    dim = {0, 3, 6}, aug = {0, 4, 8}, sus4 = {0, 5, 7}}

-- "F#m" -> pitch classes, root first
function Tunes.chord(name)
    local letter, accidental, quality = name:match("^([A-G])([#b]?)(.*)$")
    assert(letter and QUALITIES[quality], "bad chord " .. tostring(name))
    local root = (LETTERS[letter] + (accidental == "#" and 1 or (accidental == "b" and -1 or 0))) % 12
    local out = {}
    for i, iv in ipairs(QUALITIES[quality]) do out[i] = (root + iv) % 12 end
    return out
end

-- "B3:2 R:2 C#4:t" -> {note or false, steps, ...}
function Tunes.parseBar(text)
    local out = {}
    for token in text:gmatch("%S+") do
        local name, len = token:match("^([^:]+):(%d+t?)$")
        assert(name, "bad token " .. token)
        local steps = len:sub(-1) == "t" and tonumber(len:sub(1, -2)) * TRIPLET or tonumber(len) * SIXTEENTH
        if name == "R" then out[#out + 1] = false else out[#out + 1] = Tunes.pitch(name) end
        out[#out + 1] = steps
    end
    return out
end

local function pitch(pc, octave) return 12 * (octave + 1) + pc end

-- ------------------------------------------------------------ the parts

-- Each builder takes the tune and returns {step, note, length, velocity}.
-- t.barLen, t.beatLen, t.beats; t.each(fn(barStart, chordAt)) where
-- chordAt(beat) gives the chord on that beat of the bar.
local BUILD = {}

BUILD.panflute = function(t)
    local out, lastBar = {}, -1
    for _, n in ipairs(t.melody) do
        local bar = n.step // t.barLen
        if bar ~= lastBar then
            lastBar = bar
            out[#out + 1] = {n.step, n.note + 12, math.min(t.beatLen * 2, t.barLen) - 2, 0.8}
        end
    end
    return out
end

BUILD.bagpipe = function(t)
    local out = {}
    t.each(function(s, chordAt)
        local root = chordAt(0)[1]
        out[#out + 1] = {s, pitch(root, 2), t.barLen, 0.8}
        out[#out + 1] = {s, pitch(root, 2) + 7, t.barLen, 0.6}
    end)
    return out
end

-- boom on the downbeat (and the middle of a 4-beat bar), tak on the others
BUILD.tabor = function(t)
    local out = {}
    t.each(function(s)
        for b = 0, t.beats - 1 do
            local boom = b == 0 or (t.beats == 4 and b == 2)
            out[#out + 1] = {s + b * t.beatLen, boom and 40 or 55, boom and 6 or 3, boom and 1 or 0.6}
        end
    end)
    return out
end

BUILD.hurdygurdy = function(t)
    local out = {}
    t.each(function(s, chordAt)
        local half = t.beats // 2
        if half == 0 or t.beats == 3 then
            out[#out + 1] = {s, pitch(chordAt(0)[1], 3), t.barLen - 2, 0.7}
        else
            out[#out + 1] = {s, pitch(chordAt(0)[1], 3), half * t.beatLen - 2, 0.7}
            out[#out + 1] = {s + half * t.beatLen, pitch(chordAt(half)[1], 3), (t.beats - half) * t.beatLen - 2, 0.7}
        end
    end)
    return out
end

-- a strummed chord on every beat but the first
BUILD.lute = function(t)
    local out = {}
    t.each(function(s, chordAt)
        for b = 1, math.max(t.beats - 1, 1) do
            local beat = t.beats == 1 and 0 or b
            for k, pc in ipairs(chordAt(beat)) do
                if k <= 3 then out[#out + 1] = {s + beat * t.beatLen + (k - 1), pitch(pc, 4), math.min(t.beatLen, 12), 0.7} end
            end
        end
    end)
    return out
end

-- bass: root on the downbeat, the fifth half way through
BUILD.crumhorn = function(t)
    local out = {}
    t.each(function(s, chordAt)
        local mid = t.beats == 3 and 2 or t.beats // 2
        out[#out + 1] = {s, pitch(chordAt(0)[1], 2), t.beatLen - 4, 0.8}
        if mid > 0 then out[#out + 1] = {s + mid * t.beatLen, pitch(chordAt(mid)[1], 2) + 7, t.beatLen - 4, 0.7} end
    end)
    return out
end

-- rolling eighth-note arpeggios
local ARP <const> = {1, 2, 3, 4, 3, 2}
BUILD.harp = function(t)
    local out = {}
    local eighth = Song.EIGHTH
    t.each(function(s, chordAt)
        for k = 0, t.barLen // eighth - 1 do
            local chord = chordAt((k * eighth) // t.beatLen)
            local root = pitch(chord[1], 4)
            local tones = {root}
            for i = 2, 3 do
                local p = pitch(chord[i], 4)
                if p < root then p += 12 end
                tones[i] = p
            end
            tones[4] = root + 12
            out[#out + 1] = {s + k * eighth, tones[ARP[k % #ARP + 1]], eighth - 2, 0.5}
        end
    end)
    return out
end

-- jingles off the beat
BUILD.tambourine = function(t)
    local out = {}
    t.each(function(s)
        for b = 0, t.beats - 1 do
            out[#out + 1] = {s + b * t.beatLen + t.beatLen // 2, 96, 3, 0.7}
        end
    end)
    return out
end

-- a harmony line under the tune, from the chord
BUILD.shawm = function(t)
    local out = {}
    for _, n in ipairs(t.melody) do
        local chord = t.chordAtStep(n.step)
        local harmony
        for p = n.note - 3, n.note - 9, -1 do
            for _, pc in ipairs(chord) do
                if p % 12 == pc then harmony = p break end
            end
            if harmony then break end
        end
        if harmony then out[#out + 1] = {n.step, harmony, math.max(n.length - 1, 1), 0.6} end
    end
    return out
end

-- tune notes that land on a beat, plucked high
BUILD.psaltery = function(t)
    local out = {}
    for _, n in ipairs(t.melody) do
        if n.step % t.beatLen == 0 then out[#out + 1] = {n.step, n.note + 12, math.min(n.length, Song.EIGHTH), 0.7} end
    end
    return out
end

-- the whole tune
BUILD.recorder = function(t)
    local out = {}
    for _, n in ipairs(t.melody) do out[#out + 1] = {n.step, n.note + 12, math.max(n.length - 1, 1), 0.9} end
    return out
end

Tunes.BUILD = BUILD

-- ------------------------------------------------------------ define

function Tunes.define(spec)
    local tune = {key = spec.key, title = spec.title, spec = spec}
    tune.beatLen = spec.beat * SIXTEENTH
    tune.beats = spec.beats
    tune.barLen = tune.beatLen * tune.beats
    tune.BAR = tune.barLen
    tune.STEPS_PER_SECOND = spec.bpm / 60 * tune.beatLen
    tune.TITLE = spec.title
    tune.CREDIT = spec.credit

    tune.BAR_NOTES = {}
    for name, text in pairs(spec.bars) do tune.BAR_NOTES[name] = Tunes.parseBar(text) end
    tune.form = {}
    for i, entry in ipairs(spec.form) do
        local c1 = Tunes.chord(entry[2])
        tune.form[i] = {entry[1], c1, entry[3] and Tunes.chord(entry[3]) or c1}
    end
    tune.LENGTH = #tune.form * tune.barLen

    -- the tune as {step, note, length}, rests left out
    tune.melody = {}
    for i, entry in ipairs(tune.form) do
        local bar = assert(tune.BAR_NOTES[entry[1]], "no bar " .. entry[1])
        local step = (i - 1) * tune.barLen
        for j = 1, #bar, 2 do
            if bar[j] then tune.melody[#tune.melody + 1] = {step = step, note = bar[j], length = bar[j + 1]} end
            step += bar[j + 1]
        end
    end

    -- chords: the second one comes in half way through the bar (on the
    -- last beat of a 3-beat bar)
    local changeBeat = tune.beats == 3 and 2 or math.max(tune.beats // 2, 1)
    local function chordAtStep(step)
        local entry = tune.form[step // tune.barLen + 1] or tune.form[#tune.form]
        return ((step % tune.barLen) // tune.beatLen) < changeBeat and entry[2] or entry[3]
    end
    tune.chordAtStep = chordAtStep
    function tune.each(fn)
        for i, entry in ipairs(tune.form) do
            fn((i - 1) * tune.barLen, function(beat) return beat < changeBeat and entry[2] or entry[3] end)
        end
    end

    function tune.build()
        local parts = {}
        for i, part in ipairs(Song.PARTS) do
            parts[i] = {instrument = part.instrument, notes = BUILD[part.instrument](tune)}
        end
        return parts
    end

    Tunes.LIST[#Tunes.LIST + 1] = tune
    Tunes[spec.key] = tune
    return tune
end
