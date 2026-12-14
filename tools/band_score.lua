---@diagnostic disable: undefined-global, missing-fields -- desktop Lua with a stub sound API
-- Run on the build host. Export existing note data and voice definitions.
package.path = "tests/unit/?.lua;" .. package.path
local T = require("support")
playdate.sound = {kWaveSine=0,kWaveTriangle=1,kWaveSawtooth=2,kWaveSquare=3,kWaveNoise=4}
for _, name in ipairs({"song","sumer","hiddenpast","agincourt","tunes"}) do
    T.load("music/"..name..".lua")
end
for line in io.lines("src/music/tunes/all.lua") do
    local name = line:match("^import '(.-)'")
    if name then T.load(name..".lua") end
end
T.load("music/music.lua")
for _, entry in ipairs(Music.SONGS) do
    local song = entry.song
    local id = entry.key:gsub(" ","_")
    assert(id:match("^[a-z_]+$"))
    local f = assert(io.open(arg[1].."/"..id..".score","w"))
    f:write(song.LENGTH, " ", song.STEPS_PER_SECOND, "\n")
    for _, part in ipairs(song.build()) do
        local v = Music.voices[part.instrument]
        f:write(table.concat(v, " "), " ", #part.notes, "\n")
        for _, n in ipairs(part.notes) do
            f:write(n[1]," ",n[2]," ",n[3]," ",n[4] or 1,"\n")
        end
    end
    f:close()
end
