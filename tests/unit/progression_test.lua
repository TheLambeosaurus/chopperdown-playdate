-- Rng, Score and Director: the rules behind waves, scoring and spawning.
--   lua tests/unit/progression_test.lua   (from the repo root)

---@diagnostic disable-next-line: undefined-global -- desktop Lua
package.path = "tests/unit/?.lua;" .. package.path
---@diagnostic disable-next-line: undefined-global -- desktop Lua
local T = require("support")

T.load("rng.lua")
T.load("score.lua")
T.load("director.lua")

-- -------------------------------------------------------------------- rng

local a, b = Rng.new(20261204), Rng.new(20261204)
local same = true
for _ = 1, 200 do
    if a:random(1000) ~= b:random(1000) then same = false end
end
T.check(same, "same seed, same sequence")
T.check(Rng.new(1):random(1000000) ~= Rng.new(2):random(1000000), "different seeds differ")

local r = Rng.new(7)
local counts, inRange = {0, 0, 0}, true
for _ = 1, 3000 do
    local v = r:random(3)
    if v < 1 or v > 3 then inRange = false else counts[v] = counts[v] + 1 end
    local f = r:random()
    if f < 0 or f >= 1 then inRange = false end
    local ab = r:random(5, 8)
    if ab < 5 or ab > 8 then inRange = false end
end
T.check(inRange, "results stay in range")
for i = 1, 3 do
    T.check(counts[i] > 850 and counts[i] < 1150, "roughly uniform (" .. i .. ": " .. counts[i] .. ")")
end
T.check(Rng.new(0):random() >= 0, "seed 0 works")

-- the exact sequence for a seed; tests/sim checks the Playdate gets the same
local known = Rng.new(20261204)
local first = {}
for i = 1, 8 do first[i] = known:random(1000) end
T.eq(table.concat(first, ","), "156,536,200,91,412,719,767,590", "known sequence for seed 20261204")
local zero = Rng.new(0)
T.check(zero:random(1000) ~= zero:random(1000) or zero:random(1000) ~= zero:random(1000), "seed 0 doesn't get stuck")

-- levels rotate every WAVES_PER_LEVEL waves
do
    local saved = Director.LEVELS
    Director.LEVELS = {"jungle", "snow", "reef"}
    local d = Director.new()
    local seen = {}
    for w = 1, 7 do d.wave = w; seen[w] = d:level() end
    T.eq(table.concat(seen, ","), "jungle,jungle,snow,snow,reef,reef,jungle", "two waves per level, repeating")
    Director.LEVELS = saved
end

-- ------------------------------------------------------------------ score

local s = Score.new()
local points, lines = s:kill("gunship", {})
T.eq(s.bestCombo,1,"first kill paid x1")
T.eq(points, 100, "first kill: base points")
T.eq(lines[1], "+100", "pop-up shows the points")
T.eq(s.combo, 2, "combo grows")
points, lines = s:kill("gunship", {"AIRBORNE"})
T.eq(s.bestCombo,2,"second kill paid x2")
T.eq(points, (100 + 75) * 2, "bonus and combo multiply")
T.eq(lines[1], "+200  x2", "pop-up shows the multiplier")
T.eq(lines[2], "+150 AIRBORNE", "bonus pop-up")
for _ = 1, 10 do s:kill("gunship", {}) end
T.eq(s.combo, Score.MAX_COMBO, "combo caps")
s:playerHurt()
T.eq(s.combo, 1, "getting hit resets the combo")
T.eq(s.bestCombo, Score.MAX_COMBO, "best combo remembered")
T.eq(s.kills, 12, "kills counted")
T.eq(Score.new():kill("scout", {}), 150, "scouts are worth more")
T.eq(Score.new():kill("boss", {}), 2000, "boss")

