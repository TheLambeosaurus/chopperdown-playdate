-- Persistent settings and high score, stored with playdate.datastore.

local DEFAULTS <const> = {
    bestScore = 0,       -- most points
    audio = "music",     -- the "sound" menu option: "off", "music" (the creatures' band) "cues" or "all"
    band = 0,            -- how many creatures have gathered in the cave
}

Save = {}

-- Settings older versions saved that nothing reads any more. They're
-- deleted the first time a new version loads the save, so updates don't
-- leave clutter behind.
local LEGACY_KEYS <const> = {
    "soundEnabled",   -- replaced by soundOn (sound now defaults to off)
    "highScore",      -- kills-based best, replaced by bestScore
    "soundOn",        -- replaced by audio (sound effects on became "all")
}

local data = playdate.datastore.read() or {}
local cleaned = false
if data.soundOn ~= nil and data.audio == nil then
    data.audio = data.soundOn and "all" or "music"
end
for _, key in ipairs(LEGACY_KEYS) do
    if data[key] ~= nil then
        data[key] = nil
        cleaned = true
    end
end
for key, value in pairs(DEFAULTS) do
    if data[key] == nil then
        data[key] = value
    end
end
if cleaned then
    playdate.datastore.write(data)
end

function Save.get(key)
    return data[key]
end

function Save.set(key, value)
    if data[key] ~= value then
        data[key] = value
        playdate.datastore.write(data)
    end
end

-- Finish a run or sign it in one datastore write.
function Save.update(fields)
    for key, value in pairs(fields) do data[key] = value end
    playdate.datastore.write(data)
end

-- Back to a fresh save: defaults only (the debug panel's "Reset save data").
function Save.reset()
    data = {}
    for key, value in pairs(DEFAULTS) do data[key] = value end
    playdate.datastore.write(data)
end

-- Records a score under `key` (default "bestScore"); returns true when it
-- is a new best.
function Save.submitScore(score, key)
    key = key or "bestScore"
    if score > (data[key] or 0) then
        Save.set(key, score)
        return true
    end
    return false
end
