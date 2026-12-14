-- Long-term progress: stats carried between runs, the unlocks they earn,
-- and run modifiers. Pure Lua (no Playdate APIs), so it's unit tested.

Progress = {}

-- ------------------------------------------------------------------ stats

-- What one run adds up to (Game fills this in as it goes).
function Progress.newRun()
    return {kills = 0, harpoonKills = 0, airborneKills = 0, bossKills = 0, soldiers = 0, wave = 1, score = 0}
end

-- Folds a finished run into the all-time stats: counts add up, bests keep
-- the higher value.
function Progress.merge(stats, run)
    stats = stats or {}
    local out = {}
    for k, v in pairs(stats) do out[k] = v end
    for _, k in ipairs({"kills", "harpoonKills", "airborneKills", "bossKills", "soldiers"}) do
        out[k] = (out[k] or 0) + (run[k] or 0)
    end
    if run.loop then out.loop = true end
    if run.reef then out.reef = true end
    out.bestWave = math.max(out.bestWave or 1, run.wave or 1)
    out.bestScore = math.max(out.bestScore or 0, run.score or 0)
    out.runs = (out.runs or 0) + 1
    return out
end

-- ---------------------------------------------------------------- unlocks

-- Each unlock: what it gives (a starting weapon, a modifier or a crate
-- type), the stat it needs and how much.
Progress.UNLOCKS = {
    {id = "UZI", type = "weapon", label = "Uzis", stat = "bestWave", need = 2, goal = "reach wave 2"},
    {id = "SHOTGUN", type = "weapon", label = "Shotgun", stat = "kills", need = 25, goal = "25 helicopter kills"},
    {id = "SPEAR", type = "weapon", label = "Harpoon", stat = "harpoonKills", need = 3, goal = "3 harpoon kills"},
    {id = "RPG", type = "weapon", label = "RPG", stat = "bestWave", need = 4, goal = "reach wave 4"},
    {id = "RAIL", type = "weapon", label = "Rail gun", stat = "airborneKills", need = 5, goal = "5 mid-air kills"},
    {id = "glass", type = "modifier", label = "Glass cannon", stat = "bestScore", need = 5000, goal = "score 5,000"},
    {id = "nocrates", type = "modifier", label = "No crates", stat = "bestWave", need = 5, goal = "reach wave 5"},
    {id = "latestart", type = "modifier", label = "Late start", stat = "soldiers", need = 10, goal = "10 paratroopers"},
    {id = "ABOMB", type = "crate", label = "A-bomb crates", stat = "kills", need = 40, goal = "40 helicopter kills"},
}

local function find(id)
    for _, u in ipairs(Progress.UNLOCKS) do
        if u.id == id then return u end
    end
end

-- true for anything that isn't an unlock (always available) or is earned
function Progress.isUnlocked(id, stats)
    local u = find(id)
    if not u then return true end
    return ((stats or {})[u.stat] or 0) >= u.need
end

-- "2/4"
function Progress.progressText(u, stats)
    return math.min((stats or {})[u.stat] or 0, u.need) .. "/" .. u.need
end

-- the locked unlock closest to done (for "Next unlock: ..."), or nil
function Progress.nextUnlock(stats)
    local best, bestRatio
    for _, u in ipairs(Progress.UNLOCKS) do
        local have = (stats or {})[u.stat] or 0
        if have < u.need then
            local ratio = have / u.need
            if not bestRatio or ratio > bestRatio then best, bestRatio = u, ratio end
        end
    end
    return best
end

-- unlocks earned between two sets of stats (to announce after a run)
function Progress.newlyUnlocked(before, after)
    local list = {}
    for _, u in ipairs(Progress.UNLOCKS) do
        if not Progress.isUnlocked(u.id, before) and Progress.isUnlocked(u.id, after) then
            list[#list + 1] = u
        end
    end
    return list
end

-- -------------------------------------------------------------- modifiers

-- Picked on the game-over screen for the next run.
--   damage: multiplies the player's damage    maxHealth: player's health
--   crates: false = none drop                 score: multiplies points
--   startWave: the wave the run starts in
Progress.MODIFIERS = {
    {id = "standard", label = "Standard", desc = "no changes"},
    {id = "glass", label = "Glass cannon", desc = "3x damage, half health", damage = 3, maxHealth = 50},
    {id = "nocrates", label = "No crates", desc = "nothing drops, double score", crates = false, score = 2},
    {id = "latestart", label = "Late start", desc = "start at wave 3, 1.5x score", startWave = 3, score = 1.5},
}

function Progress.modifier(id)
    for _, m in ipairs(Progress.MODIFIERS) do
        if m.id == id then return m end
    end
    return Progress.MODIFIERS[1]
end

-- starting weapons in the order the loadout cycles through them
Progress.WEAPONS = {"MACHINE_GUN", "UZI", "SHOTGUN", "SPEAR", "RPG", "RAIL"}

-- -------------------------------------------------------------- daily

-- 2026-12-04 -> 20261204: the daily challenge's seed and save key
function Progress.dailySeed(year, month, day)
    return year * 10000 + month * 100 + day
end
