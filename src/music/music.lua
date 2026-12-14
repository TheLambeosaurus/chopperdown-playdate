-- Plays the creatures' band: one sequencer track per instrument, built from
-- the song they're playing (Music.SONGS). Parts are switched on as
-- creatures join; the one on its way in plays loud, the ones already in
-- the cave are muffled until the finale.
--
-- Separate from sound effects: the "sound" menu option picks off, music
-- only, or music and effects. Tests mute everything (Music.muteAll).

import 'music/song'
import 'music/sumer'
import 'music/hiddenpast'
import 'music/agincourt'
import 'music/tunes'
import 'music/tunes/all'

local snd <const> = playdate.sound

local CAVE_VOLUME <const> = 0.5   -- the cave band, while a newcomer plays out front

-- waveform, attack, decay, sustain, release, volume, voices
local VOICES <const> = {
    panflute = {snd.kWaveSine, 0.08, 0.1, 0.8, 0.2, 0.45, 1},
    bagpipe = {snd.kWaveSawtooth, 0.1, 0, 1, 0.2, 0.08, 2},
    tabor = {snd.kWaveSine, 0, 0.14, 0, 0.05, 0.55, 2},
    hurdygurdy = {snd.kWaveSawtooth, 0.04, 0.1, 0.7, 0.1, 0.09, 1},
    lute = {snd.kWaveTriangle, 0, 0.35, 0, 0.1, 0.25, 3},
    crumhorn = {snd.kWaveSquare, 0.01, 0.1, 0.6, 0.05, 0.1, 1},
    harp = {snd.kWaveTriangle, 0, 0.5, 0, 0.2, 0.2, 2},
    tambourine = {snd.kWaveNoise, 0, 0.06, 0, 0.03, 0.12, 1},
    shawm = {snd.kWaveSawtooth, 0.02, 0.05, 0.8, 0.05, 0.08, 1},
    psaltery = {snd.kWaveSquare, 0, 0.25, 0, 0.1, 0.1, 2},
    recorder = {snd.kWaveTriangle, 0.03, 0.05, 0.9, 0.05, 0.45, 1},
}

Music = {}
Music.voices = VOICES

