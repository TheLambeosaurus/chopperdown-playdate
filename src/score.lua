-- Points, combo and kill bonuses for one round. Pure Lua: Game shows the
-- pop-ups and the HUD reads the totals.

Score = {}
Score.__index = Score

Score.MAX_COMBO = 5
-- points per kill before bonuses
Score.BASE = {gunship = 100, scout = 150, hind = 250, drone = 50, paratrooper = 25, gunner = 150, jeep = 300, boss = 2000}
-- Added before the chain and modifier multipliers.
Score.BONUS = {
    FAST = 100,       -- downed within FAST_FRAMES of arriving
    AIRBORNE = 75,   -- the player was in the air at the time
    HARPOON = 200,    -- dragged down with the harpoon
    CRASH = 300,      -- hit by another helicopter's crash
    ["BEAMED DOWN"] = 200,   -- dragged to the ground by the tractor beam
}
Score.FAST_FRAMES = 8 * 30

-- mult: run-wide score multiplier from the modifier (default 1)
function Score.new(mult)
    return setmetatable({total = 0, combo = 1, bestCombo = 0, kills = 0, mult = mult or 1}, Score)
end

-- Awards a kill. `bonuses` is a list of Score.BONUS keys. The combo grows
-- with every kill and multiplies the points. Returns the points scored and
-- the pop-up lines ("+100", "+250 AIRBORNE", ...).
function Score:kill(kind, bonuses)
    local base = Score.BASE[kind] or Score.BASE.gunship
    local m = self.combo * self.mult
    local lines = {"+" .. math.floor(base * m)}
    local points = base
    for _, name in ipairs(bonuses or {}) do
        local bonus = Score.BONUS[name]
        points += bonus
        lines[#lines + 1] = "+" .. math.floor(bonus * m) .. " " .. name
    end
    points = math.floor(points * m)
    if self.combo > 1 then
        lines[1] = lines[1] .. "  x" .. self.combo
    end
    self.total += points
    self.kills += 1
    if Sfx then Sfx.chain(self.combo) end
    self.bestCombo = math.max(self.bestCombo, self.combo)
    self.combo = math.min(self.combo + 1, Score.MAX_COMBO)
    return points, lines
end

-- taking damage ends the no-damage combo
function Score:playerHurt()
    if self.combo > 1 and Sfx then Sfx.chain(0) end
    self.combo = 1
end

-- "12,450"
function Score.format(n)
    local s = tostring(math.floor(n))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end
