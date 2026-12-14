-- Sound effects built from Playdate synths, so the game needs no audio
-- files. Each effect owns one synth that is re-triggered, which keeps
-- rapid-fire guns from piling up voices.

local snd <const> = playdate.sound

local function voice(waveform, attack, decay, sustain, release, volume)
    local s = snd.synth.new(waveform)
    s:setADSR(attack, decay, sustain, release)
    s:setVolume(volume)
    return s
end

local presets <const> = {
    chain = {snd.kWaveTriangle, 0, 0.08, 0.12, 0.07, 0.25},
    lightGun = {snd.kWaveNoise, 0, 0.04, 0, 0.02, 0.25},
    heavyGun = {snd.kWaveNoise, 0, 0.18, 0, 0.08, 0.45},
    launcher = {snd.kWaveSquare, 0, 0.12, 0, 0.05, 0.2},
    rail = {snd.kWaveSawtooth, 0, 0.25, 0, 0.1, 0.3},
    enemyGun = {snd.kWaveSquare, 0, 0.03, 0, 0.02, 0.08},
    heliHit = {snd.kWaveTriangle, 0, 0.03, 0, 0.01, 0.3},
    playerHurt = {snd.kWaveSawtooth, 0, 0.12, 0, 0.05, 0.3},
    crash = {snd.kWaveSawtooth, 0.02, 0.6, 0.2, 0.2, 0.25},
    explosion = {snd.kWaveNoise, 0, 0.8, 0, 0.4, 0.7},
    explosionLow = {snd.kWaveSine, 0, 0.6, 0, 0.3, 0.6},
    pickup = {snd.kWaveSquare, 0, 0.07, 0.3, 0.05, 0.2},
    gameOver = {snd.kWaveTriangle, 0.01, 0.3, 0.4, 0.3, 0.35},
    siren = {snd.kWaveTriangle, 0.03, 0, 1, 0.08, 0.3},
    jet = {snd.kWaveNoise, 0.3, 0.8, 0.3, 0.6, 0.5},
}

-- Music-only play should not keep a bank of idle synths in the mixer.
local voices = {}
local enabled = false
local muted = false
local cues = false

Sfx = {}

function Sfx.setEnabled(value, cuesOnly)
    enabled, cues = value, cuesOnly or false
end

-- silences everything for good, whatever the sound setting (tests, autoplay)
function Sfx.muteAll()
    muted = true
end

local function play(name, pitch, length, delay)
    if muted or not (enabled or (cues and (name == "pickup" or name == "playerHurt" or name == "gameOver" or name == "chain"))) then return end
    local when = delay and (snd.getCurrentTime() + delay) or nil
    local synth = voices[name]
    if not synth then
        synth = voice(table.unpack(presets[name]))
        voices[name] = synth
    end
    synth:playNote(pitch, 1, length, when)
end

-- Gun sounds are picked per weapon in gun_ammo_types.lua (sound field).
function Sfx.gun(kind)
    if kind == "light" then
        play("lightGun", 1800, 0.05)
    elseif kind == "shotgun" then
        play("heavyGun", 500, 0.2)
    elseif kind == "launcher" then
        play("launcher", 140, 0.12)
    elseif kind == "rail" then
        play("rail", 1200, 0.3)
    elseif kind == "spear" then
        play("launcher", 320, 0.06)
    elseif kind == "flame" then
        play("heavyGun", 90, 0.08)
    elseif kind == "beam" then
        play("rail", 260, 0.03)
    end
end

function Sfx.enemyGun()
    play("enemyGun", 220, 0.04)
end

function Sfx.heliHit()
    play("heliHit", 900, 0.03)
end

function Sfx.playerHurt()
    play("playerHurt", 160, 0.12)
end

function Sfx.crash()
    -- falling whine: three descending notes
    play("crash", 600, 0.2)
    play("crash", 450, 0.2, 0.2)
    play("crash", 300, 0.3, 0.4)
end

function Sfx.explosion()
    play("explosion", 120, 0.8)
    play("explosionLow", 55, 0.6)
end

-- rocket or grenade going off
function Sfx.smallBlast()
    play("heavyGun", 200, 0.25)
    play("explosionLow", 70, 0.3)
end

function Sfx.pickup()
    play("pickup", 523, 0.07)
    play("pickup", 659, 0.07, 0.08)
    play("pickup", 784, 0.1, 0.16)
end

function Sfx.chain(n)
    if n == 0 then
        play("chain", 330, 0.08)
        play("chain", 196, 0.10, 0.09)
    else
        play("chain", 392 * 2 ^ ((n - 1) / 4), 0.09)
    end
end

function Sfx.gameOver()
    play("gameOver", 392, 0.3)
    play("gameOver", 330, 0.3, 0.3)
    play("gameOver", 262, 0.6, 0.6)
end

-- one note of the air-raid siren's wail; pitch rises with how fast the
-- crank turns (degrees per frame)
function Sfx.siren(speed)
    play("siren", math.min(180 + speed * 32, 1500), 0.12)
end

function Sfx.jet()
    play("jet", 300, 1.4)
end

function Sfx.knock()
    play("heliHit", 196, 0.06)
    play("heliHit", 130, 0.04, 0.045)
end