-- the songs the band knows, by their Settings "bandSong" name. Each has the
-- same eleven parts (Song.PARTS), so the band can play any of them.
Music.SONGS = {
    {key = "sumer", title = Sumer.TITLE, song = Sumer},
    {key = "hidden past", title = HiddenPast.TITLE, credit = HiddenPast.CREDIT, song = HiddenPast},
    {key = "agincourt", title = Agincourt.TITLE, song = Agincourt},
}
-- ...and the songs for each map (music/tunes)
for _, tune in ipairs(Tunes.LIST) do
    Music.SONGS[#Music.SONGS + 1] = {key = tune.key, title = tune.TITLE, credit = tune.CREDIT, song = tune}
end
local byKey = {}
for _, s in ipairs(Music.SONGS) do byKey[s.key] = s end
Music.byKey = byKey

local enabled = true
local muted = false
local sequences = {}                          -- song key -> {sequence, tracks, instruments}, built on first use
local sequence, tracks, instruments           -- the current song's
local volumes = {}
local synths = {}                             -- every voice (for Music.probe)
-- what the band is doing, kept even when silent (tests read it)
Music.state = {playing = false, members = 0, featured = nil, loops = nil, song = Music.SONGS[1].key}

-- one instrument per part (each song has its own: the Playdate won't
-- share an instrument between two sequences)
local function buildInstruments(only)
    local list = {}
    for i, part in ipairs(Song.PARTS) do
        if not only or i == only then
            local v = VOICES[part.instrument]
            local synth = snd.synth.new(v[1])
            synth:setADSR(v[2], v[3], v[4], v[5])
            local inst = snd.instrument.new(synth)
            synths[#synths + 1] = synth
            for _ = 2, v[7] do
                local voice = synth:copy()
                inst:addVoice(voice)
                synths[#synths + 1] = voice
            end
            list[i], volumes[i] = inst, v[6]
        end
    end
    return list
end

-- makes the current song's sequence the one that plays (building it once)
local function build(only)
    local key = Music.state.song
    if not sequences[key] or sequences[key].only ~= only then
        -- The mixer still visits idle voices. Release the previous sequence
        -- and its probe references when switching to a different score.
        sequences, synths = {}, {}
        local song = byKey[key].song
        local seq = snd.sequence.new()
        seq:setTempo(song.STEPS_PER_SECOND)
        local list, insts = {}, buildInstruments(only)
        for i, part in ipairs(song.build()) do
            if insts[i] then
                local track = snd.track.new()
                track:setInstrument(insts[i])
                -- (shifted one step: works whether steps count from 0 or 1)
                for _, n in ipairs(part.notes) do track:addNote(n[1] + 1, n[2], n[3], n[4]) end
                seq:addTrack(track)
                list[i] = track
            end
        end
        sequences[key] = {sequence = seq, tracks = list, instruments = insts, length = song.LENGTH, only = only}
    end
    local built = sequences[key]
    sequence, tracks, instruments = built.sequence, built.tracks, built.instruments
end

local function songLength()
    return sequences[Music.state.song].length
end

local probing

local breakLeft = 0
local backing, backingKey
local function stopBacking()
    if backing then backing:stop() end
    backing, backingKey = nil, nil
end

-- Full-lineup loops are rendered from the score at packaging time.
-- Stay on the live sequencer through a mid-song lineup change so a new
-- musician never sends the whole band back to the beginning.
local function clearSequence()
    if sequence then
        sequence:stop()
        sequence:allNotesOff()
    end
    sequences, synths, sequence, tracks, instruments = {}, {}, nil, nil, nil
end

local function playBacking(s)
    if not snd.fileplayer or s.members ~= #Song.PARTS or s.loops then return false end
    if backingKey ~= s.song then
        if sequence and sequence:isPlaying() then return false end
        stopBacking()
        local path = "mixes/" .. s.song:gsub(" ", "_")
        if not playdate.file.exists(path..".pda") then return false end
        local player = snd.fileplayer.new(path, 0.45)
        if not player then return false end
        player:setVolume(0)
        if not player:play(0) then return false end
        backing, backingKey = player, s.song
        clearSequence()
    end
    -- The mix already contains the quiet half of a solo. Play just the
    -- featured line live at the same position for the remaining half.
    local solo = s.featured
    local volume = breakLeft > 0 and 0 or 1
    backing:setVolume(volume * (solo and CAVE_VOLUME or 1))
    if sequence and sequences[s.song].only ~= solo then clearSequence() end
    if solo then
        if not sequence then
            build(solo)
            local step = math.floor(backing:getOffset() * byKey[s.song].song.STEPS_PER_SECOND)
            sequence:goToStep(step % songLength() + 1)
            sequence:setLoops(1, songLength() + 1, 0)
            sequence:play()
        end
        instruments[solo]:setVolume(volume * volumes[solo] * (1 - CAVE_VOLUME))
    end
    return true
end

function Music.streaming()
    return backing and backing:isPlaying() or false
end

local function apply()
    if probing then return end
    local s = Music.state
    if not s.playing or muted or not enabled then
        stopBacking()
        if sequence and sequence:isPlaying() then
            sequence:stop()
            sequence:allNotesOff()
        end
        return
    end
    if playBacking(s) then return end
    local resume = backingKey == s.song and backing:getOffset()
    stopBacking()
    if sequences[s.song] and sequences[s.song].only then clearSequence() end
    build()
    for i, track in ipairs(tracks) do
        track:setMuted(i > s.members)
        local loud = s.featured == nil or s.featured == i
        instruments[i]:setVolume(breakLeft > 0 and 0 or volumes[i] * (loud and 1 or CAVE_VOLUME))
    end
    if not sequence:isPlaying() then
        local step = resume and math.floor(resume * byKey[s.song].song.STEPS_PER_SECOND) % songLength() or 0
        sequence:goToStep(step + 1)
        sequence:setLoops(1, songLength() + 1, s.loops or 0)
        sequence:play()
    end
end

function Music.setEnabled(value)
    enabled = value
    apply()
end

function Music.isEnabled() return enabled and not muted end

-- silences the band for good (tests, autoplay)
function Music.muteAll()
    muted = true
    apply()
end

-- Plays the first `members` parts, looping (or `loops` times through; the
-- caller stops it when that time is up, so state stays right when muted).
-- `featured`: the part played loud; the others sound far off. nil: all loud.
function Music.play(members, featured, loops)
    local s = Music.state
    local restart = not s.playing
    s.members, s.featured, s.loops = members, featured, loops
    s.playing = true
    if restart and sequence and sequence:isPlaying() then sequence:stop() end
    apply()
end

function Music.stop()
    Music.state.playing = false
    apply()
end

-- Switches the band to another song (a key in Music.SONGS). If they're
-- playing, the new song starts from the top.
function Music.setSong(key)
    assert(byKey[key], "unknown song " .. tostring(key))
    local s = Music.state
    if s.song == key then return end
    if sequence and sequence:isPlaying() then
        sequence:stop()
        sequence:allNotesOff()
    end
    s.song = key
    apply()
end

function Music.title(key)
    return byKey[key or Music.state.song].title
end

-- who wrote it, for songs that need a credit (nil for traditional ones)
function Music.credit(key)
    return byKey[key or Music.state.song].credit
end

function Music.isPlaying()
    return Music.state.playing
end

-- Tests: plays the whole band at zero volume, so the sequencer really
-- runs without making a sound (the game leaves it alone meanwhile).
-- Music.probe() then says how far it got and whether notes are sounding.
probing = false

function Music.startSilentProbe()
    stopBacking()
    clearSequence()
    build()
    probing = true
    for i, track in ipairs(tracks) do
        track:setMuted(false)
        instruments[i]:setVolume(0)
    end
    sequence:stop()
    sequence:goToStep(1)
    sequence:setLoops(1, songLength() + 1, 0)
    sequence:play()
end

-- returns the track count, the current step, and how many voices are sounding
function Music.probe()
    local sounding = 0
    for _, synth in ipairs(synths) do
        if synth:isPlaying() then sounding += 1 end
    end
    return sequence:getTrackCount(), sequence:getCurrentStep(), sounding
end

function Music.stopSilentProbe()
    sequence:stop()
    sequence:allNotesOff()
    probing = false
end

-- A short answer over the cave arrangement. Keep sequencer time running
-- through the break, so a finale doesn't restart the map's song.
local motifs = {
    jungle = {snd.kWaveTriangle, 392, 494, 587},
    snow = {snd.kWaveSine, 784, 659, 988},
    reef = {snd.kWaveSine, 330, 440, 660},
    swamp = {snd.kWaveSquare, 196, 247, 294},
    sky = {snd.kWaveTriangle, 988, 1175, 1568},
    embers = {snd.kWaveSawtooth, 262, 392, 523},
    moon = {snd.kWaveSine, 523, 784, 659},
}
local voices = {}
local function note(wave, key, hz, delay, duration)
    if not Music.isEnabled() then return end
    local v = voices[key]
    if not v then
        v = snd.synth.new(wave)
        v:setADSR(0.003, 0.055, 0.4, 0.065)
        v:setVolume(wave == snd.kWaveSquare and 0.11 or 0.22)
        voices[key] = v
    end
    v:playNote(hz, 0.8, duration or 0.09, snd.getCurrentTime() + delay)
end

function Music.stepReply()
    if breakLeft > 0 then
        breakLeft -= 1
        if breakLeft == 0 then apply() end
    end
end

function Music.accent(n)
    note(snd.kWaveNoise, "beat", 140+n*60, 0, 0.04)
    if n==3 then note(snd.kWaveTriangle, "finish", 784, 0.075, 0.085) end
end

function Music.rest()
    breakLeft = 9
    apply()
end

function Music.cue(hz)
    note(snd.kWaveTriangle, "cue", hz, 0)
end

function Music.reply(map, partner, id, timing, alternate)
    if not Music.isEnabled() then return end
    local tune = motifs[map]
    local beat = timing and clamp(timing[2] / 60, 0.06, 0.22) or 0.11
    local start = 0
    if partner then note(snd.kWaveTriangle,"resolve",tune[4]*1.5,beat*3,0.14) end
    if id=="pickupLine" then note(snd.kWaveTriangle,"tow",1175,beat,0.18)
    elseif id=="skipBeat" then note(snd.kWaveNoise,"skip",330,beat*1.5,0.065)
    elseif id=="liveWire" then note(snd.kWaveSquare,"wire",784,beat*2,0.08)
    elseif id=="moonBounce" then note(snd.kWaveSine,"crater",131,0,0.42) end
    if id=="rimshot" then note(snd.kWaveNoise,"snare",1600,0,0.09) end
    if id == "ABOMB" then
        breakLeft, start = 7, 0.24
        apply()
        for i, hz in ipairs({196,294,392,494,587}) do note(snd.kWaveTriangle, "all"..i, hz, start, 0.25) end
    elseif id == "bell" then
        note(snd.kWaveSine, "glass", 1319, 0, 0.36)
    elseif id == "lunar" or id == "backbeat" then
        for i=1,4 do note(snd.kWaveNoise, "fill"..i, 150*i, (i-1)*0.06, 0.04) end
    elseif id == "UZI" then
        note(snd.kWaveNoise, "hat", 800, 0, 0.04)
    elseif id == "MORTAR" then
        for i = 1, 6 do note(snd.kWaveSine, "jug", 150 + i * 22, i * 0.035, 0.03) end
    end
    for i = 1, 3 do
        local offset = start + (i - 1) * beat
        if alternate and i==2 then offset=offset+beat*0.45 end
        local pitch = tune[i+1] * (id == "RPG" and 0.5 or 1)
        note(tune[1], map, pitch, offset)
        if partner then
            local other = motifs[partner]
            note(other[1], partner.."2", other[i+1] * 0.75, offset + beat * 0.5)
        elseif id == "FROST" then
            note(snd.kWaveSine, "ice"..i, tune[i+1], 0, 0.2)
        end
    end
end

function Music.encoreNote(event, answer, slot)
    local card = Mastery.byId[event.id]
    local map = answer and card and card.partner or event.map
    local tune = motifs[map]
    local key = "take"..map
    local index = ((slot or 1)-1)%3+2
    local octave = event.id=="turn" and 0.5 or (event.id=="catch" and 1.5 or 1)
    note(tune[1], key, tune[index]*octave, 0, 0.14)
    if answer then note(tune[1], key.."response", tune[4]*0.75, 0.09, 0.09) end
end