T.eq(Score.format(0), "0", "format 0")
T.eq(Score.format(999), "999", "format 999")
T.eq(Score.format(1000), "1,000", "format 1,000")
T.eq(Score.format(12450), "12,450", "format 12,450")
T.eq(Score.format(1234567), "1,234,567", "format 1,234,567")

-- --------------------------------------------------------------- director

local d = Director.new(Rng.new(3))
T.eq(d.wave, 1, "starts at wave 1")
T.eq(d:maxHelicopters(), 1, "one helicopter in wave 1")
T.eq(d:sky(), "clear", "clear sky in wave 1")
local onlyHover, onlyGunships = true, true
for _ = 1, 50 do
    local h = d:nextHelicopter()
    if h.pattern ~= "hover" then onlyHover = false end
    if h.kind ~= "gunship" then onlyGunships = false end
end
T.check(onlyHover and onlyGunships, "wave 1 is all hovering gunships")

for i = 1, 4 do T.eq(d:onKill("gunship"), false, "kill " .. i .. " stays in wave 1") end
T.eq(d:onKill("gunship"), true, "5th kill starts wave 2")
T.eq(d.wave, 2, "wave 2")
T.eq(d:sky(), "rain", "rain in wave 2")
T.eq(#d:patternsUnlocked(), 2, "strafing unlocked in wave 2")

for _ = 1, 5 do d:onKill("gunship") end
T.eq(d.wave, 3, "wave 3")
T.eq(d:maxHelicopters(), 2, "two at once from wave 3")
local kinds = {}
for _ = 1, 100 do kinds[d:nextHelicopter().kind] = true end
T.check(kinds.scout and kinds.gunship, "scouts appear from wave 3")

for _ = 1, 5 do d:onKill("gunship") end
T.eq(d.wave, 4, "wave 4 after 15 kills")
T.eq(#d:patternsUnlocked(), 4, "all patterns by now")
T.check(not d:isBossWave(), "wave 4 is normal")
for _ = 1, 5 do d:onKill("gunship") end
T.eq(d.wave, 5, "wave 5")
T.check(d:isBossWave(), "wave 5 is a boss wave")
T.eq(d:maxHelicopters(), 1, "boss fights alone")
T.eq(d:nextHelicopter().kind, "boss", "spawns the boss")
T.eq(d:onKill("gunship"), false, "only the boss ends a boss wave")
T.eq(d:onKill("boss"), true, "killing the boss starts wave 6")
T.check(not d:isBossWave(), "wave 6 is normal")
d.wave = 10
T.check(d:isBossWave(), "and again at wave 10")

-- Five waves between bosses and fourteen between visits to the same
-- map give seventy waves before both schedules line up again.
local marathon = Director.new(Rng.new(7312))
local bosses = {}
for wave = 1, 70 do
    if marathon:isBossWave() then
        local map = marathon:level()
        bosses[map] = (bosses[map] or 0) + 1
        marathon:onKill("boss")
    else
        for i = 1, 5 do marathon:onKill("gunship") end
    end
    T.eq(marathon.wave, wave + 1, "cleared wave " .. wave)
end
for _, map in ipairs(Director.LEVELS) do
    T.eq(bosses[map], 2, "two boss waves in a full rotation for " .. map)
end
T.eq(marathon:level(), "jungle", "wave 71 starts the next rotation")
T.eq(marathon.kills, 294, "cumulative count survives map and boss rotations")
T.eq(marathon.waveKills, 0, "wave counter resets for the next rotation")

-- same seed, same helicopters (daily challenge)
local d1, d2 = Director.new(Rng.new(99)), Director.new(Rng.new(99))
for _ = 1, 15 do d1:onKill("gunship") d2:onKill("gunship") end
local match = true
for _ = 1, 30 do
    local h1, h2 = d1:nextHelicopter(), d2:nextHelicopter()
    if h1.kind ~= h2.kind or h1.pattern ~= h2.pattern then match = false end
end
T.check(match, "same seed gives the same helicopters")

T.done()
